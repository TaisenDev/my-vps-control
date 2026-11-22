#import "VPSServersController.h"
#import "VPSDetailController.h"
#import "VPSFleetSection.h"
#import "VPSPalette.h"
#import "VPSProfile.h"
#import "VPSProfileController.h"
#import "VPSReadingStore.h"
#import "VPSStatusCell.h"
#import "VPSStore.h"

@interface VPSServersController ()
@property (nonatomic, copy) NSArray<VPSFleetSection *> *sections;
@property (nonatomic, strong) UISegmentedControl *filter;
@property (nonatomic, strong) UIBarButtonItem *refreshItem;
@property (nonatomic, strong) NSDate *now;
@property (nonatomic, copy) NSArray *refreshQueue;
@property (nonatomic) NSUInteger refreshIndex;
@property (nonatomic) NSUInteger refreshGeneration;
@property (nonatomic) BOOL refreshingFleet;
@end

@implementation VPSServersController

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) self.title = @"Servidores";
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    VPSStyleTableView(self.tableView);
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 76.0;
    [self.tableView registerClass:[VPSStatusCell class] forCellReuseIdentifier:@"Status"];

    UIBarButtonItem *add = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(addServer)];
    add.accessibilityLabel = @"Añadir VPS";
    self.refreshItem = [[UIBarButtonItem alloc] initWithTitle:@"Consultar" style:UIBarButtonItemStylePlain target:self action:@selector(refreshFleet)];
    self.navigationItem.rightBarButtonItems = @[add, self.refreshItem];

    self.filter = [[UISegmentedControl alloc] initWithItems:@[@"Prioridad", @"Grupos", @"Favoritos"]];
    self.filter.selectedSegmentIndex = VPSFleetModePriority;
    [self.filter addTarget:self action:@selector(reload:) forControlEvents:UIControlEventValueChanged];
    UIView *filterBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, CGRectGetWidth(self.tableView.bounds), 68)];
    filterBar.backgroundColor = VPSHeaderColor();
    self.filter.frame = CGRectMake(20, 12, MAX(0, CGRectGetWidth(filterBar.bounds) - 40), 44);
    self.filter.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [filterBar addSubview:self.filter];
    self.tableView.tableHeaderView = filterBar;

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    for (NSString *name in @[VPSStoreDidChangeNotification, VPSReadingStoreDidChangeNotification, VPSHealthPreferencesDidChangeNotification, UIContentSizeCategoryDidChangeNotification]) {
        [center addObserver:self selector:@selector(reload:) name:name object:nil];
    }
    [center addObserver:self selector:@selector(suspendFleet:) name:UIApplicationWillResignActiveNotification object:nil];
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reload:nil];
}

