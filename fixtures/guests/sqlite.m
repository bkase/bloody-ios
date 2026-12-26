// links: sqlite3
// SQLite through its C interface, every part of it that wrappers of SQLite use. It is plain C, so
// fixtures/sqlite/real.sh runs it with the real library too: what that prints is the .expected file.
#include <sqlite3.h>
typedef unsigned long size_t; typedef unsigned char u8; typedef unsigned short u16;
extern int printf(const char *, ...); extern size_t strlen(const char *); extern int strcmp(const char *, const char *); extern int memcmp(const void *, const void *, size_t); extern void *memcpy(void *, const void *, size_t); extern void *memset(void *, int, size_t); extern void *malloc(size_t); extern void free(void *); extern int unlink(const char *); extern char *getenv(const char *); extern int snprintf(char *, size_t, const char *, ...); extern int access(const char *, int);
static void title(const char *t) { printf("\n== %s\n", t); }
static sqlite3 *db;
static int run(sqlite3 *d, const char *sql) { char *m = 0; int e = sqlite3_exec(d, sql, 0, 0, &m); if (e) printf("  %s -> %d %s\n", sql, e, m ? m : "-"); sqlite3_free(m); return e; }
static int line(void *own, int n, char **v, char **names) { if (own) ++*(int *)own; for (int i = 0; i < n; i++) printf("%s%s=%s", i ? " " : "  ", names[i], v[i] ? v[i] : "NULL"); printf("\n"); return 0; }
static void show(sqlite3 *d, const char *sql) { char *m = 0; int e = sqlite3_exec(d, sql, line, 0, &m); if (e) printf("  -> %d %s\n", e, m ? m : "-"); sqlite3_free(m); }
static sqlite3_stmt *prepared(sqlite3 *d, const char *sql) { sqlite3_stmt *s = 0; int e = sqlite3_prepare_v2(d, sql, -1, &s, 0); if (e) printf("  prepare %s -> %d %s\n", sql, e, sqlite3_errmsg(d)); return s; }
static char where[512]; static const char *path(const char *name) { static char all[4][600]; static int i; i = (i + 1) % 4; snprintf(all[i], 600, "%s/%s", where, name); return all[i]; }
static void fresh(const char *name) { char other[640]; const char *ends[] = {"", "-journal", "-wal", "-shm"}; for (int i = 0; i < 4; i++) { snprintf(other, 640, "%s%s", path(name), ends[i]); unlink(other); } }

static void opening(void) {
    title("opening");
    sqlite3 *d = 0; fresh("one.db");
    printf("not there %d", sqlite3_open_v2(path("one.db"), &d, SQLITE_OPEN_READWRITE, 0)); printf(" %d %s, handle %d\n", sqlite3_extended_errcode(d) & 255, sqlite3_errmsg(d), d != 0); sqlite3_close(d);
    printf("create %d\n", sqlite3_open_v2(path("one.db"), &d, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, 0));
    run(d, "CREATE TABLE t(a INTEGER PRIMARY KEY, b TEXT); INSERT INTO t(b) VALUES('x'),('y')");
    printf("filename ends %d, read only %d, name %s %s %d, mutex %d\n", strcmp(sqlite3_db_filename(d, "main") + strlen(where), "/one.db"), sqlite3_db_readonly(d, "main"), sqlite3_db_name(d, 0), sqlite3_db_name(d, 1), sqlite3_db_readonly(d, "nobody"), sqlite3_db_mutex(d) != 0);
    sqlite3_stmt *s = prepared(d, "SELECT * FROM t"); sqlite3_step(s);
    printf("close with a statement %d %s\n", sqlite3_close(d), sqlite3_errmsg(d)); printf("later %d", sqlite3_close_v2(d)); printf(", goes on %d", sqlite3_step(s)); printf(" %s", sqlite3_column_text(s, 1)); printf(", finalize %d\n", sqlite3_finalize(s));
    printf("read only %d\n", sqlite3_open_v2(path("one.db"), &d, SQLITE_OPEN_READONLY, 0)); run(d, "INSERT INTO t(b) VALUES('z')"); show(d, "SELECT count(*) AS n FROM t"); printf("readonly %d, extended %d\n", sqlite3_db_readonly(d, 0), sqlite3_extended_errcode(d)); sqlite3_close(d);
    char uri[700]; snprintf(uri, 700, "file:%s?mode=ro&cache=private&own=yes&n=5", path("one.db")); printf("uri %d", sqlite3_open_v2(uri, &d, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_URI, 0));
    const char *f = sqlite3_db_filename(d, "main"); printf(" %s %s %d %d %d\n", sqlite3_uri_parameter(f, "own"), sqlite3_uri_parameter(f, "n"), sqlite3_uri_parameter(f, "no") == 0, sqlite3_uri_boolean(f, "own", 0), sqlite3_db_readonly(d, "main")); sqlite3_close(d);
    printf("no vfs %d", sqlite3_open_v2(path("one.db"), &d, 6, "nonsense")); printf(" %s\n", sqlite3_errmsg(d)); sqlite3_close(d);
    u16 wide[] = {':', 'm', 'e', 'm', 'o', 'r', 'y', ':', 0}; printf("wide %d", sqlite3_open16(wide, &d)); run(d, "CREATE TABLE t(a)"); show(d, "PRAGMA encoding"); sqlite3_close(d); printf("null %d %d\n", sqlite3_close(0), sqlite3_finalize(0));
}

