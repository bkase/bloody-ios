print(1+2, 0.1+0.2, 1/3, -0, 1e21, 1e-7, 123456789012345680000, 5e-324, 1.7976931348623157e308, 100, 1e5, 0xff, 0b101, 0o17, 1_000);
print(7%3, -7%3, 5.5%2, 2**10, 2**-1, 7/2|0, -7>>1, -7>>>28, 1<<31, ~5, 5&3, 5|3, 5^3);
print("a"+1, 1+"a", "3"*"4", "10"/2, "5"-2, +"", +" 12 ", +"x", +null, +undefined, +true, +[], +[5], +{}, [1,2]+[3], {}+"");
print(1<2, "a"<"b", "10"<"9", 10<"9", null>=0, undefined==null, null==0, NaN==NaN, "1"==1, true==1, [1]==1, "a"=="a");
print(typeof 1, typeof "s", typeof undefined, typeof null, typeof {}, typeof [], typeof (()=>1), typeof Symbol(), typeof nothing);
var a = 1; let b = 2; const c = 3;
{ let a = 10; var d = a + b + c; }
print(a, d);
function f(x, y = x * 2, ...z) { return [x, y, z.length, arguments.length].join() }
print(f(1), f(1,2), f(1,2,3,4), f.length, f.name);
let {p, q: {r = 5, ...rest} = {}, ...others} = {p: 1, q: {s: 1, t: 2}, u: 3, v: 4};
print(p, r, JSON.stringify(rest), JSON.stringify(others));
let [m, , n = 9, ...o] = [1, 2, undefined, 4, 5]; print(m, n, o);
[m, n] = [n, m]; print(m, n);
print([..."héllo"].length, Math.max(...[1, 5, 3]), [...[1,2],...[3]], {...{a:1}, b:2}.b);
let s = 0; for (let i = 0; i < 10; i++) { if (i == 3) continue; if (i == 7) break; s += i } print(s);
outer: for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) { if (j == 1) continue outer; if (i == 2) break outer; print(i, j) }
let fs = []; for (let i = 0; i < 3; i++) fs.push(() => i); print(fs.map(f => f()));
var vs = []; for (var i = 0; i < 3; i++) vs.push(() => i); print(vs.map(f => f()));
for (const k in {a:1, b:2, 1:3}) print(k);
for (const k in [7,8]) print(k, typeof k);
for (const x of new Set([1,1,2])) print(x);
let w = 5; while (w --> 3) print(w); do { w++ } while (w < 5); print(w);
switch (3) { case 1: print("one"); case 3: print("three"); case 4: print("four"); break; default: print("no") }
switch ("z") { case 1: print(1); default: print("default"); case 2: print("through") }
print(a?.b?.c, null?.x, null ?? 4, 0 ?? 4, 0 || 4, 1 && 2, undefined?.[1], (void 0)?.());
let nul = null; nul ??= 7; print(nul); let zero = 0; zero ||= 8; zero &&= 9; print(zero);
print(`t${1+1}x${"y"}`, `a
b`, String.raw`\n${1}`);
function tag(st, ...v) { return st.raw.join("|") + v.join() } print(tag`a${1}\tb${2}c`);
print((function(){ return typeof this })(), (() => typeof this)());
print(((a, b) => a + b)(1, 2), (function g(n) { return n < 2 ? 1 : n * g(n - 1) })(10));
var hoisted = typeof later; function later() {} print(hoisted, typeof undefinedVar);
print([1,2,3].includes(2), "abc".at(-1), [3,1,2].sort().join(""), 5..toFixed(1));
if (true) { function inner() { return "inner" } } print(inner());
var x1 = 5; x1 += 2; x1 *= 3; x1 -= 1; x1 /= 4; x1 **= 2; x1 %= 7; print(x1); x1++; ++x1; print(x1--, x1);
let ob = {n: 1, ["c" + 1]: 2, get g() { return this.n + 1 }, set g(v) { this.n = v }, m() { return this.n }, 'q-r': 3, 5: 4};
ob.g = 10; print(ob.g, ob.m(), ob.c1, ob["q-r"], ob[5], Object.keys(ob)); delete ob.n; print("n" in ob, ob.n);
print((1, 2), !0, !!"a", -"3", - -1, +!0); var comma = (1, 2, 3); print(comma);
print([,1,,2].length, [1,,3].join("-"), 0 in [,1], new Array(3).length, Array(3).fill(0));
print(new Date(0).getTime(), isNaN("x"), parseInt("12px"), parseInt("0x1f"), parseInt("z", 36), parseFloat("3.14abc"), Number("0b11"), (25).toString(2), (255).toString(16), (0.5).toString(2), (-7.25).toString(8), (1e21).toString(36), Math.PI.toString(3));
print(eval("1+1"), eval("var ev = 5; ev * 2"), new Function("a", "b", "return a * b")(3, 4));
label: { print("in"); break label; print("never") }
var getset = Object.defineProperty({}, "x", {get() { return 42 }}); print(getset.x, Object.keys(getset).length);
print(0.1.toFixed(20), (1.005).toFixed(2), (2.5).toFixed(0), (1234.5678).toFixed(2), (-1.5).toFixed(0), (1e-10).toFixed(2), 123.456.toPrecision(4), 0.00001.toPrecision(1), 1e21.toPrecision(3), 12345.6789.toExponential(2), (0).toExponential(), 5e-7.toString(), 1.5e300 * 1e10);
print("\u00e9\x41\u{1F600}\0".length, "a\
b", '\'"');
print(/a+/.test("caat"), 10 / 2 / 5, [1, 2, 3].map((x) => x / 2));
