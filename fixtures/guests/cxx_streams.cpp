// Streams: numbers and texts through `<<` and `>>` with every flag, the functions that read characters as
// they are, buffers and facets of the app's own, what goes wrong and who hears of it.
#include <climits>
#include <cmath>
#include <cstdio>
#include <iomanip>
#include <iostream>
#include <limits>
#include <locale>
#include <sstream>
#include <streambuf>
#include <string>
#include <utility>

static const char *state(const std::ios &s) {
    static char out[8];
    snprintf(out, sizeof out, "%s%s%s%s", s.good() ? "g" : "", s.bad() ? "b" : "", s.eof() ? "e" : "", (s.rdstate() & std::ios::failbit) ? "f" : "");
    return out;
}

static void writing() {
    puts("-- writing");
    std::ostringstream o;
    o << 1 << ' ' << -2 << " " << 3u << ' ' << -4L << ' ' << 5UL << ' ' << -6LL << ' ' << 7ULL << ' ' << (short)-8 << ' ' << (unsigned short)65535 << '\n';
    o << std::hex << 255 << ' ' << (short)-1 << ' ' << -1 << ' ' << -1L << ' ' << std::showbase << 255 << ' ' << std::uppercase << 0xabcdef << ' ' << 0 << '\n';
    o << std::oct << 8 << ' ' << (short)-1 << ' ' << std::noshowbase << 8 << std::dec << ' ' << std::showpos << 5 << ' ' << -5 << ' ' << 5u << ' ' << 0 << '\n';
    o << std::noshowpos << std::nouppercase << true << ' ' << false << ' ' << std::boolalpha << true << ' ' << false << '\n';
    o << LONG_MIN << ' ' << ULONG_MAX << ' ' << INT_MIN << ' ' << (signed char)'s' << ' ' << (unsigned char)'u' << '\n';
    fputs(o.str().c_str(), stdout);

    std::ostringstream f;
    double all[] = {0.0, 1.0, -1.5, 3.14159265358979, 1e10, 1e-10, 123456789.0, 1e100, 0.1, -0.0, INFINITY, -INFINITY, NAN};
    for (double d : all) f << d << ' ';
    f << '\n' << std::fixed;
    for (double d : all) if (d < 1e50) f << d << ' ';
    f << '\n' << std::scientific << std::setprecision(3);
    for (double d : all) f << d << ' ';
    f << '\n' << std::hexfloat;
    for (double d : all) f << d << ' ';
    f << '\n' << std::defaultfloat << std::setprecision(12) << 0.1f << ' ' << 1.0 / 3 << ' ' << std::showpoint << 2.0 << ' ' << std::noshowpoint << 2.0L << ' ' << std::uppercase << 1e30 << ' ' << INFINITY << '\n';
    f << std::setprecision(0) << 2.5 << ' ' << std::fixed << 2.5 << ' ' << std::setprecision(17) << 0.1 << ' ' << std::setprecision(40) << 1e22 << '\n';
    fputs(f.str().c_str(), stdout);

    std::ostringstream w;
    w << '[' << std::setw(8) << 42 << "][" << std::left << std::setw(8) << 42 << "][" << std::internal << std::setw(8) << -42 << "][" << std::setfill('*') << std::setw(10) << -4.5 << "]\n";
    w << std::right << '[' << std::setw(6) << "ab" << "][" << std::left << std::setw(6) << std::string("cd") << "][" << std::setw(4) << 'x' << "][" << std::setw(2) << "long" << "]\n";
    w << std::internal << std::hex << std::showbase << '[' << std::setw(10) << 255 << "][" << std::setw(10) << std::boolalpha << true << "][" << w.width() << w.fill() << "]\n";
    w << std::setbase(8) << 64 << std::setbase(16) << 64 << std::setbase(10) << 64 << std::setiosflags(std::ios::showpos) << 1 << std::resetiosflags(std::ios::showpos) << 1 << '\n';
    w << (const void *)0x1234 << ' ' << std::quoted("a \"b\" \\c") << ' ' << std::quoted(std::string("it"), '\'') << '\n';
    w.write("raw\0raw", 7).put('.').put('\n');
    printf("%zu ", w.str().size());
    fwrite(w.str().data(), 1, w.str().size(), stdout);
}

template <class T> static void number(const char *text, std::ios::fmtflags base = std::ios::dec) {
    std::istringstream i(text);
    i.setf(base, std::ios::basefield);
    T v = 7;
    i >> v;
    std::string rest;
    const char *s = state(i);
    std::string was = s;
    i.clear();
    i >> rest;
    printf("  '%s' -> %.17g %s '%s'\n", text, (double)v, was.c_str(), rest.c_str());
}