- (void)reload:(id)sender {
    if (self.refreshingFleet && self.refreshGeneration != [VPSReadingStore sharedStore].generation) {
        self.refreshingFleet = NO;
        self.refreshQueue = nil;
    }
    self.now = [NSDate date];
    NSArray *profiles = [[VPSStore sharedStore] servers];
    NSMutableArray *items = [NSMutableArray arrayWithCapacity:profiles.count];
    BOOL hasVerifiedProfile = NO;
    for (NSDictionary *profile in profiles) {
        [items addObject:[[VPSFleetItem alloc] initWithProfile:profile now:self.now]];
        if (VPSProfileHasHostPin(profile) && VPSProfileString(profile[@"keyID"]).length) hasVerifiedProfile = YES;
    }
    self.sections = [VPSFleetSection sectionsForItems:items mode:self.filter.selectedSegmentIndex];
    self.refreshItem.title = self.refreshingFleet ? @"Detener" : @"Consultar";
    self.navigationItem.prompt = self.refreshingFleet ? [NSString stringWithFormat:@"Consultando %lu de %lu", (unsigned long)self.refreshIndex, (unsigned long)self.refreshQueue.count] : nil;
    self.refreshItem.accessibilityLabel = self.refreshingFleet ? @"Detener consultas pendientes" : @"Consultar servidores verificados";
    self.refreshItem.enabled = self.refreshingFleet || hasVerifiedProfile;
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return MAX((NSUInteger)1, self.sections.count); }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.sections.count ? self.sections[section].items.count : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (!self.sections.count) return nil;
    VPSFleetSection *group = self.sections[section];
    return [NSString stringWithFormat:@"%@ · %lu", group.title, (unsigned long)group.items.count];
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) VPSStyleSection((UITableViewHeaderFooterView *)view);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    VPSStatusCell *cell = [tableView dequeueReusableCellWithIdentifier:@"Status" forIndexPath:indexPath];
    if (!self.sections.count) {
        BOOL hasProfiles = [[VPSStore sharedStore] servers].count > 0;
        if (hasProfiles) {
            [cell showTitle:@"Sin favoritos" detail:@"Abre una VPS y márcala como favorita desde su resumen." status:nil color:nil];
        } else {
            [cell showTitle:@"Añadir servidor" detail:@"Guarda el host, el usuario y la llave SSH para consultar tu primera VPS." status:nil color:nil];
        }
        cell.accessoryType = hasProfiles ? UITableViewCellAccessoryNone : UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = hasProfiles ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleDefault;
        return cell;
    }
    VPSFleetItem *item = self.sections[indexPath.section].items[indexPath.row];
    UIColor *color = VPSSeverityColor(item.severity);
    if (item.refreshing) color = VPSAccentColor();
    else if (item.readingState == VPSReadingStateCurrent && item.severity == VPSSeverityNone) color = VPSHealthyColor();
    [cell showTitle:VPSProfileName(item.profile) detail:[item detailAt:self.now] status:item.status color:color];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (!self.sections.count) {
        if ([VPSStore sharedStore].servers.count == 0) [self addServer];
        return;
    }
    NSDictionary *profile = self.sections[indexPath.section].items[indexPath.row].profile;
    [self.navigationController pushViewController:[[VPSDetailController alloc] initWithServer:profile] animated:YES];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return self.sections.count > 0;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle != UITableViewCellEditingStyleDelete || !self.sections.count) return;
    NSDictionary *profile = self.sections[indexPath.section].items[indexPath.row].profile;
    NSString *message = [NSString stringWithFormat:@"Se eliminarán el perfil %@ y sus lecturas locales.", VPSProfileName(profile)];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Eliminar servidor" message:message preferredStyle:UIAlertControllerStyleAlert];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Eliminar" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [[VPSStore sharedStore] deleteServerWithID:profile[@"id"]];
    }]];
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)addServer {
    VPSProfileController *profile = [[VPSProfileController alloc] initWithServer:nil];
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:profile];
    VPSStyleNavigation(navigation);
    navigation.modalPresentationStyle = UIModalPresentationFormSheet;
    [self presentViewController:navigation animated:YES completion:nil];
}

- (void)refreshFleet {
    if (self.refreshingFleet) {
        [self suspendFleet:nil];
        return;
    }
    NSMutableArray *queue = [NSMutableArray array];
    for (NSDictionary *profile in [[VPSStore sharedStore] servers]) {
        if (VPSProfileHasHostPin(profile) && VPSProfileString(profile[@"keyID"]).length) [queue addObject:profile[@"id"]];
    }
    if (!queue.count) return;
    self.refreshQueue = queue;
    self.refreshIndex = 0;
    self.refreshGeneration = [VPSReadingStore sharedStore].generation;
    self.refreshingFleet = YES;
    [self queryNextServerInQueue:self.refreshQueue];
}

- (void)queryNextServerInQueue:(NSArray *)queue {
    if (!self.refreshingFleet || self.refreshQueue != queue) return;
    while (self.refreshIndex < queue.count) {
        NSDictionary *profile = [[VPSStore sharedStore] serverWithID:queue[self.refreshIndex++]];
        if (!VPSProfileHasHostPin(profile) || !VPSProfileString(profile[@"keyID"]).length) continue;
        if ([[VPSReadingStore sharedStore] isRefreshingServer:profile]) [self reload:nil];
        __weak typeof(self) weakSelf = self;
        [[VPSReadingStore sharedStore] refreshServer:profile force:YES completion:^(NSDictionary *metrics, NSError *error) {
            [weakSelf queryNextServerInQueue:queue];
        }];
        return;
    }
    [self suspendFleet:nil];
}

- (void)suspendFleet:(NSNotification *)note {
    if (!self.refreshingFleet) return;
    self.refreshingFleet = NO;
    self.refreshQueue = nil;
    [self reload:nil];
}

@end
