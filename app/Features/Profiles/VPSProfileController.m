#import "VPSProfileController.h"
#import "VPSKeyStore.h"
#import "VPSPalette.h"
#import "VPSProfile.h"
#import "VPSStatusCell.h"
#import "VPSStore.h"

typedef NS_ENUM(NSInteger, VPSProfileSection) {
    VPSProfileSectionIdentity,
    VPSProfileSectionAddress,
    VPSProfileSectionTrust,
    VPSProfileSectionCount
};

@interface VPSProfileController ()
@property (nonatomic, copy) NSDictionary *original;
@property (nonatomic, strong) NSMutableDictionary *values;
@property (nonatomic, copy) NSArray<NSArray<NSString *> *> *sections;
@property (nonatomic, copy) NSDictionary *titles;
@property (nonatomic, copy) NSDictionary *examples;
@property (nonatomic, strong) NSMutableDictionary<NSString *, UITextField *> *fields;
@end

@implementation VPSProfileController

- (instancetype)initWithServer:(NSDictionary *)server {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (!self) return nil;
    _original = [server copy];
    _values = server ? [server mutableCopy] : [@{@"port":@"22", @"username":@"ubuntu"} mutableCopy];
    _sections = @[@[@"name", @"group"], @[@"host", @"username", @"port"]];
    _titles = @{@"name":@"Nombre", @"group":@"Grupo", @"host":@"Host", @"username":@"Usuario SSH", @"port":@"Puerto"};
    _examples = @{@"name":@"Mi servidor", @"group":@"Producción (opcional)", @"host":@"vps.example.org", @"username":@"ubuntu", @"port":@"22"};
    _fields = [NSMutableDictionary dictionary];
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.original ? @"Editar VPS" : @"Añadir VPS";
    VPSStyleTableView(self.tableView);
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 74.0;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.tableView registerClass:[VPSStatusCell class] forCellReuseIdentifier:@"Trust"];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Cancelar" style:UIBarButtonItemStylePlain target:self action:@selector(cancel)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Guardar" style:UIBarButtonItemStyleDone target:self action:@selector(save)];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return VPSProfileSectionCount; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section == VPSProfileSectionTrust ? 2 : self.sections[section].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @[@"Organización", @"Dirección SSH", @"Identidad y confianza"][section];
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) VPSStyleSection((UITableViewHeaderFooterView *)view);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == VPSProfileSectionTrust) {
        VPSStatusCell *cell = [tableView dequeueReusableCellWithIdentifier:@"Trust" forIndexPath:indexPath];
        [self configureTrust:cell row:indexPath.row];
        return cell;
    }
    NSString *key = self.sections[indexPath.section][indexPath.row];
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:key];
    return cell ?: [self fieldCellForKey:key];
}

