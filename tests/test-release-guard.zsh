#!/usr/bin/env zsh
# test-release-guard.zsh - scripts/release.sh refuses to run when the
# "What's New" blocks in README.md and docs/index.md do not name the version.
#
# Problem this guards: release.sh only rewrote version strings, so both
# "What's New" blocks stayed one release behind (v7.17.2 while v7.17.3 shipped).
#
# Every case runs `release.sh <version> --check` (guards only, no edits, so it
# is portable to Linux where the script's `sed -i ''` is not) against a throwaway
# git repo selected with FLOW_RELEASE_ROOT.
#
# Standalone harness, like test-manpage-version-sync.zsh: run_check is
# intentionally distinct from pass/fail/log_test/run_test.
#
# Usage: zsh tests/test-release-guard.zsh

SCRIPT_DIR="${0:A:h}"
PROJECT_ROOT="${SCRIPT_DIR:h}"
RELEASE="$PROJECT_ROOT/scripts/release.sh"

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

FIX=$(mktemp -d)
trap 'rm -rf "$FIX"' EXIT
mkdir -p "$FIX/docs"
git -C "$FIX" init -q
cat > "$FIX/README.md" <<'EOT'
## What's New

### v1.2.3: Something

- item
EOT
cat > "$FIX/docs/index.md" <<'EOT'
!!! success "🎉 What's New in v1.2.3"
    item
EOT
# Files release.sh edits on a real run; --check must leave all of them alone
echo '{"version": "1.2.2"}' > "$FIX/package.json"
echo 'flow-cli v1.2.2' > "$FIX/CLAUDE.md"
echo 'FLOW_VERSION="1.2.2"' > "$FIX/flow.plugin.zsh"
mkdir -p "$FIX/orig"
for f in README.md docs/index.md package.json CLAUDE.md flow.plugin.zsh; do
    mkdir -p "$FIX/orig/${f:h}"; cp "$FIX/$f" "$FIX/orig/$f"
done

check() { FLOW_RELEASE_ROOT="$FIX" bash "$RELEASE" "$@" 2>&1; }

t_current_passes() {
    local out; out=$(check 1.2.3 --check) || { echo "$out"; return 1 }
    [[ "$out" == *"Guards passed"* ]] || { echo "$out"; return 1 }
}
t_stale_refused() {
    local out; out=$(check 1.2.4 --check); local rc=$?
    (( rc == 1 )) || { echo "expected rc=1, got $rc"; return 1 }
    [[ "$out" == *"README.md"* && "$out" == *"docs/index.md"* ]] || { echo "$out"; return 1 }
}
t_one_stale_named() {
    local saved; saved=$(<"$FIX/docs/index.md")
    echo '!!! success "What'"'"'s New in v1.2.2"' > "$FIX/docs/index.md"
    local out; out=$(check 1.2.3 --check); local rc=$?
    echo "$saved" > "$FIX/docs/index.md"
    (( rc == 1 )) || { echo "expected rc=1, got $rc"; return 1 }
    [[ "$out" == *"docs/index.md"* && "$out" != *"README.md:"* ]] || { echo "$out"; return 1 }
}
t_prefix_not_matched() {
    # Headings naming only v1.2.30 / v1.2.3x must not satisfy a request for 1.2.3
    local r_saved i_saved; r_saved=$(<"$FIX/README.md"); i_saved=$(<"$FIX/docs/index.md")
    printf '## What'"'"'s New\n\n### v1.2.30: x\n\n### v1.2.3x: y\n' > "$FIX/README.md"
    echo '!!! success "What'"'"'s New in v1.2.30"' > "$FIX/docs/index.md"
    local out; out=$(check 1.2.3 --check); local rc=$?
    echo "$r_saved" > "$FIX/README.md"; echo "$i_saved" > "$FIX/docs/index.md"
    (( rc == 1 )) || { echo "v1.2.30 satisfied a request for 1.2.3 (rc=$rc)"; return 1 }
}
t_readme_section_only() {
    # A matching heading outside "## What's New" must not count
    local r_saved; r_saved=$(<"$FIX/README.md")
    printf '## What'"'"'s New\n\n### v1.2.2: old\n\n## Changelog\n\n### v1.2.3: elsewhere\n' > "$FIX/README.md"
    local out; out=$(check 1.2.3 --check); local rc=$?
    echo "$r_saved" > "$FIX/README.md"
    (( rc == 1 )) || { echo "heading outside What's New satisfied the guard"; return 1 }
    [[ "$out" == *"README.md"* ]] || { echo "$out"; return 1 }
}
t_unknown_flag() {
    local out; out=$(check 1.2.3 --chek); local rc=$?
    (( rc == 2 )) || { echo "expected rc=2, got $rc: $out"; return 1 }
}
t_check_any_position() {
    local out; out=$(check --check 1.2.3) || { echo "$out"; return 1 }
    [[ "$out" == *"Guards passed"* ]] || { echo "$out"; return 1 }
}
t_skip_env() {
    local out; out=$(FLOW_RELEASE_SKIP_GUARDS=1 FLOW_RELEASE_ROOT="$FIX" bash "$RELEASE" 9.9.9 --check 2>&1) \
        || { echo "$out"; return 1 }
}
t_bad_version() {
    local out; out=$(check not-a-version --check); (( $? == 1 )) || { echo "accepted bad version"; return 1 }
}
t_no_edits() {
    # Current version passes the guards, so the run reaches the --check early exit
    local out; out=$(check 1.2.3 --check) || { echo "$out"; return 1 }
    [[ "$out" == *"Guards passed"* ]] || { echo "guards did not run: $out"; return 1 }
    local f
    for f in README.md docs/index.md package.json CLAUDE.md flow.plugin.zsh; do
        cmp -s "$FIX/$f" "$FIX/orig/$f" || { echo "$f changed"; return 1 }
    done
}

t_next_steps_pr_only() {
    # Render only the printed steps: a full run needs BSD sed, which CI lacks
    local out; out=$(VERSION=1.2.3 bash -c "$(sed -n '/^echo "Next steps:"/,$p' "$RELEASE")" 2>&1)
    [[ "$out" != *"git push origin main"* ]] || { echo "prints a direct push to main"; return 1 }
    # In order: the PR to main, then the tag, then the tag push
    [[ "$out" == *"gh pr create --base main --head dev"*"git tag -a v1.2.3 origin/main"*"git push origin v1.2.3"* ]] \
        || { echo "$out"; return 1 }
}

run_check "current What's New passes the guard"        t_current_passes
run_check "stale What's New is refused, both named"    t_stale_refused
run_check "only the stale block is named"              t_one_stale_named
run_check "v1.2.30 / v1.2.3x do not satisfy 1.2.3"     t_prefix_not_matched
run_check "heading outside What's New does not count"  t_readme_section_only
run_check "unknown flag is rejected (rc=2)"            t_unknown_flag
run_check "--check works before the version"           t_check_any_position
run_check "FLOW_RELEASE_SKIP_GUARDS=1 overrides"       t_skip_env
run_check "malformed version is rejected"              t_bad_version
run_check "--check edits nothing"                      t_no_edits
run_check "next steps go through a PR, then tag"        t_next_steps_pr_only

echo ""
echo "Passed: $CHECKS_PASSED/$CHECKS_RUN  Failed: $CHECKS_FAILED"
(( CHECKS_FAILED == 0 ))
