#import <Foundation/Foundation.h>

NSDictionary *VPSRunProcess(NSString *executable, NSArray *arguments,
                            NSData *input, NSTimeInterval timeout, NSError **error);