static int gone; static void go(void *p) { gone++; }
static void values(void) {
    title("values");
    run(db, "CREATE TABLE v(i INTEGER, r REAL, t TEXT, b BLOB, n)");
    sqlite3_stmt *s = prepared(db, "INSERT INTO v VALUES(?1, :r, @t, $b, ?7)"); printf("parameters %d: ", sqlite3_bind_parameter_count(s)); for (int i = 0; i <= 8; i++) { const char *n = sqlite3_bind_parameter_name(s, i); printf("%s ", n ? n : "-"); } printf("%d %d\n", sqlite3_bind_parameter_index(s, "@t"), sqlite3_bind_parameter_index(s, "t"));
    sqlite3_bind_int64(s, 1, 0x7fffffffffffffff); sqlite3_bind_double(s, 2, 2.5); char text[] = "grüße"; sqlite3_bind_text(s, 3, text, -1, SQLITE_TRANSIENT); text[0] = 'X'; sqlite3_bind_blob(s, 4, "\0\1\2", 3, go); sqlite3_bind_null(s, 7);
    printf("bind %d %s, range %d\n", sqlite3_bind_int(s, 9, 1), sqlite3_errmsg(db), sqlite3_bind_int(s, 0, 1)); printf("step %d, changes %d, row %lld, total %d\n", sqlite3_step(s), sqlite3_changes(db), sqlite3_last_insert_rowid(db), sqlite3_total_changes(db));
    printf("bind while done %d", sqlite3_bind_int(s, 1, 4)); printf(" reset %d, bind %d\n", sqlite3_reset(s), sqlite3_bind_int(s, 1, 4)); sqlite3_bind_zeroblob(s, 4, 5); sqlite3_bind_text64(s, 3, "abcdef", 3, SQLITE_STATIC, SQLITE_UTF8); u16 wide[] = {'w', 0xe4, 0x20ac, 0xd83d, 0xde00, 0}; sqlite3_bind_text16(s, 7, wide, -1, SQLITE_STATIC); sqlite3_step(s); sqlite3_reset(s);
    sqlite3_clear_bindings(s); sqlite3_step(s); printf("gone %d\n", gone); sqlite3_finalize(s);
    s = prepared(db, "SELECT i, r, t, b, n, i+0.5 AS half FROM v ORDER BY rowid"); printf("columns %d, before %d\n", sqlite3_column_count(s), sqlite3_data_count(s));
    for (int i = 0; i < 6; i++) { const char *a = sqlite3_column_decltype(s, i), *b = sqlite3_column_table_name(s, i), *c = sqlite3_column_origin_name(s, i); printf("  %s %s %s %s\n", sqlite3_column_name(s, i), a ? a : "-", b ? b : "-", c ? c : "-"); }
    while (sqlite3_step(s) == SQLITE_ROW) for (int i = 0; i < 5; i++) {
        printf("  %d: type %d int %d %lld real %g", i, sqlite3_column_type(s, i), sqlite3_column_int(s, i), sqlite3_column_int64(s, i), sqlite3_column_double(s, i)); int bytes = sqlite3_column_bytes(s, i); const u8 *t = sqlite3_column_blob(s, i); printf(" bytes %d", bytes); for (int j = 0; j < bytes; j++) printf("%s%02x", j ? "" : " ", t[j]);
        const char *x = (const char *)sqlite3_column_text(s, i); printf(" text %s", x ? x : "NULL"); const u16 *w = sqlite3_column_text16(s, i); int m = sqlite3_column_bytes16(s, i); printf(" wide %d", m); for (int j = 0; j < m / 2 && j < 4; j++) printf(" %x", w[j]); printf("\n");
    }
    printf("after the last: %d %d %d\n", sqlite3_data_count(s), sqlite3_column_type(s, 0), sqlite3_column_text(s, 0) == 0); sqlite3_finalize(s);
    s = prepared(db, "SELECT '12abc', '3.75', 'x', 9.99e18, -7.9, x'3132', NULL, 9223372036854775807"); sqlite3_step(s); for (int i = 0; i < 8; i++) { printf("  %d %lld %g %s", sqlite3_column_int(s, i), sqlite3_column_int64(s, i), sqlite3_column_double(s, i), (sqlite3_column_text(s, i) ?: (const u8 *)"-")); printf(" %d\n", sqlite3_column_type(s, i)); }
    printf("out of range: %d %d\n", sqlite3_column_type(s, 8), sqlite3_column_int(s, -1)); sqlite3_value *v = sqlite3_value_dup(sqlite3_column_value(s, 1)); sqlite3_finalize(s); s = prepared(db, "SELECT typeof(?1), ?1 + 1"); sqlite3_bind_value(s, 1, v); sqlite3_step(s); printf("kept %s %s\n", sqlite3_column_text(s, 0), sqlite3_column_text(s, 1)); sqlite3_value_free(v); sqlite3_finalize(s);
}

