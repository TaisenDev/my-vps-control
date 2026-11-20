#import "VPSDetailController.h"
#import "VPSFleetSection.h"
#import "VPSKeyStore.h"
#import "VPSPalette.h"
#import "VPSProfile.h"
#import "VPSProfileController.h"
#import "VPSReadingStore.h"
#import "VPSResourceActions.h"
#import "VPSSSHClient.h"
#import "VPSStatusCell.h"
#import "VPSStore.h"

typedef NS_ENUM(NSInteger, VPSDetailSection) {
    VPSDetailSectionSummary,
    VPSDetailSectionAlerts,
    VPSDetailSectionResources,
    VPSDetailSectionContainers,
    VPSDetailSectionApps,
    VPSDetailSectionSystem,
    VPSDetailSectionCount
};

@interface VPSDetailController ()
@property (nonatomic, copy) NSDictionary *server;
@property (nonatomic, strong) VPSFleetItem *reading;
@property (nonatomic, strong) VPSResourceActions *actions;
@property (nonatomic, strong) NSMutableIndexSet *expanded;
@property (nonatomic, strong) UIBarButtonItem *refreshItem;
@property (nonatomic, strong) NSDate *now;
@property (nonatomic, copy) NSDictionary *lastAutomaticIdentity;
@property (nonatomic) BOOL awaitingRefresh;
@property (nonatomic) BOOL hasAvailableKey;
@end

@implementation VPSDetailController

- (instancetype)initWithServer:(NSDictionary *)server {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        _server = [server copy];
        _expanded = [NSMutableIndexSet indexSet];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    VPSStyleTableView(self.tableView);
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 68.0;
    [self.tableView registerClass:[VPSStatusCell class] forCellReuseIdentifier:@"Status"];

    self.refreshItem = [[UIBarButtonItem alloc] initWithTitle:@"Actualizar" style:UIBarButtonItemStylePlain target:self action:@selector(refresh:)];
    UIBarButtonItem *edit = [[UIBarButtonItem alloc] initWithTitle:@"Editar" style:UIBarButtonItemStylePlain target:self action:@selector(edit:)];
    self.navigationItem.rightBarButtonItems = @[edit, self.refreshItem];
    self.refreshControl = [UIRefreshControl new];
    self.refreshControl.tintColor = VPSAccentColor();
    [self.refreshControl addTarget:self action:@selector(refresh:) forControlEvents:UIControlEventValueChanged];
    self.actions = [[VPSResourceActions alloc] initWithPresenter:self];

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

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (![[VPSStore sharedStore] serverWithID:self.server[@"id"]]) {
        [self.navigationController popViewControllerAnimated:YES];
        return;
    }
    NSDictionary *identity = VPSProfileConnectionIdentity(self.server);
    if (self.hasAvailableKey && ![identity isEqual:self.lastAutomaticIdentity]
        && self.reading.readingState != VPSReadingStateCurrent && !self.presentedViewController) {
        self.lastAutomaticIdentity = identity;
        [self beginRefresh:NO];
    }
}

- (void)reload:(NSNotification *)note {
    NSDictionary *profile = [[VPSStore sharedStore] serverWithID:self.server[@"id"]];
    if (profile) self.server = profile;
    self.now = [NSDate date];
    self.reading = [[VPSFleetItem alloc] initWithProfile:self.server now:self.now];
    self.title = VPSProfileName(self.server);
    NSString *keyID = VPSProfileString(self.server[@"keyID"]);
    self.hasAvailableKey = NO;
    for (NSDictionary *metadata in [[VPSKeyStore sharedStore] keys]) {
        if ([metadata[@"id"] isEqual:keyID]) { self.hasAvailableKey = YES; break; }
    }
    self.refreshItem.enabled = !self.reading.refreshing && !self.awaitingRefresh;
    self.refreshItem.title = self.reading.refreshing ? @"Consultando…" : @"Actualizar";
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return VPSDetailSectionCount; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case VPSDetailSectionSummary: return 2;
        case VPSDetailSectionAlerts: return self.reading.issues.count;
        case VPSDetailSectionResources: return 4;
        default: return [self.expanded containsIndex:section] ? 1 + MAX((NSUInteger)1, [self itemsForSection:section].count) : 1;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == VPSDetailSectionAlerts && self.reading.issues.count) return @"Requieren atención";
    if (section == VPSDetailSectionResources) return @"Recursos";
    if (section == VPSDetailSectionContainers) return @"Inventario";
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return [self tableView:tableView titleForHeaderInSection:section].length ? 42.0 : 0.01;
}

