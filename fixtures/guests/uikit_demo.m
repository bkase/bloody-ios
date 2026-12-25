// flags: -fobjc-arc -fno-objc-exceptions
// A small shopping list, the way such an app is usually written: a navigation controller, a table
// with reused cells, a screen for one item, a field that adds items, a switch, and animations.
#import <UIKit/UIKit.h>

@interface Item : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic) NSInteger amount;
@property (nonatomic) BOOL bought;
@end
@implementation Item
@end

// The list itself. Not an NSMutableArray, so that this app needs nothing of Foundation yet.
enum { kMost = 500 };
@interface Store : NSObject
@property (nonatomic, readonly) NSInteger count;
- (Item *)itemAt:(NSInteger)index;
- (void)insert:(NSString *)name at:(NSInteger)index;
- (void)removeAt:(NSInteger)index;
@end
@implementation Store {
    Item *_items[kMost];
}
- (instancetype)init {
    if ((self = [super init])) {
        for (int i = 60; i > 0; i--) [self insert:[NSString stringWithFormat:@"Item %d", i] at:0];
    }
    return self;
}
- (Item *)itemAt:(NSInteger)index { return _items[index]; }
- (void)insert:(NSString *)name at:(NSInteger)index {
    if (_count == kMost) return;
    for (NSInteger i = _count; i > index; i--) _items[i] = _items[i - 1];
    Item *item = [Item new];
    item.name = name;
    item.amount = 1;
    _items[index] = item;
    _count++;
}
- (void)removeAt:(NSInteger)index {
    for (NSInteger i = index; i + 1 < _count; i++) _items[i] = _items[i + 1];
    _items[--_count] = nil;
}
@end

// ---- a view that draws itself ----

