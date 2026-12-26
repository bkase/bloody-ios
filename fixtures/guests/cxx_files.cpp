// Files by streams and by `std::filesystem`: writing and reading back, moving about in them, conversions on
// the way, folders and walks through them, paths and their parts, and what is said when something is not there.
#include <algorithm>
#include <chrono>
#include <codecvt>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <locale>
#include <string>
#include <system_error>
#include <vector>

namespace fs = std::filesystem;

static const char *state(const std::ios &s) {
    static char out[8];
    snprintf(out, sizeof out, "%s%s%s%s", s.good() ? "g" : "", s.bad() ? "b" : "", s.eof() ? "e" : "", (s.rdstate() & std::ios::failbit) ? "f" : "");
    return out;
}
static std::string whole(const char *name) { std::ifstream f(name, std::ios::binary); return std::string(std::istreambuf_iterator<char>(f), {}); }

static void streams() {
    puts("-- streams");
    {
        std::ofstream o("a.txt");
        printf("%d %s\n", o.is_open(), state(o));
        o << "line " << 1 << "\nline " << 2.5 << '\n';
        for (int i = 0; i < 2000; ++i) o << i << ' ';
        o << "\nend";
    }
    std::string all = whole("a.txt");
    printf("%zu '%s'\n", all.size(), all.substr(0, 20).c_str());
    std::ifstream i("a.txt");
    std::string s; int n; double d;
    i >> s >> n >> s >> d; printf("%s %d %g %ld\n", s.c_str(), n, d, (long)i.tellg());
    long sum = 0; while (i >> n) sum += n; printf("%ld %s\n", sum, state(i));
    i.clear(); i >> s; printf("%s %s\n", s.c_str(), state(i));
    i.clear(); i.seekg(5); i >> n; printf("%d %ld\n", n, (long)i.tellg());
    i.seekg(-3, std::ios::end); std::getline(i, s); printf("%s %s\n", s.c_str(), state(i));
    i.clear(); i.seekg(0); char b[8]; i.read(b, 6); i.putback(b[5]).putback(b[4]); i.read(b, 3); printf("%.3s %ld\n", b, (long)i.tellg());
    i.close(); printf("%d %s ", i.is_open(), state(i)); i.close(); printf("%s\n", state(i));
    i.open("nowhere/x"); printf("%d %s\n", i.is_open(), state(i));
    i.clear(); i.open(std::string("a.txt")); std::getline(i, s); printf("%s %s\n", s.c_str(), state(i));
    { std::ofstream o("a.txt", std::ios::app); o << "more"; printf("%ld\n", (long)o.tellp()); }
    { std::ofstream o("a.txt", std::ios::in | std::ios::out); o.seekp(5); o << "X"; }
    all = whole("a.txt"); printf("%zu '%s' '%s'\n", all.size(), all.substr(0, 8).c_str(), all.substr(all.size() - 8).c_str());
    std::fstream both("b.txt", std::ios::in | std::ios::out | std::ios::trunc);
    both << "one two three"; both.seekg(4); both >> s; printf("%s ", s.c_str()); both.seekp(0); both << "ONE"; both.flush(); both.seekg(0); std::getline(both, s); printf("%s %s\n", s.c_str(), state(both));
    both.close();
    std::fstream none("none.txt"); printf("%s %d\n", state(none), fs::exists("none.txt"));
    std::ifstream large("a.txt", std::ios::ate); printf("%ld\n", (long)large.tellg());
    std::ofstream w; w.exceptions(std::ios::failbit); try { w.open("nowhere/y"); puts("no"); } catch (const std::ios::failure &e) { puts(e.what()); }
    std::ofstream one("c.txt"), other = std::move(one); other << "moved"; other.flush(); printf("%d %d %s\n", one.is_open(), other.is_open(), whole("c.txt").c_str());
    std::ofstream third("d.txt"); third << "third"; third.swap(other); third << " here"; other << " too"; third.close(); other.close(); printf("%s, %s\n", whole("c.txt").c_str(), whole("d.txt").c_str());
    std::filebuf fb; char own[64]; fb.pubsetbuf(own, 64); printf("%d ", fb.open("c.txt", std::ios::in) != nullptr); printf("%c%c ", (char)fb.sgetc(), (char)fb.snextc()); printf("%ld %d\n", (long)fb.in_avail(), fb.close() != nullptr);
    std::ofstream nl("e.txt"); nl << std::unitbuf << "now"; printf("%s\n", whole("e.txt").c_str());
    std::ofstream copy("f.txt"); std::ifstream src("e.txt"); copy << src.rdbuf(); copy.close(); printf("%s\n", whole("f.txt").c_str());
}

