// std::string and std::wstring where their members are the library's and not the app's: every one of
// them is called through a pointer the optimizer cannot see through, or is one the headers do not
// define; and numbers as text and back.
#include <cerrno>
#include <charconv>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <limits>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

static void show(const char *what, const std::string &s) { printf("%s: %zu \"%s\"\n", what, s.size(), s.c_str()); }
static void show(const char *what, const std::wstring &s) {
    printf("%s: %zu L\"", what, s.size());
    for (wchar_t c : s) printf(c < 128 ? "%c" : "\\x%x", (int)c);
    printf("\"\n");
}

// The same for both kinds of characters.
#define W(s) wide_or_not<C>(s, L##s)
template <class C> const C *wide_or_not(const char *a, const wchar_t *b) {
    if constexpr (sizeof(C) == 1) return a; else return b;
}
template <class S> static void refuse(const char *what, S f) {
    try { f(); printf("%s: fine?\n", what); }
    catch (const std::out_of_range &e) { printf("%s: out_of_range %s\n", what, e.what()); }
    catch (const std::length_error &e) { printf("%s: length_error %s\n", what, e.what()); }
    catch (const std::invalid_argument &e) { printf("%s: invalid_argument %s\n", what, e.what()); }
}

template <class C> static void members() {
    using S = std::basic_string<C>;
    // Pointers to members: what the library exports, not what the compiler would put inline.
    S &(S::*volatile append)(const C *, size_t) = &S::append;
    S &(S::*volatile append_fill)(size_t, C) = &S::append;
    S &(S::*volatile append_part)(const S &, size_t, size_t) = &S::append;
    S &(S::*volatile append_all)(const C *) = &S::append;
    S &(S::*volatile assign)(const C *, size_t) = &S::assign;
    S &(S::*volatile assign_all)(const C *) = &S::assign;
    S &(S::*volatile assign_fill)(size_t, C) = &S::assign;
    S &(S::*volatile assign_part)(const S &, size_t, size_t) = &S::assign;
    S &(S::*volatile insert)(size_t, const C *, size_t) = &S::insert;
    S &(S::*volatile insert_all)(size_t, const C *) = &S::insert;
    S &(S::*volatile insert_fill)(size_t, size_t, C) = &S::insert;
    S &(S::*volatile insert_part)(size_t, const S &, size_t, size_t) = &S::insert;
    typename S::iterator (S::*volatile insert_one)(typename S::const_iterator, C) = &S::insert;
    S &(S::*volatile replace)(size_t, size_t, const C *, size_t) = &S::replace;
    S &(S::*volatile replace_all)(size_t, size_t, const C *) = &S::replace;
    S &(S::*volatile replace_fill)(size_t, size_t, size_t, C) = &S::replace;
    S &(S::*volatile replace_part)(size_t, size_t, const S &, size_t, size_t) = &S::replace;
    S &(S::*volatile erase)(size_t, size_t) = &S::erase;
    void (S::*volatile push_back)(C) = &S::push_back;
    void (S::*volatile resize)(size_t, C) = &S::resize;
    void (S::*volatile reserve)(size_t) = &S::reserve;
    int (S::*volatile compare_all)(const C *) const = &S::compare;
    int (S::*volatile compare_n)(size_t, size_t, const C *, size_t) const = &S::compare;
    int (S::*volatile compare_part)(size_t, size_t, const S &, size_t, size_t) const = &S::compare;
    int (S::*volatile compare_from)(size_t, size_t, const C *) const = &S::compare;
    size_t (S::*volatile find)(const C *, size_t, size_t) const = &S::find;
    size_t (S::*volatile rfind)(const C *, size_t, size_t) const = &S::rfind;
    size_t (S::*volatile find_c)(C, size_t) const = &S::find;
    size_t (S::*volatile rfind_c)(C, size_t) const = &S::rfind;
    size_t (S::*volatile first_of)(const C *, size_t, size_t) const = &S::find_first_of;
    size_t (S::*volatile last_of)(const C *, size_t, size_t) const = &S::find_last_of;
    size_t (S::*volatile first_not)(const C *, size_t, size_t) const = &S::find_first_not_of;
    size_t (S::*volatile last_not)(const C *, size_t, size_t) const = &S::find_last_not_of;
    size_t (S::*volatile copy)(C *, size_t, size_t) const = &S::copy;
    const C &(S::*volatile at)(size_t) const = &S::at;

    S s;
    show("empty", s);
    (s.*append)(W("hello"), 5);
    show("append", s);
    (s.*append_fill)(3, C('!'));
    show("fill", s);
    (s.*append)(W(" and more that does not fit into the object itself"), 50);
    show("grown", s);
    S t(s);
    show("copy", t);
    (t.*append_part)(s, 5, 7);
    show("part", t);
    (t.*append_all)(W("..."));
    show("all", t);
    (t.*assign)(W("short"), 5);
    show("assign", t);
    (t.*assign_all)(W("a somewhat longer text than that one before it"));
    show("assign all", t);
    (t.*assign)(t.data() + 2, 8);
    show("assign from itself", t);
    (t.*assign_fill)(30, C('x'));
    show("assign fill", t);
    (t.*assign_part)(s, 6, 20);
    show("assign part", t);
    (t.*insert)(3, W("INSERTED"), 8);
    show("insert", t);
    (t.*insert)(3, t.data() + 1, 6);
    show("insert from itself", t);
    (t.*insert_all)(0, W(">"));
    show("insert all", t);
    (t.*insert_fill)(1, 4, C('-'));
    show("insert fill", t);
    (t.*insert_part)(2, s, 0, 5);
    show("insert part", t);
    auto where = (t.*insert_one)(t.begin() + 3, C('Z'));
    printf("one at %zu\n", (size_t)(where - t.begin()));
    show("insert one", t);
    (t.*replace)(0, 4, W("REPLACED"), 8);
    show("replace longer", t);
    (t.*replace)(0, 8, W("r"), 1);
    show("replace shorter", t);
    (t.*replace)(2, 3, t.data(), 10);
    show("replace from itself", t);
    (t.*replace_all)(1, 1, W("<>"));
    show("replace all", t);
    (t.*replace_fill)(1, 2, 5, C('*'));
    show("replace fill", t);
    (t.*replace_part)(1, 5, s, 1, 3);
    show("replace part", t);
    (t.*erase)(2, 5);
    show("erase", t);
    (t.*erase)(10, S::npos);
    show("erase to the end", t);
    for (int i = 0; i < 40; i++) (t.*push_back)(C('a' + i % 26));
    show("push_back", t);
    (t.*resize)(60, C('='));
    show("resize up", t);
    (t.*resize)(4, C('='));
    show("resize down", t);
    (t.*reserve)(100);
    printf("reserved: %d\n", t.capacity() >= 100);
    t.shrink_to_fit();
    show("shrunk", t);
    S u;
    u = t;
    u = s;
    show("operator=", u);
    u = C('q');
    show("operator= one", u);
    S v(s, 3, 9);
    show("substring", v);
    S w(std::move(s));
    show("moved", w);
    const S hay = W("abcabcabd, abc");
    printf("find %zu %zu %zu\n", (hay.*find)(W("abd"), 0, 3), (hay.*find)(W("abc"), 1, 3), (hay.*find)(W("nothing"), 0, 7));
    printf("find empty %zu %zu\n", (hay.*find)(W(""), 14, 0), (hay.*find)(W(""), 15, 0) == S::npos ? 99 : 0);
    printf("rfind %zu %zu %zu\n", (hay.*rfind)(W("abc"), S::npos, 3), (hay.*rfind)(W("abc"), 5, 3), (hay.*rfind)(W("x"), 9, 1) == S::npos ? 99 : 0);
    printf("find char %zu %zu %zu\n", (hay.*find_c)(C('c'), 0), (hay.*find_c)(C('c'), 3), (hay.*rfind_c)(C('c'), 12));
    printf("first of %zu last of %zu\n", (hay.*first_of)(W(", d"), 0, 3), (hay.*last_of)(W("bd"), S::npos, 2));
    printf("first not %zu last not %zu\n", (hay.*first_not)(W("abc"), 0, 3), (hay.*last_not)(W("abc"), S::npos, 3));
    printf("compare %d %d %d %d\n", (hay.*compare_all)(W("abcabcabd, abc")) == 0, (hay.*compare_all)(W("abd")) < 0, (hay.*compare_all)(W("abc")) > 0, (hay.*compare_all)(W("")) > 0);
    printf("compare parts %d %d %d\n", (hay.*compare_n)(0, 3, W("abcx"), 3), (hay.*compare_part)(3, 3, hay, 0, 3), (hay.*compare_from)(6, 3, W("abc")) > 0);
    C out[8] = {};
    printf("copy %zu", (hay.*copy)(out, 7, 9));
    show(" ", S(out));
    printf("at %c\n", (int)(hay.*at)(8));
    show("plus", W("(") + hay + W(")"));

    refuse("at", [&] { (hay.*at)(14); });
    refuse("insert", [&] { (t.*insert)(5, W("x"), 1); });
    refuse("replace", [&] { (t.*replace)(9, 0, W("x"), 1); });
    refuse("erase", [&] { (t.*erase)(9, 1); });
    refuse("substr", [&] { t.substr(9); });
    refuse("copy", [&] { (hay.*copy)(out, 1, 20); });
    refuse("compare", [&] { (hay.*compare_n)(20, 1, W("x"), 1); });
    refuse("reserve", [&] { (t.*reserve)(S::npos - 3); });
    refuse("append", [&] { (t.*append_fill)(S::npos - 2, C('x')); });
}

