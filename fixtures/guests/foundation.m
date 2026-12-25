#import <Foundation/Foundation.h>
int main(void) {
    @autoreleasepool {
        printf("%s\n", [NSString stringWithFormat:@"%@ %d %.2f", @"hello", 42, 3.14159].UTF8String);
        printf("%s\n", @[@1, @"two words", @{@"k": @[@2.5]}].description.UTF8String);
    }
    return 0;
}
