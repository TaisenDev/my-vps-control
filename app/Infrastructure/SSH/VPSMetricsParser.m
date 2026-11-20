#import "VPSMetricsParser.h"

NSDictionary *VPSParseMetrics(NSString *output) {
    NSMutableDictionary *metrics = [NSMutableDictionary dictionary];
    NSMutableArray *containers = [NSMutableArray array];
    NSMutableArray *systemServices = [NSMutableArray array];
    NSMutableArray *applicationServices = [NSMutableArray array];
    for (NSString *line in [output componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSArray *fields = [line componentsSeparatedByString:@"|"];
        if (fields.count < 3 || ![fields[0] isEqualToString:@"VPSC1"]) continue;
        NSString *key = fields[1];
        if ([key isEqualToString:@"container"] && fields.count >= 4) {
            [containers addObject:@{@"name":fields[2], @"status":fields[3]}];
        } else if ([key isEqualToString:@"service"] && fields.count >= 5) {
            NSDictionary *service = @{@"name":fields[3], @"state":fields[4]};
            if ([fields[2] isEqualToString:@"system"]) [systemServices addObject:service];
            else [applicationServices addObject:service];
        } else if ([key isEqualToString:@"memory"] && fields.count >= 4) {
            metrics[@"memoryUsed"] = @([fields[2] longLongValue]);
            metrics[@"memoryTotal"] = @([fields[3] longLongValue]);
        } else if ([key isEqualToString:@"disk"] && fields.count >= 5) {
            metrics[@"diskUsed"] = @([fields[2] longLongValue]);
            metrics[@"diskTotal"] = @([fields[3] longLongValue]);
            metrics[@"diskPercent"] = fields[4];
        } else if ([key isEqualToString:@"load"]) {
            metrics[@"load"] = fields[2];
        } else if ([key isEqualToString:@"uptime"]) {
            metrics[@"uptime"] = @([fields[2] longLongValue]);
        } else if ([key isEqualToString:@"hostname"]) {
            metrics[@"hostname"] = fields[2];
        } else if ([key isEqualToString:@"docker"]) {
            metrics[@"docker"] = fields[2];
        } else if ([key isEqualToString:@"services"]) {
            metrics[@"servicesState"] = fields[2];
        } else if ([key isEqualToString:@"action"] && fields.count >= 4) {
            metrics[@"actionResult"] = @{ @"kind":fields[2], @"state":fields[3] };
        }
    }
    metrics[@"containers"] = containers;
    metrics[@"systemServices"] = systemServices;
    metrics[@"applicationServices"] = applicationServices;
    if (!metrics[@"hostname"] || !metrics[@"load"] || !metrics[@"memoryTotal"] || !metrics[@"diskTotal"]) return nil;
    metrics[@"checkedAt"] = [NSDate date];
    return metrics;
}
