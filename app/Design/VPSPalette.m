#import "VPSPalette.h"

static UIColor *VPSColor(CGFloat red, CGFloat green, CGFloat blue) {
    return [UIColor colorWithRed:red / 255.0 green:green / 255.0 blue:blue / 255.0 alpha:1.0];
}

UIColor *VPSBackgroundColor(void) { return VPSColor(13, 22, 27); }
UIColor *VPSSurfaceColor(void) { return VPSColor(24, 37, 44); }
UIColor *VPSHeaderColor(void) { return VPSColor(16, 28, 34); }
UIColor *VPSAccentColor(void) { return VPSColor(119, 224, 207); }
UIColor *VPSTextColor(void) { return VPSColor(239, 247, 247); }
UIColor *VPSMutedColor(void) { return VPSColor(170, 192, 197); }
UIColor *VPSSeparatorColor(void) { return VPSColor(56, 77, 86); }
UIColor *VPSHealthyColor(void) { return VPSColor(139, 217, 161); }
UIColor *VPSWarningColor(void) { return VPSColor(255, 204, 114); }
UIColor *VPSCriticalColor(void) { return VPSColor(255, 164, 155); }

UIColor *VPSSeverityColor(VPSSeverity severity) {
    if (severity == VPSSeverityCritical) return VPSCriticalColor();
    if (severity == VPSSeverityAttention) return VPSWarningColor();
    return VPSMutedColor();
}

void VPSStyleNavigation(UINavigationController *navigation) {
    navigation.navigationBar.barStyle = UIBarStyleBlack;
    navigation.navigationBar.barTintColor = VPSHeaderColor();
    navigation.navigationBar.tintColor = VPSAccentColor();
    navigation.navigationBar.translucent = NO;
    navigation.navigationBar.titleTextAttributes = @{NSForegroundColorAttributeName:VPSTextColor()};
}

void VPSStyleTableView(UITableView *tableView) {
    tableView.backgroundColor = VPSBackgroundColor();
    tableView.separatorColor = VPSSeparatorColor();
    tableView.tintColor = VPSAccentColor();
    tableView.tableFooterView = [UIView new];
}

void VPSStyleCell(UITableViewCell *cell) {
    cell.backgroundColor = VPSSurfaceColor();
    cell.textLabel.textColor = VPSTextColor();
    cell.detailTextLabel.textColor = VPSMutedColor();
    cell.textLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    cell.detailTextLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    if (!cell.selectedBackgroundView) {
        UIView *selected = [UIView new];
        selected.backgroundColor = VPSColor(36, 57, 62);
        cell.selectedBackgroundView = selected;
    }
}

void VPSStyleSection(UITableViewHeaderFooterView *view) {
    view.contentView.backgroundColor = VPSBackgroundColor();
    view.textLabel.textColor = VPSMutedColor();
}

UIView *VPSSectionHeaderView(NSString *title, CGFloat width) {
    if (!title.length) return nil;
    UIView *view = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 40)];
    view.backgroundColor = VPSBackgroundColor();
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectInset(view.bounds, 18.0, 4.0)];
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    label.text = title;
    label.textColor = VPSMutedColor();
    label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    label.accessibilityTraits |= UIAccessibilityTraitHeader;
    [view addSubview:label];
    return view;
}

UIView *VPSSectionFooterView(NSString *title, CGFloat width, CGFloat height) {
    if (!title.length) return nil;
    UIView *view = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, height)];
    view.backgroundColor = VPSBackgroundColor();
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectInset(view.bounds, 18.0, 4.0)];
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    label.text = title;
    label.textColor = VPSMutedColor();
    label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    label.numberOfLines = 0;
    [view addSubview:label];
    return view;
}
