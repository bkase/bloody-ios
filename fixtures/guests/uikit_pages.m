// links: WebKit
// Pages with scripts: what they change is seen, what they say the app hears.
#import <UIKit/UIKit.h>
@interface WKUserScript : NSObject
- (id)initWithSource:(NSString *)s injectionTime:(NSInteger)t forMainFrameOnly:(BOOL)m;
@end
@interface WKUserContentController : NSObject
- (void)addUserScript:(id)s;
- (void)addScriptMessageHandler:(id)h name:(NSString *)n;
- (void)addScriptMessageHandlerWithReply:(id)h contentWorld:(id)w name:(NSString *)n;
@end
@interface WKContentWorld : NSObject
+ (id)pageWorld;
@end
@interface WKWebViewConfiguration : NSObject
- (WKUserContentController *)userContentController;
@end
@interface WKScriptMessage : NSObject
- (id)body;
- (NSString *)name;
@end
@interface WKWebView : UIView
- (id)initWithFrame:(CGRect)f configuration:(id)c;
- (void)setNavigationDelegate:(id)d;
- (id)loadHTMLString:(NSString *)s baseURL:(id)u;
- (NSString *)title;
- (void)evaluateJavaScript:(NSString *)s completionHandler:(void (^)(id, NSError *))d;
@end
extern int printf(const char *, ...);
static NSString *const page = @"<!DOCTYPE html><html><head><meta name=viewport content='width=device-width'><title>Shop</title><style>.big{font-size:30px}</style></head><body onload=\"tell('onload')\">"
"<h1 id=head class='big a'>Hello &amp; welcome</h1><p>One<p class=x>Two <b>bold</b><ul><li>a<li>b<li data-key-one=k>c</ul><button id=more onclick='more()'>More</button> <a href='#x' id=l>Link</a><div id=out></div><form><input name=q value='v &quot;1&quot;'><textarea>t &lt; u</textarea><select><option value=1>A<option value=2 selected>B</select></form>"
"<script>function tell(x) { window.webkit.messageHandlers.app.postMessage(x) }\n"
"const $ = s => document.querySelector(s), $$ = s => [...document.querySelectorAll(s)];\n"
"tell([document.readyState, document.title, $('#head').innerText, $$('li').length, $$('p').map(p => p.textContent)]);\n"
"let n = 0; function more() { n++; $('#out').innerHTML = `<p class=\"big\">Tapped ${n}</p>`; tell('more ' + n) }\n"
"document.addEventListener('DOMContentLoaded', e => tell(e.type + ' ' + document.readyState)); window.addEventListener('load', () => tell('load ' + document.readyState));\n"
"tell({outer: $('p.x').outerHTML, key: $('li:last-child').dataset.keyOne, sel: $$('ul > li:nth-child(2n+1), h1.big.a, [name=q]').map(x => x.tagName), val: [$('input').value, $('textarea').value, $('select').value], not: $$('li:not([data-key-one])').length, closest: $('b').closest('p').className});\n"
"const d = document.createElement('div'); d.id = 'made'; d.className = 'one two'; d.classList.add('three'); d.classList.toggle('one'); d.style.fontSize = '20px'; d.style.setProperty('color', 'red'); d.append('text ', document.createElement('i')); d.lastChild.textContent = '<it>'; document.body.insertBefore(d, $('ul')); tell(d.outerHTML);\n"
"tell([d.parentNode === document.body, d.nextElementSibling.tagName, d.childNodes.length, d.contains(d.lastChild), getComputedStyle(d).color, d instanceof HTMLElement, String(d.previousSibling.className), document.getElementById('nope')]);\n"
"document.body.removeChild($('ul')); $('#head').insertAdjacentHTML('afterend', '<em>after</em>'); tell(document.body.children.length);\n"
"setTimeout((a) => { tell('timer ' + a); document.title = 'Later' }, 50, 'arg'); let k = 0; const t = setInterval(() => { if (++k == 3) { clearInterval(t); tell('ticks ' + k) } }, 20); requestAnimationFrame(t => tell(typeof t));\n"
"window.webkit.messageHandlers.ask.postMessage({q: 1}).then(a => tell(['answer', a])); window.webkit.messageHandlers.ask.postMessage('bad').catch(e => tell('refused ' + e.message));\n"
"$('#l').addEventListener('click', e => { e.preventDefault(); tell('link ' + e.target.id + ' ' + e.currentTarget.tagName) }); $('body').addEventListener('click', e => tell('bubbled ' + e.target.tagName));\n"
"localStorage.setItem('a', 5); localStorage.b = 'x'; tell([localStorage.a, localStorage.getItem('b'), localStorage.length, sessionStorage.getItem('z')]); document.cookie = 'c=1; path=/'; tell(document.cookie); tell([location.href, btoa('hi'), atob('aGk='), innerWidth]);\n"
"nope.nope()</script><script>tell('second script')</script></body></html>";
@interface Main : UIViewController
@end
@implementation Main { WKWebView *web; }
- (void)viewDidLoad {
    [super viewDidLoad];
    WKWebViewConfiguration *c = [[WKWebViewConfiguration alloc] init];
    [[c userContentController] addScriptMessageHandler:self name:@"app"];
    [[c userContentController] addScriptMessageHandlerWithReply:[[NSClassFromString(@"Answers") alloc] init] contentWorld:[WKContentWorld pageWorld] name:@"ask"];
    [[c userContentController] addUserScript:[[WKUserScript alloc] initWithSource:@"window.early = 1" injectionTime:0 forMainFrameOnly:YES]];
    [[c userContentController] addUserScript:[[WKUserScript alloc] initWithSource:@"tell('user script ' + typeof early)" injectionTime:1 forMainFrameOnly:YES]];
    web = [[WKWebView alloc] initWithFrame:[[self view] bounds] configuration:c];
    [web setNavigationDelegate:self];
    [[self view] addSubview:web];
    [web loadHTMLString:page baseURL:nil];
}
- (NSString *)flat:(id)x { return [[[x description] componentsSeparatedByString:@"\n"] componentsJoinedByString:@""]; }
- (void)userContentController:(id)u didReceiveScriptMessage:(WKScriptMessage *)m { printf("%s: %s\n", [[m name] UTF8String], [[self flat:[m body]] UTF8String]); }
- (void)webView:(id)v didFinishNavigation:(id)n {
    printf("finished %s\n", [[web title] UTF8String]);
    for (NSString *s in @[@"document.querySelector('em').outerHTML", @"document.body", @"x.y", @"document.querySelector('[')", @"document.body.innerText"])
        [web evaluateJavaScript:s completionHandler:^(id a, NSError *e) { printf("%s = %s, %ld %s\n", [s UTF8String], a ? [[self flat:a] UTF8String] : "nil", (long)[e code], e ? [[[[e userInfo] objectForKey:@"WKJavaScriptExceptionMessage"] description] UTF8String] : ""); }];
}
@end
@interface Answers : NSObject
@end
@implementation Answers
- (void)userContentController:(id)u didReceiveScriptMessage:(WKScriptMessage *)m replyHandler:(void (^)(id, NSString *))r {
    if ([[m body] isKindOfClass:[NSString class]]) r(nil, @"no such thing"); else r(@{@"got": [m body]}, nil);
}
@end
@interface Delegate : UIResponder
@property (nonatomic, retain) UIWindow *window;
@end
@implementation Delegate
- (BOOL)application:(id)a didFinishLaunchingWithOptions:(id)o {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    [self.window setRootViewController:[[Main alloc] init]];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"Delegate"); } }
