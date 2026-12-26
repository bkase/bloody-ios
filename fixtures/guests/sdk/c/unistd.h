#pragma once
#include <_all.h>
_C_BEGIN
int close(int); ssize_t read(int, void *, size_t); ssize_t write(int, const void *, size_t); off_t lseek(int, off_t, int); int unlink(const char *); int rmdir(const char *); char *getcwd(char *, size_t); int chdir(const char *);
int usleep(useconds_t); unsigned sleep(unsigned); pid_t getpid(void); pid_t fork(void); long sysconf(int); int getentropy(void *, size_t);
_C_END
