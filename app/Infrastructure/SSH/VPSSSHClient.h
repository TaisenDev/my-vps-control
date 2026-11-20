#import <Foundation/Foundation.h>

extern NSInteger const VPSSSHHostKeyNotTrustedError;
extern NSString * const VPSSSHHostKeyLineUserInfoKey;
extern NSString * const VPSSSHHostKeyFingerprintUserInfoKey;

@interface VPSSSHClient : NSObject
+ (instancetype)sharedClient;
+ (void)cleanTemporarySecrets;
- (void)connectServer:(NSDictionary *)server completion:(void (^)(NSDictionary *metrics, NSError *error))completion;
- (void)performAction:(NSString *)action kind:(NSString *)kind target:(NSString *)target server:(NSDictionary *)server completion:(void (^)(NSDictionary *metrics, NSError *error))completion;
- (void)fetchContainerLogs:(NSString *)container server:(NSDictionary *)server completion:(void (^)(NSString *logs, NSError *error))completion;
@end
