#import "VPSSSHClient.h"
#import "VPSKeyStore.h"
#import "VPSProfile.h"
#import "VPSHostTrust.h"
#import "VPSSSHError.h"
#import "VPSProcess.h"
#import "VPSMetricsParser.h"
#import "VPSRemoteCommands.h"
#import <sys/stat.h>
#import <fcntl.h>
#import <unistd.h>
#import <errno.h>
#import <string.h>

static NSString *VPSCacheDirectory(NSError **error) {
    NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Caches/MyVPSControlSSH"];
    NSDictionary *attributes = @{NSFilePosixPermissions:@0700, NSFileProtectionKey:NSFileProtectionComplete};
    if (![[NSFileManager defaultManager] createDirectoryAtPath:path withIntermediateDirectories:YES attributes:attributes error:error]) return nil;
    [[NSFileManager defaultManager] setAttributes:attributes ofItemAtPath:path error:NULL];
    return path;
}

@implementation VPSSSHClient

+ (instancetype)sharedClient {
    static VPSSSHClient *client;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ client = [VPSSSHClient new]; });
    return client;
}

+ (void)cleanTemporarySecrets {
    NSString *directory = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Caches/MyVPSControlSSH"];
    NSArray *names = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:directory error:NULL];
    for (NSString *name in names) {
        if ([name hasPrefix:@"id-"] || [name hasPrefix:@"k-"]) {
            [[NSFileManager defaultManager] removeItemAtPath:[directory stringByAppendingPathComponent:name] error:NULL];
        }
    }
}

- (void)performAction:(NSString *)action kind:(NSString *)kind target:(NSString *)target server:(NSDictionary *)server completion:(void (^)(NSDictionary *, NSError *))completion {
    NSMutableDictionary *request = [server mutableCopy];
    request[@"_vpsAction"] = @{ @"action":action ?: @"", @"kind":kind ?: @"", @"target":target ?: @"" };
    [self connectServer:request completion:completion];
}

- (void)fetchContainerLogs:(NSString *)container server:(NSDictionary *)server completion:(void (^)(NSString *, NSError *))completion {
    NSMutableDictionary *request = [server mutableCopy];
    request[@"_vpsLogs"] = container ?: @"";
    [self connectServer:request completion:^(NSDictionary *metrics, NSError *error) {
        if (completion) completion(metrics[@"logs"] ?: @"", error);
    }];
}

