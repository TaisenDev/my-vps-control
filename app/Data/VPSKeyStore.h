#import <Foundation/Foundation.h>

@interface VPSKeyStore : NSObject
+ (instancetype)sharedStore;
- (NSArray *)keys;
- (NSString *)importKeyAtURL:(NSURL *)url error:(NSError **)error;
- (NSData *)dataForKeyID:(NSString *)keyID error:(NSError **)error;
- (NSURL *)exportKeyID:(NSString *)keyID error:(NSError **)error;
- (BOOL)deleteKeyID:(NSString *)keyID error:(NSError **)error;
@end
