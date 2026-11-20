#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, VPSSeverity) {
    VPSSeverityNone,
    VPSSeverityAttention,
    VPSSeverityCritical
};

typedef NS_ENUM(NSInteger, VPSReadingState) {
    VPSReadingStateUnchecked,
    VPSReadingStateCurrent,
    VPSReadingStateStale,
    VPSReadingStateFailed
};

extern NSTimeInterval const VPSReadingFreshWindow;
extern NSString * const VPSHealthPreferencesDidChangeNotification;
extern NSInteger const VPSDefaultDiskThreshold;
extern NSInteger const VPSDefaultMemoryThreshold;

@interface VPSHealthIssue : NSObject
@property (nonatomic, readonly) VPSSeverity severity;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *detail;
- (instancetype)initWithSeverity:(VPSSeverity)severity title:(NSString *)title detail:(NSString *)detail;
@end

NSInteger VPSDiskThreshold(void);
NSInteger VPSMemoryThreshold(void);
void VPSSetDiskThreshold(NSInteger threshold);
void VPSSetMemoryThreshold(NSInteger threshold);
NSInteger VPSCriticalThreshold(NSInteger warningThreshold);
NSInteger VPSDiskPercent(NSDictionary *metrics);
NSInteger VPSMemoryPercent(NSDictionary *metrics);
NSArray<VPSHealthIssue *> *VPSHealthIssues(NSDictionary *metrics, NSInteger diskThreshold, NSInteger memoryThreshold);
BOOL VPSContainerIsRunning(NSString *status);
BOOL VPSServiceIsActive(NSString *state);
NSArray *VPSInventoryItems(NSDictionary *metrics, NSString *key);
VPSReadingState VPSReadingStateFor(NSDate *checkedAt, NSError *error, NSDate *now);
NSString *VPSReadingAge(NSDate *checkedAt, NSDate *now);
NSString *VPSBytes(long long bytes);
NSString *VPSUptime(NSNumber *seconds);
