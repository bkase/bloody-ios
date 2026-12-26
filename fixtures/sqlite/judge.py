"""Compares our SQLite with the real one, statement by statement: rows, names and types of columns,
errors, changes() and last_insert_rowid().

    python3 -I fixtures/sqlite/judge.py run FILE.sql...        statements of files, see corpus/
    python3 -I fixtures/sqlite/judge.py random [--from N] [--count N] [--steps N]
    python3 -I fixtures/sqlite/judge.py show FILE.sql          what the real one says, as it is compared
    python3 -I fixtures/sqlite/judge.py lines FILE.sql...      the statements as `bloody sql` and fixtures/swift/DbfSql read them
    python3 -I fixtures/sqlite/judge.py lines --from N --count N    the same of random ones
    python3 -I fixtures/sqlite/judge.py apple [FILE.txt...]    against what Apple's 3.43.2 said, see apple/

The real one is the system's libsqlite3, called as an app would call it. Ours is `bloody sql`. When
random statements differ, those that do not matter are left out, and the rest is printed: the same
seed makes the same statements again.
"""
import argparse, ctypes, gzip, os, random, signal, struct, subprocess, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))


# ---- the two ----

class Real:
    """The real SQLite, in this process."""

    def __init__(self, path=":memory:"):
        l = self.l = ctypes.CDLL("libsqlite3.so.0")
        p, i, i64, s = ctypes.c_void_p, ctypes.c_int, ctypes.c_int64, ctypes.c_char_p
        for name, result, args in [
            ("open_v2", i, [s, p, i, s]), ("close_v2", i, [p]), ("prepare_v2", i, [p, s, i, p, p]), ("step", i, [p]), ("finalize", i, [p]),
            ("column_count", i, [p]), ("column_name", s, [p, i]), ("column_decltype", s, [p, i]), ("column_type", i, [p, i]), ("column_int64", i64, [p, i]),
            ("column_double", ctypes.c_double, [p, i]), ("column_blob", p, [p, i]), ("column_text", p, [p, i]), ("column_bytes", i, [p, i]), ("errmsg", s, [p]),
            ("extended_errcode", i, [p]), ("changes", i, [p]), ("total_changes", i, [p]), ("last_insert_rowid", i64, [p]), ("get_autocommit", i, [p]),
            ("stmt_readonly", i, [p]), ("error_offset", i, [p]), ("db_config", i, [p, i, i, p]),
        ]:
            f = getattr(l, "sqlite3_" + name)
            f.restype, f.argtypes = result, args
        self.db = p()
        l.sqlite3_open_v2(path.encode(), ctypes.byref(self.db), 6 | 0x40, None)
        self.settings()

    def settings(self):
        # As Apple's are: what Debian's differ in.
        self.run("PRAGMA recursive_triggers=0")
        self.run("PRAGMA legacy_alter_table=1")
        self.defend(True)

    def defend(self, on):
        """SQLITE_DBCONFIG_DEFENSIVE: nobody writes to the schema's own table."""
        self.l.sqlite3_db_config(self.db, 1010, int(on), None)

    def close(self):
        self.l.sqlite3_close_v2(self.db)

    def run(self, text):
        """What a line of statements says, as lines."""
        if text.startswith(".defensive"):
            self.defend(text.endswith("1"))
            return []
        l, db = self.l, self.db
        out = []
        b = text.encode() + b"\0"
        buffer = ctypes.create_string_buffer(b, len(b))
        at = ctypes.addressof(buffer)
        end = at + len(b) - 1
        while at < end:
            st, tail = ctypes.c_void_p(), ctypes.c_void_p()
            code = l.sqlite3_prepare_v2(db, ctypes.cast(at, ctypes.c_char_p), -1, ctypes.byref(st), ctypes.byref(tail))
            if code:
                out.append(f"error {l.sqlite3_extended_errcode(db)} {l.sqlite3_errmsg(db).decode(errors='replace')} @{l.sqlite3_error_offset(db)}")
                break
            at = tail.value
            if not st:
                continue
            n = l.sqlite3_column_count(st)
            if n:
                out.append("names " + "|".join(quoted(l.sqlite3_column_name(st, i)) for i in range(n)))
                out.append("types " + "|".join(quoted(l.sqlite3_column_decltype(st, i)) for i in range(n)))
            count = 0
            while (code := l.sqlite3_step(st)) == 100:
                out.append("row " + " ".join(self.value(st, i) for i in range(n)))
                count += 1
                if count > 5000:
                    break
            if code not in (100, 101):
                out.append(f"error {l.sqlite3_extended_errcode(db)} {l.sqlite3_errmsg(db).decode(errors='replace')}")
            l.sqlite3_finalize(st)
            out.append(f"end {l.sqlite3_changes(db)} {l.sqlite3_last_insert_rowid(db)} {l.sqlite3_total_changes(db)} {l.sqlite3_get_autocommit(db)}")
            if code not in (100, 101):
                break
        return out

    def value(self, st, i):
        l = self.l
        t = l.sqlite3_column_type(st, i)
        if t == 1:
            return f"i{l.sqlite3_column_int64(st, i)}"
        if t == 2:
            # Real numbers as their bits, and so that one can read them.
            v = l.sqlite3_column_double(st, i)
            return f"r{struct.unpack('<Q', struct.pack('<d', v))[0]:016x}"
        if t == 5:
            return "n"
        p = l.sqlite3_column_blob(st, i) if t == 4 else l.sqlite3_column_text(st, i)
        return ("b" if t == 4 else "t") + ctypes.string_at(p or 0, l.sqlite3_column_bytes(st, i) if p else 0).hex()