static void statements(void) {
    title("statements");
    const char *sql = " SELECT 1 ; /* two */ SELECT 2;-- three\n ", *tail = sql; sqlite3_stmt *s; while (*tail) { int e = sqlite3_prepare_v2(db, tail, -1, &s, &tail); printf("%d %d [%s] rest [%s]\n", e, s != 0, s ? sqlite3_sql(s) : "", tail); sqlite3_finalize(s); }
    s = prepared(db, "SELECT i FROM v WHERE t = ?1 AND r > :limit AND n IS NOT @x AND b = ?"); sqlite3_bind_text(s, 1, "it's", -1, 0); sqlite3_bind_double(s, 2, 1.5); sqlite3_bind_blob(s, 4, "\x01\xab", 2, 0); char *e = sqlite3_expanded_sql(s); printf("%s\n", e); sqlite3_free(e);
    printf("read only %d busy %d explain %d, first %d\n", sqlite3_stmt_readonly(s), sqlite3_stmt_busy(s), sqlite3_stmt_isexplain(s), sqlite3_next_stmt(db, 0) == s); sqlite3_finalize(s);
    s = prepared(db, "INSERT INTO v(i) VALUES(1)"); printf("read only %d, none left %d, its db %d\n", sqlite3_stmt_readonly(s), sqlite3_next_stmt(db, s) == 0, sqlite3_db_handle(s) == db); sqlite3_finalize(s);
    printf("bad: "); sqlite3_prepare_v2(db, "SELECT * FROM nowhere WHERE x", -1, &s, 0); printf("%d %s at %d, %d\n", sqlite3_errcode(db), sqlite3_errmsg(db), sqlite3_error_offset(db), s == 0); sqlite3_prepare_v2(db, "SELEC 1", -1, &s, 0); printf("%d %s at %d\n", sqlite3_errcode(db), sqlite3_errmsg(db), sqlite3_error_offset(db)); sqlite3_prepare_v2(db, "SELECT 1; garbage", 8, &s, &tail); printf("%d, tail %s\n", sqlite3_errcode(db), tail); sqlite3_finalize(s);
    run(db, "CREATE TABLE s(a UNIQUE, b)"); s = prepared(db, "SELECT * FROM s"); run(db, "INSERT INTO s VALUES(1,2); ALTER TABLE s ADD COLUMN c DEFAULT 'new'"); printf("schema changed: %d columns", sqlite3_column_count(s)); printf(", %d, now %d, %s\n", sqlite3_step(s), sqlite3_column_count(s), sqlite3_column_text(s, 2)); sqlite3_finalize(s);
    s = prepared(db, "INSERT INTO s(a) VALUES(1)"); printf("constraint %d", sqlite3_step(s)); printf(" %d %d %s", sqlite3_errcode(db), sqlite3_extended_errcode(db), sqlite3_errmsg(db)); printf(", reset %d, finalize %d\n", sqlite3_reset(s), sqlite3_finalize(s));
    sqlite3_extended_result_codes(db, 1); s = prepared(db, "INSERT INTO s(a) VALUES(1)"); printf("extended %d, ", sqlite3_step(s)); printf("finalize %d\n", sqlite3_finalize(s)); sqlite3_extended_result_codes(db, 0);
    s = prepared(db, "SELECT 1"); printf("again: %d %d %d %d\n", sqlite3_step(s), sqlite3_step(s), sqlite3_step(s), sqlite3_step(s)); sqlite3_finalize(s);
    u16 wide[] = {'S', 'E', 'L', 'E', 'C', 'T', ' ', '\'', 0x20ac, '\'', ';', 'x', 0}; const void *rest; printf("wide %d", sqlite3_prepare16_v2(db, wide, -1, &s, &rest)); sqlite3_step(s); printf(" %s, rest %ld, name %x\n", sqlite3_column_text(s, 0), (long)((const u16 *)rest - wide), ((const u16 *)sqlite3_column_name16(s, 0))[1]); sqlite3_finalize(s);
    int n = 0; printf("exec %d", sqlite3_exec(db, "SELECT 1 AS a, NULL AS b; SELECT 'z' AS c", line, &n, 0)); printf(" %d rows\n", n); char **table, *message; int rows, columns; sqlite3_get_table(db, "SELECT i, t FROM v WHERE i IS NOT NULL", &table, &rows, &columns, &message); printf("table %d x %d:", rows, columns); for (int i = 0; i < (rows + 1) * columns; i++) printf(" %s", table[i] ? table[i] : "NULL"); printf("\n"); sqlite3_free_table(table);
    printf("complete %d %d %d %d\n", sqlite3_complete("SELECT 1;"), sqlite3_complete("SELECT ';"), sqlite3_complete("CREATE TRIGGER a AFTER INSERT ON t BEGIN SELECT 1; END"), sqlite3_complete("CREATE TRIGGER a AFTER INSERT ON t BEGIN SELECT 1; END;"));
}