static void wide() {
    puts("-- converted");
    auto utf8 = std::locale(std::locale::classic(), new std::codecvt_utf8<wchar_t>);
    { std::wofstream o; o.imbue(utf8); o.open("w.txt"); o << L"h\u00e4llo \u20ac \U0001F600\n"; for (int i = 0; i < 3000; ++i) o << L'\u00fc'; }
    std::string bytes = whole("w.txt"); printf("%zu ", bytes.size()); for (int i = 0; i < 16; ++i) printf("%02x", (unsigned char)bytes[i]); puts("");
    std::wifstream i; i.imbue(utf8); i.open("w.txt"); std::wstring s; std::getline(i, s); printf("%zu %x %x\n", s.size(), (unsigned)s[1], (unsigned)s[8]);
    int n = 0; wchar_t c; bool same = true; while (i.get(c)) { ++n; same &= c == L'\u00fc'; } printf("%d %d %s\n", n, same, i.eof() ? "e" : "?");
}

static void parts() {
    puts("-- parts of paths");
    for (auto t : {"", "/", "//", "a", "a/", "/a", "//a//b", "a/b.c", "a/.b", "a/..", "a/b.", ".", "..", "/a/b/", "a//b//c.d.e", "...", "a/b/..//"}) {
        fs::path p(t);
        printf("'%s': root %s|%s rel %s parent %s name %s stem %s ext %s norm %s abs %d parts", t, p.root_directory().c_str(), p.root_path().c_str(), p.relative_path().c_str(), p.parent_path().c_str(), p.filename().c_str(), p.stem().c_str(), p.extension().c_str(), p.lexically_normal().c_str(), p.is_absolute());
        for (auto x : p) printf(" [%s]", x.c_str());
        printf(" back");
        for (auto it = p.end(); it != p.begin();) printf(" %s", (--it)->c_str());
        puts("");
    }
    printf("%s %s %s\n", (fs::path("a") / "b" / "/c" / "d").c_str(), (fs::path("a/") / "b").c_str(), (fs::path("a") += "b").c_str());
    for (auto [a, b] : std::vector<std::pair<const char *, const char *>>{{"/a/d", "/a/b/c"}, {"/a/b/c", "/a/d"}, {"a/b/c", "a"}, {"a/b/c", "a/b/c/x/y"}, {"a/b/c", "a/b/c"}, {"a/b", "c/d"}, {"/a", "a"}, {"a/", "a"}, {"a", "a/"}, {"a", ".."}, {"a/./b", "a/c"}})
        printf("%s from %s: '%s' cmp %d\n", a, b, fs::path(a).lexically_relative(b).c_str(), (fs::path(a).compare(b) > 0) - (fs::path(a).compare(b) < 0));
    fs::path e("x/y.txt"); printf("%s ", e.replace_extension("md").c_str()); printf("%s ", e.replace_extension(".z").c_str()); printf("%s ", e.replace_extension().c_str()); printf("%s ", e.replace_filename("q.r").c_str()); printf("%s\n", e.remove_filename().c_str());
    printf("%d %d\n", fs::hash_value("a//b") == fs::hash_value("a/b"), fs::hash_value("a/b") == fs::hash_value("a/c"));
    std::cout << fs::path("quoted \"x\"") << std::endl;
}

