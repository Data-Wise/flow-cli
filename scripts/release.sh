#!/bin/bash
# release.sh - Automate version bumping and release
# Usage: ./scripts/release.sh [--check] <version>
# Example: ./scripts/release.sh 3.6.3
#
# Guards run before any file is edited. They refuse when the README and
# docs/index.md "What's New" blocks do not name the new version.
#   --check                       run the guards only, edit nothing
#   FLOW_RELEASE_SKIP_GUARDS=1    skip the guards on purpose

set -e

_usage() {
    echo "Usage: ./scripts/release.sh [--check] <version>"
    echo "Example: ./scripts/release.sh 3.6.3"
}

# Parse arguments: --check may appear in any position; unknown flags are errors
VERSION=""
CHECK_ONLY=0
for _arg in "$@"; do
    case "$_arg" in
        --check) CHECK_ONLY=1 ;;
        -*) echo "Error: unknown option '$_arg'"; _usage; exit 2 ;;
        *)
            if [[ -n "$VERSION" ]]; then
                echo "Error: unexpected extra argument '$_arg'"; _usage; exit 2
            fi
            VERSION="$_arg"
            ;;
    esac
done

if [[ -z "$VERSION" ]]; then
    _usage
    exit 1
fi

# Validate version format
if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Error: Version must be in format X.Y.Z (e.g., 3.6.3)"
    exit 1
fi

# Work from the repo root (FLOW_RELEASE_ROOT overrides it, for tests)
cd "${FLOW_RELEASE_ROOT:-$(git rev-parse --show-toplevel)}" || exit 1

# Guards: the "What's New" blocks must already name this version
if [[ "$FLOW_RELEASE_SKIP_GUARDS" != "1" ]]; then
    _ver_re="${VERSION//./\\.}"
    _stale=()
    # Only the "## What's New" section of the README counts, not other headings
    _readme_new=$(awk '/^## What'"'"'s New/{f=1;next} /^## /{f=0} f' README.md 2>/dev/null)
    grep -qE "^### v${_ver_re}([^0-9.]|$)" <<<"$_readme_new" \
        || _stale+=("README.md: no \"### v$VERSION\" heading under What's New")
    grep -qE "What's New in v${_ver_re}([^0-9.]|$)" docs/index.md 2>/dev/null \
        || _stale+=("docs/index.md: no \"What's New in v$VERSION\" admonition")
    if (( ${#_stale[@]} )); then
        echo "Error: What's New is stale for v$VERSION:"
        printf '  - %s\n' "${_stale[@]}"
        echo "Update both blocks, then re-run (or set FLOW_RELEASE_SKIP_GUARDS=1 to override)."
        exit 1
    fi
    echo "Guards passed: What's New names v$VERSION"
fi

# Warn (do not block) about files this script will not stage for you
_other=$(git status --porcelain 2>/dev/null | head -5)
if [[ -n "$_other" ]]; then
    echo "Note: working tree has uncommitted changes (stage by explicit path, not 'git add -A'):"
    echo "$_other" | sed 's/^/  /'
fi

if [[ "$CHECK_ONLY" == "1" ]]; then
    exit 0
fi

echo "🚀 Releasing v$VERSION"
echo ""

# 1. Update package.json
echo "📦 Updating package.json..."
sed -i '' "s/\"version\": \"[^\"]*\"/\"version\": \"$VERSION\"/" package.json

# 2. Update README badge
echo "🏷️  Updating README badge..."
sed -i '' "s/version-[0-9]*\.[0-9]*\.[0-9]*/version-$VERSION/" README.md
sed -i '' "s/releases\/tag\/v[0-9]*\.[0-9]*\.[0-9]*/releases\/tag\/v$VERSION/" README.md

# 3. Update CLAUDE.md
echo "📝 Updating CLAUDE.md..."
sed -i '' "s/v[0-9]*\.[0-9]*\.[0-9]*/v$VERSION/g" CLAUDE.md

# 4. Update flow.plugin.zsh
echo "🔌 Updating flow.plugin.zsh..."
sed -i '' "s/FLOW_VERSION=\"[^\"]*\"/FLOW_VERSION=\"$VERSION\"/" flow.plugin.zsh

# 4b. Update man-page .TH version lines (anti-drift backstop for the CI guard)
echo "📚 Updating man pages (man/man1/*.1)..."
for _man in man/man1/*.1; do
    [[ -f "$_man" ]] || continue
    # Only rewrite flow-cli pages; leave vendored pages (e.g. scribe.1) alone.
    sed -i '' "s/\"flow-cli [0-9]*\.[0-9]*\.[0-9]*\"/\"flow-cli $VERSION\"/" "$_man"
done

# 5. Update CC-DISPATCHER-REFERENCE.md (archived)
echo "📖 Updating CC-DISPATCHER-REFERENCE.md..."
if [[ -f "docs/reference/.archive/CC-DISPATCHER-REFERENCE.md" ]]; then
    sed -i '' "s/Version: v[0-9]*\.[0-9]*\.[0-9]*/Version: v$VERSION/" docs/reference/.archive/CC-DISPATCHER-REFERENCE.md
fi

# Show changes
echo ""
echo "📋 Changes made:"
git diff --stat

echo ""
echo "✅ Version files updated to v$VERSION"
echo ""
echo "Next steps:"
echo "  1. Review changes: git diff"
echo "  2. Stage by explicit path (never 'git add -A'), then commit:"
echo "       git add package.json README.md CLAUDE.md flow.plugin.zsh man/man1 docs/reference/.archive/CC-DISPATCHER-REFERENCE.md"
echo "     plus the files you edited by hand (CHANGELOG.md, docs/CHANGELOG.md, docs/index.md)"
echo "       git commit -m 'chore: bump version to $VERSION'"
echo "  3. Push dev and open the release PR (main is PR-only):"
echo "       git push origin dev"
echo "       gh pr create --base main --head dev --title 'Release v$VERSION'"
echo "  4. After the PR is merged and CI on main is green, tag the merge commit:"
echo "       git fetch origin main"
echo "       git tag -a v$VERSION origin/main -m 'v$VERSION'"
echo "       git push origin v$VERSION"
