class A { constructor(x) { this.x = x } get dbl() { return this.x * 2 } static make(x) { return new this(x) } hi() { return "A" + this.x } toString() { return `A(${this.x})` } }
class B extends A { constructor(x) { super(x); this.y = x + 1 } hi() { return "B>" + super.hi() } get dbl() { return super.dbl + 1 } static make(x) { return super.make(x + 1) } }
let b = new B(3); print(b.hi(), b.dbl, b.y, `${b}`, b instanceof A, B.make(1).x, B.name, A.length, Object.getPrototypeOf(B) === A);
class C { a = 1; b = this.a + 1; #p = 5; static s = 7; static #sp = 8; static { this.t = this.s + this.#sp } get p() { return this.#p } set p(v) { this.#p = v } inc() { return ++this.#p } #m() { return "pm" + this.#p } m() { return this.#m() } static has(o) { return #p in o } ["co" + 1] = 9; arrow = () => this.a }
let c = new C; c.p = 10; print(c.a, c.b, c.p, c.inc(), c.m(), C.s, C.t, C.has(c), C.has({}), c.co1, Object.keys(c)); let {arrow} = c; print(arrow());
class D extends C { a = 100; z = super.m() } print(new D().z, new D().a, new D().b);
class E extends Array { sum() { return this.reduce((a, b) => a + b, 0) } } let e = E.from([1, 2, 3]); e.push(4); print(e.sum(), e.length, e instanceof E, e.map(x => x * 2) instanceof E, Array.isArray(e), e.map(x => x + 1).sum());
class F extends Error { constructor(m) { super(m); this.name = "F" } } try { throw new F("bad") } catch (x) { print(x.name, x.message, x instanceof F, x instanceof Error, String(x)) }
try { A() } catch (x) { print(x.name) } try { new (class extends A { constructor() {} })() } catch (x) { print(x.name) }
function Old(n) { this.n = n } Old.prototype.get = function () { return this.n }; print(new Old(5).get(), new Old(1).constructor === Old, Old.prototype.constructor.name);
function Sub(n) { Old.call(this, n) } Sub.prototype = Object.create(Old.prototype); Sub.prototype.constructor = Sub; print(new Sub(8).get(), new Sub(1) instanceof Old);
function NT() { return new.target === NT } print(new NT() instanceof NT, NT());
let o = { __proto__: { inherited: 1 }, own: 2, f() { return super.inherited } }; print(o.inherited, Object.keys(o), o.f(), o.hasOwnProperty("inherited"));
var anon = class {}; print(anon.name, (class Named {}).name, (() => {}).name, (function () {}).name); let fn = function () {}, ar = () => {}; print(fn.name, ar.name, { k: () => 1 }.k.name, { get z() { return 1 } }.z);
class G { static async *gen() { yield 1 } static get [Symbol.toStringTag]() { return "GG" } } print(Object.prototype.toString.call(G), typeof G.gen);
print(Object.getOwnPropertyNames(A.prototype).join(), Object.getOwnPropertyNames(A).sort().join());
class Acc { static count = 0; constructor() { Acc.count++ } } new Acc; new Acc; print(Acc.count);
class M1 { get v() { return 1 } } try { "use strict"; (function () { "use strict"; new M1().v = 3 })() } catch (x) { print(x.name) }
const mix = Base => class extends Base { mixed() { return "mixed" + this.x } }; print(new (mix(A))(4).mixed());
print(Reflect.construct(A, [1], B) instanceof B, Reflect.ownKeys({ b: 1, a: 2, 1: 3, [Symbol.iterator]: 4 }).length);
class S { static x = 1; static y = S.x + 1; static f = () => S.y } print(S.f());
class Cnt { #n = 0; static create() { const c = new Cnt; c.#n = 5; return c.#n } } print(Cnt.create());
try { class Q { #z; static t(o) { return o.#z } } Q.t({}) } catch (x) { print(x.name) }
print(typeof class {}, String(function foo(a, b) { return a }), String(class X { m() {} }));
