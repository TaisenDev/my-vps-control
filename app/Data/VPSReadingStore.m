#import "VPSReadingStore.h"
#import "VPSHealth.h"
#import "VPSProfile.h"
#import "VPSStore.h"
#import "VPSSSHClient.h"

NSString * const VPSReadingStoreDidChangeNotification = @"VPSReadingStoreDidChange";

@interface VPSReadingStore ()
@property (nonatomic, strong) NSMutableDictionary *readings;
@property (nonatomic, strong) NSMutableDictionary *failures;
@property (nonatomic, strong) NSMutableDictionary *requests;
@property (nonatomic, copy) NSString *path;
@property (nonatomic, readwrite) NSUInteger generation;
@end

@implementation VPSReadingStore

+ (instancetype)sharedStore {
    static VPSReadingStore *store;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ store = [VPSReadingStore new]; });
    return store;
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    NSString *cache = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject];
    _path = [cache stringByAppendingPathComponent:@"VPSReadings.v1.plist"];
    _readings = [[NSDictionary dictionaryWithContentsOfFile:_path] mutableCopy] ?: [NSMutableDictionary dictionary];
    _failures = [NSMutableDictionary dictionary];
    _requests = [NSMutableDictionary dictionary];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(pruneReadings:) name:VPSStoreDidChangeNotification object:nil];
    [self pruneReadings:nil];
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (NSDictionary *)entryIn:(NSDictionary *)entries forServer:(NSDictionary *)server {
    NSString *identifier = VPSProfileString(server[@"id"]);
    if (!identifier.length) return nil;
    NSDictionary *entry = entries[identifier];
    if (![entry isKindOfClass:[NSDictionary class]]) return nil;
    return [entry[@"identity"] isEqual:VPSProfileConnectionIdentity(server)] ? entry : nil;
}

- (NSDictionary *)metricsForServer:(NSDictionary *)server {
    return [self entryIn:self.readings forServer:server][@"metrics"];
}

- (NSError *)errorForServer:(NSDictionary *)server {
    return [self entryIn:self.failures forServer:server][@"error"];
}

- (BOOL)isRefreshingServer:(NSDictionary *)server {
    return [self entryIn:self.requests forServer:server] != nil;
}

- (void)refreshServer:(NSDictionary *)server force:(BOOL)force completion:(VPSReadingCompletion)completion {
    NSString *identifier = VPSProfileString(server[@"id"]);
    if (!identifier.length) return;
    NSDictionary *request = [self entryIn:self.requests forServer:server];
    if (request) {
        if (completion) [request[@"completions"] addObject:[completion copy]];
        return;
    }
    NSDictionary *cached = [self metricsForServer:server];
    if (!force && VPSReadingStateFor(cached[@"checkedAt"], [self errorForServer:server], [NSDate date]) == VPSReadingStateCurrent) {
        if (completion) completion(cached, nil);
        return;
    }

    NSMutableArray *completions = [NSMutableArray array];
    if (completion) [completions addObject:[completion copy]];
    request = @{@"identity":VPSProfileConnectionIdentity(server), @"completions":completions};
    self.requests[identifier] = request;
    NSUInteger generation = self.generation;
    [self publishChange];
    [[VPSSSHClient sharedClient] connectServer:server completion:^(NSDictionary *metrics, NSError *error) {
        if (self.requests[identifier] == request) [self.requests removeObjectForKey:identifier];
        if (self.generation == generation && [self isCurrentProfile:server]) {
            if (metrics && [self storeMetrics:metrics forServer:server]) {
                [self saveReadings];
            } else if (error) {
                self.failures[identifier] = @{@"identity":request[@"identity"], @"error":error};
            }
        }
        [self publishChange];
        for (VPSReadingCompletion callback in [completions copy]) callback(metrics, error);
    }];
}

- (BOOL)isCurrentProfile:(NSDictionary *)server {
    NSDictionary *current = [[VPSStore sharedStore] serverWithID:server[@"id"]];
    return current && [VPSProfileConnectionIdentity(current) isEqual:VPSProfileConnectionIdentity(server)];
}

- (void)recordMetrics:(NSDictionary *)metrics forServer:(NSDictionary *)server generation:(NSUInteger)generation {
    if (self.generation != generation || ![self isCurrentProfile:server] || ![self storeMetrics:metrics forServer:server]) return;
    [self saveReadings];
    [self publishChange];
}

- (BOOL)storeMetrics:(NSDictionary *)metrics forServer:(NSDictionary *)server {
    if (![metrics[@"checkedAt"] isKindOfClass:[NSDate class]]) return NO;
    NSMutableDictionary *snapshot = [metrics mutableCopy];
    [snapshot removeObjectForKey:@"actionResult"];
    self.readings[server[@"id"]] = @{@"identity":VPSProfileConnectionIdentity(server), @"metrics":snapshot};
    [self.failures removeObjectForKey:server[@"id"]];
    return YES;
}

- (void)clearReadings {
    self.generation++;
    [self.readings removeAllObjects];
    [self.failures removeAllObjects];
    [self.requests removeAllObjects];
    [self saveReadings];
    [self publishChange];
}

- (void)pruneReadings:(NSNotification *)notification {
    BOOL changed = NO;
    for (NSMutableDictionary *entries in @[self.readings, self.failures]) {
        for (NSString *identifier in [entries.allKeys copy]) {
            NSDictionary *profile = [[VPSStore sharedStore] serverWithID:identifier];
            if (![self entryIn:entries forServer:profile]) {
                [entries removeObjectForKey:identifier];
                changed = YES;
            }
        }
    }
    if (changed) {
        [self saveReadings];
        [self publishChange];
    }
}

- (void)saveReadings {
    if (!self.path) return;
    if (!self.readings.count) {
        [[NSFileManager defaultManager] removeItemAtPath:self.path error:NULL];
        return;
    }
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:self.readings format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
    [data writeToFile:self.path options:NSDataWritingAtomic | NSDataWritingFileProtectionComplete error:NULL];
}

- (void)publishChange {
    [[NSNotificationCenter defaultCenter] postNotificationName:VPSReadingStoreDidChangeNotification object:self];
}

@end
