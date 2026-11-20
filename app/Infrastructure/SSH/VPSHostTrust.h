#import <Foundation/Foundation.h>

NSDictionary *VPSScanHostKey(NSString *host, NSString *port, NSError **error);
NSString *VPSHostKeyMatchingFingerprint(NSString *lines, NSString *fingerprint);
