#import <Foundation/Foundation.h>
#import "VPSHealth.h"

typedef NS_ENUM(NSInteger, VPSFleetMode) {
    VPSFleetModePriority,
    VPSFleetModeGroups,
    VPSFleetModeFavorites
};

@interface VPSFleetItem : NSObject
@property (nonatomic, copy, readonly) NSDictionary *profile;
@property (nonatomic, copy, readonly) NSDictionary *metrics;
@property (nonatomic, strong, readonly) NSError *error;
@property (nonatomic, readonly) VPSReadingState readingState;
@property (nonatomic, copy, readonly) NSArray<VPSHealthIssue *> *issues;
@property (nonatomic, readonly) BOOL refreshing;
@property (nonatomic, readonly) BOOL favorite;
- (instancetype)initWithProfile:(NSDictionary *)profile now:(NSDate *)now;
- (VPSSeverity)severity;
- (NSString *)status;
- (NSString *)detailAt:(NSDate *)now;
@end

@interface VPSFleetSection : NSObject
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSArray<VPSFleetItem *> *items;
+ (NSArray<VPSFleetSection *> *)sectionsForItems:(NSArray<VPSFleetItem *> *)items mode:(VPSFleetMode)mode;
@end