struct sum { sqlite3_int64 total; int n; };
static void half(sqlite3_context *c, int n, sqlite3_value **v) { if (sqlite3_value_type(v[0]) == SQLITE_NULL) return; if (sqlite3_value_type(v[0]) == SQLITE_TEXT) return sqlite3_result_error(c, "no half of a text", -1); sqlite3_result_double(c, sqlite3_value_double(v[0]) / 2); }
static void join(sqlite3_context *c, int n, sqlite3_value **v) { char *all = sqlite3_mprintf("%s:%d", (char *)sqlite3_user_data(c), n); for (int i = 0; i < n; i++) all = sqlite3_mprintf("%z,%s", all, sqlite3_value_text(v[i])); sqlite3_result_text(c, all, -1, sqlite3_free); }
static void sum_step(sqlite3_context *c, int n, sqlite3_value **v) { struct sum *s = sqlite3_aggregate_context(c, sizeof *s); s->total += sqlite3_value_int64(v[0]); s->n++; }
static void sum_back(sqlite3_context *c, int n, sqlite3_value **v) { struct sum *s = sqlite3_aggregate_context(c, sizeof *s); s->total -= sqlite3_value_int64(v[0]); s->n--; }
static void sum_value(sqlite3_context *c) { struct sum *s = sqlite3_aggregate_context(c, 0); if (s) sqlite3_result_int64(c, s->total * 100 + s->n); else sqlite3_result_text(c, "nothing", -1, SQLITE_STATIC); }
static int compiled; static void keep(sqlite3_context *c, int n, sqlite3_value **v) { char *k = sqlite3_get_auxdata(c, 0); if (!k) { compiled++; k = malloc(8); sqlite3_set_auxdata(c, 0, k, free); } sqlite3_result_int(c, compiled); }
static void code(sqlite3_context *c, int n, sqlite3_value **v) { sqlite3_result_error_code(c, sqlite3_value_int(v[0])); }
static void hide(sqlite3_context *c, int n, sqlite3_value **v) { static int secret = 42; sqlite3_result_pointer(c, &secret, "secret", 0); }
static void seek(sqlite3_context *c, int n, sqlite3_value **v) { int *p = sqlite3_value_pointer(v[0], "secret"); if (p) sqlite3_result_int(c, *p); else sqlite3_result_text(c, sqlite3_value_pointer(v[0], "other") ? "?" : "no", -1, 0); }
static void marked(sqlite3_context *c, int n, sqlite3_value **v) { sqlite3_result_value(c, v[0]); sqlite3_result_subtype(c, 99); }
static void mark(sqlite3_context *c, int n, sqlite3_value **v) { sqlite3_result_int(c, sqlite3_value_subtype(v[0])); }
static void wide_out(sqlite3_context *c, int n, sqlite3_value **v) { const u16 *w = sqlite3_value_text16(v[0]); int m = sqlite3_value_bytes16(v[0]) / 2; u16 *o = sqlite3_malloc(2 * m + 2); for (int i = 0; i < m; i++) o[i] = w[m - 1 - i]; sqlite3_result_text16(c, o, m * 2, sqlite3_free); }
static void nested(sqlite3_context *c, int n, sqlite3_value **v) { sqlite3_stmt *s; sqlite3_prepare_v2(sqlite3_context_db_handle(c), "SELECT count(*) FROM s", -1, &s, 0); sqlite3_step(s); sqlite3_result_int(c, sqlite3_column_int(s, 0)); sqlite3_finalize(s); }
static int backwards(void *own, int n, const void *a, int m, const void *b) { int c = memcmp(a, b, n < m ? n : m); return c ? -c : m - n; }
static int by_length(void *own, int n, const void *a, int m, const void *b) { if (own) ++*(int *)own; return n - m; }
static void need(void *own, sqlite3 *d, int encoding, const char *name) { printf("  needs %s\n", name); if (!strcmp(name, "later")) sqlite3_create_collation(d, name, SQLITE_UTF8, 0, backwards); }
static void functions(void) {
    title("functions");
    gone = 0; sqlite3_create_function(db, "half", 1, SQLITE_UTF8 | SQLITE_DETERMINISTIC, 0, half, 0, 0); sqlite3_create_function_v2(db, "joined", -1, SQLITE_UTF8, "J", join, 0, 0, go);
    show(db, "SELECT half(3) AS h, half(NULL) AS n, joined() AS j, joined(1,'b',2.5) AS k, half(half(x'31')) AS b"); show(db, "SELECT half('x')"); printf("no %d %s\n", run(db, "SELECT half(1,2)"), sqlite3_errmsg(db));
    sqlite3_create_function(db, "sums", 1, SQLITE_UTF8, 0, 0, sum_step, sum_value); show(db, "WITH c(x) AS (VALUES(1),(2),(3),(4)) SELECT sums(x) AS s, sums(x) FILTER (WHERE x > 9) AS none, x % 2 AS odd FROM c GROUP BY x % 2"); show(db, "SELECT sums(1) AS e WHERE 0");
    sqlite3_create_window_function(db, "wsum", 1, SQLITE_UTF8, 0, sum_step, sum_value, sum_value, sum_back, go); show(db, "WITH c(x) AS (VALUES(1),(2),(3),(4)) SELECT x, wsum(x) OVER (ORDER BY x ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING) AS w FROM c");
    sqlite3_create_function(db, "keep", 2, SQLITE_UTF8, 0, keep, 0, 0); show(db, "WITH c(x) AS (VALUES(1),(2),(3)) SELECT keep('fixed', x) AS k, keep(x, 1) AS other FROM c");
    sqlite3_create_function(db, "fails", 1, SQLITE_UTF8, 0, code, 0, 0); show(db, "SELECT fails(19)"); show(db, "SELECT fails(5)"); show(db, "SELECT fails(18)");
    sqlite3_create_function(db, "hide", 0, SQLITE_UTF8, 0, hide, 0, 0); sqlite3_create_function(db, "seek", 1, SQLITE_UTF8, 0, seek, 0, 0); show(db, "SELECT seek(hide()) AS found, seek(1) AS no, hide() IS NULL AS looks, seek((SELECT hide())) AS deep");
    sqlite3_create_function(db, "marked", 1, SQLITE_UTF8 | SQLITE_SUBTYPE, 0, marked, 0, 0); sqlite3_create_function(db, "mark", 1, SQLITE_UTF8 | SQLITE_SUBTYPE, 0, mark, 0, 0); show(db, "SELECT mark(marked(5)) AS m, mark(5) AS n"); sqlite3_create_function(db, "backwards", 1, SQLITE_UTF16LE, 0, wide_out, 0, 0); show(db, "SELECT backwards('aé€') AS w");
    sqlite3_create_function(db, "rows_of_s", 0, SQLITE_UTF8, 0, nested, 0, 0); show(db, "SELECT rows_of_s() AS n FROM s");
    sqlite3_create_function(db, "upper", 1, SQLITE_UTF8, "U", join, 0, 0); show(db, "SELECT upper('mine') AS u"); sqlite3_create_function(db, "upper", 1, SQLITE_UTF8, 0, 0, 0, 0);
    sqlite3_create_function(db, "joined", -1, SQLITE_UTF8, 0, 0, 0, 0); printf("gone %d\n", gone); show(db, "SELECT joined(1)");
    int times = 0; sqlite3_create_collation_v2(db, "length", SQLITE_UTF8, &times, by_length, go); show(db, "WITH c(x) AS (VALUES('ccc'),('a'),('bb')) SELECT x FROM c ORDER BY x COLLATE length DESC"); show(db, "SELECT 'ab' = 'cd' COLLATE length AS same"); printf("called %d\n", times > 2);
    sqlite3_collation_needed(db, 0, need); run(db, "CREATE TABLE named(x TEXT COLLATE later)"); run(db, "INSERT INTO named VALUES('a'),('c'),('b')"); show(db, "SELECT x FROM named ORDER BY x"); show(db, "SELECT 'a' < 'b' COLLATE nobody");
}