@interface RingView : UIView
@property (nonatomic) CGFloat part;
@end
@implementation RingView
- (void)setPart:(CGFloat)part {
    _part = part;
    [self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect {
    CGPoint center = CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
    CGFloat radius = CGRectGetWidth(rect) / 2 - 6;
    UIBezierPath *track = [UIBezierPath bezierPathWithArcCenter:center radius:radius startAngle:0 endAngle:2 * 3.14159265 clockwise:YES];
    track.lineWidth = 8;
    [UIColor.systemGray5Color setStroke];
    [track stroke];
    UIBezierPath *ring = [UIBezierPath bezierPathWithArcCenter:center radius:radius startAngle:-3.14159265 / 2 endAngle:-3.14159265 / 2 + self.part * 2 * 3.14159265 clockwise:YES];
    ring.lineWidth = 8;
    [UIColor.systemGreenColor setStroke];
    [ring stroke];
}
@end

// ---- one item ----

@interface DetailController : UIViewController
- (instancetype)initWithItem:(Item *)item;
@end
@implementation DetailController {
    Item *_item;
    UILabel *_amount, *_state;
    RingView *_ring;
    UIView *_note;
    NSLayoutConstraint *_noteTop;
}
- (instancetype)initWithItem:(Item *)item {
    if ((self = [super initWithNibName:nil bundle:nil])) {
        _item = item;
        self.title = item.name;
    }
    return self;
}
- (UILabel *)labelWithText:(NSString *)text style:(UIFontTextStyle)style {
    UILabel *label = [UILabel new];
    label.text = text;
    label.font = [UIFont preferredFontForTextStyle:style];
    return label;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;

    _ring = [RingView new];
    _ring.backgroundColor = UIColor.clearColor;
    [_ring.widthAnchor constraintEqualToConstant:120].active = YES;
    [_ring.heightAnchor constraintEqualToConstant:120].active = YES;

    _amount = [self labelWithText:@"" style:UIFontTextStyleTitle1];
    UIStepper *stepper = [UIStepper new];
    stepper.minimumValue = 1;
    stepper.maximumValue = 10;
    stepper.value = _item.amount;
    [stepper addTarget:self action:@selector(step:) forControlEvents:UIControlEventValueChanged];

    UISwitch *bought = [UISwitch new];
    bought.on = _item.bought;
    bought.accessibilityLabel = @"Bought switch";
    [bought addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
    _state = [self labelWithText:@"" style:UIFontTextStyleBody];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[ _state, bought ]];
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;

    UIButtonConfiguration *look = [UIButtonConfiguration filledButtonConfiguration];
    look.title = @"Show note";
    __weak DetailController *weak = self;
    UIButton *button = [UIButton buttonWithConfiguration:look primaryAction:[UIAction actionWithHandler:^(UIAction *action) { [weak showNote]; }]];

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[ _ring, _amount, stepper, row, button ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 20;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];

    UILabel *text = [self labelWithText:@"This note has more to say than fits in a single line of the screen, so it wraps and the box around it grows." style:UIFontTextStyleBody];
    text.numberOfLines = 0;
    text.translatesAutoresizingMaskIntoConstraints = NO;
    _note = [UIView new];
    _note.backgroundColor = UIColor.systemYellowColor;
    _note.layer.cornerRadius = 12;
    _note.accessibilityLabel = @"Note";
    _note.translatesAutoresizingMaskIntoConstraints = NO;
    _note.alpha = 0;
    [_note addSubview:text];
    [self.view addSubview:_note];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    _noteTop = [_note.topAnchor constraintEqualToAnchor:stack.bottomAnchor constant:120];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:safe.topAnchor constant:24],
        [stack.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [_note.leadingAnchor constraintEqualToAnchor:stack.leadingAnchor],
        [_note.trailingAnchor constraintEqualToAnchor:stack.trailingAnchor],
        _noteTop,
        [text.topAnchor constraintEqualToAnchor:_note.topAnchor constant:12],
        [text.bottomAnchor constraintEqualToAnchor:_note.bottomAnchor constant:-12],
        [text.leadingAnchor constraintEqualToAnchor:_note.leadingAnchor constant:12],
        [text.trailingAnchor constraintEqualToAnchor:_note.trailingAnchor constant:-12],
    ]];
    [self refresh];
}
- (void)refresh {
    _amount.text = [NSString stringWithFormat:@"Amount: %ld", (long)_item.amount];
    _state.text = _item.bought ? @"In the cart" : @"Not bought yet";
    _ring.part = _item.amount / 10.0;
}
- (void)step:(UIStepper *)sender {
    _item.amount = (NSInteger)sender.value;
    [self refresh];
}
- (void)toggle:(UISwitch *)sender {
    _item.bought = sender.on;
    [self refresh];
}
- (void)showNote {
    // Moves by its constraint and fades in, then says that it is there.
    _noteTop.constant = 24;
    [UIView animateWithDuration:0.5 delay:0 usingSpringWithDamping:0.7 initialSpringVelocity:0 options:0 animations:^{
        self->_note.alpha = 1;
        [self.view layoutIfNeeded];
    } completion:^(BOOL finished) {
        self.navigationItem.title = @"Noted";
    }];
}
@end

// ---- a cell of our own, laid out by constraints ----

@interface ItemCell : UITableViewCell
@property (nonatomic, readonly) UILabel *name, *note;
@end
static int cellsMade;
@implementation ItemCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    if ((self = [super initWithStyle:style reuseIdentifier:identifier])) {
        cellsMade++;
        UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"cart"]];
        _name = [UILabel new];
        _note = [UILabel new];
        _note.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        _note.textColor = UIColor.secondaryLabelColor;
        for (int i = 0; i < 3; i++) {
            UIView *view = i == 0 ? icon : i == 1 ? _name : _note;
            view.translatesAutoresizingMaskIntoConstraints = NO;
            [self.contentView addSubview:view];
        }
        [icon setContentHuggingPriority:751 forAxis:UILayoutConstraintAxisHorizontal];
        [_note setContentHuggingPriority:750 forAxis:UILayoutConstraintAxisHorizontal];
        UIView *box = self.contentView;
        [NSLayoutConstraint activateConstraints:@[
            [icon.leadingAnchor constraintEqualToAnchor:box.leadingAnchor constant:16],
            [icon.centerYAnchor constraintEqualToAnchor:box.centerYAnchor],
            [_name.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:12],
            [_name.topAnchor constraintEqualToAnchor:box.topAnchor constant:14],
            [_name.bottomAnchor constraintEqualToAnchor:box.bottomAnchor constant:-14],
            [_note.leadingAnchor constraintEqualToAnchor:_name.trailingAnchor constant:8],
            [_note.trailingAnchor constraintEqualToAnchor:box.trailingAnchor constant:-8],
            [_note.firstBaselineAnchor constraintEqualToAnchor:_name.firstBaselineAnchor],
        ]];
        self.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    return self;
}
@end