template <class F> static void fails(F f) {
    std::error_code c;
    try { f(); puts("  no error"); } catch (const fs::filesystem_error &e) { printf("  %s (%s, %s) %d\n", e.what(), e.path1().c_str(), e.path2().c_str(), e.code() == e.code().default_error_condition()); }
}

static std::vector<std::string> sorted(auto it) { std::vector<std::string> v; for (auto &e : it) v.push_back(e.path().string() + (e.is_directory() ? "/" : "")); std::sort(v.begin(), v.end()); return v; }

static void disk() {
    puts("-- the disk");
    std::error_code ec;
    printf("%d %d ", fs::create_directory("dir"), fs::create_directory("dir")); printf("%d %d\n", fs::create_directories("dir/x/y/z"), fs::create_directories("dir/x/y/z"));
    { std::ofstream("dir/one.txt") << "12345"; std::ofstream("dir/x/two.txt") << "2"; std::ofstream("dir/x/y/z/three.txt"); }
    printf("%d %d %d %d ", fs::exists("dir"), fs::exists("dir/none"), fs::is_directory("dir"), fs::is_regular_file("dir/one.txt")); printf("%ju %d %d %d\n", (uintmax_t)fs::file_size("dir/one.txt"), fs::is_empty("dir"), fs::is_empty("dir/x/y/z/three.txt"), fs::is_empty("dir/one.txt"));
    for (auto &s : sorted(fs::directory_iterator("dir"))) printf("%s ", s.c_str()); puts("");
    for (auto &s : sorted(fs::recursive_directory_iterator("dir"))) printf("%s ", s.c_str()); puts("");
    int deepest = 0; for (auto it = fs::recursive_directory_iterator("dir"); it != fs::recursive_directory_iterator(); ++it) { deepest = std::max(deepest, it.depth()); if (it->path().filename() == "y") it.disable_recursion_pending(); } printf("%d\n", deepest);
    printf("%d\n", fs::directory_iterator("dir/x/y/z") == fs::directory_iterator());
    fs::directory_entry e("dir/one.txt"); printf("%d %d %ju\n", e.exists(), e.is_regular_file(), (uintmax_t)e.file_size());
    printf("%d ", fs::copy_file("dir/one.txt", "dir/copy.txt")); printf("%d ", fs::copy_file("dir/one.txt", "dir/copy.txt", fs::copy_options::skip_existing)); { std::ofstream("dir/one.txt") << "new"; } printf("%d %s\n", fs::copy_file("dir/one.txt", "dir/copy.txt", fs::copy_options::overwrite_existing), whole("dir/copy.txt").c_str());
    fs::copy("dir", "tree", fs::copy_options::recursive); for (auto &s : sorted(fs::recursive_directory_iterator("tree"))) printf("%s ", s.c_str()); puts("");
    fs::copy("dir", "flat"); for (auto &s : sorted(fs::recursive_directory_iterator("flat"))) printf("%s ", s.c_str()); puts("");
    fs::rename("dir/copy.txt", "dir/named.txt"); printf("%d %d\n", fs::exists("dir/copy.txt"), fs::exists("dir/named.txt"));
    printf("%d %d %ju ", fs::remove("dir/named.txt"), fs::remove("dir/named.txt"), (uintmax_t)fs::remove_all("tree")); printf("%ju\n", (uintmax_t)fs::remove_all("tree"));
    fs::resize_file("dir/one.txt", 2); printf("%s ", whole("dir/one.txt").c_str()); fs::resize_file("dir/one.txt", 4); printf("%zu\n", whole("dir/one.txt").size());
    auto when = fs::file_time_type(std::chrono::seconds(1000000000) + std::chrono::milliseconds(500)); fs::last_write_time("dir/one.txt", when); printf("%d ", fs::last_write_time("dir/one.txt") == when); auto now = fs::last_write_time("dir/x/two.txt"); printf("%d\n", std::chrono::abs(fs::file_time_type::clock::now() - now) < std::chrono::hours(1));
    auto here = fs::current_path(); fs::current_path("dir/x"); printf("%d %s %s\n", fs::exists("two.txt"), fs::relative(".", here).c_str(), fs::absolute("two.txt").lexically_relative(here).c_str()); fs::current_path(here);
    printf("%d %s ", fs::equivalent("dir/x/../one.txt", "dir/one.txt"), fs::canonical("dir/x/..//one.txt").lexically_relative(fs::canonical(".")).c_str()); printf("%s\n", fs::weakly_canonical("dir/x/../no/../nothing").lexically_relative(fs::canonical(".")).c_str());
    auto space = fs::space("."); printf("%d %ju\n", space.capacity >= space.available && space.available > 0, (uintmax_t)fs::hard_link_count("dir/one.txt"));
    printf("%d %d %d\n", (int)fs::status("none").type(), (int)fs::status("dir").type(), (int)fs::symlink_status("dir/one.txt").type());
    fails([] { fs::file_size("none"); }); fails([] { fs::file_size("dir"); }); fails([] { fs::create_directory("none/x"); }); fails([] { fs::create_directory("dir/one.txt"); });
    fails([] { fs::directory_iterator("none"); }); fails([] { fs::recursive_directory_iterator("none"); }); fails([] { fs::copy_file("dir/one.txt", "dir/x/two.txt"); }); fails([] { fs::rename("none", "other"); });
    fails([] { fs::remove("dir"); }); try { fs::canonical("none"); } catch (const fs::filesystem_error &e) { printf("  %d %s %d\n", e.code().value(), e.path1().c_str(), e.path2() == fs::current_path()); } fails([] { fs::current_path("none"); }); fails([] { fs::resize_file("none", 3); }); fails([] { fs::last_write_time("none"); });
    fails([] { fs::copy("none", "x"); }); fails([] { fs::equivalent("none", "other"); }); fails([] { fs::read_symlink("dir/one.txt"); }); fails([] { fs::create_directories("dir/one.txt/x"); }); fails([] { throw fs::filesystem_error("own", "p", "q", std::make_error_code(std::errc::io_error)); });
    fails([] { fs::copy_file("dir/one.txt", "z", fs::copy_options::skip_existing | fs::copy_options::overwrite_existing); }); fails([] { fs::is_empty("none"); }); fails([] { fs::hard_link_count("none"); }); fails([] { fs::permissions("none", fs::perms::all); });
    fs::file_size("none", ec); printf("%s %d; ", ec.message().c_str(), ec == std::errc::no_such_file_or_directory); fs::exists("none", ec); printf("%d; ", ec.value()); fs::directory_iterator gone("none", ec); printf("%s %d\n", ec.message().c_str(), gone == fs::directory_iterator());
    fs::create_directory("dir/x", ec); printf("%d %d\n", ec.value(), fs::remove_all("dir") > 0);
    printf("%d\n", fs::is_directory(fs::temp_directory_path()));
}