static void changed(void *own, int what, const char *d, const char *t, sqlite3_int64 row) { printf("  %s %s.%s %lld\n", what == SQLITE_INSERT ? "insert" : what == SQLITE_UPDATE ? "update" : "delete", d, t, row); }
static int refuse; static int committing(void *own) { printf("  commit\n"); return refuse; } static void rolled(void *own) { printf("  rollback\n"); }
static void before(void *own, sqlite3 *d, int what, const char *name, const char *t, sqlite3_int64 a, sqlite3_int64 b) {
    printf("  before %d %s.%s %lld %lld, %d columns, depth %d:", what, name, t, what == SQLITE_INSERT ? 0 : a, what == SQLITE_DELETE ? 0 : b, sqlite3_preupdate_count(d), sqlite3_preupdate_depth(d));
    for (int i = 0; i < sqlite3_preupdate_count(d); i++) { sqlite3_value *v; if (what != SQLITE_INSERT) { sqlite3_preupdate_old(d, i, &v); printf(" %s", sqlite3_value_text(v) ?: (const u8 *)"NULL"); } if (what != SQLITE_DELETE) { sqlite3_preupdate_new(d, i, &v); printf(" ->%s", sqlite3_value_text(v) ?: (const u8 *)"NULL"); } } printf("\n");
}
static int traced(unsigned what, void *own, void *p, void *x) { if (what == SQLITE_TRACE_STMT) printf("  begins %s\n", (char *)x); else if (what == SQLITE_TRACE_PROFILE) printf("  ended %s, %s\n", sqlite3_sql(p), *(sqlite3_int64 *)x >= 0 ? "timed" : "?"); else if (what == SQLITE_TRACE_ROW) printf("  row\n"); else printf("  closes\n"); return 0; }
static int enough(void *own) { return ++*(int *)own > 5; }
static int asked(void *own, int what, const char *a, const char *b, const char *c, const char *d) { if (what == SQLITE_READ && !strcmp(b, "secret")) return SQLITE_IGNORE; if (what == SQLITE_DELETE && !strcmp(a, "h")) return SQLITE_DENY; if (what == SQLITE_FUNCTION || what == SQLITE_DELETE) printf("  asks %d %s %s %s\n", what, a ? a : "-", b ? b : "-", c ? c : "-"); return SQLITE_OK; }
static void hooks(void) {
    title("hooks");
    run(db, "CREATE TABLE h(a INTEGER PRIMARY KEY, b, secret DEFAULT 7); CREATE TABLE log(x); CREATE TRIGGER ht AFTER UPDATE ON h BEGIN INSERT INTO log VALUES(new.b); END");
    sqlite3_update_hook(db, changed, 0); sqlite3_commit_hook(db, committing, 0); sqlite3_rollback_hook(db, rolled, 0);
    run(db, "INSERT INTO h(b) VALUES('x'),('y')"); run(db, "UPDATE h SET b = b || '!' WHERE a = 2"); run(db, "DELETE FROM h WHERE a = 1"); run(db, "BEGIN"); run(db, "INSERT INTO h(b) VALUES('z')"); run(db, "ROLLBACK");
    refuse = 1; printf("refused %d %d\n", run(db, "INSERT INTO h(b) VALUES('w')"), sqlite3_extended_errcode(db)); refuse = 0; show(db, "SELECT count(*) AS n FROM h"); sqlite3_update_hook(db, 0, 0); sqlite3_commit_hook(db, 0, 0); sqlite3_rollback_hook(db, 0, 0);
    printf("before the change\n"); sqlite3_preupdate_hook(db, before, 0); run(db, "INSERT INTO h(b) VALUES('p')"); run(db, "UPDATE h SET b = 'q', secret = NULL WHERE a = 3"); run(db, "UPDATE h SET a = 10 WHERE a = 3"); run(db, "DELETE FROM h WHERE a = 10"); sqlite3_preupdate_hook(db, 0, 0);
    sqlite3_trace_v2(db, 7, traced, 0); sqlite3_stmt *s = prepared(db, "SELECT b FROM h WHERE a > ?"); sqlite3_bind_int(s, 1, 1); while (sqlite3_step(s) == SQLITE_ROW); sqlite3_finalize(s); sqlite3_trace_v2(db, 0, 0, 0);
    int n = 0; sqlite3_progress_handler(db, 100, enough, &n); show(db, "WITH RECURSIVE c(x) AS (SELECT 1 UNION ALL SELECT x + 1 FROM c) SELECT max(x) FROM c"); printf("called %d\n", n); sqlite3_progress_handler(db, 0, 0, 0);
    sqlite3_set_authorizer(db, asked, 0); show(db, "SELECT a, b, secret, abs(-1) AS one FROM h"); show(db, "DELETE FROM h"); run(db, "DELETE FROM log"); sqlite3_set_authorizer(db, 0, 0);
}

