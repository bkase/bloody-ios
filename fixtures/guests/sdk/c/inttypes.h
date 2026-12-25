#pragma once
#include <stdint.h>
typedef struct { intmax_t quot, rem; } imaxdiv_t;
#define PRId8 "hhd"
#define PRId32 "d"
#define PRId64 "lld"
#define PRIu32 "u"
#define PRIu64 "llu"
#define PRIx32 "x"
#define PRIx64 "llx"
#ifdef __cplusplus
extern "C" {
#endif
intmax_t imaxabs(intmax_t); imaxdiv_t imaxdiv(intmax_t, intmax_t); intmax_t strtoimax(const char *, char **, int); uintmax_t strtoumax(const char *, char **, int);
intmax_t wcstoimax(const wchar_t *, wchar_t **, int); uintmax_t wcstoumax(const wchar_t *, wchar_t **, int);
#ifdef __cplusplus
}
#endif
