#import "VPSFleetSection.h"
#import "VPSProfile.h"
#import "VPSReadingStore.h"

@implementation VPSFleetItem

- (instancetype)initWithProfile:(NSDictionary *)profile now:(NSDate *)now {
    self = [super init];
    if (self) {
        VPSReadingStore *readings = [VPSReadingStore sharedStore];
        _profile = [profile copy];
        _metrics = [[readings metricsForServer:profile] copy];
        _error = [readings errorForServer:profile];
        _readingState = VPSReadingStateFor(_metrics[@"checkedAt"], _error, now);
        _refreshing = [readings isRefreshingServer:profile];
        _favorite = [profile[@"favorite"] boolValue];
        _issues = VPSHealthIssues(_metrics, VPSDiskThreshold(), VPSMemoryThreshold());
    }
    return self;
}

- (VPSSeverity)severity {
    if (self.readingState == VPSReadingStateFailed) return VPSSeverityAttention;
    return self.issues.firstObject.severity;
}

- (NSString *)status {
    if (self.refreshing) return @"Consultando";
    if (self.readingState == VPSReadingStateFailed) return @"Consulta fallida";
    if (self.readingState == VPSReadingStateUnchecked) return @"Por consultar";
    if (self.issues.count) {
        NSString *plural = self.issues.count == 1 ? @"aviso" : @"avisos";
        return [NSString stringWithFormat:@"%lu %@", (unsigned long)self.issues.count, plural];
    }
    if (self.readingState == VPSReadingStateStale) return @"Lectura guardada";
    return @"Sin avisos";
}

- (NSString *)detailAt:(NSDate *)now {
    NSMutableArray *parts = [NSMutableArray array];
    if (self.favorite) [parts addObject:@"Favorito"];
    [parts addObject:VPSProfileGroup(self.profile)];
    NSDate *date = self.metrics[@"checkedAt"];
    if (date) [parts addObject:VPSReadingAge(date, now)];
    NSInteger disk = VPSDiskPercent(self.metrics);
    NSInteger memory = VPSMemoryPercent(self.metrics);
    if (disk >= 0) [parts addObject:[NSString stringWithFormat:@"Disco %ld%%", (long)disk]];
    if (memory >= 0) [parts addObject:[NSString stringWithFormat:@"RAM %ld%%", (long)memory]];
    if (!date) [parts addObject:VPSProfileAddress(self.profile)];
    return [parts componentsJoinedByString:@" · "];
}

@end

@interface VPSFleetSection ()
- (instancetype)initWithTitle:(NSString *)title items:(NSArray<VPSFleetItem *> *)items;
@end

@implementation VPSFleetSection

- (instancetype)initWithTitle:(NSString *)title items:(NSArray<VPSFleetItem *> *)items {
    self = [super init];
    if (self) {
        _title = [title copy];
        _items = [items copy];
    }
    return self;
}

static NSInteger VPSFleetRank(VPSFleetItem *item) {
    if (item.readingState == VPSReadingStateCurrent && item.severity == VPSSeverityCritical) return 0;
    if (item.readingState == VPSReadingStateFailed) return 1;
    if (item.severity != VPSSeverityNone) return 2;
    if (item.readingState == VPSReadingStateUnchecked) return 3;
    if (item.readingState == VPSReadingStateStale) return 4;
    return 5;
}

+ (NSArray<VPSFleetSection *> *)sectionsForItems:(NSArray<VPSFleetItem *> *)items mode:(VPSFleetMode)mode {
    NSMutableDictionary<NSString *, NSMutableArray *> *buckets = [NSMutableDictionary dictionary];
    NSArray *orderedItems = [items sortedArrayUsingComparator:^NSComparisonResult(VPSFleetItem *left, VPSFleetItem *right) {
        NSInteger leftRank = VPSFleetRank(left);
        NSInteger rightRank = VPSFleetRank(right);
        if (leftRank != rightRank) return leftRank < rightRank ? NSOrderedAscending : NSOrderedDescending;
        if (left.favorite != right.favorite) return left.favorite ? NSOrderedAscending : NSOrderedDescending;
        return [VPSProfileName(left.profile) localizedCaseInsensitiveCompare:VPSProfileName(right.profile)];
    }];

    NSArray *priorities = @[@"Requieren atención", @"Por consultar", @"Últimas lecturas"];
    for (VPSFleetItem *item in orderedItems) {
        if (mode == VPSFleetModeFavorites && !item.favorite) continue;
        NSString *bucket = VPSProfileGroup(item.profile);
        if (mode != VPSFleetModeGroups) {
            NSInteger rank = VPSFleetRank(item);
            bucket = priorities[rank < 3 ? 0 : (rank == 3 ? 1 : 2)];
        }
        if (!buckets[bucket]) buckets[bucket] = [NSMutableArray array];
        [buckets[bucket] addObject:item];
    }
    NSArray *keys = mode == VPSFleetModeGroups ? [buckets.allKeys sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)] : priorities;
    NSMutableArray *sections = [NSMutableArray array];
    for (NSString *key in keys) {
        NSArray *group = buckets[key];
        if (group.count) [sections addObject:[[self alloc] initWithTitle:key items:group]];
    }
    return sections;
}

@end
