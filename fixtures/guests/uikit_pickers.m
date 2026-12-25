// flags: -fobjc-arc -fno-objc-exceptions
// The system's sheets that an app shows with UIKit: for photos, files, a web page, mail, messages,
// contacts, previews, fonts and colors. Each has a button here, and whatever its delegate hears is
// written below the buttons.
#import <UIKit/UIKit.h>

// What sdk/ does not declare: only this app uses it.
@interface UIImagePickerController : UINavigationController
@property (nonatomic, weak) id delegate;
@property (nonatomic) NSInteger sourceType;
@property (nonatomic) BOOL allowsEditing;
+ (BOOL)isSourceTypeAvailable:(NSInteger)type;
@end
@interface UIDocumentPickerViewController : UIViewController
- (instancetype)initForOpeningContentTypes:(NSArray *)types asCopy:(BOOL)copy;
@property (nonatomic, weak) id delegate;
@property (nonatomic) BOOL allowsMultipleSelection;
@end
@interface SFSafariViewControllerConfiguration : NSObject
@property (nonatomic) BOOL entersReaderIfAvailable;
@end
@interface SFSafariViewController : UIViewController
- (instancetype)initWithURL:(NSURL *)url configuration:(SFSafariViewControllerConfiguration *)configuration;
@property (nonatomic, weak) id delegate;
@property (nonatomic, readonly, copy) SFSafariViewControllerConfiguration *configuration;
@end
@interface MFMailComposeViewController : UINavigationController
+ (BOOL)canSendMail;
@property (nonatomic, weak) id mailComposeDelegate;
- (void)setSubject:(NSString *)subject;
- (void)setMessageBody:(NSString *)body isHTML:(BOOL)html;
@end
@interface CNContactPickerViewController : UIViewController
@property (nonatomic, weak) id delegate;
@end
@interface QLPreviewController : UIViewController
@property (nonatomic, weak) id dataSource;
@property (nonatomic, weak) id delegate;
@end
@interface UIFontPickerViewController : UIViewController
@property (nonatomic, weak) id delegate;
@end
@interface UIColorPickerViewController : UIViewController
@property (nonatomic, weak) id delegate;
@property (nonatomic, strong) UIColor *selectedColor;
@end

@interface Page : UIViewController
@end
@implementation Page {
    UILabel *_said;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    NSArray *names = @[ @"Photos", @"Files", @"Web", @"Mail", @"Contacts", @"Preview", @"Fonts", @"Colors" ];
    for (NSUInteger i = 0; i < names.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setTitle:names[i] forState:UIControlStateNormal];
        b.frame = CGRectMake(20, 80 + 44 * i, 200, 40);
        b.tag = i;
        [b addTarget:self action:@selector(show:) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:b];
    }
    _said = [[UILabel alloc] initWithFrame:CGRectMake(20, 460, 360, 30)];
    [self.view addSubview:_said];
}
- (void)say:(NSString *)what { _said.text = what; }

- (void)show:(UIButton *)b {
    UIViewController *shown = nil;
    switch (b.tag) {
        case 0: {
            UIImagePickerController *c = [UIImagePickerController new];
            c.sourceType = [UIImagePickerController isSourceTypeAvailable:1] ? 1 : 0;
            c.allowsEditing = YES;
            c.navigationBar.tintColor = [UIColor redColor];
            c.delegate = self;
            shown = c;
            break;
        }
        case 1: {
            UIDocumentPickerViewController *c = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[] asCopy:YES];
            c.allowsMultipleSelection = YES;
            c.delegate = self;
            shown = c;
            break;
        }
        case 2: {
            SFSafariViewControllerConfiguration *how = [SFSafariViewControllerConfiguration new];
            how.entersReaderIfAvailable = YES;
            SFSafariViewController *c = [[SFSafariViewController alloc] initWithURL:[NSURL URLWithString:@"https://www.example.com/page"] configuration:how];
            how.entersReaderIfAvailable = NO;
            [self say:c.configuration.entersReaderIfAvailable ? @"reader" : @"no reader"];
            c.delegate = self;
            shown = c;
            break;
        }
        case 3: {
            [self say:[MFMailComposeViewController canSendMail] ? @"can send" : @"cannot send"];
            MFMailComposeViewController *c = [MFMailComposeViewController new];
            [c setSubject:@"Hello"];
            [c setMessageBody:@"Text" isHTML:NO];
            c.mailComposeDelegate = self;
            shown = c;
            break;
        }
        case 4: {
            CNContactPickerViewController *c = [CNContactPickerViewController new];
            c.delegate = self;
            shown = c;
            break;
        }
        case 5: {
            QLPreviewController *c = [QLPreviewController new];
            c.dataSource = self;
            c.delegate = self;
            shown = c;
            break;
        }
        case 6: {
            UIFontPickerViewController *c = [UIFontPickerViewController new];
            c.delegate = self;
            shown = c;
            break;
        }
        default: {
            UIColorPickerViewController *c = [UIColorPickerViewController new];
            c.selectedColor = [UIColor redColor];
            c.title = @"Background";
            c.delegate = self;
            shown = c;
        }
    }
    [self presentViewController:shown animated:YES completion:nil];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)c {
    [self say:@"photos cancelled"];
    [c dismissViewControllerAnimated:YES completion:nil];
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)c { [self say:@"files cancelled"]; }
- (void)safariViewControllerDidFinish:(SFSafariViewController *)c { [self say:@"web finished"]; }
- (void)mailComposeController:(MFMailComposeViewController *)c didFinishWithResult:(NSInteger)result error:(NSError *)error {
    [self say:[NSString stringWithFormat:@"mail %d", (int)result]];
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)contactPickerDidCancel:(CNContactPickerViewController *)c { [self say:@"contacts cancelled"]; }
- (NSInteger)numberOfPreviewItemsInPreviewController:(QLPreviewController *)c { return 1; }
- (id)previewController:(QLPreviewController *)c previewItemAtIndex:(NSInteger)i { return [NSURL URLWithString:@"file:///tmp/Letter.pdf"]; }
- (void)previewControllerWillDismiss:(QLPreviewController *)c { [self say:@"preview left"]; }
- (void)fontPickerViewControllerDidCancel:(UIFontPickerViewController *)c { [self say:@"fonts cancelled"]; }
- (void)colorPickerViewController:(UIColorPickerViewController *)c didSelectColor:(UIColor *)color continuously:(BOOL)continuously { self.view.backgroundColor = color; }
- (void)colorPickerViewControllerDidFinish:(UIColorPickerViewController *)c { [self say:@"colors finished"]; }
@end

@interface App : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation App
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Page new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([App class])); }
}
