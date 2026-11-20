#import <Foundation/Foundation.h>

extern NSString * const VPSStoreDidChangeNotification;

@interface VPSStore : NSObject
+ (instancetype)sharedStore;
- (NSArray *)servers;
- (NSDictionary *)serverWithID:(NSString *)serverID;
- (void)saveServer:(NSDictionary *)server;
- (void)deleteServerWithID:(NSString *)serverID;
@end
