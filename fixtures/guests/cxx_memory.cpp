// Memory in all the ways C++ asks for it, its resources and pools, and those functions behind the
// containers and algorithms that are the library's: primes, hashes, sorting, random numbers.
#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <functional>
#include <map>
#include <memory>
#include <memory_resource>
#include <new>
#include <random>
#include <set>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <valarray>
#include <vector>

static bool aligned(void *p, size_t to) { return (uintptr_t)p % to == 0; }

// Tells what it is asked for, and passes it on.
struct Telling : std::pmr::memory_resource {
    int out = 0;
    size_t bytes = 0;
    bool quiet = false;
    void *do_allocate(size_t n, size_t a) override {
        ++out; bytes += n;
        if (!quiet) printf("  gives %zu, %zu\n", n, a);
        return std::pmr::new_delete_resource()->allocate(n, a);
    }
    void do_deallocate(void *p, size_t n, size_t a) override {
        --out; bytes -= n;
        if (!quiet) printf("  takes %zu, %zu\n", n, a);
        std::pmr::new_delete_resource()->deallocate(p, n, a);
    }
    bool do_is_equal(const memory_resource &o) const noexcept override { return this == &o; }
};

template <class T> static void sorted(const char *what) {
    std::mt19937 any(7);
    for (int n : {0, 1, 2, 3, 5, 31, 1000, 20000}) {
        std::vector<T> v(n);
        for (auto &x : v) x = (T)((long)(any() % 2001) - 1000);
        long sum = 0, after = 0;
        for (auto x : v) sum += (long)x;
        std::sort(v.begin(), v.end());
        for (auto x : v) after += (long)x;
        if (!std::is_sorted(v.begin(), v.end()) || sum != after) printf("%s: %d is wrong\n", what, n);
    }
    printf("%s sorted\n", what);
}

