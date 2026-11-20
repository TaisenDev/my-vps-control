#import "VPSKeyImport.h"

static BOOL VPSIsPrivateKeyCandidate(NSString *name) {
    NSString *filename = name.lowercaseString;
    if (!filename.length || [filename hasPrefix:@"."] || [filename hasPrefix:@"known_hosts"]) return NO;
    if ([@[@"config", @"authorized_keys"] containsObject:filename]) return NO;
    NSString *extension = filename.pathExtension;
    if ([extension isEqual:@"pem"] || [extension isEqual:@"key"]) return YES;
    if ([filename hasPrefix:@"id_"] && [@[@"rsa", @"dsa", @"ecdsa", @"ed25519"] containsObject:extension]) return YES;
    return extension.length == 0;
}

NSArray<NSURL *> *VPSKeyImportCandidates(void) {
    NSString *documents = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    if (!documents.length) return @[];
    NSFileManager *manager = [NSFileManager defaultManager];
    NSMutableArray *candidates = [NSMutableArray array];
    for (NSString *folder in @[[documents stringByAppendingPathComponent:@"Imports"], documents]) {
        NSArray *files = [[manager contentsOfDirectoryAtPath:folder error:NULL] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
        for (NSString *name in files) {
            if (!VPSIsPrivateKeyCandidate(name)) continue;
            NSString *path = [folder stringByAppendingPathComponent:name];
            NSDictionary *attributes = [manager attributesOfItemAtPath:path error:NULL];
            if ([attributes[NSFileType] isEqual:NSFileTypeRegular]) [candidates addObject:[NSURL fileURLWithPath:path]];
        }
    }
    return candidates;
}
