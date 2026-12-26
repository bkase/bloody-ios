// An app that brings stores of Core Data's along, SQLite files that were filled elsewhere: opened where
// they are, copied, changed, opened again. The files are made by store_brought.py. Run by check.sh.
// links: CoreData
#import <Foundation/Foundation.h>

@class NSEntityDescription, NSManagedObjectContext;
@interface NSPropertyDescription : NSObject
@property (copy) NSString *name;
@property (getter=isOptional) BOOL optional;
@end
@interface NSAttributeDescription : NSPropertyDescription
@property NSUInteger attributeType;
@property BOOL allowsExternalBinaryDataStorage;
@property (copy) NSString *valueTransformerName;
@property (retain) id defaultValue;
@end
@interface NSRelationshipDescription : NSPropertyDescription
@property (assign) NSEntityDescription *destinationEntity;
@property (assign) NSRelationshipDescription *inverseRelationship;
@property NSUInteger maxCount, deleteRule;
@property (getter=isOrdered) BOOL ordered;
@end
@interface NSEntityDescription : NSObject
@property (copy) NSString *name, *managedObjectClassName;
@property (retain) NSArray *properties, *subentities;
+ (id)insertNewObjectForEntityForName:(NSString *)n inManagedObjectContext:(NSManagedObjectContext *)x;
@end
@interface NSManagedObjectModel : NSObject
@property (retain) NSArray *entities;
- (BOOL)isConfiguration:(NSString *)c compatibleWithStoreMetadata:(NSDictionary *)m;
@end
@interface NSPersistentStore : NSObject
@property (retain) NSDictionary *metadata;
@property (readonly) NSString *identifier;
@property (getter=isReadOnly) BOOL readOnly;
@end
@interface NSPersistentStoreCoordinator : NSObject
- (instancetype)initWithManagedObjectModel:(NSManagedObjectModel *)m;
- (NSPersistentStore *)addPersistentStoreWithType:(NSString *)t configuration:(NSString *)c URL:(NSURL *)u options:(NSDictionary *)o error:(NSError **)e;
- (BOOL)removePersistentStore:(NSPersistentStore *)s error:(NSError **)e;
+ (NSDictionary *)metadataForPersistentStoreOfType:(NSString *)t URL:(NSURL *)u options:(NSDictionary *)o error:(NSError **)e;
@end
@interface NSManagedObjectID : NSObject
- (NSURL *)URIRepresentation;
@end
@interface NSManagedObject : NSObject
@property (readonly) NSManagedObjectID *objectID;
@property (readonly) NSEntityDescription *entity;
@end
@interface NSFetchRequest : NSObject
+ (instancetype)fetchRequestWithEntityName:(NSString *)n;
@property (retain) NSPredicate *predicate;
@property (copy) NSArray *sortDescriptors;
@end
@interface NSManagedObjectContext : NSObject
- (instancetype)initWithConcurrencyType:(NSUInteger)t;
@property (retain) NSPersistentStoreCoordinator *persistentStoreCoordinator;
- (NSArray *)executeFetchRequest:(NSFetchRequest *)r error:(NSError **)e;
- (BOOL)save:(NSError **)e;
- (void)deleteObject:(NSManagedObject *)o;
@end
extern NSString *const NSSQLiteStoreType, *const NSReadOnlyPersistentStoreOption, *const NSMigratePersistentStoresAutomaticallyOption, *const NSInferMappingModelAutomaticallyOption;

