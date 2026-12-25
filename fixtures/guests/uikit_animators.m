// flags: -fobjc-arc -fno-objc-exceptions
// Animations that are held, driven by hand, turned back and stopped, keyframes, and views that turn
// into others. Every button does one thing with a box; what is shown and what is set is written down
// in parts of 100 points.
#import <UIKit/UIKit.h>

// What sdk/ does not declare: only this app uses it.
@interface CALayer (More)
- (CALayer *)presentationLayer;
@property float opacity;
@property CGPoint position;
@end
@interface UICubicTimingParameters : NSObject
- (instancetype)initWithAnimationCurve:(NSInteger)curve;
@end
@interface UISpringTimingParameters : NSObject
- (instancetype)initWithDampingRatio:(CGFloat)ratio;
- (instancetype)initWithMass:(CGFloat)m stiffness:(CGFloat)s damping:(CGFloat)d initialVelocity:(CGVector)v;
@end
@interface UIViewPropertyAnimator : NSObject
- (instancetype)initWithDuration:(double)s curve:(NSInteger)curve animations:(void (^)(void))run;
- (instancetype)initWithDuration:(double)s timingParameters:(id)timing;
+ (instancetype)runningPropertyAnimatorWithDuration:(double)s delay:(double)d options:(NSUInteger)o animations:(void (^)(void))run completion:(void (^)(NSInteger))done;
- (void)addAnimations:(void (^)(void))run;
- (void)addAnimations:(void (^)(void))run delayFactor:(CGFloat)f;
- (void)addCompletion:(void (^)(NSInteger))done;
- (void)startAnimation;
- (void)pauseAnimation;
- (void)continueAnimationWithTimingParameters:(id)timing durationFactor:(CGFloat)f;
- (void)stopAnimation:(BOOL)forGood;
- (void)finishAnimationAtPosition:(NSInteger)where;
@property (nonatomic) CGFloat fractionComplete;
@property (nonatomic, getter=isReversed) BOOL reversed;
@property (nonatomic, readonly, getter=isRunning) BOOL running;
@property (nonatomic, readonly) NSInteger state;
@property (nonatomic, readonly) double duration;
@property (nonatomic) BOOL pausesOnCompletion;
@property (nonatomic) BOOL scrubsLinearly;
@end
@interface UIView (More)
+ (void)animateKeyframesWithDuration:(double)s delay:(double)d options:(NSUInteger)o animations:(void (^)(void))run completion:(void (^)(BOOL))done;
+ (void)addKeyframeWithRelativeStartTime:(double)t relativeDuration:(double)d animations:(void (^)(void))run;
+ (void)modifyAnimationsWithRepeatCount:(CGFloat)n autoreverses:(BOOL)back animations:(void (^)(void))run;
+ (void)transitionWithView:(UIView *)v duration:(double)s options:(NSUInteger)o animations:(void (^)(void))run completion:(void (^)(BOOL))done;
+ (void)transitionFromView:(UIView *)a toView:(UIView *)b duration:(double)s options:(NSUInteger)o completion:(void (^)(BOOL))done;
+ (double)inheritedAnimationDuration;
+ (void)performWithoutAnimation:(void (^)(void))run;
@end
enum { Linear = 3, KeysLinear = 3 << 16, FlipLeft = 1 << 20, Dissolve = 5 << 20 };

