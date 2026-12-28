// flags: -fobjc-arc -fno-objc-exceptions
// A share extension: it is started by `NSExtensionMain`, says what another app shares, and gives an
// item back or gives up.
#import <UIKit/UIKit.h>

@interface NSItemProvider : NSObject
- (BOOL)hasItemConformingToTypeIdentifier:(NSString *)type;
- (void)loadItemForTypeIdentifier:(NSString *)type options:(id)options completionHandler:(void (^)(id, NSError *))block;
@end
@interface NSExtensionItem : NSObject
@property (nonatomic, copy) NSArray *attachments;
@property (nonatomic, copy) NSAttributedString *attributedContentText;
@end
@interface NSExtensionContext : NSObject
@property (nonatomic, copy, readonly) NSArray *inputItems;
- (void)completeRequestReturningItems:(NSArray *)items completionHandler:(void (^)(BOOL))block;
- (void)cancelRequestWithError:(NSError *)error;
@end
@interface UIViewController (More)
@property (nonatomic, readonly) NSExtensionContext *extensionContext;
@end

@interface Page : UIViewController
@end
@implementation Page
- (void)button:(NSString *)title at:(CGFloat)y does:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.frame = CGRectMake(20, y, 200, 40);
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:b];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    UILabel *said = [[UILabel alloc] initWithFrame:CGRectMake(20, 60, 360, 30)];
    [self.view addSubview:said];
    [self button:@"Post" at:120 does:@selector(post)];
    [self button:@"Give Up" at:180 does:@selector(giveUp)];
    NSExtensionItem *item = self.extensionContext.inputItems[0];
    NSItemProvider *first = item.attachments[0];
    if ([first hasItemConformingToTypeIdentifier:@"public.url"]) {
        [first loadItemForTypeIdentifier:@"public.url" options:nil completionHandler:^(id url, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{ said.text = [NSString stringWithFormat:@"%@ at %@", [(id)item.attributedContentText string], [url host]]; });
        }];
    }
}
- (void)post {
    [self.extensionContext completeRequestReturningItems:@[ [[NSExtensionItem alloc] init] ] completionHandler:nil];
}
- (void)giveUp { [self.extensionContext cancelRequestWithError:[NSError errorWithDomain:@"Test" code:1 userInfo:@{ NSLocalizedDescriptionKey : @"no wish to" }]]; }
@end

int NSExtensionMain(int, char **);
int main(int argc, char **argv) { return NSExtensionMain(argc, argv); }
