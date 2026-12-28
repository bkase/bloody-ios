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
  unlink("m"); close(f); strcpy(x + 150000, "still there"); printf("%s\n", x + 150000); munmap(x, 200000); return 0;
}
