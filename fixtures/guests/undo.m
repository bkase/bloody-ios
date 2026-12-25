// Undo and redo: by turns of the run loop and by hand, with names, limits and notifications.
#import <Foundation/Foundation.h>
@interface NSUndoManager : NSObject
- (void)beginUndoGrouping; - (void)endUndoGrouping; - (long)groupingLevel; - (void)setGroupsByEvent:(BOOL)b; - (void)setLevelsOfUndo:(unsigned long)n; - (void)undo; - (void)redo; - (BOOL)canUndo; - (BOOL)canRedo;
- (void)registerUndoWithTarget:(id)t selector:(SEL)s object:(id)o; - (void)registerUndoWithTarget:(id)t handler:(void (^)(id))h; - (void)setActionName:(NSString *)n; - (NSString *)undoMenuItemTitle; - (NSString *)redoMenuItemTitle; - (void)removeAllActions; - (void)removeAllActionsWithTarget:(id)t;
- (void)disableUndoRegistration; - (void)enableUndoRegistration;
@end
static int freed;
@interface Page : NSObject { @public NSMutableArray *words; NSUndoManager *u; } - (void)add:(NSString *)w; - (void)removeLast:(id)x; @end
@implementation Page
- (void)add:(NSString *)w { [words addObject:w]; [u registerUndoWithTarget:self selector:@selector(removeLast:) object:nil]; [u setActionName:[@"Add " stringByAppendingString:w]]; }
- (void)removeLast:(id)x { NSString *w = [[words lastObject] retain]; [words removeLastObject]; [u registerUndoWithTarget:self handler:^(id me) { [me add:w]; }]; [w release]; }
- (void)dealloc { freed++; [super dealloc]; }
@end
static void show(const char *what, Page *p) { printf("%s: %s | %d %d '%s' '%s' %ld\n", what, [[p->words componentsJoinedByString:@" "] UTF8String], [p->u canUndo], [p->u canRedo], [[p->u undoMenuItemTitle] UTF8String], [[p->u redoMenuItemTitle] UTF8String], [p->u groupingLevel]); }

int main(void) {
    @autoreleasepool {
        Page *p = [[Page alloc] init]; p->words = [[NSMutableArray alloc] init]; p->u = [[NSUndoManager alloc] init]; NSUndoManager *u = p->u;
        show("new", p); [p add:@"a"]; [p add:@"b"]; show("one turn", p); [u undo]; show("undone", p); [u redo]; show("again", p);
        [u removeAllActions]; [u setGroupsByEvent:NO];
        for (NSString *w in [NSArray arrayWithObjects:@"c", @"d", @"e", nil]) { [u beginUndoGrouping]; [p add:w]; [u endUndoGrouping]; }
        [u undo]; [u undo]; show("two back", p); [u redo]; show("one on", p); [u beginUndoGrouping]; [p add:@"f"]; [u beginUndoGrouping]; [p add:@"g"]; show("inside", p); [u endUndoGrouping]; [u endUndoGrouping]; show("new way", p); [u undo]; show("both gone", p);
        [u disableUndoRegistration]; [p add:@"quiet"]; [u enableUndoRegistration]; show("quiet", p);
        [u setLevelsOfUndo:2]; for (NSString *w in [NSArray arrayWithObjects:@"1", @"2", @"3", nil]) { [u beginUndoGrouping]; [p add:w]; [u endUndoGrouping]; } int n = 0; while ([u canUndo]) { [u undo]; n++; } printf("%d levels\n", n); show("limit", p);
        [u removeAllActionsWithTarget:p]; show("target gone", p);
    }
    return 0;
}
