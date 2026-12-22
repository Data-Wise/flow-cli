#!/usr/bin/env zsh
# test-em-himalaya-v2.zsh - em against himalaya 2.2.1 and 3.0.0
#
# Covers the version gate, folder commands, blocked features and exit codes.
# Every call goes to the PATH stub in tests/fixtures/himalaya/bin, which rejects
# spellings the real binary rejects. No account is reached.
#
# Exit codes: 69 = not available or not supported, 2 = the user backed out.
#
# Standalone harness, like test-release-guard.zsh.
#
# Usage: zsh tests/test-em-himalaya-v2.zsh

SCRIPT_DIR="${0:A:h}"
PROJECT_ROOT="${SCRIPT_DIR:h}"
STUB_DIR="$SCRIPT_DIR/fixtures/himalaya/bin"

RED='\033[0;31m'; GREEN='\033[0;32m'; RESET='\033[0m'
CHECKS_RUN=0; CHECKS_PASSED=0; CHECKS_FAILED=0

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
ALL_CALLS="$TMP/all-calls"
: > "$ALL_CALLS"

# Each check runs in a subshell with its own call log and canned replies.
run_check() {
    local name="$1" func="$2"
    (( CHECKS_RUN++ ))
    local detail
    if detail=$(
        export HML_STUB_LOG="$TMP/calls" HML_STUB_DIR="$TMP/canned"
        rm -rf "$HML_STUB_DIR"; mkdir -p "$HML_STUB_DIR"; : > "$HML_STUB_LOG"
        $func; rc=$?
        cat "$HML_STUB_LOG" >> "$ALL_CALLS"
        exit $rc
    2>&1); then
        (( CHECKS_PASSED++ )); echo "${GREEN}PASS${RESET}  $name"
    else
        (( CHECKS_FAILED++ )); echo "${RED}FAIL${RESET}  $name"
        [[ -n "$detail" ]] && echo "$detail" | sed 's/^/        /'
    fi
}

unset HML_STUB_VERSION HML_STUB_VERSION_TEXT
export PATH="$STUB_DIR:$PATH"
export HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/home/.config"
mkdir -p "$HOME"
FLOW_QUIET=1 FLOW_ATLAS_ENABLED=no FLOW_PLUGIN_DIR="$PROJECT_ROOT"
source "$PROJECT_ROOT/flow.plugin.zsh" 2>/dev/null || { echo "Plugin failed to load"; exit 1 }
exec < /dev/null

# --- helpers ---
canned() { printf '%s\n' "$2" > "$HML_STUB_DIR/$1.out"; [[ -n "$3" ]] && echo "$3" > "$HML_STUB_DIR/$1.rc"; return 0 }
# Calls other than --version, as "arg arg arg" lines
calls() { grep -v -- $'\t--version' "$HML_STUB_LOG" | cut -f2- | tr '\t' ' ' }
version_calls() { grep -c -- $'\t--version' "$HML_STUB_LOG" }
want_calls() { local got="$(calls)"; [[ "$got" == "$1" ]] || { echo "expected calls: ${1:-(none)}"; echo "got: ${got:-(none)}"; return 1 } }
want_rc() { (( $1 == $2 )) || { echo "expected exit $1, got $2"; return 1 } }
want_text() { [[ "$2" == *"$1"* ]] || { echo "expected text: $1"; echo "got: $2"; return 1 } }
# The stub is one file for both versions, so em cannot see the switch by itself
use() { export HML_STUB_VERSION="$1"; _em_hml_version_clear_cache }

LIST_V2='{"mailboxes":[{"id":"INBOX","name":"INBOX","role":null,"total":null,"unread":null},{"id":"Sent Items","name":"Sent Items","role":null,"total":null,"unread":null}]}'
LIST_V3='{"mailboxes":[{"id":"/m","name":"INBOX","role":"inbox","total":null,"unread":null},{"id":"/m/Old Stuff","name":"Old Stuff","role":null,"total":null,"unread":null}],"errors":[]}'
NO_IMAP='Error: IMAP config is missing for account `scratch`'

# --- the stub is what runs ---
stub_is_used() {
    [[ "$(whence -p himalaya)" == "$STUB_DIR/himalaya" ]] || { whence -p himalaya; return 1 }
    [[ "$(zsh -c 'whence -p himalaya')" == "$STUB_DIR/himalaya" ]] || { echo "child shell uses another himalaya"; return 1 }
    (( ! ${+functions[himalaya]} )) || { echo "himalaya is a function"; return 1 }
}
run_check "the PATH stub is the himalaya in use, in child shells too" stub_is_used

# --- version gate ---
version_is_parsed() {
    local v
    for v in 2.2.1 3.0.0; do
        use $v
        [[ "$(_em_hml_version)" == "$v" ]] || { echo "v$v parsed as '$(_em_hml_version 2>&1)'"; return 1 }
    done
}
v1_is_refused() {
    local text out rc
    for text in 'himalaya 1.2.0' $'himalaya v1.1.0 +imap +smtp\nbuild: linux x86_64'; do
        export HML_STUB_VERSION_TEXT="$text"
        out=$(em folders 2>&1); rc=$?
        want_rc 69 $rc && want_text "himalaya 2.0 or newer is required" "$out" && want_calls "" || return 1
    done
}
v1_is_refused_by_other_commands() {
    export HML_STUB_VERSION_TEXT='himalaya 1.2.0'
    local cmd out rc
    for cmd in inbox "read 1" unread dash "delete 1" "move X 1" "create-folder X" "delete-folder X" "attach list 1"; do
        out=$(em ${=cmd} 2>&1); rc=$?
        want_rc 69 $rc || { echo "em $cmd: $out"; return 1 }
    done
    want_calls ""
}
unreadable_version_is_refused() {
    export HML_STUB_VERSION_TEXT='something else entirely'
    local out rc
    out=$(em folders 2>&1); rc=$?
    want_rc 69 $rc && want_text "could not read the himalaya version" "$out" && want_calls ""
}
missing_binary_is_refused() {
    local d
    for d in /opt/homebrew/bin /usr/local/bin /usr/bin /bin; do
        [[ -x $d/himalaya ]] && { echo "(not checked: $d/himalaya exists)"; return 0 }
    done
    local out rc
    PATH=/usr/bin:/bin
    out=$(em folders 2>&1); rc=$?
    want_rc 69 $rc && want_text "himalaya not found" "$out"
}
version_is_cached_per_binary() {
    export HML_STUB_VERSION=3.0.0
    mkdir -p "$TMP/bin2"
    printf '#!/bin/sh\nexec "%s" "$@"\n' "$STUB_DIR/himalaya" > "$TMP/bin2/himalaya"
    chmod +x "$TMP/bin2/himalaya"
    PATH="$TMP/bin2:$PATH"
    _em_require_himalaya && _em_require_himalaya || return 1
    [[ $(version_calls) == 1 ]] || { echo "expected 1 --version call, got $(version_calls)"; return 1 }
    # An upgrade in place changes the file time
    touch -t 203001010000 "$TMP/bin2/himalaya"
    export HML_STUB_VERSION=2.2.1
    _em_require_himalaya || return 1
    [[ $(version_calls) == 2 && "$_EM_HML_VERSION" == 2.2.1 ]] || { echo "not re-read after file change: $_EM_HML_VERSION"; return 1 }
    # Another binary first on PATH
    export HML_STUB_VERSION=3.0.0
    PATH="$STUB_DIR:$PATH"
    _em_require_himalaya || return 1
    [[ "$_EM_HML_VERSION" == 3.0.0 ]] || { echo "not re-read after PATH change: $_EM_HML_VERSION"; return 1 }
}
run_check "real --version text of 2.2.1 and 3.0.0 is parsed"  version_is_parsed
run_check "himalaya 1.x exits 69 and asks for 2.0"            v1_is_refused
run_check "himalaya 1.x is refused by other em commands"      v1_is_refused_by_other_commands
run_check "unreadable version exits 69"                       unreadable_version_is_refused
run_check "missing himalaya exits 69"                         missing_binary_is_refused
run_check "version is cached until the binary changes"        version_is_cached_per_binary

# --- folder list ---
folders_lists_names() {
    local out rc
    use 2.2.1; canned mailbox-list "$LIST_V2"
    out=$(em folders 2>&1); rc=$?
    want_rc 0 $rc && [[ "$out" == $'INBOX\nSent Items' ]] || { echo "v2: $out"; return 1 }
    use 3.0.0; canned mailbox-list "$LIST_V3"
    out=$(em folders 2>&1); rc=$?
    want_rc 0 $rc && [[ "$out" == $'INBOX\nOld Stuff' ]] || { echo "v3: $out"; return 1 }
    want_calls $'mailbox list --json\nmailbox list --json'
}
folders_shows_himalaya_error() {
    canned mailbox-list '{"code":null,"error":"cannot reach imap.example.org","sources":["timed out"],"backtrace":null}' 1
    local out err rc
    out=$(em folders 2>"$TMP/err"); rc=$?; err="$(<$TMP/err)"
    want_rc 1 $rc && want_text "cannot reach imap.example.org" "$err" && want_text "timed out" "$err" &&
        [[ -z "$out" ]] || { echo "stdout: $out"; return 1 }
}
folders_lists_partial_result() {
    canned mailbox-list "${LIST_V3/\"errors\":\[\]/\"errors\":[\"backend jmap failed\"]}" 3
    local out rc
    out=$(em folders 2>"$TMP/err"); rc=$?
    want_rc 3 $rc && [[ "$out" == $'INBOX\nOld Stuff' ]] && want_text "backend jmap failed" "$(<$TMP/err)" || { echo "out: $out"; return 1 }
}
folders_rejects_unexpected_output() {
    canned mailbox-list 'not json'
    local out rc
    out=$(em folders 2>&1); rc=$?
    want_rc 1 $rc && want_text "unexpected" "$out"
}
run_check "em folders prints names on 2.2.1 and 3.0.0"  folders_lists_names
run_check "em folders shows himalaya's own error"       folders_shows_himalaya_error
run_check "em folders keeps a partial list and exit 3"  folders_lists_partial_result
run_check "em folders fails on unexpected output"       folders_rejects_unexpected_output

