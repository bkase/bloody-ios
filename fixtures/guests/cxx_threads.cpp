// Threads and everything that waits for them: mutexes of all kinds, conditions, futures, `call_once`,
// thread-locals with destructors, atomics one can wait for, shared pointers across threads, and clocks.
#include <atomic>
#include <barrier>
#include <chrono>
#include <condition_variable>
#include <cstdio>
#include <functional>
#include <future>
#include <latch>
#include <memory>
#include <mutex>
#include <numeric>
#include <semaphore>
#include <shared_mutex>
#include <stop_token>
#include <string>
#include <thread>
#include <vector>
using namespace std::chrono_literals;

static std::mutex printing;
template <class... A> static void say(const char *f, A... a) {
    std::lock_guard<std::mutex> l(printing);
    printf(f, a...);
}

struct Leaves {
    int n;
    ~Leaves() { say("thread-local %d goes\n", n); }
};
static thread_local Leaves leaves{0};

struct Node : std::enable_shared_from_this<Node> {
    int id;
    Node(int i) : id(i) {}
    ~Node() { say("node %d goes\n", id); }
    std::shared_ptr<Node> self() { return shared_from_this(); }
};

static std::string slowly(int n) {
    std::this_thread::sleep_for(20ms * n);
    if (n == 3) throw std::runtime_error("three is too many");
    return "after " + std::to_string(n);
}

