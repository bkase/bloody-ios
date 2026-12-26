// std::locale and its facets: which there are, what they are asked through the library's own functions, and facets of the
// app's own in their place; money, dates, encodings, and the old strstreams.
#include <codecvt>
#include <cstdio>
#include <cstring>
#include <ctime>
#include <format>
#include <iomanip>
#include <iostream>
#include <locale>
#include <sstream>
#include <string>
#include <strstream>
#include <vector>

template <class F> static void with(const char *what, F f) {
    printf("%s:", what);
    try { f(); } catch (const std::bad_cast &e) { printf(" bad cast: %s", e.what()); } catch (const std::exception &e) { printf(" caught: %s", e.what()); }
    puts("");
}
static std::string hex(const std::string &s) {
    std::string out;
    char b[4];
    for (unsigned char c : s) snprintf(b, 4, "%02x", c), out += b;
    return out;
}

struct Point : std::numpunct<char> {
    char do_decimal_point() const override { return ','; }
    char do_thousands_sep() const override { return '.'; }
    std::string do_grouping() const override { return "\3\2"; }
    std::string do_truename() const override { return "ja"; }
    std::string do_falsename() const override { return "nein"; }
};
struct Euro : std::moneypunct<char, false> {
    char do_decimal_point() const override { return ','; }
    char do_thousands_sep() const override { return '.'; }
    std::string do_grouping() const override { return "\3"; }
    std::string do_curr_symbol() const override { return "EUR"; }
    std::string do_positive_sign() const override { return ""; }
    std::string do_negative_sign() const override { return "()"; }
    int do_frac_digits() const override { return 2; }
    pattern do_pos_format() const override { return {{value, space, symbol, sign}}; }
    pattern do_neg_format() const override { return {{sign, value, space, symbol}}; }
};
struct WideYen : std::moneypunct<wchar_t, true> {
    std::wstring do_curr_symbol() const override { return L"JPY "; }
    std::string do_grouping() const override { return ""; }
};
struct Own : std::locale::facet {
    static std::locale::id id;
    int value;
    explicit Own(int v, size_t refs = 0) : facet(refs), value(v) {}
    ~Own() override { printf(" own %d ends", value); }
};
std::locale::id Own::id;

static void locales() {
    using std::locale;
    with("names", [] {
        printf(" %s %s %d", locale().name().c_str(), locale::classic().name().c_str(), locale() == locale::classic());
        printf(" %s", locale("C").name().c_str());
        printf(" %s", locale("POSIX").name().c_str());
        printf(" %s", locale(locale::classic(), new Point).name().c_str());
    });
    with("one nobody has", [] { locale("nonsense"); });
    with("null", [] { locale(static_cast<const char *>(nullptr)); });
    with("facets", [] {
        const locale &c = locale::classic();
        printf(" %d%d%d%d%d%d", std::has_facet<std::ctype<char>>(c), std::has_facet<std::ctype<wchar_t>>(c), std::has_facet<std::num_put<char>>(c), std::has_facet<std::money_get<wchar_t>>(c), std::has_facet<std::messages<char>>(c), std::has_facet<Own>(c));
        std::use_facet<Own>(c);
    });
    with("an own one", [] {
        locale a(locale::classic(), new Own(1)), b(a, new Own(2)), copy = a;
        printf(" %d %d %d", std::use_facet<Own>(a).value, std::use_facet<Own>(b).value, std::use_facet<Own>(copy).value);
        printf(" equal %d %d", a == copy, a == b);
        locale c = locale::classic().combine<Own>(b);
        a = locale();
        printf(" %d", std::use_facet<Own>(c).value);
        locale::classic().combine<Own>(locale::classic());
    });
    with("of two", [] {
        locale own(locale::classic(), new Point);
        locale mixed(locale::classic(), own, locale::numeric), other(own, locale::classic(), locale::numeric), named(own, "C", locale::ctype);
        printf(" %c %c %c", std::use_facet<std::numpunct<char>>(mixed).decimal_point(), std::use_facet<std::numpunct<char>>(other).decimal_point(), std::use_facet<std::numpunct<char>>(named).decimal_point());
    });
    with("the global one", [] {
        locale was = locale::global(locale(locale::classic(), new Point));
        std::ostringstream o;
        o << 1234567.5 << ' ' << std::boolalpha << true << ' ' << 12345678 << ' ' << std::setprecision(12) << 1234567.25;
        printf(" %s, %s", o.str().c_str(), std::to_string(1.5).c_str());
        std::cout << 1234 << "\n" << std::flush;
        locale::global(was);
        std::ostringstream p;
        p << 1234567;
        printf(" %s", p.str().c_str());
    });
    with("reading groups", [] {
        for (auto text : {"1.23.456,5", "1.234.567,5", "123456,5", "1.2.3", "12.345", "1.", ".5", "ja", "nein", "jax"}) {
            std::istringstream i(text);
            i.imbue(locale(locale::classic(), new Point));
            double d = -1;
            i >> d;
            printf(" %g%s", d, i.fail() ? "!" : "");
            std::istringstream j(text);
            j.imbue(i.getloc());
            bool b = false;
            j >> std::boolalpha >> b;
            printf("%s", j.fail() ? "" : b ? "yes" : "no");
        }
    });
    with("comparing", [] {
        const locale &c = locale::classic();
        std::string a = "apple", b = "Banana";
        auto &t = std::use_facet<std::collate<char>>(c);
        printf(" %d %d %d", c(a, b), c(b, a), t.compare(a.data(), a.data() + 5, a.data(), a.data() + 4));
        printf(" %s %d", t.transform(a.data(), a.data() + 5).c_str(), t.hash(a.data(), a.data() + 5) == t.hash(a.data(), a.data() + 5));
        auto &w = std::use_facet<std::collate<wchar_t>>(c);
        printf(" %d %ls", w.compare(L"ab", L"ab" + 2, L"b", L"b" + 1), w.transform(L"xy", L"xy" + 2).c_str());
    });
    with("messages", [] {
        auto &m = std::use_facet<std::messages<char>>(locale::classic());
        auto c = m.open("nowhere", locale::classic());
        printf(" %d %s", (int)c, m.get(c, 1, 2, "the text itself").c_str());
        if (c >= 0) m.close(c);
    });
}

