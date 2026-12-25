// Exceptions: the classes of the standard library with their tables and types, how they are held,
// nested and thrown again, what errors of the system are called, and `dynamic_cast` and `typeid` over all
// kinds of families of classes.
#include <any>
#include <cstdio>
#include <cstdlib>
#include <cxxabi.h>
#include <exception>
#include <functional>
#include <future>
#include <memory>
#include <new>
#include <optional>
#include <regex>
#include <stdexcept>
#include <string>
#include <system_error>
#include <typeindex>
#include <typeinfo>
#include <variant>
#include <vector>

struct Loud {
    const char *name;
    Loud(const char *n) : name(n) { printf("  + %s\n", name); }
    ~Loud() { printf("  - %s\n", name); }
};

template <class E> static void thrown(const char *what, E e) {
    try {
        Loud l(what);
        throw e;
    } catch (const std::logic_error &x) { printf("logic_error: %s (%s)\n", x.what(), typeid(x).name());
    } catch (const std::runtime_error &x) { printf("runtime_error: %s (%s)\n", x.what(), typeid(x).name());
    } catch (const std::exception &x) { printf("exception: %s (%s)\n", x.what(), typeid(x).name());
    } catch (...) { printf("something else\n"); }
}

struct Mine : std::runtime_error {
    int code;
    Mine(int c) : std::runtime_error("mine " + std::to_string(c)), code(c) {}
};
struct Copied {
    int copies = 0;
    Copied() = default;
    Copied(const Copied &o) : copies(o.copies + 1) {}
    ~Copied() { printf("  a copy goes\n"); }
};

static void deeper(int n) {
    Loud l(n == 2 ? "two" : n == 1 ? "one" : "zero");
    if (n == 0) throw Mine(7);
    deeper(n - 1);
}

static void nest(int n) {
    if (n == 0) throw std::invalid_argument("the first cause");
    try { nest(n - 1); }
    catch (...) { std::throw_with_nested(std::runtime_error("level " + std::to_string(n))); }
}
static void unfold(const std::exception &e, int depth) {
    printf("%*s%s\n", depth * 2, "", e.what());
    try { std::rethrow_if_nested(e); }
    catch (const std::exception &x) { unfold(x, depth + 1); }
}

static void code(const char *what, const std::error_code &c) {
    printf("%s: %d %s \"%s\" %d\n", what, c.value(), c.category().name(), c.message().c_str(), (bool)c);
}

namespace shapes {
struct Base { virtual ~Base() = default; int b = 1; };
struct Left : virtual Base { int l = 2; };
struct Right : virtual Base { int r = 3; };
struct Other { virtual ~Other() = default; int o = 4; };
struct Bottom : Left, Right, Other { int z = 5; };
struct Twice1 : Base { int x; };
struct Twice2 : Base { int y; };
struct Both : Twice1, Twice2 { };
struct Hidden : private Base, public Other { Base *base() { return this; } };
struct Stranger { virtual ~Stranger() = default; };
}

struct Counted { static int alive; Counted() { ++alive; } Counted(const Counted &) { ++alive; } ~Counted() { --alive; } };
int Counted::alive = 0;

struct AtUnwind { ~AtUnwind() { printf("  uncaught %d\n", std::uncaught_exceptions()); } };

