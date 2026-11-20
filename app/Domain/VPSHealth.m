#import "VPSHealth.h"

NSTimeInterval const VPSReadingFreshWindow = 60.0;
NSString * const VPSHealthPreferencesDidChangeNotification = @"VPSHealthPreferencesDidChange";
NSInteger const VPSDefaultDiskThreshold = 80;
NSInteger const VPSDefaultMemoryThreshold = 85;
static NSString * const VPSDiskThresholdKey = @"myVPSControl.health.disk.v1";
static NSString * const VPSMemoryThresholdKey = @"myVPSControl.health.memory.v1";

@implementation VPSHealthIssue

- (instancetype)initWithSeverity:(VPSSeverity)severity title:(NSString *)title detail:(NSString *)detail {
    self = [super init];
    if (self) {
        _severity = severity;
        _title = [title copy];
        _detail = [detail copy];
    }
    return self;
}

@end

static NSInteger VPSClampedThreshold(NSInteger threshold) {
    return MIN((NSInteger)90, MAX((NSInteger)60, threshold));
}

static NSInteger VPSGetThreshold(NSString *key, NSInteger fallback) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (![defaults objectForKey:key]) return fallback;
    return VPSClampedThreshold([defaults integerForKey:key]);
}

static void VPSSetThreshold(NSString *key, NSInteger threshold) {
    [[NSUserDefaults standardUserDefaults] setInteger:VPSClampedThreshold(threshold) forKey:key];
    [[NSNotificationCenter defaultCenter] postNotificationName:VPSHealthPreferencesDidChangeNotification object:nil];
}

NSInteger VPSDiskThreshold(void) { return VPSGetThreshold(VPSDiskThresholdKey, VPSDefaultDiskThreshold); }
NSInteger VPSMemoryThreshold(void) { return VPSGetThreshold(VPSMemoryThresholdKey, VPSDefaultMemoryThreshold); }
void VPSSetDiskThreshold(NSInteger threshold) { VPSSetThreshold(VPSDiskThresholdKey, threshold); }
void VPSSetMemoryThreshold(NSInteger threshold) { VPSSetThreshold(VPSMemoryThresholdKey, threshold); }
NSInteger VPSCriticalThreshold(NSInteger warningThreshold) { return MIN((NSInteger)98, VPSClampedThreshold(warningThreshold) + 10); }

static NSInteger VPSRatioPercent(id used, id total) {
    if (![used isKindOfClass:[NSNumber class]] || ![total isKindOfClass:[NSNumber class]]) return -1;
    double usedBytes = [used doubleValue];
    double totalBytes = [total doubleValue];
    if (usedBytes < 0 || totalBytes <= 0) return -1;
    return (NSInteger)MIN(100.0, MAX(0.0, (100.0 * usedBytes / totalBytes) + 0.5));
}

NSInteger VPSDiskPercent(NSDictionary *metrics) {
    id rawPercent = metrics[@"diskPercent"];
    if ([rawPercent isKindOfClass:[NSString class]]) {
        NSScanner *scanner = [NSScanner scannerWithString:rawPercent];
        NSInteger percent = 0;
        if ([scanner scanInteger:&percent] && [scanner scanString:@"%" intoString:NULL] && scanner.isAtEnd && percent >= 0) {
            return MIN((NSInteger)100, percent);
        }
    }
    return VPSRatioPercent(metrics[@"diskUsed"], metrics[@"diskTotal"]);
}

NSInteger VPSMemoryPercent(NSDictionary *metrics) {
    return VPSRatioPercent(metrics[@"memoryUsed"], metrics[@"memoryTotal"]);
}

static void VPSAddPressure(NSMutableArray *issues, NSInteger percent, NSInteger warning, NSString *name, NSString *recovery) {
    if (percent < warning) return;
    VPSSeverity severity = percent >= VPSCriticalThreshold(warning) ? VPSSeverityCritical : VPSSeverityAttention;
    NSString *title = [NSString stringWithFormat:@"%@ al %ld%%", name, (long)percent];
    [issues addObject:[[VPSHealthIssue alloc] initWithSeverity:severity title:title detail:recovery]];
}

BOOL VPSContainerIsRunning(NSString *status) {
    NSString *normalized = status.lowercaseString;
    return [normalized hasPrefix:@"up "] || [normalized isEqualToString:@"up"]
        || [normalized hasPrefix:@"restarting"] || [normalized isEqualToString:@"running"];
}

BOOL VPSServiceIsActive(NSString *state) {
    return [state isEqualToString:@"active"] || [state isEqualToString:@"running"];
}

NSArray *VPSInventoryItems(NSDictionary *metrics, NSString *key) {
    id items = metrics[key];
    return [items isKindOfClass:[NSArray class]] ? items : @[];
}

