// The helpers of the C++ ABI for arrays of objects, which other compilers call where clang writes the loops itself: how
// many are made and in what order, what is ended again if one of them throws, and where the count is kept.
#include <cxxabi.h>

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <new>

struct Thing {
    int n;
    int more;
};
static int made, fail_after = -1;
static void *base;

static void *begin(void *at) {
    if (made == fail_after) throw made;
    auto t = static_cast<Thing *>(at);
    t->n = made++;
    printf(" +%d", t->n);
    return at;
}
static void *copy(void *to, void *from) {
    if (made == fail_after) throw made;
    static_cast<Thing *>(to)->n = static_cast<Thing *>(from)->n * 10;
    made++;
    printf(" =%d", static_cast<Thing *>(to)->n);
    return to;
}
static void *end(void *at) {
    printf(" -%d", static_cast<Thing *>(at)->n);
    return at;
}
static void *get(size_t n) {
    printf(" get %zu", n);
    return base = malloc(n);
}
static void *get_none(size_t) { return nullptr; }
static void put(void *p) {
    printf(" put%s", p == base ? "" : " something else");
    free(p);
}
static void put_sized(void *p, size_t n) {
    printf(" put%s %zu", p == base ? "" : " something else", n);
    free(p);
}

template <class F> static void with(const char *what, F f, int fails = -1) {
    made = 0;
    fail_after = fails;
    printf("%s:", what);
    try { f(); } catch (int i) { printf(" caught %d", i); } catch (const std::exception &e) { printf(" caught %s", e.what()); }
    puts("");
}

int main() {
    using namespace abi;
    using Ctor = void (*)(void *);
    auto b = reinterpret_cast<Ctor>(begin), e = reinterpret_cast<Ctor>(end);
    auto c = reinterpret_cast<void (*)(void *, void *)>(copy);
    const size_t S = sizeof(Thing);
    with("vec_new", [&] { auto p = (Thing *)__cxa_vec_new(3, S, 16, b, e); printf(" count %zu", ((size_t *)p)[-1]); __cxa_vec_delete(p, S, 16, e); });
    with("vec_new without a count", [&] { auto p = (Thing *)__cxa_vec_new(3, S, 0, b, e); printf(" last %d", p[2].n); __cxa_vec_delete(p, S, 0, e); });
    with("vec_new of nothing", [&] { auto p = __cxa_vec_new(0, S, 16, b, e); printf(" %s", p ? "some" : "none"); __cxa_vec_delete(p, S, 16, e); });
    with("vec_new2", [&] { auto p = (char *)__cxa_vec_new2(2, S, 16, b, e, get, put); printf(" %ld on", (long)(p - (char *)base)); __cxa_vec_delete2(p, S, 16, e, put); });
    with("vec_new3", [&] { auto p = __cxa_vec_new3(2, S, 16, b, e, get, put_sized); __cxa_vec_delete3(p, S, 16, e, put_sized); });
    with("vec_new2 without memory", [&] { printf(" %s", __cxa_vec_new2(2, S, 16, b, e, get_none, put) ? "some" : "none"); });
    with("vec_new2 that throws", [&] { __cxa_vec_new2(4, S, 16, b, e, get, put); }, 2);
    with("vec_new3 that throws", [&] { __cxa_vec_new3(4, S, 16, b, e, get, put_sized); }, 3);
    with("vec_new3 that throws at once", [&] { __cxa_vec_new3(4, S, 0, b, e, get, put_sized); }, 0);
    with("too many", [&] { __cxa_vec_new(SIZE_MAX / 4, S, 16, b, e); });
    with("too many with the count", [&] { __cxa_vec_new(SIZE_MAX / 8, S, 16, b, e); });
    Thing some[4] = {}, others[4] = {};
    with("vec_ctor", [&] { __cxa_vec_ctor(some, 4, S, b, e); });
    with("vec_cctor", [&] { __cxa_vec_cctor(others, some, 4, S, c, e); });
    with("vec_cctor that throws", [&] { __cxa_vec_cctor(others, some, 4, S, c, e); }, 2);
    with("vec_ctor that throws", [&] { __cxa_vec_ctor(some, 4, S, b, e); }, 3);
    with("vec_dtor", [&] { __cxa_vec_dtor(others, 4, S, e); });
    with("vec_cleanup", [&] { __cxa_vec_cleanup(others, 3, S, e); });
    with("vec_delete of null", [&] { __cxa_vec_delete(nullptr, S, 16, e); __cxa_vec_delete2(nullptr, S, 16, e, put); });
    with("without functions", [&] { auto p = __cxa_vec_new(3, S, 16, nullptr, nullptr); __cxa_vec_delete(p, S, 16, nullptr); printf(" fine"); });

    // What clang writes itself.
    struct Loud {
        int n = made++;
        Loud() { printf(" +%d", n); if (n == fail_after) throw n; }
        ~Loud() { printf(" -%d", n); }
    };
    with("new[]", [] { delete[] new Loud[3]; });
    with("new[] that throws", [] { delete[] new Loud[3]; }, 1);
    with("an array of arrays", [] { delete[] new Loud[2][2]; });
    volatile long less = -1;
    with("new[] of less than none", [&] { delete[] new Loud[less]; });
}