int main() {
    thrown("exception", std::exception());
    thrown("logic_error", std::logic_error("a"));
    thrown("domain_error", std::domain_error("b"));
    thrown("invalid_argument", std::invalid_argument(std::string("a longer text, which has to be kept somewhere")));
    thrown("length_error", std::length_error("d"));
    thrown("out_of_range", std::out_of_range("e"));
    thrown("runtime_error", std::runtime_error("f"));
    thrown("range_error", std::range_error("g"));
    thrown("overflow_error", std::overflow_error("h"));
    thrown("underflow_error", std::underflow_error("i"));
    thrown("bad_alloc", std::bad_alloc());
    thrown("bad_array_new_length", std::bad_array_new_length());
    thrown("bad_cast", std::bad_cast());
    thrown("bad_typeid", std::bad_typeid());
    thrown("bad_exception", std::bad_exception());
    thrown("bad_weak_ptr", std::bad_weak_ptr());
    thrown("system_error", std::system_error(std::make_error_code(std::errc::no_such_file_or_directory), "opening"));
    thrown("system_error", std::system_error(1, std::generic_category()));
    thrown("system_error", std::system_error(22, std::system_category(), std::string("asking")));
    thrown("future_error", std::future_error(std::future_errc::no_state));
    thrown("regex_error", std::regex_error(std::regex_constants::error_paren));
    thrown("int", 5);

    // What the library throws itself, from inside of its functions.
    try { std::vector<int> v(3); v.at(5); } catch (const std::out_of_range &e) { printf("vector: %s\n", e.what()); }
    try { std::vector<int> v; v.reserve(size_t(-1)); } catch (const std::length_error &e) { printf("vector: %s\n", e.what()); }
    try { std::function<void()> f; f(); } catch (const std::bad_function_call &e) { printf("function: %s\n", e.what()); }
    try { std::optional<int> o; o.value(); } catch (const std::bad_optional_access &e) { printf("optional: %s\n", e.what()); }
    try { std::variant<int, float> v = 1; std::get<float>(v); } catch (const std::bad_variant_access &e) { printf("variant: %s\n", e.what()); }
    try { std::any a = 1; std::any_cast<float>(a); } catch (const std::bad_any_cast &e) { printf("any: %s\n", e.what()); }
    try { std::weak_ptr<int> w; std::shared_ptr<int> s(w); } catch (const std::bad_weak_ptr &e) { printf("weak_ptr: %s\n", e.what()); }
    try { volatile size_t n = size_t(-1) / 2; delete[] new char[n]; } catch (const std::bad_alloc &e) { printf("new: %s\n", e.what()); }
    try { volatile long n = -1; delete[] new int[n]; } catch (const std::bad_array_new_length &e) { printf("new[]: %s\n", e.what()); }
    try { std::string().at(0); } catch (const std::exception &e) { printf("string: %s\n", e.what()); }

    // Copies of the standard exceptions share their text.
    {
        std::runtime_error a("shared text");
        std::runtime_error b(a), c("other");
        c = b;
        printf("shared %d %s\n", a.what() == b.what() && c.what() == a.what(), c.what());
    }

    puts("unwinding");
    try { deeper(2); } catch (const Mine &m) { printf("mine %d: %s\n", m.code, m.what()); }
    try { try { deeper(1); } catch (std::exception &e) { printf("passing on %s\n", e.what()); throw; } }
    catch (Mine &m) { printf("again %d\n", m.code); }
    try { AtUnwind a; printf("  uncaught %d\n", std::uncaught_exceptions()); throw 1; } catch (int) { printf("  uncaught %d %d\n", std::uncaught_exceptions(), (int)std::uncaught_exceptions()); }

    puts("by value and by pointer");
    try { throw Copied(); } catch (Copied c) { printf("copies %d\n", c.copies > 0); }
    static Mine kept(3);
    try { throw &kept; } catch (const std::exception *e) { printf("pointer to a base: %s\n", e->what()); }
    try { throw (const Mine *)&kept; } catch (Mine *) { puts("wrong: const lost"); } catch (const Mine *m) { printf("const pointer %d\n", m->code); }
    try { throw nullptr; } catch (int *p) { printf("nullptr %d\n", p == nullptr); }
    try { throw &kept; } catch (void *p) { printf("void * %d\n", p == &kept); }
    try { throw 'c'; } catch (int) { puts("wrong: converted"); } catch (char c) { printf("char %c\n", c); }

    puts("exception_ptr");
    std::exception_ptr held, none;
    try { throw Mine(9); } catch (...) { held = std::current_exception(); }
    printf("%d %d %d\n", (bool)held, held == none, none == nullptr);
    {
        std::exception_ptr second = held;
        for (int i = 0; i < 2; i++) try { std::rethrow_exception(second); } catch (Mine &m) { printf("rethrown %d %d\n", m.code, std::current_exception() == held); m.code++; }
    }
    held = nullptr;
    std::exception_ptr made = std::make_exception_ptr(std::domain_error("made"));
    try { std::rethrow_exception(made); } catch (std::domain_error &e) { printf("%s\n", e.what()); }
    try { throw Counted(); } catch (...) { made = std::current_exception(); }
    printf("alive %d\n", Counted::alive);
    made = {};
    printf("alive %d, current %d\n", Counted::alive, std::current_exception() == nullptr);

    puts("nested");
    try { nest(3); } catch (const std::exception &e) { unfold(e, 0); }
    std::nested_exception empty;
    printf("nothing nested %d\n", empty.nested_ptr() == nullptr);

    puts("inside of a handler");
    try {
        try { throw 1; }
        catch (int) {
            try { throw 2; } catch (int n) { printf("inner %d\n", n); }
            throw;
        }
    } catch (int n) { printf("outer %d\n", n); }

    puts("errors");
    code("generic", std::make_error_code(std::errc::operation_not_permitted));
    code("system", std::error_code(13, std::system_category()));
    printf("none: %d %s\n", std::error_code().value(), std::error_code().category().name());
    code("future", std::make_error_code(std::future_errc::broken_promise));
    code("future", std::make_error_code(std::future_errc::future_already_retrieved));
    code("future", std::make_error_code(std::future_errc::promise_already_satisfied));
    code("iostream", std::make_error_code(std::io_errc::stream));
    std::error_code c(2, std::system_category());
    printf("same condition %d %d, same code %d, default %s\n", c == std::errc::no_such_file_or_directory, c == std::errc::permission_denied, c == std::error_code(2, std::generic_category()), c.default_error_condition().category().name());
    printf("generic is itself %d %d\n", &std::generic_category() == &std::generic_category(), std::generic_category() == std::system_category());
    printf("unknown \"%s\"\n", std::error_condition(98765, std::generic_category()).message().substr(0, 13).c_str());
    for (int i = 1; i <= 17; i++) printf("regex %d: %s\n", i, std::regex_error((std::regex_constants::error_type)i).what());

    puts("dynamic_cast");
    using namespace shapes;
    Bottom z;
    Base *b = &z;
    printf("down %d %d %d\n", dynamic_cast<Bottom *>(b) == &z, dynamic_cast<Left *>(b)->l, dynamic_cast<Right *>(b)->r);
    printf("across %d %d\n", dynamic_cast<Other *>(b)->o, dynamic_cast<Left *>((Other *)&z)->l);
    printf("whole %d\n", dynamic_cast<void *>((Other *)&z) == &z);
    printf("not there %d %d\n", dynamic_cast<Stranger *>(b) == nullptr, dynamic_cast<Both *>(b) == nullptr);
    Both t;
    Other *o = nullptr;
    printf("twice %d %d\n", dynamic_cast<Base *>((Twice1 *)&t) == (Twice1 *)&t, dynamic_cast<Twice2 *>((Base *)(Twice1 *)&t) == (Twice2 *)&t);
    printf("null %d\n", dynamic_cast<Bottom *>(o) == nullptr);
    Hidden h;
    printf("private %d %d\n", dynamic_cast<Hidden *>(h.base()) == nullptr, dynamic_cast<Other *>(h.base()) == nullptr);
    Bottom more[3];
    int found = 0;
    for (auto &one : more) found += dynamic_cast<Right *>((Left *)&one) != nullptr;
    printf("many %d\n", found);
    try { dynamic_cast<Stranger &>(*b); } catch (const std::bad_cast &e) { printf("reference: %s\n", e.what()); }
    try { Base *volatile n = nullptr; printf("%s\n", typeid(*n).name()); } catch (const std::bad_typeid &e) { printf("typeid: %s\n", e.what()); }

    puts("typeid");
    printf("%s %s %s %s %s\n", typeid(*b).name(), typeid(b).name(), typeid(int).name(), typeid(const char *).name(), typeid(void (*)(int)).name());
    printf("%d %d %d\n", typeid(*b) == typeid(Bottom), typeid(*b) == typeid(Base), typeid(std::string) == typeid(std::string));
    printf("order %d\n", std::type_index(typeid(int)) != std::type_index(typeid(long)));
    printf("%d\n", typeid(int).hash_code() == typeid(int).hash_code());

    puts("catching parts of families");
    try { throw Bottom(); } catch (Right &r) { printf("right %d %d\n", r.r, r.b); }
    try { throw Bottom(); } catch (Base &x) { printf("base %d\n", x.b); }
    try { throw Both(); } catch (Base &) { puts("wrong: which one?"); } catch (Twice2 &) { puts("the second"); }
    try { throw Hidden(); } catch (Base &) { puts("wrong: private"); } catch (Other &x) { printf("other %d\n", x.o); }

    // The end of an app that nobody rescues.
    std::set_terminate([] {
        try { std::rethrow_exception(std::current_exception()); } catch (const std::exception &e) { printf("terminate: %s\n", e.what()); }
        fflush(stdout);
        _Exit(3);
    });
    []() noexcept { throw std::logic_error("too far"); }();
}
