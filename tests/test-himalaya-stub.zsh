#!/usr/bin/env zsh
# test-himalaya-stub.zsh - the fake himalaya and the safety wrapper do their job
#
# The em suites trust tests/fixtures/himalaya/bin/himalaya to reject spellings the
# real binary rejects, and the live e2e suite trusts guard/himalaya to refuse
# destructive calls. Neither runs a real himalaya here.
#
# Standalone harness, like test-release-guard.zsh.
#
# Usage: zsh tests/test-himalaya-stub.zsh

SCRIPT_DIR="${0:A:h}"
PROJECT_ROOT="${SCRIPT_DIR:h}"
FIXTURES="$SCRIPT_DIR/fixtures/himalaya"
STUB="$FIXTURES/bin/himalaya"
GUARD_DIR="$FIXTURES/guard"

RED='\033[0;31m'; GREEN='\033[0;32m'; RESET='\033[0m'
CHECKS_RUN=0; CHECKS_PASSED=0; CHECKS_FAILED=0

run_check() {
    local name="$1" func="$2"
    (( CHECKS_RUN++ ))
    local detail
    if detail=$($func 2>&1); then
        (( CHECKS_PASSED++ )); echo "${GREEN}PASS${RESET}  $name"
    else
        (( CHECKS_FAILED++ )); echo "${RED}FAIL${RESET}  $name"
        [[ -n "$detail" ]] && echo "$detail" | sed 's/^/        /'
    fi
}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
unset FLOW_TEST_REAL_HIMALAYA FLOW_TEST_EM_FOLDER FLOW_TEST_EM_ACCOUNT HML_GUARD_REAL
unset HML_STUB_LOG HML_STUB_DIR HML_STUB_VERSION HML_STUB_VERSION_TEXT

# expect <rc> <version> <args...>
expect() {
    local want="$1" ver="$2"; shift 2
    HML_STUB_VERSION="$ver" "$STUB" "$@" >/dev/null 2>&1
    local got=$?
    (( got == want )) || { echo "v$ver $*: expected exit $want, got $got"; return 1 }
}

