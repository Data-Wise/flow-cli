#!/usr/bin/env zsh
# ══════════════════════════════════════════════════════════════════════════════
# TEST SUITE: Em v2.0 - Attachments
# ══════════════════════════════════════════════════════════════════════════════
#
# Purpose: Validate attachment listing, downloading, path traversal prevention,
#          names passed on unchanged by _em_attach_get, and version-aware
#          himalaya integration.
#
# Functions under test:
#   _em_attach_list            - List attachments for a message
#   _em_attach_get             - Download a specific attachment 
#   _em_hml_attachment_list    - Version-aware himalaya attachment list
#
# Created: 2026-02-26 (TDD — tests first)
# ══════════════════════════════════════════════════════════════════════════════

# Source shared test framework
SCRIPT_DIR="${0:A:h}"
PROJECT_ROOT="${SCRIPT_DIR:h}"
source "$SCRIPT_DIR/test-framework.zsh" || { echo "ERROR: Cannot source test-framework.zsh"; exit 1 }

# ============================================================================
# SETUP / CLEANUP
# ============================================================================

_test_tmpdir=""

setup() {
    FLOW_QUIET=1
    FLOW_ATLAS_ENABLED=no
    FLOW_PLUGIN_DIR="$PROJECT_ROOT"
    exec < /dev/null

    source "$PROJECT_ROOT/flow.plugin.zsh" 2>/dev/null

    # Create a temp download dir for tests
    _test_tmpdir=$(mktemp -d)

    # A stand-in himalaya on PATH that knows the real command tree
    # (tests/fixtures/himalaya); it rejects commands himalaya does not have
    export PATH="$PROJECT_ROOT/tests/fixtures/himalaya/bin:$PATH"
    rehash
}

cleanup() {
    reset_mocks
    [[ -n "$_test_tmpdir" && -d "$_test_tmpdir" ]] && rm -rf "$_test_tmpdir"
}
trap cleanup EXIT

setup

# ============================================================================
# TESTS
# ============================================================================

test_suite_start "Em v2.0 - Attachments"

# ---------------------------------------------------------------------------
# Function existence
# ---------------------------------------------------------------------------

test_case "_em_attach_list function exists"
if (( ${+functions[_em_attach_list]} )); then test_pass; else test_fail "_em_attach_list not defined"; fi

test_case "_em_attach_get function exists"
if (( ${+functions[_em_attach_get]} )); then test_pass; else test_fail "_em_attach_get not defined"; fi

test_case "_em_hml_attachment_list function exists"
if (( ${+functions[_em_hml_attachment_list]} )); then test_pass; else test_fail "_em_hml_attachment_list not defined"; fi

# ---------------------------------------------------------------------------
# Attachment listing
# ---------------------------------------------------------------------------

test_case "Attach list requires valid message ID"
_em_attach_list "" >/dev/null 2>&1
local rc=$?
assert_exit_code $rc 1 "Empty message ID should fail"
test_pass

# Before the adapter is mocked below
test_case "Attach list reports a failed himalaya call"
local output
echo '{"error":"no such mailbox","sources":[]}' > "$_test_tmpdir/attachment-list.out"
echo 1 > "$_test_tmpdir/attachment-list.rc"
output=$(HML_STUB_DIR="$_test_tmpdir" _em_attach_list "42" 2>&1)
rc=$?
assert_exit_code $rc 1
assert_contains "$output" "no such mailbox"
assert_not_contains "$output" "No attachments"
test_pass

test_case "Attach list with valid ID calls himalaya adapter"
_em_hml_attachment_list() { echo '[{"filename":"report.pdf","mime_type":"application/pdf","size":1200}]'; }
_em_validate_msg_id() { return 0; }
_em_attach_list "42" >/dev/null 2>&1
assert_exit_code $? 0
test_pass

# ---------------------------------------------------------------------------
# Attachment download
# ---------------------------------------------------------------------------

test_case "Attach get requires message ID and filename"
_em_attach_get "" "" >/dev/null 2>&1
local rc=$?
assert_exit_code $rc 1 "Missing args should fail"
test_pass

test_case "Attach get with valid args proceeds"
_em_validate_msg_id() { return 0; }
_em_hml_attachment_download() {
    # Simulate downloading by creating the file
    local target_dir="$3"
    touch "${target_dir}/${2}"
    echo "${target_dir}/${2}"
}
_em_attach_get "42" "report.pdf" "$_test_tmpdir" >/dev/null 2>&1
local rc=$?
assert_exit_code $rc 0
rm -f "$_test_tmpdir/report.pdf"
test_pass

# ---------------------------------------------------------------------------
# Path traversal prevention (inline in _em_attach_get)
# ---------------------------------------------------------------------------

# The name only picks an attachment; himalaya names the saved file, and the
# adapter refuses a path outside the folder (tests/test-em-himalaya-v2.zsh)
test_case "Attach get passes the name on unchanged, as a key"
local _got_file="$_test_tmpdir/got" _name
_em_hml_attachment_download() { print -r -- "$2" > "$_got_file"; echo "$3/saved"; }
for _name in "../../../etc/passwd" "subdir/file.txt" "notes..v2.pdf"; do
    _em_attach_get "42" "$_name" "$_test_tmpdir" >/dev/null 2>&1
    assert_exit_code $? 0
    assert_equals "$(<"$_got_file")" "$_name"
done
test_pass

test_case "Attach get fails when nothing was saved"
_em_hml_attachment_download() { return 0; }
_em_attach_get "42" "../../../etc/passwd" "$_test_tmpdir" >/dev/null 2>&1
assert_exit_code $? 1
test_pass

test_case "Empty filename rejected by attach get"
_em_attach_get "42" "" >/dev/null 2>&1
local rc=$?
assert_exit_code $rc 1 "Empty filename should fail"
test_pass

test_suite_end
exit $?
