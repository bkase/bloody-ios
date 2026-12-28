// links: PencilKit GLKit OpenGLES
// A canvas one draws on, with three tools, and below it a view that OpenGL fills.
#import <UIKit/UIKit.h>
#if __has_include(<PencilKit/PencilKit.h>)
#import <PencilKit/PencilKit.h>
#import <GLKit/GLKit.h>
#import <OpenGLES/ES2/gl.h>
#else
@interface PKTool : NSObject @end
@interface PKInkingTool : PKTool - (id)initWithInkType:(NSString *)t color:(UIColor *)c width:(double)w; @end
@interface PKEraserTool : PKTool - (id)initWithEraserType:(long)t; @end
@interface PKDrawing : NSObject @property(readonly) NSArray *strokes; @property(readonly) CGRect bounds; - (NSData *)dataRepresentation; - (id)initWithData:(NSData *)d error:(NSError **)e; - (UIImage *)imageFromRect:(CGRect)r scale:(double)s; @end
@interface PKCanvasView : UIScrollView @property(copy) PKDrawing *drawing; @property(copy) PKTool *tool; @property long drawingPolicy; @end
extern NSString *PKInkTypePen, *PKInkTypeMarker;
@interface EAGLContext : NSObject - (id)initWithAPI:(unsigned long)a; @end
@interface GLKView : UIView @property(assign) id delegate; @property(retain) EAGLContext *context; - (id)initWithFrame:(CGRect)f context:(EAGLContext *)c; - (UIImage *)snapshot; @end
void glClearColor(float, float, float, float), glClear(unsigned), glEnable(unsigned), glDisable(unsigned), glScissor(int, int, int, int);
#endif
@interface Pad : UIViewController @end
@implementation Pad { PKCanvasView *canvas; UILabel *says; GLKView *gl; UIImageView *copy; }
- (void)viewDidLoad { [super viewDidLoad]; self.view.backgroundColor = UIColor.systemBackgroundColor;
    canvas = [[PKCanvasView alloc] initWithFrame:CGRectMake(20, 80, 350, 300)]; canvas.backgroundColor = UIColor.secondarySystemBackgroundColor; canvas.drawingPolicy = 1; canvas.delegate = (id)self; canvas.tool = [[PKInkingTool alloc] initWithInkType:PKInkTypePen color:UIColor.systemBlueColor width:6]; [self.view addSubview:canvas];
    UISegmentedControl *s = [[UISegmentedControl alloc] initWithItems:@[@"Pen", @"Marker", @"Eraser"]]; s.frame = CGRectMake(20, 400, 350, 32); s.selectedSegmentIndex = 0; [s addTarget:self action:@selector(pick:) forControlEvents:UIControlEventValueChanged]; [self.view addSubview:s];
    says = [[UILabel alloc] initWithFrame:CGRectMake(20, 440, 350, 24)]; says.text = @"nothing yet"; [self.view addSubview:says];
    copy = [[UIImageView alloc] initWithFrame:CGRectMake(20, 480, 165, 140)]; copy.contentMode = UIViewContentModeScaleAspectFit; copy.layer.borderWidth = 1; [self.view addSubview:copy];
    gl = [[GLKView alloc] initWithFrame:CGRectMake(205, 480, 165, 140) context:[[EAGLContext alloc] initWithAPI:2]]; gl.delegate = (id)self; [self.view addSubview:gl]; }
- (void)viewDidAppear:(BOOL)a { [super viewDidAppear:a]; [gl performSelector:@selector(display)]; }
- (void)pick:(UISegmentedControl *)s { canvas.tool = s.selectedSegmentIndex == 0 ? [[PKInkingTool alloc] initWithInkType:PKInkTypePen color:UIColor.systemBlueColor width:6] : s.selectedSegmentIndex == 1 ? [[PKInkingTool alloc] initWithInkType:PKInkTypeMarker color:UIColor.systemOrangeColor width:24] : [[PKEraserTool alloc] initWithEraserType:0]; }
- (void)canvasViewDrawingDidChange:(PKCanvasView *)c { NSData *d = [c.drawing dataRepresentation]; PKDrawing *again = [[PKDrawing alloc] initWithData:d error:NULL]; says.text = [NSString stringWithFormat:@"%lu strokes, %lu again", (unsigned long)c.drawing.strokes.count, (unsigned long)again.strokes.count]; copy.image = [again imageFromRect:c.bounds scale:2]; }
- (void)glkView:(GLKView *)v drawInRect:(CGRect)r { glClearColor(0.2, 0.6, 0.4, 1); glClear(0x4000); glEnable(0xc11); glScissor(0, 0, 150, 120); glClearColor(1, 0.8, 0.2, 1); glClear(0x4000); glDisable(0xc11); }
@end
@interface Main : UIResponder <UIApplicationDelegate> @property(retain, nonatomic) UIWindow *window; @end
@implementation Main
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o { self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds]; self.window.rootViewController = [Pad new]; [self.window makeKeyAndVisible]; return YES; }
@end
int main(int c, char **v) { @autoreleasepool { return UIApplicationMain(c, v, nil, @"Main"); } }