static void transactions(void) {
    title("transactions");
    run(db, "CREATE TABLE tx(a)"); printf("auto %d state %d\n", sqlite3_get_autocommit(db), sqlite3_txn_state(db, "main")); run(db, "BEGIN"); printf("begun %d %d", sqlite3_get_autocommit(db), sqlite3_txn_state(db, 0)); run(db, "INSERT INTO tx VALUES(1)"); printf(" written %d\n", sqlite3_txn_state(db, 0));
    run(db, "SAVEPOINT a; INSERT INTO tx VALUES(2); SAVEPOINT b; INSERT INTO tx VALUES(3); ROLLBACK TO b; RELEASE a"); run(db, "BEGIN"); run(db, "RELEASE nobody"); run(db, "COMMIT"); show(db, "SELECT group_concat(a) AS g FROM tx"); run(db, "COMMIT"); printf("auto %d\n", sqlite3_get_autocommit(db));
    sqlite3_db_config(db, SQLITE_DBCONFIG_ENABLE_FKEY, 1, 0); run(db, "CREATE TABLE mother(id INTEGER PRIMARY KEY); CREATE TABLE child(m REFERENCES mother DEFERRABLE INITIALLY DEFERRED)"); run(db, "BEGIN; INSERT INTO child VALUES(5)"); run(db, "COMMIT"); printf("still open %d\n", sqlite3_get_autocommit(db)); run(db, "INSERT INTO mother VALUES(5); COMMIT"); printf("closed %d\n", sqlite3_get_autocommit(db)); int on = 9; sqlite3_db_config(db, SQLITE_DBCONFIG_ENABLE_FKEY, 0, &on); printf("off %d\n", on);
    printf("limit %d", sqlite3_limit(db, SQLITE_LIMIT_VARIABLE_NUMBER, 3) >= 250000); printf(" now %d\n", sqlite3_limit(db, SQLITE_LIMIT_VARIABLE_NUMBER, -1)); run(db, "SELECT ?1, ?2, ?3, ?4"); sqlite3_limit(db, SQLITE_LIMIT_VARIABLE_NUMBER, 500000);
}

