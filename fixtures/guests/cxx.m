// flags: -x c++ -std=c++20 -fno-exceptions
// What C++ asks of its runtime even where a program brings its own library along: memory with and
// without an alignment, values made once at their first use, and calls through tables of methods.
extern "C" int printf(const char *, ...);
extern "C" int pthread_create(void **, const void *, void *(*)(void *), void *);
extern "C" int pthread_join(void *, void **);
extern "C" int usleep(unsigned);
namespace std { enum class align_val_t : unsigned long {}; struct nothrow_t {}; }
void *operator new(unsigned long, const std::nothrow_t &) noexcept;

struct Shape {
    virtual ~Shape() { printf("a shape goes\n"); }
    virtual double area() const = 0;
};
struct Square : Shape {
    double side;
    Square(double s) : side(s) {}
    ~Square() override { printf("a square of %g goes\n", side); }
    double area() const override { return side * side; }
};
struct alignas(64) Wide { char bytes[100]; Wide() { bytes[0] = 7; } };

static int made = 0;
struct Slow { int n; Slow() { usleep(20000); n = ++made; } };
static int once() { static Slow one; return one.n; }
static void *ask(void *) { return (void *)(long)once(); }

int main() {
    Shape *s = new Square(3);
    printf("%g\n", s->area());
    delete s;
    Square *many = (Square *)operator new[](sizeof(Square) * 2);
    printf("%d\n", many != nullptr);
    operator delete[](many);
    Wide *w = new Wide;
    printf("%d %d\n", (int)((unsigned long)w % 64), w->bytes[0]);
    delete w;
    std::nothrow_t quiet;
    int *n = new (quiet) int(5);
    printf("%d\n", *n);
    delete n;
    void *threads[4], *r;
    for (auto &t : threads) pthread_create(&t, nullptr, ask, nullptr);
    int sum = 0;
    for (auto t : threads) { pthread_join(t, &r); sum += (int)(long)r; }
    printf("%d %d\n", sum, made);
}