static void characters() {
    auto &c = std::use_facet<std::ctype<char>>(std::locale::classic());
    auto &w = std::use_facet<std::ctype<wchar_t>>(std::locale::classic());
    using B = std::ctype_base;
    const std::pair<const char *, B::mask> kinds[] = {{"space", B::space}, {"print", B::print}, {"cntrl", B::cntrl}, {"upper", B::upper}, {"lower", B::lower}, {"alpha", B::alpha}, {"digit", B::digit}, {"punct", B::punct}, {"xdigit", B::xdigit}, {"blank", B::blank}, {"alnum", B::alnum}, {"graph", B::graph}};
    for (auto &[name, mask] : kinds) {
        unsigned sum = 0, wide = 0;
        for (int i = 0; i < 128; i++) sum = sum * 31 + c.is(mask, (char)i), wide = wide * 31 + w.is(mask, (wchar_t)i);
        printf("%s %08x %d\n", name, sum, sum == wide);
    }
    const char text[] = "  Hello, World 42";
    const wchar_t wides[] = L"  Hello, World 42";
    printf("%ld %ld %ld %ld\n", (long)(c.scan_is(B::digit, text, text + 17) - text), (long)(c.scan_not(B::space, text, text + 17) - text), (long)(w.scan_is(B::punct, wides, wides + 17) - wides), (long)(w.scan_not(B::space, wides, wides + 17) - wides));
    char b[18];
    wchar_t v[18];
    strcpy(b, text), c.toupper(b, b + 17), printf("%s", b), c.tolower(b, b + 17), printf("%s %c%c\n", b, c.toupper('q'), c.tolower('Q'));
    wmemcpy(v, wides, 18), w.toupper(v, v + 17), printf("%ls", v), w.tolower(v, v + 17), printf("%ls %lc%lc\n", v, w.toupper(L'q'), w.tolower(L'Q'));
    w.widen(text, text + 18, v), printf("%ls ", v), w.narrow(L"ab\u20acd", L"ab\u20acd" + 5, '?', b), printf("%s %c %c\n", b, w.narrow(L'x', '-'), w.narrow(L'\u20ac', '-'));
    B::mask masks[4];
    c.is("a1 B", "a1 B" + 4, masks);
    printf("%d%d%d%d %d\n", !!(masks[0] & B::lower), !!(masks[1] & B::digit), !!(masks[2] & B::space), !!(masks[3] & B::upper), !!(masks[3] & B::lower));
    // One whose table is its own.
    struct Digits : std::ctype<char> {
        mask kinds[table_size] = {};
        Digits() : std::ctype<char>(kinds) { for (int i = 'a'; i < 'f'; i++) kinds[i] = digit; kinds['_'] = space; }
    };
    std::locale own(std::locale::classic(), new Digits);
    printf("%d %d %d\n", std::isdigit('b', own), std::isdigit('1', own), std::isspace('_', own));
    std::istringstream words("one_two__three four");
    words.imbue(own);
    for (std::string s; words >> s;) printf("[%s]", s.c_str());
    puts("");
}

