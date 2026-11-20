#import "VPSAppDelegate.h"
#import "VPSPalette.h"
#import "VPSTabIcon.h"
#import "VPSServersController.h"
#import "VPSAlertsController.h"
#import "VPSSettingsController.h"
#import "VPSSSHClient.h"

@implementation VPSAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    [VPSSSHClient cleanTemporarySecrets];

    NSArray *controllers = @[[VPSServersController new], [VPSAlertsController new], [VPSSettingsController new]];
    NSMutableArray *navigationControllers = [NSMutableArray arrayWithCapacity:controllers.count];
    for (NSUInteger index = 0; index < controllers.count; index++) {
        UIViewController *controller = controllers[index];
        UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:controller];
        VPSStyleNavigation(navigation);
        navigation.tabBarItem = [[UITabBarItem alloc] initWithTitle:controller.title image:VPSTabIcon(index) tag:index];
        [navigation.tabBarItem setTitleTextAttributes:@{NSForegroundColorAttributeName:VPSMutedColor()} forState:UIControlStateNormal];
        [navigation.tabBarItem setTitleTextAttributes:@{NSForegroundColorAttributeName:VPSAccentColor()} forState:UIControlStateSelected];
        [navigationControllers addObject:navigation];
    }

    UITabBarController *tabs = [UITabBarController new];
    tabs.viewControllers = navigationControllers;
    tabs.tabBar.barStyle = UIBarStyleBlack;
    tabs.tabBar.barTintColor = VPSHeaderColor();
    tabs.tabBar.tintColor = VPSAccentColor();
    tabs.tabBar.translucent = NO;

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = VPSBackgroundColor();
    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
    return YES;
}

@end