static void links() {
    puts("-- links and permissions");
    std::error_code ec;
    fs::create_directories("l/real/sub"); std::ofstream("l/real/file") << "text"; std::ofstream("l/real/sub/deep") << "d";
    fs::create_symlink("real/file", "l/to_file"); fs::create_directory_symlink("real", "l/to_folder"); fs::create_symlink("nowhere", "l/broken"); fs::create_symlink("loop", "l/loop");
    printf("%s %s %s\n", fs::read_symlink("l/to_file").c_str(), fs::read_symlink("l/to_folder").c_str(), fs::read_symlink("l/broken").c_str());
    printf("%d%d %d%d %d%d\n", fs::is_symlink("l/to_file"), fs::is_regular_file("l/to_file"), fs::is_symlink("l/to_folder"), fs::is_directory("l/to_folder"), fs::is_symlink("l/broken"), fs::exists("l/broken"));
    printf("%s %s %ju\n", whole("l/to_file").c_str(), whole("l/to_folder/sub/deep").c_str(), (uintmax_t)fs::file_size("l/to_folder/file")); { std::ofstream("l/to_file", std::ios::app) << " more"; } printf("%s\n", whole("l/real/file").c_str());
    printf("%s %s\n", fs::canonical("l/to_folder/sub/../../to_file").lexically_relative(fs::canonical(".")).c_str(), fs::weakly_canonical("l/to_folder/none").lexically_relative(fs::canonical(".")).c_str());
    fs::exists("l/loop", ec); printf("%d %d\n", ec == std::errc::too_many_symbolic_link_levels, fs::equivalent("l/to_file", "l/real/file"));
    auto follow = fs::directory_options::follow_directory_symlink;
    fails([&] { int n = 0; for (auto &e : fs::recursive_directory_iterator("l", follow)) ++n; }); fs::remove("l/loop");
    std::vector<std::string> plain, through; for (auto &e : fs::recursive_directory_iterator("l")) plain.push_back(e.path().string() + (e.is_symlink() ? "@" : "")); for (auto &e : fs::recursive_directory_iterator("l", follow)) through.push_back(e.path().string());
    std::sort(plain.begin(), plain.end()); std::sort(through.begin(), through.end()); for (auto &s : plain) printf("%s ", s.c_str()); puts(""); for (auto &s : through) printf("%s ", s.c_str()); puts("");
    fs::copy_symlink("l/to_file", "l/again"); printf("%s\n", fs::read_symlink("l/again").c_str()); fs::copy("l/to_file", "l/third", fs::copy_options::copy_symlinks); printf("%d ", fs::is_symlink("l/third")); fs::copy("l/to_file", "l/fourth"); printf("%d %d\n", fs::is_symlink("l/fourth"), fs::exists("l/fourth"));
    fs::remove("l/to_folder"); fs::remove("l/broken"); fs::rename("l/again", "l/real/again"); printf("%d %d %d %s\n", fs::exists("l/real/sub/deep"), fs::is_symlink("l/broken"), fs::exists("l/real/again"), fs::read_symlink("l/real/again").c_str());
    fs::create_hard_link("l/real/file", "l/second"); printf("%ju %ju %d ", (uintmax_t)fs::hard_link_count("l/second"), (uintmax_t)fs::hard_link_count("l/real/file"), fs::equivalent("l/second", "l/real/file")); { std::fstream f("l/second", std::ios::in | std::ios::out); f << "TEXT"; } printf("%s ", whole("l/real/file").c_str()); fs::remove("l/real/file"); printf("%s %ju\n", whole("l/second").c_str(), (uintmax_t)fs::hard_link_count("l/second"));
    auto show = [](const char *p) { printf("%o ", (unsigned)fs::status(p).permissions()); };
    fs::permissions("l/second", fs::perms::owner_all); show("l/second"); fs::permissions("l/second", fs::perms::group_read | fs::perms::others_read, fs::perm_options::add); show("l/second"); fs::permissions("l/second", fs::perms::owner_exec, fs::perm_options::remove); show("l/second"); fs::copy_file("l/second", "l/fifth"); show("l/fifth"); fs::permissions("l/real", fs::perms(0711)); show("l/real"); fs::create_directory("l/like", "l/real"); show("l/like"); puts(""); fs::create_symlink("loop", "l/loop");
    fails([] { fs::create_symlink("x", "l/second"); }); fails([] { fs::create_hard_link("l/none", "l/x"); }); fails([] { fs::copy_symlink("l/second", "l/x"); }); fails([] { fs::create_symlink("x", "none/x"); }); fails([] { fs::status("l/loop"); });
}

int main() {
    setvbuf(stdout, nullptr, _IONBF, 0);
    fs::path home = fs::temp_directory_path() / "cxx_files_guest";
    fs::remove_all(home);
    fs::create_directories(home);
    fs::current_path(home);
    streams(); wide(); parts(); disk(); links();
    fs::current_path("/");
    printf("%d\n", fs::remove_all(home) > 0);
}
