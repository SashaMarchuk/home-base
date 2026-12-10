#!/usr/bin/env python3
# iterm-name.py: give an iTerm2 window and tab their names, through the iTerm2 Python API.
# term.sh runs it with the interpreter that term.iterm_python names (.local/config), as it runs iterm-move.py;
# that interpreter needs the "iterm2" module, and iTerm2 needs its Python API turned on.
#
#   iterm-name.py [--wait S] <tty> <window name | -> <tab name | ->
#     <window name>  the window that holds the tab on <tty> gets this title, unless it has it already
#     <tab name>     the tab is checked: its title shows the name when the session's own title holds it (the agent
#                    sets it from its --name), or when the tab's title is set to it. Up to S seconds (default 0) the
#                    session's own title is awaited (a new tab shows its command until the agent has started);
#                    then a tab whose title still lacks the name gets it set. A set title stays until it is set again,
#                    so the agent's status mark is no longer shown in that tab: it is set only when needed.
#     -              that name is left alone
#   -> one line per name: "WINDOW <tty> same|named <name>" and "TAB <tty> same|named|split <name>"
#      (split: the tab holds more than one session, whose title would name them all; never set).
#   exit 4 when no tab runs on <tty>, exit 3 when the API refuses or cannot be reached, 2 on usage.
# Nothing is typed into any tab. Only titles change.
import asyncio
import sys
import time

try:
    import iterm2
except ImportError:
    print("iterm-name: the iterm2 Python module is not installed for this interpreter", file=sys.stderr)
    sys.exit(3)

argv = sys.argv[1:]
wait = 0.0
if len(argv) >= 2 and argv[0] == "--wait":
    try:
        wait = max(0.0, float(argv[1]))
    except ValueError:
        print("iterm-name: --wait takes seconds", file=sys.stderr)
        sys.exit(2)
    argv = argv[2:]
if len(argv) != 3:
    print("usage: iterm-name.py [--wait S] <tty> <window name | -> <tab name | ->", file=sys.stderr)
    sys.exit(2)
tty, wname, tname = argv
dev = tty if tty.startswith("/dev/") else "/dev/" + tty
rc = 0


async def find(app):
    for w in app.terminal_windows:
        for t in w.tabs:
            for s in t.sessions:
                if await s.async_get_variable("tty") == dev:
                    return w, t, s
    return None


async def main(conn):
    global rc
    app = await iterm2.async_get_app(conn)
    found = await find(app)
    if found is None:
        print("iterm-name: no tab on %s" % tty, file=sys.stderr)
        rc = 4
        return
    w, t, s = found
    if wname != "-":
        if (await w.async_get_variable("titleOverride") or "") == wname:
            print("WINDOW %s same %s" % (tty, wname))
        else:
            await w.async_set_title(wname)
            print("WINDOW %s named %s" % (tty, wname))
    if tname == "-":
        return
    if len(t.sessions) != 1:
        print("TAB %s split %s" % (tty, tname))
        return
    over = await t.async_get_variable("titleOverride") or ""
    if over == tname:
        print("TAB %s same %s" % (tty, tname))
        return
    if not over:   # no title of its own: the session's title shows; wait for the agent to set it
        end = time.monotonic() + wait
        while True:
            if tname in (await s.async_get_variable("autoName") or ""):
                print("TAB %s same %s" % (tty, tname))
                return
            if time.monotonic() >= end:
                break
            await asyncio.sleep(1)
            found = await find(app)   # the tab may have closed meanwhile
            if found is None:
                print("iterm-name: the tab on %s closed" % tty, file=sys.stderr)
                rc = 4
                return
            w, t, s = found
    if len(t.sessions) != 1:   # split while we waited: a title would name every pane
        print("TAB %s split %s" % (tty, tname))
        return
    await t.async_set_title(tname)
    print("TAB %s named %s" % (tty, tname))


try:
    iterm2.run_until_complete(main, retry=False)
except Exception as e:  # the API is off, refused, or iTerm2 is not running
    print("iterm-name: %s" % e, file=sys.stderr)
    sys.exit(3)
sys.exit(rc)
