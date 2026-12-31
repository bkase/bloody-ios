"""Makes random statements of SQLite that mean something, for judge.py: tables with all kinds of
columns and constraints, and queries, changes and transactions on them. Nothing in them depends on
the order in which rows happen to be found, on the time or on chance."""

WORDS = ["a", "b", "ab", "abc", "Abc", "ABC", "hello", "Hello World", "x y z", "", " ", "10", "10.5", "-3", "1e3", "0x10", "é", "naïve", "😀", "%", "a_c", "z", "zz", "null", "it''s", "tab\\t", "  pad  ", "2024-02-29", "2023-12-31 23:59:59", "12:30"]
NUMBERS = ["0", "1", "-1", "2", "3", "5", "7", "10", "42", "100", "-100", "127", "128", "255", "256", "1000", "65536", "2147483647", "-2147483648", "2147483648", "9007199254740993", "9223372036854775807", "-9223372036854775808", "9223372036854775808"]
REALS = ["0.0", "0.5", "-0.5", "1.0", "1.5", "2.5", "3.14159", "-2.25", "100.0", "1e10", "1e-5", "1.5e300", "123456789.125", "0.1", "1e15", "1e16", "123456789012345678.0"]
BLOBS = ["x''", "x'00'", "x'61'", "x'616263'", "x'ff00ff'", "x'31'", "x'313233'"]
TYPES = ["INTEGER", "INT", "TEXT", "REAL", "BLOB", "NUMERIC", "", "VARCHAR(20)", "BOOLEAN", "DOUBLE", "FLOAT", "DECIMAL(10,2)", "DATE", "CHAR(3)", "BIGINT", "ANY"]
COLLATIONS = ["BINARY", "NOCASE", "RTRIM"]

# Functions, how many arguments they take, and what kind: n number, t text, e anything, i small integer.
FUNCTIONS = [
    ("abs", "n"), ("char", "ii"), ("coalesce", "ee"), ("coalesce", "eee"), ("hex", "e"), ("ifnull", "ee"), ("iif", "eee"), ("instr", "tt"),
    ("length", "e"), ("lower", "t"), ("upper", "t"), ("ltrim", "t"), ("rtrim", "t"), ("trim", "t"), ("trim", "tt"), ("ltrim", "tt"), ("max", "ee"),
    ("min", "ee"), ("max", "eee"), ("nullif", "ee"), ("quote", "e"), ("replace", "ttt"), ("round", "n"), ("round", "ni"), ("sign", "n"), ("substr", "ti"),
    ("substr", "tii"), ("substring", "tii"), ("typeof", "e"), ("unicode", "t"), ("unhex", "t"), ("concat", "ee"), ("concat_ws", "tee"), ("octet_length", "e"),
    ("printf", "F"), ("format", "F"), ("zeroblob", "i"), ("likely", "e"), ("unlikely", "e"), ("date", "D"), ("time", "D"), ("datetime", "D"),
    ("julianday", "D"), ("strftime", "S"), ("unixepoch", "D"), ("json", "J"), ("json_array", "ee"), ("json_extract", "JP"), ("json_type", "J"),
    ("json_type", "JP"), ("json_valid", "t"), ("json_quote", "e"), ("json_array_length", "J"), ("json_object", "te"), ("json_set", "JPe"),
    ("json_insert", "JPe"), ("json_replace", "JPe"), ("json_remove", "JP"), ("json_patch", "JJ"), ("floor", "n"), ("ceil", "n"), ("trunc", "n"),
    ("mod", "nn"), ("sqrt", "n"), ("pow", "ni"),
]
# The system SQLite used for comparison has these, but the target platform ships SQLite 3.43 in version 18.6.
TOO_NEW = {"concat", "concat_ws", "octet_length"}
FUNCTIONS = [f for f in FUNCTIONS if f[0] not in TOO_NEW]
DATES = ["'2024-02-29'", "'2023-12-31 23:59:59'", "'2000-01-01T12:00'", "2451545.0", "0", "'12:30:45.678'", "1704067200", "'2024-02-30'", "'nonsense'"]
MODIFIERS = ["'+1 day'", "'-1 month'", "'+3 years'", "'start of month'", "'start of year'", "'start of day'", "'weekday 0'", "'weekday 3'", "'unixepoch'", "'julianday'", "'auto'", "'+90 minutes'", "'-1.5 hours'", "'+00:30'", "'subsec'", "'+10 seconds'"]
JSONS = ["'{\"a\":1,\"b\":[1,2,{\"c\":\"x\"}]}'", "'[1,2.5,\"three\",null,true]'", "'{}'", "'[]'", "'\"text\"'", "'12'", "'{\"a\":{\"b\":{\"c\":[10,20]}}}'", "'{\"a\":'", "'{a:1, b:''x''}'", "NULL"]
PATHS = ["'$'", "'$.a'", "'$.b'", "'$.b[0]'", "'$.b[2].c'", "'$[1]'", "'$[#-1]'", "'$.a.b.c'", "'$.x'", "'$[9]'"]