NSArray<VPSHealthIssue *> *VPSHealthIssues(NSDictionary *metrics, NSInteger diskThreshold, NSInteger memoryThreshold) {
    if (!metrics) return @[];
    NSMutableArray *issues = [NSMutableArray array];
    VPSAddPressure(issues, VPSDiskPercent(metrics), diskThreshold, @"Disco raíz", @"Revisa el espacio libre de la partición raíz.");
    VPSAddPressure(issues, VPSMemoryPercent(metrics), memoryThreshold, @"Memoria", @"Revisa qué procesos están consumiendo memoria.");

    for (NSDictionary *container in VPSInventoryItems(metrics, @"containers")) {
        NSString *status = [container[@"status"] lowercaseString];
        if ([status containsString:@"(unhealthy)"] || [status hasPrefix:@"restarting"] || [status hasPrefix:@"dead"]) {
            NSString *detail = [status hasPrefix:@"restarting"] ? @"El contenedor se está reiniciando." : @"El contenedor reportó un problema de salud.";
            [issues addObject:[[VPSHealthIssue alloc] initWithSeverity:VPSSeverityCritical title:container[@"name"] detail:detail]];
        }
    }

    for (NSString *group in @[@"applicationServices", @"systemServices"]) {
        for (NSDictionary *service in VPSInventoryItems(metrics, group)) {
            if (![service[@"state"] isEqualToString:@"failed"]) continue;
            NSString *detail = [group isEqualToString:@"systemServices"] ? @"La unidad del sistema está en estado failed." : @"El servicio de aplicación está en estado failed.";
            [issues addObject:[[VPSHealthIssue alloc] initWithSeverity:VPSSeverityCritical title:service[@"name"] detail:detail]];
        }
    }

    if ([metrics[@"docker"] isEqualToString:@"permission"]) {
        [issues addObject:[[VPSHealthIssue alloc] initWithSeverity:VPSSeverityAttention title:@"Docker inaccesible" detail:@"Revisa los permisos del usuario SSH para consultar contenedores."]];
    }
    if ([metrics[@"servicesState"] isEqualToString:@"unavailable"]) {
        [issues addObject:[[VPSHealthIssue alloc] initWithSeverity:VPSSeverityAttention title:@"Inventario systemd no disponible" detail:@"Comprueba si systemd está activo y accesible para el perfil SSH."]];
    }
    return [issues sortedArrayUsingComparator:^NSComparisonResult(VPSHealthIssue *left, VPSHealthIssue *right) {
        if (left.severity != right.severity) return left.severity > right.severity ? NSOrderedAscending : NSOrderedDescending;
        return [left.title localizedCaseInsensitiveCompare:right.title];
    }];
}

VPSReadingState VPSReadingStateFor(NSDate *checkedAt, NSError *error, NSDate *now) {
    if (error) return VPSReadingStateFailed;
    if (!checkedAt) return VPSReadingStateUnchecked;
    return [now timeIntervalSinceDate:checkedAt] >= VPSReadingFreshWindow ? VPSReadingStateStale : VPSReadingStateCurrent;
}

NSString *VPSReadingAge(NSDate *checkedAt, NSDate *now) {
    if (!checkedAt) return @"Sin lectura";
    NSTimeInterval age = MAX(0.0, [now timeIntervalSinceDate:checkedAt]);
    if (age < 60) return @"Ahora";
    if (age < 3600) return [NSString stringWithFormat:@"Hace %ld min", (long)(age / 60)];
    if (age < 86400) return [NSString stringWithFormat:@"Hace %ld h", (long)(age / 3600)];
    return [NSString stringWithFormat:@"Hace %ld d", (long)(age / 86400)];
}

NSString *VPSBytes(long long bytes) {
    double amount = (double)bytes;
    NSArray *units = @[@"B", @"KiB", @"MiB", @"GiB", @"TiB"];
    NSUInteger unit = 0;
    while (amount >= 1024.0 && unit + 1 < units.count) { amount /= 1024.0; unit++; }
    return [NSString stringWithFormat:@"%.1f %@", amount, units[unit]];
}

NSString *VPSUptime(NSNumber *seconds) {
    if (!seconds || seconds.longLongValue < 0) return @"Sin datos";
    long long elapsed = seconds.longLongValue;
    long long days = elapsed / 86400;
    long long hours = (elapsed % 86400) / 3600;
    long long minutes = (elapsed % 3600) / 60;
    if (days) return [NSString stringWithFormat:@"%lld d · %lld h", days, hours];
    if (hours) return [NSString stringWithFormat:@"%lld h · %lld min", hours, minutes];
    return [NSString stringWithFormat:@"%lld min", minutes];
}
