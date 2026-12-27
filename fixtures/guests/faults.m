// Handlers for what the CPU refuses: apps try things out like this.
typedef struct { int si_signo, si_errno, si_code, si_pid; unsigned si_uid; int si_status; void *si_addr; } siginfo_t;
struct sigaction { union { void (*handler)(int); void (*sa_sigaction)(int, siginfo_t *, void *); } u; unsigned mask; int sa_flags; };
int sigaction(int, const struct sigaction *, struct sigaction *);
void (*signal(int, void (*)(int)))(int);
int sigsetjmp(int *, int) __attribute__((returns_twice));
void siglongjmp(int *, int) __attribute__((noreturn));
int printf(const char *, ...);
int puts(const char *);
enum { SIGILL = 4, SIGSEGV = 11, SA_SIGINFO = 0x40 };

static int back[49];
static volatile int number;
static void jump_out(int n) { number = n; siglongjmp(back, 1); }

static void *place;
static void with_details(int n, siginfo_t *info, void *context) {
  place = info->si_addr;
  number = n;
  siglongjmp(back, 2);
}

int main(void) {
  signal(SIGILL, jump_out);
  for (int i = 0; i < 3; i++) {
    if (sigsetjmp(back, 1) == 0) {
      __asm__ volatile(".inst 0");
      puts("not refused");
    } else {
      printf("refused with %d\n", number);
    }
  }
  struct sigaction a = {{0}}, old;
  a.u.sa_sigaction = with_details;
  a.sa_flags = SA_SIGINFO;
  sigaction(SIGSEGV, &a, &old);
  if (sigsetjmp(back, 1) == 0) {
    *(volatile int *)0x40 = 1;
  } else {
    printf("%d at %p\n", number, place);
  }
  signal(SIGILL, 0);
  puts("done");
  return 0;
}