int main() {
    puts("many threads");
    {
        std::vector<std::thread> all;
        std::mutex m;
        long sum = 0;
        std::atomic<long> quick{0};
        for (int i = 0; i < 64; i++) all.emplace_back([&, i] {
            for (int j = 0; j < 100; j++) {
                { std::lock_guard<std::mutex> l(m); sum += i; }
                quick += j;
                if (j % 10 == 0) std::this_thread::yield();
            }
        });
        for (auto &t : all) t.join();
        printf("%ld %ld\n", sum, quick.load());
        printf("joinable %d, more than one processor %d\n", all[0].joinable(), std::thread::hardware_concurrency() >= 1);
    }
    try { std::thread t; t.join(); } catch (const std::system_error &e) { printf("join: %d\n", e.code() == std::errc::invalid_argument || e.code() == std::errc::no_such_process); }
    {
        std::thread a([] {}), b;
        auto id = a.get_id();
        b = std::move(a);
        printf("moved %d %d\n", b.get_id() == id, a.joinable());
        b.join();
        std::thread([] { say("detached\n"); }).detach();
        std::this_thread::sleep_for(10ms);
    }

    puts("thread-locals");
    std::thread([] { leaves.n = 1; }).join();
    std::thread([] { leaves.n = 2; }).join();

    puts("queue");
    {
        std::mutex m;
        std::condition_variable filled;
        std::vector<int> queue;
        bool done = false;
        std::thread reader([&] {
            int total = 0;
            std::unique_lock<std::mutex> l(m);
            while (true) {
                filled.wait(l, [&] { return !queue.empty() || done; });
                if (queue.empty()) break;
                total += queue.back();
                queue.pop_back();
            }
            say("total %d\n", total);
        });
        for (int i = 1; i <= 100; i++) {
            { std::lock_guard<std::mutex> l(m); queue.push_back(i); }
            filled.notify_one();
        }
        { std::lock_guard<std::mutex> l(m); done = true; }
        filled.notify_all();
        reader.join();
        std::unique_lock<std::mutex> l(m);
        auto before = std::chrono::steady_clock::now();
        auto how = filled.wait_for(l, 50ms);
        printf("timeout %d, long enough %d\n", how == std::cv_status::timeout, std::chrono::steady_clock::now() - before >= 50ms);
        printf("until %d\n", filled.wait_until(l, std::chrono::system_clock::now() + 5ms) == std::cv_status::timeout);
        std::condition_variable_any any;
        printf("any %d\n", any.wait_for(l, 5ms) == std::cv_status::timeout);
    }

    puts("mutexes");
    {
        std::mutex m;
        m.lock();
        std::thread([&] { say("try %d\n", m.try_lock()); }).join();
        m.unlock();
        printf("try %d\n", m.try_lock());
        m.unlock();
        std::recursive_mutex r;
        r.lock(); r.lock();
        printf("recursive %d\n", r.try_lock());
        std::thread([&] { say("other %d\n", r.try_lock()); }).join();
        r.unlock(); r.unlock(); r.unlock();
        std::thread([&] { bool b = r.try_lock(); say("other %d\n", b); if (b) r.unlock(); }).join();
        std::timed_mutex t;
        t.lock();
        std::thread([&] { say("timed %d\n", t.try_lock_for(10ms)); }).join();
        std::thread later([&] { bool b = t.try_lock_for(5s); say("timed later %d\n", b); if (b) t.unlock(); });
        std::this_thread::sleep_for(20ms);
        t.unlock();
        later.join();
        std::recursive_timed_mutex rt;
        rt.lock();
        printf("recursive timed %d\n", rt.try_lock_for(1ms));
        std::thread([&] { say("other %d\n", rt.try_lock_until(std::chrono::steady_clock::now() + 5ms)); }).join();
        rt.unlock(); rt.unlock();
        std::unique_lock<std::mutex> none;
        try { none.lock(); } catch (const std::system_error &e) { printf("no mutex: %s\n", std::string(e.what()).substr(0, 41).c_str()); }
        std::unique_lock<std::mutex> twice(m);
        try { twice.lock(); } catch (const std::system_error &e) { printf("twice: %s\n", std::string(e.what()).substr(0, 25).c_str()); }
    }
    {
        std::shared_mutex s;
        int readers = 0, most = 0;
        std::mutex m;
        std::vector<std::thread> all;
        for (int i = 0; i < 5; i++) all.emplace_back([&] {
            std::shared_lock<std::shared_mutex> l(s);
            { std::lock_guard<std::mutex> g(m); most = std::max(most, ++readers); }
            std::this_thread::sleep_for(20ms);
            std::lock_guard<std::mutex> g(m);
            --readers;
        });
        std::this_thread::sleep_for(5ms);
        printf("while they read %d\n", s.try_lock());
        s.lock();
        printf("readers together %d, now %d\n", most, readers);
        s.unlock();
        for (auto &t : all) t.join();
        std::shared_timed_mutex st;
        st.lock();
        std::thread([&] { say("shared timed %d\n", st.try_lock_shared_for(5ms)); }).join();
        st.unlock();
        printf("shared timed %d\n", st.try_lock_shared_for(5ms));
        printf("shared timed %d\n", st.try_lock_for(5ms));
        st.unlock_shared();
    }

    puts("once");
    {
        std::once_flag flag;
        int runs = 0;
        std::vector<std::thread> all;
        for (int i = 0; i < 8; i++) all.emplace_back([&] { std::call_once(flag, [&] { std::this_thread::sleep_for(5ms); runs++; }); });
        for (auto &t : all) t.join();
        printf("ran %d\n", runs);
        std::once_flag again;
        for (int i = 0; i < 3; i++) {
            try { std::call_once(again, [&] { printf("try %d\n", i); if (i < 1) throw i; }); } catch (int n) { printf("failed %d\n", n); }
        }
    }

    puts("futures");
    {
        std::promise<int> p;
        auto f = p.get_future();
        std::thread t([&] { std::this_thread::sleep_for(10ms); p.set_value(42); });
        printf("not yet %d\n", f.wait_for(1ms) == std::future_status::timeout);
        printf("%d, still valid %d\n", f.get(), f.valid());
        t.join();
        try { p.set_value(1); } catch (const std::future_error &e) { printf("%s\n", e.what()); }
        try { p.get_future(); } catch (const std::future_error &e) { printf("%s\n", e.what()); }
        std::future<int> left;
        { std::promise<int> gone; left = gone.get_future(); }
        try { left.get(); } catch (const std::future_error &e) { printf("%s\n", e.what()); }
        std::promise<void> v;
        auto vf = v.get_future();
        v.set_value();
        vf.get();
        std::promise<int &> r;
        int target = 5;
        auto rf = r.get_future();
        r.set_value(target);
        rf.get() = 6;
        printf("reference %d\n", target);
        std::promise<std::string> failing;
        auto ff = failing.get_future();
        failing.set_exception(std::make_exception_ptr(std::logic_error("given on")));
        try { ff.get(); } catch (const std::logic_error &e) { printf("%s\n", e.what()); }
        std::vector<std::future<std::string>> all;
        for (int i = 0; i < 5; i++) all.push_back(std::async(std::launch::async, slowly, i));
        for (auto &one : all) try { printf("%s\n", one.get().c_str()); } catch (const std::exception &e) { printf("%s\n", e.what()); }
        auto lazy = std::async(std::launch::deferred, slowly, 1);
        printf("deferred %d %s\n", lazy.wait_for(0ms) == std::future_status::deferred, lazy.get().c_str());
        std::packaged_task<int(int, int)> task(std::plus<int>{});
        std::shared_future<int> shared = task.get_future();
        std::thread(std::ref(task), 2, 3).join();
        std::shared_future<int> copy = shared;
        printf("shared %d %d\n", shared.get(), copy.get());
        std::promise<void> start;
        std::shared_future<void> ready(start.get_future());
        std::shared_future<void> second = ready;
        std::thread w([second] { second.wait(); say("off we go\n"); });
        start.set_value();
        w.join();
        ready.get();
        std::promise<int> late;
        auto lf = late.get_future();
        std::thread([&] { late.set_value_at_thread_exit(9); say("not ready %d\n", lf.wait_for(0ms) != std::future_status::ready); }).join();
        printf("at the end %d\n", lf.get());
        std::condition_variable cv;
        std::mutex m;
        bool ended = false;
        std::unique_lock<std::mutex> l(m);
        std::thread([&] { std::unique_lock<std::mutex> i(m); ended = true; std::notify_all_at_thread_exit(cv, std::move(i)); }).detach();
        cv.wait(l, [&] { return ended; });
        puts("notified at the end");
    }

    puts("shared pointers");
    {
        auto n = std::make_shared<Node>(1);
        std::weak_ptr<Node> w = n;
        printf("count %ld %ld\n", n.use_count(), n->self().use_count());
        {
            std::vector<std::thread> all;
            for (int i = 0; i < 20; i++) all.emplace_back([n] { for (int j = 0; j < 50; j++) { auto c = n->self(); std::weak_ptr<Node> x = c; auto d = x.lock(); } });
            for (auto &t : all) t.join();
        }
        printf("count %ld\n", w.use_count());
        n.reset();
        printf("expired %d %d\n", w.expired(), w.lock() == nullptr);
        std::shared_ptr<int> with(new int(4), [](int *p) { printf("deleter %d\n", *p); delete p; });
        std::shared_ptr<void> as = with;
        with.reset();
        as.reset();
        std::unique_ptr<Node> u(new Node(2));
        std::shared_ptr<Node> from = std::move(u);
        std::shared_ptr<int> part(from, &from->id);
        from.reset();
        printf("part %d\n", *part);
        part.reset();
        std::shared_ptr<int> a = std::make_shared<int>(1), b;
        std::atomic_store(&b, a);
        auto old = std::atomic_exchange(&b, std::make_shared<int>(2));
        printf("atomic %d %d %d\n", *old, *std::atomic_load(&b), std::atomic_compare_exchange_strong(&b, &a, a));
    }

    puts("atomics");
    {
        std::atomic<int> state{0};
        std::thread t([&] { state.wait(0); say("saw %d\n", state.load()); state = 2; state.notify_all(); });
        std::this_thread::sleep_for(5ms);
        state = 1;
        state.notify_one();
        state.wait(1);
        t.join();
        printf("state %d\n", state.load());
        std::counting_semaphore<4> permits(2);
        permits.acquire(); permits.acquire();
        printf("permit %d\n", permits.try_acquire());
        printf("permit %d\n", permits.try_acquire_for(5ms));
        std::thread r([&] { std::this_thread::sleep_for(5ms); permits.release(); });
        permits.acquire();
        r.join();
        std::latch l(3);
        std::vector<std::thread> all;
        for (int i = 0; i < 3; i++) all.emplace_back([&] { l.count_down(); });
        l.wait();
        for (auto &x : all) x.join();
        int rounds = 0;
        std::barrier b(4, [&]() noexcept { rounds++; });
        std::vector<std::thread> more;
        for (int i = 0; i < 4; i++) more.emplace_back([&] { for (int j = 0; j < 10; j++) b.arrive_and_wait(); });
        for (auto &x : more) x.join();
        printf("rounds %d\n", rounds);
    }

    puts("clocks");
    {
        auto a = std::chrono::steady_clock::now();
        auto s = std::chrono::system_clock::now();
        std::this_thread::sleep_for(100ms);
        std::this_thread::sleep_until(std::chrono::steady_clock::now() + 10ms);
        auto d = std::chrono::steady_clock::now() - a;
        printf("slept %d %d\n", d >= 110ms, d < 5s);
        printf("system %d\n", std::chrono::system_clock::now() - s >= 100ms);
        time_t t = std::chrono::system_clock::to_time_t(s);
        printf("time_t %d\n", std::chrono::system_clock::from_time_t(t) <= s);
        printf("after 2020 %d\n", t > 1577836800);
        printf("high resolution %d\n", std::chrono::high_resolution_clock::now().time_since_epoch().count() > 0);
    }
    puts("end");
}
