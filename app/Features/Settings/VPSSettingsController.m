#import "VPSSettingsController.h"
#import "VPSHealth.h"
#import "VPSKeyImport.h"
#import "VPSKeyStore.h"
#import "VPSPalette.h"
#import "VPSReadingStore.h"
#import "VPSStatusCell.h"
#import "VPSStore.h"

typedef NS_ENUM(NSInteger, VPSSettingsSection) {
    VPSSettingsSectionHealth,
    VPSSettingsSectionKeys,
    VPSSettingsSectionStorage,
    VPSSettingsSectionConnection,
    VPSSettingsSectionCount
};

@interface VPSSettingsController ()
@property (nonatomic, copy) NSArray *keys;
@end

@implementation VPSSettingsController

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) self.title = @"Ajustes";
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    VPSStyleTableView(self.tableView);
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 72.0;
    [self.tableView registerClass:[VPSStatusCell class] forCellReuseIdentifier:@"Status"];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadPreferences:) name:UIContentSizeCategoryDidChangeNotification object:nil];
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadPreferences:nil];
}

- (void)reloadPreferences:(NSNotification *)note {
    self.keys = [[VPSKeyStore sharedStore] keys];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return VPSSettingsSectionCount; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == VPSSettingsSectionHealth) return 2;
    if (section == VPSSettingsSectionKeys) return 1 + self.keys.count;
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @[@"Umbrales de salud", @"Llaves SSH", @"Datos locales", @"Conexión"][section];
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) VPSStyleSection((UITableViewHeaderFooterView *)view);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    VPSStatusCell *cell = [tableView dequeueReusableCellWithIdentifier:@"Status" forIndexPath:indexPath];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    switch (indexPath.section) {
        case VPSSettingsSectionHealth: {
            BOOL disk = indexPath.row == 0;
            NSInteger warning = disk ? VPSDiskThreshold() : VPSMemoryThreshold();
            NSString *detail = [NSString stringWithFormat:@"Atención desde %ld%% · Crítico desde %ld%%", (long)warning, (long)VPSCriticalThreshold(warning)];
            [cell showTitle:disk ? @"Disco raíz" : @"Memoria RAM" detail:detail status:nil color:nil];
            break;
        }
        case VPSSettingsSectionKeys:
            if (indexPath.row == 0) {
                [cell showTitle:@"Importar llave" detail:@"Selecciona un archivo PEM u OpenSSH de Documentos o Documentos/Imports." status:nil color:nil];
            } else {
                NSDictionary *key = self.keys[indexPath.row - 1];
                NSUInteger count = [self profilesUsingKey:key];
                NSString *detail = count == 1 ? @"1 perfil asociado" : [NSString stringWithFormat:@"%lu perfiles asociados", (unsigned long)count];
                [cell showTitle:key[@"name"] detail:detail status:@"En el Llavero" color:VPSHealthyColor()];
            }
            break;
        case VPSSettingsSectionStorage:
            [cell showTitle:@"Borrar lecturas guardadas" detail:@"Quita las métricas y los avisos calculados en este iPad." status:nil color:nil];
            break;
        default:
            [cell showTitle:@"OpenSSH con huella verificada" detail:@"Las consultas se ejecutan al abrir una VPS o al actualizar. Las llaves se leen del Llavero para la operación solicitada." status:nil color:nil];
            cell.accessoryType = UITableViewCellAccessoryNone;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            break;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *anchor = [tableView cellForRowAtIndexPath:indexPath];
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (!anchor) return;
    switch (indexPath.section) {
        case VPSSettingsSectionHealth: [self chooseThresholdForDisk:indexPath.row == 0 anchor:anchor]; break;
        case VPSSettingsSectionKeys:
            if (indexPath.row == 0) [self chooseKeyToImport:anchor];
            else [self showKey:self.keys[indexPath.row - 1] anchor:anchor];
            break;
        case VPSSettingsSectionStorage: [self confirmClearReadings]; break;
        default: break;
    }
}

- (UIAlertController *)menuWithTitle:(NSString *)title message:(NSString *)message anchor:(UIView *)anchor {
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleActionSheet];
    menu.popoverPresentationController.sourceView = anchor;
    menu.popoverPresentationController.sourceRect = anchor.bounds;
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    return menu;
}

