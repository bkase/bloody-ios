// flags: -fobjc-arc -fno-objc-exceptions
// Files that are looked at with QLPreviewController: a picture, a text, a file of no known kind and
// one that is not there. All at once, turned with a finger; pushed on a stack; and one alone.
#import <UIKit/UIKit.h>

// What sdk/ does not declare: only this app uses it.
void UIGraphicsBeginImageContextWithOptions(CGSize size, BOOL opaque, CGFloat scale);
UIImage *UIGraphicsGetImageFromCurrentImageContext(void);
void UIGraphicsEndImageContext(void);
void UIRectFill(CGRect rect);
NSData *UIImagePNGRepresentation(UIImage *image);
@interface QLPreviewController : UIViewController
@property (nonatomic, weak) id dataSource;
@property (nonatomic, weak) id delegate;
@property (nonatomic) NSInteger currentPreviewItemIndex;
@property (nonatomic, readonly) id currentPreviewItem;
- (void)reloadData;
@end

@interface Titled : NSObject
@property (nonatomic, strong) NSURL *previewItemURL;
@property (nonatomic, copy) NSString *previewItemTitle;
@end
@implementation Titled
@end

@interface Page : UIViewController
@end
@implementation Page {
    UILabel *_said;
    NSArray *_files;
}
- (NSURL *)write:(NSData *)data as:(NSString *)name {
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:name];
    [data writeToFile:path atomically:YES];
    return [NSURL fileURLWithPath:path];
}
- (NSData *)picture:(CGSize)size color:(UIColor *)color {
    UIGraphicsBeginImageContextWithOptions(size, YES, 1);
    [color setFill];
    UIRectFill(CGRectMake(0, 0, size.width, size.height));
    [[UIColor whiteColor] setFill];
    UIRectFill(CGRectMake(10, 10, 60, 60));
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return UIImagePNGRepresentation(image);
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Files";
    self.view.backgroundColor = [UIColor whiteColor];
    NSArray *names = @[ @"All", @"Text", @"Pushed", @"Titled" ];
    for (NSUInteger i = 0; i < names.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setTitle:names[i] forState:UIControlStateNormal];
        b.frame = CGRectMake(20, 160 + 44 * i, 200, 40);
        b.tag = i;
        [b addTarget:self action:@selector(show:) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:b];
    }
    _said = [[UILabel alloc] initWithFrame:CGRectMake(20, 460, 360, 30)];
    [self.view addSubview:_said];
    const char bytes[] = { 1, 2, 3, 4 };
    Titled *titled = [Titled new];
    titled.previewItemURL = [self write:[self picture:CGSizeMake(1200, 500) color:[UIColor colorWithRed:0 green:0.4 blue:0.8 alpha:1]] as:@"Sea.png"];
    titled.previewItemTitle = @"The Sea";
    _files = @[
        [self write:[self picture:CGSizeMake(300, 400) color:[UIColor colorWithRed:1 green:0.6 blue:0 alpha:1]] as:@"Sunset.png"],
        [self write:[@"First line\nSecond line, which is a good deal longer than the first one, so that it has to wrap somewhere.\n\nLast line" dataUsingEncoding:NSUTF8StringEncoding] as:@"Notes.txt"],
        [self write:[NSData dataWithBytes:bytes length:4] as:@"Things.bin"],
        [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"Nowhere.pdf"]],
        titled,
    ];
}
- (void)say:(NSString *)what { _said.text = what; }

- (void)show:(UIButton *)b {
    QLPreviewController *c = [QLPreviewController new];
    c.dataSource = self;
    c.delegate = self;
    if (b.tag == 1) c.currentPreviewItemIndex = 1;
    if (b.tag == 3) c.currentPreviewItemIndex = 4;
    if (b.tag == 2) [self.navigationController pushViewController:c animated:YES];
    else [self presentViewController:c animated:YES completion:nil];
}
- (NSInteger)numberOfPreviewItemsInPreviewController:(QLPreviewController *)c { return _files.count; }
- (id)previewController:(QLPreviewController *)c previewItemAtIndex:(NSInteger)i { return _files[i]; }
- (void)previewControllerWillDismiss:(QLPreviewController *)c { [self say:[NSString stringWithFormat:@"leaves %ld", (long)c.currentPreviewItemIndex]]; }
- (void)previewControllerDidDismiss:(QLPreviewController *)c { [self say:[_said.text stringByAppendingString:@", gone"]]; }
@end

@interface App : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation App
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[Page new]];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([App class])); }
}
