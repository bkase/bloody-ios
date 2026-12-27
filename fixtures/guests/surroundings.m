// `environ` and `main`'s third argument say what `setenv` and its kin have done.
extern char **environ; char ***_NSGetEnviron(void);
int printf(const char *, ...), setenv(const char *, const char *, int), unsetenv(const char *), putenv(char *), strcmp(const char *, const char *); void *setmode(const char *); unsigned short getmode(const void *, unsigned short); const char *user_from_uid(unsigned, int); char *getenv(const char *);
static void show(char **e) { int n = 0, a = 0, b = 0; for (; e[n]; n++) { if (!strcmp(e[n], "A=1")) a++; if (!strcmp(e[n], "B=2")) b++; } printf("more than two: %d, A: %d, B: %d\n", n > 2, a, b); }
int main(int n, char **v, char **e) {
  show(e); setenv("A", "1", 1); show(environ); setenv("A", "5", 0); putenv("B=2"); show(*_NSGetEnviron()); unsetenv("A"); show(environ);
  const char *m[] = {"755", "u+x", "go-rwx", "a=r", "+w", "u=rw,g=u,o-r", "+X", "nonsense"};
  for (int i = 0; i < 8; i++) { void *x = setmode(m[i]); if (x) printf("%s %o\n", m[i], getmode(x, 0100644)); else printf("%s: no\n", m[i]); }
  printf("%s %s %s\n", user_from_uid(501, 0), user_from_uid(7, 0), user_from_uid(7, 1) ? "named" : "nobody");
  printf("%s %d\n", getenv("B"), getenv("A") == 0);
}
