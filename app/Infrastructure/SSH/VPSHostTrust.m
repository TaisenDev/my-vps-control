#import "VPSHostTrust.h"
#import "VPSSSHClient.h"
#import "VPSSSHError.h"
#import "VPSProcess.h"
#import <CommonCrypto/CommonDigest.h>
#import <errno.h>
static NSString *VPSFingerprintForLine(NSString *line) {
    NSArray *parts = [line componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSMutableArray *fields = [NSMutableArray array];
    for (NSString *part in parts) if (part.length) [fields addObject:part];
    if (fields.count < 3) return nil;
    NSData *blob = [[NSData alloc] initWithBase64EncodedString:fields[2] options:0];
    if (!blob.length) return nil;
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(blob.bytes, (CC_LONG)blob.length, digest);
    NSData *hash = [NSData dataWithBytes:digest length:sizeof(digest)];
    NSString *base64 = [hash base64EncodedStringWithOptions:0];
    while ([base64 hasSuffix:@"="]) base64 = [base64 substringToIndex:base64.length - 1];
    return [@"SHA256:" stringByAppendingString:base64];
}

NSString *VPSHostKeyMatchingFingerprint(NSString *lines, NSString *fingerprint) {
    if (!fingerprint.length) return nil;
    for (NSString *line in [lines componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        if ([VPSFingerprintForLine(line) isEqual:fingerprint]) return line;
    }
    return nil;
}

NSDictionary *VPSScanHostKey(NSString *host, NSString *port, NSError **error) {
    NSDictionary *process = VPSRunProcess(@"/usr/bin/ssh-keyscan", @[@"-T", @"5", @"-p", port, host], nil, 12.0, error);
    if (!process) return nil;
    NSArray *rawLines = [process[@"stdout"] componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    for (NSString *rawLine in rawLines) {
        NSString *line = [rawLine stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (!line.length || [line hasPrefix:@"#"]) continue;
        NSString *fingerprint = VPSFingerprintForLine(line);
        if (fingerprint) return @{VPSSSHHostKeyLineUserInfoKey:line, VPSSSHHostKeyFingerprintUserInfoKey:fingerprint};
    }
    if (error) *error = VPSMakeError(ENOENT, @"No se pudo obtener la huella SSH. Revisa el host, el puerto y la red.");
    return nil;
}