static void reading() {
    puts("-- reading");
    for (auto t : {"12", " -12 x", "+5", "99999999999", "-99999999999", "abc", "", "0x1f", "010", "1,000", "-", "12abc"}) number<int>(t);
    for (auto t : {"40000", "-40000", "32767"}) number<short>(t);
    for (auto t : {"70000", "-1", "65535"}) number<unsigned short>(t);
    for (auto t : {"4294967296", "-1", "4294967295"}) number<unsigned>(t);
    for (auto t : {"9223372036854775808", "-9223372036854775808", "-9223372036854775809"}) number<long>(t);
    for (auto t : {"18446744073709551616", "-1", "18446744073709551615"}) number<unsigned long>(t);
    for (auto t : {"ff", "0xFF", "xyz", "0x", "-10"}) number<int>(t, std::ios::hex);
    for (auto t : {"77", "08", "0x10"}) number<int>(t, std::ios::oct);
    for (auto t : {"0x1f", "010", "10", "0"}) number<int>(t, std::ios::fmtflags(0));
    for (auto t : {"1.5", ".5", "5.", "1e5", "1e", "-1.25e-3z", "1e400", "1e-400", "nan", "inf", "0x1p4", "1.2.3", "+-1", "e5"}) number<double>(t);
    for (auto t : {"1e39", "3.14", "1e-50"}) number<float>(t);
    for (auto t : {"0", "1", "2", "true"}) number<bool>(t);
    std::istringstream b("true false tru falsetto 1");
    b >> std::boolalpha;
    for (int n = 0; n < 5; ++n) { bool v = true; b >> v; printf("%d %s;", v, state(b)); if (!b) { b.clear(); std::string s; b >> s; printf(" '%s'", s.c_str()); } }
    puts("");
    std::istringstream p("0x1234 1234"); void *a = nullptr, *c = nullptr; p >> a >> c; printf("%p %p %s\n", a, c, state(p));

    std::istringstream words("  one two\tthree\n four");
    std::string s; int n = 0;
    while (words >> s) printf("%d'%s' ", ++n, s.c_str());
    printf("%s\n", state(words));
    std::istringstream chars("a b  c"); char ch; while (chars >> ch) putchar(ch); puts("");
    std::istringstream raw("a b"); raw >> std::noskipws; while (raw >> ch) printf("%c|", ch); puts("");
    char small[4]; std::istringstream fit("abcdefg h"); fit >> std::setw(4) >> small; printf("%s ", small); fit >> s; printf("%s\n", s.c_str());
    std::istringstream q("\"a \\\"b\\\"\" rest"); q >> std::quoted(s); printf("%s\n", s.c_str());
    std::istringstream w1("   x"); w1 >> std::ws; printf("%c\n", (char)w1.peek());
}

static void characters() {
    puts("-- characters");
    std::istringstream i("line one\nline two\n\nlast");
    std::string s;
    while (std::getline(i, s)) printf("'%s' %s; ", s.c_str(), state(i));
    printf("%s\n", state(i));
    i.clear(); i.seekg(0);
    char b[16];
    i.getline(b, 5); printf("'%s' %ld %s\n", b, (long)i.gcount(), state(i));
    i.clear(); i.getline(b, 16); printf("'%s' %ld %s\n", b, (long)i.gcount(), state(i));
    i.get(b, 16); printf("'%s' %ld %s next %d\n", b, (long)i.gcount(), state(i), i.peek());
    i.get(b, 16); printf("'%s' %ld %s\n", b, (long)i.gcount(), state(i));
    i.clear(); i.ignore(2); printf("%c %ld\n", (char)i.get(), (long)i.gcount());
    i.unget(); printf("%c ", (char)i.get()); i.putback('l'); printf("%s ", state(i)); i.clear(); printf("%ld\n", (long)i.tellg());
    i.read(b, 2); printf("%.2s %ld %s\n", b, (long)i.gcount(), state(i));
    printf("%ld ", (long)i.readsome(b, 16)); printf("%ld\n", (long)i.gcount());
    i.read(b, 5); printf("%ld %s ", (long)i.gcount(), state(i)); printf("%ld\n", (long)i.tellg());
    i.clear(); i.seekg(-4, std::ios::end); i >> s; printf("%s %s\n", s.c_str(), state(i));
    i.clear(); i.seekg(100); printf("%s\n", state(i));
    i.clear(); i.seekg(0); i.ignore(100, '\n'); std::getline(i, s, 'w'); printf("'%s' %ld\n", s.c_str(), (long)i.gcount());
    i.ignore(std::numeric_limits<std::streamsize>::max(), 'z'); printf("%ld %s\n", (long)i.gcount(), state(i));
    std::istringstream from("abc:def"); std::ostringstream to; from.get(*to.rdbuf(), ':'); printf("%s %ld %c\n", to.str().c_str(), (long)from.gcount(), (char)from.peek());
    to << from.rdbuf(); printf("%s %s %s\n", to.str().c_str(), state(from), state(to));
    to << from.rdbuf(); printf("%s\n", state(to));
    std::istringstream again("rest of it"); std::stringbuf sb; again >> &sb; printf("%s %s\n", sb.str().c_str(), state(again));
}

