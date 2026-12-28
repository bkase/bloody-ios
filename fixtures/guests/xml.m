// links: xml2.2
// libxml2: trees, pages, XPath, writing, readers, parsers that tell what they find. It is the same library everywhere:
// what is expected is what Linux's own prints: `gcc -x c xml.m -l:libxml2.so.2`.
#include <stddef.h>
int printf(const char *, ...); size_t strlen(const char *); void *memset(void *, int, size_t); char *strstr(const char *, const char *);
typedef unsigned char C;
typedef struct Node Node; typedef struct Ns Ns;
struct Ns { Ns *next; int type; const C *href, *prefix; void *own; Node *context; };
struct Node { void *own; int type; const C *name; Node *children, *last, *parent, *next, *prev, *doc; Ns *ns; C *content; Node *properties; void *psvi; Ns *nsDef; unsigned short line, extra; };
typedef struct { int nr, max; Node **tab; } Set;
typedef struct { int type; Set *set; int truth; double number; C *text; } Answer;
typedef struct { Node *doc, *node; } Context;
typedef struct { int domain, code; char *message; } Error;
Node *xmlReadMemory(const char *, int, const char *, const char *, int), *htmlReadMemory(const char *, int, const char *, const char *, int);
void xmlFreeDoc(Node *), xmlFreeNode(Node *), xmlUnlinkNode(Node *); extern void (*xmlFree)(void *);
Node *xmlDocGetRootElement(Node *), *xmlNewNode(Ns *, const C *), *xmlCopyNode(Node *, int), *xmlAddChild(Node *, Node *), *xmlAddNextSibling(Node *, Node *), *xmlAddPrevSibling(Node *, Node *), *xmlNewText(const C *), *xmlNewChild(Node *, Ns *, const C *, const C *);
Node *xmlFirstElementChild(Node *), *xmlNextElementSibling(Node *), *xmlPreviousElementSibling(Node *), *xmlNewDoc(const C *), *xmlDocSetRootElement(Node *, Node *);
C *xmlGetProp(Node *, const C *), *xmlGetNsProp(Node *, const C *, const C *), *xmlNodeGetContent(Node *), *xmlGetNodePath(Node *), *xmlEncodeSpecialChars(Node *, const C *);
Node *xmlSetProp(Node *, const C *, const C *); int xmlUnsetProp(Node *, const C *); void xmlNodeSetContent(Node *, const C *), xmlNodeSetName(Node *, const C *); long xmlGetLineNo(Node *);
Ns *xmlNewNs(Node *, const C *, const C *), **xmlGetNsList(Node *, Node *), *xmlSearchNs(Node *, Node *, const C *);
void *xmlBufferCreate(void); const C *xmlBufferContent(void *); void xmlBufferFree(void *); int xmlNodeDump(void *, Node *, Node *, int, int), htmlNodeDump(void *, Node *, Node *);
void xmlDocDumpMemory(Node *, C **, int *), xmlDocDumpFormatMemory(Node *, C **, int *, int), htmlDocDumpMemory(Node *, C **, int *);
void *xmlOutputBufferCreateBuffer(void *, void *); int xmlOutputBufferClose(void *); void htmlDocContentDumpOutput(void *, Node *, const char *);
Context *xmlXPathNewContext(Node *); void xmlXPathFreeContext(Context *), xmlXPathFreeObject(Answer *); Answer *xmlXPathEvalExpression(const C *, Context *); int xmlXPathRegisterNs(Context *, const C *, const C *);
int xmlStrcmp(const C *, const C *), xmlStrcasecmp(const C *, const C *), xmlStrEqual(const C *, const C *), xmlStrlen(const C *);
Error *xmlGetLastError(void); void xmlResetLastError(void);
void *xmlReaderForMemory(const char *, int, const char *, const char *, int); int xmlTextReaderRead(void *), xmlTextReaderNodeType(void *), xmlTextReaderDepth(void *), xmlTextReaderIsEmptyElement(void *), xmlTextReaderMoveToNextAttribute(void *); const C *xmlTextReaderConstName(void *), *xmlTextReaderConstValue(void *), *xmlTextReaderConstNamespaceUri(void *); void xmlFreeTextReader(void *);
typedef struct { void *f[27]; unsigned initialized; void *own; void *startNs, *endNs, *error; } Sax;
void *xmlCreatePushParserCtxt(Sax *, void *, const char *, int, const char *); int xmlParseChunk(void *, const char *, int, int); void xmlFreeParserCtxt(void *);
#define S(x) ((const C *)(x))
enum { RECOVER = 1, NOERR = 32 | 64 };

