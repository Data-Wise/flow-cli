#!/usr/bin/env zsh
# ══════════════════════════════════════════════════════════════════════════════
# TEST SUITE: Em v2.0 - Version Detection
# ══════════════════════════════════════════════════════════════════════════════
#
# Purpose: Validate himalaya version parsing, caching, comparison, and
#          minimum-version gating for em v2.0 features.
#
# Functions under test:
#   _em_hml_version          - Parse himalaya --version output
#   _em_hml_version_gte      - Numeric semver comparison (>= check)
#   _em_require_version      - User-friendly error for version-gated features
#   _em_hml_version_clear_cache - Cache invalidation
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

setup() {
    FLOW_QUIET=1
    FLOW_ATLAS_ENABLED=no
    FLOW_PLUGIN_DIR="$PROJECT_ROOT"
    exec < /dev/null

    source "$PROJECT_ROOT/flow.plugin.zsh" 2>/dev/null

    # A stand-in himalaya on PATH that knows the real command tree
    # (tests/fixtures/himalaya); it rejects commands himalaya does not have
    export PATH="$PROJECT_ROOT/tests/fixtures/himalaya/bin:$PATH"
    rehash
}

# Make the stub answer `himalaya --version` with this text
himalaya_says() {
    export HML_STUB_VERSION_TEXT="$1"
    _em_hml_version_clear_cache
}

cleanup() {
    reset_mocks 2>/dev/null
}
trap cleanup EXIT

setup

# ============================================================================
# TESTS
# ============================================================================

test_suite_start "Em v2.0 - Version Detection"

# ---------------------------------------------------------------------------
# Function existence
# ---------------------------------------------------------------------------

test_case "_em_hml_version function exists"
if (( ${+functions[_em_hml_version]} )); then test_pass; else test_fail "_em_hml_version not defined"; fi

test_case "_em_hml_version_gte function exists"
if (( ${+functions[_em_hml_version_gte]} )); then test_pass; else test_fail "_em_hml_version_gte not defined"; fi

test_case "_em_require_version function exists"
if (( ${+functions[_em_require_version]} )); then test_pass; else test_fail "_em_require_version not defined"; fi

test_case "_em_hml_version_clear_cache function exists"
if (( ${+functions[_em_hml_version_clear_cache]} )); then test_pass; else test_fail "_em_hml_version_clear_cache not defined"; fi

# ---------------------------------------------------------------------------
# Version parsing
# ---------------------------------------------------------------------------

test_case "Parses 'himalaya 1.2.0' to '1.2.0'"
himalaya_says "himalaya 1.2.0"
local ver=$(_em_hml_version 2>/dev/null)
assert_equals "$ver" "1.2.0" "Expected '1.2.0' but got '$ver'"
test_pass

test_case "Parses 'himalaya 0.9.1' to '0.9.1'"
himalaya_says "himalaya 0.9.1"
local ver=$(_em_hml_version 2>/dev/null)
assert_equals "$ver" "0.9.1" "Expected '0.9.1' but got '$ver'"
test_pass

test_case "Parses himalaya 3's 'v3.0.0' with build details"
himalaya_says "himalaya v3.0.0 +imap +smtp"
assert_equals "$(_em_hml_version 2>/dev/null)" "3.0.0"
test_pass

test_case "Parses a pre-release: 'himalaya 2.2.0-rc1' to '2.2.0'"
himalaya_says "himalaya 2.2.0-rc1"
assert_equals "$(_em_hml_version 2>/dev/null)" "2.2.0"
test_pass

test_case "Rejects text that is not himalaya's version"
himalaya_says "zsh: 3.0.0 not found"
_em_hml_version >/dev/null 2>&1
assert_exit_code $? 1
test_pass

# ---------------------------------------------------------------------------
# Version caching
# ---------------------------------------------------------------------------

test_case "Caches result in \$_EM_HML_VERSION"
himalaya_says "himalaya 1.2.0"
_em_hml_version >/dev/null 2>&1
assert_not_empty "$_EM_HML_VERSION" "Cache variable should be set after first call"
test_pass

test_case "Second call uses cache (himalaya not called again)"
himalaya_says "himalaya 1.2.0"
_em_hml_version >/dev/null 2>&1
# A changed answer with the same binary must not be noticed
export HML_STUB_VERSION_TEXT="himalaya 9.9.9"
local ver=$(_em_hml_version 2>/dev/null)
assert_equals "$ver" "1.2.0" "Should return cached version without calling himalaya"
test_pass

test_case "_em_hml_version_clear_cache clears cached version"
_EM_HML_VERSION="1.2.0"
_em_hml_version_clear_cache 2>/dev/null
assert_empty "$_EM_HML_VERSION" "Cache should be cleared"
test_pass

# ---------------------------------------------------------------------------
# Version comparison (_em_hml_version_gte)
# ---------------------------------------------------------------------------

test_case "1.2.0 >= 1.0.0 returns 0 (true)"
himalaya_says "himalaya 1.2.0"
_em_hml_version_gte "1.0.0" 2>/dev/null
assert_exit_code $? 0
test_pass

test_case "1.2.0 >= 2.0.0 returns 1 (false)"
himalaya_says "himalaya 1.2.0"
_em_hml_version_gte "2.0.0" 2>/dev/null
assert_exit_code $? 1
test_pass

test_case "Numeric comparison: 1.10.0 >= 1.9.0 (not string compare)"
himalaya_says "himalaya 1.10.0"
_em_hml_version_gte "1.9.0" 2>/dev/null
assert_exit_code $? 0 "1.10.0 should be >= 1.9.0 (numeric, not lexicographic)"
test_pass

test_case "Equal version: 1.2.0 >= 1.2.0 returns 0 (true)"
himalaya_says "himalaya 1.2.0"
_em_hml_version_gte "1.2.0" 2>/dev/null
assert_exit_code $? 0
test_pass

# ---------------------------------------------------------------------------
# _em_require_version — user-friendly gating
# ---------------------------------------------------------------------------

test_case "_em_require_version prints error when version too low"
himalaya_says "himalaya 1.2.0"
# NOTE: 'local var=$(cmd)' always sets $? to 0 — split declaration from assignment
local output
output=$(_em_require_version "2.0.0" "watch" 2>&1)
local rc=$?
assert_exit_code $rc 69 "Should return 69 when version is too low"
assert_contains "$output" "watch" "Error should mention the feature name"
test_pass

test_case "_em_require_version succeeds when version is sufficient"
himalaya_says "himalaya 1.2.0"
_em_require_version "1.0.0" "inbox" 2>/dev/null
assert_exit_code $? 0
test_pass

# ---------------------------------------------------------------------------
# Edge cases
# ---------------------------------------------------------------------------

test_case "Handles missing himalaya gracefully"
_em_hml_version_clear_cache
local output
output=$(PATH="/nonexistent"; _em_hml_version 2>&1)
assert_exit_code $? 1
assert_empty "$output"
test_pass

test_suite_end
exit $?
