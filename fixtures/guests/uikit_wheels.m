// flags: -fobjc-arc -fno-objc-exceptions
// Two wheels with texts, and one whose rows are views of the app's.
#import <UIKit/UIKit.h>

@interface Texts : NSObject <UIPickerViewDataSource, UIPickerViewDelegate>
@end
@implementation Texts
- (NSInteger)numberOfComponentsInPickerView:(UIPickerView *)picker { return 2; }
- (NSInteger)pickerView:(UIPickerView *)picker numberOfRowsInComponent:(NSInteger)column { return column == 0 ? 30 : 3; }
- (NSString *)pickerView:(UIPickerView *)picker titleForRow:(NSInteger)row forComponent:(NSInteger)column { return column == 0 ? [NSString stringWithFormat:@"Number %ld", (long)row] : @[ @"Red", @"Green", @"Blue" ][row]; }
- (void)pickerView:(UIPickerView *)picker didSelectRow:(NSInteger)row inComponent:(NSInteger)column { printf("row %ld of %ld, %ld and %ld\n", (long)row, (long)column, (long)[picker selectedRowInComponent:0], (long)[picker selectedRowInComponent:1]); }
@end

@interface Views : NSObject <UIPickerViewDataSource, UIPickerViewDelegate>
@end
@implementation Views
- (NSInteger)numberOfComponentsInPickerView:(UIPickerView *)picker { return 1; }
- (NSInteger)pickerView:(UIPickerView *)picker numberOfRowsInComponent:(NSInteger)column { return 40; }
- (CGFloat)pickerView:(UIPickerView *)picker rowHeightForComponent:(NSInteger)column { return 50; }
- (UIView *)pickerView:(UIPickerView *)picker viewForRow:(NSInteger)row forComponent:(NSInteger)column reusingView:(UIView *)old {
    UILabel *label = (UILabel *)old ?: [UILabel new];
    label.text = [NSString stringWithFormat:@"View %ld", (long)row];
    label.textAlignment = NSTextAlignmentCenter;
    label.textColor = UIColor.systemRedColor;
    return label;
}
- (void)pickerView:(UIPickerView *)picker didSelectRow:(NSInteger)row inComponent:(NSInteger)column { printf("view %ld\n", (long)row); }
@end

@interface Wheels : UIViewController
@end
@implementation Wheels {
    Texts *_texts;
    Views *_views;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    _texts = [Texts new];
    _views = [Views new];
    UIPickerView *texts = [[UIPickerView alloc] initWithFrame:CGRectMake(0, 80, 402, 216)];
    texts.dataSource = _texts;
    texts.delegate = _texts;
    [texts selectRow:2 inComponent:0 animated:NO];
    [self.view addSubview:texts];
    UIPickerView *views = [[UIPickerView alloc] initWithFrame:CGRectMake(0, 320, 402, 216)];
    views.dataSource = _views;
    views.delegate = _views;
    [self.view addSubview:views];
    UIButton *far = [UIButton buttonWithType:UIButtonTypeSystem];
    [far setTitle:@"Far" forState:UIControlStateNormal];
    far.frame = CGRectMake(150, 560, 100, 40);
    [far addAction:[UIAction actionWithHandler:^(UIAction *action) { [texts selectRow:20 inComponent:0 animated:YES]; [views selectRow:30 inComponent:0 animated:NO]; }] forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:far];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Wheels new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) { return UIApplicationMain(argc, argv, nil, @"AppDelegate"); }
