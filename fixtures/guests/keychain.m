// The keychain, asked the way apps ask it.
#import <Foundation/Foundation.h>
extern NSString *const kSecClass, *const kSecClassGenericPassword, *const kSecClassInternetPassword, *const kSecAttrAccount, *const kSecAttrService, *const kSecAttrServer, *const kSecValueData, *const kSecReturnData, *const kSecReturnAttributes, *const kSecMatchLimit, *const kSecMatchLimitOne, *const kSecMatchLimitAll, *const kSecAttrAccessible, *const kSecAttrSynchronizable, *const kSecAttrSynchronizableAny, *const kSecAttrLabel;
extern int SecItemAdd(NSDictionary *, id *), SecItemCopyMatching(NSDictionary *, id *), SecItemUpdate(NSDictionary *, NSDictionary *), SecItemDelete(NSDictionary *);
extern NSString *SecCopyErrorMessageString(int, void *);
extern int SecRandomCopyBytes(void *, unsigned long, void *);

static NSData *data(const char *s) { return [NSData dataWithBytes:s length:strlen(s)]; }
static NSMutableDictionary *about(NSString *account) { return [NSMutableDictionary dictionaryWithObjectsAndKeys:kSecClassGenericPassword, kSecClass, account, kSecAttrAccount, @"tests", kSecAttrService, nil]; }
static void find(NSString *account) {
    NSMutableDictionary *q = about(account); [q setObject:[NSNumber numberWithBool:YES] forKey:kSecReturnData];
    id got = nil; int s = SecItemCopyMatching(q, &got);
    printf("find %s %d %s\n", [account UTF8String], s, got ? [[[NSString alloc] initWithData:got encoding:NSUTF8StringEncoding] UTF8String] : "nothing");
}

int main(void) {
    @autoreleasepool {
        find(@"ann");
        NSMutableDictionary *a = about(@"ann"); [a setObject:data("one") forKey:kSecValueData];
        printf("add %d again %d\n", SecItemAdd(a, 0), SecItemAdd(a, 0)); find(@"ann");
        printf("change %d nobody %d\n", SecItemUpdate(about(@"ann"), [NSDictionary dictionaryWithObject:data("two") forKey:kSecValueData]), SecItemUpdate(about(@"bob"), a)); find(@"ann");
        NSMutableDictionary *b = about(@"bob"); [b setObject:data("three") forKey:kSecValueData]; [b setObject:@"a label" forKey:kSecAttrLabel]; [b setObject:[NSNumber numberWithBool:YES] forKey:kSecReturnAttributes];
        id told = nil; printf("add %d", SecItemAdd(b, &told)); printf(" %s %s %d\n", [[told objectForKey:kSecAttrLabel] UTF8String], [[told objectForKey:kSecAttrAccessible] UTF8String], [told objectForKey:kSecValueData] == nil);
        NSMutableDictionary *q = about(@""); [q removeObjectForKey:kSecAttrAccount]; [q setObject:kSecMatchLimitAll forKey:kSecMatchLimit]; [q setObject:[NSNumber numberWithBool:YES] forKey:kSecReturnAttributes];
        id all = nil; printf("all %d %lu\n", SecItemCopyMatching(q, &all), [all count]); [q setObject:[NSNumber numberWithInt:1] forKey:kSecMatchLimit]; id one = nil; SecItemCopyMatching(q, &one); printf("one %s\n", [[one objectForKey:kSecAttrAccount] UTF8String]);
        NSDictionary *web = [NSDictionary dictionaryWithObjectsAndKeys:kSecClassInternetPassword, kSecClass, @"example.com", kSecAttrServer, @"ann", kSecAttrAccount, data("web"), kSecValueData, nil]; printf("web %d %d\n", SecItemAdd(web, 0), SecItemAdd(web, 0));
        NSMutableDictionary *any = about(@"ann"); [any setObject:kSecAttrSynchronizableAny forKey:kSecAttrSynchronizable]; printf("any %d\n", SecItemCopyMatching(any, 0));
        printf("remove %d %d %d\n", SecItemDelete(about(@"ann")), SecItemDelete(about(@"ann")), SecItemDelete([NSDictionary dictionaryWithObject:kSecClassGenericPassword forKey:kSecClass])); find(@"bob");
        printf("nothing said %d\n%s\n", SecItemAdd([NSDictionary dictionary], 0), [SecCopyErrorMessageString(-25300, 0) UTF8String]);
        unsigned char r[8] = {0}; printf("random %d %d\n", SecRandomCopyBytes(0, 8, r), (r[0] | r[1] | r[2] | r[3]) != 0);
    }
    return 0;
}
