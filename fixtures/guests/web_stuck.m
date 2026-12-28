// links: WebKit PDFKit
// `scrollTo` beyond the end of the page: until the script is over Apple's says 1300 where ours says 1194, the furthest there is.
// Boxes that stick to an edge while a page scrolls, and a page saved as a PDF and as an archive.
#import <UIKit/UIKit.h>
#if __has_include(<WebKit/WebKit.h>)
#import <WebKit/WebKit.h>
#import <PDFKit/PDFKit.h>
#include <stdio.h>
#else
extern int printf(const char *, ...);
extern void exit(int);
@interface WKPDFConfiguration : NSObject @property CGRect rect; @end
@interface WKWebView : UIView - (id)initWithFrame:(CGRect)f; - (id)loadHTMLString:(NSString *)s baseURL:(NSURL *)u; @property(assign) id navigationDelegate; @property(readonly) UIScrollView *scrollView;
- (void)evaluateJavaScript:(NSString *)s completionHandler:(void (^)(id, NSError *))b; - (void)createPDFWithConfiguration:(WKPDFConfiguration *)c completionHandler:(void (^)(NSData *, NSError *))b; - (void)createWebArchiveDataWithCompletionHandler:(void (^)(NSData *, NSError *))b; @end
@interface PDFPage : NSObject - (CGRect)boundsForBox:(long)b; @property(readonly) NSString *string; @end
@interface PDFDocument : NSObject - (id)initWithData:(NSData *)d; @property(readonly) unsigned long pageCount; - (PDFPage *)pageAtIndex:(unsigned long)i; @end
#endif
@interface Main : UIViewController @end
@implementation Main { WKWebView *web; }
- (void)viewDidLoad {
    [super viewDidLoad];
    web = [[WKWebView alloc] initWithFrame:CGRectMake(0, 100, 320, 400)]; web.navigationDelegate = (id)self; [self.view addSubview:web];
    [web loadHTMLString:@"<!DOCTYPE html><html><head><title>Stuck</title><meta name=viewport content='width=device-width,initial-scale=1'><style>body{margin:0;font:16px sans-serif}h2{position:sticky;top:0;margin:0;height:30px;background:#fc8}section{height:300px;background:#def}section+section{background:#dfd}"
        "#foot{position:sticky;bottom:10px;height:20px;background:#88f}#side{width:200px;height:100px;overflow:auto;position:relative}#side div{width:600px;height:400px;background:linear-gradient(red,blue)}#side b{display:block;position:sticky;left:5px;top:8px;width:40px;height:20px;background:#fff}#far{height:700px}table{border-collapse:collapse}th{position:sticky;top:30px;height:24px;padding:0;background:#ccc}td{height:50px;padding:0}</style></head>"
        "<body><section id=a><h2 id=ha>First</h2>one</section><section id=b><h2 id=hb>Second</h2>two</section><div id=side><div><b id=c>c</b></div></div><table id=t><tr><th id=th>Head</th></tr><tr><td>1</td></tr><tr><td>2</td></tr><tr><td>3</td></tr></table><div id=far>far</div><div id=foot>foot</div></body></html>" baseURL:nil];
}
- (void)ask:(NSString *)s then:(void (^)(void))next { [web evaluateJavaScript:s completionHandler:^(id v, NSError *e) { printf("%s\n", [(v ? [v description] : [e description]) UTF8String]); next(); }]; }
- (void)webView:(id)w didFinishNavigation:(id)n {
    NSString *all = @"window.at = () => scrollY + ': ' + ['ha', 'hb', 'c', 'th', 'foot'].map(i => { let r = document.getElementById(i).getBoundingClientRect(); return i + ' ' + Math.round(r.left) + ',' + Math.round(r.top) }).join('  '); at()";
    [self ask:all then:^{ [self ask:@"scrollTo(0, 100); at()" then:^{ [self ask:@"scrollTo(0, 285); at()" then:^{ [self ask:@"side.scrollTo(100, 50); at()" then:^{ [self ask:@"side.scrollTo(390, 300); scrollTo(0, 740); at()" then:^{ [self ask:@"scrollTo(0, 1300); at()" then:^{
        [self ask:@"scrollTo(0, 0); [document.documentElement.scrollHeight, getComputedStyle(ha).position, ha.offsetTop, CSS.supports('position', 'sticky')].join(' ')" then:^{ [self files]; }]; }]; }]; }]; }]; }]; }];
}
- (void)files {
    [web createPDFWithConfiguration:nil completionHandler:^(NSData *d, NSError *e) {
        PDFDocument *f = [[PDFDocument alloc] initWithData:d]; CGRect r = [[f pageAtIndex:0] boundsForBox:0];
        NSString *s = [[f pageAtIndex:0] string]; printf("PDF %lu pages, %g x %g, says First %d, foot %d\n", (unsigned long)f.pageCount, r.size.width, r.size.height, [s rangeOfString:@"First"].length > 0, [s rangeOfString:@"foot"].length > 0);
        WKPDFConfiguration *c = [WKPDFConfiguration new]; printf("no part: %d\n", CGRectIsNull(c.rect)); c.rect = CGRectMake(10, 20, 100, 50);
        [self->web createPDFWithConfiguration:c completionHandler:^(NSData *d, NSError *e) {
            CGRect r = [[[[PDFDocument alloc] initWithData:d] pageAtIndex:0] boundsForBox:0]; printf("a part %g x %g\n", r.size.width, r.size.height);
            [self->web createWebArchiveDataWithCompletionHandler:^(NSData *d, NSError *e) {
                NSDictionary *p = [NSPropertyListSerialization propertyListWithData:d options:0 format:0 error:0], *m = p[@"WebMainResource"];
                printf("archive %s: %s; %s\n", [[[p allKeys] componentsJoinedByString:@" "] UTF8String], [[[[m allKeys] sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@" "] UTF8String], [[NSString stringWithFormat:@"%@ %@ %@", m[@"WebResourceMIMEType"], m[@"WebResourceTextEncodingName"], m[@"WebResourceURL"]] UTF8String]);
                NSString *h = [[NSString alloc] initWithData:m[@"WebResourceData"] encoding:4]; printf("%d %d\n", [h hasPrefix:@"<!DOCTYPE html>"] || [h hasPrefix:@"<html"], [h rangeOfString:@"Second"].length > 0); exit(0); }]; }]; }];
}
@end
@interface Delegate : UIResponder @property(nonatomic, retain) UIWindow *window; @end
@implementation Delegate
- (BOOL)application:(id)a didFinishLaunchingWithOptions:(id)o { self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]]; self.window.rootViewController = [Main new]; [self.window makeKeyAndVisible]; return YES; }
@end
int main(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"Delegate"); } }
