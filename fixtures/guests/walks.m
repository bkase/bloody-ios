// Folders walked with `fts`, as `ls`, `du` and `find` do it, and the files in /dev.
typedef unsigned long size_t; typedef long ssize_t;
typedef struct _ftsent {
  struct _ftsent *fts_cycle, *fts_parent, *fts_link;
  long fts_number; void *fts_pointer; char *fts_accpath, *fts_path; int fts_errno, fts_symfd;
  unsigned short fts_pathlen, fts_namelen; unsigned long long fts_ino; int fts_dev; unsigned short fts_nlink;
  short fts_level; unsigned short fts_info, fts_flags, fts_instr; void *fts_statp; char fts_name[1];
} FTSENT;
typedef struct FTS FTS;
struct FTW { int base, level; };
enum { FTS_COMFOLLOW = 1, FTS_LOGICAL = 2, FTS_NOCHDIR = 4, FTS_PHYSICAL = 16, FTS_SEEDOT = 32, FTS_D = 1, FTS_DP = 6, FTS_SKIP = 4, FTS_ROOTPARENTLEVEL = -1, FTW_PHYS = 1, FTW_DEPTH = 8, O_RDONLY = 0, O_WRONLY = 1, O_RDWR = 2, O_CREAT = 0x200 };
FTS *fts_open(char *const *, int, int (*)(const FTSENT **, const FTSENT **)); FTSENT *fts_read(FTS *), *fts_children(FTS *, int); int fts_set(FTS *, FTSENT *, int), fts_close(FTS *);
int nftw(const char *, int (*)(const char *, const void *, int, struct FTW *), int, int);
int printf(const char *, ...), open(const char *, int, ...), close(int), mkdir(const char *, unsigned short), symlink(const char *, const char *), chdir(const char *), fstat(int, void *), strcmp(const char *, const char *);
ssize_t read(int, void *, size_t), write(int, const void *, size_t); char *getenv(const char *); void *memset(void *, int, size_t);
static int byname(const FTSENT **a, const FTSENT **b) { return strcmp((*a)->fts_name, (*b)->fts_name); }
static void put(const char *p) { int f = open(p, O_CREAT | O_WRONLY, 0644); write(f, "abc", 3); close(f); }
static int each(const char *p, const void *s, int f, struct FTW *w) { printf("nftw %s %d %d %d\n", p, f, w->base, w->level); return 0; }
int main(void) {
  chdir(getenv("TMPDIR") ? getenv("TMPDIR") : "/tmp");
  mkdir("w", 0755); mkdir("w/b", 0755); mkdir("w/c", 0755); mkdir("w/e", 0755); put("w/a"); put("w/b/x"); put("w/b/y"); put("w/c/z"); symlink("nowhere", "w/l");
  char *paths[] = {"w", "missing", 0};
  FTS *t = fts_open(paths, FTS_PHYSICAL | FTS_NOCHDIR, byname);
  for (FTSENT *c = fts_children(t, 0); c; c = c->fts_link) printf("root %s %d %d\n", c->fts_name, c->fts_info, c->fts_level);
  FTSENT *e;
  while ((e = fts_read(t))) {
    if (e->fts_info == FTS_D) for (FTSENT *c = fts_children(t, 0); c; c = c->fts_link) { printf("  has %s\n", c->fts_name); c->fts_number = 1; }
    if (e->fts_info == FTS_DP) e->fts_parent->fts_number += 10; else if (e->fts_level > 0) e->fts_parent->fts_number += 1;
    printf("%d %d %s %ld %s\n", e->fts_info, e->fts_level, e->fts_path, e->fts_number, e->fts_parent->fts_level == FTS_ROOTPARENTLEVEL ? "top" : e->fts_parent->fts_name);
    if (!strcmp(e->fts_name, "c")) fts_set(t, e, FTS_SKIP);
  }
  fts_close(t);
  char *one[] = {"w/b", 0};
  t = fts_open(one, FTS_LOGICAL | FTS_SEEDOT | FTS_NOCHDIR, byname);
  while ((e = fts_read(t))) printf("dots %d %s\n", e->fts_info, e->fts_name);
  fts_close(t);
  nftw("w/b", each, 5, FTW_PHYS | FTW_DEPTH);
  char b[16]; memset(b, 7, 16);
  int f = open("/dev/zero", O_RDONLY); printf("zero %zd %d\n", read(f, b, 16), b[0] + b[15]); close(f);
  f = open("/dev/null", O_RDWR); printf("null %zd %zd\n", write(f, b, 16), read(f, b, 16)); close(f);
  f = open("/dev/urandom", O_RDONLY); ssize_t n = read(f, b, 16); int any = 0; for (int i = 0; i < 16; i++) any |= b[i];
  unsigned char s[144]; fstat(f, s); printf("random %zd %d %d\n", n, any != 0, (*(unsigned short *)(s + 4) & 0xf000) == 0x2000); close(f);
}