# --- create ---
create_uses_version_spelling() {
    local rc
    use 3.0.0; em create-folder "New Box" >/dev/null 2>&1; rc=$?; want_rc 0 $rc || return 1
    use 2.2.1; em create-folder "New Box" >/dev/null 2>&1; rc=$?; want_rc 0 $rc || return 1
    want_calls $'mailbox create -- New Box\nimap create -- New Box'
}
create_without_imap_is_unsupported() {
    use 2.2.1; canned imap-create "$NO_IMAP" 1
    local out rc
    out=$(em create-folder X 2>&1); rc=$?
    want_rc 69 $rc && want_text "not supported on this backend" "$out"
}
create_passes_other_errors() {
    use 3.0.0; canned mailbox-create 'Error: Cannot create mailbox `X`: it exists already' 1
    local out rc
    out=$(em create-folder X 2>&1); rc=$?
    want_rc 1 $rc && want_text "it exists already" "$out" && [[ "$out" != *"Folder created"* ]]
}
run_check "create-folder uses each version's command"      create_uses_version_spelling
run_check "create-folder without IMAP on 2.x exits 69"     create_without_imap_is_unsupported
run_check "create-folder passes other errors through"      create_passes_other_errors

# --- delete: v3 `mailbox delete NAME` follows config aliases to another folder ---
delete_uses_exact_imap_name() {
    local v rc
    for v in 2.2.1 3.0.0; do
        use $v; em delete-folder Archive <<< Archive >/dev/null 2>&1; rc=$?
        want_rc 0 $rc || return 1
    done
    want_calls $'imap delete -- Archive\nimap delete -- Archive'
}
delete_without_imap_uses_id() {
    use 3.0.0; canned imap-delete "$NO_IMAP" 1; canned mailbox-list "$LIST_V3"
    local rc
    em delete-folder "Old Stuff" <<< "Old Stuff" >/dev/null 2>&1; rc=$?
    want_rc 0 $rc && want_calls $'imap delete -- Old Stuff\nmailbox list --json\nmailbox delete -- /m/Old Stuff'
}
delete_without_imap_needs_exact_name() {
    use 3.0.0; canned imap-delete "$NO_IMAP" 1; canned mailbox-list "$LIST_V3"
    local out rc
    out=$(em delete-folder "old stuff" <<< "old stuff" 2>&1); rc=$?
    want_rc 1 $rc && want_text "Folder not found" "$out" && want_calls $'imap delete -- old stuff\nmailbox list --json'
}
delete_refuses_ambiguous_id() {
    use 3.0.0; canned imap-delete "$NO_IMAP" 1; canned mailbox-list "$LIST_V2"
    local out rc
    out=$(em delete-folder "Sent Items" <<< "Sent Items" 2>&1); rc=$?
    want_rc 69 $rc && want_calls $'imap delete -- Sent Items\nmailbox list --json'
}
delete_without_imap_on_v2_is_unsupported() {
    use 2.2.1; canned imap-delete "$NO_IMAP" 1
    local out rc
    out=$(em delete-folder X <<< X 2>&1); rc=$?
    want_rc 69 $rc && want_text "not supported on this backend" "$out" && want_calls "imap delete -- X"
}
delete_passes_other_errors() {
    use 3.0.0; canned imap-delete 'Error: NO [NONEXISTENT] Unknown Mailbox' 1
    local out rc
    out=$(em delete-folder X <<< X 2>&1); rc=$?
    want_rc 1 $rc && want_text "Unknown Mailbox" "$out" && want_calls "imap delete -- X"
}
delete_cancel_makes_no_call() {
    local rc
    em delete-folder X <<< y >/dev/null 2>&1; rc=$?
    want_rc 2 $rc && want_calls ""
}
delete_refuses_id_differing_in_case() {
    use 3.0.0; canned imap-delete "$NO_IMAP" 1
    canned mailbox-list '{"mailboxes":[{"id":"ARCHIVE","name":"Archive"}],"errors":[]}'
    local rc
    em delete-folder Archive <<< Archive >/dev/null 2>&1; rc=$?
    want_rc 69 $rc && want_calls $'imap delete -- Archive\nmailbox list --json'
}
run_check "delete-folder deletes by exact IMAP name"              delete_uses_exact_imap_name
run_check "delete-folder without IMAP deletes by id, not name"    delete_without_imap_uses_id
run_check "delete-folder without IMAP needs the exact name"       delete_without_imap_needs_exact_name
run_check "delete-folder ignores case when comparing id and name" delete_refuses_id_differing_in_case
run_check "delete-folder refuses when the id is just the name"    delete_refuses_ambiguous_id
run_check "delete-folder without IMAP on 2.x exits 69"            delete_without_imap_on_v2_is_unsupported
run_check "delete-folder passes other errors through"             delete_passes_other_errors
run_check "delete-folder cancel exits 2 without a call"           delete_cancel_makes_no_call

expunge_spelling() {
    local v
    for v in 2.2.1 3.0.0; do use $v; _em_hml_expunge Trash || return 1; done
    want_calls $'imap expunge -- Trash\nimap expunge -- Trash' || return 1
    canned imap-expunge 'Error: Account `scratch` has no `imap` block' 1
    local rc; _em_hml_expunge Trash 2>/dev/null; rc=$?
    want_rc 69 $rc
}
run_check "expunge uses imap expunge; no IMAP exits 69" expunge_spelling

# --- list, search, unread ---
ENV_V2='{"queued":0,"envelopes":[{"id":"42","message-id":"m42@example.invalid","in-reply-to":[],"flags":[{"raw":"\\Seen","iana":"seen"},{"raw":"\\Flagged","iana":"flagged"}],"subject":"Budget \\ plan","from":[{"name":"Ann Lee","email":"ann@example.invalid"}],"to":[{"name":"Dee","email":"dee@example.invalid"}],"date":"2026-12-01T10:20:00Z","size":333,"has-attachment":true},{"id":"41","message-id":"m41@example.invalid","in-reply-to":[],"flags":[],"subject":"Lunch","from":[{"name":null,"email":"bo@example.invalid"}],"to":[],"date":"2026-12-01T09:00:00Z","size":200,"has-attachment":false}]}'
ENV_V3='{"envelopes":[{"id":"42","messageId":"m42@example.invalid","inReplyTo":[],"flags":[{"raw":"\\Seen","iana":"seen"},{"raw":"\\Flagged","iana":"flagged"}],"subject":"Budget \\ plan","from":[{"name":"Ann Lee","email":"ann@example.invalid"}],"to":[{"name":"Dee","email":"dee@example.invalid"}],"date":"2026-12-01T10:20:00Z","size":333,"hasAttachment":true},{"id":"41","messageId":"m41@example.invalid","inReplyTo":[],"flags":[],"subject":"Lunch","from":[{"name":null,"email":"bo@example.invalid"}],"to":[],"date":"2026-12-01T09:00:00Z","size":200,"hasAttachment":false}],"nextPage":null,"total":2,"errors":[]}'
HML_ERROR='{"error":"cannot reach imap.example.org","sources":["timed out"]}'
envelopes_for() { [[ "$1" == 2* ]] && print -r -- "$ENV_V2" || print -r -- "$ENV_V3" }
same_json() { [[ "$(print -r -- "$1" | jq -cS .)" == "$(print -r -- "$2" | jq -cS .)" ]] || { echo "expected: $1"; echo "got: $2"; return 1 } }

