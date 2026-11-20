#import "VPSStore.h"
#import "VPSProfile.h"

NSString * const VPSStoreDidChangeNotification = @"VPSStoreDidChange";
static NSString * const VPSStoreKey = @"myVPSControl.servers.v1";

@implementation VPSStore

+ (instancetype)sharedStore {
    static VPSStore *store;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ store = [VPSStore new]; });
    return store;
}

- (NSArray *)servers {
    NSArray *saved = [[NSUserDefaults standardUserDefaults] arrayForKey:VPSStoreKey];
    NSPredicate *validProfile = [NSPredicate predicateWithBlock:^BOOL(id item, NSDictionary *bindings) {
        return [item isKindOfClass:[NSDictionary class]] && VPSProfileString(item[@"id"]).length > 0;
    }];
    return [saved filteredArrayUsingPredicate:validProfile] ?: @[];
}

- (NSDictionary *)serverWithID:(NSString *)serverID {
    for (NSDictionary *server in [self servers]) {
        if ([server[@"id"] isEqual:serverID]) return server;
    }
    return nil;
}

- (void)saveServer:(NSDictionary *)server {
    if (VPSProfileString(server[@"id"]).length == 0) return;
    NSMutableArray *items = [[self servers] mutableCopy];
    NSUInteger index = [items indexOfObjectPassingTest:^BOOL(NSDictionary *item, NSUInteger idx, BOOL *stop) {
        return [item[@"id"] isEqual:server[@"id"]];
    }];
    if (index == NSNotFound) [items addObject:server];
    else [items replaceObjectAtIndex:index withObject:server];
    [self writeProfiles:items];
}

- (void)deleteServerWithID:(NSString *)serverID {
    NSMutableArray *items = [[self servers] mutableCopy];
    NSDictionary *server = [self serverWithID:serverID];
    if (!server) return;
    [items removeObject:server];
    [self writeProfiles:items];
}

- (void)writeProfiles:(NSArray *)items {
    [[NSUserDefaults standardUserDefaults] setObject:items forKey:VPSStoreKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:VPSStoreDidChangeNotification object:self];
}

@end
