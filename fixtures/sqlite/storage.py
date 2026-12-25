"""Tries the storage of databases (sim/src/sqlite_store.blood and what is behind it) without the
language: makes random databases through `bloody store`, and lets the real SQLite, which Python has,
judge them. Every test has a number; the same number does the same again.

    python3 -I fixtures/sqlite/storage.py [--from N] [--count N] [--bloody PATH] [--steps N] KIND

KIND is one of
    write   ours writes in all page sizes, encodings and modes; the real one checks and reads
    turns   ours and the real one change the same file in turns, also with a write-ahead log
    damage  bytes of good files are changed; ours must answer, whatever it is
    peers   several connections to one file, at once
    cursors several cursors in a tree that changes
    copies  VACUUM, backups, databases in memory
"""
import argparse, copy, functools, os, random, shutil, signal, sqlite3, struct, subprocess, sys, tempfile

BUSY, CORRUPT, FULL, NOTADB = 5, 11, 13, 26


class Ours:
    """A `bloody store` to talk to."""

    def __init__(self, path):
        self.path = path
        self.log = []
        self.start()

    def start(self):
        self.p = subprocess.Popen([self.path, "store", "-"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, errors="replace")
        self.log = []

    def ask(self, *lines):
        """The answers to these instructions, each a list of lines."""
        self.log += lines
        self.p.stdin.write("".join(l + "\n" for l in lines))
        self.p.stdin.flush()
        out = []
        signal.alarm(20)
        for _ in lines:
            got = []
            while True:
                l = self.p.stdout.readline()
                if not l:
                    raise Wrong("ours crashed:\n" + self.p.stderr.read()[-3000:])
                l = l[:-1]
                if l == ".":
                    break
                got.append(l)
            out.append(got)
        signal.alarm(0)
        return out

    def do(self, *lines):
        """Instructions that must go well and say nothing."""
        for i in range(0, len(lines), 50):
            for l, got in zip(lines[i : i + 50], self.ask(*lines[i : i + 50])):
                if got:
                    raise Wrong(f"{l[:200]} -> {got[:5]}")

    def one(self, line):
        got = self.ask(line)[0]
        if len(got) != 1 or got[0].startswith("fault"):
            raise Wrong(f"{line[:200]} -> {got[:5]}")
        return got[0]

    def close(self):
        self.p.kill()
        self.p.wait()


class Wrong(Exception):
    pass


class Skipped(Exception):
    pass


largest = 0
left = {"": 0, "-wal": 0, "-journal": 0}


def too_long(*_):
    raise Wrong("ours takes too long")


signal.signal(signal.SIGALRM, too_long)


# ---- values ----

def token(v):
    if v is None:
        return "n"
    if isinstance(v, int):
        return f"i{v}"
    if isinstance(v, float):
        return f"r{struct.unpack('<Q', struct.pack('<d', v))[0]}"
    if isinstance(v, str):
        return "t" + v.encode().hex()
    return "b" + v.hex()


def random_value(r, big):
    k = r.randrange(12)
    if k == 0:
        return None
    if k < 4:
        return r.choice([0, 1, -1, r.randrange(-128, 128), r.randrange(-40000, 40000), r.randrange(-(1 << 23), 1 << 23), r.randrange(-(1 << 31), 1 << 31), r.randrange(-(1 << 47), 1 << 47), r.randrange(-(1 << 63), 1 << 63)])
    if k == 4:
        return r.choice([0.5, -1.25, 1e300, r.random(), r.random() * 1e10])
    n = r.choice([0, 1, 3, 10, 30, 100]) if r.random() < 0.9 else r.randrange(big)
    n = r.randrange(n + 1)
    if k < 10:
        return "".join(r.choice("abcABC xyzé€😀0123456789 ") for _ in range(n))
    return r.randbytes(n)


class Order:
    """How an index is ordered: a letter for each column, as the driver has them."""

    def __init__(self, letters):
        self.letters = letters

    def sql(self, names):
        return ", ".join(f"{n} COLLATE {dict(b='BINARY', n='NOCASE', r='RTRIM')[l.lower()]}{' DESC' if l.isupper() else ''}" for n, l in zip(names, self.letters))


# ---- a database we know the contents of ----

class Tree:
    def __init__(self, name, root, sql, kind, order=None):
        self.name, self.root, self.sql, self.kind, self.order = name, root, sql, kind, order
        self.rows = {}


class Known:
    """What database 0 of `ours` should have in it."""

    def __init__(self, ours, r, path):
        self.o, self.r, self.path = ours, r, path
        self.trees = []
        self.made = 0
        self.big = 3000

    def copy(self):
        out = []
        for t in self.trees:
            c = copy.copy(t)
            c.rows = dict(t.rows)
            out.append(c)
        return out

    def create(self):
        self.made += 1
        n = self.made
        kind = self.r.choice(["table", "table", "without"])
        if kind == "table":
            root = int(self.o.one("table 0"))
            t = Tree(f"t{n}", root, f"CREATE TABLE t{n}(a,b,c)", kind)
            self.note(t, n * 10, "table", t.name)
            self.trees.append(t)
            letters = "".join(self.r.choice("bbbnrBNR") for _ in range(self.r.randrange(1, 4)))
            for j in range(self.r.randrange(3)):
                order = Order(letters[j:] or "b")
                x = Tree(f"x{n}_{j}", int(self.o.one("index 0")), f"CREATE INDEX x{n}_{j} ON t{n}({order.sql('abc')})", t.name, order)
                self.note(x, n * 10 + 1 + j, "index", t.name)
                self.trees.append(x)
        else:
            order = Order(self.r.choice("bBnr"))
            t = Tree(f"t{n}", int(self.o.one("index 0")), f"CREATE TABLE t{n}(a NOT NULL,b,c,PRIMARY KEY({order.sql('a')})) WITHOUT ROWID", kind, order)
            self.note(t, n * 10, "table", t.name)
            self.trees.append(t)
        self.o.do("schema 0")

    def note(self, t, row, kind, table):
        t.row, t.what, t.table = row, kind, table
        self.o.do(f"row 0 1 {row} {token(kind)} {token(t.name)} {token(table)} i{t.root} {token(t.sql)}")

    def drop(self):
        tables = [t for t in self.trees if t.what == "table"]
        if not tables:
            return
        t = self.r.choice(tables)
        # The one with the largest root first, as moved roots would confuse the list.
        for x in sorted([x for x in self.trees if x.table == t.name], key=lambda x: -x.root):
            moved = int(self.o.one(f"drop 0 {x.root}"))
            self.o.do(f"rm 0 1 {x.row}")
            self.trees = [y for y in self.trees if y is not x]
            if moved:
                y = [y for y in self.trees if y.root == moved][0]
                y.root = x.root
                self.note(y, y.row, y.what, y.table)
        self.o.do("schema 0")

    def indexes(self, t):
        return [x for x in self.trees if x.table == t.name and x is not t]

    def step(self):
        """One change to a table, or a few: rows to put in, ("put", tree, key, row), and to take out,
        ("drop", tree, key, row). A row that is put in replaces none."""
        tables = [t for t in self.trees if t.what == "table"]
        if not tables:
            return []
        t = self.r.choice(tables)
        r = self.r
        k = r.random()
        if k < 0.62 or not t.rows:
            row = [random_value(r, self.big) for _ in range(3)]
            if t.kind == "table":
                last = max(t.rows) if t.rows else 0
                after = last + 1 if last < (1 << 62) else r.randrange(1 << 40)
                key = r.choice([after, after, r.randrange(1, 2000), r.randrange(-(1 << 63), 1 << 63) if r.random() < 0.05 else r.randrange(1, 100000)])
            else:
                if row[0] is None:
                    row[0] = r.randrange(1 << 30)
                # Keys that are equal for the collation are one key.
                key = same(row[0], t.order.letters)
            out = [("drop", t, key, t.rows[key])] if key in t.rows else []
            t.rows[key] = row
            return out + [("put", t, key, row)]
        if k < 0.97:
            key = r.choice(list(t.rows)) if len(t.rows) < 50 or r.random() < 0.5 else min(t.rows, key=repr)
            return [("drop", t, key, t.rows.pop(key))]
        # A lot at once.
        return [("drop", t, key, t.rows.pop(key)) for key in list(t.rows)[:: r.choice([1, 2, 3])]]

    def ours(self, changes):
        """The same as instructions for ours."""
        out = []
        for i, (what, t, key, row) in enumerate(changes):
            if t.kind == "without":
                # What comes in the place of another needs no deletion first.
                if what == "put":
                    out.append(f"key 0 {t.root} {t.order.letters} {' '.join(map(token, row))}")
                elif not (i + 1 < len(changes) and changes[i + 1][:3] == ("put", t, key)):
                    out.append(f"rmkey 0 {t.root} {t.order.letters} {token(row[0])}")
                continue
            out.append(f"row 0 {t.root} {key} {' '.join(map(token, row))}" if what == "put" else f"rm 0 {t.root} {key}")
            for x in self.indexes(t):
                n = len(x.order.letters)
                out.append(f"{'key' if what == 'put' else 'rmkey'} 0 {x.root} {x.order.letters}b {' '.join(map(token, row[:n]))} i{key}")
        return out

    def real(self, c, changes):
        """And for the real one."""
        for what, t, key, row in changes:
            if t.kind == "without":
                c.execute(f"INSERT INTO {t.name} VALUES(?,?,?)", row) if what == "put" else c.execute(f"DELETE FROM {t.name} WHERE a IS ?", [row[0]])
            elif what == "put":
                c.execute(f"INSERT INTO {t.name}(rowid,a,b,c) VALUES(?,?,?,?)", [key] + row)
            else:
                c.execute(f"DELETE FROM {t.name} WHERE rowid=?", [key])

    def learn_roots(self, c):
        """After the real one has moved things."""
        for t in self.trees:
            t.row, t.root = c.execute("SELECT rowid, rootpage FROM sqlite_schema WHERE name=?", [t.name.encode().decode()]).fetchone()

    def check_ours(self):
        got = self.o.ask("check 0 1 " + " ".join(str(t.root) for t in self.trees))[0]
        if got != ["ok"]:
            raise Wrong(f"our check: {got[:10]}")
        for t in self.trees:
            if t.what != "table":
                continue
            back = self.r.random() < 0.3
            got = self.o.ask((f"rows 0 {t.root}" if t.kind == "table" else f"keys 0 {t.root} {t.order.letters}") + (" back" if back else ""))[0]
            if t.kind == "table":
                want = [f"{k} {' '.join(map(token, v))}" for k, v in sorted(t.rows.items())]
            else:
                got.sort()
                want = sorted(f"= {' '.join(map(token, v))}" for v in t.rows.values())
                back = False
            if back:
                want.reverse()
            if got != want:
                for a, b in zip(got + ["-"], want + ["-"]):
                    if a != b:
                        raise Wrong(f"{t.name}: ours has {a[:200]}, not {b[:200]}; {len(got)} rows, not {len(want)}")

    def check_finds(self, n):
        """Looks for keys that are there and keys that are not, in every way there is."""
        r = self.r
        for _ in range(n if self.trees else 0):
            t = r.choice(self.trees)
            how = r.randrange(5)
            if t.kind == "table":
                if not t.rows:
                    continue
                keys = sorted(t.rows)
                x = r.choice([r.choice(keys), r.choice(keys) + r.choice([-1, 1]), r.randrange(-5, 100005)])
                x = max(-(1 << 63), min((1 << 63) - 1, x))
                want = pick([(k > x) - (k < x) for k in keys], how)
                got = self.o.one(f"find 0 {t.root} - {how} {x}")
                want = [str(keys[i]) for i in want]
            else:
                if t.what == "index":
                    letters = t.order.letters + "b"
                    entries = [v[: len(t.order.letters)] + [k] for k, v in [x for x in self.trees if x.name == t.table][0].rows.items()]
                else:
                    letters = t.order.letters
                    entries = list(t.rows.values())
                key = functools.cmp_to_key(lambda a, b: compare(a, b, letters))
                entries.sort(key=key)
                x = list(r.choice(entries)) if entries and r.random() < 0.7 else [random_value(r, 50) for _ in letters]
                x = x[: r.randrange(1, len(letters) + 1)]
                if r.random() < 0.2:
                    x[-1] = random_value(r, 50)
                want = pick([compare(e, x, letters) for e in entries], how)
                got = self.o.one(f"find 0 {t.root} {letters} {how} {' '.join(map(token, x))}")
                want = [f"= {' '.join(map(token, entries[i]))}" for i in want]
            if got not in (want or ["none"]):
                raise Wrong(f"find {t.name} {how} {x}: ours {got[:200]}, not {want[:3]}")

    def check_real(self, path):
        c = sqlite3.connect(path)
        c.text_factory = bytes
        got = c.execute("PRAGMA integrity_check").fetchall()
        if got != [(b"ok",)]:
            raise Wrong(f"the real check: {[g[0].decode() for g in got[:10]]}")
        for t in self.trees:
            if t.what != "table":
                continue
            for sql in [f"SELECT {'rowid' if t.kind == 'table' else 0}, typeof(a), a, typeof(b), b, typeof(c), c FROM {t.name}"]:
                got = {}
                for row in c.execute(sql):
                    v = [x.decode() if ty == b"text" else x for ty, x in zip(row[1::2], row[2::2])]
                    got[row[0] if t.kind == "table" else same(v[0], t.order.letters)] = v
                if got != t.rows:
                    for k in set(got) | set(t.rows):
                        if got.get(k) != t.rows.get(k):
                            raise Wrong(f"{t.name}: the real one has {k}: {str(got.get(k))[:200]}, not {str(t.rows.get(k))[:200]}")
        global largest
        largest = max(largest, c.execute("PRAGMA page_count").fetchone()[0])
        c.close()


def pick(order, how):
    """Which entries may be found, if this is how each compares with the key."""
    at = {
        0: [i for i, x in enumerate(order) if x == 0],
        1: [i for i, x in enumerate(order) if x >= 0][:1],
        2: [i for i, x in enumerate(order) if x > 0][:1],
        3: [i for i, x in enumerate(order) if x <= 0][-1:],
        4: [i for i, x in enumerate(order) if x < 0][-1:],
    }
    return at[how]


def compare(a, b, letters):
    """Two keys as an index has them; only the columns both have count."""
    rank = lambda v: 0 if v is None else 1 if isinstance(v, (int, float)) else 2 if isinstance(v, str) else 3
    for x, y, l in zip(a, b, letters):
        if rank(x) != rank(y):
            c = -1 if rank(x) < rank(y) else 1
        elif x is None:
            c = 0
        else:
            if isinstance(x, str):
                x, y = same(x, l)[1], same(y, l)[1]
                if encoding_of_file[0] == 1 or l not in "bB":
                    x, y = x.encode(), y.encode()
                else:
                    x, y = [v.encode("utf-16-le" if encoding_of_file[0] == 2 else "utf-16-be") for v in (x, y)]
            c = (x > y) - (x < y)
        if c:
            return -c if l.isupper() else c
    return 0


# How texts are encoded in the file, which decides about their order.
encoding_of_file = [1]


def same(v, letter):
    """What stands for all keys that an index holds for the same."""
    if isinstance(v, str):
        if letter in "nN":
            v = "".join(c.lower() if c.isascii() else c for c in v)
        elif letter in "rR":
            v = v.rstrip(" ")
        return ("t", v)
    if isinstance(v, bytes):
        return ("b", v)
    return ("i", v)


# ---- the tests ----

def write(o, seed, folder, steps):
    r = random.Random(seed)
    size = r.choice([512, 1024, 2048, 4096, 8192, 16384, 32768, 65536])
    reserved = r.choice([0, 0, 0, 8, 32] if size == 512 else [0, 0, 0, 8, 32, 255])
    auto = r.choice([0, 0, 1, 2])
    mode = r.choice([0, 0, 1, 3, 4, 5])
    encoding = r.choice([1, 1, 1, 2, 3])
    encoding_of_file[0] = encoding
    host = f"{folder}/w.db"
    o.do("wipe ~/w.db")
    d = Known(o, r, host)
    d.big = r.choice([200, 3000, 3 * size])
    o.do("open 0 ~/w.db", f"shape 0 {size} {reserved} {auto} {encoding}")
    d.create()
    o.do("commit 0")
    if mode != 0 and o.one(f"mode 0 {mode}") != str(mode):
        raise Wrong(f"mode {mode} not taken")
    for _ in range(r.randrange(1, 6)):
        o.do("begin 0 2")
        before = d.copy()
        points = []
        for _ in range(r.randrange(1, 5)):
            k = r.random()
            if k < 0.25:
                d.create()
            elif k < 0.3:
                d.drop()
            if k > 0.7:
                points.append(d.copy())
                o.do(f"points 0 {len(points)}")
            elif points and k > 0.55:
                i = r.randrange(len(points))
                o.do(f"back 0 {i}")
                d.trees = points[i]
                points = points[: i + 1]
                points[i] = d.copy()
            elif points and k > 0.45:
                i = r.randrange(len(points))
                o.do(f"release 0 {i}")
                points = points[:i]
            lines = []
            for _ in range(r.randrange(steps)):
                lines += d.ours(d.step())
            o.do(*lines)
            if r.random() < 0.3:
                d.check_ours()
        k = r.random()
        if k < 0.2:
            o.do("rollback 0")
            d.trees = before
        else:
            if auto == 2 and r.random() < 0.5:
                o.one(f"vacuum 0 {r.choice([0, 1, 5])}")
            o.do("commit 0")
        o.do("begin 0 1")
        d.check_ours()
        d.check_finds(20)
        o.do("commit 0")
        for x in ["", "-wal", "-journal"]:
            if os.path.exists(host + x):
                os.remove(host + x)
            o.ask(f"get ~/w.db{x} {host}{x}")
        d.check_real(host)
        if r.random() < 0.2:
            o.do("close 0", "open 0 ~/w.db")
    o.do("close 0")


def fetch(o, host):
    """The files of ours, for the real one."""
    for x in ["", "-wal", "-journal", "-shm"]:
        if os.path.exists(host + x):
            os.remove(host + x)
        o.ask(f"get ~/w.db{x} {host}{x}")


def give(o, host):
    o.do("wipe ~/w.db")
    for x in ["", "-wal", "-journal"]:
        if os.path.exists(host + x):
            o.do(f"put {host}{x} ~/w.db{x}")
            with open(host + x, "rb") as f:
                if f.read(8) in (b"\xd9\xd5\x05\xf9\x20\xa1\x63\xd7", b"\x37\x7f\x06\x82\x00\x2d\xe2\x18", b"\x37\x7f\x06\x83\x00\x2d\xe2\x18"):
                    left[x] += 1


def turns(o, seed, folder, steps):
    """The real one makes a file and changes it, then ours, and so on. The files are taken as they are
    while the real one still has them open, in the middle of a transaction too: as if its app had
    been killed."""
    r = random.Random(seed)
    host, copy_ = f"{folder}/w.db", f"{folder}/c.db"
    for x in ["", "-wal", "-journal", "-shm"]:
        if os.path.exists(host + x):
            os.remove(host + x)
    c = sqlite3.connect(host, isolation_level=None)
    size = r.choice([512, 1024, 2048, 4096, 8192, 16384, 32768, 65536])
    auto = r.choice([0, 0, 1, 2])
    c.execute(f"PRAGMA page_size={size}")
    c.execute(f"PRAGMA auto_vacuum={auto}")
    c.execute(f"PRAGMA encoding='{r.choice(['UTF-8', 'UTF-8', 'UTF-16le', 'UTF-16be'])}'")
    logged = r.random() < 0.5
    d = Known(o, r, host)
    d.big = r.choice([200, 3000, 3 * size])
    for i in range(r.randrange(2, 5)):
        # The real one's turn.
        c.execute(f"PRAGMA journal_mode={'WAL' if logged else r.choice(['DELETE', 'TRUNCATE', 'PERSIST'])}")
        c.execute("PRAGMA synchronous=OFF")
        c.execute(f"PRAGMA wal_autocheckpoint={r.choice([0, 0, 10, 1000])}")
        # Little memory, so that it writes in the middle of a transaction.
        c.execute(f"PRAGMA cache_size={r.choice([1, 5, 100])}")
        for _ in range(r.randrange(1, 4)):
            c.execute("BEGIN IMMEDIATE")
            while not d.trees or r.random() < 0.3:
                d.made += 1
                name = f"t{d.made}"
                if r.random() < 0.7:
                    t = Tree(name, 0, f"CREATE TABLE {name}(a,b,c)", "table")
                    n = r.randrange(3)
                else:
                    order = Order(r.choice("bBnr"))
                    t = Tree(name, 0, f"CREATE TABLE {name}(a NOT NULL,b,c,PRIMARY KEY({order.sql('a')})) WITHOUT ROWID", "without", order)
                    n = 0
                t.what, t.table = "table", name
                d.trees.append(t)
                c.execute(t.sql)
                for j in range(n):
                    order = Order("".join(r.choice("bbbnrBNR") for _ in range(r.randrange(1, 4))))
                    x = Tree(f"x{d.made}_{j}", 0, f"CREATE INDEX x{d.made}_{j} ON {name}({order.sql('abc')})", name, order)
                    x.what, x.table = "index", name
                    d.trees.append(x)
                    c.execute(x.sql)
            for _ in range(r.randrange(steps)):
                d.real(c, d.step())
            c.execute("COMMIT")
        if r.random() < 0.2:
            c.execute("VACUUM")
            # That may give the rows new numbers, in the same order.
            for t in d.trees:
                if t.kind == "table":
                    t.rows = {n: v for (n,), (_, v) in zip(c.execute(f"SELECT rowid FROM {t.name} ORDER BY rowid").fetchall(), sorted(t.rows.items()))}
        d.learn_roots(c)
        half = r.random() < 0.5
        if half:
            before = d.copy()
            c.execute("BEGIN IMMEDIATE")
            for _ in range(r.randrange(steps * 3)):
                d.real(c, d.step())
        give(o, host)
        if half:
            d.trees = before
        # The app was killed: only the files are left.
        c.close()
        # Our turn.
        o.do("open 0 ~/w.db", "begin 0 1")
        d.check_ours()
        o.do("commit 0")
        if logged and o.one("mode 0") != "5":
            raise Wrong("not in WAL mode")
        for _ in range(r.randrange(4)):
            o.do("begin 0 2")
            if r.random() < 0.3:
                d.create()
            if r.random() < 0.1:
                d.drop()
            for _ in range(r.randrange(steps)):
                o.do(*d.ours(d.step()))
            o.do("commit 0")
            if logged and r.random() < 0.3:
                o.one(f"checkpoint 0 {r.randrange(4)}")
        o.do("begin 0 1")
        d.check_ours()
        o.do("commit 0")
        if r.random() < 0.3:
            o.do("close 0")
            fetch(o, host)
        else:
            fetch(o, host)
            o.do("close 0")
        shutil.copy(host, copy_)
        d.check_real(host)
        c = sqlite3.connect(host, isolation_level=None)
    c.close()


def spoil(r, b, size):
    """Changes a few bytes of a file. Page 1, which has the schema, is left alone half of the time."""
    b = bytearray(b)
    first = r.choice([0, size]) if len(b) > size else 0
    for _ in range(r.choice([1, 1, 2, 5])):
        k = r.randrange(9)
        n = r.randrange(first // size, len(b) // size) * size
        head = n + (100 if n == 0 else 0)
        if k < 2:
            b[r.randrange(first, len(b))] ^= 1 << r.randrange(8)
        elif k == 2:
            b[r.randrange(first, len(b))] = r.randrange(256)
        elif k < 5:
            # The header of a page and its list of cells.
            b[head + r.randrange(24)] = r.choice([0, 1, 255, r.randrange(256)])
        elif k == 5:
            at = r.randrange(n, n + size)
            for i in range(at, min(at + r.randrange(40), len(b))):
                b[i] = r.choice([0, 255])
        elif k == 6:
            # One page in the place of another.
            m = r.randrange(first // size, len(b) // size) * size
            b[n : n + size] = b[m : m + size]
        elif k == 7:
            # A page number that points somewhere else.
            at = r.randrange(n, n + size - 4)
            b[at : at + 4] = struct.pack(">I", r.randrange(len(b) // size + 2))
        elif r.random() < 0.2:
            del b[r.randrange(1, len(b)) :]
            if len(b) < first + size:
                break
    return bytes(b)


def complaints(path):
    """What the real one finds wrong with a file, but for what the rows say, and in which order it
    looks at the trees. (Python's module loses the rows before an error, so this asks the program.)"""
    trees = subprocess.run(["sqlite3", path, "EXPLAIN PRAGMA integrity_check(1000)"], capture_output=True, text=True, errors="replace")
    trees = [l.split("[")[1].split("]")[0].split(",") for l in trees.stdout.split("\n") if " IntegrityCk " in l]
    out = subprocess.run(["sqlite3", path, "PRAGMA integrity_check(1000)"], capture_output=True, text=True, errors="replace").stdout
    skip = ("***", "row ", "wrong # of", "non-unique", "NULL value", "NUMERIC value", "TEXT value", "rowid not at end", "database disk", "ok")
    return trees[0] if trees else [], [l for l in out.split("\n") if l and not l.startswith(skip)]


def damage(o, seed, folder, steps):
    """A good file of the real one, and then many bad ones made of it."""
    r = random.Random(seed)
    host = f"{folder}/d.db"
    for x in ["", "-wal", "-journal", "-shm"]:
        if os.path.exists(host + x):
            os.remove(host + x)
    c = sqlite3.connect(host, isolation_level=None)
    size = r.choice([512, 512, 1024, 1024, 4096])
    c.execute(f"PRAGMA page_size={size}")
    c.execute(f"PRAGMA auto_vacuum={r.choice([0, 0, 1, 2])}")
    c.execute("CREATE TABLE t(a,b,c)")
    c.execute("CREATE INDEX x ON t(a,b)")
    c.execute("CREATE TABLE w(a NOT NULL,b,c,PRIMARY KEY(a)) WITHOUT ROWID")
    d = Known(o, r, host)
    for name, kind, order, what, table in [("t", "table", None, "table", "t"), ("x", "t", Order("bb"), "index", "t"), ("w", "without", Order("b"), "table", "w")]:
        t = Tree(name, 0, "", kind, order)
        t.what, t.table = what, table
        d.trees.append(t)
    d.learn_roots(c)
    c.execute("BEGIN")
    for _ in range(r.randrange(20, 400)):
        d.real(c, d.step())
    c.execute("COMMIT")
    c.close()
    good = open(host, "rb").read()
    trees = d.copy()
    for i in range(20):
        bad = spoil(r, good, size)
        with open(host, "wb") as f:
            f.write(bad)
        d.trees = [copy.copy(t) for t in trees]
        for t in d.trees:
            t.rows = dict(t.rows)
        o.do("wipe ~/d.db")
        o.do(f"put {host} ~/d.db", "open 0 ~/d.db")
        begun = o.ask("begin 0 1")[0]
        if begun == [] and len(bad) >= size and bad[:size] == good[:size]:
            order, want = complaints(host)
            got = [g for g in o.ask("check 0 " + " ".join(order))[0] if g != "ok"]
            if order and got != want:
                shutil.copy(host, "/tmp/damaged.db")
                n = [a == b for a, b in zip(got + [""], want + ["", ""])].index(False)
                got, want = got[n:], want[n:]
                raise Wrong(f"damage {i}: our check says\n  " + "\n  ".join(got[:6]) + "\nand the real one\n  " + "\n  ".join(want[:6]))
        else:
            o.ask("check 0 1 " + " ".join(str(t.root) for t in d.trees))
        o.ask(*[f"rows 0 {t.root}" if t.kind == "table" else f"keys 0 {t.root} {'bbb' if t.what == 'index' else 'b'}" for t in d.trees])
        for t in d.trees:
            v = random_value(r, 100)
            o.ask(f"find 0 {t.root} - {r.randrange(5)} {r.randrange(3000)}" if t.kind == "table" else f"find 0 {t.root} {'bbb' if t.what == 'index' else 'b'} {r.randrange(5)} {token(v)}")
        o.ask("commit 0", "begin 0 2")
        for _ in range(30):
            o.ask(*d.ours(d.step()))
        o.ask("table 0", f"vacuum 0 {r.randrange(3)}", f"clear 0 {d.trees[0].root}", f"drop 0 {d.trees[2].root}", "commit 0", "rollback 0", "close 0")


def peers(o, seed, folder, steps):
    """Connections to one file, in ours and in the real one the same: what each may do and what it
    sees must be the same."""
    r = random.Random(seed)
    host = f"{folder}/p.db"
    for x in ["", "-wal", "-journal", "-shm"]:
        if os.path.exists(host + x):
            os.remove(host + x)
    c = sqlite3.connect(host, isolation_level=None)
    mode = r.choice(["DELETE", "WAL", "WAL", "WAL"])
    c.execute("PRAGMA page_size=1024")
    c.execute("CREATE TABLE t(a)")
    c.execute(f"PRAGMA journal_mode={mode}")
    c.close()
    o.do("wipe ~/p.db", f"put {host} ~/p.db")
    n = r.randrange(2, 5)
    real = [sqlite3.connect(host, isolation_level=None, timeout=0) for _ in range(n)]
    for i, c in enumerate(real):
        c.execute(f"PRAGMA wal_autocheckpoint={0 if mode == 'WAL' else 1000}")
        o.do(f"open {i} ~/p.db", f"begin {i} 1", f"commit {i}")
        c.execute("SELECT count(*) FROM t").fetchall()
    state = [0] * n
    did = []

    def both(i, line, sql, *args, query=False):
        """The same with both; whether it went well."""
        got = o.ask(line)[0]
        try:
            rows = real[i].execute(sql, *args).fetchall()
            want = "ok"
        except sqlite3.Error as e:
            rows = []
            want = f"fault {e.sqlite_errorcode}"
        # Rows come as lines too; what goes wrong is told apart by its first word.
        said = got[0] if got and got[0].startswith("fault") else "ok"
        if want == "fault 5898":
            # The real one could not delete its journal: the file system's fault.
            raise Skipped
        did.append(f"{line[:60]}: {want} {rows if len(rows) < 2 else ''}")
        if said != want:
            raise Wrong(f"{line[:80]}: ours {said}, the real one {want}\n  " + "\n  ".join(did[-25:]))
        if query and want == "ok":
            return got, rows
        return want == "ok"

    for _ in range(steps):
        i = r.randrange(n)
        k = r.random()
        if state[i] == 0:
            if k < 0.45:
                real[i].execute("BEGIN")
                if both(i, f"begin {i} 1", "SELECT count(*) FROM t"):
                    state[i] = 1
                else:
                    real[i].execute("ROLLBACK")
            elif k < 0.9:
                how = r.choice([2, 2, 2, 3])
                if both(i, f"begin {i} {how}", "BEGIN IMMEDIATE" if how == 2 else "BEGIN EXCLUSIVE"):
                    state[i] = 2
            elif k < 0.95:
                how = r.randrange(4)
                answer = both(i, f"checkpoint {i} {how}", f"PRAGMA wal_checkpoint({['PASSIVE', 'FULL', 'RESTART', 'TRUNCATE'][how]})", query=True)
                if not answer:
                    continue
                got, rows = answer
                # How many frames there are depends on which free page is taken first.
                got = [int(x) for x in got[0].split()]
                kind = lambda x: (x[0], x[1] > 0, x[1] == x[2])
                if kind(got) != kind(rows[0]):
                    raise Wrong(f"checkpoint {i} {how}: ours {got}, the real one {rows}\n  " + "\n  ".join(did[-25:]))
            elif k < 0.98 and r.random() < 0.3:
                to = r.choice([0, 5])
                answer = both(i, f"mode {i} {to}", f"PRAGMA journal_mode={'WAL' if to else 'DELETE'}", query=True)
                if answer is not False and answer[0] != ["5" if answer[1][0][0] == "wal" else "0"]:
                    raise Wrong(f"mode {i} {to}: ours {answer[0]}, the real one {answer[1]}\n  " + "\n  ".join(did[-25:]))
            continue
        if k < 0.35:
            got, rows = both(i, f"rows {i} 2", "SELECT rowid, a FROM t ORDER BY rowid", query=True)
            want = [f"{a} {token(b)}" for a, b in rows]
            if got != want:
                raise Wrong(f"{i} sees {got[:3]} ({len(got)}) and not {want[:3]} ({len(want)})\n  " + "\n  ".join(did[-25:]))
        elif k < 0.7:
            if state[i] == 1:
                # The first change is what asks for the right to write.
                key = r.randrange(1, 200)
                if not both(i, f"begin {i} 2", "DELETE FROM t WHERE rowid=-1"):
                    continue
                state[i] = 2
            for _ in range(r.randrange(1, 20)):
                key = r.randrange(1, 300)
                v = random_value(r, 2000)
                did.append(f"  row {i} {key}: {o.ask(f"row {i} 2 {key} {token(v)}")[0]}")
                real[i].execute("INSERT OR REPLACE INTO t(rowid, a) VALUES(?,?)", (key, v))
        elif k < 0.95:
            if both(i, f"commit {i}", "COMMIT"):
                state[i] = 0
        else:
            both(i, f"rollback {i}", "ROLLBACK")
            state[i] = 0
    for i in range(n):
        o.do(f"rollback {i}", f"close {i}")
        real[i].close()


def copies(o, seed, folder, steps):
    """VACUUM, VACUUM INTO, backups and databases in memory."""
    r = random.Random(seed)
    host = f"{folder}/w.db"
    o.do("wipe ~/w.db", "wipe ~/v.db")
    d = Known(o, r, host)
    d.big = r.choice([200, 3000, 20000])
    shape = lambda: f"{r.choice([512, 1024, 4096, 16384, 65536])} {r.choice([0, 0, 0, 20])} {r.choice([0, 0, 1, 2])}"
    o.do("open 0 ~/w.db", f"shape 0 {shape()} {r.choice([1, 1, 2, 3])}")
    for _ in range(r.randrange(1, 4)):
        d.create()
    for _ in range(r.randrange(steps * 2)):
        o.do(*d.ours(d.step()))
    o.do("commit 0")
    logged = r.random() < 0.3
    if logged:
        o.one("mode 0 5")
    for _ in range(4):
        k = r.randrange(4)
        if k == 0:
            if r.random() < 0.7:
                o.do(f"size 0 {shape()}")
            o.do("rewrite 0")
        elif k == 1:
            o.do("wipe ~/v.db", "open 1 ~/v.db", "into 0 1", "close 0", "close 1", "open 0 ~/v.db")
            o.do("wipe ~/w.db")
        elif k == 2:
            o.do("wipe ~/v.db", "open 1 ~/v.db")
            if r.random() < 0.3:
                o.do(f"shape 1 {shape()} 1", "commit 1")
            o.one(f"backup 0 1 {r.choice([1, 5, 100, 100000])}")
            o.do("close 0", "close 1", "open 0 ~/v.db")
            o.do("wipe ~/w.db")
        else:
            # One with a log cannot live in memory.
            o.one("mode 0 0")
            o.do("wipe ~/v.db", "image 0 1", "open 2 ~/v.db")
            o.one("backup 1 2 7")
            o.do("close 0", "close 1", "close 2", "open 0 ~/v.db")
            o.do("wipe ~/w.db")
        name = "~/w.db" if o.ask("get ~/w.db /dev/null")[0] == [] else "~/v.db"
        for x in ["", "-wal", "-journal", "-shm"]:
            if os.path.exists(host + x):
                os.remove(host + x)
            o.ask(f"get {name}{x} {host}{x}")
        c = sqlite3.connect(host)
        d.learn_roots(c)
        c.close()
        d.check_real(host)
        o.do("begin 0 1")
        d.check_ours()
        o.do("commit 0", "begin 0 2")
        for _ in range(r.randrange(steps)):
            o.do(*d.ours(d.step()))
        o.do("commit 0")
    o.do("close 0")


def cursors(o, seed, folder, steps):
    """Cursors that stay in a tree while others change it: each goes on from the entry it was on, or
    from where that was."""
    r = random.Random(seed)
    encoding_of_file[0] = 1
    o.do("wipe ~/w.db", "open 0 ~/w.db", f"shape 0 {r.choice([512, 1024, 4096])} 0 {r.choice([0, 1])} 1")
    table = r.random() < 0.5
    root = int(o.one("table 0" if table else "index 0"))
    letters = "-" if table else r.choice(["b", "B"])
    keys = set()
    n = r.choice([20, 200, 2000])
    pad = lambda k: "x" * random.Random(k).choice([0, 5, 40, 40, 100, 600])
    # An entry of an index is its key: a number and then something that makes it long.
    entry = lambda k: f"i{k} {token(pad(k))}"
    put = lambda k: f"row 0 {root} {k} {entry(k)}" if table else f"key 0 {root} {letters}b {entry(k)}"
    take = lambda k: f"rm 0 {root} {k}" if table else f"rmkey 0 {root} {letters}b {entry(k)}"
    for _ in range(r.randrange(n)):
        k = r.randrange(n)
        keys.add(k)
        o.do(put(k))
    down = letters == "B"
    behind = lambda k: min((x for x in keys if x > k), default=None) if not down else max((x for x in keys if x < k), default=None)
    before = lambda k: max((x for x in keys if x < k), default=None) if not down else min((x for x in keys if x > k), default=None)
    at = {}
    for i in range(3):
        o.do(f"cursor 0 {i} {root} {letters}{'' if table else 'b'}")
        at[i] = None
    points = []
    for _ in range(steps * 10):
        k = r.random()
        i = r.randrange(3)
        if k < 0.3:
            x = r.randrange(n)
            if x in keys and r.random() < 0.7:
                keys.remove(x)
                o.do(take(x))
            else:
                # A cursor whose entry is gone is between two others. What comes there meanwhile it
                # may see or not, with the real one too.
                at = {i: y if y in keys else None for i, y in at.items()}
                keys.add(x)
                o.do(put(x))
        elif k < 0.35:
            j = r.randrange(3)
            if j < len(points):
                o.do(f"release 0 {j}")
                points = points[:j]
            points.append(set(keys))
            o.do(f"points 0 {len(points)}")
        elif k < 0.37 and points:
            j = r.randrange(len(points))
            points = points[: j + 1]
            # A cursor whose entry is gone does not come back with it.
            at = {i: x if x in keys else None for i, x in at.items()}
            keys = set(points[j])
            o.do(f"back 0 {j}")
        elif k < 0.45:
            x = r.randrange(n)
            how = r.randrange(5)
            order = sorted(keys, reverse=down)
            want = pick([((k > x) - (k < x)) * (-1 if down else 1) for k in order], how)
            at[i] = order[want[0]] if want else None
            tell(o, i, f"{'row' if table else 'key'} {how} {'' if table else 'i'}{x}", at[i], entry)
        elif k < 0.5:
            at[i] = min(keys, default=None) if (r.random() < 0.5) != down else max(keys, default=None)
            tell(o, i, "first" if (at[i] == (max if down else min)(keys, default=None)) else "last", at[i], entry)
        elif at[i] is not None:
            if k < 0.8:
                at[i] = behind(at[i])
                tell(o, i, "next", at[i], entry)
            elif k < 0.85:
                at[i] = before(at[i])
                tell(o, i, "previous", at[i], entry)
            elif k < 0.9:
                tell(o, i, "stay", at[i] if at[i] in keys else None, entry)
            elif at[i] in keys:
                keys.remove(at[i])
                o.do(f"go 0 {i} delete")
    got = o.ask(f"check 0 1 {root}")[0]
    if got != ["ok"]:
        raise Wrong(f"our check: {got[:5]}")
    for i in range(3):
        o.do(f"leave 0 {i}")
    o.do("commit 0", "close 0")


def tell(o, i, how, want, entry):
    got = o.one(f"go 0 {i} {how}")
    want = "none" if want is None else entry(want)
    if got.rstrip() != want:
        raise Wrong(f"cursor {i} {how}: ours {got[:60]}, not {want[:60]}")


KINDS = dict(cursors=cursors, write=write, turns=turns, damage=damage, peers=peers, copies=copies)

if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("kind", choices=sorted(KINDS))
    a.add_argument("--from", type=int, default=1, dest="first")
    a.add_argument("--count", type=int, default=100)
    a.add_argument("--steps", type=int, default=60)
    a.add_argument("--bloody", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../build/bloody"))
    a.add_argument("--most", type=int, default=5, help="stop after so many failures")
    a = a.parse_args()
    folder = tempfile.mkdtemp()
    o = Ours(a.bloody)
    bad = skipped = held = 0
    grown = []
    for seed in range(a.first, a.first + a.count):
        try:
            KINDS[a.kind](o, seed, folder, a.steps)
            o.do("wipe ~/w.db", "wipe ~/v.db", "wipe ~/d.db", "wipe ~/p.db")
            now = int(o.one("heap"))
            if held and now > held:
                grown.append((now - held, seed))
            held = now
        except Skipped:
            skipped += 1
            o.close()
            o.start()
        except (Wrong, sqlite3.Error) as e:
            signal.alarm(0)
            bad += 1
            print(f"{a.kind} {seed}: {type(e).__name__} {e}")
            with open(f"{tempfile.gettempdir()}/storage-{a.kind}-{seed}.log", "w") as f:
                f.write("\n".join(o.log) + "\n")
            held = 0
            o.close()
            if bad >= a.most:
                break
            o.start()
        o.log = []
    # Where a file is found to be damaged some memory is lost.
    if len(grown) > 3 and a.kind != "damage":
        bad += 1
        print(f"{a.kind}: what tests leave in memory: {grown[:10]}")
    o.close()
    shutil.rmtree(folder)
    print(f"{a.kind}: {seed - a.first + 1} tests, {bad} bad, {skipped} skipped, up to {largest} pages, {left['-journal']} journals and {left['-wal']} logs left by killed apps")
    sys.exit(bad != 0)