list_is_normalized() {
    local v out want='[{"id":42,"flags":["Seen","Flagged"],"subject":"Budget \\ plan","from":{"name":"Ann Lee","addr":"ann@example.invalid"},"to":{"name":"Dee","addr":"dee@example.invalid"},"date":"2026-12-01 10:20:00Z","has_attachment":true,"message_id":"m42@example.invalid"},{"id":41,"flags":[],"subject":"Lunch","from":{"name":null,"addr":"bo@example.invalid"},"to":{"name":null,"addr":null},"date":"2026-12-01 09:00:00Z","has_attachment":false,"message_id":"m41@example.invalid"}]'
    for v in 2.2.1 3.0.0; do
        use $v; canned envelope-list "$(envelopes_for $v)"
        out=$(_em_hml_list Work 7) || return 1
        same_json "$want" "$out" || { echo "(v$v)"; return 1 }
    done
    want_calls $'envelope list -m Work -s 7 --has-attachment --json\nenvelope list -m Work -s 7 --has-attachment --json'
}
list_failure_is_not_an_empty_inbox() {
    canned envelope-list "$HML_ERROR" 1; canned envelope-search "$HML_ERROR" 1
    local cmd out rc
    for cmd in inbox unread dash; do
        out=$(em $cmd 2>&1); rc=$?
        (( rc != 0 )) && want_text "cannot reach imap.example.org" "$out" || { echo "em $cmd exit $rc"; return 1 }
        [[ "$out" != *"no emails"* && "$out" != *"Inbox zero"* ]] || { echo "em $cmd: $out"; return 1 }
    done
}
search_sends_one_phrase() {
    use 3.0.0; canned envelope-search "$ENV_V3"; _em_hml_search 'budget "q3" a\b' Work >/dev/null || return 1
    use 2.2.1; canned envelope-search "$ENV_V2"; _em_hml_search 'budget "q3" a\b' Work >/dev/null || return 1
    use 2.2.1; _em_hml_search 'please order by friday' Work >/dev/null || return 1
    want_calls 'envelope search -m Work -s 100 --has-attachment --json subject:"budget \"q3\" a\\b"
envelope search -m Work -s 100 --has-attachment --json subject "budget \"q3\" a\\b"
envelope search -m Work -s 100 --has-attachment --json subject "please Order by friday"'
}
find_reports_a_failed_search() {
    canned envelope-search "$HML_ERROR" 1; canned envelope-list "$ENV_V3"
    local out rc
    out=$(em find lunch 2>&1); rc=$?
    want_rc 0 $rc && want_text "cannot reach imap.example.org" "$out" && want_text "Lunch" "$out" || return 1
    [[ "$out" != *"returned no results"* ]] || { echo "$out"; return 1 }
    canned envelope-list "$HML_ERROR" 1
    out=$(em find lunch 2>&1); rc=$?
    want_rc 1 $rc && [[ "$out" != *"0 results"* ]] || { echo "$out"; return 1 }
}
unread_is_counted_by_the_server() {
    use 3.0.0; canned envelope-search "$ENV_V3"; [[ "$(_em_hml_unread_count)" == 2 ]] || return 1
    use 2.2.1; canned envelope-search "$ENV_V2"; [[ "$(_em_hml_unread_count)" == 2 ]] || return 1
    want_calls $'envelope search -m INBOX -s 1000 --json is:unread\nenvelope search -m INBOX -s 1000 --json not flag seen' || return 1
    canned envelope-search "$HML_ERROR" 1
    local out rc; out=$(_em_hml_unread_count 2>/dev/null); rc=$?
    want_rc 1 $rc && [[ -z "$out" ]]
}
run_check "envelopes have one shape on 2.2.1 and 3.0.0"          list_is_normalized
run_check "inbox, unread and dash fail when himalaya fails"      list_failure_is_not_an_empty_inbox
run_check "search sends the whole query as one quoted phrase"    search_sends_one_phrase
run_check "em find says when the server search failed"           find_reports_a_failed_search
run_check "unread count comes from a server search"              unread_is_counted_by_the_server

# --- read ---
MSG_V2='{"html_body":[1],"text_body":[1],"attachments":[],"parts":[{"headers":[{"name":"subject","value":{"Text":"Budget"}},{"name":"date","value":{"DateTime":{"year":2026,"month":12,"day":1,"hour":10,"minute":5,"second":0}}},{"name":"from","value":{"Address":{"List":[{"name":"Ann Lee","address":"ann@example.invalid"}]}}},{"name":"to","value":{"Address":{"List":[{"name":null,"address":"me@example.invalid"}]}}}],"body":{"Multipart":[1]}},{"headers":[],"body":{"Text":"path C:\\new\\table\n"}}]}'
MSG_V3='{"id":"42","subject":"Budget","headers":{"from":[{"name":"Ann Lee","email":"ann@example.invalid"}],"to":[{"name":null,"email":"me@example.invalid"}],"subject":"Budget","date":"2026-12-01T10:05:00Z"},"text":"path C:\\new\\table\n","html":null,"parts":[]}'
HTML_V2='{"html_body":[1],"text_body":[1],"attachments":[],"parts":[{"headers":[],"body":{"Multipart":[1]}},{"headers":[],"body":{"Html":"<p>Hello <b>there</b></p>"}}]}'
HTML_V3='{"id":"42","headers":{"from":[],"to":[],"subject":"x","date":null},"text":null,"html":"<p>Hello <b>there</b></p>","parts":[]}'

read_text_is_the_body_only() {
    local v out
    for v in 2.2.1 3.0.0; do
        use $v; [[ $v == 2* ]] && canned message-read "$MSG_V2" || canned message-read "$MSG_V3"
        out=$(_em_hml_read 42 text Work) || return 1
        [[ "$out" == 'path C:\new\table' ]] || { echo "v$v: $out"; return 1 }
        out=$(_em_hml_read 42 plain Work) || return 1
        [[ "$out" == *"From: Ann Lee <ann@example.invalid>"*"Subject: Budget"*"2026-12-01"*'path C:\new\table' ]] || { echo "v$v plain: $out"; return 1 }
    done
    [[ "$(calls | sort -u)" == "message read -m Work --json -- 42" ]] || { calls; return 1 }
}
read_html_only_mail() {
    local v out
    for v in 2.2.1 3.0.0; do
        use $v; [[ $v == 2* ]] && canned message-read "$HTML_V2" || canned message-read "$HTML_V3"
        out=$(_em_hml_read 42 text); [[ "$out" == *Hello*there* && "$out" != *"<"* ]] || { echo "v$v text: $out"; return 1 }
        out=$(_em_hml_read 42 html); [[ "$out" == "<p>Hello <b>there</b></p>" ]] || { echo "v$v html: $out"; return 1 }
    done
}
read_uses_the_current_folder() {
    canned message-read "$MSG_V3"
    FLOW_EMAIL_FOLDER=Work _em_hml_read 42 text >/dev/null
    want_calls "message read -m Work --json -- 42"
}
only_em_read_marks_seen() {
    canned envelope-list "$ENV_V3"; canned message-read "$MSG_V3"
    em read 42 >/dev/null 2>&1; [[ "$(calls)" == *"message read -m INBOX --seen --json -- 42"* ]] || { calls; return 1 }
    : > "$HML_STUB_LOG"
    em read --raw 42 >/dev/null 2>&1; _em_hml_read 42 html >/dev/null; folder=INBOX _em_preview_message 42 >/dev/null
    [[ "$(calls)" != *--seen* && "$(calls)" == *"message read -m INBOX --raw -- 42"* ]] || { calls; return 1 }
}
read_failure_shows_the_reason() {
    canned envelope-list "$ENV_V3"; canned message-read "$HML_ERROR" 1
    local out rc; out=$(em read 42 2>&1); rc=$?
    want_rc 1 $rc && want_text "cannot reach imap.example.org" "$out"
}
headers_stop_at_the_blank_line() {
    canned message-read $'Subject: x\r\nReferences: <a@x>\r\n <b@x>\r\n\r\nReferences: <body@x>\r'
    local out; out=$(_em_hml_headers 42 Work) || return 1
    [[ "$out" == $'Subject: x\nReferences: <a@x>\n <b@x>' ]] && want_calls "message read -m Work --raw -- 42" || { print -r -- "${(V)out}"; return 1 }
}
run_check "text is the body, plain adds the main headers"      read_text_is_the_body_only
run_check "HTML-only mail is readable as text and HTML"        read_html_only_mail
run_check "read defaults to the current folder"                read_uses_the_current_folder
run_check "only em read marks a message as seen"               only_em_read_marks_seen
run_check "em read shows why himalaya failed"                  read_failure_shows_the_reason
run_check "headers handle CRLF and folded lines"               headers_stop_at_the_blank_line

# --- flags ---
flag_spelling() {
    export FLOW_EMAIL_FOLDER=Work
    em flag 42 >/dev/null 2>&1 && em unflag 42 >/dev/null 2>&1 || return 1
    want_calls $'flag add -m Work -f flagged -- 42\nflag remove -m Work -f flagged -- 42'
}
flag_failure_is_reported() {
    canned flag-add 'Error: NO read-only mailbox' 1
    _em_undo_clear 2>/dev/null
    local out rc; out=$(em flag 42 2>&1); rc=$?
    want_rc 1 $rc && want_text "read-only mailbox" "$out" && [[ "$out" != *"Flagged email"* && -z "$(_em_undo_get)" ]] || { echo "$out"; return 1 }
}
run_check "flag and unflag use lowercase names and the folder"  flag_spelling
run_check "a failed flag is not reported or recorded as done"   flag_failure_is_reported
missing_features_say_so() {
    local out rc
    out=$(_em_hml_flags list 42 2>&1); rc=$?
    want_rc 69 $rc && want_text "Listing flags is not available on himalaya v2/v3" "$out" || return 1
    out=$(em watch start 2>&1); rc=$?
    want_rc 69 $rc && want_text "Watching a folder is not available on himalaya v2/v3" "$out" && want_calls ""
}
run_check "flag list and watch start exit 69 with the reason"   missing_features_say_so

