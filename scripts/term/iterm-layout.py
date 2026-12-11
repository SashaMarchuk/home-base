#!/usr/bin/env python3
# iterm-layout.py: pane grids and tab order in iTerm2 windows, through the iTerm2 Python API.
# term.sh runs it with the interpreter that term.iterm_python names (.local/config), as it runs iterm-move.py.
# Nothing is typed into any tab; a moved pane keeps its process running.
#
#   iterm-layout.py plan <place> <cols> <rows> <tty>... [--skip <tty>] [--layout <layout>]
#     Where a new session of <place> goes in the window that holds the first listed tty that still has a tab:
#     the first tab (in tab order) that is a grid of <place> with a free cell. A tab is a grid of <place> when every
#     pane in it carries the tag user.home_place = <place> (an untagged pane that runs only a login shell, such as the
#     owner's own idle shell, takes a cell and is allowed) and the panes form columns of rows (a row of panes, each
#     column split into rows only). Cells fill row by row: the first row up to <cols> columns, then the second row
#     column by column, up to <rows> rows. A cell left by a closed pane is filled first.
#     --skip <tty>: the tab that holds this tty is never picked (a pane that is about to move).
#     --layout <layout>: a pane whose tag user.home_layout is set to another layout (as "tabs" for a session that wants
#     a tab of its own) keeps its tab out of the grid; a pane tagged before layouts existed (no such tag) does not.
#     Cells are only added: a column whose panes all closed while the other columns keep their rows is not made again
#     (iTerm2 would nest the split inside a column), so such a tab takes fewer sessions until it empties.
#     -> "split <session id> v" (a new column right of that pane) | "split <session id> h" (a new row under it)
#      | "tab" (no grid tab has room: a new tab in that window)
#   iterm-layout.py move <tty> <session id> v|h
#     The pane on <tty> leaves its tab and becomes a pane right of (v) or under (h) that session.
#     -> "MOVED <tty>"; a tab left without panes closes, and so does a window left without tabs
#   iterm-layout.py untitle <tty>
#     A tab split into panes whose title was set (when it held one session) loses that title, so each pane shows its
#     own session's name. -> "UNTITLED <tty>" | "SAME <tty>"
#   iterm-layout.py order <tty>=<key>...
#     The tabs of the window that holds the first listed tty are sorted by key (a whole number; a tab takes the
#     smallest key of its panes; a tab with no listed pane keeps the place after the tab before it). The sort is
#     stable: equal keys keep their order. -> "ORDERED <window>" | "SAME <window>"
#   exit 4 when a tty has no tab, 3 when the API refuses or cannot be reached, 2 on usage.
import subprocess
import sys

try:
    import iterm2
except ImportError:
    print("iterm-layout: the iterm2 Python module is not installed for this interpreter", file=sys.stderr)
    sys.exit(3)


def dev(t):
    return t if t.startswith("/dev/") else "/dev/" + t


def usage():
    print("usage: iterm-layout.py plan <place> <cols> <rows> <tty>... [--skip <tty>] | move <tty> <session id> v|h"
          " | untitle <tty> | order <tty>=<key>...", file=sys.stderr)
    sys.exit(2)


SHELLS = ("zsh", "bash", "ksh", "sh")


def lone_shell(tty):
    """The tty runs only a login shell (login and one shell, or the shell alone): nothing of anyone's work."""
    try:
        out = subprocess.run(["ps", "-o", "command=", "-t", tty.replace("/dev/", "")],
                             capture_output=True, text=True, timeout=10).stdout
    except Exception:
        return False
    cmds = [c.strip() for c in out.splitlines() if c.strip()]
    shells = [c for c in cmds if c.split()[0].lstrip("-").rsplit("/", 1)[-1] in SHELLS and len(c.split()) <= 2
              and (len(c.split()) == 1 or c.split()[1] == "-l")]
    rest = [c for c in cmds if c not in shells and not c.startswith("/usr/bin/login ")]
    return len(shells) == 1 and not rest


def columns(tab):
    """The panes of a tab as columns of rows (top to bottom), or None when the tab has another shape."""
    root = tab.root
    kids = root.children
    if all(isinstance(k, iterm2.Session) for k in kids):
        if root.vertical or len(kids) == 1:
            return [[k] for k in kids]
        return [list(kids)]   # one column split into rows
    if not root.vertical:
        return None
    cols = []
    for k in kids:
        if isinstance(k, iterm2.Session):
            cols.append([k])
        elif not k.vertical and all(isinstance(c, iterm2.Session) for c in k.children):
            cols.append(list(k.children))
        else:
            return None
    return cols


def cell(cols, ncols, nrows):
    """-> (session, "v"|"h") for the next free cell, or None when the grid is full."""
    if sum(len(c) for c in cols) >= ncols * nrows:
        return None
    if all(len(c) == 1 for c in cols) and len(cols) < ncols:
        return cols[-1][0], "v"
    low = min(len(c) for c in cols)
    if low >= nrows:
        return None
    for c in cols:
        if len(c) == low:
            return c[-1], "h"
    return None


rc = 0
argv = sys.argv[1:]
if not argv:
    usage()
verb, args = argv[0], argv[1:]