template <class C> static void convert(const char *name, const std::codecvt<C, char, std::mbstate_t> &f, const std::vector<std::string> &inputs) {
    printf("%s: encoding %d longest %d same %d\n", name, f.encoding(), f.max_length(), f.always_noconv());
    for (auto &in : inputs) {
        C out[8] = {};
        std::mbstate_t state = {};
        const char *from = in.data();
        C *to = out;
        auto r = f.in(state, from, from + in.size(), from, out, out + 8, to);
        printf("  %s in %d %ld:", hex(in).c_str(), r, (long)(from - in.data()));
        for (C *p = out; p != to; p++) printf(" %x", (unsigned)*p);
        state = {};
        printf(" | length %d", f.length(state, in.data(), in.data() + in.size(), 2));
        char back[12];
        const C *read = out;
        char *end = back;
        state = {};
        r = f.out(state, out, to, read, back, back + 5, end);
        printf(" | out %d %ld %s", r, (long)(read - out), hex(std::string(back, end)).c_str());
        char *rest = back;
        r = f.unshift(state, back, back + 4, rest);
        printf(" | %d %ld\n", r, (long)(rest - back));
    }
}

static void encodings() {
    const std::locale &c = std::locale::classic();
    std::vector<std::string> texts = {"abc", "\xc3\xa9\xe2\x82\xac", "\xf0\x9f\x98\x80!", "a\xe2\x82", "a\xff" "b", "\xc0\x80", "\xed\xa0\x80", "\xf4\x90\x80\x80", "\xef\xbb\xbfx", "0123456789", "\xf0\x9f", ""};
    convert("char", std::use_facet<std::codecvt<char, char, std::mbstate_t>>(c), {"abc", "\xff"});
    convert("char16_t", std::use_facet<std::codecvt<char16_t, char, std::mbstate_t>>(c), texts);
    convert("char32_t", std::use_facet<std::codecvt<char32_t, char, std::mbstate_t>>(c), texts);
    convert<char16_t>("utf8 of char16_t", std::codecvt_utf8<char16_t>(), texts);
    convert<char32_t>("utf8 with a mark", std::codecvt_utf8<char32_t, 0x10ffff, std::codecvt_mode(std::consume_header | std::generate_header)>(), texts);
    convert<wchar_t>("utf8 of wchar_t up to ff", std::codecvt_utf8<wchar_t, 0xff>(), texts);
    convert<char16_t>("utf8_utf16 of char16_t", std::codecvt_utf8_utf16<char16_t>(), texts);
    convert<char32_t>("utf8_utf16 of char32_t", std::codecvt_utf8_utf16<char32_t>(), texts);
    std::vector<std::string> pairs = {std::string("\0a\x20\xac", 4), std::string("a\0\xac\x20", 4), "\xfe\xff\x01\x02", "\xff\xfe\x01\x02", std::string("\xd8\x3d\xde\0", 4), std::string("\x3d\xd8\0\xde", 4), "\xd8\x3d", "\xdc\x01\x20\x20", "abc"};
    convert<char16_t>("utf16 of char16_t", std::codecvt_utf16<char16_t>(), pairs);
    convert<char32_t>("utf16, little ends", std::codecvt_utf16<char32_t, 0x10ffff, std::little_endian>(), pairs);
    convert<wchar_t>("utf16 with a mark", std::codecvt_utf16<wchar_t, 0x10ffff, std::codecvt_mode(std::consume_header | std::generate_header)>(), pairs);

    std::wstring_convert<std::codecvt_utf8_utf16<char16_t>, char16_t> s;
    std::u16string wide = s.from_bytes("z\xc3\x9f\xf0\x9f\x8d\x8c");
    printf("%zu %zu %s\n", wide.size(), s.converted(), hex(s.to_bytes(wide)).c_str());
    with("converting what is none", [&] { s.from_bytes("\xff"); });
    std::wstring_convert<std::codecvt_utf8<wchar_t>> mild("bad", L"bad too");
    printf("%s %ls\n", hex(mild.to_bytes(L"\u20ac")).c_str(), mild.from_bytes("\xc3").c_str());
    std::ostringstream bytes;
    {
        std::wbuffer_convert<std::codecvt_utf8<wchar_t>> through(bytes.rdbuf());
        std::wostream o(&through);
        o << L"gr\u00fc\u00dfe" << 42 << std::flush;
    }
    printf("%s\n", hex(bytes.str()).c_str());
}

