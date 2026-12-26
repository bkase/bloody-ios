// The network within an app: sockets that listen and join, datagrams, paths, `kqueue`, `poll`,
// `select`, and names. The numbers of what goes wrong are those of Apple's <errno.h>.
typedef unsigned long size_t; typedef unsigned char u8; typedef unsigned short u16;
extern int printf(const char *, ...); extern int *__error(void); extern size_t strlen(const char *); extern int strcmp(const char *, const char *); extern char *strcpy(char *, const char *); extern void *memset(void *, int, size_t);
extern int socket(int, int, int), bind(int, const void *, unsigned), listen(int, int), accept(int, void *, unsigned *), connect(int, const void *, unsigned), shutdown(int, int), socketpair(int, int, int, int *);
extern long send(int, const void *, size_t, int), recv(int, void *, size_t, int), sendto(int, const void *, size_t, int, const void *, unsigned), recvfrom(int, void *, size_t, int, void *, unsigned *), sendmsg(int, const void *, int), recvmsg(int, void *, int);
extern int getsockname(int, void *, unsigned *), getpeername(int, void *, unsigned *), setsockopt(int, int, int, const void *, unsigned), getsockopt(int, int, int, void *, unsigned *);
extern int fcntl(int, int, ...), ioctl(int, unsigned long, ...), pipe(int *), close(int), chdir(const char *), usleep(unsigned); extern long read(int, void *, size_t), write(int, const void *, size_t); extern char *getenv(const char *);
extern int kqueue(void), kevent(int, const void *, int, void *, int, const void *), poll(void *, unsigned, int), select(int, void *, void *, void *, void *);
extern int getaddrinfo(const char *, const char *, const void *, void **), getnameinfo(const void *, unsigned, char *, unsigned, char *, unsigned, int), getifaddrs(void **); extern void freeaddrinfo(void *), freeifaddrs(void *); extern unsigned if_nametoindex(const char *); extern const char *inet_ntop(int, const void *, char *, unsigned);
extern int pthread_create(void **, const void *, void *(*)(void *), void *), pthread_join(void *, void **); extern unsigned long long clock_gettime_nsec_np(int);
struct in4 { u8 len, family; u16 port; u8 ip[4]; char zero[8]; }; struct in6 { u8 len, family; u16 port; unsigned flow; u8 ip[16]; unsigned scope; }; struct un { u8 len, family; char path[104]; };
struct event { unsigned long id; short filter; u16 flags; unsigned notes; long data; void *about; }; struct file { int fd; short wants, has; }; struct piece { void *at; size_t n; };
struct message { void *name; unsigned name_length; struct piece *pieces; int count; void *control; unsigned control_length; int flags; };
struct found { int flags, family, sort, protocol; unsigned length; char *name; void *address; struct found *next; }; struct face { struct face *next; char *name; unsigned flags; u8 *address, *mask, *other; void *data; };
struct time { long s, more; };
#define ERR (*__error())
static u16 net(u16 p) { return p << 8 | p >> 8; }
static struct in4 at4(int a, int d, u16 port) { struct in4 x = {16, 2, net(port), {a, 0, 0, d}}; return x; }
static char room[300000]; static struct event out[8];
static struct event ev(unsigned long id, int filter, int flags, unsigned notes, long data) { struct event e = {id, filter, flags, notes, data, (void *)(id * 100)}; return e; }
static void tell(const char *what, int n) { printf("%s: %d", what, n); for (int i = 0; i < n; i++) printf(" [%d%s %x %u %ld %ld]", out[i].id < 9 ? (int)out[i].id : 0, out[i].filter == -1 ? "r" : out[i].filter == -2 ? "w" : out[i].filter == -7 ? "t" : "u", out[i].flags, out[i].notes, out[i].data, (long)out[i].about - (long)out[i].id * 100); printf("\n"); }

static int door; static u16 door_port;
static void *serve(void *_) { struct in4 who; unsigned n = 16; int c = accept(door, &who, &n); long total = 0, r; printf("let in %d.%d from a port of its own %d\n", who.ip[0], who.ip[3], net(who.port) >= 49152); while ((r = read(c, room, 1000)) > 0) total += r; printf("read %ld to the end\n", total); send(c, "thanks", 6, 0); close(c); return 0; }
static void *late(void *fd) { usleep(20000); write((int)(long)fd, "late", 4); return 0; }
static void *trigger(void *q) { usleep(5000); struct event e = ev(7, -10, 0, 0x01000000, 5); kevent((int)(long)q, &e, 1, 0, 0, 0); return 0; }

