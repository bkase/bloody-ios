// Pipes with names, as `mkfifo` makes them.
typedef unsigned long size_t; typedef long ssize_t; typedef void *pthread_t;
int printf(const char *, ...), open(const char *, int, ...), close(int), mkfifo(const char *, unsigned short), stat(const char *, void *), chdir(const char *), unlink(const char *), pthread_create(pthread_t *, void *, void *(*)(void *), void *), pthread_join(pthread_t, void **), *__error(void);
ssize_t read(int, void *, size_t), write(int, const void *, size_t); char *getenv(const char *);
static void *writer(void *x) { int f = open("p", 1); printf("writes %zd\n", write(f, "hello", 5)); close(f); return 0; }
int main(void) {
  char b[16] = {0}; unsigned char s[144];
  chdir(getenv("TMPDIR"));
  int r = mkfifo("p", 0644); printf("made %d\n", r);
  r = mkfifo("p", 0644); printf("again %d %d\n", r, *__error());
  stat("p", s); printf("kind %x\n", *(unsigned short *)(s + 4) & 0xf000);
  int w = open("p", 1 | 4); printf("writer alone %d %d\n", w, w < 0 ? *__error() : 0);
  int f = open("p", 0 | 4); printf("reader alone %d, reads %zd\n", f > 2, read(f, b, 16));
  w = open("p", 1 | 4); printf("both %d\n", w > 2); ssize_t n = read(f, b, 16); printf("nothing yet %zd %d\n", n, *__error());
  write(w, "abc", 3); printf("reads %zd %s\n", read(f, b, 16), b); close(w); printf("end %zd\n", read(f, b, 16)); close(f);
  pthread_t t; pthread_create(&t, 0, writer, 0); f = open("p", 0); n = read(f, b, 16); printf("waited for %zd %s\n", n, b); printf("end %zd\n", read(f, b, 16)); pthread_join(t, 0); close(f);
  r = unlink("p"); printf("gone %d %d\n", r, stat("p", s)); return 0;
}