- (void)chooseThresholdForDisk:(BOOL)disk anchor:(UIView *)anchor {
    NSString *title = disk ? @"Umbral de disco raíz" : @"Umbral de memoria";
    NSInteger current = disk ? VPSDiskThreshold() : VPSMemoryThreshold();
    UIAlertController *menu = [self menuWithTitle:title message:@"Al alcanzar el umbral de atención se crea un aviso local." anchor:anchor];
    for (NSNumber *option in @[@60, @70, @75, @80, @85, @90]) {
        NSInteger threshold = option.integerValue;
        NSString *name = [NSString stringWithFormat:@"%ld%%%@", (long)threshold, threshold == current ? @" · Actual" : @""];
        [menu addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            if (disk) VPSSetDiskThreshold(threshold);
            else VPSSetMemoryThreshold(threshold);
            [self.tableView reloadData];
        }]];
    }
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)chooseKeyToImport:(UIView *)anchor {
    NSArray<NSURL *> *candidates = VPSKeyImportCandidates();
    if (!candidates.count) {
        [self showMessage:@"No hay llaves para importar" detail:@"Copia la llave privada a Documentos/Imports o Documentos mediante iTunes/Finder. Luego vuelve a tocar Importar llave."];
        return;
    }
    UIAlertController *menu = [self menuWithTitle:@"Importar al Llavero" message:@"Selecciona la llave privada. El archivo de origen se elimina tras guardarla en el Llavero." anchor:anchor];
    NSMutableDictionary *filenameCounts = [NSMutableDictionary dictionary];
    for (NSURL *file in candidates) filenameCounts[file.lastPathComponent] = @([filenameCounts[file.lastPathComponent] integerValue] + 1);
    for (NSURL *file in candidates) {
        NSString *title = file.lastPathComponent;
        if ([filenameCounts[title] integerValue] > 1) {
            title = [NSString stringWithFormat:@"%@/%@", [[file URLByDeletingLastPathComponent] lastPathComponent], title];
        }
        [menu addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [self importKey:file];
        }]];
    }
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)importKey:(NSURL *)file {
    NSError *error = nil;
    if (![[VPSKeyStore sharedStore] importKeyAtURL:file error:&error]) {
        [self showMessage:@"No se pudo importar" detail:error.localizedDescription];
        return;
    }
    BOOL removed = [[NSFileManager defaultManager] removeItemAtURL:file error:NULL];
    [self reloadPreferences:nil];
    NSString *detail = removed ? @"La llave quedó en el Llavero de este iPad. Ya puedes asociarla al editar un perfil." : @"La llave quedó en el Llavero. Borra el archivo de origen de Documentos mediante iTunes/Finder.";
    [self showMessage:@"Llave guardada" detail:detail];
}

- (NSUInteger)profilesUsingKey:(NSDictionary *)key {
    NSUInteger count = 0;
    for (NSDictionary *profile in [[VPSStore sharedStore] servers]) {
        if ([profile[@"keyID"] isEqual:key[@"id"]]) count++;
    }
    return count;
}

- (void)showKey:(NSDictionary *)key anchor:(UIView *)anchor {
    UIAlertController *menu = [self menuWithTitle:key[@"name"] message:@"Las llaves del Llavero quedan ligadas a este iPad. Exporta una copia si necesitas recuperarla desde tu PC." anchor:anchor];
    [menu addAction:[UIAlertAction actionWithTitle:@"Exportar copia a Documentos" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self exportKey:key];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Eliminar del Llavero" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self confirmDeleteKey:key];
    }]];
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)exportKey:(NSDictionary *)key {
    NSError *error = nil;
    NSURL *file = [[VPSKeyStore sharedStore] exportKeyID:key[@"id"] error:&error];
    if (!file) {
        [self showMessage:@"No se pudo exportar" detail:error.localizedDescription];
        return;
    }
    [self showMessage:@"Copia lista para recuperar" detail:[NSString stringWithFormat:@"Documentos/Exports/%@\n\nCopia el archivo por USB y elimínalo de Documentos/Exports después de recuperarlo.", file.lastPathComponent]];
}

- (void)confirmDeleteKey:(NSDictionary *)key {
    NSUInteger count = [self profilesUsingKey:key];
    NSString *detail = count ? [NSString stringWithFormat:@"Los perfiles asociados (%lu) necesitarán otra llave para conectar.", (unsigned long)count] : @"Se eliminará la copia del Llavero de este iPad.";
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"Eliminar llave" message:detail preferredStyle:UIAlertControllerStyleAlert];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Eliminar" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        NSError *error = nil;
        if (![[VPSKeyStore sharedStore] deleteKeyID:key[@"id"] error:&error]) {
            [self showMessage:@"No se pudo eliminar" detail:error.localizedDescription];
        }
        [self reloadPreferences:nil];
    }]];
    [self presentViewController:confirm animated:YES completion:nil];
}

- (void)confirmClearReadings {
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"Borrar lecturas guardadas" message:@"La próxima consulta generará nuevas métricas y avisos." preferredStyle:UIAlertControllerStyleAlert];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Borrar lecturas" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [[VPSReadingStore sharedStore] clearReadings];
    }]];
    [self presentViewController:confirm animated:YES completion:nil];
}

- (void)showMessage:(NSString *)title detail:(NSString *)detail {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:detail preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Aceptar" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
