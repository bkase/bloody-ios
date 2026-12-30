// What an app puts on the pasteboard as one thing can be had as others: an image as the file of one.
#import <UIKit/UIKit.h>
extern int printf(const char *, ...);
extern void UIGraphicsBeginImageContextWithOptions(CGSize, BOOL, CGFloat); extern UIImage *UIGraphicsGetImageFromCurrentImageContext(void); extern void UIGraphicsEndImageContext(void); extern void UIRectFill(CGRect); extern NSData *UIImagePNGRepresentation(UIImage *);
@interface UIPasteboard : NSObject @property(class, readonly) UIPasteboard *generalPasteboard; @property(copy) NSString *string; @property(copy) UIImage *image; @property(readonly) BOOL hasImages, hasStrings;
- (NSData *)dataForPasteboardType:(NSString *)t; - (void)setData:(NSData *)d forPasteboardType:(NSString *)t; @end
static void tell(const char *what) {
    UIPasteboard *b = UIPasteboard.generalPasteboard; NSData *png = [b dataForPasteboardType:@"public.png"], *jpeg = [b dataForPasteboardType:@"public.jpeg"];
    const unsigned char *p = png.bytes, *j = jpeg.bytes; CGSize s = b.image.size;
    printf("%s: png %d, jpeg %d, image %d %g x %g, text %d\n", what, png.length > 8 && p[0] == 0x89 && p[1] == 'P', jpeg.length > 8 && j[0] == 0xff && j[1] == 0xd8, b.hasImages, s.width, s.height, b.hasStrings);
}
int main(void) { @autoreleasepool {
    tell("nothing");
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(8, 4), YES, 1); [UIColor.redColor setFill]; UIRectFill(CGRectMake(0, 0, 8, 4));
    UIImage *red = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
    UIPasteboard.generalPasteboard.image = red; tell("an image");
    NSData *file = UIImagePNGRepresentation(red); [UIPasteboard.generalPasteboard setData:file forPasteboardType:@"public.png"]; tell("a file");
    printf("the same file: %d\n", [[UIPasteboard.generalPasteboard dataForPasteboardType:@"public.png"] isEqualToData:file]);
    UIPasteboard.generalPasteboard.string = @"a word"; tell("a word");
} return 0; }
