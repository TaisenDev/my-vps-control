#import <Foundation/Foundation.h>

NSString *VPSProfileString(id value);
NSString *VPSProfileName(NSDictionary *profile);
NSString *VPSProfileGroup(NSDictionary *profile);
NSString *VPSProfileAddress(NSDictionary *profile);
NSString *VPSProfilePort(NSDictionary *profile);
BOOL VPSProfileHasHostPin(NSDictionary *profile);
BOOL VPSProfileConnectionIsValid(NSDictionary *profile);
NSDictionary *VPSProfileConnectionIdentity(NSDictionary *profile);
