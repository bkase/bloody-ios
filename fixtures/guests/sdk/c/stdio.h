#pragma once
#include <_all.h>
typedef struct __sFILE FILE;
typedef long long fpos_t;
#define EOF (-1)
#define BUFSIZ 1024
#define FILENAME_MAX 1024
#define FOPEN_MAX 20
#define L_tmpnam 1024
#define TMP_MAX 308915776
#define SEEK_SET 0
#define SEEK_CUR 1
#define SEEK_END 2
#define _IOFBF 0
#define _IOLBF 1
#define _IONBF 2
_C_BEGIN
extern FILE *__stdinp, *__stdoutp, *__stderrp;
#define stdin __stdinp
#define stdout __stdoutp
#define stderr __stderrp
int printf(const char *, ...); int fprintf(FILE *, const char *, ...); int sprintf(char *, const char *, ...); int snprintf(char *, size_t, const char *, ...);
int vprintf(const char *, va_list); int vfprintf(FILE *, const char *, va_list); int vsprintf(char *, const char *, va_list); int vsnprintf(char *, size_t, const char *, va_list);
int asprintf(char **, const char *, ...); int vasprintf(char **, const char *, va_list);
int scanf(const char *, ...); int fscanf(FILE *, const char *, ...); int sscanf(const char *, const char *, ...);
int vscanf(const char *, va_list); int vfscanf(FILE *, const char *, va_list); int vsscanf(const char *, const char *, va_list);
FILE *fopen(const char *, const char *); FILE *freopen(const char *, const char *, FILE *); FILE *fdopen(int, const char *); int fclose(FILE *); int fflush(FILE *); int fileno(FILE *);
size_t fread(void *, size_t, size_t, FILE *); size_t fwrite(const void *, size_t, size_t, FILE *);
int fgetc(FILE *); char *fgets(char *, int, FILE *); int fputc(int, FILE *); int fputs(const char *, FILE *); int getc(FILE *); int putc(int, FILE *); int ungetc(int, FILE *);
int getchar(void); int putchar(int); int puts(const char *); char *gets(char *);
int fseek(FILE *, long, int); int fseeko(FILE *, off_t, int); off_t ftello(FILE *); long ftell(FILE *); void rewind(FILE *); int fgetpos(FILE *, fpos_t *); int fsetpos(FILE *, const fpos_t *);
void clearerr(FILE *); int feof(FILE *); int ferror(FILE *); void perror(const char *); void setbuf(FILE *, char *); int setvbuf(FILE *, char *, int, size_t);
int remove(const char *); int rename(const char *, const char *); FILE *tmpfile(void); char *tmpnam(char *);
_C_END
