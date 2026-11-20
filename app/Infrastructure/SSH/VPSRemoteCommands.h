#import <Foundation/Foundation.h>

extern NSString * const VPSMetricsCommand;
extern NSString * const VPSMetricsScript;
extern NSString * const VPSLogsFailureMarker;
NSString *VPSBuildActionScript(NSDictionary *request, NSError **error);
NSString *VPSBuildLogsScript(NSString *target, NSError **error);
