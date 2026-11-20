#import <UIKit/UIKit.h>
#import "VPSHealth.h"

UIColor *VPSBackgroundColor(void);
UIColor *VPSSurfaceColor(void);
UIColor *VPSHeaderColor(void);
UIColor *VPSAccentColor(void);
UIColor *VPSTextColor(void);
UIColor *VPSMutedColor(void);
UIColor *VPSSeparatorColor(void);
UIColor *VPSHealthyColor(void);
UIColor *VPSWarningColor(void);
UIColor *VPSCriticalColor(void);
UIColor *VPSSeverityColor(VPSSeverity severity);

void VPSStyleNavigation(UINavigationController *navigation);
void VPSStyleTableView(UITableView *tableView);
void VPSStyleCell(UITableViewCell *cell);
void VPSStyleSection(UITableViewHeaderFooterView *view);
UIView *VPSSectionHeaderView(NSString *title, CGFloat width);
UIView *VPSSectionFooterView(NSString *title, CGFloat width, CGFloat height);