static void both() {
    puts("-- both ways");
    std::stringstream s;
    s << "a " << 1 << " b " << 2.5;
    std::string x, y; int n; double d;
    s >> x >> n >> y >> d;
    printf("%s %d %s %g %s\n", x.c_str(), n, y.c_str(), d, state(s));
    s.clear(); s.str("new"); s << "N"; printf("%s\n", s.str().c_str());
    s.seekp(0, std::ios::end); s << " end"; printf("%s %ld\n", s.str().c_str(), (long)s.tellp());
    std::ostringstream app("start ", std::ios::ate); app << "more"; printf("%s\n", app.str().c_str());
    std::ostringstream over("start "); over << "M"; printf("%s\n", over.str().c_str());
    std::stringstream m = std::move(s); std::getline(m, x); printf("%s\n", x.c_str());
    std::stringstream t("other"); t.swap(m); std::getline(m, x); printf("%s '%s'\n", x.c_str(), t.str().c_str());
    std::string large(5000, 'q'); std::stringstream big; for (int i = 0; i < 20; ++i) big << large << i; printf("%zu\n", big.str().size());
    big = std::stringstream("small"); big >> x; printf("%s\n", x.c_str());
    std::ostringstream os; os = std::ostringstream("abc"); printf("%s\n", os.str().c_str());
    std::istringstream is; is = std::istringstream("abc def"); is >> x; printf("%s\n", x.c_str());
}

// A buffer of the app's own: shouts, and gives out numbers.
struct Loud : std::streambuf {
    std::string all; int syncs = 0; bool angry = false;
    int_type overflow(int_type c) override { if (angry) throw 42; if (c != traits_type::eof()) all += (char)toupper(c); return c == traits_type::eof() ? 0 : c; }
    int sync() override { ++syncs; return 0; }
    char one = '0';
    int_type underflow() override { if (angry) throw 43; if (one > '5') return traits_type::eof(); static char b[1]; b[0] = one++; setg(b, b, b + 1); return b[0]; }
};
struct Letters : std::numpunct<char> {
    char do_decimal_point() const override { return ','; }
    char do_thousands_sep() const override { return '.'; }
    std::string do_grouping() const override { return "\3"; }
    std::string do_truename() const override { return "ja"; }
    std::string do_falsename() const override { return "nein"; }
};
struct Mark : std::num_put<char> {
    iter_type do_put(iter_type o, std::ios_base &b, char fill, long v) const override { *o++ = '<'; o = std::num_put<char>::do_put(o, b, fill, v); *o++ = '>'; return o; }
};
struct Commas : std::ctype<char> {
    static const mask *table() { static mask t[table_size]; for (size_t i = 0; i < table_size; ++i) t[i] = classic_table()[i]; t[','] |= space; t[' '] &= ~space; return t; }
    Commas() : ctype(table()) {}
};

static int events;
static void heard(std::ios_base::event e, std::ios_base &b, int n) { printf("(%s %d %ld)", e == std::ios::erase_event ? "erase" : e == std::ios::imbue_event ? "imbue" : "copy", n, b.iword(events)); }

