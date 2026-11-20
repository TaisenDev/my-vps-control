#import "VPSAlertsController.h"
#import "VPSDetailController.h"
#import "VPSFleetSection.h"
#import "VPSPalette.h"
#import "VPSProfile.h"
#import "VPSReadingStore.h"
#import "VPSStatusCell.h"
#import "VPSStore.h"
#import "VPSSSHClient.h"

@interface VPSAlertEntry : NSObject
@property (nonatomic, copy) NSDictionary *profile;
@property (nonatomic, strong) VPSHealthIssue *issue;
@property (nonatomic, strong) NSDate *date;
@end
@implementation VPSAlertEntry
@end

@interface VPSAlertsController ()
@property (nonatomic, copy) NSArray<NSArray<VPSAlertEntry *> *> *sections;
@property (nonatomic, strong) NSDate *now;
@property (nonatomic) NSUInteger checkedCount;
@end

@implementation VPSAlertsController

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) self.title = @"Alertas";
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    VPSStyleTableView(self.tableView);
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 76.0;
    [self.tableView registerClass:[VPSStatusCell class] forCellReuseIdentifier:@"Status"];
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    for (NSString *name in @[VPSStoreDidChangeNotification, VPSReadingStoreDidChangeNotification, VPSHealthPreferencesDidChangeNotification, UIContentSizeCategoryDidChangeNotification]) {
        [center addObserver:self selector:@selector(reload:) name:name object:nil];
    }
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reload:nil];
}

- (void)reload:(NSNotification *)notification {
    self.now = [NSDate date];
    self.checkedCount = 0;
    NSMutableArray *connections = [NSMutableArray array];
    NSMutableArray *recent = [NSMutableArray array];
    NSMutableArray *saved = [NSMutableArray array];
    for (NSDictionary *profile in [[VPSStore sharedStore] servers]) {
        VPSFleetItem *item = [[VPSFleetItem alloc] initWithProfile:profile now:self.now];
        NSDate *date = item.metrics[@"checkedAt"];
        if (date) self.checkedCount++;
        if (item.error) {
            BOOL needsVerification = item.error.code == VPSSSHHostKeyNotTrustedError;
            NSString *title = needsVerification ? @"Huella pendiente" : @"Falló la última consulta";
            VPSHealthIssue *issue = [[VPSHealthIssue alloc] initWithSeverity:VPSSeverityAttention title:title detail:item.error.localizedDescription];
            [connections addObject:[self entryForProfile:profile issue:issue date:nil]];
        }
        NSMutableArray *destination = item.readingState == VPSReadingStateCurrent ? recent : saved;
        for (VPSHealthIssue *issue in item.issues) [destination addObject:[self entryForProfile:profile issue:issue date:date]];
    }
    self.sections = @[[self sortedEntries:connections], [self sortedEntries:recent], [self sortedEntries:saved]];
    NSUInteger total = connections.count + recent.count + saved.count;
    self.navigationController.tabBarItem.badgeValue = total ? [NSString stringWithFormat:@"%lu", (unsigned long)total] : nil;
    [self.tableView reloadData];
}

- (VPSAlertEntry *)entryForProfile:(NSDictionary *)profile issue:(VPSHealthIssue *)issue date:(NSDate *)date {
    VPSAlertEntry *entry = [VPSAlertEntry new];
    entry.profile = profile;
    entry.issue = issue;
    entry.date = date;
    return entry;
}

- (NSArray *)sortedEntries:(NSArray *)entries {
    return [entries sortedArrayUsingComparator:^NSComparisonResult(VPSAlertEntry *left, VPSAlertEntry *right) {
        if (left.issue.severity != right.issue.severity) return left.issue.severity > right.issue.severity ? NSOrderedAscending : NSOrderedDescending;
        if (left.date && right.date && ![left.date isEqual:right.date]) return [right.date compare:left.date];
        return [VPSProfileName(left.profile) localizedCaseInsensitiveCompare:VPSProfileName(right.profile)];
    }];
}

- (BOOL)hasEntries {
    for (NSArray *entries in self.sections) if (entries.count) return YES;
    return NO;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return [self hasEntries] ? self.sections.count : 1; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [self hasEntries] ? self.sections[section].count : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (![self hasEntries] || !self.sections[section].count) return nil;
    return @[@"Conexión SSH", @"Lecturas recientes", @"Lecturas guardadas"][section];
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return [self tableView:tableView titleForHeaderInSection:section].length ? 38.0 : 0.01;
}

- (CGFloat)tableView:(UITableView *)tableView heightForFooterInSection:(NSInteger)section {
    return [self tableView:tableView numberOfRowsInSection:section] ? 14.0 : 0.01;
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) VPSStyleSection((UITableViewHeaderFooterView *)view);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    VPSStatusCell *cell = [tableView dequeueReusableCellWithIdentifier:@"Status" forIndexPath:indexPath];
    if (![self hasEntries]) {
        NSString *title = self.checkedCount ? @"Sin avisos en las últimas lecturas" : @"Todavía no hay lecturas";
        NSString *detail = self.checkedCount ? @"Abre Servidores para consultar cada VPS o actualizar las verificadas." : @"Abre Servidores y elige una VPS para consultar espacio, memoria y servicios.";
        [cell showTitle:title detail:detail status:nil color:nil];
    } else {
        VPSAlertEntry *entry = self.sections[indexPath.section][indexPath.row];
        NSString *state = entry.issue.severity == VPSSeverityCritical ? @"Crítico" : @"Atención";
        NSMutableArray *details = [NSMutableArray arrayWithObject:VPSProfileName(entry.profile)];
        if (entry.date) [details addObject:VPSReadingAge(entry.date, self.now)];
        if (entry.issue.detail.length) [details addObject:entry.issue.detail];
        [cell showTitle:entry.issue.title detail:[details componentsJoinedByString:@" · "] status:state color:VPSSeverityColor(entry.issue.severity)];
    }
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (![self hasEntries]) {
        self.tabBarController.selectedIndex = 0;
        return;
    }
    VPSAlertEntry *entry = self.sections[indexPath.section][indexPath.row];
    [self.navigationController pushViewController:[[VPSDetailController alloc] initWithServer:entry.profile] animated:YES];
}

@end