template <class T> static void number(const char *what, T x) {
    show(what, std::to_string(x));
    show(what, std::to_wstring(x));
}

template <class T> static void chars(const char *what, T x) {
    char b[80];
    for (int base : {10, 2, 8, 16, 36, 7}) {
        auto r = std::to_chars(b, b + sizeof b, x, base);
        T back = 0;
        auto f = std::from_chars(b, r.ptr, back, base);
        printf("%s/%d %.*s %d %d\n", what, base, (int)(r.ptr - b), b, back == x, f.ptr == r.ptr);
    }
    auto r = std::to_chars(b, b + 1, x);
    printf("%s in one byte %d\n", what, r.ec == std::errc::value_too_large);
}

template <class T> static void floating(const char *what, T x) {
    char b[400];
    auto put = [&](const char *how, std::to_chars_result r) { printf("%s %s %.*s %d\n", what, how, (int)(r.ptr - b), b, (int)r.ec); return r; };
    auto r = put("", std::to_chars(b, b + sizeof b, x));
    T back = 0;
    auto f = std::from_chars(b, r.ptr, back);
    printf("  back %d %d\n", back == x || x != x, f.ptr == r.ptr);
    put("fixed", std::to_chars(b, b + sizeof b, x, std::chars_format::fixed));
    put("scientific", std::to_chars(b, b + sizeof b, x, std::chars_format::scientific));
    put("general", std::to_chars(b, b + sizeof b, x, std::chars_format::general));
    r = put("hex", std::to_chars(b, b + sizeof b, x, std::chars_format::hex));
    f = std::from_chars(b, r.ptr, back, std::chars_format::hex);
    printf("  back %d\n", back == x || x != x);
    put("fixed 3", std::to_chars(b, b + sizeof b, x, std::chars_format::fixed, 3));
    put("scientific 5", std::to_chars(b, b + sizeof b, x, std::chars_format::scientific, 5));
    put("general 4", std::to_chars(b, b + sizeof b, x, std::chars_format::general, 4));
    put("hex 2", std::to_chars(b, b + sizeof b, x, std::chars_format::hex, 2));
    printf("  too small %d\n", std::to_chars(b, b + 2, x).ec == std::errc::value_too_large);
}

