// links: archive.2
// libarchive: listing files of many kinds, putting them on the disk, making one. Expected is what Linux's own prints:
// `gcc -x c archives.m -l:libarchive.so.13`, run with TZ=UTC in archives.app, which archives.sh makes.
#include <stddef.h>
int printf(const char *, ...); size_t strlen(const char *); int strcmp(const char *, const char *);
void *archive_read_new(void), *archive_write_disk_new(void), *archive_write_new(void), *archive_entry_new(void);
int archive_read_support_filter_all(void *), archive_read_support_format_all(void *), archive_read_open_filename(void *, const char *, size_t), archive_read_open_memory(void *, const void *, size_t), archive_read_next_header(void *, void **), archive_read_data_block(void *, const void **, size_t *, long long *), archive_read_close(void *), archive_read_free(void *);
long archive_read_data(void *, void *, size_t); const char *archive_error_string(void *), *archive_format_name(void *);
const char *archive_entry_pathname(void *), *archive_entry_symlink(void *), *archive_entry_hardlink(void *); void archive_entry_set_pathname(void *, const char *), archive_entry_set_size(void *, long long), archive_entry_set_perm(void *, unsigned), archive_entry_set_filetype(void *, unsigned), archive_entry_set_mtime(void *, long, long), archive_entry_free(void *), *archive_entry_clear(void *), archive_entry_set_symlink(void *, const char *);
long long archive_entry_size(void *); long archive_entry_mtime(void *); unsigned archive_entry_perm(void *), archive_entry_filetype(void *);
int archive_write_disk_set_options(void *, int), archive_write_disk_set_standard_lookup(void *), archive_write_header(void *, void *), archive_write_finish_entry(void *), archive_write_close(void *), archive_write_free(void *); long archive_write_data_block(void *, const void *, size_t, long long), archive_write_data(void *, const void *, size_t);
int archive_write_set_format_ustar(void *), archive_write_add_filter_gzip(void *), archive_write_open_memory(void *, void *, size_t, size_t *);
void *fopen(const char *, const char *); size_t fread(void *, size_t, size_t, void *); int fclose(void *); char *getenv(const char *); int snprintf(char *, size_t, const char *, ...); long readlink(const char *, char *, size_t);
static unsigned sum(unsigned h, const unsigned char *p, size_t n) { while (n--) h = (h ^ *p++) * 16777619u; return h; }
static void list(const char *name, const char *to) {
    void *a = archive_read_new(), *e, *w = NULL; int r;
    archive_read_support_filter_all(a); archive_read_support_format_all(a);
    if (to) { w = archive_write_disk_new(); archive_write_disk_set_options(w, 2 | 4); archive_write_disk_set_standard_lookup(w); }
    r = archive_read_open_filename(a, name, 10240); printf("== %s %d\n", name, r);
    if (r) { archive_read_free(a); return; }
    while ((r = archive_read_next_header(a, &e)) == 0) {
        const char *p = archive_entry_pathname(e), *l = archive_entry_symlink(e), *h = archive_entry_hardlink(e); long long size = archive_entry_size(e), at = 0; unsigned mode = archive_entry_perm(e), kind = archive_entry_filetype(e); long time = archive_entry_mtime(e);
        printf("%s %o %o %lld %ld %s %s", p, kind, mode, size, time, l ? l : "-", h ? h : "-");
        if (to) { char path[600]; snprintf(path, sizeof path, "%s/%s", to, p); archive_entry_set_pathname(e, path); r = archive_write_header(w, e); if (r) printf(" !%d", r); }
        const void *b; size_t n; long long o; unsigned s = 2166136261u;
        while ((r = archive_read_data_block(a, &b, &n, &o)) == 0) { s = sum(s, b, n); at += n; if (to) archive_write_data_block(w, b, n, o); }
        if (to) archive_write_finish_entry(w);
        printf(" %lld %08x %d\n", at, s, r);
    }
    printf("%s, end %d\n", archive_format_name(a), r); archive_read_close(a); archive_read_free(a); if (w) { archive_write_close(w); archive_write_free(w); }
}
static void check(const char *to, const char *name) { char path[600]; static unsigned char b[300000]; snprintf(path, sizeof path, "%s/files/%s", to, name); void *f = fopen(path, "rb"); if (!f) { printf("%s is not there\n", name); return; } size_t n = fread(b, 1, sizeof b, f); fclose(f); printf("%s %zu %08x\n", name, n, sum(2166136261u, b, n)); }
int chdir(const char *); int _NSGetExecutablePath(char *, unsigned *) __attribute__((weak)); char *strrchr(const char *, int);
int main(void) {
    char own[1000]; unsigned room_ = sizeof own; if (_NSGetExecutablePath && !_NSGetExecutablePath(own, &room_)) { *strrchr(own, '/') = 0; chdir(own); }
    const char *all[] = {"gnu.tar.gz", "pax.tar.bz2", "ustar.tar.xz", "a.tar.zst", "b.tar.zst", "c.tar.lzma", "a.zip", "a.deb"};
    for (int i = 0; i < 8; i++) list(all[i], NULL);
    void *a = archive_read_new(); archive_read_support_filter_all(a); archive_read_support_format_all(a); printf("missing %d\n", archive_read_open_filename(a, "none.tar", 10240) != 0); archive_read_free(a);
    const char *t = getenv("TMPDIR"); char to[500]; snprintf(to, sizeof to, "%s/out", t ? t : "/tmp"); list("pax.tar.bz2", to);
    const char *names[] = {"words.txt", "noise.bin", "zeros.bin", "empty", "sub/deep/short.txt", "sub/second", "sub/skew.bin", "link"}; for (int i = 0; i < 8; i++) check(to, names[i]);
    char l[100] = {0}; char path[600]; snprintf(path, sizeof path, "%s/files/link", to); readlink(path, l, 99); printf("link to %s\n", l);
    static char room[65536]; size_t used = 0; void *w = archive_write_new(), *e = archive_entry_new(); archive_write_set_format_ustar(w); archive_write_add_filter_gzip(w); archive_write_open_memory(w, room, sizeof room, &used);
    archive_entry_set_pathname(e, "made/a.txt"); archive_entry_set_size(e, 5); archive_entry_set_filetype(e, 0100000); archive_entry_set_perm(e, 0640); archive_entry_set_mtime(e, 1700000000, 0); printf("header %d", archive_write_header(w, e)); printf(" data %ld\n", archive_write_data(w, "12345", 5));
    archive_entry_clear(e); archive_entry_set_pathname(e, "made/l"); archive_entry_set_filetype(e, 0120000); archive_entry_set_symlink(e, "a.txt"); archive_entry_set_perm(e, 0777); archive_write_header(w, e); archive_entry_free(e); archive_write_close(w); archive_write_free(w);
    a = archive_read_new(); archive_read_support_filter_all(a); archive_read_support_format_all(a); printf("read again %d, packed %d\n", archive_read_open_memory(a, room, used), used < 1000);
    while (archive_read_next_header(a, &e) == 0) { char b[20] = {0}; long n = archive_read_data(a, b, 19); printf("%s %o %ld %s %ld %s\n", archive_entry_pathname(e), archive_entry_perm(e), archive_entry_mtime(e), archive_entry_symlink(e) ? archive_entry_symlink(e) : "-", n, b); }
    archive_read_free(a); return 0;
}
