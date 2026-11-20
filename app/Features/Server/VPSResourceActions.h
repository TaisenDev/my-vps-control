#import <UIKit/UIKit.h>

@interface VPSResourceActions : NSObject
- (instancetype)initWithPresenter:(UIViewController *)presenter;
- (void)showForKind:(NSString *)kind target:(NSString *)target active:(BOOL)active
             server:(NSDictionary *)server anchor:(UIView *)anchor;
@end