# --- move, delete, purge, restore, undo ---
MOVED='{"count":1,"queued":false,"errors":[]}'
BOXES='{"mailboxes":[{"id":"INBOX","name":"INBOX","role":"inbox"},{"id":"Bin","name":"Deleted Items","role":"trash"}]}'
unset FLOW_EMAIL_TRASH_FOLDER
move_spelling() {
    canned message-move "$MOVED"
    _em_hml_move Work "Old Mail" 42 43 && _em_hml_move INBOX Work '1:*' 2>/dev/null && return 1
    want_calls 'message move -f Work -t Old Mail --json -- 42 43'
}
move_failure_is_reported() {
    canned envelope-list "$ENV_V3"; canned message-move '{"error":"no such mailbox","sources":[]}' 1
    _em_undo_clear 2>/dev/null
    local out rc; out=$(em move Nowhere 42 2>&1); rc=$?
    want_rc 1 $rc && want_text "no such mailbox" "$out" && [[ "$out" != *"Moved "* && -z "$(_em_undo_get)" ]]
}
undo_move_finds_the_new_id() {
    canned envelope-list "$ENV_V3"; canned message-move "$MOVED"
    em move Work 42 >/dev/null 2>&1 || return 1
    canned envelope-list "${ENV_V3/\"id\":\"42\"/\"id\":\"907\"}"
    local out; out=$(em undo 2>&1) || { echo "$out"; return 1 }
    want_calls 'envelope list -m INBOX -s 100 --has-attachment --json
message move -f INBOX -t Work --json -- 42
envelope list -m Work -s 100 --has-attachment --json
message move -f Work -t INBOX --json -- 907'
}
undo_move_refuses_without_a_match() {
    canned envelope-list "$ENV_V3"; canned message-move "$MOVED"
    _em_undo_record move INBOX Work 'gone@example.invalid'
    local out rc; out=$(em undo 2>&1); rc=$?
    want_rc 1 $rc && [[ "$out" != *"Undid"* && -n "$(_em_undo_get)" ]] || { echo "$out"; return 1 }
    _em_undo_record move INBOX Work ''
    out=$(em undo 2>&1); rc=$?
    want_rc 1 $rc && want_calls 'envelope list -m Work -s 100 --has-attachment --json'
}
delete_moves_to_trash() {
    canned message-move "$MOVED"; canned mailbox-list "$BOXES"
    use 3.0.0; em delete 42 <<< y >/dev/null 2>&1 || return 1
    use 2.2.1; em delete 42 <<< y >/dev/null 2>&1 || return 1
    export FLOW_EMAIL_TRASH_FOLDER=Junk; em delete 42 <<< y >/dev/null 2>&1 || return 1
    want_calls 'message move -f INBOX -t trash --json -- 42
mailbox list --json
message move -f INBOX -t Deleted Items --json -- 42
message move -f INBOX -t Junk --json -- 42'
}
delete_failure_is_reported() {
    canned message-move '{"error":"connection lost","sources":[]}' 1; canned envelope-list "$ENV_V3"; canned envelope-search "$ENV_V3"
    local args out rc
    for args in "42" "--query lunch"; do
        out=$(em delete ${=args} <<< y 2>&1); rc=$?
        want_rc 1 $rc && want_text "connection lost" "$out" && [[ "$out" != *"Deleted "* ]] || { echo "em delete $args: $out"; return 1 }
    done
}
delete_reports_a_failed_listing() {
    canned envelope-list "$HML_ERROR" 1; canned envelope-search "$HML_ERROR" 1
    local args out rc
    for args in "--folder Work" "--query lunch"; do
        out=$(em delete ${=args} <<< y 2>&1); rc=$?
        want_rc 1 $rc && want_text "cannot reach" "$out" && [[ "$out" != *"No emails"* ]] || { echo "em delete $args: $out"; return 1 }
    done
}
delete_checks_its_arguments() {
    local rc args
    em delete '1:*' <<< y >/dev/null 2>&1 && return 1
    em delete --folder '' 42 <<< y >/dev/null 2>&1 && return 1
    em delete --query lunch 42 <<< y >/dev/null 2>&1 && return 1
    want_calls ''
}
delete_with_folder_and_ids_keeps_to_the_ids() {
    canned message-move "$MOVED"; canned mailbox-list "$BOXES"
    em delete --folder Work 42 <<< y >/dev/null 2>&1 || return 1
    want_calls $'mailbox list --json\nmessage move -f Work -t Deleted Items --json -- 42'
}
delete_inside_trash_points_to_purge() {
    canned mailbox-list "$BOXES"
    local out rc; out=$(em delete --folder "Deleted Items" 42 <<< y 2>&1); rc=$?
    want_rc 1 $rc && want_text "--purge" "$out" && want_calls 'mailbox list --json'
}
purge_only_in_trash() {
    canned mailbox-list "$BOXES"; canned message-delete '{"action":"deleted","count":1,"errors":[]}'
    local out rc
    out=$(em delete --purge 42 <<< yes 2>&1); rc=$?
    want_rc 69 $rc && want_text "Deleted Items" "$out" && [[ "$out" != *"ermanently deleted"* ]] || return 1
    out=$(em delete --folder "Deleted Items" --purge 42 <<< y 2>&1)
    want_calls $'mailbox list --json\nmailbox list --json' || return 1
    out=$(em delete --folder "Deleted Items" --purge 42 <<< yes 2>&1); rc=$?
    want_rc 0 $rc && want_text "ermanently deleted 1" "$out" || return 1
    want_calls 'mailbox list --json
mailbox list --json
mailbox list --json
message delete -m Deleted Items --json -- 42'
}
purge_never_mixes_folders() {
    # A folder that only looks like the trash: its IDs mean other mail there
    canned mailbox-list "$BOXES"; canned message-delete '{"action":"deleted","count":1,"errors":[]}'
    local out rc
    out=$(em delete --folder Trash --purge 42 <<< yes 2>&1); rc=$?
    want_rc 69 $rc && want_text "Deleted Items" "$out" && [[ "$(<$HML_STUB_LOG)" != *"message delete"* ]]
}
purge_needs_proof() {
    export FLOW_EMAIL_TRASH_FOLDER=Bin
    local action out rc
    for action in moved-to-trash flagged; do
        canned message-delete "{\"action\":\"$action\",\"count\":1}"
        out=$(em delete --folder Bin --purge 42 <<< yes 2>&1); rc=$?
        want_rc 1 $rc && [[ "$out" != *"ermanently deleted"* ]] || { echo "$action: $out"; return 1 }
    done
    canned message-delete '{"error":"denied","sources":[]}' 1
    out=$(em delete --folder Bin --purge 42 <<< yes 2>&1); rc=$?
    want_rc 1 $rc && want_text denied "$out"
}
unknown_trash_is_not_guessed() {
    canned mailbox-list '{"mailboxes":[{"id":"INBOX","name":"INBOX","role":null}]}'
    local out rc
    out=$(em delete --folder Trash --purge 42 <<< yes 2>&1); rc=$?
    want_rc 69 $rc && want_text "FLOW_EMAIL_TRASH_FOLDER" "$out" || return 1
    out=$(em restore 42 2>&1); rc=$?
    want_rc 69 $rc && want_calls $'mailbox list --json\nmailbox list --json'
}
restore_uses_the_real_trash() {
    canned mailbox-list "$BOXES"; canned message-move "$MOVED"
    em restore 42 >/dev/null 2>&1 || return 1
    want_calls $'mailbox list --json\nmessage move -f Deleted Items -t INBOX --json -- 42'
}
run_check "move names both folders and refuses id ranges"       move_spelling
run_check "a failed move is not reported or recorded as done"   move_failure_is_reported
run_check "undo of a move finds the message's new id"           undo_move_finds_the_new_id
run_check "undo of a move never guesses which message it was"   undo_move_refuses_without_a_match
run_check "delete moves to the account's trash folder"          delete_moves_to_trash
run_check "a failed delete is not reported as done"             delete_failure_is_reported
run_check "delete says when the listing failed"                 delete_reports_a_failed_listing
run_check "delete refuses ranges, empty folders and id+query"   delete_checks_its_arguments
run_check "delete --folder X ID touches only that id"           delete_with_folder_and_ids_keeps_to_the_ids
run_check "delete inside trash points to --purge"               delete_inside_trash_points_to_purge
run_check "purge works only in trash and only after yes"        purge_only_in_trash
delete_lists_plain_subjects() {
    canned mailbox-list "$BOXES"; canned envelope-search "$ENV_V3"
    local out; out=$(em delete --query x <<< n 2>&1)
    want_text '1. "' "$out" && [[ "$out" != *'\033['* ]] || { print -r -- "$out"; return 1 }
}
failed_move_reads_as_text() {
    local out body
    for body in '{"error":"no such message","sources":["imap said no"],"backtrace":null}' '{"count":0,"errors":[{"id":"5","code":"x","error":"no such message"}]}' 'Error: no such message'; do
        canned message-move "$body" 1
        out=$(em move Archive 5 2>&1)
        want_text "no such message" "$out" && [[ "$out" != *'"error"'* ]] || { print -r -- "$out"; return 1 }
    done
}
move_counts_what_moved() {
    # On IMAP himalaya exits 0 when no ID matched
    local out rc body
    for body in '{"message":"No message moved: no id matched in the source mailbox"}' '{"count":0,"queued":false,"errors":[]}'; do
        canned envelope-list "$ENV_V3"; canned message-move "$body"
        out=$(em move Archive 42 2>&1); rc=$?
        want_rc 1 $rc && want_text "Moved 0 of 1" "$out" && [[ "$out" != *"✓"* ]] || { print -r -- "$out"; return 1 }
    done
    canned message-move '{"message":"1 message successfully moved"}'
    out=$(em move Archive 42 43 2>&1); rc=$?
    want_rc 1 $rc && want_text "Moved 1 of 2" "$out" && [[ "$out" != *"Move failed"* ]] || return 1
    canned message-move '{"message":"2 messages successfully moved"}'
    out=$(em move Archive 42 43 2>&1); rc=$?
    want_rc 0 $rc || return 1
    export FLOW_EMAIL_TRASH_FOLDER=Bin
    canned message-delete '{"action":"deleted","count":0}'
    out=$(em delete --folder Bin --purge 42 <<< yes 2>&1); rc=$?
    want_rc 1 $rc && want_text "Erased 0 of 1" "$out"
}
run_check "a move or purge that matched nothing is a failure"    move_counts_what_moved
partial_move_replaces_undo() {
    # One of two moved: em undo must not reverse the older move instead
    local out
    canned envelope-list "$ENV_V3"
    _em_undo_record move INBOX Older "<old@x>"
    canned message-move '{"message":"No message moved: no id matched in the source mailbox"}'
    em move Archive 42 43 &>/dev/null
    want_text "Older" "$(_em_undo_get)" || return 1
    # v3 exits 3 for any failure, also when nothing moved
    for out in '{"count":0,"queued":false,"errors":["gone"]}' '{"error":"gone","sources":[]}'; do
        canned message-move "$out" 3
        out=$(em move Archive 42 43 2>&1)
        want_text "Move failed" "$out" && want_text "Older" "$(_em_undo_get)" || return 1
    done
    canned message-move '{"message":"1 message successfully moved"}'
    em move Archive 42 43 &>/dev/null
    out=$(_em_undo_get)
    [[ "$out" == "move|INBOX|Archive|"* ]] || { print -r -- "undo is: $out"; return 1 }
}
delete_never_mixes_folders() {
    # A folder that only resembles the trash: its IDs mean other mail there
    local out rc
    export FLOW_EMAIL_TRASH_FOLDER="Deleted Items"
    out=$(em delete --folder Trash 42 <<< y 2>&1); rc=$?
    want_rc 1 $rc && [[ "$out" != *"--purge"* ]] && want_text "Deleted Items" "$out" || { print -r -- "$out"; return 1 }
    out=$(em delete --folder "Deleted Items" 42 <<< y 2>&1); rc=$?
    want_rc 1 $rc && want_text "--purge" "$out"
}
run_check "a partial move replaces the older undo"              partial_move_replaces_undo
run_check "delete never suggests purging look-alike folders"    delete_never_mixes_folders
run_check "delete lists subjects without raw color codes"       delete_lists_plain_subjects
run_check "a failed move shows himalaya's message, not JSON"     failed_move_reads_as_text
run_check "purge refuses a folder that only resembles the trash" purge_never_mixes_folders
run_check "purge is reported only when himalaya deleted"        purge_needs_proof
run_check "an unknown trash folder is not guessed"              unknown_trash_is_not_guessed
run_check "restore reads from the account's trash folder"       restore_uses_the_real_trash