int main(void) {
    char s[400]; unsigned n; int one = 1, v; void *t; struct time now = {0, 0}, soon = {0, 30000000};

    // A listener, somebody who joins, more bytes than wait at once.
    door = socket(2, 1, 0); setsockopt(door, 0xffff, 4, &one, 4); struct in4 a = at4(0, 0, 0); printf("bind %d", bind(door, &a, 16)); printf(" listen %d", listen(door, 5)); n = 16; getsockname(door, &a, &n); door_port = net(a.port); printf(" length %u family %d port %d\n", n, a.family, door_port >= 49152);
    pthread_create(&t, 0, serve, 0); int c = socket(2, 1, 6); a = at4(127, 1, door_port); printf("connect %d\n", connect(c, &a, 16)); printf("again %d %d\n", connect(c, &a, 16), ERR);
    printf("wrote %ld\n", write(c, room, 300000)); shutdown(c, 1); printf("after shutdown %ld %d\n", write(c, "x", 1), ERR); printf("got %ld %.6s, end %ld\n", recv(c, s, 100, 0), s, recv(c, s, 100, 0)); pthread_join(t, 0);
    n = 16; getpeername(c, &a, &n); printf("peer %d %d\n", a.ip[0], net(a.port) == door_port); close(c); close(c); printf("closed %d\n", ERR);

    // What cannot be reached.
    c = socket(2, 1, 0); a = at4(10, 9, 80); printf("away %d %d\n", connect(c, &a, 16), ERR); a = at4(127, 1, 9); printf("nobody %d %d\n", connect(c, &a, 16), ERR); printf("not joined %ld %d\n", send(c, "x", 1, 0), ERR); close(c);
    c = socket(2, 1, 0); fcntl(c, 4, 4); printf("flags %x\n", fcntl(c, 3)); printf("in a hurry %d %d", connect(c, &a, 16), ERR); n = 4; getsockopt(c, 0xffff, 0x1007, &v, &n); printf(" then %d", v); getsockopt(c, 0xffff, 0x1007, &v, &n); printf(" and %d\n", v); close(c);
    c = socket(2, 1, 0); a = at4(0, 0, door_port); printf("taken %d %d\n", bind(c, &a, 16), ERR); a = at4(8, 8, 0); printf("not ours %d %d\n", bind(c, &a, 16), ERR); close(c); printf("no family %d %d; not a socket %d %d\n", socket(77, 1, 0), ERR, listen(1, 1), ERR);

    // A queue: a listener, both ends of a stream, timers, events of one's own.
    int q = kqueue(); struct event ch[4] = {ev(door, -1, 1, 0, 0)}; tell("quiet", kevent(q, ch, 1, out, 8, &now)); fcntl(door, 4, 4); printf("nobody waits %d %d\n", accept(door, 0, 0), ERR);
    c = socket(2, 1, 0); fcntl(c, 4, 4); a = at4(127, 1, door_port); printf("under way %d %d\n", connect(c, &a, 16), ERR); tell("knock", kevent(q, 0, 0, out, 8, 0)); int d = accept(door, 0, 0); printf("inherits %x\n", fcntl(d, 3)); printf("empty %ld %d\n", read(d, s, 9), ERR);
    ch[0] = ev(d, -1, 0x21, 0, 0); ch[1] = ev(d, -2, 0x21, 0, 0); n = kevent(q, ch, 2, out, 8, &now); printf("joined %u %s\n", n, out[0].filter == -2 ? "to write" : "?"); tell("told once", kevent(q, 0, 0, out, 8, &now));
    write(c, "abc", 3); n = kevent(q, 0, 0, out, 8, 0); printf("news %u: %ld bytes\n", n, out[0].data); tell("told", kevent(q, 0, 0, out, 8, &now)); write(c, "de", 2); n = kevent(q, 0, 0, out, 8, 0); printf("more %u: %ld bytes\n", n, out[0].data); ioctl(d, 0x4004667f, &v); printf("waiting %d, peek %ld, read %ld\n", v, recv(d, s, 2, 2), read(d, s, 99));
    close(c); n = kevent(q, 0, 0, out, 8, &now); for (int i = 0; i < n; i++) printf("gone %d %x; ", out[i].filter, out[i].flags & 0x8000); printf("end %ld\n", read(d, s, 9)); close(d); tell("forgotten", kevent(q, 0, 0, out, 8, &now)); ch[0] = ev(d, -1, 2, 0, 0); printf("delete %d %d\n", kevent(q, ch, 1, 0, 0, 0), ERR);
    ch[0] = ev(3, -7, 0x11, 0, 20); ch[1] = ev(4, -7, 1, 4, 8000000); ch[2] = ev(7, -10, 0x21, 0, 0); unsigned long long from = clock_gettime_nsec_np(8); tell("timer", kevent(q, ch, 3, out, 8, 0)); usleep(17000); tell("timers", kevent(q, 0, 0, out, 8, 0)); ch[0] = ev(4, -7, 2, 0, 0); kevent(q, ch, 1, 0, 0, 0);
    pthread_create(&t, 0, trigger, (void *)(long)q); tell("mine", kevent(q, 0, 0, out, 8, 0)); tell("limit", kevent(q, 0, 0, out, 8, &soon)); pthread_join(t, 0); ch[0] = ev(99, -1, 0x41, 0, 0); n = kevent(q, ch, 1, out, 8, 0); printf("receipt %u %x %ld\n", n, out[0].flags & 0x4000, out[0].data); close(q); printf("closed %d %d\n", kevent(q, 0, 0, out, 8, &now), ERR);

    // Datagrams.
    int u = socket(2, 2, 0), w = socket(30, 2, 0); struct in6 b = {28, 30, 0}; bind(w, &b, 28); n = 28; getsockname(w, &b, &n); a = at4(127, 1, net(b.port)); printf("sent %ld", sendto(u, "hello", 5, 0, &a, 16)); printf(" %ld", sendto(u, "", 0, 0, &a, 16)); printf(" %ld\n", sendto(u, "world", 5, 0, &a, 16));
    n = 28; struct in6 who; printf("got %ld", recvfrom(w, s, 3, 0, &who, &n)); printf(" from ::ffff %d %d.%d", who.ip[10], who.ip[12], who.ip[15]); printf(" then %ld", recv(w, s, 9, 0)); printf(" then %ld %.5s\n", recv(w, s, 9, 0), s); a = at4(224, 1, 5); printf("away %ld %d; no target %ld %d; too long %ld %d\n", sendto(u, "x", 1, 0, &a, 16), ERR, send(u, "x", 1, 0), ERR, sendto(u, room, 20000, 0, &a, 16), ERR);
    struct piece p[2] = {{"one", 3}, {"two", 3}}, r[2] = {{s, 2}, {s + 100, 50}}; int pair[2]; printf("pair %d", socketpair(1, 1, 0, pair)); struct message m = {0, 0, p, 2}; printf(" %ld", sendmsg(pair[0], &m, 0)); m.pieces = r; long got = recvmsg(pair[1], &m, 0); printf(" %ld %.2s %.4s\n", got, s, s + 100);

    // poll and select.
    int pp[2]; pipe(pp); struct file f[3] = {{pp[0], 1}, {pair[1], 5}, {200, 1}}; printf("poll %d", poll(f, 3, 0)); printf(" %x %x %x\n", f[0].has, f[1].has, f[2].has); pthread_create(&t, 0, late, (void *)(long)pp[1]); from = clock_gettime_nsec_np(8); printf("poll %d %x", poll(f, 1, -1), f[0].has); printf(" after %llu ms\n", (clock_gettime_nsec_np(8) - from) / 1000000); pthread_join(t, 0);
    unsigned set[32] = {0}; set[pp[0] / 32] |= 1u << pp[0] % 32; set[pair[0] / 32] |= 1u << pair[0] % 32; printf("select %d", select(64, set, 0, 0, 0)); printf(" %d %d\n", set[pp[0] / 32] >> pp[0] % 32 & 1, set[pair[0] / 32] >> pair[0] % 32 & 1); close(pp[1]); read(pp[0], s, 9); printf("poll %d %x\n", poll(f, 1, -1), f[0].has); fcntl(u, 4, 4); printf("nothing %ld %d\n", recv(u, s, 9, 0), ERR);

    // A path.
    chdir(getenv("HOME")); struct un x = {0, 1, "tmp/door"}; int l = socket(1, 1, 0); printf("path %d", bind(l, &x, 106)); listen(l, 1); c = socket(1, 1, 0); printf(" %d", connect(c, &x, 106)); d = accept(l, 0, 0); write(c, "path", 4); printf(" %ld", read(d, s, 9)); close(l); int e = socket(1, 1, 0); printf(" closed %d %d", connect(e, &x, 106), ERR); strcpy(x.path, "tmp/none"); printf(" none %d %d\n", connect(e, &x, 106), ERR);

    // Names.
    struct found hint = {0, 0, 1}, *all, *i; v = getaddrinfo("localhost", "80", &hint, (void **)&all); printf("names %d", v); for (i = all; i; i = i->next) { getnameinfo(i->address, i->length, s, 100, s + 100, 100, 10); printf(" %s %s", s, s + 100); } printf("\n"); getnameinfo(all->address, all->length, s, 100, s + 100, 100, 0); printf("%s %s\n", s, s + 100); freeaddrinfo(all);
    printf("no such name %d\n", getaddrinfo("example.com", "80", 0, (void **)&all)); hint.sort = 0; hint.flags = 1; hint.family = 2; v = getaddrinfo(0, "7", &hint, (void **)&all); a = *(struct in4 *)all->address; printf("anywhere %d %d %d %d\n", v, a.ip[0], net(a.port), all->sort + 10 * all->next->sort);
    struct face *faces; getifaddrs((void **)&faces); for (struct face *y = faces; y; y = y->next) { printf("%s %x %d", y->name, y->flags, y->address[1]); if (y->address[1] == 2) printf(" %s", inet_ntop(2, y->address + 4, s, 99)); if (y->address[1] == 30) printf(" %s", inet_ntop(30, y->address + 8, s, 99)); printf("; "); } freeifaddrs(faces); printf("%u %u\n", if_nametoindex("lo0"), if_nametoindex("en0"));
    return 0;
}