static int patient(void *own, int n) { printf("  waits %d\n", n); return n < 2; }
static int logged(void *own, sqlite3 *d, const char *name, int pages) { printf("  log of %s has %d\n", name, pages); return 0; }
static void two(void) {
    title("two connections");
    fresh("two.db"); sqlite3 *a, *b; sqlite3_open(path("two.db"), &a); sqlite3_open(path("two.db"), &b); run(a, "CREATE TABLE t(a); INSERT INTO t VALUES(1)"); run(a, "BEGIN IMMEDIATE; INSERT INTO t VALUES(2)"); show(b, "SELECT count(*) AS n FROM t");
    sqlite3_busy_handler(b, patient, 0); run(b, "INSERT INTO t VALUES(3)"); sqlite3_busy_timeout(b, 5); run(b, "INSERT INTO t VALUES(3)"); printf("code %d %d\n", sqlite3_errcode(b), sqlite3_extended_errcode(b)); run(a, "COMMIT"); show(b, "SELECT count(*) AS n FROM t");
    sqlite3_stmt *s = prepared(b, "SELECT a FROM t"); sqlite3_step(s); run(a, "INSERT INTO t VALUES(4)"); sqlite3_reset(s); run(a, "INSERT INTO t VALUES(4)"); sqlite3_finalize(s);
    show(a, "PRAGMA journal_mode = WAL"); sqlite3_wal_hook(a, logged, 0); run(a, "INSERT INTO t VALUES(5)"); run(b, "BEGIN"); show(b, "SELECT count(*) AS n FROM t"); run(a, "INSERT INTO t VALUES(6)"); show(b, "SELECT count(*) AS n FROM t"); run(b, "INSERT INTO t VALUES(7)"); printf("behind %d\n", sqlite3_extended_errcode(b)); run(b, "COMMIT"); show(b, "SELECT count(*) AS n FROM t");
    int log = -5, done = -5; printf("checkpoint %d", sqlite3_wal_checkpoint_v2(a, 0, SQLITE_CHECKPOINT_TRUNCATE, &log, &done)); printf(" %d %d\n", log, done); unsigned version = 0; printf("control %d %d\n", sqlite3_file_control(a, "main", SQLITE_FCNTL_DATA_VERSION, &version), sqlite3_file_control(a, "main", 9999, 0)); sqlite3_close(b); sqlite3_close(a);
}

static void blobs(void) {
    title("blobs and backups");
    run(db, "CREATE TABLE bl(id INTEGER PRIMARY KEY, x, y INTEGER); INSERT INTO bl VALUES(1, zeroblob(10000), 5), (2, 'text', 6)"); sqlite3_blob *b = 0; printf("open %d", sqlite3_blob_open(db, "main", "bl", "x", 1, 1, &b)); printf(" bytes %d write %d", sqlite3_blob_bytes(b), sqlite3_blob_write(b, "hello", 5, 9000)); char buffer[8] = {0}; printf(" read %d %s, beyond %d\n", sqlite3_blob_read(b, buffer, 5, 9000), buffer, sqlite3_blob_read(b, buffer, 5, 9998));
    printf("reopen %d %d", sqlite3_blob_reopen(b, 2), sqlite3_blob_bytes(b)); sqlite3_blob_read(b, buffer, 4, 0); printf(" %.4s", buffer); run(db, "UPDATE bl SET x = 'other' WHERE id = 2"); printf(" changed %d", sqlite3_blob_read(b, buffer, 4, 0)); printf(" close %d\n", sqlite3_blob_close(b)); show(db, "SELECT substr(x, 9001, 5) = CAST('hello' AS BLOB) AS there FROM bl WHERE id = 1");
    printf("%d", sqlite3_blob_open(db, "main", "bl", "y", 1, 0, &b)); printf(" %s\n", sqlite3_errmsg(db)); printf("%d", sqlite3_blob_open(db, "main", "bl", "x", 7, 0, &b)); printf(" %s\n", sqlite3_errmsg(db)); printf("%d", sqlite3_blob_open(db, "main", "bl", "z", 1, 0, &b)); printf(" %s\n", sqlite3_errmsg(db));
    sqlite3 *to; sqlite3_open(":memory:", &to); sqlite3_backup *k = sqlite3_backup_init(to, "main", db, "main"); printf("backup %d", sqlite3_backup_step(k, 2)); printf(" left %d", sqlite3_backup_remaining(k) == sqlite3_backup_pagecount(k) - 2); printf(" rest %d finish %d\n", sqlite3_backup_step(k, -1), sqlite3_backup_finish(k)); show(to, "SELECT count(*) AS n FROM sqlite_master WHERE type = 'table'"); printf("itself %d %s\n", sqlite3_backup_init(to, "main", to, "main") == 0, sqlite3_errmsg(to));
    sqlite3_int64 n = 0; u8 *all = sqlite3_serialize(to, "main", &n, 0); printf("serialized %d %.15s\n", n > 10000, all); sqlite3_close(to); sqlite3_open(":memory:", &to); printf("back %d\n", sqlite3_deserialize(to, "main", all, n, n, SQLITE_DESERIALIZE_FREEONCLOSE | SQLITE_DESERIALIZE_RESIZEABLE)); show(to, "SELECT id, length(x) AS l FROM bl"); run(to, "INSERT INTO bl(x) VALUES('more')"); show(to, "PRAGMA integrity_check"); sqlite3_close(to);
    const char *type, *collation; int must, key, counts; printf("column %d", sqlite3_table_column_metadata(db, 0, "bl", "id", &type, &collation, &must, &key, &counts)); printf(" %s %s %d %d %d", type, collation, must, key, counts); printf(", none %d", sqlite3_table_column_metadata(db, 0, "bl", "nix", 0, 0, 0, 0, 0)); printf(" %s", sqlite3_errmsg(db)); printf(", table %d %d\n", sqlite3_table_column_metadata(db, 0, "bl", 0, 0, 0, 0, 0, 0), sqlite3_table_column_metadata(db, 0, "none", 0, 0, 0, 0, 0, 0));
}

