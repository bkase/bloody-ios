#pragma once
typedef int jmp_buf[48];
#ifdef __cplusplus
extern "C" {
#endif
int setjmp(jmp_buf); void longjmp(jmp_buf, int) __attribute__((noreturn));
#ifdef __cplusplus
}
#endif