// ---- the list ----

@interface ListController : UIViewController <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@end
@implementation ListController {
    Store *_store;
    UITableView *_table;
    UITextField *_field;
    UILabel *_count;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Shopping";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Clear" style:0 target:self action:@selector(clear)];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    _store = [Store new];

    _field = [UITextField new];
    _field.placeholder = @"New item";
    _field.borderStyle = UITextBorderStyleRoundedRect;
    _field.delegate = self;
    UIButton *add = [UIButton buttonWithType:UIButtonTypeSystem];
    [add setTitle:@"Add" forState:UIControlStateNormal];
    [add addTarget:self action:@selector(add) forControlEvents:UIControlEventTouchUpInside];
    [add setContentHuggingPriority:751 forAxis:UILayoutConstraintAxisHorizontal];
    _count = [UILabel new];
    _count.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    _count.textColor = UIColor.secondaryLabelColor;

    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.dataSource = self;
    _table.delegate = self;
    [_table registerClass:ItemCell.class forCellReuseIdentifier:@"item"];

    for (int i = 0; i < 4; i++) {
        UIView *view = i == 0 ? _field : i == 1 ? add : i == 2 ? _count : _table;
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self.view addSubview:view];
    }
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_field.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [_field.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [add.leadingAnchor constraintEqualToAnchor:_field.trailingAnchor constant:12],
        [add.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [add.centerYAnchor constraintEqualToAnchor:_field.centerYAnchor],
        [_count.topAnchor constraintEqualToAnchor:_field.bottomAnchor constant:6],
        [_count.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [_table.topAnchor constraintEqualToAnchor:_count.bottomAnchor constant:6],
        [_table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_table.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];
    [self recount];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    NSIndexPath *chosen = _table.indexPathForSelectedRow;
    if (chosen) {
        [_table reloadRowsAtIndexPaths:@[ chosen ] withRowAnimation:UITableViewRowAnimationFade];
        [_table deselectRowAtIndexPath:chosen animated:animated];
    }
}
- (void)recount { _count.text = [NSString stringWithFormat:@"%ld items", (long)_store.count]; }
- (void)add {
    if (_field.text.length == 0) return;
    [_store insert:_field.text at:0];
    [_table insertRowsAtIndexPaths:@[ [NSIndexPath indexPathForRow:0 inSection:0] ] withRowAnimation:UITableViewRowAnimationAutomatic];
    _field.text = @"";
    [_field resignFirstResponder];
    [self recount];
}
- (BOOL)textFieldShouldReturn:(UITextField *)field {
    [self add];
    return YES;
}
- (void)clear {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Remove the first item?" message:@"This cannot be undone." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Remove" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self->_store removeAt:0];
        [self->_table deleteRowsAtIndexPaths:@[ [NSIndexPath indexPathForRow:0 inSection:0] ] withRowAnimation:UITableViewRowAnimationAutomatic];
        [self recount];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return _store.count; }
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    ItemCell *cell = [table dequeueReusableCellWithIdentifier:@"item" forIndexPath:path];
    Item *item = [_store itemAt:path.row];
    cell.name.text = item.name;
    cell.note.text = item.bought ? @"in the cart" : [NSString stringWithFormat:@"x%ld", (long)item.amount];
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [self.navigationController pushViewController:[[DetailController alloc] initWithItem:[_store itemAt:path.row]] animated:YES];
}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)view {
    // What reuse is for: a screenful of cells and a few more serve the whole list.
    _count.text = cellsMade < 25 ? @"Few cells" : @"Too many cells";
}
@end

// ---- the application ----

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[ListController new]];
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char *argv[]) { return UIApplicationMain(argc, argv, nil, @"AppDelegate"); }
