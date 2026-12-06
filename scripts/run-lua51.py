"""Run Lua 5.1 files through lupa, like `lua5.1 FILE` or `luac5.1 -p FILE...`.

scripts/test.ps1 uses this when no native Lua 5.1 interpreter is installed.
lupa embeds the reference Lua 5.1 implementation, the version used by CI.
"""
import re
import sys

import lupa.lua51 as lupa

EXIT_MARKER = "__run_lua51_exit__:"


def check_syntax(path):
    runtime = lupa.LuaRuntime()
    error = runtime.eval("function(path) local _, err = loadfile(path); return err end")(path)
    if error is not None:
        print(error, file=sys.stderr)
        return 1
    return 0


def run(path):
    runtime = lupa.LuaRuntime()
    # os.exit would terminate Python without flushing; report its status instead.
    runtime.execute(
        "os.exit = function(code) error('" + EXIT_MARKER + "' .. tostring(code == nil and 0 or code), 0) end"
    )
    try:
        runtime.globals().dofile(path)
    except lupa.LuaError as exc:
        message = str(exc)
        # lupa appends a traceback to the error message.
        exit_code = re.match(re.escape(EXIT_MARKER) + r"(\w+)", message)
        if exit_code:
            return 0 if exit_code.group(1) in ("0", "true") else 1
        print(message, file=sys.stderr)
        return 1
    return 0


def main(argv):
    syntax_only = bool(argv) and argv[0] == "--syntax"
    paths = argv[1:] if syntax_only else argv
    if not paths:
        print("usage: run-lua51.py [--syntax] FILE...", file=sys.stderr)
        return 2
    status = 0
    for path in paths:
        status = max(status, check_syntax(path) if syntax_only else run(path))
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