class Table:
    def __init__(self, name, view):
        self.name, self.view = name, view
        self.columns = []
        # Which of them can be written, and the one that is the rowid.
        self.own = []
        self.key = None


class Maker:
    def __init__(self, r, ask):
        self.r, self.ask = r, ask
        self.made = 0
        self.tables = []
        self.points = []
        self.open = False
        self.first = True

    # ---- expressions ----

    def pick(self, *choices):
        return self.r.choice(choices)

    def literal(self):
        r = self.r
        k = r.randrange(10)
        if k < 4:
            return r.choice(NUMBERS[:14] if r.random() < 0.8 else NUMBERS)
        if k < 5:
            return r.choice(REALS)
        if k < 8:
            return "'" + r.choice(WORDS) + "'"
        if k < 9:
            return "NULL"
        return r.choice(BLOBS)

    def argument(self, kind, scope, depth):
        r = self.r
        if kind == "n":
            return self.expression(scope, depth) if r.random() < 0.6 else r.choice(NUMBERS[:16] + REALS[:12])
        if kind == "i":
            return str(r.choice([0, 1, 2, 3, -1, -2, 5]))
        if kind == "t":
            return self.expression(scope, depth) if r.random() < 0.6 else "'" + r.choice(WORDS) + "'"
        if kind == "J":
            return r.choice(JSONS)
        if kind == "P":
            return r.choice(PATHS)
        if kind == "D":
            return ", ".join([r.choice(DATES)] + [r.choice(MODIFIERS) for _ in range(r.randrange(3))])
        if kind == "S":
            return "'" + r.choice(["%Y-%m-%d", "%H:%M:%f", "%j %w %W", "%s", "%J", "%%%d", "%Y %m %H %S", "%x"]) + "', " + self.argument("D", scope, depth)
        if kind == "F":
            f = r.choice(["%d", "%5d|%-5d|", "%s", "%q", "%Q", "%.3f", "%g", "%e", "%x", "%08.2f", "%c", "%%", "%+d", "%,d", "%10s|", "%-10s|", "%.2s", "%i %s", "%w", "%o", "%X", "%!.10g", "%05d"])
            return ", ".join(["'" + f + "'"] + [self.expression(scope, depth) for _ in range(r.randrange(3))])
        return self.expression(scope, depth)

    def expression(self, scope, depth=2):
        """Something with a value; `scope` are the columns it may use, as they are written."""
        r = self.r
        if depth <= 0 or r.random() < 0.3:
            return r.choice(scope) if scope and r.random() < 0.65 else self.literal()
        e = lambda: self.expression(scope, depth - 1)
        k = r.randrange(24)
        if k < 5:
            return f"({e()} {r.choice(['+', '-', '*', '/', '%', '||', '&', '|', '<<', '>>'])} {e()})"
        if k < 8:
            return f"({e()} {r.choice(['=', '<>', '<', '<=', '>', '>=', 'IS', 'IS NOT', '==', '!=', 'IS NOT DISTINCT FROM', 'IS DISTINCT FROM'])} {e()})"
        if k < 10:
            return f"({e()} {r.choice(['AND', 'OR'])} {e()})"
        if k == 10:
            return self.pick(f"(NOT {e()})", f"(- {e()})", f"(~ {e()})", f"(+ {e()})")
        if k == 11:
            return f"({e()} {r.choice(['ISNULL', 'NOTNULL', 'IS NULL', 'IS NOT NULL', 'IS TRUE', 'IS NOT FALSE'])})"
        if k == 12:
            return f"({e()} {self.pick('', 'NOT ')}BETWEEN {e()} AND {e()})"
        if k == 13:
            return f"({e()} {self.pick('', 'NOT ')}IN ({', '.join(e() for _ in range(r.randrange(4)))}))"
        if k == 14:
            like = r.choice(["'a%'", "'%b%'", "'_b_'", "'%'", "'ABC'", "'%c'", "'10%'"])
            # As a text: whether blobs are like anything depends on how the real one was built.
            what = f"CAST({e()} AS TEXT)"
            return f"({what} {self.pick('', 'NOT ')}LIKE {like})" if r.random() < 0.7 else f"({what} GLOB {r.choice([chr(39) + x + chr(39) for x in ['a*', '*b*', '?b?', '[a-c]*', '[^a]*', '*']])})"
        if k == 15:
            n = r.randrange(1, 3)
            base = self.pick("", e() + " ")
            whens = " ".join(f"WHEN {e()} THEN {e()}" for _ in range(n))
            return f"CASE {base}{whens}{self.pick('', ' ELSE ' + e())} END"
        if k == 16:
            return f"CAST({e()} AS {r.choice(['INTEGER', 'TEXT', 'REAL', 'BLOB', 'NUMERIC'])})"
        if k == 17:
            return f"({e()} COLLATE {r.choice(COLLATIONS)})"
        if k == 18 and self.tables:
            return self.subquery(scope, depth - 1)
        name, kinds = r.choice(FUNCTIONS)
        return f"{name}({', '.join(self.argument(x, scope, depth - 1) for x in kinds)})"

    def subquery(self, scope, depth):
        r = self.r
        t = r.choice(self.tables)
        a = self.alias()
        inner = [f"{a}.{c}" for c in t.columns]
        where = self.expression(inner + scope, depth)
        k = r.randrange(3)
        if k == 0:
            return f"{self.pick('', 'NOT ')}EXISTS (SELECT 1 FROM {t.name} AS {a} WHERE {where})"
        if k == 1:
            return f"({self.expression(scope, depth)} {self.pick('', 'NOT ')}IN (SELECT {r.choice(inner)} FROM {t.name} AS {a} WHERE {where}))"
        one = r.choice([f"max({r.choice(inner)})", f"min({r.choice(inner)})", "count(*)", f"total({r.choice(inner)})"])
        return f"(SELECT {one} FROM {t.name} AS {a} WHERE {where})"

    def alias(self):
        self.made += 1
        return f"q{self.made}"

    def aggregate(self, scope):
        r = self.r
        x = self.expression(scope, 1)
        d = self.pick("", "", "DISTINCT ")
        out = r.choice(["count(*)", f"count({d}{x})", f"sum({d}{x})", f"total({d}{x})", f"avg({d}{x})", f"min({x})", f"max({x})", f"count({x})", f"sum({x})"])
        if r.random() < 0.15:
            out += f" FILTER (WHERE {self.expression(scope, 1)})"
        return out

    # ---- queries ----

    def source(self):
        """What is after FROM, and which columns there are then."""
        r = self.r
        if not self.tables:
            return "", []
        n = r.choice([1, 1, 1, 2, 2, 3])
        out, scope = "", []
        for i in range(n):
            t = r.choice(self.tables)
            a = self.alias()
            columns = [f"{a}.{c}" for c in t.columns]
            if r.random() < 0.15:
                part = f"(SELECT * FROM {t.name} WHERE {self.expression(list(t.columns), 1)}) AS {a}"
            else:
                part = f"{t.name} AS {a}"
            if i == 0:
                out = part
            else:
                k = r.randrange(6)
                join = ["CROSS JOIN", "JOIN", "LEFT JOIN", "JOIN", "LEFT JOIN", ","][k]
                on = "" if k in (0, 5) else f" ON {r.choice(scope)} {r.choice(['=', '=', '=', '<', 'IS'])} {r.choice(columns)}"
                out += (", " if join == "," else f" {join} ") + part + on
            scope += columns
        return " FROM " + out, scope

    def query(self, depth=2):
        """A query whose rows are the same whatever way they are found."""
        r = self.r
        k = r.random()
        if k < 0.08:
            n = r.randrange(1, 4)
            op = r.choice(["UNION", "UNION ALL", "INTERSECT", "EXCEPT"])
            return f" {op} ".join(self.simple(depth, n) for _ in range(r.randrange(2, 4))) + f" ORDER BY {', '.join(str(i + 1) for i in range(n))}"
        if k < 0.14:
            limit = r.randrange(1, 12)
            return f"WITH RECURSIVE c(x, y) AS (SELECT 1, {self.literal()} UNION ALL SELECT x + 1, {self.expression(['x', 'y'], 1)} FROM c WHERE x < {limit}) SELECT * FROM c ORDER BY x"
        if k < 0.22 and self.tables:
            return self.windows()
        n = r.randrange(1, 5)
        q = self.simple(depth, n)
        if r.random() < 0.5:
            q += " ORDER BY " + ", ".join(f"{i + 1}{self.pick('', '', ' DESC', ' ASC', ' NULLS LAST', ' DESC NULLS FIRST')}" for i in r.sample(range(n), n))
            if r.random() < 0.4:
                q += f" LIMIT {r.randrange(6)}" + self.pick("", f" OFFSET {r.randrange(4)}")
        return q

    def simple(self, depth, n):
        r = self.r
        source, scope = self.source()
        where = f" WHERE {self.expression(scope, depth)}" if source and r.random() < 0.6 else ""
        if source and r.random() < 0.3:
            # Groups: only their keys and what is made of all of their rows.
            keys = [self.expression(scope, 1) for _ in range(r.randrange(0, 3))]
            keys = [k for k in keys if not k.lstrip("-").replace(".", "").isdigit()]
            columns = [r.choice(keys) if keys and r.random() < 0.4 else self.aggregate(scope) for _ in range(n)]
            having = f" HAVING {self.aggregate(scope)} {r.choice(['>', '<', '='])} {r.randrange(5)}" if keys and r.random() < 0.3 else ""
            return f"SELECT {', '.join(columns)}{source}{where}" + (f" GROUP BY {', '.join(keys)}" if keys else "") + having
        columns = [self.expression(scope, depth) for _ in range(n)]
        return f"SELECT {self.pick('', '', '', 'DISTINCT ')}{', '.join(columns)}{source}{where}"

    def windows(self):
        r = self.r
        t = r.choice(self.tables)
        c = list(t.columns)
        order = ", ".join(c)
        part = self.pick("", f"PARTITION BY {r.choice(c)} ")
        frame = r.choice(["", "", " ROWS BETWEEN 1 PRECEDING AND CURRENT ROW", " ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING", " ROWS BETWEEN CURRENT ROW AND 2 FOLLOWING", " GROUPS BETWEEN 1 PRECEDING AND 1 FOLLOWING", " RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW EXCLUDE CURRENT ROW", " ROWS 2 PRECEDING EXCLUDE TIES"])
        x = r.choice(c)
        f = r.choice(["row_number()", "rank()", "dense_rank()", "percent_rank()", "cume_dist()", f"ntile({r.randrange(1, 5)})", f"lag({x})", f"lag({x}, 2, 'none')", f"lead({x})", f"first_value({x})", f"last_value({x})", f"nth_value({x}, 2)", f"count({x})", f"min({x})", f"max({x})", f"count(*)"])
        return f"SELECT {order}, {f} OVER ({part}ORDER BY {order}{frame}) FROM {t.name} ORDER BY {order}, {len(c) + 1}"

    # ---- tables ----

    def look(self):
        """Which tables and views there are, asked of the real one."""
        self.tables = []
        text = lambda w: bytes.fromhex(w[1:]).decode()
        for l in self.ask("SELECT m.type, m.name, p.name, p.hidden, p.pk = 1 AND p.type = 'INTEGER' FROM sqlite_schema m, pragma_table_xinfo(m.name) p WHERE m.type IN ('table', 'view') AND m.name NOT LIKE 'sqlite_%' ORDER BY m.name, p.cid"):
            if not l.startswith("row "):
                continue
            kind, name, column, hidden, key = l[4:].split(" ")
            if not self.tables or self.tables[-1].name != text(name):
                self.tables.append(Table(text(name), text(kind) == "view"))
            t = self.tables[-1]
            t.columns.append(text(column))
            if hidden == "i0":
                t.own.append(text(column))
            if key == "i1":
                t.key = text(column)

    def create(self):
        r = self.r
        self.made += 1
        name = f"t{self.made}"
        n = r.randrange(1, 6)
        columns, names = [], []
        without = r.random() < 0.15
        strict = r.random() < 0.08
        key = r.random()
        for i in range(n):
            c = "abcdef"[i]
            names.append(c)
            type_ = r.choice(["INTEGER", "INT", "TEXT", "REAL", "BLOB", "ANY"] if strict else TYPES)
            words = [c, type_]
            if i == 0 and (without or key < 0.5):
                if not without and r.random() < 0.7:
                    words = [c, "INTEGER PRIMARY KEY" + self.pick("", "", " AUTOINCREMENT", " ON CONFLICT REPLACE")]
                else:
                    words.append(f"PRIMARY KEY{self.pick('', ' DESC')}")
            else:
                if r.random() < 0.15:
                    words.append("NOT NULL" + self.pick("", " ON CONFLICT IGNORE"))
                if r.random() < 0.15:
                    words.append("UNIQUE" + self.pick("", " ON CONFLICT REPLACE"))
                if r.random() < 0.25:
                    words.append(f"DEFAULT {self.pick(self.literal(), '(' + self.expression([], 1) + ')')}")
                if r.random() < 0.15:
                    words.append(f"COLLATE {r.choice(COLLATIONS)}")
                if r.random() < 0.1:
                    words.append(f"CHECK ({c} {self.pick('IS NOT 7', '<> 3', 'IS NULL OR length(' + c + ') < 40')})")
                elif r.random() < 0.08 and i > 0:
                    words = [c, type_, f"{self.pick('GENERATED ALWAYS ', '')}AS ({self.expression(names[:i], 1)}) {self.pick('STORED', 'VIRTUAL', '')}"]
            columns.append(" ".join(w for w in words if w))
        if n > 2 and r.random() < 0.15:
            columns.append(f"UNIQUE ({', '.join(r.sample(names[1:], 2))})")
        if self.tables and r.random() < 0.1:
            columns.append(f"FOREIGN KEY ({names[-1]}) REFERENCES {r.choice(self.tables).name} {self.pick('', 'ON DELETE CASCADE', 'ON DELETE SET NULL', 'ON UPDATE CASCADE')}")
        options = [x for x, on in (("WITHOUT ROWID", without), ("STRICT", strict)) if on]
        return f"CREATE {self.pick('', '', '', 'TEMP ')}TABLE {name}({', '.join(columns)}){' ' + ', '.join(options) if options else ''}"

    def index(self):
        r = self.r
        t = self.real_table()
        if not t:
            return self.create()
        self.made += 1
        parts = []
        for c in r.sample(t.columns, min(len(t.columns), r.randrange(1, 4))):
            parts.append((c if r.random() < 0.85 else r.choice([f"lower({c})", f"abs({c})", f"{c} + 1", f"length({c})"])) + self.pick("", "", f" COLLATE {r.choice(COLLATIONS)}") + self.pick("", "", " DESC"))
        where = f" WHERE {r.choice(t.columns)} {r.choice(['IS NOT NULL', '> 3', '<> 10', 'IS NULL'])}" if r.random() < 0.15 else ""
        return f"CREATE {self.pick('', '', '', 'UNIQUE ')}INDEX x{self.made} ON {t.name}({', '.join(parts)}){where}"

    def real_table(self):
        tables = [t for t in self.tables if not t.view]
        return self.r.choice(tables) if tables else None

    def view(self):
        self.made += 1
        t = self.r.choice(self.tables)
        n = self.r.randrange(1, 4)
        return f"CREATE VIEW v{self.made}({', '.join('abc'[:n])}) AS SELECT {', '.join(self.expression(list(t.columns), 1) for _ in range(n))} FROM {t.name}"

    def trigger(self):
        r = self.r
        t, to = self.real_table(), self.real_table()
        if not t:
            return self.create()
        self.made += 1
        what = r.choice(["INSERT", "UPDATE", "DELETE", f"UPDATE OF {t.columns[-1]}"])
        scope = [f"new.{c}" for c in t.columns] if what != "DELETE" else []
        scope += [f"old.{c}" for c in t.columns] if what != "INSERT" else []
        when = f" WHEN {self.expression(scope, 1)}" if r.random() < 0.3 else ""
        body = self.pick(
            f"INSERT OR IGNORE INTO {to.name}({to.columns[-1]}) VALUES({self.expression(scope, 1)})",
            f"UPDATE OR IGNORE {to.name} SET {to.columns[-1]} = {self.expression(scope, 1)} WHERE {to.columns[0]} = {r.choice(scope)}",
            f"DELETE FROM {to.name} WHERE {to.columns[0]} = {r.choice(scope)}",
            f"SELECT RAISE({self.pick('IGNORE', 'ABORT, ' + chr(39) + 'no' + chr(39), 'FAIL, ' + chr(39) + 'stop' + chr(39))}) WHERE {self.expression(scope, 1)}",
        )
        return f"CREATE TRIGGER g{self.made} {self.pick('BEFORE', 'AFTER')} {what} ON {t.name}{when} BEGIN {body}; END"

    # ---- changes ----

    def insert(self, t):
        r = self.r
        own = t.own if t.own and r.random() < 0.98 else t.columns
        columns = own if r.random() < 0.7 else r.sample(own, r.randrange(1, len(own) + 1))
        verb = self.pick("INSERT", "INSERT", "INSERT OR IGNORE", "INSERT OR REPLACE", "REPLACE", "INSERT OR FAIL")
        if r.random() < 0.12 and self.tables:
            o = r.choice(self.tables)
            order = ", ".join(str(i + 1) for i in range(len(columns)))
            values = f"SELECT {', '.join(self.expression(list(o.columns), 1) for _ in columns)} FROM {o.name} ORDER BY {order} LIMIT {r.randrange(1, 8)}"
        elif r.random() < 0.03:
            return f"INSERT INTO {t.name} DEFAULT VALUES"
        else:
            values = "VALUES" + ", ".join("(" + ", ".join(self.value(c == t.key) for c in columns) + ")" for _ in range(r.choice([1, 1, 2, 5])))
        s = f"{verb} INTO {t.name}({', '.join(columns)}) {values}"
        if verb == "INSERT" and values.startswith("VALUES") and r.random() < 0.2:
            s += self.pick(" ON CONFLICT DO NOTHING", f" ON CONFLICT DO UPDATE SET {t.columns[-1]} = excluded.{t.columns[-1]}", f" ON CONFLICT({t.columns[0]}) DO UPDATE SET {t.columns[-1]} = {self.expression(['excluded.' + c for c in t.columns] + list(t.columns), 1)}")
        if r.random() < 0.1:
            s += f" RETURNING {self.pick('*', self.expression(list(t.columns), 1))}"
        return s

    def value(self, key):
        r = self.r
        if key and r.random() < 0.95:
            return r.choice(["NULL", str(r.randrange(1, 60)), str(r.randrange(1, 60)), r.choice(NUMBERS)])
        return self.literal() if r.random() < 0.85 else self.expression([], 1)

    def update(self, t):
        r = self.r
        own = t.own or t.columns
        sets = ", ".join(f"{c} = {self.value(True) if c == t.key else self.expression(list(t.columns), 1)}" for c in r.sample(own, min(len(own), r.randrange(1, 3))))
        where = f" WHERE {self.expression(list(t.columns), 2)}" if r.random() < 0.8 else ""
        return f"UPDATE {self.pick('', '', 'OR IGNORE ', 'OR REPLACE ')}{t.name} SET {sets}{where}" + (f" RETURNING {', '.join(t.columns)}" if r.random() < 0.1 else "")

    def all_of(self, t):
        """Everything in a table, as a judge of what a change has done."""
        order = ", ".join(str(i + 1) for i in range(len(t.columns)))
        return f"SELECT {', '.join(t.columns)}, {', '.join('typeof(' + c + ')' for c in t.columns)} FROM {t.name} ORDER BY {order}"

    def next(self):
        """The next statements: a few that belong together."""
        r = self.r
        if self.first:
            self.first = False
            out = []
            if r.random() < 0.2:
                out.append(f"PRAGMA page_size = {r.choice([512, 1024, 8192])}")
            if r.random() < 0.15:
                out.append(f"PRAGMA encoding = '{r.choice(['UTF-16le', 'UTF-16be'])}'")
            if r.random() < 0.15:
                out.append(f"PRAGMA auto_vacuum = {r.choice([1, 2])}")
            if r.random() < 0.3:
                out.append("PRAGMA foreign_keys = ON")
            return out + [self.create()]
        self.look()
        k = r.random()
        t = self.real_table()
        if not t or k < 0.06:
            return [self.create()]
        if k < 0.12:
            return [self.index()]
        if k < 0.14:
            return [self.view()]
        if k < 0.17:
            return [self.trigger()]
        if k < 0.18:
            what = self.pick(
                f"RENAME TO r{self.made}x{r.randrange(1000)}",
                f"ADD COLUMN n{r.randrange(1000)} {r.choice(TYPES)}{self.pick('', ' DEFAULT 5')}",
                f"DROP COLUMN {r.choice(t.columns)}",
                f"RENAME COLUMN {r.choice(t.columns)} TO m{r.randrange(1000)}",
            )
            return [f"ALTER TABLE {t.name} {what}", "SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY name"]
        if k < 0.19:
            return [f"DROP {self.pick(f'TABLE {t.name}', f'TABLE IF EXISTS {t.name}')}"]
        if k < 0.23:
            return [self.begin()]
        if k < 0.24:
            return [self.pick("PRAGMA integrity_check", "PRAGMA quick_check", f"PRAGMA table_info({t.name})", f"PRAGMA index_list({t.name})", f"PRAGMA table_xinfo({t.name})", f"PRAGMA foreign_key_list({t.name})", "PRAGMA foreign_key_check", "PRAGMA user_version", "PRAGMA page_count", "ANALYZE", "REINDEX", "VACUUM")]
        if k < 0.5:
            return [self.insert(t), self.all_of(t)]
        if k < 0.6:
            return [self.update(t), self.all_of(t)]
        if k < 0.65:
            return [f"DELETE FROM {t.name}" + (f" WHERE {self.expression(list(t.columns), 2)}" if r.random() < 0.9 else ""), self.all_of(t)]
        return [self.query()]

    def begin(self):
        r = self.r
        k = r.randrange(5)
        if not self.open and k < 3:
            self.open = True
            self.points = []
            return self.pick("BEGIN", "BEGIN IMMEDIATE", "BEGIN EXCLUSIVE", "SAVEPOINT s0")
        if k == 3:
            self.points.append(f"s{len(self.points) + 1}")
            return f"SAVEPOINT {self.points[-1]}"
        if self.points and r.random() < 0.7:
            return self.pick("ROLLBACK TO ", "RELEASE ") + r.choice(self.points)
        self.open = False
        self.points = []
        return self.pick("COMMIT", "END", "ROLLBACK")
