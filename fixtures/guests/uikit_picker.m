// links: PencilKit
// A canvas with PencilKit's palette of tools below it.
#import <UIKit/UIKit.h>
#if __has_include(<PencilKit/PencilKit.h>)
#import <PencilKit/PencilKit.h>
#else
@interface PKDrawing : NSObject @property(readonly) NSArray *strokes; @end
@interface PKTool : NSObject @end
@interface PKCanvasView : UIScrollView @property(copy) PKDrawing *drawing; @property(copy) PKTool *tool; @property long drawingPolicy; @end
@interface PKToolPicker : NSObject @property(strong) PKTool *selectedTool; @property(readonly) BOOL isVisible; - (void)addObserver:(id)o; - (void)setVisible:(BOOL)v forFirstResponder:(UIResponder *)r; - (CGRect)frameObscuredInView:(UIView *)v; @end
#endif
extern int printf(const char *, ...);
@interface Pad : UIViewController @end
@implementation Pad { PKCanvasView *canvas; UILabel *says; PKToolPicker *picker; }
- (void)viewDidLoad { [super viewDidLoad]; self.view.backgroundColor = UIColor.systemBackgroundColor;
    canvas = [[PKCanvasView alloc] initWithFrame:CGRectMake(20, 80, 350, 300)]; canvas.backgroundColor = UIColor.secondarySystemBackgroundColor; canvas.drawingPolicy = 1; canvas.delegate = (id)self; [self.view addSubview:canvas];
    says = [[UILabel alloc] initWithFrame:CGRectMake(20, 440, 350, 24)]; says.text = @"nothing yet"; [self.view addSubview:says];
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem]; b.frame = CGRectMake(20, 480, 200, 40); [b setTitle:@"Done" forState:0]; [b addTarget:self action:@selector(done) forControlEvents:UIControlEventTouchUpInside]; [self.view addSubview:b];
}
- (void)viewDidAppear:(BOOL)a { [super viewDidAppear:a]; picker = [PKToolPicker new]; [picker setVisible:YES forFirstResponder:canvas]; [picker addObserver:canvas]; [picker addObserver:(id)self]; printf("first %d\n", [canvas becomeFirstResponder]); }
- (void)done { [canvas resignFirstResponder]; }
- (void)toolPickerSelectedToolDidChange:(PKToolPicker *)p { printf("picked %s\n", [NSStringFromClass([p.selectedTool class]) UTF8String]); }
- (void)toolPickerVisibilityDidChange:(PKToolPicker *)p { printf("visible %d, hides %d\n", p.isVisible, !CGRectIsNull([p frameObscuredInView:self.view])); }
- (void)canvasViewDrawingDidChange:(PKCanvasView *)c { says.text = [NSString stringWithFormat:@"%lu strokes", (unsigned long)c.drawing.strokes.count]; }
@end
@interface Main : UIResponder <UIApplicationDelegate> @property(retain, nonatomic) UIWindow *window; @end
@implementation Main
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o { self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds]; self.window.rootViewController = [Pad new]; [self.window makeKeyAndVisible]; return YES; }
@end
int main(int c, char **v) { @autoreleasepool { return UIApplicationMain(c, v, nil, @"Main"); } }