# --- snooze ---
snooze_moves_then_records() {
    export HOME="$TMP/snooze1"; mkdir -p "$HOME"; sleep() { return 1 }
    canned envelope-list "$ENV_V3"; canned message-move "$MOVED"
    local out; out=$(em snooze 42 2h 2>&1) || { echo "$out"; return 1 }
    want_text "Snoozed #42" "$out" && [[ "$(jq -r '.[].subject' "$HOME/.flow/email-snooze/pending.json")" == 'Budget \ plan' ]] || return 1
    want_calls $'envelope list -m INBOX -s 100 --has-attachment --json\nmessage move -f INBOX -t Snoozed --json -- 42'
}
snooze_failure_records_nothing() {
    export HOME="$TMP/snooze2"; mkdir -p "$HOME"; sleep() { return 1 }
    use 3.0.0
    canned envelope-list "$ENV_V3"; canned mailbox-list "$BOXES"; canned message-move '{"error":"no such mailbox","sources":[]}' 1
    local out rc; out=$(em snooze 42 2h 2>&1); rc=$?
    want_rc 1 $rc && want_text "no such mailbox" "$out" && [[ "$out" != *"Snoozed #42"* ]] || { echo "$out"; return 1 }
    [[ "$(jq length "$HOME/.flow/email-snooze/pending.json" 2>/dev/null)" != 1 ]] || return 1
    want_calls 'envelope list -m INBOX -s 100 --has-attachment --json
message move -f INBOX -t Snoozed --json -- 42
mailbox list --json
mailbox create -- Snoozed
message move -f INBOX -t Snoozed --json -- 42'
}
run_check "snooze moves the message, then records it"           snooze_moves_then_records
run_check "snooze creates its folder and reports a failed move" snooze_failure_records_nothing

# --- attachments ---
ATT_V2='{"attachments":[{"id":"1","filename":"report.pdf","mime":"application/pdf","size":2048,"inline":false,"path":null},{"id":"2","filename":"invite.ics","mime":"text/calendar","size":300,"inline":false,"path":null}]}'
ATT_V3='{"attachments":[{"id":"1","filename":"report.pdf","mime":"application/pdf","size":2048,"role":"attachment","contentId":null,"path":null},{"id":"2","filename":"invite.ics","mime":"text/calendar","size":300,"role":"attachment","contentId":null,"path":null}]}'
attach_list_shows_files() {
    export FLOW_EMAIL_FOLDER=Work
    local v out
    for v in 2.2.1 3.0.0; do
        use $v; [[ $v == 2* ]] && canned attachment-list "$ATT_V2" || canned attachment-list "$ATT_V3"
        out=$(em attach list 42 2>&1) || { echo "$out"; return 1 }
        want_text "report.pdf" "$out" && want_text "application/pdf" "$out" && want_text "2 KB" "$out" || return 1
    done
    want_calls $'attachment list -m Work --json -- 42\nattachment list -m Work --json -- 42'
}
attach_list_failure() {
    canned attachment-list "$HML_ERROR" 1
    local out rc; out=$(em attach list 42 2>&1); rc=$?
    want_rc 1 $rc && want_text "cannot reach" "$out" && [[ "$out" != *"No attachments"* ]]
}
attach_get_reports_the_saved_name() {
    local dir="$TMP/dl"; mkdir -p "$dir"; dir="${dir:A}"
    canned attachment-list "$ATT_V3"
    canned attachment-download "{\"attachments\":[{\"id\":\"2\",\"filename\":\"invite.ics\",\"mime\":\"text/calendar\",\"size\":300,\"path\":\"$dir/invite (1).ics\"}]}"
    local out rc; out=$(em attach get 42 invite.ics "$dir" 2>&1) || { echo "$out"; return 1 }
    want_text "invite (1).ics" "$out" || return 1
    out=$(em attach get 42 missing.txt "$dir" 2>&1); rc=$?
    want_rc 1 $rc || return 1
    want_calls "attachment list -m INBOX --json -- 42
attachment download -m INBOX -d $dir --json -- 42 2
attachment list -m INBOX --json -- 42"
}
attach_rejects_a_path_outside() {
    local dir="$TMP/dl"; mkdir -p "$dir"
    canned attachment-download '{"attachments":[{"id":"1","filename":"x","mime":"a/b","size":3,"path":"/tmp/elsewhere/x"}]}'
    local out rc; out=$(em attach 42 "$dir" 2>&1); rc=$?
    want_rc 1 $rc && want_text "outside" "$out" && [[ "$out" != *"Attachments saved"* ]]
}
attach_without_files_is_not_success() {
    local out rc
    canned attachment-download '{"attachments":[]}'
    out=$(em attach 42 "$TMP/dl" 2>&1); rc=$?
    want_rc 1 $rc && want_text "No attachments" "$out" && [[ "$out" != *"saved"* ]] || { echo "$out"; return 1 }
    canned attachment-download "$HML_ERROR" 1
    out=$(em attach 42 "$TMP/dl" 2>&1); rc=$?
    want_rc 1 $rc && want_text "cannot reach" "$out" && [[ "$out" != *"saved"* ]]
}
calendar_reads_only_this_message() {
    # Stands in for the stub, because the reply must name em's private folder
    mkdir -p "$TMP/icsbin"
    cat > "$TMP/icsbin/himalaya" <<'SH'
#!/bin/sh
case "$1 $2" in
    "--version ") echo "himalaya 3.0.0" ;;
    "attachment list") printf '%s\n' "$ATT_V3" ;;
    "attachment download")
        echo "$*" > "$TMP/ics.args"
        printf 'BEGIN:VCALENDAR\nBEGIN:VEVENT\nSUMMARY:Right event\nDTSTART:20261201T100000Z\nEND:VEVENT\nEND:VCALENDAR\n' > "$6/invite.ics"
        jq -nc --arg p "$6/invite.ics" '{attachments:[{id:"2",filename:"invite.ics",mime:"text/calendar",size:3,path:$p}]}' ;;
esac
SH
    chmod +x "$TMP/icsbin/himalaya"
    export TMP ATT_V3 PATH="$TMP/icsbin:$PATH"
    export TMPDIR="$TMP/ics"; mkdir -p "$TMPDIR"
    printf 'BEGIN:VCALENDAR\nBEGIN:VEVENT\nSUMMARY:Wrong event\nEND:VEVENT\nEND:VCALENDAR\n' > "$TMPDIR/a.ics"
    local out; out=$(em calendar 42 </dev/null 2>&1)
    want_text "Right event" "$out" && [[ "$out" != *"Wrong event"* && "$(<$TMP/ics.args)" == *"-- 42 2" ]] || { echo "$out"; return 1 }
    [[ "$(print -rl -- "$TMPDIR"/*(N:t))" == a.ics ]] || { ls "$TMPDIR"; return 1 }
}
run_check "attach list shows name, type and size"                attach_list_shows_files
run_check "attach list fails when himalaya fails"                attach_list_failure
run_check "attach get downloads one file and names it"           attach_get_reports_the_saved_name
run_check "attach rejects a file saved outside the folder"       attach_rejects_a_path_outside
run_check "attach without files is not a success"                attach_without_files_is_not_success
run_check "calendar reads this message's invite and cleans up"   calendar_reads_only_this_message