static void money() {
    std::locale own(std::locale(std::locale::classic(), new Euro), new WideYen);
    with("classic", [] {
        std::ostringstream o;
        o << std::showbase << std::put_money(123456.0L) << '|' << std::put_money(-123456.0L) << '|' << std::put_money("99") << '|' << std::put_money(5.0L, true);
        printf(" %s", o.str().c_str());
        auto &p = std::use_facet<std::moneypunct<char, true>>(std::locale::classic());
        printf(" [%s] [%s] [%s] %d %zu %d %d", p.curr_symbol().c_str(), p.positive_sign().c_str(), p.negative_sign().c_str(), p.frac_digits(), p.grouping().size(), p.pos_format().field[0], p.neg_format().field[3]);
    });
    with("euros", [&] {
        std::ostringstream o;
        o.imbue(own);
        for (auto v : {123456789.0L, -123456789.0L, 5.0L, -5.0L, 0.0L, 12.6L}) o << std::noshowbase << std::put_money(v) << '|' << std::showbase << std::put_money(v) << '|';
        o << std::put_money("12345678901234567890") << '|' << std::put_money("-1x2") << '|' << std::put_money("abc") << '|';
        for (auto side : {std::ios::left, std::ios::right, std::ios::internal}) {
            o.setf(side, std::ios::adjustfield);
            o << std::setfill('*') << std::setw(16) << std::put_money(-1234.0L) << '|';
        }
        printf(" %s", o.str().c_str());
    });
    with("reading euros", [&] {
        for (auto text : {"1.234.567,89 EUR", "12,30", "(12,30 EUR)", "(12,30)", "12,3", "1.23,45", "12", "x", "12,30 US", "0,05 EUR"}) {
            std::istringstream i(text);
            i.imbue(own);
            long double v = -1;
            i >> std::get_money(v);
            printf(" %Lg%s", v, i.fail() ? "!" : "");
            std::istringstream j(text);
            j.imbue(own);
            std::string digits = "none";
            j >> std::showbase >> std::get_money(digits);
            printf("/%s%s", digits.c_str(), j.fail() ? "!" : "");
        }
    });
    with("wide yen", [&] {
        std::wostringstream o;
        o.imbue(own);
        o << std::showbase << std::put_money(1234.0L, true) << L'|' << std::put_money(L"-77", true);
        printf(" %ls", o.str().c_str());
        std::wistringstream i(L"JPY 500 -20");
        i.imbue(own);
        std::wstring s;
        long double v = 0;
        i >> std::showbase >> std::get_money(s, true) >> std::noshowbase >> std::get_money(v, true);
        printf(" %ls %Lg", s.c_str(), v);
    });
}

static void show_time(const std::tm &t) { printf(" %d-%d-%d %d:%d:%d w%d y%d", t.tm_year, t.tm_mon, t.tm_mday, t.tm_hour, t.tm_min, t.tm_sec, t.tm_wday, t.tm_yday); }