static NSAttributeDescription *attribute(NSString *name, NSUInteger type) {
    NSAttributeDescription *a = [NSAttributeDescription new];
    a.name = name; a.attributeType = type; a.optional = YES;
    if (type == 1000) a.allowsExternalBinaryDataStorage = YES;
    if (type == 1800) a.valueTransformerName = @"NSSecureUnarchiveFromData";
    return a;
}
static NSRelationshipDescription *side(NSString *name, NSEntityDescription *to, BOOL many, BOOL ordered) {
    NSRelationshipDescription *r = [NSRelationshipDescription new];
    r.name = name; r.destinationEntity = to; r.maxCount = many ? 0 : 1; r.ordered = ordered; r.deleteRule = 1; r.optional = YES;
    return r;
}
static void pair(NSEntityDescription *a, NSRelationshipDescription *x, NSEntityDescription *b, NSRelationshipDescription *y) {
    x.inverseRelationship = y; y.inverseRelationship = x;
    a.properties = [a.properties arrayByAddingObject:x]; b.properties = [b.properties arrayByAddingObject:y];
}
static NSManagedObjectModel *model(BOOL later) {
    NSEntityDescription *animal = [NSEntityDescription new], *dog = [NSEntityDescription new], *owner = [NSEntityDescription new];
    animal.name = @"Animal"; dog.name = @"Dog"; owner.name = @"Owner";
    for (NSEntityDescription *e in @[ animal, dog, owner ]) e.managedObjectClassName = @"NSManagedObject";
    animal.properties = @[ attribute(@"name", 700), attribute(@"born", 900), attribute(@"weight", 500), attribute(@"size", 600), attribute(@"legs", 100), attribute(@"large", 300), attribute(@"wild", 800),
                           attribute(@"price", 400), attribute(@"uid", 1100), attribute(@"page", 1200), attribute(@"photo", 1000), attribute(@"words", 1800) ];
    dog.properties = @[ attribute(@"trick", 700) ];
    owner.properties = @[ attribute(@"name", 700) ];
    if (later) { NSAttributeDescription *a = attribute(@"town", 700); a.defaultValue = @"Bern"; owner.properties = [owner.properties arrayByAddingObject:a]; }
    animal.subentities = @[ dog ];
    pair(owner, side(@"pets", animal, YES, NO), animal, side(@"owner", owner, NO, NO));
    pair(owner, side(@"queue", animal, YES, YES), animal, side(@"waits", owner, NO, NO));
    pair(owner, side(@"likes", animal, YES, NO), animal, side(@"fans", owner, YES, NO));
    pair(owner, side(@"ranks", animal, YES, YES), animal, side(@"ranked", owner, YES, NO));
    pair(owner, side(@"knows", owner, YES, NO), owner, side(@"known", owner, YES, NO));
    pair(owner, side(@"best", dog, NO, NO), dog, side(@"bestOf", owner, NO, NO));
    NSManagedObjectModel *m = [NSManagedObjectModel new];
    m.entities = @[ animal, dog, owner ];
    return m;
}

