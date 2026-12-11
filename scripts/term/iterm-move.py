#!/usr/bin/env python3
# iterm-move.py: move iTerm2 tabs between windows by tty, through the iTerm2 Python API.
# term.sh runs it with the interpreter that term.iterm_python names (.local/config); that interpreter
# needs the "iterm2" module, and iTerm2 needs its Python API turned on (Settings > General > Magic).
#
#   iterm-move.py <anchor tty | new> <tty> [--first] [--pane]
#     <anchor tty>  the tab moves into the window that holds the tab on this tty (appended, or first with --first)
#     new           the tab moves into a new window of its own
#     --first       with <anchor tty> equal to <tty>: the tab becomes the first tab of its own window
#     --pane        a tab split into panes: only the pane on <tty> moves, into a new tab of that window (or a new
#                   window); the other panes stay where they are
#   -> "MOVED <tty> <window>" | "SAME <tty>" (already there and in order); exit 4 when a tty has no tab,
#      exit 5 when the tab is split into panes and --pane is not given (it would move all of them; never moved),
#      exit 3 when the API refuses or cannot be reached. Nothing is typed into any tab; the process in a
#      moved tab keeps running (a tab moves with its session). A window left without tabs closes.
import sys

try:
    import iterm2
except ImportError:
    print("iterm-move: the iterm2 Python module is not installed for this interpreter", file=sys.stderr)
    sys.exit(3)

args = [a for a in sys.argv[1:] if a not in ("--first", "--pane")]
first = "--first" in sys.argv[1:]
pane = "--pane" in sys.argv[1:]
if len(args) != 2:
    print("usage: iterm-move.py <anchor tty | new> <tty> [--first] [--pane]", file=sys.stderr)
    sys.exit(2)
anchor, tty = args


def dev(t):
    return t if t.startswith("/dev/") else "/dev/" + t


rc = 0


async def main(conn):
    global rc
    app = await iterm2.async_get_app(conn)
    where = {}
    for w in app.terminal_windows:
        for t in w.tabs:
            for s in t.sessions:
                where[await s.async_get_variable("tty")] = (w, t, s)
    if dev(tty) not in where:
        print("iterm-move: no tab on %s" % tty, file=sys.stderr)
        rc = 4
        return
    w, t, s = where[dev(tty)]
    if len(t.sessions) != 1 and pane and not first:
        # only this pane leaves; the other panes of its tab are not touched
        if anchor == "new":
            nw = await s.async_move_to_new_window()
            print("MOVED %s %s" % (tty, getattr(nw, "window_id", nw)))
            return
        if dev(anchor) not in where:
            print("iterm-move: no tab on %s" % anchor, file=sys.stderr)
            rc = 4
            return
        target = where[dev(anchor)][0]
        await s.async_move_to_new_tab(window=target)
        print("MOVED %s %s" % (tty, target.window_id))
        return
    if len(t.sessions) != 1:
        # a tab split into panes moves as a whole: the other panes were never checked, so it never moves
        print("iterm-move: the tab on %s is split into %d panes; not moved" % (tty, len(t.sessions)), file=sys.stderr)
        rc = 5
        return
    if anchor == "new":
        if len(w.tabs) == 1:
            print("SAME %s" % tty)
            return
        nw = await t.async_move_to_window()
        print("MOVED %s %s" % (tty, getattr(nw, "window_id", nw)))
        return
    if dev(anchor) not in where:
        print("iterm-move: no tab on %s" % anchor, file=sys.stderr)
        rc = 4
        return
    target = where[dev(anchor)][0]
    others = [x for x in target.tabs if x.tab_id != t.tab_id]
    if target.window_id == w.window_id and (not first or target.tabs[0].tab_id == t.tab_id):
        print("SAME %s" % tty)
        return
    await target.async_set_tabs([t] + others if first else others + [t])
    print("MOVED %s %s" % (tty, target.window_id))


try:
    iterm2.run_until_complete(main, retry=False)
except Exception as e:  # the API is off, refused, or iTerm2 is not running
    print("iterm-move: %s" % e, file=sys.stderr)
    sys.exit(3)
sys.exit(rc)