static void times() {
    std::tm t = {};
    t.tm_year = 126, t.tm_mon = 1, t.tm_mday = 3, t.tm_hour = 17, t.tm_min = 5, t.tm_sec = 9, t.tm_wday = 2, t.tm_yday = 33;
    for (char c : std::string("aAbBcCdDeFgGhHIjmMnprRStTuUVwWxXyY%")) {
        std::ostringstream o;
        o << std::put_time(&t, (std::string("%") + c).c_str());
        printf("%%%c [%s] ", c, o.str() == "\n" ? "newline" : o.str() == "\t" ? "tab" : o.str().c_str());
    }
    puts("");
    std::wostringstream w;
    w << std::put_time(&t, L"%A, %d. %B %Y %Ey %Od") << L'|' << std::put_time(&t, L"no format") << L'|' << std::put_time(&t, L"%");
    printf("%ls\n", w.str().c_str());
    const std::pair<const char *, const char *> reads[] = {{"%Y-%m-%d %H:%M:%S", "2026-12-25 10:11:12"}, {"%d/%b/%y", "3/Feb/99"}, {"%d %B %Y", "14 march 2001"}, {"%A %a", "Friday Sat"}, {"%I:%M %p", "11:30 PM"}, {"%I %p", "12 am"}, {"%D", "02/03/04"}, {"%T", "1:2:3"}, {"%R", "23:59"}, {"%r", "01:02:03 PM"}, {"%F", "2020-02-29"}, {"%j", "366"}, {"%y", "68"}, {"%y", "69"}, {"%H", "25"}, {"%m", "13"}, {"%Y", "12345"}, {"%n%t%d", "  7"}, {"%%%d", "%8"}, {"x%d", "y1"}, {"%c", "Tue Feb  3 17:05:09 2026"}, {"%x", "02/03/26"}, {"%X", "17:05:09"}, {"%d", ""}, {"%b", "Ju"}, {"%B", "Jun"}, {"%e", " 9"}, {"%w", "6"}, {"%C", "20"}};
    for (auto &[format, text] : reads) {
        std::tm r = {};
        std::istringstream i(text);
        i >> std::get_time(&r, format);
        printf("%s of %s:", format, text);
        show_time(r);
        printf("%s%s\n", i.fail() ? " fail" : "", i.eof() ? " eof" : "");
    }
    auto &g = std::use_facet<std::time_get<char>>(std::locale::classic());
    printf("order %d\n", g.date_order());
    using I = std::istreambuf_iterator<char>;
    auto read = [&](const char *text, auto f) {
        std::istringstream i(text);
        std::ios_base::iostate e = std::ios_base::goodbit;
        std::tm r = {};
        f(I(i), I(), i, e, &r);
        printf("%s:", text);
        show_time(r);
        printf(" %d\n", (int)e);
    };
    read("12:34:56", [&](auto &&...a) { g.get_time(a...); });
    read("02/03/26", [&](auto &&...a) { g.get_date(a...); });
    read("Wednesday", [&](auto &&...a) { g.get_weekday(a...); });
    read("Septem", [&](auto &&...a) { g.get_monthname(a...); });
    read("Sep", [&](auto &&...a) { g.get_monthname(a...); });
    read("1987", [&](auto &&...a) { g.get_year(a...); });
    read("87", [&](auto &&...a) { g.get_year(a...); });
    std::wistringstream wide(L"2026 Mar Mon");
    std::tm r = {};
    wide >> std::get_time(&r, L"%Y %b %a");
    show_time(r);
    printf(" %d\n", wide.fail());
}

static void old_streams() {
    std::ostrstream o;
    o << "grows " << 42 << ' ' << std::string(100, 'x') << std::ends;
    char *s = o.str();
    printf("%zu %d %.12s\n", strlen(s), o.pcount(), s);
    o << "frozen";
    printf("%d\n", o.fail());
    o.freeze(false);
    char room[8];
    std::ostrstream fixed(room, sizeof room);
    fixed << "0123456789";
    printf("%.8s %d %d\n", room, fixed.pcount(), fixed.bad());
    char start[16] = "ab";
    std::ostrstream after(start, sizeof start, std::ios::app);
    after << "cd" << std::ends;
    printf("%s\n", start);
    std::istrstream in("12 words here"), some("123456", 3);
    int n = 0, m = 0;
    std::string word;
    in >> n >> word;
    some >> m;
    printf("%d %s %d %d\n", n, word.c_str(), m, some.eof());
    in.seekg(0);
    in >> n;
    printf("%d %s\n", n, in.str());
    std::strstream both;
    both << "x 7 " << 1.5 << std::ends;
    char x;
    double d;
    both >> x >> n >> d;
    printf("%c %d %g\n", x, n, d);
}

static void formats() {
    std::locale own(std::locale::classic(), new Point);
    puts(std::format("{} {:5}|{:<5}|{:^5}|{:*>5} {:#x} {:#b} {:+} {:05}", 1, 2, 3, 4, 5, 255, 5, 6, -42).c_str());
    puts(std::format("{} {} {} {:.3} {:e} {:g} {:a} {:.2f} {:10.1f}|{} {}", 0.1, 1e100, 1.0, 3.14159, 12345.678, 0.00001, 1.5, 2.005, 9.96, 1.0f / 3, -0.0).c_str());
    puts(std::format(own, "{:L} {:L} {:L} {}", 1234567, 1234567.25, true, 1234567).c_str());
    puts(std::format("{:s} {:_^9} {:>8.3} {:c} {:d}", "text", "quo\"te\n", "abcdef", 'c', 'c').c_str());
    printf("%ls\n", std::format(L"{} {:6.2f} {}", L"wide", 3.14159, 42).c_str());
    with("a wrong one", [] { (void)std::vformat("{:d}", std::make_format_args("text")); });
}

int main() {
    locales();
    characters();
    encodings();
    money();
    times();
    old_streams();
    formats();
}
