// flags: -fobjc-arc -fno-objc-exceptions
// links: UniformTypeIdentifiers
// Choosing files in all ways UIKit has, and putting files of the app's where a person finds them.
#import <UIKit/UIKit.h>

// What sdk/ does not declare: only this app uses it.
@interface UTType : NSObject
+ (instancetype)typeWithIdentifier:(NSString *)identifier;
@end
@interface UIDocumentPickerViewController : UIViewController
- (instancetype)initForOpeningContentTypes:(NSArray *)types;
- (instancetype)initForOpeningContentTypes:(NSArray *)types asCopy:(BOOL)copy;
- (instancetype)initForExportingURLs:(NSArray *)urls asCopy:(BOOL)copy;
@property (nonatomic, weak) id delegate;
@property (nonatomic) BOOL allowsMultipleSelection;
@end
@interface NSURL (Scope)
- (BOOL)startAccessingSecurityScopedResource;
- (void)stopAccessingSecurityScopedResource;
@end

@interface Page : UIViewController
@end
@implementation Page {
    NSUInteger _said;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    NSArray *names = @[ @"Text", @"Several", @"Folder", @"Save", @"Move" ];
    for (NSUInteger i = 0; i < names.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setTitle:names[i] forState:UIControlStateNormal];
        b.frame = CGRectMake(20, 80 + 44 * i, 200, 40);
        b.tag = i;
        [b addTarget:self action:@selector(open:) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:b];
    }
}
- (void)say:(NSString *)s {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(20, 320 + 24 * _said++, 360, 22)];
    l.text = s;
    [self.view addSubview:l];
}
- (NSURL *)file:(NSString *)name {
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:name];
    [[@"from the app" dataUsingEncoding:NSUTF8StringEncoding] writeToFile:path atomically:YES];
    return [NSURL fileURLWithPath:path];
}
- (void)open:(UIButton *)b {
    UIDocumentPickerViewController *c = nil;
    switch (b.tag) {
        case 0: c = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[ [UTType typeWithIdentifier:@"public.text"] ] asCopy:YES]; break;
        case 1:
            c = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[ [UTType typeWithIdentifier:@"public.item"] ]];
            c.allowsMultipleSelection = YES;
            break;
        case 2: c = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[ [UTType typeWithIdentifier:@"public.folder"] ]]; break;
        default: c = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[ [self file:b.tag == 3 ? @"Notes.txt" : @"Moved.txt"] ] asCopy:b.tag == 3]; break;
    }
    c.delegate = self;
    [self presentViewController:c animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)c didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    for (NSURL *u in urls) {
        BOOL lent = [u startAccessingSecurityScopedResource];
        BOOL folder = NO;
        NSFileManager *m = [NSFileManager defaultManager];
        [m fileExistsAtPath:u.path isDirectory:&folder];
        if (folder) [self say:[NSString stringWithFormat:@"folder of %lu", (unsigned long)[m contentsOfDirectoryAtPath:u.path error:nil].count]];
        else [self say:[NSString stringWithFormat:@"%@ %lu %@", u.lastPathComponent, (unsigned long)[NSData dataWithContentsOfURL:u].length, [u.path containsString:NSHomeDirectory()] ? @"own" : @"there"]];
        if (lent) [u stopAccessingSecurityScopedResource];
    }
    [self say:[NSString stringWithFormat:@"left %d %d", [[NSFileManager defaultManager] fileExistsAtPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"Notes.txt"]], [[NSFileManager defaultManager] fileExistsAtPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"Moved.txt"]]]];
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)c { [self say:@"cancelled"]; }
@end

@interface Delegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation Delegate
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.rootViewController = [Page new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"Delegate"); }
}
