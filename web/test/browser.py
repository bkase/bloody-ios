"""Drives a headless Chromium over its debugging protocol, with real input events."""
import base64, glob, json, os, re, shutil, subprocess, sys, tempfile, threading, time, urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import websocket

BUTTONS = {"left": 1, "right": 2, "middle": 4}


def find():
    """$CHROMIUM, or one that Playwright installed, or one on the PATH."""
    known = [os.environ.get("CHROMIUM")]
    known += sorted(glob.glob(os.path.expanduser("~/.cache/ms-playwright/chromium-*/chrome-linux*/chrome")), reverse=True)
    known += [shutil.which(n) for n in ("google-chrome", "chromium", "chromium-browser")]
    return next((p for p in known if p and os.path.exists(p)), None)


class Browser:
    def __init__(self, url, width=1600, height=1000, density=1, early=None):
        """`early` is JavaScript to run before the page's own. $CHROMIUM_FLAGS go to the browser."""
        self.home = tempfile.mkdtemp(prefix="canvas-test-")
        self.process = subprocess.Popen(
            [find(), "--headless=new", "--remote-debugging-port=0", f"--user-data-dir={self.home}", "--no-first-run",
             # Without the first of these it may wait forever for a desktop keyring.
             "--password-store=basic", "--disable-background-networking", "--disable-component-update",
             "--no-sandbox", "--hide-scrollbars", f"--window-size={width},{height}", *os.environ.get("CHROMIUM_FLAGS", "").split(), "about:blank"],
            stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
        for line in self.process.stderr:
            if m := re.search(r"ws://([^:/]+):(\d+)/", line):
                host, port = m[1], int(m[2])
                break
        else:
            raise RuntimeError("the browser did not start")
        threading.Thread(target=lambda: [None for _ in self.process.stderr], daemon=True).start()
        with urllib.request.urlopen(f"http://{host}:{port}/json/list") as f:
            tab = next(t for t in json.load(f) if t["type"] == "page")
        self.socket = websocket.connect(host, port, "/" + tab["webSocketDebuggerUrl"].split("/", 3)[3])
        self.number, self.answers, self.ready, self.problems, self.events = 0, {}, threading.Condition(), [], []
        threading.Thread(target=self._listen, daemon=True).start()
        self.held, self.at = 0, (0, 0)
        self.do("Page.enable")
        self.do("Runtime.enable")
        self.do("Log.enable")
        self.do("Emulation.setDeviceMetricsOverride", width=width, height=height, deviceScaleFactor=density, mobile=False)
        if early:
            self.do("Page.addScriptToEvaluateOnNewDocument", source=early)
        self.do("Page.navigate", url=url)

    def _listen(self):
        while (m := self.socket.receive()) is not None:
            m = json.loads(m)
            with self.ready:
                if "id" in m:
                    self.answers[m["id"]] = m
                elif m["method"] == "Runtime.exceptionThrown":
                    self.problems.append(json.dumps(m["params"]["exceptionDetails"])[:600])
                elif m["method"] == "Runtime.consoleAPICalled" and m["params"]["type"] == "error":
                    self.problems.append(json.dumps(m["params"]["args"])[:600])
                elif m["method"].startswith("Tracing."):
                    self.events.append(m)
                self.ready.notify_all()

    def do(self, method, **params):
        with self.ready:
            self.number += 1
            number = self.number
        self.socket.send(json.dumps({"id": number, "method": method, "params": params}))
        with self.ready:
            if not self.ready.wait_for(lambda: number in self.answers, 30):
                raise TimeoutError(method)
            answer = self.answers.pop(number)
        if "error" in answer:
            raise RuntimeError(f"{method}: {answer['error']}")
        return answer["result"]

    def run(self, script):
        """The value of a JavaScript expression, awaited."""
        r = self.do("Runtime.evaluate", expression=script, awaitPromise=True, returnByValue=True)
        if "exceptionDetails" in r:
            raise RuntimeError(json.dumps(r["exceptionDetails"])[:600])
        return r["result"].get("value")

    def move(self, x, y, mods=0):
        self.at = (x, y)
        self.do("Input.dispatchMouseEvent", type="mouseMoved", x=x, y=y, buttons=self.held, button="left" if self.held & 1 else "none", modifiers=mods)

    def down(self, button="left", clicks=1, mods=0):
        self.held |= BUTTONS[button]
        self.do("Input.dispatchMouseEvent", type="mousePressed", x=self.at[0], y=self.at[1], button=button, buttons=self.held, clickCount=clicks, modifiers=mods)

    def up(self, button="left", clicks=1, mods=0):
        self.held &= ~BUTTONS[button]
        self.do("Input.dispatchMouseEvent", type="mouseReleased", x=self.at[0], y=self.at[1], button=button, buttons=self.held, clickCount=clicks, modifiers=mods)

    def click(self, x, y, clicks=1):
        self.move(x, y)
        for i in range(clicks):
            self.down(clicks=i + 1)
            self.up(clicks=i + 1)

    def drag(self, x0, y0, x1, y1, steps=12, button="left", mods=0):
        self.move(x0, y0, mods)
        self.down(button, mods=mods)
        for i in range(1, steps + 1):
            self.move(x0 + (x1 - x0) * i / steps, y0 + (y1 - y0) * i / steps, mods)
        self.up(button, mods=mods)

    def wheel(self, x, y, dx, dy, mods=0):
        """mods as the protocol has them: 1 Alt, 2 Control, 4 Meta, 8 Shift."""
        self.do("Input.dispatchMouseEvent", type="mouseWheel", x=x, y=y, deltaX=dx, deltaY=dy, modifiers=mods)

    def key(self, key, mods=0, hold=False):
        text = {"Enter": "\r"}.get(key, key if len(key) == 1 else "")
        self.do("Input.dispatchKeyEvent", type="keyDown", key=key, text=text, unmodifiedText=text, modifiers=mods)
        if not hold:
            self.key_up(key, mods)

    def key_up(self, key, mods=0):
        self.do("Input.dispatchKeyEvent", type="keyUp", key=key, modifiers=mods)

    def touch(self, kind, *points):
        """kind: touchStart, touchMove or touchEnd, with every finger that is down."""
        self.do("Input.dispatchTouchEvent", type=kind, touchPoints=[{"x": x, "y": y, "id": i} for i, (x, y) in enumerate(points)])

    def shot(self, path):
        data = base64.b64decode(self.do("Page.captureScreenshot", format="png")["data"])
        with open(path, "wb") as f:
            f.write(data)

    def close(self):
        try:
            self.do("Browser.close")
        except (OSError, TimeoutError, RuntimeError):
            pass
        try:
            self.process.wait(5)
        except subprocess.TimeoutExpired:
            self.process.kill()
        shutil.rmtree(self.home, ignore_errors=True)
