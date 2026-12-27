// flags: -fobjc-arc -fno-objc-exceptions
// links: Photos PhotosUI
// Choosing photos in both ways UIKit has, and what the app gets: pictures, files, bytes, names.
#import <UIKit/UIKit.h>

// What sdk/ does not declare: only this app uses it.
@interface UIImagePickerController : UINavigationController
@property (nonatomic, weak) id delegate;
@property (nonatomic) BOOL allowsEditing;
@end
@interface UIImage (Files)
+ (UIImage *)imageWithContentsOfFile:(NSString *)path;
@end
@interface PHPhotoLibrary : NSObject
+ (instancetype)sharedPhotoLibrary;
@end
@interface PHPickerFilter : NSObject
+ (instancetype)imagesFilter;
+ (instancetype)videosFilter;
@end
@interface PHPickerConfiguration : NSObject
- (instancetype)initWithPhotoLibrary:(PHPhotoLibrary *)library;
@property (nonatomic) NSInteger selectionLimit;
@property (nonatomic, copy) PHPickerFilter *filter;
@end
@interface NSItemProvider : NSObject
@property (nonatomic, copy) NSString *suggestedName;
@property (nonatomic, readonly) NSArray *registeredTypeIdentifiers;
- (BOOL)canLoadObjectOfClass:(Class)c;
- (id)loadObjectOfClass:(Class)c completionHandler:(void (^)(id, NSError *))done;
- (id)loadFileRepresentationForTypeIdentifier:(NSString *)type completionHandler:(void (^)(NSURL *, NSError *))done;
- (id)loadDataRepresentationForTypeIdentifier:(NSString *)type completionHandler:(void (^)(NSData *, NSError *))done;
@end
@interface PHPickerResult : NSObject
@property (nonatomic, readonly) NSItemProvider *itemProvider;
@property (nonatomic, readonly) NSString *assetIdentifier;
@end
@interface PHPickerViewController : UIViewController
- (instancetype)initWithConfiguration:(PHPickerConfiguration *)configuration;
@property (nonatomic, weak) id delegate;
@end

@interface Page : UIViewController
@end
@implementation Page {
    NSMutableArray *_said;
    UIImageView *_shown;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    NSArray *names = @[ @"Old", @"Edited", @"One", @"Several", @"Films" ];
    for (NSUInteger i = 0; i < names.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setTitle:names[i] forState:UIControlStateNormal];
        b.frame = CGRectMake(20, 80 + 44 * i, 200, 40);
        b.tag = i;
        [b addTarget:self action:@selector(open:) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:b];
    }
    _said = [NSMutableArray array];
    _shown = [[UIImageView alloc] initWithFrame:CGRectMake(20, 540, 240, 160)];
    [self.view addSubview:_shown];
}
- (void)say:(NSString *)s {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(20, 320 + 24 * _said.count, 360, 22)];
    l.text = s;
    [self.view addSubview:l];
    [_said addObject:l];
}
- (void)open:(UIButton *)b {
    [_said makeObjectsPerformSelector:@selector(removeFromSuperview)];
    [_said removeAllObjects];
    if (b.tag < 2) {
        UIImagePickerController *p = [UIImagePickerController new];
        p.allowsEditing = b.tag == 1;
        p.delegate = self;
        return [self presentViewController:p animated:YES completion:nil];
    }
    PHPickerConfiguration *c = b.tag == 3 ? [[PHPickerConfiguration alloc] initWithPhotoLibrary:[PHPhotoLibrary sharedPhotoLibrary]] : [PHPickerConfiguration new];
    c.filter = b.tag == 4 ? [PHPickerFilter videosFilter] : [PHPickerFilter imagesFilter];
    if (b.tag == 3) c.selectionLimit = 2;
    PHPickerViewController *p = [[PHPickerViewController alloc] initWithConfiguration:c];
    p.delegate = self;
    [self presentViewController:p animated:YES completion:nil];
}
- (void)imagePickerController:(UIImagePickerController *)p didFinishPickingMediaWithInfo:(NSDictionary *)info {
    UIImage *whole = info[@"UIImagePickerControllerOriginalImage"], *cut = info[@"UIImagePickerControllerEditedImage"];
    NSURL *file = info[@"UIImagePickerControllerImageURL"];
    [self say:[NSString stringWithFormat:@"%@ %.0fx%.0f cut %.0fx%.0f", info[@"UIImagePickerControllerMediaType"], whole.size.width, whole.size.height, cut.size.width, cut.size.height]];
    UIImage *again = [UIImage imageWithContentsOfFile:file.path];
    [self say:[NSString stringWithFormat:@"file %@ %.0fx%.0f", file.pathExtension, again.size.width, again.size.height]];
    _shown.image = cut ?: whole;
    [p dismissViewControllerAnimated:YES completion:nil];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)p {
    [self say:@"old cancelled"];
    [p dismissViewControllerAnimated:YES completion:nil];
}
- (void)picker:(PHPickerViewController *)p didFinishPicking:(NSArray *)results {
    [self say:[NSString stringWithFormat:@"%lu chosen", (unsigned long)results.count]];
    for (PHPickerResult *r in results) {
        NSItemProvider *i = r.itemProvider;
        [self say:[NSString stringWithFormat:@"%@ %@ %@ %d", i.suggestedName, [i.registeredTypeIdentifiers componentsJoinedByString:@","], r.assetIdentifier ? @"known" : @"unknown", [i canLoadObjectOfClass:[UIImage class]]]];
        [i loadObjectOfClass:[UIImage class] completionHandler:^(id image, NSError *e) {
            dispatch_async(dispatch_get_main_queue(), ^{
                self->_shown.image = image;
                [self say:[NSString stringWithFormat:@"image %.0fx%.0f", [image size].width, [image size].height]];
            });
        }];
        if (results.count == 1) [i loadFileRepresentationForTypeIdentifier:@"public.image" completionHandler:^(NSURL *u, NSError *e) {
            NSUInteger n = [NSData dataWithContentsOfURL:u].length;
            dispatch_async(dispatch_get_main_queue(), ^{ [self say:[NSString stringWithFormat:@"file %@ %d", u.pathExtension, n > 1000]]; });
        }];
    }
    [p dismissViewControllerAnimated:YES completion:nil];
}
@end

@interface Delegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation Delegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Page new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"Delegate"); } }
