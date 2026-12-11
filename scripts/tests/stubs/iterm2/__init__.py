# A stand-in for the iterm2 Python module, for scripts/tests/layout.test.sh only: no terminal is touched.
# The app is read from the JSON file $ITERM2_FAKE:
#   {"windows": [{"id": "w1", "tabs": [{"id": "t1", "root": <node>}]}]}
#   <node>: {"s": "<session id>", "tty": "/dev/ttyN", "place": "<tag>", "layout": "<tag>"}  a pane
#        |  {"v": true|false, "c": [<node>, ...]}                       a split: v true = side by side
# Calls that change the app are appended, one JSON line each, to $ITERM2_FAKE_LOG.
import asyncio
import json
import os


class Session:
    def __init__(self, d):
        self.session_id = d["s"]
        self.tty = d.get("tty", "")
        self.place = d.get("place")
        self.layout = d.get("layout")

    async def async_get_variable(self, name):
        if name == "tty":
            return self.tty
        if name == "user.home_place":
            return self.place
        if name == "user.home_layout":
            return self.layout
        return None

    async def async_move_to_new_tab(self, window=None, tab_index=None):
        log({"call": "move_to_new_tab", "session": self.session_id, "window": getattr(window, "window_id", None)})
        return "new-tab"

    async def async_move_to_new_window(self):
        log({"call": "move_to_new_window", "session": self.session_id})
        return "new-window"


class Splitter:
    def __init__(self, d):
        self.vertical = bool(d.get("v"))
        self.children = [node(c) for c in d["c"]]


def node(d):
    return Session(d) if "s" in d else Splitter(d)


def leaves(n):
    if isinstance(n, Session):
        return [n]
    out = []
    for c in n.children:
        out += leaves(c)
    return out


class Tab:
    def __init__(self, d):
        self.tab_id = d["id"]
        r = node(d["root"])
        # iTerm2 gives a lone pane a splitter of one child as its root
        self.root = r if isinstance(r, Splitter) else Splitter.__new__(Splitter)
        if isinstance(r, Session):
            self.root.vertical = False
            self.root.children = [r]
        self.sessions = leaves(self.root)


class Window:
    def __init__(self, d):
        self.window_id = d["id"]
        self.tabs = [Tab(t) for t in d["tabs"]]

    async def async_set_tabs(self, tabs):
        log({"call": "set_tabs", "window": self.window_id, "tabs": [t.tab_id for t in tabs]})


class App:
    def __init__(self, d):
        self.terminal_windows = [Window(w) for w in d["windows"]]

    def get_session_by_id(self, sid):
        for w in self.terminal_windows:
            for t in w.tabs:
                for s in t.sessions:
                    if s.session_id == sid:
                        return s
        return None

    async def async_move_session(self, session, destination, split_vertically, before):
        log({"call": "move_session", "session": session.session_id, "destination": destination.session_id,
             "vertical": split_vertically, "before": before})


def log(d):
    with open(os.environ["ITERM2_FAKE_LOG"], "a") as f:
        f.write(json.dumps(d) + "\n")


async def async_get_app(conn):
    with open(os.environ["ITERM2_FAKE"]) as f:
        return App(json.load(f))


def run_until_complete(coro, retry=False):
    asyncio.run(coro(None))