static void walk(Node *n, int deep) {
    for (; n; n = n->next) {
        printf("%*s%d %s", deep * 2, "", n->type, n->name ? (const char *)n->name : "-");
        if (n->type == 14) { printf("\n"); continue; }
        if (n->type == 1) {
            if (n->ns) printf(" {%s|%s}", n->ns->prefix ? (const char *)n->ns->prefix : "", n->ns->href);
            for (Node *a = n->properties; a; a = a->next) { C *v = xmlNodeGetContent(a); printf(" %s%s=%s", a->ns ? "+" : "", a->name, v ? (const char *)v : "-"); xmlFree(v); }
            printf("\n"); walk(n->children, deep + 1);
        } else printf(" [%s]\n", n->content ? (const char *)n->content : "-");
    }
}
static void page(const char *s) {
    Node *d = htmlReadMemory(s, strlen(s), NULL, "UTF-8", RECOVER | NOERR);
    printf("== %s\n", s); if (!d) { printf("none\n"); return; }
    walk(d->children, 0);
    C *t; int n; htmlDocDumpMemory(d, &t, &n); printf("%d %s", n, t); xmlFree(t); xmlFreeDoc(d);
}
static void ask(Context *c, const char *q) {
    Answer *a = xmlXPathEvalExpression(S(q), c);
    printf("%s ->", q); if (!a) { printf(" nothing\n"); return; }
    if (a->type == 1) { printf(" %d:", a->set ? a->set->nr : 0); for (int i = 0; a->set && i < a->set->nr; i++) { C *t = xmlNodeGetContent(a->set->tab[i]), *p = xmlGetNodePath(a->set->tab[i]); printf(" %s(%s)", p, t); xmlFree(t); xmlFree(p); } }
    if (a->type == 2) printf(" %s", a->truth ? "true" : "false");
    if (a->type == 3) printf(" %g", a->number);
    if (a->type == 4) printf(" '%s'", a->text);
    printf("\n"); xmlXPathFreeObject(a);
}
static void show(Node *d, Node *n, int format) { void *b = xmlBufferCreate(); int k = xmlNodeDump(b, d, n, 0, format); printf("%d %s\n", k, xmlBufferContent(b)); xmlBufferFree(b); }