- (UITableViewCell *)fieldCellForKey:(NSString *)key {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:key];
    VPSStyleCell(cell);
    cell.selectionStyle = UITableViewCellSelectionStyleNone;

    UILabel *label = [UILabel new];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    label.textColor = VPSMutedColor();
    label.text = self.titles[key];
    label.isAccessibilityElement = NO;

    UITextField *field = [UITextField new];
    field.translatesAutoresizingMaskIntoConstraints = NO;
    field.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    field.textColor = VPSTextColor();
    field.tintColor = VPSAccentColor();
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.autocapitalizationType = [@[@"name", @"group"] containsObject:key] ? UITextAutocapitalizationTypeSentences : UITextAutocapitalizationTypeNone;
    field.clearButtonMode = UITextFieldViewModeWhileEditing;
    field.returnKeyType = [key isEqual:@"port"] ? UIReturnKeyDone : UIReturnKeyNext;
    if ([key isEqual:@"port"]) field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
    if ([key isEqual:@"host"]) field.keyboardType = UIKeyboardTypeURL;
    field.delegate = self;
    field.text = VPSProfileString(self.values[key]);
    field.attributedPlaceholder = [[NSAttributedString alloc] initWithString:self.examples[key] attributes:@{NSForegroundColorAttributeName:VPSMutedColor()}];
    field.accessibilityLabel = self.titles[key];
    [field addTarget:self action:@selector(fieldChanged:) forControlEvents:UIControlEventEditingChanged];
    self.fields[key] = field;

    [cell.contentView addSubview:label];
    [cell.contentView addSubview:field];
    NSDictionary *views = NSDictionaryOfVariableBindings(label, field);
    [cell.contentView addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-20-[label]-18-|" options:0 metrics:nil views:views]];
    [cell.contentView addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-20-[field]-18-|" options:0 metrics:nil views:views]];
    [cell.contentView addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|-10-[label]-[field(>=44)]-4-|" options:0 metrics:nil views:views]];
    return cell;
}

- (void)configureTrust:(VPSStatusCell *)cell row:(NSInteger)row {
    if (row == 0) {
        NSString *keyName = nil;
        for (NSDictionary *key in [[VPSKeyStore sharedStore] keys]) {
            if ([key[@"id"] isEqual:self.values[@"keyID"]]) { keyName = key[@"name"]; break; }
        }
        [cell showTitle:@"Llave privada" detail:keyName ?: @"Elige una llave guardada en el Llavero." status:nil color:nil];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        return;
    }
    BOOL verified = VPSProfileHasHostPin(self.values);
    NSString *detail = verified ? self.values[@"hostKeyFingerprint"] : @"La primera consulta te pedirá verificar la huella del servidor.";
    [cell showTitle:@"Huella del servidor" detail:detail status:verified ? @"Verificada" : nil color:VPSHealthyColor()];
    cell.accessoryType = verified ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    cell.selectionStyle = verified ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
}

- (void)fieldChanged:(UITextField *)field {
    for (NSString *key in self.fields) {
        if (field == self.fields[key]) {
            self.values[key] = field.text ?: @"";
            if ([key isEqual:@"host"] || [key isEqual:@"port"]) {
                NSIndexPath *pin = [NSIndexPath indexPathForRow:1 inSection:VPSProfileSectionTrust];
                VPSStatusCell *cell = (VPSStatusCell *)[self.tableView cellForRowAtIndexPath:pin];
                if (cell) [self configureTrust:cell row:1];
            }
            return;
        }
    }
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    for (NSUInteger section = 0; section < self.sections.count; section++) {
        NSArray *keys = self.sections[section];
        for (NSUInteger row = 0; row < keys.count; row++) {
            if (self.fields[keys[row]] != textField) continue;
            if (row + 1 < keys.count) [self focusRow:row + 1 section:section];
            else if (section + 1 < self.sections.count) [self focusRow:0 section:section + 1];
            else [textField resignFirstResponder];
            return YES;
        }
    }
    return YES;
}

- (void)focusRow:(NSUInteger)row section:(NSUInteger)section {
    NSIndexPath *indexPath = [NSIndexPath indexPathForRow:row inSection:section];
    [self.tableView scrollToRowAtIndexPath:indexPath atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
    [self.tableView layoutIfNeeded];
    [self.fields[self.sections[section][row]] becomeFirstResponder];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section != VPSProfileSectionTrust) return;
    if (indexPath.row == 0) [self chooseKeyFrom:[tableView cellForRowAtIndexPath:indexPath]];
    else if (VPSProfileHasHostPin(self.values)) [self forgetFingerprint];
}

- (void)forgetFingerprint {
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"Olvidar huella verificada" message:@"Guarda el perfil para solicitar una nueva verificación en la próxima consulta." preferredStyle:UIAlertControllerStyleAlert];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Olvidar" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self removePin:self.values];
        [self reloadTrust];
    }]];
    [self presentViewController:confirm animated:YES completion:nil];
}

- (void)chooseKeyFrom:(UIView *)anchor {
    NSArray *keys = [[VPSKeyStore sharedStore] keys];
    if (!keys.count) {
        [self showMessage:@"Importa una llave SSH" detail:@"Ve a Ajustes → Llaves SSH → Importar llave y selecciona el archivo que copiaste a Documentos."];
        return;
    }
    if (!anchor) return;
    UIAlertController *picker = [UIAlertController alertControllerWithTitle:@"Llave para esta VPS" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSDictionary *key in keys) {
        [picker addAction:[UIAlertAction actionWithTitle:key[@"name"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            self.values[@"keyID"] = key[@"id"];
            [self reloadTrust];
        }]];
    }
    if (self.values[@"keyID"]) {
        [picker addAction:[UIAlertAction actionWithTitle:@"Quitar asociación" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
            [self.values removeObjectForKey:@"keyID"];
            [self reloadTrust];
        }]];
    }
    [picker addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    picker.popoverPresentationController.sourceView = anchor;
    picker.popoverPresentationController.sourceRect = anchor.bounds;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)reloadTrust {
    [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:VPSProfileSectionTrust] withRowAnimation:UITableViewRowAnimationNone];
}

- (void)cancel {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)save {
    [self.view endEditing:YES];
    NSMutableDictionary *profile = [self.values mutableCopy];
    if (!VPSProfileConnectionIsValid(profile)) {
        [self showMessage:@"Revisa la dirección SSH" detail:@"Indica un host válido, un usuario SSH y un puerto entre 1 y 65535."];
        return;
    }
    profile[@"id"] = self.original[@"id"] ?: [[NSUUID UUID] UUIDString];
    profile[@"host"] = VPSProfileString(profile[@"host"]);
    profile[@"username"] = VPSProfileString(profile[@"username"]);
    profile[@"port"] = [NSString stringWithFormat:@"%ld", (long)VPSProfilePort(profile).integerValue];
    profile[@"name"] = VPSProfileName(profile);
    profile[@"group"] = VPSProfileString(profile[@"group"]);
    if (!VPSProfileHasHostPin(profile)) [self removePin:profile];
    [[VPSStore sharedStore] saveServer:profile];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)removePin:(NSMutableDictionary *)profile {
    [profile removeObjectsForKeys:@[@"hostKeyLine", @"hostKeyHost", @"hostKeyPort", @"hostKeyFingerprint"]];
}

- (void)showMessage:(NSString *)title detail:(NSString *)detail {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:detail preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Aceptar" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
