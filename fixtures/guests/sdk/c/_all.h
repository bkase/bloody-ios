// C's library as a program for the target platform sees it, as far as LLVM's C++ headers ask for it: written from the C and
// POSIX standards, with the sizes and numbers of Apple's public ABI. For test apps only.
#pragma once
#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/_types/_mbstate_t.h>

#ifdef __cplusplus
#define _C_BEGIN extern "C" {
#define _C_END }
#define _C_NOTHROW noexcept(true)
#else
#define _C_BEGIN
#define _C_END
#define _C_NOTHROW
#endif

typedef long ssize_t;
typedef long long off_t;
typedef int pid_t;
typedef unsigned short mode_t;
typedef unsigned int uid_t, gid_t, useconds_t;
typedef int dev_t;
typedef unsigned short nlink_t;
typedef unsigned long long ino_t;
typedef int blksize_t, suseconds_t;
typedef long long blkcnt_t;
typedef long time_t;
typedef unsigned long clock_t;
typedef int wint_t;
typedef __mbstate_t mbstate_t;
struct _xlocale;
typedef struct _xlocale *locale_t;
struct timespec { time_t tv_sec; long tv_nsec; };
struct timeval { time_t tv_sec; suseconds_t tv_usec; };
