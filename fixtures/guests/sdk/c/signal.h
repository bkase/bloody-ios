#pragma once
#include <_all.h>
typedef int sig_atomic_t;
#define SIGABRT 6
#define SIGFPE 8
#define SIGILL 4
#define SIGINT 2
#define SIGSEGV 11
#define SIGTERM 15
#define SIG_DFL ((void (*)(int))0)
#define SIG_IGN ((void (*)(int))1)
#define SIG_ERR ((void (*)(int))-1)
_C_BEGIN
void (*signal(int, void (*)(int)))(int); int raise(int);
_C_END
