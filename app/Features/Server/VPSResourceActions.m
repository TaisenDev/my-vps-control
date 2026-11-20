#import "VPSResourceActions.h"
#import "VPSLogsController.h"
#import "VPSPalette.h"
#import "VPSProfile.h"
#import "VPSReadingStore.h"
#import "VPSSSHClient.h"
#import "VPSStore.h"

@interface VPSResourceActions ()
@property (nonatomic, weak) UIViewController *presenter;
@end

@implementation VPSResourceActions

- (instancetype)initWithPresenter:(UIViewController *)presenter {
    self = [super init];
    if (self) _presenter = presenter;
    return self;
}

- (void)showForKind:(NSString *)kind target:(NSString *)target active:(BOOL)active
             server:(NSDictionary *)server anchor:(UIView *)anchor {
    if (!target.length || !anchor) return;
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:target message:VPSProfileName(server) preferredStyle:UIAlertControllerStyleActionSheet];
    if ([kind isEqualToString:@"container"]) {
        [menu addAction:[UIAlertAction actionWithTitle:@"Ver logs recientes" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [self showLogs:target server:server];
        }]];
    }
    NSArray *operations = active ? @[@"restart", @"stop"] : @[@"start"];
    NSDictionary *titles = @{@"restart":@"Reiniciar", @"stop":@"Detener", @"start":@"Iniciar"};
    for (NSString *operation in operations) {
        NSString *title = titles[operation];
        UIAlertActionStyle style = [operation isEqualToString:@"stop"] ? UIAlertActionStyleDestructive : UIAlertActionStyleDefault;
        [menu addAction:[UIAlertAction actionWithTitle:title style:style handler:^(UIAlertAction *action) {
            [self confirmOperation:operation title:title kind:kind target:target server:server];
        }]];
    }
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    menu.popoverPresentationController.sourceView = anchor;
    menu.popoverPresentationController.sourceRect = anchor.bounds;
    [self.presenter presentViewController:menu animated:YES completion:nil];
}

- (NSDictionary *)currentProfile:(NSDictionary *)server {
    NSDictionary *current = [[VPSStore sharedStore] serverWithID:server[@"id"]];
    if (current && [VPSProfileConnectionIdentity(current) isEqual:VPSProfileConnectionIdentity(server)]) return current;
    [self showNotice:@"El perfil cambió" message:@"Vuelve al servidor y consulta su inventario antes de intentarlo de nuevo."];
    return nil;
}

- (void)confirmOperation:(NSString *)operation title:(NSString *)title kind:(NSString *)kind target:(NSString *)target server:(NSDictionary *)server {
    BOOL starts = [operation isEqualToString:@"start"];
    NSString *detail = starts ? @"Se solicitará iniciar el recurso en el servidor." : @"Los procesos que dependen del recurso podrían quedar interrumpidos.";
    NSString *message = [NSString stringWithFormat:@"%@ · %@\n\n%@", VPSProfileName(server), target, detail];
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [confirm addAction:[UIAlertAction actionWithTitle:title style:starts ? UIAlertActionStyleDefault : UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self applyOperation:operation kind:kind target:target server:server];
    }]];
    [self.presenter presentViewController:confirm animated:YES completion:nil];
}

- (void)applyOperation:(NSString *)operation kind:(NSString *)kind target:(NSString *)target server:(NSDictionary *)server {
    NSDictionary *current = [self currentProfile:server];
    if (!current) return;
    VPSReadingStore *readings = [VPSReadingStore sharedStore];
    NSUInteger generation = readings.generation;
    UIAlertController *progress = [self showProgress:@"Aplicando acción" detail:target];
    [[VPSSSHClient sharedClient] performAction:operation kind:kind target:target server:current completion:^(NSDictionary *metrics, NSError *error) {
        if (metrics) [readings recordMetrics:metrics forServer:current generation:generation];
        [progress dismissViewControllerAnimated:YES completion:^{
            if (error) {
                NSString *detail = [NSString stringWithFormat:@"%@\n\nConsulta el servidor antes de volver a aplicar la acción.", error.localizedDescription];
                [self showNotice:@"Acción sin confirmar" message:detail];
                return;
            }
            NSString *reported = metrics[@"actionResult"][@"state"];
            NSString *state = reported.length ? reported : @"Sin estado devuelto";
            [self showNotice:@"Acción completada" message:[NSString stringWithFormat:@"%@ · Estado: %@", target, state]];
        }];
    }];
}

- (void)showLogs:(NSString *)name server:(NSDictionary *)server {
    NSDictionary *current = [self currentProfile:server];
    if (!current) return;
    UIAlertController *progress = [self showProgress:@"Consultando logs" detail:@"Hasta 100 líneas de la última hora."];
    [[VPSSSHClient sharedClient] fetchContainerLogs:name server:current completion:^(NSString *logs, NSError *error) {
        [progress dismissViewControllerAnimated:YES completion:^{
            if (error) {
                [self showNotice:@"No se pudieron leer los logs" message:error.localizedDescription];
                return;
            }
            VPSLogsController *controller = [[VPSLogsController alloc] initWithContainer:name logs:logs];
            UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:controller];
            VPSStyleNavigation(navigation);
            navigation.modalPresentationStyle = UIModalPresentationFormSheet;
            [self.presenter presentViewController:navigation animated:YES completion:nil];
        }];
    }];
}

- (UIAlertController *)showProgress:(NSString *)title detail:(NSString *)detail {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:detail preferredStyle:UIAlertControllerStyleAlert];
    [self.presenter presentViewController:alert animated:YES completion:nil];
    return alert;
}

- (void)showNotice:(NSString *)title message:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Aceptar" style:UIAlertActionStyleDefault handler:nil]];
    [self.presenter presentViewController:alert animated:YES completion:nil];
}

@end
