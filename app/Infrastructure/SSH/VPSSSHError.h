#import <Foundation/Foundation.h>

extern NSString * const VPSSSHErrorDomain;
NSError *VPSMakeError(NSInteger code, NSString *message);