static void read(const char *text) {
    double d = -1;
    auto r = std::from_chars(text, text + strlen(text), d);
    printf("from_chars \"%s\": %.17g, %td read, %d\n", text, d, r.ptr - text, (int)r.ec);
}

int main() {
    members<char>();
    members<wchar_t>();
    // UTF-8 is just bytes here.
    show("utf-8", std::string("größer") + " 日本");

    number("int", 42);
    number("int", std::numeric_limits<int>::min());
    number("unsigned", 4294967295u);
    number("long", -1234567890123456789l);
    number("unsigned long", 18446744073709551615ul);
    number("long long", -5ll);
    number("unsigned long long", 7ull);
    number("float", 1.5f);
    number("double", 3.14159265358979);
    number("double", -1e20);
    number("long double", 0.1l);

    size_t used = 0;
    printf("stoi %d", std::stoi("  42abc", &used)); printf(" %zu\n", used);
    printf("stoi 16 %d %d\n", std::stoi("0x1F", nullptr, 16), std::stoi("ff", &used, 16));
    printf("stoi 0 %d %d\n", std::stoi("0x1F", nullptr, 0), std::stoi("017", nullptr, 0));
    printf("stol %ld stoul %lu\n", std::stol("-99"), std::stoul("4000000000"));
    printf("stoll %lld stoull %llu\n", std::stoll("-9223372036854775808"), std::stoull("18446744073709551615"));
    printf("stof %g stod %.17g\n", std::stof("1.25e3"), std::stod("0.1", &used));
    printf("used %zu, stold %g\n", used, (double)std::stold("-2.5 apples"));
    printf("wide %d %ld %g\n", std::stoi(L"77 trombones", &used), std::stol(L"-8"), std::stod(L"6.5"));
    refuse("stoi nothing", [] { std::stoi("abc"); });
    refuse("stoi large", [] { std::stoi("99999999999"); });
    refuse("stol large", [] { std::stol("99999999999999999999"); });
    refuse("stoul nothing", [] { std::stoul(""); });
    refuse("stod nothing", [] { std::stod("x"); });
    refuse("stod large", [] { std::stod("1e999"); });
    refuse("stof large", [] { std::stof("1e99"); });
    refuse("stoi wide", [] { std::stoi(L"-"); });
    errno = 7;
    std::stoi("5");
    printf("errno stays %d\n", errno);

    chars("char", (signed char)-100);
    chars("short", (short)12345);
    chars("int", -2147483647 - 1);
    chars("unsigned", 4000000000u);
    chars("long", 9223372036854775807l);
    chars("unsigned long", 18446744073709551615ul);
    chars("zero", 0);
    int n = 5;
    const char *big = "99999999999";
    auto r = std::from_chars(big, big + 11, n);
    printf("too large %d %td %d\n", (int)r.ec, r.ptr - big, n);
    r = std::from_chars("-", big, n);
    r = std::from_chars("x", "x" + 1, n);
    printf("nothing %d %d\n", (int)r.ec, n);

    floating("tenth", 0.1);
    floating("large", 1.7976931348623157e308);
    floating("tiny", 5e-324);
    floating("pi", 3.141592653589793);
    floating("minus", -123456.789);
    floating("whole", 1e15);
    floating("whole", 1e23);
    floating("small", 0.00001234);
    floating("zero", 0.0);
    floating("minus zero", -0.0);
    floating("inf", (double)INFINITY);
    floating("nan", (double)NAN);
    floating("float", 0.1f);
    floating("float", 16777216.0f);
    floating("float", 3.4028235e38f);
    floating("float", 1e-45f);
    for (const char *t : {"1.5", "-2.25e2rest", "1e400", "1e-400", "inf", "-infinity", "nan", "+1", ".5", "5.", "e5", "0x10", " 1", "123456789012345678901234567890", "1e", "1e+", "2e+3"}) read(t);
}