async def where(app):
    out = {}
    for w in app.terminal_windows:
        for t in w.tabs:
            for s in t.sessions:
                out[await s.async_get_variable("tty")] = (w, t, s)
    return out


async def plan(app):
    global rc
    skip = None
    want = None
    rest = list(args)
    if "--skip" in rest:
        i = rest.index("--skip")
        if i + 1 >= len(rest):
            usage()
        skip = dev(rest[i + 1])
        del rest[i:i + 2]
    if "--layout" in rest:
        i = rest.index("--layout")
        if i + 1 >= len(rest):
            usage()
        want = rest[i + 1]
        del rest[i:i + 2]
    if len(rest) < 4:
        usage()
    place, ncols, nrows, ttys = rest[0], rest[1], rest[2], rest[3:]
    try:
        ncols, nrows = int(ncols), int(nrows)
    except ValueError:
        usage()
    if ncols < 1 or nrows < 1:
        usage()
    at = await where(app)
    win = next((at[dev(t)][0] for t in ttys if dev(t) in at), None)
    if win is None:
        print("iterm-layout: no tab on %s" % " ".join(ttys), file=sys.stderr)
        rc = 4
        return
    for t in win.tabs:
        if skip is not None and skip in at and at[skip][1].tab_id == t.tab_id:
            continue
        # every pane of the place, or an untagged lone shell; and at least one pane of the place (a tab of shells only is
        # nobody's grid)
        own, ok = 0, True
        for s in t.sessions:
            tag = await s.async_get_variable("user.home_place")
            lay = await s.async_get_variable("user.home_layout")
            if tag == place and (want is None or lay in (None, "", want)):
                own += 1
            elif not (tag in (None, "") and lone_shell(await s.async_get_variable("tty"))):
                ok = False
                break
        if not ok or own == 0:
            continue
        cols = columns(t)
        if cols is None:
            continue
        c = cell(cols, ncols, nrows)
        if c is not None:
            print("split %s %s" % (c[0].session_id, c[1]))
            return
    print("tab")


async def move(app):
    global rc
    if len(args) != 3 or args[2] not in ("v", "h"):
        usage()
    tty, dest_id, d = args
    at = await where(app)
    if dev(tty) not in at:
        print("iterm-layout: no tab on %s" % tty, file=sys.stderr)
        rc = 4
        return
    s = at[dev(tty)][2]
    dest = app.get_session_by_id(dest_id)
    if dest is None:
        print("iterm-layout: no pane %s" % dest_id, file=sys.stderr)
        rc = 4
        return
    if dest.session_id == s.session_id:
        print("SAME %s" % tty)
        return
    # checked on iTerm2 3.7.9: "before" False puts the pane right of the destination in a vertical split, but above
    # it in a horizontal one; True puts it under. So the pane lands after the destination with before = (d == "h").
    await app.async_move_session(s, dest, d == "v", d == "h")
    print("MOVED %s" % tty)


async def untitle(app):
    global rc
    if len(args) != 1:
        usage()
    at = await where(app)
    if dev(args[0]) not in at:
        print("iterm-layout: no tab on %s" % args[0], file=sys.stderr)
        rc = 4
        return
    t = at[dev(args[0])][1]
    if len(t.sessions) > 1 and (await t.async_get_variable("titleOverride") or ""):
        await t.async_set_title("")
        print("UNTITLED %s" % args[0])
        return
    print("SAME %s" % args[0])


async def order(app):
    global rc
    keys = {}
    first = None
    for a in args:
        if "=" not in a:
            usage()
        t, k = a.split("=", 1)
        try:
            keys[dev(t)] = int(k)
        except ValueError:
            usage()
        first = first or dev(t)
    if first is None:
        usage()
    at = await where(app)
    win = next((at[t][0] for t in keys if t in at), None)
    if win is None:
        print("iterm-layout: no tab on %s" % " ".join(args), file=sys.stderr)
        rc = 4
        return
    ranked = []
    last = None
    for i, t in enumerate(win.tabs):
        ks = [keys[await s.async_get_variable("tty")] for s in t.sessions
              if await s.async_get_variable("tty") in keys]
        k = min(ks) if ks else last
        if k is None:
            k = -1   # tabs before the first listed one stay first
        last = k
        ranked.append((k, i, t))
    new = [t for _, _, t in sorted(ranked, key=lambda r: (r[0], r[1]))]
    if [t.tab_id for t in new] == [t.tab_id for t in win.tabs]:
        print("SAME %s" % win.window_id)
        return
    await win.async_set_tabs(new)
    print("ORDERED %s" % win.window_id)


async def main(conn):
    app = await iterm2.async_get_app(conn)
    if verb == "plan":
        await plan(app)
    elif verb == "move":
        await move(app)
    elif verb == "order":
        await order(app)
    elif verb == "untitle":
        await untitle(app)
    else:
        usage()


if verb not in ("plan", "move", "order", "untitle"):
    usage()
try:
    iterm2.run_until_complete(main, retry=False)
except Exception as e:  # the API is off, refused, or iTerm2 is not running
    print("iterm-layout: %s" % e, file=sys.stderr)
    sys.exit(3)
sys.exit(rc)
