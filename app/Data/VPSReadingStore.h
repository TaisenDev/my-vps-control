#import <Foundation/Foundation.h>

extern NSString * const VPSReadingStoreDidChangeNotification;

typedef void (^VPSReadingCompletion)(NSDictionary *metrics, NSError *error);

// UI-facing methods and callbacks run on the main thread.
@interface VPSReadingStore : NSObject
@property (nonatomic, readonly) NSUInteger generation;
+ (instancetype)sharedStore;
- (NSDictionary *)metricsForServer:(NSDictionary *)server;
- (NSError *)errorForServer:(NSDictionary *)server;
- (BOOL)isRefreshingServer:(NSDictionary *)server;
- (void)refreshServer:(NSDictionary *)server force:(BOOL)force completion:(VPSReadingCompletion)completion;
- (void)recordMetrics:(NSDictionary *)metrics forServer:(NSDictionary *)server generation:(NSUInteger)generation;
- (void)clearReadings;
@end