# --- picker and inbox rows ---
picker_uses_its_folder() {
    canned envelope-list "$ENV_V3"
    mkdir -p "$TMP/fzfpick"; printf '#!/bin/sh\ncat >/dev/null\necho FLAG:42\n' > "$TMP/fzfpick/fzf"; chmod +x "$TMP/fzfpick/fzf"
    PATH="$TMP/fzfpick:$PATH"
    em pick Work >/dev/null 2>&1
    want_text "flag add -m Work -f flagged -- 42" "$(calls)"
}
inbox_rows_keep_their_columns() {
    canned envelope-list '{"envelopes":[{"id":"7","messageId":"a@b","flags":[{"raw":"\\Seen","iana":"seen"}],"subject":"Plain subject","from":[{"name":"Cy","email":"cy@example.invalid"}],"to":[],"date":"2026-12-01T10:20:00Z","hasAttachment":false}]}'
    local out; out=$(em inbox 2>&1 | grep 'Plain subject')
    [[ "$out" == *7*Cy*"Plain subject"*2026-12-01* ]] || { echo "row: $out"; return 1 }
}
run_check "em pick FOLDER acts on that folder"                   picker_uses_its_folder
run_check "inbox rows without an indicator keep their columns"   inbox_rows_keep_their_columns

# --- folder picker ---
picker_shows_why_folders_failed() {
    canned mailbox-list '{"code":null,"error":"login refused","sources":[],"backtrace":null}' 1
    printf '#!/bin/sh\ncat >/dev/null\nexit 1\n' > "$TMP/bin-fzf"; mkdir -p "$TMP/fzf"; mv "$TMP/bin-fzf" "$TMP/fzf/fzf"; chmod +x "$TMP/fzf/fzf"
    PATH="$TMP/fzf:$PATH"
    local out rc
    out=$(em move --pick 5 2>&1); rc=$?
    want_rc 1 $rc && want_text "login refused" "$out"
}
run_check "em move --pick says why the folder list failed" picker_shows_why_folders_failed

# --- doctor ---
doctor_threshold() {
    local v out
    for v in 2.2.1 3.0.0; do
        use $v; out=$(em doctor 2>&1)
        [[ "$out" != *"himalaya version"* ]] || { echo "v$v: $out"; return 1 }
    done
    export HML_STUB_VERSION_TEXT='himalaya v1.1.0 +m2dir +imap'
    out=$(em doctor 2>&1)
    want_text "v1.1.0 < v2.0.0" "$out" || return 1
    out=$(_doctor_check_email 2>&1)
    want_text "1.1.0 < 2.0.0" "$out"
}
doctor_names_the_account() {
    canned account-list '{"accounts":[{"name":"other","default":false,"backends":["imap"]},{"name":"work","default":true,"backends":["imap"]}]}'
    canned envelope-list "$ENV_V3"
    _doctor_log_verbose() { echo "$*"; }
    local out; out=$(_doctor_email_connectivity 2>&1)
    want_text "(work)" "$out" && want_text "IMAP reachable" "$out"
}
run_check "em doctor and flow doctor want himalaya 2.0.0" doctor_threshold
run_check "flow doctor names the default account" doctor_names_the_account