int main() {
    puts("new");
    {
        char *a = new char[100];
        memset(a, 1, 100);
        delete[] a;
        void *none = operator new(size_t(1) << 60, std::nothrow);
        printf("nothrow %d\n", none == nullptr);
        for (size_t to : {16, 32, 64, 256, 4096}) {
            void *p = operator new(100, std::align_val_t(to));
            void *q = operator new[](10, std::align_val_t(to), std::nothrow);
            printf("aligned %d %d\n", aligned(p, to), aligned(q, to));
            operator delete(p, std::align_val_t(to));
            operator delete[](q, std::align_val_t(to), std::nothrow);
        }
        static int asked = 0;
        auto before = std::set_new_handler([] { if (++asked == 3) std::set_new_handler(nullptr); });
        printf("no handler %d\n", before == nullptr);
        try { volatile size_t n = size_t(1) << 60; operator delete(operator new(n)); } catch (const std::bad_alloc &) { printf("asked %d\n", asked); }
        printf("handler gone %d\n", std::get_new_handler() == nullptr);
        char room[64];
        void *p = room + 1;
        size_t left = 63;
        void *q = std::align(16, 32, p, left);
        printf("align %d %d %d\n", q == p, aligned(q, 16), left >= 32);
        size_t few = 8;
        printf("align too much %d\n", std::align(16, 32, p, few) == nullptr);
    }

    puts("resources");
    {
        Telling t;
        printf("equal %d %d %d\n", *std::pmr::new_delete_resource() == *std::pmr::get_default_resource(), t == *std::pmr::new_delete_resource(), t == t);
        try { std::pmr::null_memory_resource()->allocate(1); } catch (const std::bad_alloc &) { puts("none from nothing"); }
        std::pmr::memory_resource *was = std::pmr::set_default_resource(&t);
        { std::pmr::string s("a string that is too long for its own object, and so asks"); std::pmr::vector<int> v{1, 2, 3}; }
        std::pmr::set_default_resource(was);
        printf("default again %d\n", std::pmr::get_default_resource() == was);
        {
            t.quiet = true;
            alignas(16) char buffer[256];
            std::pmr::monotonic_buffer_resource m(buffer, sizeof buffer, &t);
            void *a = m.allocate(100, 8), *b = m.allocate(100, 16);
            printf("from the buffer %d %d, asked %d\n", a >= buffer && a < buffer + 256, b >= buffer && b < buffer + 256, t.out);
            void *c = m.allocate(1000, 64);
            printf("beyond %d, asked %d\n", aligned(c, 64), t.out);
            for (int i = 0; i < 100; i++) memset(m.allocate(200, 8), i, 200);
            printf("grown %d\n", t.out > 1 && t.out < 12);
            m.release();
            printf("released %d %zu\n", t.out, t.bytes);
            printf("again from the buffer %d\n", m.allocate(100, 8) == a);
        }
        for (int kind = 0; kind < 2; kind++) {
            std::pmr::unsynchronized_pool_resource u({}, &t);
            std::pmr::synchronized_pool_resource s({}, &t);
            std::pmr::memory_resource &pool = kind ? (std::pmr::memory_resource &)s : u;
            std::mt19937 any(1);
            std::map<char *, std::pair<size_t, size_t>> live;
            bool good = true;
            for (int i = 0; i < 5000; i++) {
                if (live.size() < 200 && any() % 3) {
                    size_t n = any() % 10 == 0 ? any() % 3000000 : any() % 500 + 1, a = size_t(1) << any() % 7;
                    char *p = (char *)pool.allocate(n, a);
                    good = good && aligned(p, a);
                    if (n) p[0] = p[n - 1] = (char)i;
                    auto next = live.lower_bound(p);
                    if (next != live.end() && p + n > next->first) good = false;
                    if (next != live.begin() && std::prev(next)->first + std::prev(next)->second.first > p) good = false;
                    live[p] = {n, a};
                } else if (!live.empty()) {
                    auto one = std::next(live.begin(), any() % live.size());
                    pool.deallocate(one->first, one->second.first, one->second.second);
                    live.erase(one);
                }
            }
            printf("pool %d, asked %d\n", good, t.out > 0);
            u.release();
            s.release();
            printf("released %d %zu\n", t.out, t.bytes);
        }
    }

    puts("hashes");
    {
        std::hash<std::string> h;
        size_t all = 0;
        for (int n : {0, 1, 3, 4, 7, 8, 15, 16, 17, 31, 32, 33, 63, 64, 65, 128, 129, 1000}) {
            std::string s;
            for (int i = 0; i < n; i++) s += (char)(i * 7 + n);
            printf("%d %zx\n", n, h(s));
            all ^= h(s);
        }
        printf("%zx %zx %zx\n", all, std::hash<std::wstring>()(L"wide"), std::hash<std::string_view>()("view"));
        printf("%zx %zx %zx\n", std::hash<int>()(5), std::hash<double>()(1.5), std::hash<long double>()(0));
        std::unordered_map<std::string, int> m;
        std::vector<size_t> buckets;
        for (int i = 0; i < 5000; i++) {
            m["key " + std::to_string(i)] = i;
            if (buckets.empty() || buckets.back() != m.bucket_count()) buckets.push_back(m.bucket_count());
        }
        for (size_t b : buckets) printf("%zu ", b);
        printf("\n%d %d %zu\n", m["key 77"], m.count("key 5000") == 0, m.size());
        std::unordered_set<int> s;
        for (size_t n : {5ul, 211ul, 212ul, 1000ul, 100003ul, 10000000ul}) { s.rehash(n); printf("%zu ", s.bucket_count()); s = {}; }
        printf("\n");
    }

    puts("sorting");
    sorted<char>("char"); sorted<signed char>("signed char"); sorted<unsigned char>("unsigned char");
    sorted<short>("short"); sorted<unsigned short>("unsigned short"); sorted<int>("int"); sorted<unsigned>("unsigned");
    sorted<long>("long"); sorted<unsigned long>("unsigned long"); sorted<long long>("long long"); sorted<unsigned long long>("unsigned long long");
    sorted<float>("float"); sorted<double>("double"); sorted<wchar_t>("wchar_t");
    {
        std::vector<int> v{5, 3, 9, 1};
        std::sort(v.begin(), v.end(), std::greater<int>());
        printf("%d %d %d %d\n", v[0], v[1], v[2], v[3]);
        std::vector<std::string> words{"pear", "apple", "fig"};
        std::sort(words.begin(), words.end());
        printf("%s %s %s\n", words[0].c_str(), words[1].c_str(), words[2].c_str());
    }

    puts("random");
    {
        std::random_device d;
        std::random_device named("/dev/urandom");
        unsigned x = d(), y = d(), z = named();
        printf("differ %d\n", x != y || y != z);
        std::mt19937 m(42);
        printf("%u %u\n", (unsigned)m(), (unsigned)m());
        std::vector<int> v(10);
        for (int i = 0; i < 10; i++) v[i] = i;
        std::shuffle(v.begin(), v.end(), m);
        int sum = 0;
        for (int i : v) sum += i;
        printf("shuffled %d\n", sum);
    }

    puts("valarray");
    {
        std::valarray<size_t> sizes{2, 3}, steps{6, 2};
        std::valarray<int> v(20);
        for (int i = 0; i < 20; i++) v[i] = i;
        std::valarray<int> part = v[std::gslice(1, sizes, steps)];
        for (int i : part) printf("%d ", i);
        std::valarray<int> twice = std::valarray<int>(v[std::slice(0, 5, 4)]) * 2;
        for (int i : twice) printf("%d ", i);
        printf("%d\n", v.sum());
    }
}