def escaped(text):
    """A text of statements as one line."""
    return text.replace("\\", "\\\\").replace("\n", "\\n")


def quoted(b):
    return "-" if b is None else "'" + b.decode(errors="replace").replace("\n", "\\n") + "'"


class Lost(Exception):
    pass


class Ours:
    """`bloody sql`."""

    def __init__(self, bloody, path=":memory:"):
        self.p = subprocess.Popen([bloody, "sql", path], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, errors="replace")

    def close(self):
        self.p.stdin.close()
        self.p.kill()
        self.p.wait()

    def run(self, text):
        out = []
        signal.alarm(20)
        try:
            self.p.stdin.write(escaped(text) + "\n")
            self.p.stdin.flush()
            while True:
                l = self.p.stdout.readline()
                if not l:
                    raise Lost("ours crashed:\n" + self.p.stderr.read()[-3000:])
                if l == ".\n":
                    return out
                out.append(l[:-1])
        except BrokenPipeError:
            raise Lost("ours crashed:\n" + self.p.stderr.read()[-3000:])
        finally:
            signal.alarm(0)


def too_long(*_):
    raise Lost("ours takes too long")


signal.signal(signal.SIGALRM, too_long)


# ---- comparing ----

def readable(line):
    """Values as one can read them."""
    if not line.startswith("row "):
        return line
    out = []
    for w in line[4:].split(" "):
        try:
            if w[:1] == "r":
                w = repr(struct.unpack("<d", struct.pack("<Q", int(w[1:], 16)))[0])
            elif w[:1] == "t":
                w = repr(bytes.fromhex(w[1:]).decode(errors="replace"))
            elif w[:1] == "b":
                w = "x'" + w[1:] + "'"
            elif w[:1] == "i":
                w = w[1:]
            elif w == "n":
                w = "NULL"
        except ValueError:
            pass
        out.append(w)
    return "row " + ", ".join(out)


def alike(statement, a, b):
    """Do both say the same? The order of rows only counts if the statement gives one."""
    if statement.upper().startswith("EXPLAIN QUERY PLAN"):
        a, b = numbered(a), numbered(b)
    if a == b:
        return True
    if "order by" in statement.lower() and "/*any*/" not in statement:
        return False
    rows = lambda x: (sorted(l for l in x if l.startswith("row ")), [l for l in x if not l.startswith("row ")])
    return rows(a) == rows(b)


