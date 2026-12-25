// SQLite's C interface as https://sqlite.org/c3ref/intro.html documents it, as much as the test apps use.
#ifdef __cplusplus
extern "C" {
#endif
typedef struct sqlite3 sqlite3; typedef struct sqlite3_stmt sqlite3_stmt; typedef struct sqlite3_value sqlite3_value; typedef struct sqlite3_context sqlite3_context;
typedef struct sqlite3_blob sqlite3_blob; typedef struct sqlite3_backup sqlite3_backup; typedef struct sqlite3_mutex sqlite3_mutex; typedef struct sqlite3_str sqlite3_str;
typedef struct sqlite3_snapshot { unsigned char hidden[48]; } sqlite3_snapshot;
typedef long long sqlite3_int64; typedef unsigned long long sqlite3_uint64;
typedef void (*sqlite3_destructor_type)(void *);
#define SQLITE_STATIC ((sqlite3_destructor_type)0)
#define SQLITE_TRANSIENT ((sqlite3_destructor_type)-1)

enum { SQLITE_OK, SQLITE_ERROR, SQLITE_INTERNAL, SQLITE_PERM, SQLITE_ABORT, SQLITE_BUSY, SQLITE_LOCKED, SQLITE_NOMEM, SQLITE_READONLY, SQLITE_INTERRUPT, SQLITE_IOERR, SQLITE_CORRUPT, SQLITE_NOTFOUND, SQLITE_FULL,
       SQLITE_CANTOPEN, SQLITE_PROTOCOL, SQLITE_EMPTY, SQLITE_SCHEMA, SQLITE_TOOBIG, SQLITE_CONSTRAINT, SQLITE_MISMATCH, SQLITE_MISUSE, SQLITE_NOLFS, SQLITE_AUTH, SQLITE_FORMAT, SQLITE_RANGE, SQLITE_NOTADB,
       SQLITE_ROW = 100, SQLITE_DONE };
enum { SQLITE_INTEGER = 1, SQLITE_FLOAT, SQLITE_TEXT, SQLITE_BLOB, SQLITE_NULL };
enum { SQLITE_UTF8 = 1, SQLITE_UTF16LE, SQLITE_UTF16BE, SQLITE_UTF16, SQLITE_ANY, SQLITE_DETERMINISTIC = 0x800, SQLITE_DIRECTONLY = 0x80000, SQLITE_SUBTYPE = 0x100000, SQLITE_INNOCUOUS = 0x200000 };
enum { SQLITE_OPEN_READONLY = 1, SQLITE_OPEN_READWRITE = 2, SQLITE_OPEN_CREATE = 4, SQLITE_OPEN_URI = 0x40, SQLITE_OPEN_MEMORY = 0x80, SQLITE_OPEN_NOMUTEX = 0x8000, SQLITE_OPEN_FULLMUTEX = 0x10000 };
enum { SQLITE_DENY = 1, SQLITE_IGNORE, SQLITE_DELETE = 9, SQLITE_INSERT = 18, SQLITE_READ = 20, SQLITE_SELECT = 21, SQLITE_TRANSACTION = 22, SQLITE_UPDATE = 23, SQLITE_FUNCTION = 31, SQLITE_CREATE_TABLE = 2, SQLITE_DROP_TABLE = 11 };
enum { SQLITE_TRACE_STMT = 1, SQLITE_TRACE_PROFILE = 2, SQLITE_TRACE_ROW = 4, SQLITE_TRACE_CLOSE = 8 };
enum { SQLITE_LIMIT_LENGTH, SQLITE_LIMIT_SQL_LENGTH, SQLITE_LIMIT_COLUMN, SQLITE_LIMIT_VARIABLE_NUMBER = 9 };
enum { SQLITE_CHECKPOINT_PASSIVE, SQLITE_CHECKPOINT_FULL, SQLITE_CHECKPOINT_RESTART, SQLITE_CHECKPOINT_TRUNCATE };
enum { SQLITE_PREPARE_PERSISTENT = 1, SQLITE_DBCONFIG_ENABLE_FKEY = 1002, SQLITE_DBCONFIG_DEFENSIVE = 1010, SQLITE_DBCONFIG_DQS_DML = 1013, SQLITE_DBCONFIG_DQS_DDL = 1014 };
enum { SQLITE_DESERIALIZE_FREEONCLOSE = 1, SQLITE_DESERIALIZE_RESIZEABLE = 2, SQLITE_DESERIALIZE_READONLY = 4, SQLITE_SERIALIZE_NOCOPY = 1, SQLITE_FCNTL_PERSIST_WAL = 10, SQLITE_FCNTL_VFSNAME = 12, SQLITE_FCNTL_DATA_VERSION = 35 };

extern const char sqlite3_version[]; extern char *sqlite3_temp_directory;
const char *sqlite3_libversion(void); int sqlite3_libversion_number(void); const char *sqlite3_sourceid(void); int sqlite3_threadsafe(void); int sqlite3_compileoption_used(const char *); const char *sqlite3_compileoption_get(int);
int sqlite3_initialize(void); int sqlite3_shutdown(void); int sqlite3_config(int, ...); int sqlite3_db_config(sqlite3 *, int, ...); int sqlite3_limit(sqlite3 *, int, int);
int sqlite3_open(const char *, sqlite3 **); int sqlite3_open_v2(const char *, sqlite3 **, int, const char *); int sqlite3_open16(const void *, sqlite3 **); int sqlite3_close(sqlite3 *); int sqlite3_close_v2(sqlite3 *);
int sqlite3_exec(sqlite3 *, const char *, int (*)(void *, int, char **, char **), void *, char **); int sqlite3_get_table(sqlite3 *, const char *, char ***, int *, int *, char **); void sqlite3_free_table(char **);
int sqlite3_errcode(sqlite3 *); int sqlite3_extended_errcode(sqlite3 *); const char *sqlite3_errmsg(sqlite3 *); const void *sqlite3_errmsg16(sqlite3 *); const char *sqlite3_errstr(int); int sqlite3_error_offset(sqlite3 *); int sqlite3_extended_result_codes(sqlite3 *, int);
int sqlite3_prepare(sqlite3 *, const char *, int, sqlite3_stmt **, const char **); int sqlite3_prepare_v2(sqlite3 *, const char *, int, sqlite3_stmt **, const char **); int sqlite3_prepare_v3(sqlite3 *, const char *, int, unsigned, sqlite3_stmt **, const char **);
int sqlite3_prepare16_v2(sqlite3 *, const void *, int, sqlite3_stmt **, const void **); int sqlite3_step(sqlite3_stmt *); int sqlite3_reset(sqlite3_stmt *); int sqlite3_clear_bindings(sqlite3_stmt *); int sqlite3_finalize(sqlite3_stmt *);
const char *sqlite3_sql(sqlite3_stmt *); char *sqlite3_expanded_sql(sqlite3_stmt *); const char *sqlite3_normalized_sql(sqlite3_stmt *); int sqlite3_stmt_readonly(sqlite3_stmt *); int sqlite3_stmt_busy(sqlite3_stmt *); int sqlite3_stmt_isexplain(sqlite3_stmt *);
sqlite3_stmt *sqlite3_next_stmt(sqlite3 *, sqlite3_stmt *); sqlite3 *sqlite3_db_handle(sqlite3_stmt *); int sqlite3_stmt_status(sqlite3_stmt *, int, int); int sqlite3_complete(const char *);
int sqlite3_bind_null(sqlite3_stmt *, int); int sqlite3_bind_int(sqlite3_stmt *, int, int); int sqlite3_bind_int64(sqlite3_stmt *, int, sqlite3_int64); int sqlite3_bind_double(sqlite3_stmt *, int, double);
int sqlite3_bind_text(sqlite3_stmt *, int, const char *, int, void (*)(void *)); int sqlite3_bind_text64(sqlite3_stmt *, int, const char *, sqlite3_uint64, void (*)(void *), unsigned char); int sqlite3_bind_text16(sqlite3_stmt *, int, const void *, int, void (*)(void *));
int sqlite3_bind_blob(sqlite3_stmt *, int, const void *, int, void (*)(void *)); int sqlite3_bind_blob64(sqlite3_stmt *, int, const void *, sqlite3_uint64, void (*)(void *)); int sqlite3_bind_zeroblob(sqlite3_stmt *, int, int); int sqlite3_bind_zeroblob64(sqlite3_stmt *, int, sqlite3_uint64);
int sqlite3_bind_value(sqlite3_stmt *, int, const sqlite3_value *); int sqlite3_bind_pointer(sqlite3_stmt *, int, void *, const char *, void (*)(void *)); int sqlite3_bind_parameter_count(sqlite3_stmt *); int sqlite3_bind_parameter_index(sqlite3_stmt *, const char *); const char *sqlite3_bind_parameter_name(sqlite3_stmt *, int);
int sqlite3_column_count(sqlite3_stmt *); int sqlite3_data_count(sqlite3_stmt *); const char *sqlite3_column_name(sqlite3_stmt *, int); const void *sqlite3_column_name16(sqlite3_stmt *, int); const char *sqlite3_column_decltype(sqlite3_stmt *, int);
const char *sqlite3_column_database_name(sqlite3_stmt *, int); const char *sqlite3_column_table_name(sqlite3_stmt *, int); const char *sqlite3_column_origin_name(sqlite3_stmt *, int);
int sqlite3_column_type(sqlite3_stmt *, int); int sqlite3_column_int(sqlite3_stmt *, int); sqlite3_int64 sqlite3_column_int64(sqlite3_stmt *, int); double sqlite3_column_double(sqlite3_stmt *, int); const unsigned char *sqlite3_column_text(sqlite3_stmt *, int);
const void *sqlite3_column_text16(sqlite3_stmt *, int); const void *sqlite3_column_blob(sqlite3_stmt *, int); int sqlite3_column_bytes(sqlite3_stmt *, int); int sqlite3_column_bytes16(sqlite3_stmt *, int); sqlite3_value *sqlite3_column_value(sqlite3_stmt *, int);
sqlite3_int64 sqlite3_last_insert_rowid(sqlite3 *); void sqlite3_set_last_insert_rowid(sqlite3 *, sqlite3_int64); int sqlite3_changes(sqlite3 *); sqlite3_int64 sqlite3_changes64(sqlite3 *); int sqlite3_total_changes(sqlite3 *); int sqlite3_get_autocommit(sqlite3 *); int sqlite3_txn_state(sqlite3 *, const char *);
int sqlite3_busy_timeout(sqlite3 *, int); int sqlite3_busy_handler(sqlite3 *, int (*)(void *, int), void *); void sqlite3_interrupt(sqlite3 *); int sqlite3_is_interrupted(sqlite3 *); void sqlite3_progress_handler(sqlite3 *, int, int (*)(void *), void *); int sqlite3_set_authorizer(sqlite3 *, int (*)(void *, int, const char *, const char *, const char *, const char *), void *);
int sqlite3_create_function(sqlite3 *, const char *, int, int, void *, void (*)(sqlite3_context *, int, sqlite3_value **), void (*)(sqlite3_context *, int, sqlite3_value **), void (*)(sqlite3_context *));
int sqlite3_create_function_v2(sqlite3 *, const char *, int, int, void *, void (*)(sqlite3_context *, int, sqlite3_value **), void (*)(sqlite3_context *, int, sqlite3_value **), void (*)(sqlite3_context *), void (*)(void *));
int sqlite3_create_window_function(sqlite3 *, const char *, int, int, void *, void (*)(sqlite3_context *, int, sqlite3_value **), void (*)(sqlite3_context *), void (*)(sqlite3_context *), void (*)(sqlite3_context *, int, sqlite3_value **), void (*)(void *));
int sqlite3_create_collation(sqlite3 *, const char *, int, void *, int (*)(void *, int, const void *, int, const void *)); int sqlite3_create_collation_v2(sqlite3 *, const char *, int, void *, int (*)(void *, int, const void *, int, const void *), void (*)(void *)); int sqlite3_collation_needed(sqlite3 *, void *, void (*)(void *, sqlite3 *, int, const char *));
int sqlite3_value_type(sqlite3_value *); int sqlite3_value_numeric_type(sqlite3_value *); int sqlite3_value_int(sqlite3_value *); sqlite3_int64 sqlite3_value_int64(sqlite3_value *); double sqlite3_value_double(sqlite3_value *); const unsigned char *sqlite3_value_text(sqlite3_value *); const void *sqlite3_value_text16(sqlite3_value *);
const void *sqlite3_value_blob(sqlite3_value *); int sqlite3_value_bytes(sqlite3_value *); int sqlite3_value_bytes16(sqlite3_value *); unsigned sqlite3_value_subtype(sqlite3_value *); void *sqlite3_value_pointer(sqlite3_value *, const char *); int sqlite3_value_nochange(sqlite3_value *); int sqlite3_value_frombind(sqlite3_value *); sqlite3_value *sqlite3_value_dup(const sqlite3_value *); void sqlite3_value_free(sqlite3_value *);
void sqlite3_result_null(sqlite3_context *); void sqlite3_result_int(sqlite3_context *, int); void sqlite3_result_int64(sqlite3_context *, sqlite3_int64); void sqlite3_result_double(sqlite3_context *, double); void sqlite3_result_text(sqlite3_context *, const char *, int, void (*)(void *)); void sqlite3_result_text16(sqlite3_context *, const void *, int, void (*)(void *));
void sqlite3_result_blob(sqlite3_context *, const void *, int, void (*)(void *)); void sqlite3_result_zeroblob(sqlite3_context *, int); void sqlite3_result_value(sqlite3_context *, sqlite3_value *); void sqlite3_result_pointer(sqlite3_context *, void *, const char *, void (*)(void *)); void sqlite3_result_subtype(sqlite3_context *, unsigned);
void sqlite3_result_error(sqlite3_context *, const char *, int); void sqlite3_result_error_code(sqlite3_context *, int); void sqlite3_result_error_toobig(sqlite3_context *);
void *sqlite3_user_data(sqlite3_context *); sqlite3 *sqlite3_context_db_handle(sqlite3_context *); void *sqlite3_aggregate_context(sqlite3_context *, int); void *sqlite3_get_auxdata(sqlite3_context *, int); void sqlite3_set_auxdata(sqlite3_context *, int, void *, void (*)(void *));
void *sqlite3_update_hook(sqlite3 *, void (*)(void *, int, const char *, const char *, sqlite3_int64), void *); void *sqlite3_commit_hook(sqlite3 *, int (*)(void *), void *); void *sqlite3_rollback_hook(sqlite3 *, void (*)(void *), void *); void *sqlite3_wal_hook(sqlite3 *, int (*)(void *, sqlite3 *, const char *, int), void *);
void *sqlite3_preupdate_hook(sqlite3 *, void (*)(void *, sqlite3 *, int, const char *, const char *, sqlite3_int64, sqlite3_int64), void *); int sqlite3_preupdate_old(sqlite3 *, int, sqlite3_value **); int sqlite3_preupdate_new(sqlite3 *, int, sqlite3_value **); int sqlite3_preupdate_count(sqlite3 *); int sqlite3_preupdate_depth(sqlite3 *);
int sqlite3_trace_v2(sqlite3 *, unsigned, int (*)(unsigned, void *, void *, void *), void *); int sqlite3_wal_checkpoint_v2(sqlite3 *, const char *, int, int *, int *); int sqlite3_wal_autocheckpoint(sqlite3 *, int);
sqlite3_backup *sqlite3_backup_init(sqlite3 *, const char *, sqlite3 *, const char *); int sqlite3_backup_step(sqlite3_backup *, int); int sqlite3_backup_finish(sqlite3_backup *); int sqlite3_backup_remaining(sqlite3_backup *); int sqlite3_backup_pagecount(sqlite3_backup *);
int sqlite3_blob_open(sqlite3 *, const char *, const char *, const char *, sqlite3_int64, int, sqlite3_blob **); int sqlite3_blob_reopen(sqlite3_blob *, sqlite3_int64); int sqlite3_blob_close(sqlite3_blob *); int sqlite3_blob_bytes(sqlite3_blob *); int sqlite3_blob_read(sqlite3_blob *, void *, int, int); int sqlite3_blob_write(sqlite3_blob *, const void *, int, int);
unsigned char *sqlite3_serialize(sqlite3 *, const char *, sqlite3_int64 *, unsigned); int sqlite3_deserialize(sqlite3 *, const char *, unsigned char *, sqlite3_int64, sqlite3_int64, unsigned);
int sqlite3_table_column_metadata(sqlite3 *, const char *, const char *, const char *, char const **, char const **, int *, int *, int *); const char *sqlite3_db_filename(sqlite3 *, const char *); int sqlite3_db_readonly(sqlite3 *, const char *); const char *sqlite3_db_name(sqlite3 *, int); int sqlite3_file_control(sqlite3 *, const char *, int, void *);
int sqlite3_snapshot_get(sqlite3 *, const char *, sqlite3_snapshot **); int sqlite3_snapshot_open(sqlite3 *, const char *, sqlite3_snapshot *); void sqlite3_snapshot_free(sqlite3_snapshot *); int sqlite3_snapshot_cmp(sqlite3_snapshot *, sqlite3_snapshot *);
void *sqlite3_malloc(int); void *sqlite3_malloc64(sqlite3_uint64); void *sqlite3_realloc(void *, int); void sqlite3_free(void *); sqlite3_uint64 sqlite3_msize(void *); void sqlite3_randomness(int, void *); int sqlite3_sleep(int);
sqlite3_mutex *sqlite3_mutex_alloc(int); void sqlite3_mutex_free(sqlite3_mutex *); void sqlite3_mutex_enter(sqlite3_mutex *); int sqlite3_mutex_try(sqlite3_mutex *); void sqlite3_mutex_leave(sqlite3_mutex *); sqlite3_mutex *sqlite3_db_mutex(sqlite3 *);
char *sqlite3_mprintf(const char *, ...); char *sqlite3_snprintf(int, char *, const char *, ...); void sqlite3_log(int, const char *, ...); int sqlite3_stricmp(const char *, const char *); int sqlite3_strnicmp(const char *, const char *, int); int sqlite3_strglob(const char *, const char *); int sqlite3_strlike(const char *, const char *, unsigned);
sqlite3_str *sqlite3_str_new(sqlite3 *); char *sqlite3_str_finish(sqlite3_str *); void sqlite3_str_appendf(sqlite3_str *, const char *, ...); void sqlite3_str_appendall(sqlite3_str *, const char *); void sqlite3_str_appendchar(sqlite3_str *, int, char); int sqlite3_str_length(sqlite3_str *); char *sqlite3_str_value(sqlite3_str *);
int sqlite3_keyword_count(void); int sqlite3_keyword_name(int, const char **, int *); int sqlite3_keyword_check(const char *, int); int sqlite3_auto_extension(void (*)(void)); int sqlite3_cancel_auto_extension(void (*)(void)); const char *sqlite3_uri_parameter(const char *, const char *); int sqlite3_uri_boolean(const char *, const char *, int);

// Virtual tables: https://sqlite.org/vtab.html
typedef struct sqlite3_module sqlite3_module;
typedef struct sqlite3_vtab { const sqlite3_module *pModule; int nRef; char *zErrMsg; } sqlite3_vtab;
typedef struct sqlite3_vtab_cursor { sqlite3_vtab *pVtab; } sqlite3_vtab_cursor;
typedef struct sqlite3_index_info {
    int nConstraint; struct sqlite3_index_constraint { int iColumn; unsigned char op, usable; int iTermOffset; } *aConstraint;
    int nOrderBy; struct sqlite3_index_orderby { int iColumn; unsigned char desc; } *aOrderBy;
    struct sqlite3_index_constraint_usage { int argvIndex; unsigned char omit; } *aConstraintUsage;
    int idxNum; char *idxStr; int needToFreeIdxStr, orderByConsumed; double estimatedCost; sqlite3_int64 estimatedRows; int idxFlags; sqlite3_uint64 colUsed;
} sqlite3_index_info;
struct sqlite3_module {
    int iVersion;
    int (*xCreate)(sqlite3 *, void *, int, const char *const *, sqlite3_vtab **, char **); int (*xConnect)(sqlite3 *, void *, int, const char *const *, sqlite3_vtab **, char **);
    int (*xBestIndex)(sqlite3_vtab *, sqlite3_index_info *); int (*xDisconnect)(sqlite3_vtab *); int (*xDestroy)(sqlite3_vtab *); int (*xOpen)(sqlite3_vtab *, sqlite3_vtab_cursor **); int (*xClose)(sqlite3_vtab_cursor *);
    int (*xFilter)(sqlite3_vtab_cursor *, int, const char *, int, sqlite3_value **); int (*xNext)(sqlite3_vtab_cursor *); int (*xEof)(sqlite3_vtab_cursor *); int (*xColumn)(sqlite3_vtab_cursor *, sqlite3_context *, int); int (*xRowid)(sqlite3_vtab_cursor *, sqlite3_int64 *);
    int (*xUpdate)(sqlite3_vtab *, int, sqlite3_value **, sqlite3_int64 *); int (*xBegin)(sqlite3_vtab *); int (*xSync)(sqlite3_vtab *); int (*xCommit)(sqlite3_vtab *); int (*xRollback)(sqlite3_vtab *);
    int (*xFindFunction)(sqlite3_vtab *, int, const char *, void (**)(sqlite3_context *, int, sqlite3_value **), void **); int (*xRename)(sqlite3_vtab *, const char *);
    int (*xSavepoint)(sqlite3_vtab *, int); int (*xRelease)(sqlite3_vtab *, int); int (*xRollbackTo)(sqlite3_vtab *, int); int (*xShadowName)(const char *);
};
int sqlite3_create_module(sqlite3 *, const char *, const sqlite3_module *, void *); int sqlite3_create_module_v2(sqlite3 *, const char *, const sqlite3_module *, void *, void (*)(void *)); int sqlite3_declare_vtab(sqlite3 *, const char *); int sqlite3_vtab_config(sqlite3 *, int, ...); int sqlite3_vtab_on_conflict(sqlite3 *);
const char *sqlite3_vtab_collation(sqlite3_index_info *, int); int sqlite3_vtab_nochange(sqlite3_context *); int sqlite3_overload_function(sqlite3 *, const char *, int); int sqlite3_vtab_distinct(sqlite3_index_info *); int sqlite3_vtab_in(sqlite3_index_info *, int, int); int sqlite3_vtab_in_first(sqlite3_value *, sqlite3_value **); int sqlite3_vtab_in_next(sqlite3_value *, sqlite3_value **); int sqlite3_vtab_rhs_value(sqlite3_index_info *, int, sqlite3_value **);
#ifdef __cplusplus
}
#endif
