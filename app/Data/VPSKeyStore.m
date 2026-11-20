#import "VPSKeyStore.h"
#import <Security/Security.h>

static NSString * const VPSKeyService = @"com.taisendev.myvpscontrol.ssh";
static NSString * const VPSKeyMetadata = @"myVPSControl.sshKeys.v1";

@implementation VPSKeyStore

+ (instancetype)sharedStore {
    static VPSKeyStore *store;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ store = [VPSKeyStore new]; });
    return store;
}

- (NSArray *)keys {
    NSArray *items = [[NSUserDefaults standardUserDefaults] arrayForKey:VPSKeyMetadata];
    return [items isKindOfClass:[NSArray class]] ? items : @[];
}

- (NSString *)importKeyAtURL:(NSURL *)url error:(NSError **)error {
    NSDictionary *attributes = [[NSFileManager defaultManager] attributesOfItemAtPath:url.path error:error];
    if (!attributes) return nil;
    NSUInteger maximumSize = 64 * 1024;
    if (![attributes[NSFileType] isEqual:NSFileTypeRegular] || [attributes fileSize] == 0 || [attributes fileSize] > maximumSize) {
        if (error) *error = [NSError errorWithDomain:@"MyVPSControl.Keychain" code:-1 userInfo:@{NSLocalizedDescriptionKey:@"Selecciona un archivo regular de hasta 64 KiB."}];
        return nil;
    }
    NSData *data = [NSData dataWithContentsOfURL:url options:0 error:error];
    if (!data) return nil;
    NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    BOOL supported = [text containsString:@"-----BEGIN OPENSSH PRIVATE KEY-----"] ||
                     [text containsString:@"-----BEGIN RSA PRIVATE KEY-----"] ||
                     [text containsString:@"-----BEGIN EC PRIVATE KEY-----"] ||
                     [text containsString:@"-----BEGIN DSA PRIVATE KEY-----"] ||
                     [text containsString:@"-----BEGIN PRIVATE KEY-----"];
    if (!supported) {
        if (error) *error = [NSError errorWithDomain:@"MyVPSControl.Keychain" code:-2 userInfo:@{NSLocalizedDescriptionKey:@"No reconozco una llave privada SSH en formato PEM/OpenSSH sin frase de paso."}];
        return nil;
    }
    NSString *name = [[url.lastPathComponent stringByDeletingPathExtension] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!name.length) name = @"Llave SSH";
    NSString *keyID = [[NSUUID UUID] UUIDString];
    NSDictionary *query = @{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
                            (__bridge id)kSecAttrService:VPSKeyService,
                            (__bridge id)kSecAttrAccount:keyID,
                            (__bridge id)kSecValueData:data,
                            (__bridge id)kSecAttrAccessible:(__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly};
    OSStatus status = SecItemAdd((__bridge CFDictionaryRef)query, NULL);
    if (status != errSecSuccess) {
        if (error) *error = [NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:@{NSLocalizedDescriptionKey:[NSString stringWithFormat:@"No se pudo guardar la llave en el Llavero de iOS (OSStatus %d).", (int)status]}];
        return nil;
    }
    NSMutableArray *items = [[self keys] mutableCopy];
    [items addObject:@{@"id":keyID, @"name":name}];
    [[NSUserDefaults standardUserDefaults] setObject:items forKey:VPSKeyMetadata];
    [[NSUserDefaults standardUserDefaults] synchronize];
    return keyID;
}

- (NSData *)dataForKeyID:(NSString *)keyID error:(NSError **)error {
    NSDictionary *query = @{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
                            (__bridge id)kSecAttrService:VPSKeyService,
                            (__bridge id)kSecAttrAccount:keyID ?: @"",
                            (__bridge id)kSecReturnData:@YES,
                            (__bridge id)kSecMatchLimit:(__bridge id)kSecMatchLimitOne};
    CFTypeRef result = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (status != errSecSuccess) {
        if (error) *error = [NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:@{NSLocalizedDescriptionKey:@"No se pudo leer la llave del Llavero."}];
        return nil;
    }
    return CFBridgingRelease(result);
}

- (NSURL *)exportKeyID:(NSString *)keyID error:(NSError **)error {
    NSData *data = [self dataForKeyID:keyID error:error];
    if (!data) return nil;
    NSString *name = @"llave-ssh";
    for (NSDictionary *item in [self keys]) if ([item[@"id"] isEqualToString:keyID]) name = item[@"name"];
    NSCharacterSet *unsafe = [[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_ "] invertedSet];
    name = [[name componentsSeparatedByCharactersInSet:unsafe] componentsJoinedByString:@""];
    NSString *directory = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/Exports"];
    NSError *directoryError = nil;
    [[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:@{NSFileProtectionKey:NSFileProtectionComplete} error:&directoryError];
    if (directoryError) { if (error) *error = directoryError; return nil; }
    if (!name.length) name = @"llave-ssh";
    NSString *path = [directory stringByAppendingPathComponent:[name stringByAppendingPathExtension:@"key"]];
    if ([[NSFileManager defaultManager] fileExistsAtPath:path]) {
        NSString *suffix = [[[NSUUID UUID] UUIDString] substringToIndex:8];
        NSString *filename = [NSString stringWithFormat:@"%@-%@.key", name, suffix];
        path = [directory stringByAppendingPathComponent:filename];
    }
    if (![data writeToFile:path options:NSDataWritingAtomic | NSDataWritingFileProtectionComplete error:error]) return nil;
    [[NSFileManager defaultManager] setAttributes:@{NSFilePosixPermissions:@0600, NSFileProtectionKey:NSFileProtectionComplete} ofItemAtPath:path error:NULL];
    return [NSURL fileURLWithPath:path];
}

- (BOOL)deleteKeyID:(NSString *)keyID error:(NSError **)error {
    if (![keyID isKindOfClass:[NSString class]] || !keyID.length) return NO;
    NSDictionary *query = @{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
                            (__bridge id)kSecAttrService:VPSKeyService,
                            (__bridge id)kSecAttrAccount:keyID};
    OSStatus status = SecItemDelete((__bridge CFDictionaryRef)query);
    if (status != errSecSuccess && status != errSecItemNotFound) {
        if (error) *error = [NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:@{NSLocalizedDescriptionKey:@"El Llavero no permitió eliminar la llave."}];
        return NO;
    }
    NSMutableArray *items = [[self keys] mutableCopy];
    NSIndexSet *matches = [items indexesOfObjectsPassingTest:^BOOL(NSDictionary *item, NSUInteger idx, BOOL *stop) { return [item[@"id"] isEqualToString:keyID]; }];
    [items removeObjectsAtIndexes:matches];
    [[NSUserDefaults standardUserDefaults] setObject:items forKey:VPSKeyMetadata];
    return YES;
}

@end