@interface Page : UIViewController
@end
@implementation Page {
    UIView *_box, *_other;
    UILabel *_said;
    UIViewPropertyAnimator *_now;
    NSMutableArray *_runs;
}
- (int)shown { return (int)lround(((CALayer *)_box.layer.presentationLayer).position.x) - 25; }
- (int)set { return (int)lround(_box.layer.position.x) - 25; }
- (void)say:(NSString *)what { _said.text = what; printf("%s\n", what.UTF8String); }
- (void)tell:(NSString *)what { [self say:[NSString stringWithFormat:@"%@ %d shown %d set %d state %d runs %d", what, (int)lround(_now.fractionComplete * 100), [self shown], [self set], (int)_now.state, _now.running]]; }
- (void)reset {
    [UIView performWithoutAnimation:^{
        _box.transform = CGAffineTransformIdentity;
        _box.frame = CGRectMake(0, 100, 50, 50);
        _box.alpha = 1;
        _box.backgroundColor = [UIColor systemBlueColor];
        _other.frame = CGRectMake(0, 200, 50, 50);
        _other.alpha = 1;
    }];
}
- (void)move { _box.frame = CGRectMake(100, 100, 50, 50); }
- (void)button:(NSString *)title does:(void (^)(void))run {
    NSUInteger n = _runs.count;
    [_runs addObject:run];
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.frame = CGRectMake(10 + n % 4 * 95, 400 + n / 4 * 44, 90, 40);
    b.tag = n;
    [b addTarget:self action:@selector(run:) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:b];
}
- (void)run:(UIButton *)b { ((void (^)(void))_runs[b.tag])(); }
- (UIViewPropertyAnimator *)linear {
    [self reset];
    __weak Page *me = self;
    _now = [[UIViewPropertyAnimator alloc] initWithDuration:1 curve:Linear animations:^{ [me move]; }];
    [_now addCompletion:^(NSInteger p) { [me tell:[NSString stringWithFormat:@"over at %d:", (int)p]]; }];
    return _now;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    _box = [UIView new]; _other = [UIView new];
    _other.backgroundColor = [UIColor redColor];
    [self.view addSubview:_box]; [self.view addSubview:_other];
    _said = [[UILabel alloc] initWithFrame:CGRectMake(20, 330, 380, 30)];
    [self.view addSubview:_said];
    _runs = [NSMutableArray new];
    [self reset];
    __weak Page *me = self;
    [self button:@"Start" does:^{ [[me linear] startAnimation]; }];
    [self button:@"Ask" does:^{ [me tell:@"now"]; }];
    [self button:@"Hold" does:^{ Page *p = me; [p->_now pauseAnimation]; }];
    [self button:@"Go on" does:^{ Page *p = me; [p->_now startAnimation]; }];
    [self button:@"Quarter" does:^{ [me linear].fractionComplete = 0.25; }];
    [self button:@"Turn" does:^{ Page *p = me; p->_now.reversed = !p->_now.reversed; }];
    [self button:@"Stop" does:^{ Page *p = me; [p->_now stopAnimation:YES]; }];
    [self button:@"Wait" does:^{ Page *p = me; [p->_now stopAnimation:NO]; }];
    [self button:@"To end" does:^{ Page *p = me; [p->_now finishAnimationAtPosition:0]; }];
    [self button:@"To start" does:^{ Page *p = me; [p->_now finishAnimationAtPosition:1]; }];
    [self button:@"To here" does:^{ Page *p = me; [p->_now finishAnimationAtPosition:2]; }];
    [self button:@"Colors" does:^{
        Page *p = me;
        [p reset];
        p->_now = [[UIViewPropertyAnimator alloc] initWithDuration:1 timingParameters:[[UICubicTimingParameters alloc] initWithAnimationCurve:Linear]];
        [p->_now addAnimations:^{
            p->_box.frame = CGRectMake(100, 60, 150, 150);
            p->_box.transform = CGAffineTransformMakeRotation(0.5);
            p->_box.backgroundColor = [UIColor systemGreenColor];
            p->_box.alpha = 0.5;
        }];
        p->_now.fractionComplete = 0.5;
    }];
    [self button:@"Later" does:^{
        Page *p = me;
        [p linear];
        [p->_now addAnimations:^{ p->_other.frame = CGRectMake(100, 200, 50, 50); } delayFactor:0.5];
        p->_now.fractionComplete = 0.75;
        [p say:[NSString stringWithFormat:@"other %d", (int)lround(((CALayer *)p->_other.layer.presentationLayer).position.x) - 25]];
    }];
    [self button:@"Inside" does:^{
        Page *p = me;
        [p reset];
        p->_now = [[UIViewPropertyAnimator alloc] initWithDuration:1 curve:Linear animations:^{
            [UIView animateWithDuration:0.1 animations:^{ [p move]; } completion:^(BOOL done) { [p say:[NSString stringWithFormat:@"inner over %d", done]]; }];
            [UIView performWithoutAnimation:^{ p->_other.alpha = 0.5; }];
        }];
        p->_now.fractionComplete = 0.5;
        [p tell:@"half"];
    }];
    [self button:@"Keys" does:^{
        Page *p = me;
        [p reset];
        [UIView animateKeyframesWithDuration:1 delay:0 options:KeysLinear animations:^{
            [UIView addKeyframeWithRelativeStartTime:0 relativeDuration:0.25 animations:^{ [p move]; }];
            [UIView addKeyframeWithRelativeStartTime:0.5 relativeDuration:0.5 animations:^{ p->_box.frame = CGRectMake(0, 100, 50, 50); }];
        } completion:^(BOOL done) { [p say:[NSString stringWithFormat:@"keys over %d", done]]; }];
    }];
    [self button:@"Shown" does:^{ Page *p = me; [p say:[NSString stringWithFormat:@"shown %d set %d", [p shown], [p set]]]; }];
    [self button:@"Twice" does:^{
        Page *p = me;
        [p reset];
        [UIView animateWithDuration:0.5 delay:0 options:KeysLinear animations:^{
            [UIView modifyAnimationsWithRepeatCount:2 autoreverses:NO animations:^{ [p move]; }];
        } completion:^(BOOL done) { [p say:@"twice is over"]; }];
    }];
    [self button:@"Nested" does:^{
        Page *p = me;
        [p reset];
        [UIView animateWithDuration:1 delay:0 options:KeysLinear animations:^{
            [UIView animateWithDuration:0.1 animations:^{ [p move]; [p say:[NSString stringWithFormat:@"inherits %d", (int)([UIView inheritedAnimationDuration] * 10)]]; }];
        } completion:nil];
    }];
    [self button:@"Flip" does:^{ Page *p = me; [p reset]; [UIView transitionWithView:p->_box duration:1 options:FlipLeft animations:^{ p->_box.backgroundColor = [UIColor redColor]; } completion:^(BOOL done) { [p say:@"flipped"]; }]; }];
    [self button:@"Swap" does:^{
        Page *p = me;
        UIView *new = [[UIView alloc] initWithFrame:p->_other.frame];
        new.backgroundColor = [UIColor systemGreenColor];
        [UIView transitionFromView:p->_other toView:new duration:0.5 options:Dissolve completion:^(BOOL done) { [p say:[NSString stringWithFormat:@"swapped %d %d", new.superview == p.view, p->_other.superview == nil]]; p->_other = new; }];
    }];
    [self button:@"Spring" does:^{
        Page *p = me;
        [p reset];
        CGVector still = { 0, 0 };
        p->_now = [[UIViewPropertyAnimator alloc] initWithDuration:9 timingParameters:[[UISpringTimingParameters alloc] initWithMass:1 stiffness:200 damping:20 initialVelocity:still]];
        [p->_now addAnimations:^{ [p move]; }];
        [p->_now addCompletion:^(NSInteger at) { [p say:@"sprung"]; }];
        [p->_now startAnimation];
        [p say:[NSString stringWithFormat:@"lasts %d", (int)(p->_now.duration * 100)]];
    }];
}
@end

@interface App : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation App
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Page new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"App"); } }
