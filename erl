#!/usr/bin/env bash
set -euo pipefail

# Locate real erlc/erl without accidentally invoking this ./erl script.
find_erlang() {
    if command -v erlc >/dev/null 2>&1; then
        ERLC="$(command -v erlc)"
        local bin_dir
        bin_dir="$(dirname "$ERLC")"
        if [ -x "$bin_dir/erl" ]; then
            ERL="$bin_dir/erl"
        elif [ -x "$bin_dir/erl.exe" ]; then
            ERL="$bin_dir/erl.exe"
        else
            echo "Error: found erlc at $ERLC, but could not find erl next to it." >&2
            exit 1
        fi
        return
    fi

    for dir in \
        "/c/Program Files/Erlang OTP/bin" \
        "/mnt/c/Program Files/Erlang OTP/bin"
    do
        if [ -x "$dir/erlc" ] && [ -x "$dir/erl" ]; then
            ERLC="$dir/erlc"
            ERL="$dir/erl"
            return
        elif [ -x "$dir/erlc.exe" ] && [ -x "$dir/erl.exe" ]; then
            ERLC="$dir/erlc.exe"
            ERL="$dir/erl.exe"
            return
        fi
    done

    echo "Error: could not find 'erlc'/'erl' in PATH or in Program Files/Erlang OTP/bin." >&2
    exit 1
}

# Colorize erlc compiler diagnostics when stderr is a terminal (or FORCE_COLOR=1).
format_erlc_output() {
    if [ -t 2 ] || [ -n "${FORCE_COLOR:-}" ]; then
        awk '
            BEGIN {
                red    = "\033[1;31m"
                yellow = "\033[1;33m"
                cyan   = "\033[36m"
                dim    = "\033[2m"
                reset  = "\033[0m"
            }
            /: Warning:/ {
                sub(/: Warning:/, reset ": " yellow "warning:" reset)
                print cyan $0 reset
                next
            }
            /^[^[:space:]][^:]*:[0-9]+(:[0-9]+)?:/ {
                idx = index($0, ": ")
                if (idx > 0) {
                    loc = substr($0, 1, idx - 1)
                    msg = substr($0, idx + 2)
                    print cyan loc reset ": " red "error:" reset " " msg
                    next
                }
            }
            /^[[:space:]]*%[[:space:]]*\^+/ {
                print red $0 reset
                next
            }
            /^[[:space:]]*%[[:space:]]*[0-9]+[[:space:]]*\|/ {
                print dim $0 reset
                next
            }
            { print }
        ' >&2
    else
        cat >&2
    fi
}

if [ $# -lt 1 ]; then
    echo "Usage: ./erl <module> [function]" >&2
    echo "Example: ./erl day1" >&2
    echo "         ./erl day1 part1" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Accept "day1", "day1.erl", or "src/day1.erl"
TARGET="$1"
MODULE="$(basename "$TARGET" .erl)"
FUNC="${2:-main}"
SRC_FILE="src/${MODULE}.erl"

if [ ! -f "$SRC_FILE" ]; then
    echo "Error: source file not found: $SRC_FILE" >&2
    exit 1
fi

find_erlang

mkdir -p ebin

# Compile and pretty-print any warnings/errors.
set +e
COMPILE_OUT="$("$ERLC" +debug_info -o ebin "$SRC_FILE" 2>&1)"
COMPILE_STATUS=$?
set -e

if [ -n "$COMPILE_OUT" ]; then
    printf '%s\n' "$COMPILE_OUT" | format_erlc_output
fi

if [ "$COMPILE_STATUS" -ne 0 ]; then
    exit "$COMPILE_STATUS"
fi

# Run with clean, human-readable exception formatting (and no erl_crash.dump).
# Avoids double quotes in -eval so it works identically on Windows erl.exe, Git Bash, and WSL.
if [ -t 2 ] || [ -n "${FORCE_COLOR:-}" ]; then
    ERR_PRE="[27,91,49,59,51,49,109]"
    ERR_RST="[27,91,48,109]"
else
    ERR_PRE="[]"
    ERR_RST="[]"
fi

EVAL_CODE="
try '${MODULE}':'${FUNC}'() of
    _ -> halt(0)
catch
    C:R:S ->
        UserStack = lists:takewhile(
            fun({M,_,_,_}) -> M =/= erl_eval andalso M =/= init; (_) -> true end,
            S
        ),
        Formatted = unicode:characters_to_binary(erl_error:format_exception(C, R, UserStack)),
        Lines = binary:split(Formatted, <<10>>, [global]),
        case Lines of
            [First | Rest] ->
                io:format(standard_error, atom_to_list('~s~ts~s~n'), [${ERR_PRE}, First, ${ERR_RST}]),
                lists:foreach(fun(L) -> io:format(standard_error, atom_to_list('~ts~n'), [L]) end, Rest);
            [] ->
                ok
        end,
        halt(1)
end.
"

exec "$ERL" -noshell -pa ebin -eval "$EVAL_CODE"
