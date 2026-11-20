#import "VPSLogsController.h"
#import "VPSPalette.h"

@interface VPSLogsController ()
@property (nonatomic, copy) NSString *container;
@property (nonatomic, copy) NSString *logs;
@end

@implementation VPSLogsController

- (instancetype)initWithContainer:(NSString *)container logs:(NSString *)logs {
    self = [super initWithNibName:nil bundle:nil];
    if (self) { _container = [container copy]; _logs = [logs copy] ?: @""; }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = VPSBackgroundColor();
    self.title = @"Logs recientes";
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Cerrar" style:UIBarButtonItemStylePlain target:self action:@selector(close:)];
    self.navigationItem.leftBarButtonItem.tintColor = VPSAccentColor();

    UILabel *heading = [[UILabel alloc] initWithFrame:CGRectZero];
    heading.translatesAutoresizingMaskIntoConstraints = NO;
    heading.text = self.container;
    heading.textColor = VPSTextColor();
    heading.font = [UIFont boldSystemFontOfSize:17.0];
    heading.lineBreakMode = NSLineBreakByTruncatingMiddle;

    UILabel *scope = [[UILabel alloc] initWithFrame:CGRectZero];
    scope.translatesAutoresizingMaskIntoConstraints = NO;
    scope.text = @"Última hora · hasta 100 líneas";
    scope.textColor = VPSMutedColor();
    scope.font = [UIFont systemFontOfSize:12.0];

    UITextView *textView = [[UITextView alloc] initWithFrame:CGRectZero];
    textView.translatesAutoresizingMaskIntoConstraints = NO;
    textView.backgroundColor = VPSSurfaceColor();
    textView.textColor = VPSTextColor();
    textView.font = [UIFont fontWithName:@"Menlo" size:11.0] ?: [UIFont systemFontOfSize:12.0];
    textView.editable = NO;
    textView.selectable = YES;
    textView.text = self.logs.length ? self.logs : @"(Sin salida de logs en el periodo solicitado.)";
    textView.textContainerInset = UIEdgeInsetsMake(12.0, 10.0, 12.0, 10.0);
    textView.layer.cornerRadius = 10.0;
    textView.layer.masksToBounds = YES;

    [self.view addSubview:heading];
    [self.view addSubview:scope];
    [self.view addSubview:textView];
    NSDictionary *views = NSDictionaryOfVariableBindings(heading, scope, textView);
    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-18-[heading]-18-|" options:0 metrics:nil views:views]];
    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-18-[scope]-18-|" options:0 metrics:nil views:views]];
    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-12-[textView]-12-|" options:0 metrics:nil views:views]];
    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|-18-[heading(24)]-2-[scope(18)]-12-[textView]-12-|" options:0 metrics:nil views:views]];
}

- (void)close:(id)sender { [self dismissViewControllerAnimated:YES completion:nil]; }

@end