def by_chance(a, b):
    """Did both give a row a number by chance? They do so after the largest number there is, and from
    then on nothing can be compared."""
    number = lambda x: int(x[-1].split(" ")[2]) if x and x[-1].startswith("end ") else 0
    return number(a) != number(b) and min(number(a), number(b)) > 1 << 40


def numbered(lines):
    """The steps of a plan with numbers from 1: the real ones are places in a program."""
    ids = {"i0": "i0"}
    out = []
    for l in lines:
        w = l.split(" ")
        if w[0] == "row" and len(w) == 5:
            ids[w[1]] = f"i{len(ids)}"
            w[1:3] = ids[w[1]], ids.get(w[2], w[2])
        out.append(" ".join(w))
    return out


def difference(a, b):
    """The lines around the first one that differs."""
    n = 0
    while n < len(a) and n < len(b) and a[n] == b[n]:
        n += 1
    part = lambda x: "".join(f"      {readable(l)[:300]}\n" for l in x[n : n + 4]) or "      (nothing)\n"
    return f"    the real one:\n{part(a)}    ours:\n{part(b)}"


class Skip(Exception):
    pass


# ---- files of statements ----

def statements(text):
    """The statements of a file: each ends with a semicolon at the end of a line. Lines that begin with
    `--` are comments; `.new` begins again with an empty database, `.defensive 0` lets statements write
    to the schema's own table."""
    out, now = [], []
    for l in text.split("\n"):
        if not now and (not l.strip() or l.startswith("--")):
            continue
        if l.startswith("."):
            out.append(l.strip())
            continue
        now.append(l)
        if l.rstrip().endswith(";") and not l.rstrip().endswith("\\;") and not inside_trigger("\n".join(now)):
            out.append("\n".join(now))
            now = []
    return out


def inside_trigger(s):
    w = s.upper().split()
    return w[:1] == ["CREATE"] and "TRIGGER" in w[:4] and w[-1] != "END;"


def run_file(a, path, bad):
    real, ours = Real(), None if a.command == "show" else Ours(a.bloody)
    count = 0
    for s in statements(open(path).read()):
        if s == ".new":
            real.close()
            real = Real()
            if ours:
                ours.close()
                ours = Ours(a.bloody)
            continue
        want = real.run(s)
        if ours is None:
            print(s)
            print("".join(f"    {readable(l)}\n" for l in want), end="")
            continue
        count += 1
        try:
            got = ours.run(s)
        except Lost as e:
            got = [str(e)]
            ours = Ours(a.bloody)
        if not alike(s, want, got):
            bad.append(s)
            if len(bad) <= a.most:
                print(f"{os.path.basename(path)}: {s}\n{difference(want, got)}")
    if ours:
        print(f"{os.path.basename(path)}: {count} statements")
        ours.close()
    real.close()


def run_apple(a, path, bad):
    """A transcript: `> ` and the statements, then the answer, as far as the next one."""
    ours = Ours(a.bloody)
    count, name = 0, os.path.basename(path)
    text = (gzip.open if path.endswith(".gz") else open)(path, "rt").read()
    for part in ("\n" + text).split("\n> ")[1:]:
        s, *want = part.rstrip("\n").split("\n")
        if s.startswith("."):
            ours.close()
            ours = Ours(a.bloody)
            continue
        s = s.replace("\\\\", "\0").replace("\\n", "\n").replace("\0", "\\")
        count += 1
        try:
            got = ours.run(s)
        except Lost as e:
            got = [str(e)]
            ours = Ours(a.bloody)
        if not alike(s, want, got):
            bad.append(s)
            if len(bad) <= a.most:
                print(f"{name}: {s}\n{difference(want, got)}")
    print(f"{name}: {count} statements")
    ours.close()