# --- send, reply, forward ---
DRAFT_V2='{"from":"Dee <dee@example.invalid>","to":["\"Lee, Ann\" <ann@example.invalid>"],"cc":[],"bcc":[],"subject":"Re: Budget","body":"Hi\r\n\r\n> old"}'
DRAFT_V3='{"from":{"name":"Dee","email":"dee@example.invalid"},"to":[{"name":"Lee, Ann","email":"ann@example.invalid"}],"cc":[{"name":null,"email":"bo@example.invalid"}],"bcc":[],"subject":"Re: Budget","body":"Hi\n\n> old\n","attachments":[{"filename":"a b.pdf","mime":"application/pdf","size":9}]}'
# An editor that runs the sed script in $EDIT_SED, or exits with $EDIT_RC
cat > "$TMP/editor" <<'SH'
#!/bin/sh
for f; do :; done
cp "$f" "$HML_STUB_DIR/edited"
[ -n "${EDIT_RC:-}" ] && exit "$EDIT_RC"
sed "${EDIT_SED:-}" "$f" > "$f.new" && cat "$f.new" > "$f" && rm "$f.new"
SH
chmod +x "$TMP/editor"
# Checks run without a terminal, so the paths that open $EDITOR are called one
# level down. FLOW_DATA_DIR and TMPDIR start empty for each check.
use_mail() {
    local v="${1:-3.0.0}"
    use $v
    export EDITOR="$TMP/editor" TMPDIR="$HML_STUB_DIR/tmp"
    unset EDIT_SED EDIT_RC
    FLOW_DATA_DIR="$HML_STUB_DIR/data" FLOW_EMAIL_AI=claude FLOW_EMAIL_FOLDER=INBOX
    mkdir -p "$TMPDIR" "$FLOW_DATA_DIR"
    if [[ $v == 2* ]]; then canned message-read "$MSG_V2"; canned message-reply "$DRAFT_V2"; canned message-forward "$DRAFT_V2"
    else canned message-read "$MSG_V3"; canned message-reply "$DRAFT_V3"; canned message-forward "$DRAFT_V3"; fi
    _em_ai_execute() { print -r -- 'AI \text'; }
    _em_cache_dir() { print -r -- "$FLOW_DATA_DIR/cache"; }
}
# himalaya calls that send, without the name of the temporary body file
sends() { calls | grep -- ' --send ' | sed -E 's# --body-file [^ ]+# --body-file FILE#' }
want_sends() { local got="$(sends)"; [[ "$got" == "$1" ]] || { echo "expected sends: ${1:-(none)}"; echo "got: ${got:-(none)}"; return 1 } }
want_body() { [[ "$(cat "$HML_STUB_DIR/body"; echo .)" == "$1." ]] || { echo "expected body: ${(qqqq)1}"; echo "got: ${(qqqq)$(cat "$HML_STUB_DIR/body"; echo .)}"; return 1 } }
leftovers() { print -rl -- "$TMPDIR"/*(N) }

reply_sends_what_was_approved() {
    local v out rc cc
    for v in 2.2.1 3.0.0; do
        use_mail $v; : > "$HML_STUB_LOG"; cc=""; [[ $v == 3* ]] && cc=" --cc=bo@example.invalid"
        out=$(_em_draft_from_message reply 42 INBOX 'note' "" true <<< y 2>&1); rc=$?
        want_rc 0 $rc && want_text "Reply sent" "$out" &&
        want_sends "message reply --send --json --to=\"Lee, Ann\" <ann@example.invalid>$cc --subject=Re: Budget --body-file FILE --posting-style none -m INBOX -- 42" &&
        want_body $'Hi\n\n> old' || { echo "v$v: $out"; return 1 }
        [[ -z "$(leftovers)" ]] || { echo "left behind: $(leftovers)"; return 1 }
        [[ "$(<"$HML_STUB_DIR/edited")" != *vim* ]] || { echo "modeline in the draft"; return 1 }
    done
}
reply_drafts_with_a_quote_line() {
    use_mail; em reply 42 --force &>/dev/null
    want_text "--quote-headline=On 2026-12-01 10:05:00Z, Ann Lee <ann@example.invalid> wrote: -- 42" "$(calls)"
}
editor_changes_are_final() {
    use_mail
    export EDIT_SED='/^Cc:/d; s/^To:.*/to: new@example.invalid,/; s/^Hi$/-é \\nu \\\\ "q"/'
    local out; out=$(_em_draft_from_message reply 42 INBOX "" "" true --all <<< y 2>&1) || { echo "$out"; return 1 }
    want_text "message reply --json -m INBOX" "$(calls)" && want_text " --all -- 42" "$(calls | grep -v -- --send)" &&
    want_sends "message reply --send --json --to=new@example.invalid, --subject=Re: Budget --body-file FILE --posting-style none -m INBOX -- 42" &&
    want_body $'-é \\nu \\\\ "q"\n\n> old'
}
missing_recipient_is_not_sent() {
    use_mail; export EDIT_SED='s/^To:.*/To: , /'
    local out rc
    out=$(_em_draft_from_message reply 42 INBOX "" "" true <<< $'y\nn' 2>&1); rc=$?
    want_rc 2 $rc && want_text "No recipient" "$out" && want_sends "" || return 1
    out=$(_em_draft_from_message reply 42 INBOX "" --force true 2>&1); rc=$?
    want_rc 1 $rc && want_text "No recipient" "$out" && want_text "Draft kept: $TMPDIR/em-draft-" "$out" && want_sends ""
}
failed_send_keeps_the_draft() {
    use_mail
    local out rc file
    file=$(_em_compose_draft a@example.invalid Subj 'my text')
    canned message-compose "$HML_ERROR" 1
    out=$(_em_draft_finish compose "$file" --force false 2>&1); rc=$?
    want_rc 1 $rc && want_text "Draft kept: $file" "$out" && want_text "$(jq -r .error <<< "$HML_ERROR")" "$out" || return 1
    [[ "$out" != *"Email sent"* && "$(<"$file")" == *"my text"* ]]
}
failed_editor_sends_nothing() {
    use_mail; export EDIT_RC=3
    local out rc
    out=$(_em_draft_from_message reply 42 INBOX "" --force true 2>&1); rc=$?
    want_rc 1 $rc && want_text "Draft kept" "$out" && want_sends "" || return 1
    # Same for [e] at the prompt: no second chance to answer y
    out=$(em reply 42 <<< $'e\ny' 2>&1); rc=$?
    want_rc 1 $rc && want_text "Draft kept" "$out" && want_sends ""
}
cancel_saves_the_draft() {
    use_mail
    local out rc saved
    for out in 1 2; do
        em reply 42 <<< n &>/dev/null; rc=$?
        want_rc 2 $rc || return 1
    done
    saved=("$FLOW_DATA_DIR"/email-drafts/*(N))
    (( ${#saved} == 2 )) || { echo "saved: $saved"; return 1 }
    [[ "$(zstat +mode -o "$saved[1]" 2>/dev/null || stat -c %a "$saved[1]" 2>/dev/null || stat -f %Lp "$saved[1]")" == *600 ]] || { ls -l $saved; return 1 }
    [[ -z "$(leftovers)" ]] && want_sends ""
}
reply_all_needs_v3() {
    use_mail 2.2.1
    local out rc; out=$(em reply --all 42 2>&1); rc=$?
    want_rc 69 $rc && want_text "reply-all is not available on himalaya v2" "$out" && want_calls ""
}
save_copy_failure_counts_as_sent() {
    use_mail
    local reply out rc
    for reply in '{"code":null,"error":"Message sent, but saving a copy to Sent failed","sources":["no such folder"]}' '{"sent":true,"queued":false,"errors":[{"error":"no such folder"}]}'; do
        canned message-compose "$reply" 3
        out=$(em send --force a@example.invalid Subj 2>&1); rc=$?
        want_rc 0 $rc && want_text "its copy was not saved" "$out" && want_text "no such folder" "$out" || return 1
    done
}
send_reports_a_refused_message() {
    use_mail; canned message-compose "$HML_ERROR" 1
    local out rc; out=$(em send --force a@example.invalid Subj 2>&1); rc=$?
    want_rc 1 $rc && want_text "Not sent" "$out"
}
forward_mentions_attachments() {
    local out
    use_mail 3.0.0; out=$(em forward 42 z@example.invalid --force 2>&1); want_text "Attached from the original: a b.pdf" "$out" || return 1
    want_text "message forward --json -m INBOX" "$(calls)" && want_text "--to=z@example.invalid -- 42" "$(calls | grep -v -- --send)" || return 1
    use_mail 2.2.1; canned message-read "${MSG_V2/\"attachments\":\[\]/\"attachments\":[2]}"
    out=$(em forward 42 z@example.invalid --force 2>&1); want_text "NOT forwarded: 1 attachment" "$out"
}
prompt_ignores_the_cached_draft() {
    use_mail
    _em_cache_set draft 42 "cached reply"
    em reply 42 --prompt 'say no' --force &>/dev/null
    want_text 'AI \text' "$(<"$HML_STUB_DIR/draft-body")" || return 1
    _em_cache_set draft 42 "cached reply"
    em forward 42 z@example.invalid --force &>/dev/null
    want_text 'AI \text' "$(<"$HML_STUB_DIR/draft-body")"
}
respond_uses_its_folder() {
    use_mail; canned envelope-list "$ENV_V3"
    FLOW_EMAIL_FOLDER=INBOX
    _em_cache_set drafts Work/42 "work draft"; _em_cache_set drafts 41 "inbox draft"
    local out; out=$(em respond --review -f Work <<< $'y\ny' 2>&1)
    want_text "1 replied" "$out" && want_text "1 cached drafts" "$out" &&
    want_text "-m Work -- 42" "$(sends)" && want_text "work draft" "$(<"$HML_STUB_DIR/draft-body")" || return 1
    [[ "$(calls)" != *"-m INBOX"* ]] || { calls; return 1 }
    _em_cache_get drafts Work/42 &>/dev/null && { echo "draft still cached after the reply went out"; return 1 }
    out=$(_em_cache_set drafts Work/42 "work draft"; em respond --review -f Work <<< $'y\nn' 2>&1)
    want_text "0 replied" "$out" && want_text "1 skipped" "$out"
}
draft_parser() {
    local -A _em_draft; local _em_draft_error
    _em_draft_parse $'TO: a@x\n b@x\nCc: c@x\ncc : d@x\nSubject: a: b\n \nTo: body\n\n' || { echo "$_em_draft_error"; return 1 }
    [[ "$_em_draft[to]|$_em_draft[cc]|$_em_draft[subject]|$_em_draft[body]" == $'a@x b@x|c@x, d@x|a: b|To: body\n\n' ]] || { typeset -p _em_draft; return 1 }
    local bad
    for bad in $'To: a@x\nHello there\n' $'To: a@x\nReply-To: b@x\n\nx' $'To: a@x\nSubject: a\nSubject: b\n\nx' $'Subject: x\n\ny' $'To: a@x\nhttp://x\n\ny'; do
        _em_draft_parse "$bad" && { echo "accepted: $bad"; return 1 }
        [[ -n "$_em_draft_error" ]] || { echo "no reason for: $bad"; return 1 }
    done
    return 0
}
preview_drops_escape_codes() {
    use_mail; canned message-reply "${DRAFT_V3/> old/> \\u001b]0;x\\u0007old é}"
    local out; out=$(em reply 42 <<< n 2>&1)
    want_text "> ]0;xold é" "$out"
}
missing_message_makes_no_draft() {
    use_mail; canned message-read "$HML_ERROR" 1
    local out rc; out=$(_em_draft_from_message reply 42 INBOX "" --force false 2>&1); rc=$?
    want_rc 1 $rc && want_text "Could not draft a reply" "$out" && want_sends "" && [[ -z "$(leftovers)" ]]
}
editor_command_may_have_flags() {
    use_mail; mkdir -p "$TMP/my dir"; cp "$TMP/editor" "$TMP/my dir/vim"
    print -r -- hi > "$TMPDIR/f"
    EDITOR="$TMP/editor --wait" _em_open_in_editor "$TMPDIR/f" && EDITOR="$TMP/my dir/vim" _em_open_in_editor "$TMPDIR/f" &&
    [[ "$(<"$TMPDIR/f")" == hi ]]
}
run_check "a reply sends the approved text and recipients"        reply_sends_what_was_approved
run_check "a reply quotes with who wrote it and when"             reply_drafts_with_a_quote_line
run_check "a Cc removed in the editor stays removed"              editor_changes_are_final
run_check "a draft without a recipient is not sent"               missing_recipient_is_not_sent
run_check "a failed send keeps the draft"                         failed_send_keeps_the_draft
run_check "a failed editor sends nothing"                         failed_editor_sends_nothing
run_check "cancel exits 2 and saves a private copy each time"     cancel_saves_the_draft
run_check "reply-all exits 69 on v2 before anything runs"         reply_all_needs_v3
run_check "a failed Sent copy still counts as sent"               save_copy_failure_counts_as_sent
run_check "a refused message is reported as not sent"             send_reports_a_refused_message
run_check "forward says what happens to attachments"              forward_mentions_attachments
run_check "--prompt and forward do not reuse a cached reply"      prompt_ignores_the_cached_draft
run_check "em respond -f reads, caches and replies in its folder" respond_uses_its_folder
run_check "drafts are parsed or refused with a reason"            draft_parser
run_check "the preview drops terminal escape codes"               preview_drops_escape_codes
run_check "a message that cannot be read makes no draft"          missing_message_makes_no_draft
run_check "EDITOR may hold flags or a path with spaces"           editor_command_may_have_flags

# --- the right message, folder and text (Codex review of the himalaya 2/3 port) ---
flags_take_one_id() {
    local id
    for id in '1:*' '1,2' '*' ''; do _em_hml_flags add "$id" seen 2>/dev/null && { echo "accepted: $id"; return 1 }; done
    want_calls ""
}
undo_flag_uses_its_folder() {
    FLOW_EMAIL_FOLDER=Work em flag 42 &>/dev/null
    FLOW_EMAIL_FOLDER=INBOX em undo &>/dev/null || return 1
    want_calls $'flag add -m Work -f flagged -- 42\nflag remove -m Work -f flagged -- 42' || return 1
    # A record written before the folder was kept
    _em_undo_record flag 42
    local out rc; : > "$HML_STUB_LOG"; out=$(em undo 2>&1); rc=$?
    want_rc 1 $rc && want_text "Cannot tell which folder" "$out" && want_calls "" && [[ -z "$(_em_undo_get)" ]]
}
undo_records_only_what_moved() {
    canned envelope-list "$ENV_V3"
    canned message-move '{"count":1,"queued":false,"errors":["one failed"]}' 3
    # The second listing shows that 41 stayed
    local n="$HML_STUB_DIR/n"
    functions[real_list]=$functions[_em_hml_list]
    _em_hml_list() { [[ -e "$n" ]] || { : > "$n"; real_list "$@"; return }; real_list "$@" | jq -c 'map(select(.id == 41))' }
    em move Archive 42 41 &>/dev/null
    [[ "$(_em_undo_get)" == "move|INBOX|Archive|m42@example.invalid" ]] || { _em_undo_get; return 1 }
    rm -f "$n"; _em_hml_list() { [[ -e "$n" ]] && return 1; : > "$n"; real_list "$@" }
    em move Archive 42 41 &>/dev/null
    [[ "$(_em_undo_get)" == "move|INBOX|Archive|" ]] || { _em_undo_get; return 1 }
    # 42 moved, and another copy of the same message stayed as 41
    canned envelope-list "${ENV_V3/m41@/m42@}"
    rm -f "$n"; _em_hml_list() { [[ -e "$n" ]] || { : > "$n"; real_list "$@"; return }; real_list "$@" | jq -c 'map(select(.id == 41))' }
    em move Archive 42 &>/dev/null
    [[ "$(_em_undo_get)" == "move|INBOX|Archive|m42@example.invalid" ]] || { _em_undo_get; return 1 }
}
undo_refuses_two_copies() {
    canned envelope-list "${ENV_V3/m41@/m42@}"; canned message-move "$MOVED"
    _em_undo_record move INBOX Work m42@example.invalid
    local out rc; out=$(em undo 2>&1); rc=$?
    want_rc 1 $rc && want_text "more than one copy" "$out" && want_calls 'envelope list -m Work -s 100 --has-attachment --json'
}
forward_checks_the_original() {
    local v out rc now
    printf '#!/bin/sh\ncp "$HML_STUB_DIR/later" "$HML_STUB_DIR/message-read.out"\n' > "$TMP/swap"; chmod +x "$TMP/swap"
    for v in 2.2.1 3.0.0; do
        use_mail $v; export EDITOR="$TMP/swap"
        [[ $v == 2* ]] && now="$MSG_V2" || now="$MSG_V3"
        print -r -- "${now/Budget/Payroll}" > "$HML_STUB_DIR/later"
        out=$(_em_draft_from_message forward 42 INBOX "" --force true --to=z@example.invalid 2>&1); rc=$?
        want_rc 1 $rc && want_text "no longer the message you previewed" "$out" && want_text "Draft kept" "$out" && want_sends "" || { echo "v$v"; return 1 }
    done
    # Another flag on the same message is no reason to stop
    canned message-read "$MSG_V3"; print -r -- "$MSG_V3" | jq -c '.flags = ["seen"]' > "$HML_STUB_DIR/later"
    out=$(_em_draft_from_message forward 42 INBOX "" --force true --to=z@example.invalid 2>&1) || { echo "$out"; return 1 }
    [[ "$(sends)" == *"message forward --send"* ]]
}
no_ai_means_no_ai() {
    use_mail
    _em_ai_execute() { : > "$HML_STUB_DIR/ai"; echo text }
    local out rc
    em reply 42 --no-ai <<< n &>/dev/null; rc=$?
    want_rc 2 $rc && want_text "message reply" "$(calls)" || return 1
    out=$(em reply 42 --no-ai --force 2>&1); rc=$?
    want_rc 1 $rc && want_text "nothing to send" "$out" || return 1
    out=$(FLOW_EMAIL_AI=none; em reply 42 --prompt 'say yes' --force 2>&1); rc=$?
    want_rc 1 $rc && want_text "--prompt needs AI" "$out" && want_sends "" || return 1
    [[ ! -e "$HML_STUB_DIR/ai" ]] || { echo "the AI was called"; return 1 }
}
preview_is_complete() {
    use_mail; canned message-reply "${DRAFT_V3/> old/$(printf 'l%s\\n' {1..40})the end}"
    want_text "the end" "$(em reply 42 <<< n 2>&1)"
}
interrupted_send_is_not_a_failure() {
    use_mail; canned message-compose '' 130
    local out rc; out=$(em send --force a@example.invalid Subj 2>&1); rc=$?
    want_rc 130 $rc && [[ "$out" != *"Not sent"* && "$out" != *"Email sent"* ]] || { echo "$out"; return 1 }
}
queued_is_not_sent() {
    use_mail; canned message-compose '{"sent":false,"queued":true,"errors":[]}'
    local out rc; out=$(em send --force a@example.invalid Subj 2>&1); rc=$?
    want_rc 0 $rc && want_text "queued the message" "$out" && [[ "$out" != *"Email sent"* ]] || { echo "$out"; return 1 }
}
review_dry_run_opens_nothing() {
    use_mail; canned envelope-list "$ENV_V3"
    _em_cache_set drafts 42 "a draft"
    local out rc; out=$(em respond --review --dry-run <<< $'y\ny' 2>&1); rc=$?
    want_rc 0 $rc && want_text "Dry run" "$out" && [[ "$(calls)" != *"message reply"* ]] && want_sends ""
}
snooze_checks_its_file_first() {
    export HOME="$TMP/snooze3"; local dir="$HOME/.flow/email-snooze"; mkdir -p "$dir"
    canned envelope-list "$ENV_V3"; canned message-move "$MOVED"
    local bad out rc
    for bad in 'not json' '{"a":1}'; do
        print -r -- "$bad" > "$dir/pending.json"
        out=$(em snooze 42 2h 2>&1); rc=$?
        want_rc 1 $rc && want_text "was not snoozed" "$out" && [[ "$(calls)" != *"message move"* && "$(<"$dir/pending.json")" == "$bad" ]] || { echo "$out"; calls; return 1 }
    done
    [[ "$(print -rl -- "$dir"/*(N:t))" == pending.json ]] || { ls "$dir"; return 1 }
    # A blank file is an empty list, and a reminder added during the move stays
    print > "$dir/pending.json"
    functions[real_move]=$functions[_em_snooze_move]
    _em_snooze_move() { real_move "$@" && echo '[{"id":"7","wake":1}]' > "$dir/pending.json" }
    out=$(em snooze 42 2h 2>&1) && [[ "$(jq -c 'map(.id)' "$dir/pending.json")" == '["7","42"]' ]] || { echo "$out"; cat "$dir/pending.json"; return 1 }
}
attach_get_keeps_the_name() {
    local dir="$TMP/dl2" name out; mkdir -p "$dir"; dir="${dir:A}"
    canned attachment-download "{\"attachments\":[{\"id\":\"1\",\"filename\":\"x\",\"mime\":\"a/b\",\"size\":3,\"path\":\"$dir/x\"}]}"
    for name in 'notes..v2.pdf' 'a/b.pdf'; do
        canned attachment-list "${ATT_V3/report.pdf/$name}"
        out=$(em attach get 42 "$name" "$dir" 2>&1) || { echo "$name: $out"; return 1 }
    done
    # The list shows a line break as a space
    canned attachment-list "${ATT_V3/report.pdf/two\\nlines.pdf}"
    out=$(em attach get 42 'two lines.pdf' "$dir" 2>&1) || { echo "$out"; return 1 }
    [[ "$(calls | grep -c -- "attachment download -m INBOX -d $dir --json -- 42 1")" == 3 ]] || { calls; return 1 }
    # Two names that look the same in the list: download neither
    canned attachment-list "$(jq -c '(.. | arrays | select(length > 0 and (.[0] | type) == "object" and (.[0] | has("filename")))) |= [.[0] + {filename: "a\tb"}, .[0] + {filename: "a\nb"}]' <<< "$ATT_V3")"
    [[ "$(_em_hml_attachment_list 42 | jq length)" == 2 ]] || { echo "bad fixture"; return 1 }
    ! out=$(em attach get 42 'a b' "$dir" 2>&1) && [[ "$(calls | grep -c 'attachment download')" == 3 ]] || { echo "$out"; calls; return 1 }
}
partial_read_is_shown() {
    canned envelope-list "$ENV_V3"; canned message-read "$(jq -c '.errors = ["one part failed"]' <<< "$MSG_V3")" 3
    local out rc; out=$(em read 42 2>&1); rc=$?
    want_rc 3 $rc && want_text 'path C:' "$out" && want_text "one part failed" "$out" && [[ "$out" != *'"text"'* && "$out" != *"Could not read"* ]] || { echo "$out"; return 1 }
    canned message-read '{"text_body":null,"html_body":null}'
    ! out=$(em read 42 2>&1) || { echo "undecodable reply accepted: $out"; return 1 }
}
a_function_cannot_stand_in() {
    himalaya() { : > "$HML_STUB_DIR/function"; }
    canned mailbox-list "$LIST_V3"; em folders &>/dev/null
    [[ ! -e "$HML_STUB_DIR/function" ]] && want_calls 'mailbox list --json'
}
run_check "a flag change takes one plain id"                      flags_take_one_id
run_check "undo of a flag goes to the folder it was set in"       undo_flag_uses_its_folder
run_check "undo of a partial move covers only what moved"         undo_records_only_what_moved
run_check "undo of a move refuses when there are two copies"      undo_refuses_two_copies
run_check "forward stops if the original changed since"           forward_checks_the_original
run_check "--no-ai makes no AI call and refuses --prompt"         no_ai_means_no_ai
run_check "the preview shows the whole body"                      preview_is_complete
run_check "an interrupted send exits 130, not 'not sent'"         interrupted_send_is_not_a_failure
run_check "a queued message is not reported as sent"              queued_is_not_sent
run_check "respond --review --dry-run opens no draft"             review_dry_run_opens_nothing
run_check "snooze checks its reminder file before moving"         snooze_checks_its_file_first
run_check "attach get finds names with .., / or a line break"     attach_get_keeps_the_name
run_check "a partial read is shown and keeps exit 3"              partial_read_is_shown
run_check "a shell function named himalaya is not used"           a_function_cannot_stand_in

# --- inventory: nothing em sent above is unknown to the real binary ---
no_rejected_calls() {
    local bad; bad=$(grep '^REJECT' "$ALL_CALLS")
    [[ -z "$bad" ]] || { echo "$bad"; return 1 }
    [[ $(grep -c '^ok' "$ALL_CALLS") -gt 20 ]] || { echo "too few calls logged: the stub was bypassed"; return 1 }
}
run_check "himalaya 2.2.1 and 3.0.0 know every call em made" no_rejected_calls

echo ""
echo "Checks: $CHECKS_RUN  Passed: $CHECKS_PASSED  Failed: $CHECKS_FAILED"
(( CHECKS_FAILED == 0 ))