static NSString *names(id many) {
    NSMutableArray *out = [NSMutableArray array];
    for (id one in many) [out addObject:[one valueForKey:@"name"]];
    return [[many isKindOfClass:[NSOrderedSet class]] ? out : [out sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@" "];
}
static void show(NSManagedObjectContext *x, BOOL later) {
    for (NSString *entity in @[ @"Animal", @"Owner" ]) {
        NSFetchRequest *r = [NSFetchRequest fetchRequestWithEntityName:entity];
        r.sortDescriptors = @[ [NSSortDescriptor sortDescriptorWithKey:@"name" ascending:YES] ];
        NSError *e = nil;
        for (NSManagedObject *o in [x executeFetchRequest:r error:&e]) {
            printf("%s %s", o.objectID.URIRepresentation.path.UTF8String, o.entity.name.UTF8String);
            NSArray *keys = [entity isEqual:@"Owner"] ? (later ? @[ @"name", @"town" ] : @[ @"name" ]) : @[ @"name", @"born", @"weight", @"size", @"legs", @"large", @"wild", @"price", @"uid", @"page", @"words" ];
            for (NSString *key in keys) { id v = [o valueForKey:key]; printf(" %s=%s", key.UTF8String, v ? [([v isKindOfClass:[NSArray class]] ? [v componentsJoinedByString:@"+"] : [v isKindOfClass:[NSDate class]] ? [NSString stringWithFormat:@"%g", [v timeIntervalSinceReferenceDate]] : [v description]) UTF8String] : "nil"); }
            if ([entity isEqual:@"Owner"]) printf(" pets(%s) queue(%s) likes(%s) ranks(%s) knows(%s) known(%s) best=%s\n", names([o valueForKey:@"pets"]).UTF8String, names([o valueForKey:@"queue"]).UTF8String, names([o valueForKey:@"likes"]).UTF8String, names([o valueForKey:@"ranks"]).UTF8String, names([o valueForKey:@"knows"]).UTF8String, names([o valueForKey:@"known"]).UTF8String, [[[o valueForKey:@"best"] valueForKey:@"name"] UTF8String] ?: "nil");
            else {
                NSData *d = [o valueForKey:@"photo"];
                printf(" photo %lu %c owner=%s waits=%s fans(%s) ranked(%s)", (unsigned long)d.length, d.length ? *(const char *)d.bytes : '-', [[[o valueForKey:@"owner"] valueForKey:@"name"] UTF8String] ?: "nil", [[[o valueForKey:@"waits"] valueForKey:@"name"] UTF8String] ?: "nil", names([o valueForKey:@"fans"]).UTF8String, names([o valueForKey:@"ranked"]).UTF8String);
                if ([o.entity.name isEqual:@"Dog"]) printf(" trick=%s bestOf=%s", [[o valueForKey:@"trick"] UTF8String] ?: "nil", [[[o valueForKey:@"bestOf"] valueForKey:@"name"] UTF8String] ?: "nil");
                printf("\n");
            }
        }
        if (e) printf("fetch %s\n", e.description.UTF8String);
    }
}
static NSManagedObjectContext *open_at(NSURL *at, BOOL later, NSDictionary *options, NSPersistentStore **store) {
    NSPersistentStoreCoordinator *c = [[NSPersistentStoreCoordinator alloc] initWithManagedObjectModel:model(later)];
    NSError *e = nil;
    NSPersistentStore *s = [c addPersistentStoreWithType:NSSQLiteStoreType configuration:nil URL:at options:options error:&e];
    if (store) *store = s;
    if (!s) { printf("not opened: %s %ld\n", e.domain.UTF8String, (long)e.code); return nil; }
    NSManagedObjectContext *x = [[NSManagedObjectContext alloc] initWithConcurrencyType:2];
    x.persistentStoreCoordinator = c;
    return x;
}

int main(void) {
    @autoreleasepool {
        NSURL *documents = [NSFileManager.defaultManager URLsForDirectory:9 inDomains:1][0];
        for (NSString *name in @[ @"Core", @"Late" ]) {
            printf("-- %s where it is\n", name.UTF8String);
            NSURL *from = [NSBundle.mainBundle URLForResource:name withExtension:@"sqlite"];
            NSDictionary *facts = [NSPersistentStoreCoordinator metadataForPersistentStoreOfType:NSSQLiteStoreType URL:from options:nil error:nil];
            printf("type %s id %s made by %s, fits %d\n", [facts[@"NSStoreType"] UTF8String], [facts[@"NSStoreUUID"] UTF8String], [facts[@"made by"] UTF8String], [model(NO) isConfiguration:nil compatibleWithStoreMetadata:facts]);
            NSPersistentStore *s = nil;
            NSManagedObjectContext *x = open_at(from, NO, @{ NSReadOnlyPersistentStoreOption : @YES }, &s);
            printf("%s %s\n", s.identifier.UTF8String, [s.metadata[@"made by"] UTF8String]);
            show(x, NO);
            printf("-- copied\n");
            NSURL *to = [documents URLByAppendingPathComponent:[name stringByAppendingString:@".sqlite"]];
            for (NSString *end in @[ @"", @"-wal", @"-shm" ]) [NSFileManager.defaultManager copyItemAtPath:[from.path stringByAppendingString:end] toPath:[to.path stringByAppendingString:end] error:nil];
            NSString *beside = [NSString stringWithFormat:@".%@_SUPPORT", name];
            [NSFileManager.defaultManager copyItemAtPath:[[from.path stringByDeletingLastPathComponent] stringByAppendingPathComponent:beside] toPath:[documents.path stringByAppendingPathComponent:beside] error:nil];
            NSPersistentStore *own = nil;
            x = open_at(to, NO, nil, &own);
            NSManagedObject *eve = [NSEntityDescription insertNewObjectForEntityForName:@"Dog" inManagedObjectContext:x], *carl = [NSEntityDescription insertNewObjectForEntityForName:@"Owner" inManagedObjectContext:x];
            [eve setValue:@"Eve" forKey:@"name"]; [carl setValue:@"Carl" forKey:@"name"]; [eve setValue:carl forKey:@"owner"];
            NSFetchRequest *r = [NSFetchRequest fetchRequestWithEntityName:@"Owner"]; r.predicate = [NSPredicate predicateWithFormat:@"ANY likes.name == %@ AND knows.@count == 0", @"Rex"];
            for (NSManagedObject *o in [x executeFetchRequest:r error:nil]) { printf("deleted %s\n", [[o valueForKey:@"name"] UTF8String]); [x deleteObject:o]; }
            NSError *e = nil;
            printf("saved %d %s\n", [x save:&e], e.description.UTF8String ?: "-");
            [x.persistentStoreCoordinator removePersistentStore:own error:nil];
            show(open_at(to, NO, nil, NULL), NO);
            printf("-- with one property more\n");
            open_at(from, YES, @{ NSReadOnlyPersistentStoreOption : @YES }, NULL);
            NSURL *more = [documents URLByAppendingPathComponent:[name stringByAppendingString:@"2.sqlite"]];
            for (NSString *end in @[ @"", @"-wal" ]) [NSFileManager.defaultManager copyItemAtPath:[from.path stringByAppendingString:end] toPath:[more.path stringByAppendingString:end] error:nil];
            open_at(more, YES, @{ NSMigratePersistentStoresAutomaticallyOption : @NO }, NULL);
            show(open_at(more, YES, @{ NSMigratePersistentStoresAutomaticallyOption : @YES, NSInferMappingModelAutomaticallyOption : @YES }, NULL), YES);
        }
    }
    return 0;
}
