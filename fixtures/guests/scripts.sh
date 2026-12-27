#!/bin/sh
# What the scripts in scripts.app print, as node says it: `sh fixtures/guests/scripts.sh > fixtures/guests/scripts.expected`
cd "$(dirname "$0")/scripts.app"
for f in *.js; do
    echo "== $f"
    TZ=UTC node -e '
        const vm = require("vm"), fs = require("fs");
        const c = vm.createContext({ say: s => console.log(s), queueMicrotask });
        vm.runInContext(`var print = (...a) => say(a.map(x => { try { return Object.is(x, -0) ? "-0" : String(x) } catch (e) { return "?" } }).join(" "))`, c);
        try { vm.runInContext(fs.readFileSync(process.argv[1], "utf8"), c) } catch (e) { console.log("threw " + e) }
        process.on("unhandledRejection", () => {});' "$f"
done
echo "exit 0"
