// What an app finds in its own bundle: Info.plist, resources, translations. The files are in
// foundation_bundle.app. Run by check.sh.
#import <Foundation/Foundation.h>

static void say(const char *what, id value) { printf("%s: %s\n", what, value ? [[value description] UTF8String] : "nil"); }

@interface Mine : NSObject
@end
@implementation Mine
@end

int main(void) {
    @autoreleasepool {
        NSBundle *b = NSBundle.mainBundle;
        say("identifier", b.bundleIdentifier); say("folder", b.bundlePath.lastPathComponent); say("executable", b.executablePath.lastPathComponent);
        say("name", [b objectForInfoDictionaryKey:@"CFBundleName"]); say("info", b.infoDictionary);
        say("text", [NSString stringWithContentsOfFile:[b pathForResource:@"readme" ofType:@"txt"] encoding:NSUTF8StringEncoding error:nil]);
        say("whole name", [b pathForResource:@"readme.txt" ofType:nil].lastPathComponent); say("missing", [b pathForResource:@"nothing" ofType:@"txt"]);
        say("settings", [NSDictionary dictionaryWithContentsOfFile:[b pathForResource:@"settings" ofType:@"plist"]]);
        NSURL *url = [b.bundleURL URLByAppendingPathComponent:@"data/items.json"];
        say("items", [NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfURL:url] options:0 error:nil][@"items"]);
        say("translated", NSLocalizedString(@"hello", @"")); say("escaped", NSLocalizedString(@"quoted", @"")); say("untranslated", NSLocalizedString(@"no such key", @"")); say("fallback", [b localizedStringForKey:@"none" value:@"instead" table:nil]);
        printf("same bundle %s\n", [NSBundle bundleForClass:[Mine class]] == b ? "yes" : "no");
        NSError *e = nil; BOOL ok = [@"x" writeToFile:[b.bundlePath stringByAppendingPathComponent:@"new.txt"] atomically:YES encoding:4 error:&e]; printf("may write into it %s, %ld\n", ok ? "yes" : "no", e.code);
        say("folder listing", [NSFileManager.defaultManager contentsOfDirectoryAtPath:b.bundlePath error:nil]);
        say("process", NSProcessInfo.processInfo.processName); say("core info", (id)CFDictionaryGetValue((CFDictionaryRef)b.infoDictionary, CFSTR("CFBundleVersion")));
        NSUserDefaults *u = NSUserDefaults.standardUserDefaults; [u setObject:@{@"a": @1} forKey:@"saved"]; say("saved", [u dictionaryForKey:@"saved"]);
    }
    return 0;
}
