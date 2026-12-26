// std::regex: the matcher is the app's own code, but which characters `[[:alpha:]]`, `[[.hyphen.]]`, `[[=a=]]` and `\w`
// mean, what `.` leaves out and how a range compares is asked of the library.
#include <cstdio>
#include <regex>
#include <string>

static std::string quoted(const std::string &s) {
    std::string out;
    for (char c : s) out += c == '\n' ? std::string("\\n") : std::string(1, c);
    return out;
}

static void search(const char *pattern, const std::string &text, std::regex::flag_type flags = std::regex::ECMAScript) {
    printf("/%s/ in \"%s\":", pattern, quoted(text).c_str());
    try {
        std::regex r(pattern, flags);
        int found = 0;
        for (std::sregex_iterator i(text.begin(), text.end(), r), end; i != end && found < 12; ++i, ++found) {
            printf(" [%s", quoted(i->str()).c_str());
            for (size_t g = 1; g < i->size(); g++) printf("|%s", (*i)[g].matched ? quoted((*i)[g].str()).c_str() : "-");
            printf("]@%ld", (long)i->position());
        }
        printf("%s\n", found ? "" : " nothing");
    } catch (const std::regex_error &e) { printf(" error %d: %s\n", (int)e.code(), e.what()); }
}

static void classes() {
    std::regex_traits<char> t;
    std::regex_traits<wchar_t> w;
    for (std::string name : {"alnum", "alpha", "blank", "cntrl", "digit", "graph", "lower", "print", "punct", "space", "upper", "xdigit", "d", "s", "w", "ALPHA", "Digit", "nothing", ""})
        for (bool any : {false, true}) {
            auto m = t.lookup_classname(name.begin(), name.end(), any);
            std::wstring wide(name.begin(), name.end());
            auto n = w.lookup_classname(wide.begin(), wide.end(), any);
            int count = 0, high = -1;
            for (int c = 0; c < 256; c++) if (t.isctype((char)c, m)) count++, high = c;
            // How the mask is made is each system's own; what is in it is not.
            printf("%s%s: %s %d characters, the last %d; wide %s\n", name.c_str(), any ? " any case" : "", m ? "known" : "unknown", count, high, n ? "known" : "unknown");
        }
    for (std::string name : {"NUL", "alert", "tab", "newline", "space", "hyphen", "hyphen-minus", "period", "full-stop", "slash", "zero", "nine", "A", "a", "z", "left-square-bracket", "tilde", "DEL", "ae", "ch", "nonsense", ""}) {
        auto s = t.lookup_collatename(name.begin(), name.end());
        printf("%s:", name.c_str());
        for (unsigned char c : s) printf(" %d", c);
        puts("");
    }
    std::string e = "e", x = "Straße";
    printf("%zu %zu\n", t.transform(x.begin(), x.end()).size(), t.transform_primary(e.begin(), e.end()).size());
    printf("%c %c %d %d %d\n", t.translate('Q'), t.translate_nocase('Q'), t.value('7', 8), t.value('9', 8), t.value('f', 16));
}

int main() {
    using R = std::regex;
    search("a+b*", "aaab ab b a");
    search("(\\w+)@(\\w+)\\.com", "write to joe@example.com or ann_1@test.com!");
    search("\\d{2,3}", "1 22 333 4444 55555");
    search("\\s+", "a  b\tc\nd");
    search("[^\\s\\d]+", "ab12 cd");
    search("\\W+", "ab, cd_e; f");
    search("\\D+", "12ab34");
    search("\\S+", " one two ");
    search("[[:upper:]][[:lower:]]*", "Hello World FOO bar");
    search("[[:upper:]]+", "Hello World FOO bar", R::icase);
    search("[[:punct:]]", "a.b,c!d$e+f");
    search("[[:xdigit:]]+", "0xCAFE beefy 12g");
    search("[[.hyphen.]x]+", "a-x--b");
    search("[[=e=]]", "eEe\xc3\xa9");
    search("[a-f]+", "ABCdefgh", R::icase);
    search("[a-f]+", "ABCdefgh", R::collate);
    search(".+", "one line\nand another\rthird");
    search("^.", "ab\ncd", R::ECMAScript | R::multiline);
    search("^.", "ab\ncd");
    search(".$", "ab\ncd", R::ECMAScript | R::multiline);
    search("\\bfoo\\b", "foo food foo");
    search("\\Boo", "foo oo");
    search("(a)|(b)", "ab");
    search("(?:ab)+(?=c)", "ababc abab");
    search("a(?!b)", "ab ac");
    search("(a*)*", "aab");
    search("(.)\\1", "hello bookkeeper");
    search("\\x41\\u0042\\cJ", "xAB\ny");
    search("a.*?b", "a1b2b");
    search("[]", "abc");
    search("[^]", "ab");
    search("a{2}", "aaaaa");
    search("(ab){1,2}c", "ababc abc");
    // The other ways to write one.
    search("\\(a\\)\\1", "aa ba", R::basic);
    search("a\\{2\\}", "aaaa", R::basic);
    search("a.c", "abc a\nc", R::basic);
    search("(a|b)+", "abba c", R::extended);
    search("a.c", "abc a\nc", R::extended);
    search("[[:digit:]]+|x", "12x", R::extended);
    search("a\\.b|\\\"q\\\"", "a.b \"q\"", R::awk);
    search("one\ntwo", "two one", R::grep);
    search("one\ntwo+", "twoo one", R::egrep);
    // Wrong ones.
    for (auto p : {"(", ")", "[a", "a{", "a{2,1}", "*", "\\", "[b-a]", "[[:nothing:]]", "[[.nothing.]]", "\\2(a)", "a**", "(?<a>b)", "\\c1", "\\xg"}) search(p, "a(b");

    std::string text = "the quick brown fox";
    printf("%s\n", std::regex_replace(text, R("(\\w+) (\\w+)"), "$2 $1").c_str());
    printf("%s\n", std::regex_replace(text, R("o"), "[$&|$`|$'|$$]").c_str());
    printf("%s\n", std::regex_replace(text, R("\\s"), "_", std::regex_constants::format_first_only).c_str());
    printf("%s\n", std::regex_replace(text, R("(q)(u)"), "\\2\\1&", std::regex_constants::format_sed).c_str());
    R space(" ");
    std::sregex_token_iterator parts(text.begin(), text.end(), space, -1), none;
    for (; parts != none; ++parts) printf("<%s>", parts->str().c_str());
    puts("");
    std::wregex wide(L"[[:alpha:]]+(.)");
    std::wsmatch m;
    std::wstring in = L"12 abc! d";
    printf("%d %ls %ls\n", std::regex_search(in, m, wide), m.str().c_str(), m[1].str().c_str());
    std::cmatch c;
    R date("(\\d+)-(\\d+)-(\\d+)");
    printf("%d %d\n", std::regex_match("2026-12-25", c, date), (int)c.size());
    classes();
}
