// Objects with members of C++: made by +alloc, those of parents first, ended with the object, and a
// lock among them that one thread may take twice.
#include <mutex>
#include <string>
#include <vector>
#include <cstdio>
extern "C" { void *objc_autoreleasePoolPush(void); void objc_autoreleasePoolPop(void *); }
typedef signed char BOOL;
__attribute__((objc_root_class)) @interface NSObject { Class isa; } + (id)alloc; + (id)new; - (id)init; - (void)release; - (id)copy; @end

struct Loud { const char *name; Loud() : Loud("?") {} Loud(const char *n) : name(n) { printf("make %s\n", n); } ~Loud() { printf("end %s\n", name); } };

@interface Base : NSObject { Loud first; std::recursive_mutex lock; std::vector<int> numbers; } - (int)add:(int)n; @end
@implementation Base { int plain; }
- (int)add:(int)n { std::lock_guard<std::recursive_mutex> held(lock); if (n > 0) { numbers.push_back(n); return [self add:n - 1]; } int sum = 0; for (int x : numbers) sum += x; return sum; }
@end
@interface Middle : Base { int nothing; } @end
@implementation Middle @end
@interface Leaf : Middle { std::string text; Loud last; } - (const char *)text; @end
@implementation Leaf - (id)init { if ((self = [super init])) text += "a text that is too long for the short form"; return self; } - (const char *)text { return text.c_str(); } @end

int main() {
    Leaf *l = [[Leaf alloc] init]; printf("%d %s\n", [l add:4], [l text]); [l release];
    Middle *m = [Middle new]; printf("%d\n", [m add:3]); [m release];
}