static void own() {
    puts("-- the app's own parts");
    Loud loud;
    {
        std::ostream o(&loud);
        o << "text " << 12 << ' ' << 1.5 << std::endl << std::flush;
        printf("%s%d %s\n", loud.all.c_str(), loud.syncs, state(o));
        std::istream i(&loud); int n = 0; i >> n; printf("%d %s\n", n, state(i));
        o << std::unitbuf << 1 << "a" << std::nounitbuf << 2; printf("%d\n", loud.syncs);
        loud.angry = true;
        o << 5; printf("%s ", state(o)); o.clear();
        o << "text"; printf("%s ", state(o)); o.clear();
        o.exceptions(std::ios::badbit);
        try { o << 5; puts("no"); } catch (int e) { printf("threw %d %s\n", e, state(o)); }
        o.exceptions(std::ios::goodbit); o.clear(); o.exceptions(std::ios::badbit);
        try { o.put('x'); puts("no"); } catch (int e) { printf("threw %d %s\n", e, state(o)); }
        std::istream j(&loud); j.exceptions(std::ios::badbit | std::ios::failbit); char c; loud.one = '0';
        try { j >> n; puts("no"); } catch (int e) { printf("threw %d %s\n", e, state(j)); }
        (void)c;
    }
    std::istringstream bad("x"); bad.exceptions(std::ios::failbit);
    int n; try { bad >> n; puts("no"); } catch (const std::ios::failure &e) { printf("%s %s %d\n", e.what(), state(bad), e.code() == std::io_errc::stream); }
    std::ostringstream o;
    o.imbue(std::locale(o.getloc(), new Letters));
    o << 1234567 << ' ' << 1234567.25 << ' ' << 12 << ' ' << std::boolalpha << true << false << ' ' << std::fixed << 1000000.5 << ' ' << std::hex << 0xabcdef0 << '\n';
    fputs(o.str().c_str(), stdout);
    std::istringstream i("1.234.567 12.34 1.234,5 ja nein 1234"); i.imbue(o.getloc());
    int a = 0, b = 0, d = 0; double c = 0; bool y = false, z = true;
    i >> a; printf("%d %s ", a, state(i)); i >> b; printf("%d %s ", b, state(i)); i.clear(); i >> c; printf("%g %s ", c, state(i)); i >> std::boolalpha >> y >> z >> d; printf("%d %d %d %s\n", y, z, d, state(i));
    std::ostringstream m; m.imbue(std::locale(std::locale::classic(), new Mark)); m << 5 << ' ' << 6L << ' ' << 7u << std::setw(5) << 8 << '\n'; fputs(m.str().c_str(), stdout);
    std::istringstream l("a b,c d,,e"); l.imbue(std::locale(std::locale::classic(), new Commas)); std::string s; while (l >> s) printf("[%s]", s.c_str()); puts("");

    events = std::ios_base::xalloc();
    {
        std::ostringstream e; e.iword(events) = 9; printf("%d", e.pword(events) == nullptr); e.pword(events) = &e; e.register_callback(heard, 1); e.register_callback(heard, 2);
        e.imbue(std::locale::classic());
        std::ostringstream g; g << std::hex << std::setfill('#'); g.iword(events) = 8; e.copyfmt(g); e << std::setw(5) << 255; printf("%s %ld\n", e.str().c_str(), e.iword(events));
        g.register_callback(heard, 3); e.copyfmt(g); puts("");
    }
    puts("");
    std::istringstream t1("5"); std::ostringstream t2; t1.tie(&t2); printf("%d ", t1.tie() == &t2); t1 >> n; printf("%d\n", n);
    std::ostringstream r; std::streambuf *old = std::cout.rdbuf(r.rdbuf()); std::cout << "caught"; std::cout.rdbuf(old); printf("%s\n", r.str().c_str());
}

static void wide() {
    puts("-- wide");
    std::wostringstream o; o << L"wide " << 42 << L' ' << 1.5 << ' ' << "narrow" << std::setw(5) << true << std::setfill(L'*') << std::setw(4) << 7;
    std::wstring s = o.str(); printf("%zu %ls\n", s.size(), s.c_str());
    std::wistringstream i(L"  12 x 2.5 word"); int n; wchar_t c; double d; std::wstring w; i >> n >> c >> d >> w; printf("%d %lc %g %ls %d\n", n, c, d, w.c_str(), i.eof());
    std::wistringstream l(L"a\nb"); std::getline(l, w); printf("%ls\n", w.c_str());
}

static void standard() {
    puts("-- standard streams");
    fflush(stdout);
    std::cout << "out " << 1 << std::endl;
    std::wcout.clear(); 
    std::cout << std::hex << 255 << std::dec << ' ' << std::setw(4) << 5 << std::endl;
    std::clog << "";
    std::cerr << "";
    printf("%d %d %d\n", std::cin.tie() == &std::cout, std::cerr.tie() == &std::cout, (std::cerr.flags() & std::ios::unitbuf) != 0);
    std::string s; std::getline(std::cin, s); printf("'%s' %s\n", s.c_str(), state(std::cin));
    printf("%d\n", std::ios::sync_with_stdio(false));
}

int main() {
    setvbuf(stdout, nullptr, _IONBF, 0);
    writing(); reading(); characters(); both(); own(); wide(); standard();
}
