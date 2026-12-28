// Files mapped with MAP_SHARED: memory and file are one.
typedef unsigned long size_t; typedef long ssize_t;
int printf(const char *, ...), open(const char *, int, ...), close(int), ftruncate(int, long), chdir(const char *), unlink(const char *), munmap(void *, size_t), msync(void *, size_t, int), memcmp(const void *, const void *, size_t);
ssize_t read(int, void *, size_t), write(int, const void *, size_t), pread(int, void *, size_t, long), pwrite(int, const void *, size_t, long); char *getenv(const char *), *strcpy(char *, const char *);
void *mmap(void *, size_t, int, int, int, long);
int main(void) {
  char b[16] = {0};
  chdir(getenv("TMPDIR"));
  int f = open("m", 0x202, 0644), g = open("m", 2); write(f, "0123456789", 10); ftruncate(f, 40000);
  char *x = mmap(0, 40000, 3, 1, f, 0), *y = mmap(0, 16384, 3, 1, g, 16384), *z = mmap(0, 40000, 3, 2, f, 0);
  printf("%.10s\n", x); strcpy(x, "changed"); pread(g, b, 8, 0); printf("file has %s\n", b);
  strcpy(x + 16384, "second page"); printf("elsewhere %s\n", y); printf("private %.10s\n", z);
  pwrite(g, "written", 8, 16384); printf("memory has %s\n", x + 16384);
  pwrite(g, x, 8, 100); printf("into itself %s\n", x + 100);
  munmap(x, 40000); munmap(y, 16384); close(f); close(g);
  f = open("m", 2); ftruncate(f, 200000); x = mmap(0, 200000, 3, 1, f, 0); printf("again %s %s %d\n", x, x + 16384, x[199999]);
  unlink("m"); close(f); strcpy(x + 150000, "still there"); printf("%s\n", x + 150000); munmap(x, 200000);
  f = open("n", 0x202, 0644); ftruncate(f, 40000); x = mmap(0, 40000, 3, 1, f, 0); strcpy(x, "before");
  char *r = mmap(0, 1 << 20, 0, 0x1002, -1, 0); y = mmap(r + 32768, 16384, 3, 0x11, f, 0); z = mmap(r + 49152, 32768, 1, 0x11, f, 16384);
  printf("fixed %d %d %s\n", y == r + 32768, z == r + 49152, y); strcpy(x, "after"); strcpy(x + 20000, "far"); printf("%s %s\n", y, z + 20000 - 16384);
  strcpy(y, "back"); printf("%s\n", x); pwrite(f, "file", 5, 0); printf("%s %s\n", x, y); ftruncate(f, 60000); strcpy(x + 40100, "grown"); printf("%s\n", z + 40100 - 16384);
  munmap(x, 40000); mmap(r + 32768, 16384, 3, 0x1012, -1, 0); printf("[%s] %s\n", y, z + 20000 - 16384); munmap(r, 1 << 20);
  pread(f, b, 5, 0); printf("%s\n", b); y = mmap(0, 16384, 3, 1, f, 0); printf("%s\n", y); return 0;
}