- (void)connectServer:(NSDictionary *)server completion:(void (^)(NSDictionary *, NSError *))completion {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSError *error = nil;
        NSDictionary *actionRequest = [server[@"_vpsAction"] isKindOfClass:[NSDictionary class]] ? server[@"_vpsAction"] : nil;
        NSString *logsTarget = [server[@"_vpsLogs"] isKindOfClass:[NSString class]] ? server[@"_vpsLogs"] : nil;
        NSString *actionScript = actionRequest ? VPSBuildActionScript(actionRequest, &error) : nil;
        NSString *logsScript = logsTarget ? VPSBuildLogsScript(logsTarget, &error) : nil;
        if (error) { dispatch_async(dispatch_get_main_queue(), ^{ if (completion) completion(nil, error); }); return; }
        NSString *host = VPSProfileString(server[@"host"]);
        NSString *port = VPSProfilePort(server);
        NSString *username = VPSProfileString(server[@"username"]);
        NSString *keyID = VPSProfileString(server[@"keyID"]);
        if (!VPSProfileConnectionIsValid(server)) {
            error = VPSMakeError(EINVAL, @"Revisa el host, usuario y puerto del perfil SSH.");
        } else if (!keyID.length) {
            error = VPSMakeError(EACCES, @"Asocia una llave privada del Llavero a este perfil antes de conectar.");
        }
        if (error) { dispatch_async(dispatch_get_main_queue(), ^{ if (completion) completion(nil, error); }); return; }

        NSString *pinnedLine = VPSHostKeyMatchingFingerprint(server[@"hostKeyLine"], server[@"hostKeyFingerprint"]);
        if (!pinnedLine.length || !VPSProfileHasHostPin(server)) {
            if (actionRequest || logsTarget) {
                error = VPSMakeError(EACCES, @"Verifica la huella del servidor desde su resumen antes de continuar.");
                dispatch_async(dispatch_get_main_queue(), ^{ if (completion) completion(nil, error); });
                return;
            }
            NSDictionary *challenge = VPSScanHostKey(host, port, &error);
            if (!challenge) { dispatch_async(dispatch_get_main_queue(), ^{ if (completion) completion(nil, error); }); return; }
            NSMutableDictionary *details = [@{NSLocalizedDescriptionKey:@"Este servidor todavía no está verificado. Confirma su huella SSH antes de continuar."} mutableCopy];
            [details addEntriesFromDictionary:challenge];
            NSError *trustError = [NSError errorWithDomain:VPSSSHErrorDomain code:VPSSSHHostKeyNotTrustedError userInfo:details];
            dispatch_async(dispatch_get_main_queue(), ^{ if (completion) completion(nil, trustError); });
            return;
        }

        NSData *storedKey = [[VPSKeyStore sharedStore] dataForKeyID:keyID error:&error];
        if (!storedKey.length) {
            if (!error) error = VPSMakeError(EACCES, @"La llave asociada ya no está disponible en el Llavero.");
            dispatch_async(dispatch_get_main_queue(), ^{ if (completion) completion(nil, error); });
            return;
        }
        NSMutableData *keyData = [storedKey mutableCopy];
        NSString *cacheDirectory = VPSCacheDirectory(&error);
        if (!cacheDirectory) { memset(keyData.mutableBytes, 0, keyData.length); dispatch_async(dispatch_get_main_queue(), ^{ if (completion) completion(nil, error); }); return; }
        if (keyData.length > 64 * 1024) {
            memset(keyData.mutableBytes, 0, keyData.length);
            error = VPSMakeError(EFBIG, @"La llave supera el tamaño admitido por OpenSSH.");
            dispatch_async(dispatch_get_main_queue(), ^{ if (completion) completion(nil, error); });
            return;
        }
        NSString *suffix = [[[NSUUID UUID] UUIDString] substringToIndex:8];
        NSString *keyPath = [cacheDirectory stringByAppendingPathComponent:[NSString stringWithFormat:@"id-%@", suffix]];
        NSString *knownHostsPath = [cacheDirectory stringByAppendingPathComponent:[NSString stringWithFormat:@"k-%@", suffix]];
        NSString *knownHosts = [pinnedLine stringByAppendingString:@"\n"];
        NSDictionary *protectedAttributes = @{NSFilePosixPermissions:@0600, NSFileProtectionKey:NSFileProtectionComplete};
        if (![knownHosts writeToFile:knownHostsPath atomically:YES encoding:NSUTF8StringEncoding error:&error]) {
            memset(keyData.mutableBytes, 0, keyData.length);
            dispatch_async(dispatch_get_main_queue(), ^{ if (completion) completion(nil, error); });
            return;
        }
        [[NSFileManager defaultManager] setAttributes:protectedAttributes ofItemAtPath:knownHostsPath error:NULL];

        int keyFD = open(keyPath.fileSystemRepresentation, O_WRONLY | O_CREAT | O_EXCL, 0600);
        if (keyFD < 0) {
            error = VPSMakeError(errno, @"No se pudo preparar el archivo temporal protegido para OpenSSH.");
        } else {
            fchmod(keyFD, 0600);
            [[NSFileManager defaultManager] setAttributes:protectedAttributes ofItemAtPath:keyPath error:NULL];
            const uint8_t *keyBytes = keyData.bytes;
            NSUInteger offset = 0;
            while (offset < keyData.length) {
                ssize_t written = write(keyFD, keyBytes + offset, keyData.length - offset);
                if (written < 0 && errno == EINTR) continue;
                if (written <= 0) { error = VPSMakeError(errno, @"No se pudo preparar la llave para OpenSSH."); break; }
                offset += (NSUInteger)written;
            }
            fsync(keyFD);
            close(keyFD);
        }
        memset(keyData.mutableBytes, 0, keyData.length);
        [keyData setLength:0];

        NSDictionary *metrics = nil;
        if (!error) {
            NSArray *arguments = @[@"-F", @"/dev/null",
                                   @"-o", @"BatchMode=yes",
                                   @"-o", @"IdentitiesOnly=yes",
                                   @"-o", @"StrictHostKeyChecking=yes",
                                   @"-o", [NSString stringWithFormat:@"UserKnownHostsFile=%@", knownHostsPath],
                                   @"-o", @"GlobalKnownHostsFile=/dev/null",
                                   @"-o", @"ConnectTimeout=8",
                                   @"-o", @"ServerAliveInterval=10",
                                   @"-o", @"ServerAliveCountMax=2",
                                   @"-o", @"PreferredAuthentications=publickey",
                                   @"-i", keyPath,
                                   @"-p", port,
                                   [NSString stringWithFormat:@"%@@%@", username, host],
                                   VPSMetricsCommand];
            NSString *remoteScript = logsScript ?: (actionScript ? [actionScript stringByAppendingString:VPSMetricsScript] : VPSMetricsScript);
            NSData *scriptData = [remoteScript dataUsingEncoding:NSUTF8StringEncoding];
            NSDictionary *response = VPSRunProcess(@"/usr/bin/ssh", arguments, scriptData, 35.0, &error);
            if (response) {
                if (logsScript) {
                    if ([response[@"stderr"] containsString:VPSLogsFailureMarker]) {
                        error = VPSMakeError(EIO, @"Docker rechazó la lectura. Comprueba que el contenedor exista y que el perfil tenga acceso a sus logs.");
                    } else {
                        metrics = @{@"logs":response[@"stdout"] ?: @""};
                    }
                } else {
                    metrics = VPSParseMetrics(response[@"stdout"]);
                    if (!metrics) error = VPSMakeError(EPROTO, @"La VPS respondió por SSH, pero no pude interpretar sus métricas.");
                }
            }
        }

        unlink(keyPath.fileSystemRepresentation);
        [[NSFileManager defaultManager] removeItemAtPath:knownHostsPath error:NULL];
        dispatch_async(dispatch_get_main_queue(), ^{ if (completion) completion(metrics, error); });
    });
}

@end
