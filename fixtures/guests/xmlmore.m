// links: xml2.2
// libxml2 over pages nobody would write, made by chance. Expected is what Linux's own library prints: see xml.m.
#include <stddef.h>
int printf(const char *, ...); size_t strlen(const char *);
void *htmlReadMemory(const char *, int, const char *, const char *, int), *xmlBufferCreate(void); void xmlFreeDoc(void *), xmlBufferFree(void *);
const unsigned char *xmlBufferContent(void *); int xmlNodeDump(void *, void *, void *, int, int), htmlNodeDump(void *, void *, void *);
typedef struct Node { void *own; int type; const char *name; struct Node *children, *last, *parent, *next; } Node;
static unsigned seed = 7; static unsigned dice(unsigned n) { seed = seed * 1103515245 + 12345; return (seed >> 16) % n; }
static const char *TAGS[] = {"p", "p", "div", "div", "b", "i", "a", "span", "ul", "li", "ol", "table", "tr", "td", "th", "tbody", "h1", "h2", "br", "img", "form", "input", "select", "option", "dl", "dt", "dd", "pre", "head", "body", "html", "title", "meta", "link", "font", "center", "hr", "blockquote", "section", "button", "label", "textarea", "thead", "caption", "em", "strong"};
static char out[4096]; static int n; static void put(const char *s) { while (*s) out[n++] = *s++; }
int main(void) {
    for (int k = 0; k < 400; k++) {
        n = 0; int m = 2 + dice(14);
        for (int i = 0; i < m; i++) switch (dice(9)) {
            case 0: case 1: case 2: case 3: put("<"); put(TAGS[dice(sizeof TAGS / sizeof *TAGS)]); if (!dice(4)) put(" id=x"); if (!dice(12)) put("/"); put(">"); break;
            case 4: case 5: put("</"); put(TAGS[dice(sizeof TAGS / sizeof *TAGS)]); put(">"); break;
            case 6: put("text"); break; case 7: put(dice(2) ? " " : "\n"); break; case 8: put(dice(3) ? "w" : "<!--c-->"); break;
        }
        out[n] = 0;
        Node *d = htmlReadMemory(out, n, NULL, "UTF-8", 1 | 4 | 32 | 64);
        printf("%d %s\n", k, out); if (!d) { printf("  none\n"); continue; }
        for (Node *c = d->children; c; c = c->next) { void *b = xmlBufferCreate(); xmlNodeDump(b, d, c, 0, 0); printf("  %s\n", xmlBufferContent(b)); xmlBufferFree(b); b = xmlBufferCreate(); htmlNodeDump(b, d, c); printf("  %s\n", xmlBufferContent(b)); xmlBufferFree(b); }
        xmlFreeDoc(d);
    }
    return 0;
}
