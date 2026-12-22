#!/bin/sh
# himalaya-tree.sh - write the command tree of a himalaya binary to stdout
#
# Usage: scripts/himalaya-tree.sh /path/to/himalaya > tests/fixtures/himalaya/vX.Y.Z.tree
#
# Run by hand when a new himalaya version is supported, never in CI. It only
# calls `--version` and `-h`/`--help`, with an empty HOME, so it cannot reach an
# account. The tests' stub (tests/fixtures/himalaya/bin/himalaya) reads the result.
#
# Tab-separated records:
#   version <line>                                 one per `--version` line
#   cmd     <command path> <stdin|->               leaf command; "stdin" if its help names it
#   alias   <parent path or -> <alias> <name>
#   opt     <command path> <short|-> <long|-> <flag|value> <required|optional> <enum,values|->
#   arg     <command path> <NAME> <required|optional> <one|many>

set -eu

[ $# -eq 1 ] && [ -x "$1" ] || { echo "usage: $0 /path/to/himalaya" >&2; exit 2; }
BIN=$1
EMPTY_HOME=$(mktemp -d)
trap 'rm -rf "$EMPTY_HOME"' EXIT

hml() {
    env -i HOME="$EMPTY_HOME" PATH=/usr/bin:/bin NO_COLOR=1 COLUMNS=1000 "$BIN" "$@" </dev/null
}

# Only the command groups em can use; the other protocol groups are not needed.
GROUPS_WANTED="mailbox envelope flag message attachment account imap"

emit() {
    # $1 = command path (words separated by spaces)
    # shellcheck disable=SC2086
    help=$(hml $1 -h)

    if printf '%s\n' "$help" | grep -q '^Commands:'; then
        printf '%s\n' "$help" | awk -v p="$1" '
            /^Commands:/ { on = 1; next }
            on && /^$/ { exit }
            on && match($0, /\[alias(es)?: [^]]*\]/) {
                s = substr($0, RSTART, RLENGTH); sub(/^\[alias(es)?: /, "", s); sub(/\]$/, "", s)
                n = split(s, a, /, */)
                for (i = 1; i <= n; i++) print "alias\t" p "\t" a[i] "\t" $1
            }'
        for sub in $(printf '%s\n' "$help" | awk '
            /^Commands:/ { on = 1; next }
            on && /^$/ { exit }
            on && /^  [a-z]/ && $1 != "help" { print $1 }'); do
            emit "$1 $sub"
        done
        return
    fi

    # shellcheck disable=SC2086
    if hml $1 --help | grep -qiE 'stdin|standard input'; then stdin=stdin; else stdin=-; fi
    printf 'cmd\t%s\t%s\n' "$1" "$stdin"

    printf '%s\n' "$help" | awk -v p="$1" '
        /^Usage:/ { usage = $0; next }
        /^Arguments:/ { sec = "arg"; next }
        /^Options:/ { sec = "opt"; next }
        /^[^ ]/ { sec = "" }
        sec == "arg" && /^  [<\[]/ {
            tok = $1; name = tok; gsub(/[<>\[\].]/, "", name)
            print "arg\t" p "\t" name "\t" (tok ~ /^</ ? "required" : "optional") "\t" (tok ~ /\.\.\.$/ ? "many" : "one")
        }
        sec == "opt" && /^ +-/ {
            line = $0; short = "-"; long = "-"; enum = "-"
            if (match(line, /^ +-[A-Za-z0-9],/)) { short = substr(line, RSTART, RLENGTH); gsub(/[ ,]/, "", short) }
            else if (match(line, /^ +-[A-Za-z0-9]( |$)/)) { short = substr(line, RSTART, RLENGTH); gsub(/ /, "", short) }
            head = line; sub(/^ +/, "", head); sub(/  .*/, "", head)
            if (match(head, /--[a-z0-9-]+/)) long = substr(head, RSTART, RLENGTH)
            kind = (head ~ /</) ? "value" : "flag"
            if (match(line, /\[possible values: [^]]*\]/)) {
                enum = substr(line, RSTART + 18, RLENGTH - 19); gsub(/, */, ",", enum)
            }
            u = usage; gsub(/\[[^]]*\]/, "", u)
            req = (long != "-" && index(u " ", long " ") > 0) ? "required" : "optional"
            print "opt\t" p "\t" short "\t" long "\t" kind "\t" req "\t" enum
        }'
}

hml --version | awk '{ print "version\t" $0 }'
hml -h | awk '
    /^Commands:/ { on = 1; next }
    on && /^$/ { exit }
    on && match($0, /\[alias(es)?: [^]]*\]/) {
        s = substr($0, RSTART, RLENGTH); sub(/^\[alias(es)?: /, "", s); sub(/\]$/, "", s)
        n = split(s, a, /, */)
        for (i = 1; i <= n; i++) print "alias\t-\t" a[i] "\t" $1
    }'
for group in $GROUPS_WANTED; do emit "$group"; done