static const char *XML = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<!DOCTYPE shop [<!ENTITY who \"Ann &amp; Bob\">]>\n<!-- top -->\n<shop xmlns=\"urn:s\" xmlns:x=\"urn:x\" open=\"yes\">\n  <item id=\"1\" x:kind='a&lt;b'>One &who; &#233;</item>\n  <item id=\"2\"><![CDATA[a<b]]><b/>tail</item>\n  <x:item xml:lang=\"en\"/>\n  <?go now?>\n</shop>";
static void trees(void) {
    Node *d = xmlReadMemory(XML, strlen(XML), "shop.xml", NULL, 2 | NOERR);
    walk(d->children, 0);
    Node *r = xmlDocGetRootElement(d), *i = xmlFirstElementChild(r), *j = xmlNextElementSibling(i);
    printf("%s %s line %ld %ld\n", i->name, j->name, xmlGetLineNo(i), xmlGetLineNo(j));
    C *t = xmlGetProp(i, S("id")), *u = xmlGetNsProp(i, S("kind"), S("urn:x")), *v = xmlNodeGetContent(j); printf("%s %s %s\n", t, u, v); xmlFree(t); xmlFree(u); xmlFree(v);
    C *m; int n; xmlDocDumpMemory(d, &m, &n); printf("%d %s", n, m); xmlFree(m);
    Node *copy = xmlCopyNode(i, 1); xmlSetProp(copy, S("id"), S("3 \"q\"")); xmlNodeSetContent(copy, S("a &amp; b")); xmlAddNextSibling(j, copy); xmlNodeSetName(copy, S("thing"));
    Node *e = xmlNewNode(NULL, S("new")); xmlAddChild(e, xmlNewText(S("x < y"))); xmlAddChild(e, xmlNewText(S(" & z"))); xmlAddPrevSibling(i, e); xmlUnsetProp(i, S("id"));
    show(d, r, 0); printf("before: %s\n", xmlPreviousElementSibling(copy)->name);
    xmlUnlinkNode(j); xmlFreeNode(j); show(d, r, 1);
    Ns **l = xmlGetNsList(d, i); for (int k = 0; l && l[k]; k++) printf("ns %s=%s\n", l[k]->prefix ? (const char *)l[k]->prefix : "", l[k]->href); xmlFree(l);
    xmlFreeDoc(d);
    d = xmlNewDoc(S("1.0")); r = xmlNewNode(NULL, S("a")); xmlDocSetRootElement(d, r); Ns *ns = xmlNewNs(r, S("urn:n"), S("n"));
    Node *b = xmlNewChild(r, ns, S("b"), S("caf\xc3\xa9 &lt;")); xmlNewChild(b->parent, NULL, S("c"), NULL); xmlSetProp(r, S("t"), S("1\n2\t\"<>&"));
    xmlDocDumpFormatMemory(d, &m, &n, 1); printf("%d %s", n, m); xmlFree(m); xmlFreeDoc(d);
    const char *bad[] = {"<a><b></a>", "<a>", "", "<a x=1/>", "<a>&nope;</a>", "<p:a/>", "<a/><b/>"};
    for (int k = 0; k < 7; k++) { xmlResetLastError(); d = xmlReadMemory(bad[k], strlen(bad[k]), NULL, NULL, NOERR); Error *w = xmlGetLastError(); printf("bad %d: %s %d\n", k, d ? "there" : "none", w ? w->code : 0); if (d) xmlFreeDoc(d); }
    printf("texts %d %d %d %d %d\n", xmlStrcmp(S("a"), S("b")) < 0, xmlStrcasecmp(S("Ab"), S("aB")), xmlStrEqual(S("a"), S("a")), xmlStrlen(S("four")), xmlStrEqual(NULL, S("a")));
    C *q = xmlEncodeSpecialChars(NULL, S("<a b=\"c\">&'\xc3\xa9")); printf("%s\n", q); xmlFree(q);
}
static void paths(void) {
    static const char *s = "<r xmlns:p='urn:p'><h>Top</h><l><i n='1'>one</i><i n='2' class='a b'>two<b>!</b></i><i n='3'>three</i><!--c--></l><l><i n='10'>ten</i><p:i>pp</p:i></l><e/></r>";
    Node *d = xmlReadMemory(s, strlen(s), NULL, NULL, NOERR); Context *c = xmlXPathNewContext(d); xmlXPathRegisterNs(c, S("q"), S("urn:p"));
    const char *q[] = {"//i", "/r/l[2]/i", "//i[1]", "(//i)[last()]", "//i[@n>1]/@n", "//i[position()=2]", "//l/i[last()-1]", "count(//i)", "sum(//i/@n)", "string(//h)", "//i[contains(@class,'a')]/b/text()", "//q:i", "//zz:i", "//b/ancestor::*", "//b/preceding::i", "//b/following::i", "//i[@n='2']/following-sibling::*", "//i[@n='3']/preceding-sibling::i[1]",
        "//i | //h", "/", ".", "..", "//comment()", "local-name(//q:i)", "name(//q:i)", "namespace-uri(//q:i)", "concat('a','-',1 div 4,'-',5 mod 3,'-',-1)", "substring('12345',2,3)", "substring('12345',1.5,2.6)", "substring-before('a=b','=')", "substring-after('a=b','=')", "normalize-space('  a  b ')", "translate('bar','abc','AB')", "string-length('caf\xc3\xa9')",
        "not(//zzz)", "boolean(0)", "1=1.0", "'a'='b' or 2>1", "//i='ten'", "//i[not(@class)][2]", "//*[self::h or self::e]", "round(2.5)+floor(-1.5)", "number('x')", "1 div 0", "//l[i/@n=10]", "id('x')", "//i[", "foo()", "string(1000000)", "string(0.1)", "//i/..", "descendant::i[3]", "/r/*[name()='l'][2]/i[1]", "//l[count(i)=3]/i[@n='1']", "starts-with('abc','ab') and true()", "//text()[contains(.,'t')]", "//i[b]", "*/i", "//@class", "-(-2) * 3"};
    for (int k = 0; k < sizeof q / sizeof *q; k++) ask(c, q[k]);
    c->node = xmlFirstElementChild(xmlDocGetRootElement(d))->next; ask(c, "i"); ask(c, "./i[1]"); ask(c, "//h"); ask(c, "../h");
    xmlXPathFreeContext(c); xmlFreeDoc(d);
}
static void pages(void) {
    const char *l[] = {"<p>a<b>b<p>c</b>d<div>e</p>f", "<!DOCTYPE html><html><head><title>T &amp; t</title></head><body class=x><p>Hi<br>there</body></html>", "plain text", "<ul><li>one<li>two</ul>after", "<table><tr><td>1<td>2<tr><td>3</table>",
        "<div id=\"a\" ID=b checked data-x='1 \"2\"'>x</div>", "<script>if (a < b) { \"</p>\" }</script><style>p > a {}</style>text", "a &nbsp;&copy;&eacute;&#8364;&#x41; &unknown; & b &amp", "<a href=\"/x y?a=1&b=2&amp;c=\xc3\xa9\">link</a>", "<div><span>1</div></span>2", "<!-- c --><p>x<!-- d --></p><!-- e -->",
        "<select><option>1<option selected>2</select>", "<p>a</p>\n\n<p>b</p>\n", "<html>\n<head>\n<meta charset=utf-8>\n<link rel=x>\n</head>\n<body>\n<ul>\n<li>a</li>\n</ul>\n</body>\n</html>\n", "<b>1<i>2</b>3</i>4", "<img src=a.png alt=''><input disabled value=\"it's\">", "<foo:bar><custom-tag x>y</custom-tag>", "</p>", "<p>a < b", "1<2 <3", "<body a=1><body b=2>x", "<div/>after<br/>x", "<h1>a<h2>b</h1>c", "<dl><dt>a<dd>b<dt>c</dl>",
        "<title>x</title><p>y", "<table><tbody><tr><td><p>x</td></tr></tbody></table><p>", "<form><p>a<form>b", "<textarea><b>x</b></textarea>", "<p>one<hr>two", "<center><font color=red>x</center>y", "<pre>\n a\n</pre>", "<a name='x y'>1<a>2", "<iframe src=x></iframe><video><source src=y></video>", "<section><article><p>q</article></section>", "<head><p>x", "x</body>y<p>z", "<p>caf\xc3\xa9 \xe2\x82\xac",
        "<meta http-equiv='Content-Type' content='text/html; charset=utf-8'>caf\xc3\xa9", "<svg xlink:href=a xml:lang=b viewBox='0 0 1 1'><path d='M0'/></svg>", "<html a=1><html b=2 a=3><p>x", "<p id=a class='x'>one</p> two <b> </b> <i>x</i>\n<div> \n<span>a</span> <span>b</span></div>", "<td>x</td>", "<table>x<tr>y<td>z</table>", "<ul><ul><li>a</ul><li>b</ul>", "<a href=x><div>y</a>z</div>", "<p><table><tr><td>a</table>b</p>c", "<!foo><p>x<!DOCTYPE html>y", "<?php echo 1 ?><p>x", "<p>\n<b>x</b>\n</p>\n", "&lt;b&gt;", "<div\nclass=a\n>x</div\n>", "<a =b c= d>x", "<p>a</b></i></p>b", "<title>a<b>c</title>d", "<head></head><p>x</p><head><title>y</title>", "<br/>", "<P CLASS=Up>Caps</P>", "<script></script><p>x", "<script>a<!--b--></scr</script>c", "<object><param name=a><p>x</object>", "<label>a<input>b</label>", "<dd>a<li>b<dt>c", "x<style>y</style>z<title>w</title>", "<noscript><p>x</noscript>y", "<b><p>x</b>y</p>", "<h1><div>a</h1>b</div>c"};
    for (int k = 0; k < sizeof l / sizeof *l; k++) page(l[k]);
    Node *d = htmlReadMemory(l[13], strlen(l[13]), NULL, NULL, 1 | 4 | 8192 | 256 | NOERR); walk(d->children, 0);
    void *b = xmlBufferCreate(); htmlNodeDump(b, d, xmlDocGetRootElement(d)); printf("%s\n", xmlBufferContent(b)); xmlBufferFree(b);
    b = xmlBufferCreate(); void *o = xmlOutputBufferCreateBuffer(b, NULL); htmlDocContentDumpOutput(o, d, NULL); xmlOutputBufferClose(o); printf("%s\n", xmlBufferContent(b)); xmlBufferFree(b); xmlFreeDoc(d);
}
static void start(void *u, const C *name, const C *prefix, const C *uri, int nn, const C **ns, int na, int nd, const C **a) { printf("<%s %s %s %d %d", name, prefix ? (const char *)prefix : "-", uri ? (const char *)uri : "-", nn, na); for (int i = 0; i < na; i++) printf(" %s=%.*s", a[5 * i], (int)(a[5 * i + 4] - a[5 * i + 3]), a[5 * i + 3]); printf(">\n"); ++*(int *)u; }
static void end(void *u, const C *name, const C *prefix, const C *uri) { printf("</%s>\n", name); }
static void text(void *u, const C *s, int n) { printf("'%.*s'\n", n, s); }
static void readers(void) {
    static const char *s = "<a xmlns='urn:a' k='v' l='w'><b/>text<c>  </c><!--x--></a>";
    void *r = xmlReaderForMemory(s, strlen(s), NULL, NULL, 0); int e;
    while ((e = xmlTextReaderRead(r)) == 1) {
        const C *v = xmlTextReaderConstValue(r), *u = xmlTextReaderConstNamespaceUri(r);
        printf("%d %d %s [%s] %s %d", xmlTextReaderDepth(r), xmlTextReaderNodeType(r), xmlTextReaderConstName(r), v ? (const char *)v : "-", u ? (const char *)u : "-", xmlTextReaderIsEmptyElement(r));
        if (xmlTextReaderNodeType(r) == 1) while (xmlTextReaderMoveToNextAttribute(r) == 1) printf(" %s=%s", xmlTextReaderConstName(r), xmlTextReaderConstValue(r));
        printf("\n");
    }
    printf("end %d\n", e); xmlFreeTextReader(r);
    Sax x; memset(&x, 0, sizeof x); x.initialized = 0xDEEDBEAF; x.startNs = start; x.endNs = end; x.f[17] = text;
    int n = 0; void *p = xmlCreatePushParserCtxt(&x, &n, NULL, 0, NULL); static const char *t = "<m:r xmlns:m='urn:m' a='1' m:b='2'>hi<x>you</x></m:r>";
    xmlParseChunk(p, t, 20, 0); xmlParseChunk(p, t + 20, strlen(t) - 20, 0); e = xmlParseChunk(p, NULL, 0, 1); xmlFreeParserCtxt(p); printf("told %d %d\n", n, e);
}
int main(void) { trees(); paths(); readers(); pages(); return 0; }