# ---- random statements ----

def random_lines(a, seed):
    real = Real()
    m = maker_for(seed, real)
    for _ in range(a.steps):
        for s in m.next():
            real.run(s)
            print(escaped(s))
    real.close()


def maker_for(seed, real):
    sys.path.insert(0, HERE)
    import statements as maker

    return maker.Maker(random.Random(seed), lambda s: [l for l in real.run(s)])


def random_test(a, seed):
    """Statements until one differs; what is left of them then, or nothing."""
    real, ours = Real(), Ours(a.bloody)
    made = []
    m = maker_for(seed, real)
    failed = None
    for _ in range(a.steps):
        for s in m.next():
            made.append(s)
            want = real.run(s)
            try:
                got = ours.run(s)
            except Lost as e:
                got = [str(e)]
            if not alike(s, want, got):
                failed = (want, got)
                break
        if failed:
            break
    if failed and by_chance(*failed):
        failed = None
    real.close()
    ours.close()
    if failed:
        made = shrink(a, made)
    return made if failed else None, failed


def differs(a, made):
    real, ours = Real(), Ours(a.bloody)
    try:
        for i, s in enumerate(made):
            want = real.run(s)
            try:
                got = ours.run(s)
            except Lost as e:
                got = [str(e)]
            if not alike(s, want, got):
                # Only the last one may differ, else it is another difference.
                return (want, got) if i == len(made) - 1 else None
    finally:
        real.close()
        ours.close()
    return None


def shrink(a, made):
    """Leaves out statements as long as the last one still differs."""
    until = time.time() + a.shrink
    size = max(len(made) // 2, 1)
    while size and time.time() < until:
        i = 0
        while i < len(made) - 1 and time.time() < until:
            fewer = made[:i] + made[min(i + size, len(made) - 1) :]
            if len(fewer) < len(made) and differs(a, fewer):
                made = fewer
            else:
                i += size
        size //= 2
    return made


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("command", choices=["run", "show", "random", "lines", "apple"])
    a.add_argument("files", nargs="*")
    a.add_argument("--from", type=int, default=1, dest="first")
    a.add_argument("--count", type=int, default=100)
    a.add_argument("--steps", type=int, default=60)
    a.add_argument("--shrink", type=float, default=10, help="seconds to spend on leaving out statements")
    a.add_argument("--most", type=int, default=10, help="stop after so many differences")
    a.add_argument("--bloody", default=os.path.join(HERE, "../../build/bloody"))
    a = a.parse_args()
    if a.command == "lines":
        for f in a.files:
            print(".new " + os.path.basename(f))
            for s in statements(open(f).read()):
                print(escaped(s))
        for seed in range(a.first, a.first + a.count) if not a.files else []:
            print(f".new random {seed}")
            random_lines(a, seed)
        sys.exit()
    if a.command == "apple":
        bad = []
        for f in a.files or sorted(os.path.join(HERE, "apple", x) for x in os.listdir(os.path.join(HERE, "apple"))):
            run_apple(a, f, bad)
        print(f"{len(bad)} statements differ")
        sys.exit(bool(bad))
    if a.command != "random":
        bad = []
        for f in a.files or sorted(os.path.join(HERE, "corpus", x) for x in os.listdir(os.path.join(HERE, "corpus"))):
            run_file(a, f, bad)
        if a.command == "run":
            print(f"{len(bad)} statements differ")
        sys.exit(bool(bad))
    bad = 0
    for seed in range(a.first, a.first + a.count):
        made, failed = random_test(a, seed)
        if made is None:
            continue
        bad += 1
        last = differs(a, made) or failed
        print(f"random {seed}:\n" + "".join(f"  {s};\n" for s in made) + difference(*last))
        if bad >= a.most:
            break
    print(f"{seed - a.first + 1} tests, {bad} differ")
    sys.exit(bool(bad))
