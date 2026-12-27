// flags: -fobjc-arc -fno-objc-exceptions
// A search under the titles of a navigation bar: the screen behind it, results of its own, tokens,
// and suggestions, which stay while somebody types and go when one is taken.
#import <UIKit/UIKit.h>

@interface UISearchToken : NSObject
+ (instancetype)tokenWithIcon:(UIImage *)icon text:(NSString *)text;
@end
@interface UISearchSuggestionItem : NSObject
- (instancetype)initWithLocalizedSuggestion:(NSString *)text;
- (instancetype)initWithLocalizedSuggestion:(NSString *)text localizedDescription:(NSString *)more iconImage:(UIImage *)icon;
@property (nonatomic, copy, readonly) NSString *localizedSuggestion;
@property (nonatomic, strong) id representedObject;
@end
@interface UISearchTextField (Tokens)
@property (nonatomic, copy) NSArray *tokens;
- (void)insertToken:(UISearchToken *)token atIndex:(NSInteger)i;
@end
@interface UISearchBar (Field)
@property (nonatomic, readonly) UISearchTextField *searchTextField;
@end
@interface UISearchController : UIViewController
- (instancetype)initWithSearchResultsController:(UIViewController *)results;
@property (nonatomic, weak) id searchResultsUpdater, delegate;
@property (nonatomic, readonly) UISearchBar *searchBar;
@property (nonatomic, getter=isActive) BOOL active;
@property (nonatomic, copy) NSArray *searchSuggestions;
@property (nonatomic) BOOL obscuresBackgroundDuringPresentation;
@end
@interface UINavigationItem (Search)
@property (nonatomic, strong) UISearchController *searchController;
@property (nonatomic) BOOL hidesSearchBarWhenScrolling;
@end

@interface Page : UITableViewController
@property (nonatomic, strong) UISearchController *search;
@property (nonatomic, strong) UILabel *said;
@property (nonatomic, copy) NSArray<NSString *> *names;
@end
@implementation Page
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Fruit";
    self.names = @[@"Apple", @"Banana", @"Cherry", @"Date"];
    self.search = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.search.searchResultsUpdater = self;
    self.search.obscuresBackgroundDuringPresentation = NO;
    self.navigationItem.searchController = self.search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.said = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 300, 40)];
    self.said.text = @"nothing yet";
    self.tableView.tableFooterView = self.said;
}
- (void)updateSearchResultsForSearchController:(UISearchController *)s {
    NSString *t = s.searchBar.text ?: @"";
    NSMutableArray *found = [NSMutableArray array];
    for (NSString *n in @[@"Apple", @"Banana", @"Cherry", @"Date"]) if (t.length == 0 || [n.lowercaseString containsString:t.lowercaseString]) [found addObject:n];
    self.names = found;
    self.said.text = [NSString stringWithFormat:@"%@ '%@' tokens %lu", s.isActive ? @"on" : @"off", t, (unsigned long)s.searchBar.searchTextField.tokens.count];
    [self.tableView reloadData];
    if (s.isActive && t.length == 0 && s.searchBar.searchTextField.tokens.count == 0) {
        UISearchSuggestionItem *two = [[UISearchSuggestionItem alloc] initWithLocalizedSuggestion:@"Only red" localizedDescription:@"as a token" iconImage:nil];
        two.representedObject = @"red";
        s.searchSuggestions = @[[[UISearchSuggestionItem alloc] initWithLocalizedSuggestion:@"Cher"], two];
    }
}
- (void)updateSearchResultsForSearchController:(UISearchController *)s selectingSearchSuggestion:(UISearchSuggestionItem *)one {
    if (one.representedObject) [s.searchBar.searchTextField insertToken:[UISearchToken tokenWithIcon:nil text:@"Red"] atIndex:0];
    else s.searchBar.text = one.localizedSuggestion;
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return self.names.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"c"] ?: [[UITableViewCell alloc] initWithStyle:0 reuseIdentifier:@"c"];
    c.textLabel.text = self.names[p.row];
    return c;
}
@end

@interface Delegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation Delegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[Page new]];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"Delegate"); } }