- (CGFloat)tableView:(UITableView *)tableView heightForFooterInSection:(NSInteger)section {
    return section == VPSDetailSectionSummary || section == VPSDetailSectionAlerts ? 6.0 : 0.01;
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) VPSStyleSection((UITableViewHeaderFooterView *)view);
}

- (NSArray *)itemsForSection:(VPSDetailSection)section {
    NSString *key = section == VPSDetailSectionContainers ? @"containers" : (section == VPSDetailSectionApps ? @"applicationServices" : @"systemServices");
    return VPSInventoryItems(self.reading.metrics, key);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    VPSStatusCell *cell = [tableView dequeueReusableCellWithIdentifier:@"Status" forIndexPath:indexPath];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    switch (indexPath.section) {
        case VPSDetailSectionSummary: [self configureSummary:cell row:indexPath.row]; break;
        case VPSDetailSectionAlerts: [self configureAlert:cell issue:self.reading.issues[indexPath.row]]; break;
        case VPSDetailSectionResources: [self configureResource:cell row:indexPath.row]; break;
        default: [self configureInventory:cell at:indexPath]; break;
    }
    return cell;
}

- (void)configureSummary:(VPSStatusCell *)cell row:(NSInteger)row {
    if (row == 1) {
        NSString *title = self.reading.favorite ? @"En favoritos" : @"Marcar como favorito";
        NSString *detail = self.reading.favorite ? @"Toca para quitar de Favoritos." : @"Encuentra esta VPS desde Favoritos en Servidores.";
        [cell showTitle:title detail:detail status:VPSProfileGroup(self.server) color:VPSAccentColor()];
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        cell.accessoryType = self.reading.favorite ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        return;
    }

    NSDictionary *metrics = self.reading.metrics;
    NSDate *checked = metrics[@"checkedAt"];
    NSMutableArray *detail = [NSMutableArray arrayWithObject:VPSProfileAddress(self.server)];
    if (checked) [detail addObject:VPSReadingAge(checked, self.now)];
    NSString *state = self.reading.status;
    UIColor *color = self.reading.refreshing ? VPSAccentColor() : VPSSeverityColor(self.reading.severity);
    if (!self.hasAvailableKey) {
        state = @"Llave pendiente";
        color = VPSWarningColor();
        [detail addObject:@"Toca para asociar una llave del Llavero."];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else if (self.reading.error && !self.reading.refreshing) {
        [detail addObject:self.reading.error.localizedDescription];
        if (checked) [detail addObject:@"Mostrando la última lectura guardada."];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else if (self.reading.readingState == VPSReadingStateCurrent && self.reading.severity == VPSSeverityNone) {
        color = VPSHealthyColor();
    }
    [cell showTitle:metrics[@"hostname"] ?: VPSProfileName(self.server) detail:[detail componentsJoinedByString:@" · "] status:state color:color];
}

- (void)configureAlert:(VPSStatusCell *)cell issue:(VPSHealthIssue *)issue {
    NSString *severity = issue.severity == VPSSeverityCritical ? @"Crítico" : @"Atención";
    if (self.reading.readingState != VPSReadingStateCurrent) severity = [severity stringByAppendingString:@" · Guardado"];
    [cell showTitle:issue.title detail:issue.detail status:severity color:VPSSeverityColor(issue.severity)];
}

- (void)configureResource:(VPSStatusCell *)cell row:(NSInteger)row {
    NSDictionary *metrics = self.reading.metrics;
    if (row == 2) {
        [cell showTitle:@"Carga de 1 minuto" detail:@"Promedio de procesos activos y en espera." status:metrics[@"load"] ?: @"Sin datos" color:VPSMutedColor()];
        return;
    }
    if (row == 3) {
        [cell showTitle:@"Tiempo activo" detail:nil status:VPSUptime(metrics[@"uptime"]) color:VPSMutedColor()];
        return;
    }
    BOOL disk = row == 0;
    NSInteger percent = disk ? VPSDiskPercent(metrics) : VPSMemoryPercent(metrics);
    NSInteger threshold = disk ? VPSDiskThreshold() : VPSMemoryThreshold();
    NSString *name = disk ? @"Disco raíz" : @"Memoria RAM";
    NSString *amount = nil;
    NSString *status = @"Sin datos";
    UIColor *color = VPSMutedColor();
    if (percent >= 0) {
        NSNumber *used = metrics[disk ? @"diskUsed" : @"memoryUsed"];
        NSNumber *total = metrics[disk ? @"diskTotal" : @"memoryTotal"];
        if (used && total) amount = [NSString stringWithFormat:@"%@ de %@", VPSBytes(used.longLongValue), VPSBytes(total.longLongValue)];
        status = [NSString stringWithFormat:@"%ld%%", (long)percent];
        color = percent >= VPSCriticalThreshold(threshold) ? VPSCriticalColor() : (percent >= threshold ? VPSWarningColor() : VPSHealthyColor());
        UIProgressView *bar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        bar.frame = CGRectMake(0, 0, 55, 2);
        bar.trackTintColor = VPSSeparatorColor();
        bar.progressTintColor = color;
        bar.progress = (float)percent / 100.0f;
        bar.isAccessibilityElement = NO;
        cell.accessoryView = bar;
    }
    [cell showTitle:name detail:amount status:status color:color];
}

- (void)configureInventory:(VPSStatusCell *)cell at:(NSIndexPath *)indexPath {
    VPSDetailSection section = indexPath.section;
    BOOL containers = section == VPSDetailSectionContainers;
    NSArray *items = [self itemsForSection:section];
    if (indexPath.row == 0) {
        NSString *title = containers ? @"Contenedores Docker" : (section == VPSDetailSectionApps ? @"Aplicaciones y agentes" : @"Unidades del sistema");
        NSString *detail = section == VPSDetailSectionSystem ? @"Solo consulta" : @"";
        if (self.reading.metrics && self.reading.readingState != VPSReadingStateCurrent) {
            detail = detail.length ? [detail stringByAppendingString:@" · Lectura guardada"] : @"Lectura guardada";
        }
        BOOL expanded = [self.expanded containsIndex:section];
        NSString *status = expanded ? @"Ocultar" : @"Mostrar";
        if (items.count) status = [NSString stringWithFormat:@"%@ %lu", status, (unsigned long)items.count];
        [cell showTitle:title detail:detail status:status color:VPSAccentColor()];
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        return;
    }
    if (!items.count) {
        NSDictionary *metrics = self.reading.metrics;
        NSString *detail = @"Realiza una consulta SSH para ver el inventario.";
        if (metrics) {
            if (containers && [metrics[@"docker"] isEqualToString:@"missing"]) detail = @"Docker no está instalado en este servidor.";
            else if (containers && [metrics[@"docker"] isEqualToString:@"permission"]) detail = @"El usuario SSH no tiene acceso al inventario Docker.";
            else if (!containers && [metrics[@"servicesState"] isEqualToString:@"unavailable"]) detail = @"No se pudo acceder a systemd con este perfil.";
            else detail = @"La última lectura no encontró recursos de este tipo.";
        }
        [cell showTitle:@"Sin elementos" detail:detail status:nil color:nil];
        return;
    }
    NSDictionary *resource = items[indexPath.row - 1];
    NSString *state = resource[containers ? @"status" : @"state"];
    BOOL active = containers ? VPSContainerIsRunning(state) : VPSServiceIsActive(state);
    BOOL failed = [state isEqualToString:@"failed"] || [[state lowercaseString] containsString:@"(unhealthy)"] || [[state lowercaseString] hasPrefix:@"restarting"];
    [cell showTitle:resource[@"name"] detail:nil status:state color:failed ? VPSCriticalColor() : (active ? VPSHealthyColor() : VPSMutedColor())];
    if (section != VPSDetailSectionSystem && self.hasAvailableKey) {
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *anchor = [tableView cellForRowAtIndexPath:indexPath];
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    VPSDetailSection section = indexPath.section;
    if (section == VPSDetailSectionSummary) {
        if (indexPath.row == 1) [self toggleFavorite];
        else if (!self.hasAvailableKey) [self edit:nil];
        else if (self.reading.error) [self refresh:nil];
        return;
    }
    if (section < VPSDetailSectionContainers) return;
    if (indexPath.row == 0) {
        if ([self.expanded containsIndex:section]) [self.expanded removeIndex:section];
        else [self.expanded addIndex:section];
        UITableViewRowAnimation animation = UIAccessibilityIsReduceMotionEnabled() ? UITableViewRowAnimationNone : UITableViewRowAnimationFade;
        [tableView reloadSections:[NSIndexSet indexSetWithIndex:section] withRowAnimation:animation];
        return;
    }
    if (section == VPSDetailSectionSystem || !self.hasAvailableKey) return;
    NSArray *items = [self itemsForSection:section];
    NSUInteger resourceIndex = indexPath.row - 1;
    if (resourceIndex >= items.count) return;
    NSDictionary *item = items[resourceIndex];
    BOOL container = section == VPSDetailSectionContainers;
    BOOL active = container ? VPSContainerIsRunning(item[@"status"]) : VPSServiceIsActive(item[@"state"]);
    [self.actions showForKind:container ? @"container" : @"service" target:item[@"name"] active:active server:self.server anchor:anchor];
}

- (void)toggleFavorite {
    NSMutableDictionary *updated = [self.server mutableCopy];
    updated[@"favorite"] = @(![updated[@"favorite"] boolValue]);
    [[VPSStore sharedStore] saveServer:updated];
}

- (void)refresh:(id)sender {
    if (!self.hasAvailableKey) {
        [self.refreshControl endRefreshing];
        [self edit:nil];
        return;
    }
    [self beginRefresh:YES];
}

- (void)beginRefresh:(BOOL)force {
    if (self.awaitingRefresh) return;
    NSDictionary *profile = self.server;
    self.awaitingRefresh = YES;
    __weak typeof(self) weakSelf = self;
    [[VPSReadingStore sharedStore] refreshServer:profile force:force completion:^(NSDictionary *metrics, NSError *error) {
        VPSDetailController *controller = weakSelf;
        if (!controller) return;
        controller.awaitingRefresh = NO;
        [controller.refreshControl endRefreshing];
        [controller reload:nil];
        BOOL sameConnection = [VPSProfileConnectionIdentity(profile) isEqual:VPSProfileConnectionIdentity(controller.server)];
        BOOL visible = controller.view.window && controller.navigationController.topViewController == controller && !controller.presentedViewController
            && controller.tabBarController.selectedViewController == controller.navigationController;
        if (visible && sameConnection && [[VPSStore sharedStore] serverWithID:profile[@"id"]]
            && error.code == VPSSSHHostKeyNotTrustedError) [controller confirmHostKey:error];
    }];
}

- (void)confirmHostKey:(NSError *)challenge {
    NSString *fingerprint = challenge.userInfo[VPSSSHHostKeyFingerprintUserInfoKey];
    NSString *line = challenge.userInfo[VPSSSHHostKeyLineUserInfoKey];
    if (!fingerprint.length || !line.length) return;
    NSString *message = [NSString stringWithFormat:@"%@\n\n%@\n\nCompara esta huella con la del servidor antes de confirmar.", VPSProfileAddress(self.server), fingerprint];
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"Verificar huella SSH" message:message preferredStyle:UIAlertControllerStyleAlert];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Verificar y consultar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSMutableDictionary *updated = [self.server mutableCopy];
        updated[@"hostKeyLine"] = line;
        updated[@"hostKeyFingerprint"] = fingerprint;
        updated[@"hostKeyHost"] = VPSProfileString(self.server[@"host"]);
        updated[@"hostKeyPort"] = VPSProfilePort(self.server);
        [[VPSStore sharedStore] saveServer:updated];
        self.lastAutomaticIdentity = VPSProfileConnectionIdentity(updated);
        [self beginRefresh:YES];
    }]];
    [self presentViewController:confirm animated:YES completion:nil];
}

- (void)edit:(id)sender {
    VPSProfileController *profile = [[VPSProfileController alloc] initWithServer:self.server];
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:profile];
    VPSStyleNavigation(navigation);
    navigation.modalPresentationStyle = UIModalPresentationFormSheet;
    [self presentViewController:navigation animated:YES completion:nil];
}

@end
