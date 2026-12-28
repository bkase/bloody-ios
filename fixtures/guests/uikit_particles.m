// links: QuartzCore
// Particles: sizes, spreads, shapes, colors, spin, those that others give birth to, additive ones.
#import <UIKit/UIKit.h>
#if __has_include(<QuartzCore/CAEmitterLayer.h>)
#import <QuartzCore/QuartzCore.h>
#else
double CGColorGetAlpha(CGColorRef);
@interface UIImage (More) @property(readonly) CGImageRef CGImage; @property(readonly) CGFloat scale; @end
@interface UIGraphicsImageRendererContext : NSObject @end
@interface UIGraphicsImageRenderer : NSObject - (id)initWithSize:(CGSize)s; - (UIImage *)imageWithActions:(void (^)(UIGraphicsImageRendererContext *))b; @end
@interface CAEmitterCell : NSObject <NSCopying>
+ (instancetype)emitterCell; @property(copy) NSString *name; @property(getter=isEnabled) BOOL enabled; @property float birthRate, lifetime, lifetimeRange; @property CGFloat emissionLatitude, emissionLongitude, emissionRange, velocity, velocityRange, xAcceleration, yAcceleration, scale, scaleRange, scaleSpeed, spin, spinRange; @property CGColorRef color; @property float redRange, greenRange, blueRange, alphaRange, redSpeed, greenSpeed, blueSpeed, alphaSpeed; @property(strong) id contents; @property CGFloat contentsScale; @property(copy) NSArray *emitterCells; @property CFTimeInterval beginTime, duration;
@end
@interface CAEmitterLayer : CALayer
@property(copy) NSArray *emitterCells; @property float birthRate, lifetime, velocity, scale, spin; @property CGPoint emitterPosition; @property CGSize emitterSize; @property(copy) NSString *emitterShape, *emitterMode, *renderMode; @property unsigned seed;
@end
extern NSString *const kCAEmitterLayerPoint, *const kCAEmitterLayerLine, *const kCAEmitterLayerRectangle, *const kCAEmitterLayerCircle, *const kCAEmitterLayerOutline, *const kCAEmitterLayerVolume, *const kCAEmitterLayerSurface, *const kCAEmitterLayerAdditive, *const kCAEmitterLayerPoints;
#endif
@interface Show : UIViewController @end
@implementation Show { CAEmitterLayer *last; UILabel *says; }
static UIImage *dot(CGFloat side, UIColor *c, BOOL square) {
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *x) { [c setFill]; if (square) UIRectFill(CGRectMake(0, 0, side, side)); else [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, side, side)] fill]; }];
}
static CAEmitterCell *cell(UIImage *i, float rate, float life) { CAEmitterCell *c = [CAEmitterCell emitterCell]; c.contents = (id)i.CGImage; c.contentsScale = i.scale; c.birthRate = rate; c.lifetime = life; return c; }
- (CAEmitterLayer *)box:(int)n cell:(CAEmitterCell *)c {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(12 + (n % 3) * 126, 70 + (n / 3) * 136, 114, 124)]; v.backgroundColor = [UIColor colorWithWhite:0.12 alpha:1]; v.clipsToBounds = YES; [self.view addSubview:v];
    CAEmitterLayer *l = [CAEmitterLayer layer]; l.frame = v.bounds; l.emitterPosition = CGPointMake(57, 62); l.emitterCells = @[c]; [v.layer addSublayer:l]; return l;
}
- (void)viewDidLoad { [super viewDidLoad]; self.view.backgroundColor = UIColor.whiteColor;
    says = [[UILabel alloc] initWithFrame:CGRectMake(12, 760, 366, 24)]; [self.view addSubview:says];
    UIImage *small = dot(4, UIColor.whiteColor, NO), *flag = dot(10, UIColor.whiteColor, YES);
    // 0: how far a range of speeds and of angles goes: 40 ± 20 points in one second, half a turn.
    CAEmitterCell *a = cell(small, 1500, 1); a.velocity = 40; a.velocityRange = 20; a.emissionRange = M_PI / 2; a.color = [UIColor colorWithRed:0 green:1 blue:1 alpha:1].CGColor; [self box:0 cell:a];
    // 1: a circle's edge, outward.
    CAEmitterCell *b = cell(small, 1500, 0.5); b.velocity = 40; b.color = [UIColor colorWithRed:1 green:0.5 blue:0 alpha:1].CGColor; CAEmitterLayer *lb = [self box:1 cell:b]; lb.emitterShape = kCAEmitterLayerCircle; lb.emitterMode = kCAEmitterLayerOutline; lb.emitterSize = CGSizeMake(30, 30);
    // 2: a circle, all of it.
    CAEmitterCell *c = cell(small, 1500, 0.5); c.color = [UIColor colorWithRed:0 green:1 blue:0 alpha:1].CGColor; CAEmitterLayer *lc = [self box:2 cell:c]; lc.emitterShape = kCAEmitterLayerCircle; lc.emitterSize = CGSizeMake(30, 30);
    // 3: a line, falling.
    CAEmitterCell *d = cell(small, 300, 1); d.yAcceleration = 100; d.velocity = 0; CAEmitterLayer *ld = [self box:3 cell:d]; ld.emitterShape = kCAEmitterLayerLine; ld.emitterSize = CGSizeMake(80, 40); ld.emitterPosition = CGPointMake(57, 10);
    // 4: the edge of a rectangle; 5: all of one.
    CAEmitterCell *e = cell(small, 1500, 0.3); CAEmitterLayer *le = [self box:4 cell:e]; le.emitterShape = kCAEmitterLayerRectangle; le.emitterMode = kCAEmitterLayerOutline; le.emitterSize = CGSizeMake(80, 60);
    CAEmitterCell *f = cell(small, 1500, 0.3); f.velocity = 60; CAEmitterLayer *lf = [self box:5 cell:f]; lf.emitterShape = kCAEmitterLayerRectangle; lf.emitterSize = CGSizeMake(60, 40);
    // 6: turning and growing on the way to the right, from yellow to red.
    CAEmitterCell *g = cell(flag, 4, 2); g.velocity = 50; g.spin = M_PI / 4; g.scale = 0.5; g.scaleSpeed = 0.5; g.color = [UIColor colorWithRed:1 green:1 blue:0 alpha:1].CGColor; g.greenSpeed = -0.5; g.alphaSpeed = -0.2; CAEmitterLayer *lg = [self box:6 cell:g]; lg.emitterPosition = CGPointMake(10, 62);
    // 7: one going up that gives birth to others.
    CAEmitterCell *h = cell(small, 1, 2); h.name = @"up"; h.velocity = 50; h.emissionLongitude = -M_PI / 2; CAEmitterCell *i = cell(small, 40, 0.5); i.name = @"trail"; i.velocity = 60; i.color = UIColor.redColor.CGColor; h.emitterCells = @[i]; last = [self box:7 cell:h]; last.emitterPosition = CGPointMake(57, 110);
    // 8: colors that add up.
    CAEmitterCell *j = cell(dot(30, UIColor.whiteColor, NO), 60, 0.5); j.color = [UIColor colorWithRed:0.4 green:0.1 blue:0.05 alpha:1].CGColor; j.velocity = 80; j.emissionRange = 2 * M_PI; CAEmitterLayer *lj = [self box:8 cell:j]; lj.renderMode = kCAEmitterLayerAdditive;
    // 9: a scale of 1 ± 0.5; 10: colors of 0.5 ± 0.5; 11: a cone all around.
    CAEmitterCell *k = cell(flag, 30, 1); k.scaleRange = 0.5; k.velocity = 60; k.color = [UIColor colorWithRed:0 green:0 blue:1 alpha:1].CGColor; CAEmitterLayer *lk = [self box:9 cell:k]; lk.emitterPosition = CGPointMake(10, 62);
    CAEmitterCell *m = cell(flag, 300, 0.3); m.color = [UIColor colorWithWhite:0.5 alpha:1].CGColor; m.redRange = m.greenRange = m.blueRange = 0.5; CAEmitterLayer *lm = [self box:10 cell:m]; lm.emitterShape = kCAEmitterLayerRectangle; lm.emitterSize = CGSizeMake(90, 90);
    CAEmitterCell *o = cell(small, 1500, 1); o.velocity = 45; o.emissionRange = 2 * M_PI; [self box:11 cell:o];
    UIButton *stop = [UIButton buttonWithType:UIButtonTypeSystem]; stop.frame = CGRectMake(12, 790, 120, 40); [stop setTitle:@"Stop trail" forState:UIControlStateNormal]; [stop addTarget:self action:@selector(stop) forControlEvents:UIControlEventTouchUpInside]; [self.view addSubview:stop];
    CAEmitterCell *z = [CAEmitterCell emitterCell]; CAEmitterLayer *y = [CAEmitterLayer layer];
    NSLog(@"cell %g %g %g %g %d %@ %g", z.scale, z.birthRate, z.lifetime, z.contentsScale, (int)z.enabled, z.name, CGColorGetAlpha(z.color));
    NSLog(@"layer %g %g %g %g %g %@ %@ %@ %u %@", y.birthRate, y.lifetime, y.velocity, y.scale, y.spin, y.emitterShape, y.emitterMode, y.renderMode, y.seed, y.emitterCells);
}
- (void)stop { [last setValue:@0 forKeyPath:@"emitterCells.up.emitterCells.trail.birthRate"]; NSNumber *n = [last valueForKeyPath:@"emitterCells.up.velocity"]; says.text = [NSString stringWithFormat:@"%@ %@", n, [last valueForKeyPath:@"emitterCells.up.emitterCells.trail.birthRate"]]; }
@end
@interface Main : UIResponder <UIApplicationDelegate> @property(retain, nonatomic) UIWindow *window; @end
@implementation Main
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o { self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds]; self.window.rootViewController = [Show new]; [self.window makeKeyAndVisible]; return YES; }
@end
int main(int c, char **v) { @autoreleasepool { return UIApplicationMain(c, v, nil, @"Main"); } }