stub_rejects_v1_spellings() {
    local v
    for v in 2.2.1 3.0.0; do
        expect 2 $v folder list || return 1
        expect 2 $v folder create -- X || return 1
        expect 2 $v envelope list -f INBOX || return 1
        expect 2 $v envelope list --output json || return 1
        expect 2 $v flag add -f deleted 1 || return 1
    done
}
stub_knows_version_differences() {
    expect 0 3.0.0 mailbox create -- X && expect 2 2.2.1 mailbox create -- X &&
    expect 0 3.0.0 mailbox delete X    && expect 2 2.2.1 mailbox delete X &&
    expect 0 3.0.0 imap delete -- X    && expect 0 2.2.1 imap delete -- X
}
stub_checks_arguments() {
    expect 2 3.0.0 imap delete && expect 2 3.0.0 imap delete a b &&
    expect 2 3.0.0 flag add 1  && expect 0 3.0.0 flag add -f seen 1 2 &&
    expect 2 3.0.0 message read -m --json 1 && expect 2 3.0.0 -c --json mailbox list &&
    expect 2 3.0.0 flag add -f -m INBOX 1 &&
    expect 2 3.0.0 mailbox list -b nosuch && expect 0 3.0.0 -a work mailbox list --json
}
stub_replays_and_logs() {
    mkdir -p "$TMP/canned"
    echo '{"mailboxes":[]}' > "$TMP/canned/mailbox-list.out"
    echo 3 > "$TMP/canned/mailbox-list.rc"
    local out rc
    out=$(HML_STUB_LOG="$TMP/log" HML_STUB_DIR="$TMP/canned" "$STUB" mailbox list --json); rc=$?
    [[ "$out" == '{"mailboxes":[]}' && $rc -eq 3 ]] || { echo "out=$out rc=$rc"; return 1 }
    [[ "$(<$TMP/log)" == $'ok\tmailbox\tlist\t--json' ]] || { echo "log: $(<$TMP/log)"; return 1 }
}
stub_prints_real_version_text() {
    local out
    out=$(HML_STUB_VERSION=2.2.1 "$STUB" --version)
    [[ ${#${(f)out}} -eq 3 && "$out" == "himalaya v2.2.1 +"* ]] || { echo "$out"; return 1 }
}

run_check "stub rejects himalaya v1 spellings"          stub_rejects_v1_spellings
run_check "stub follows each version's own commands"    stub_knows_version_differences
run_check "stub checks arguments, enums and options"    stub_checks_arguments
run_check "stub replays canned replies and logs calls"  stub_replays_and_logs
run_check "stub prints the real three-line version"     stub_prints_real_version_text

# --- safety wrapper: its "real" binary is a recorder ---
cat > "$TMP/real" <<'EOT'
#!/bin/sh
echo "$@" >> "$RECORD"
EOT
chmod +x "$TMP/real"
export HML_GUARD_REAL="$TMP/real" RECORD="$TMP/record"

# guard <blocked|passes> <args...>
guard() {
    local want="$1"; shift
    : > "$RECORD"
    "$GUARD_DIR/himalaya" "$@" >/dev/null 2>&1
    local rc=$? ran=no
    [[ -s "$RECORD" ]] && ran=yes
    case $want in
        blocked) [[ $rc -eq 99 && $ran == no ]] ;;
        passes)  [[ $rc -eq 0 && $ran == yes ]] ;;
    esac || { echo "$*: wanted $want, got rc=$rc ran=$ran"; return 1 }
}

DANGEROUS=(
    "imap delete X" "imap expunge X" "mailbox delete X" "mailbox rm X"
    "message delete 1" "msg rm 1" "-a me message delete 1" "--json -a message message delete 1"
    "message send" "message compose --send" "message reply 1 --send" "message move -t X 1"
    "message read --seen 1" "flag add -f seen 1" "imap raw X" "repl" "folder delete X" "-x message read 1"
)
guard_blocks_by_default() {
    local c; for c in $DANGEROUS; do guard blocked ${=c} || return 1; done
}
guard_needs_both_variables() {
    ( export FLOW_TEST_REAL_HIMALAYA=1; guard blocked imap expunge X ) || return 1
    ( export FLOW_TEST_EM_FOLDER=flow-em-test; guard blocked imap expunge flow-em-test )
}
guard_limits_writes_to_sandbox_folder() {
    export FLOW_TEST_REAL_HIMALAYA=1 FLOW_TEST_EM_FOLDER=flow-em-test
    guard passes imap expunge flow-em-test && guard passes message delete -m flow-em-test 1 &&
    guard blocked imap expunge INBOX && guard blocked message delete 1 &&
    guard passes message delete --mailbox=flow-em-test -- 1 && guard passes message read --seen -m flow-em-test --json -- 1 &&
    guard passes -a me flag add -m flow-em-test -f flagged -- 1 && guard passes mailbox create flow-em-test
}
guard_checks_every_folder() {
    export FLOW_TEST_REAL_HIMALAYA=1 FLOW_TEST_EM_FOLDER=flow-em-test
    unset FLOW_EMAIL_TRASH_FOLDER
    local c
    # Naming the sandbox somewhere is not enough
    for c in "message move -f INBOX -t flow-em-test 1" "message move -t flow-em-test 1" \
             "message move -f flow-em-test 1" "message move -f flow-em-test -t Work 1" \
             "message mv --from=INBOX --to=flow-em-test 1" "message copy -f INBOX -t flow-em-test 1" \
             "message move --send -f INBOX -t flow-em-test 1" \
             "message delete -m INBOX flow-em-test" "message delete -mINBOX -m flow-em-test 1" \
             "message delete -m flow-em-test -m INBOX 1" "message delete -- -m flow-em-test 1" \
             "message delete -a flow-em-test 1" "message delete -m flow-em-test --x -m INBOX 1" \
             "message read --seen flow-em-test" "flag add -m INBOX -f seen flow-em-test" \
             "imap delete INBOX flow-em-test" "imap expunge flow-em-test INBOX" "imap expunge" \
             "mailbox delete INBOX -a flow-em-test" "mailbox rename flow-em-test INBOX" \
             "imap raw flow-em-test" "-a flow-em-test imap delete INBOX"; do
        guard blocked ${=c} || return 1
    done
    guard passes message move -f flow-em-test -t trash --json -- 1 && guard blocked message move -f flow-em-test -t Bin 1 &&
    guard passes message move -f flow-em-test -t flow-em-test 1 || return 1
    export FLOW_EMAIL_TRASH_FOLDER=Bin
    guard passes message move -f flow-em-test -t Bin 1 && guard blocked message move -f Bin -t flow-em-test 1
}
guard_passes_reads() {
    guard passes mailbox list --json && guard passes message read 1 &&
    guard passes -a me envelope list && guard passes --version
}
guard_holds_in_child_shells() {
    export PATH="$GUARD_DIR:$PATH"
    : > "$RECORD"
    local rc
    sh -c 'himalaya message delete 1' >/dev/null 2>&1; rc=$?
    (( rc == 99 )) || { echo "sh -c: rc=$rc"; return 1 }
    zsh -f -c 'himalaya imap expunge INBOX' >/dev/null 2>&1; rc=$?
    (( rc == 99 )) || { echo "zsh -f: rc=$rc"; return 1 }
    [[ ! -s "$RECORD" ]] || { echo "real binary ran: $(<$RECORD)"; return 1 }
}
guard_adds_sandbox_account() {
    export FLOW_TEST_EM_ACCOUNT=sandbox
    guard passes mailbox list || return 1
    [[ "$(<$RECORD)" == "-a sandbox mailbox list" ]] || { echo "ran: $(<$RECORD)"; return 1 }
    guard passes -a other mailbox list || return 1
    [[ "$(<$RECORD)" == "-a other mailbox list" ]] || { echo "ran: $(<$RECORD)"; return 1 }
}
e2e_skips_without_opt_in() {
    export PATH="$GUARD_DIR:$PATH"
    : > "$RECORD"
    zsh "$SCRIPT_DIR/e2e-em-dispatcher.zsh" >/dev/null 2>&1
    local rc=$?
    [[ $rc -eq 77 && ! -s "$RECORD" ]] || { echo "rc=$rc calls: $(<$RECORD)"; return 1 }
}

run_check "guard blocks destructive, send and unknown commands"  guard_blocks_by_default
run_check "guard needs both opt-in variables"                    guard_needs_both_variables
run_check "guard limits writes to the sandbox folder"            guard_limits_writes_to_sandbox_folder
run_check "guard checks every folder that is named"      guard_checks_every_folder
run_check "guard passes read-only commands"                      guard_passes_reads
run_check "guard holds in sh -c and zsh -f children"             guard_holds_in_child_shells
run_check "guard adds the sandbox account"                       guard_adds_sandbox_account
run_check "live e2e suite skips, without a call, by default"     e2e_skips_without_opt_in

echo ""
echo "Checks: $CHECKS_RUN  Passed: $CHECKS_PASSED  Failed: $CHECKS_FAILED"
(( CHECKS_FAILED == 0 ))