static int started; static int extension(sqlite3 *d, char **message, void *calls) { started++; return sqlite3_create_function(d, "half", 1, SQLITE_UTF8, 0, half, 0, 0); }
static void texts(void) {
    title("texts and the rest");
    char *m = sqlite3_mprintf("%q|%Q|%w|%Q|%5d|%-5s|%.3f|%c|%lld|%x|%%|%s", "it's", "it's", "a\"b", (char *)0, 42, "ab", 3.14159, 'z', 1234567890123LL, 255, (char *)0); printf("%s\n", m); sqlite3_free(m); char small[8]; printf("%s\n", sqlite3_snprintf(8, small, "%s and more", "long")); m = sqlite3_mprintf("%!.15g %g %e %#o %+d %05d %,d %.2s|%*d", 0.1, 1e100, 12345.678, 8, 5, -42, 1234567, "xyz", 6, 7); printf("%s\n", m); sqlite3_free(m);
    sqlite3_str *s = sqlite3_str_new(db); sqlite3_str_appendall(s, "one"); sqlite3_str_appendchar(s, 3, '.'); sqlite3_str_appendf(s, "%d", 7); printf("%d %s ", sqlite3_str_length(s), sqlite3_str_value(s)); m = sqlite3_str_finish(s); printf("%s\n", m); sqlite3_free(m);
    printf("compare %d %d %d, glob %d %d, like %d %d\n", sqlite3_stricmp("ABC", "abc"), sqlite3_stricmp("a", "B") < 0, sqlite3_strnicmp("abX", "ABy", 2), sqlite3_strglob("*.t?t", "a.txt") == 0, sqlite3_strglob("[a-c]x", "dx") == 0, sqlite3_strlike("a%", "ABC", 0) == 0, sqlite3_strlike("a!%", "a%", '!') == 0);
    printf("keywords %d %d %d, codes %s, %s, %s\n", sqlite3_keyword_check("SELECT", 6), sqlite3_keyword_check("selected", 8), sqlite3_keyword_count() > 100, sqlite3_errstr(5), sqlite3_errstr(19), sqlite3_errstr(101)); void *p = sqlite3_malloc(100); printf("memory %d", sqlite3_msize(p) >= 100); p = sqlite3_realloc(p, 1000); printf(" %d %d\n", sqlite3_msize(p) >= 1000, sqlite3_malloc(0) == 0); sqlite3_free(p);
    sqlite3_mutex *x = sqlite3_mutex_alloc(1); sqlite3_mutex_enter(x); printf("mutex %d\n", sqlite3_mutex_try(x)); sqlite3_mutex_leave(x); sqlite3_mutex_leave(x); sqlite3_mutex_free(x);
    sqlite3 *d; sqlite3_auto_extension((void (*)(void))extension); sqlite3_open(":memory:", &d); show(d, "SELECT half(8) AS h"); sqlite3_cancel_auto_extension((void (*)(void))extension); sqlite3_close(d); sqlite3_open(":memory:", &d); printf("extended %d, not again %d\n", started, sqlite3_exec(d, "SELECT half(8)", 0, 0, 0)); sqlite3_close(d);
    printf("changes: "); run(db, "CREATE TABLE c(a); INSERT INTO c VALUES(1),(2),(3); UPDATE c SET a = a + 1 WHERE a > 1"); printf("%d", sqlite3_changes(db)); run(db, "DELETE FROM c"); printf(" %lld", sqlite3_changes64(db)); sqlite3_set_last_insert_rowid(db, 77); show(db, "SELECT last_insert_rowid() AS r, changes() AS c");
}

int main(void) {
    snprintf(where, sizeof where, "%s", getenv("TMPDIR") ?: "/tmp"); if (where[strlen(where) - 1] == '/') where[strlen(where) - 1] = 0;
    printf("version 3 %d %d, threads %d\n", sqlite3_libversion_number() / 1000000, !strcmp(sqlite3_libversion(), sqlite3_version), sqlite3_threadsafe() != 0);
    opening(); fresh("main.db"); sqlite3_open(path("main.db"), &db); values(); statements(); functions(); hooks(); transactions(); two(); blobs(); texts(); gone = 0; printf("\nclose %d, gone %d\n", sqlite3_close(db), gone); return 0;
}
