// links: Metal MetalKit
// A view that Metal draws sixty times a second, and a layer the app paints and shows itself after it
// committed the work. Nothing is computed for frames that nobody sees; a picture has what the last one says.
#import <UIKit/UIKit.h>
#import <Metal/Metal.h>
extern int printf(const char *, ...);
extern id MTLCreateSystemDefaultDevice(void);
@interface MTKView : UIView
- (id)initWithFrame:(CGRect)r device:(id)d;
@property (nonatomic, assign) id delegate;
@property (nonatomic) MTLClearColor clearColor;
@property (nonatomic) NSUInteger colorPixelFormat;
@property (nonatomic) CGSize drawableSize;
@property (nonatomic, getter=isPaused) BOOL paused;
@property (nonatomic, readonly) id currentDrawable;
@property (nonatomic, readonly) id currentRenderPassDescriptor;
@end
@interface CAMetalLayer : CALayer
@property (retain) id device;
@property BOOL framebufferOnly;
@property CGSize drawableSize;
- (id)nextDrawable;
@end
@interface NSObject (Drawable)
- (id)texture;
- (void)present;
@end
static NSString *const code = @"#include <metal_stdlib>\n"
"using namespace metal;\n"
"struct Out { float4 place [[position]]; float3 color; };\n"
"vertex Out corner(uint i [[vertex_id]], constant float &turn [[buffer(0)]]) {\n"
"    float a = turn + float(i) * 2.0943951;\n"
"    Out o; o.place = float4(0.9 * sin(a), 0.9 * cos(a), 0, 1); o.color = float3(i == 0, i == 1, i == 2); return o;\n"
"}\n"
"fragment float4 paint(Out in [[stage_in]]) { return float4(in.color, 1); }\n"
"kernel void rings(texture2d<float, access::write> out [[texture(0)]], constant float &far [[buffer(0)]], uint2 at [[thread_position_in_grid]]) {\n"
"    float2 p = float2(at) / float(out.get_width()) - 0.5;\n"
"    float v = 0.5 + 0.5 * cos(length(p) * 60.0 - far);\n"
"    out.write(float4(v, 0.3, 1.0 - v, 1), at);\n"
"}\n";
@interface Main : UIViewController
@end
@interface Rings : UIView
@end
@implementation Rings
+ (Class)layerClass { return [CAMetalLayer class]; }
@end
@implementation Main {
    id device, queue, triangle, rings; MTKView *view; Rings *other; UILabel *label; int frames; float far;
}
- (void)viewDidLoad {
    [[self view] setBackgroundColor:[UIColor whiteColor]];
    device = MTLCreateSystemDefaultDevice();
    queue = [device newCommandQueue];
    NSError *e = nil;
    id library = [device newLibraryWithSource:code options:nil error:&e];
    if (!library) printf("%s\n", [[e localizedDescription] UTF8String]);
    MTLRenderPipelineDescriptor *d = [[MTLRenderPipelineDescriptor alloc] init];
    [d setVertexFunction:[library newFunctionWithName:@"corner"]];
    [d setFragmentFunction:[library newFunctionWithName:@"paint"]];
    [[[d colorAttachments] objectAtIndexedSubscript:0] setPixelFormat:80];
    triangle = [device newRenderPipelineStateWithDescriptor:d error:&e];
    rings = [device newComputePipelineStateWithFunction:[library newFunctionWithName:@"rings"] error:&e];
    view = [[MTKView alloc] initWithFrame:CGRectMake(51, 100, 300, 300) device:device];
    [view setClearColor:(MTLClearColor){ 0.9, 0.9, 0.95, 1 }];
    [view setDelegate:self];
    [[self view] addSubview:view];
    other = [[Rings alloc] initWithFrame:CGRectMake(101, 430, 200, 200)];
    [(CAMetalLayer *)[other layer] setDevice:device];
    [(CAMetalLayer *)[other layer] setFramebufferOnly:NO];
    [(CAMetalLayer *)[other layer] setDrawableSize:CGSizeMake(600, 600)];
    [[self view] addSubview:other];
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:@"More" forState:0];
    [b setFrame:CGRectMake(101, 660, 200, 44)];
    [b addTarget:self action:@selector(more) forControlEvents:UIControlEventTouchUpInside];
    [[self view] addSubview:b];
    [self paint];
}
- (void)more { far += 3.1415927f; [view setPaused:![view isPaused]]; [self paint]; printf("frames %s, %s\n", frames > 20 ? "many" : "few", [view isPaused] ? "stopped" : "running"); }
- (void)paint {
    id drawable = [(CAMetalLayer *)[other layer] nextDrawable], buffer = [queue commandBuffer], e = [buffer computeCommandEncoder];
    [e setComputePipelineState:rings];
    [e setTexture:[drawable texture] atIndex:0];
    [e setBytes:&far length:4 atIndex:0];
    [e dispatchThreads:MTLSizeMake(600, 600, 1) threadsPerThreadgroup:MTLSizeMake(8, 8, 1)];
    [e endEncoding];
    [buffer commit];
    [drawable present];
}
- (void)mtkView:(MTKView *)v drawableSizeWillChange:(CGSize)s { printf("size %d %d\n", (int)s.width, (int)s.height); }
- (void)drawInMTKView:(MTKView *)v {
    float turn = frames++ * 0.01f;
    id buffer = [queue commandBuffer], e = [buffer renderCommandEncoderWithDescriptor:[v currentRenderPassDescriptor]];
    [e setRenderPipelineState:triangle];
    [e setVertexBytes:&turn length:4 atIndex:0];
    [e drawPrimitives:3 vertexStart:0 vertexCount:3];
    [e endEncoding];
    [buffer presentDrawable:[v currentDrawable]];
    [buffer commit];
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
