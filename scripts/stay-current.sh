#!/bin/sh
# Upgrades this repository with the tool built from it, runs every check on the new version, and opens a
# pull request with the results. Does nothing when Blood has no newer release. Needs blood, git, curl,
# python3 and gh (signed in) on PATH, and a clean checkout.
#
# Usage: scripts/stay-current.sh [--rehearse COMMIT]
#
# A rehearsal replays the upgrade of an older COMMIT, from before a move to a new Blood, in a copy. It prints
# the pull request instead of opening it, and changes nothing here.
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

commit=
case "${1:-}" in
    "") ;;
    --rehearse) commit=$(git rev-parse --verify "${2:?Name a commit from before a move to a new Blood}^{commit}") ;;
    *) echo "Usage: scripts/stay-current.sh [--rehearse COMMIT]" >&2; exit 2 ;;
esac
if [ -n "$commit" ]; then
    git clone -q . "$out/copy"
    cd "$out/copy"
    git checkout -q --detach "$commit"
    # Blood refuses a project pinned to a version older than its minimum, unless this names the version.
    BLOOD_TOOLCHAIN=$(sed -n 's/^ *toolchain: "\([0-9.]*\)".*/\1/p' package.blood)
    export BLOOD_TOOLCHAIN
    blood toolchain install "$BLOOD_TOOLCHAIN"
    blood pkg fetch
    (cd site && blood pkg fetch)
fi

blood build bloodbump.main -o ./bloodbump
if [ -n "$commit" ]; then unset BLOOD_TOOLCHAIN; fi
code=0
./bloodbump status --json > "$out/status.json" || code=$?
if [ "$code" -ne 1 ]; then exit "$code"; fi

latest=$(sed -n 's/.*"latest":"\([0-9.]*\)".*/\1/p' "$out/status.json")
branch="blood-$latest"
if [ -z "$commit" ] && git ls-remote --exit-code --heads origin "$branch" > /dev/null; then
    echo "$branch already exists"
    exit 0
fi

code=0
./bloodbump upgrade --to "$latest" > "$out/result.txt" || code=$?
site=0
if [ "$code" -eq 0 ]; then
    # The website is a project of its own. The first upgrade's edits aren't committed yet.
    ./bloodbump upgrade --dir site --to "$latest" --allow-dirty >> "$out/result.txt" || site=$?
fi
cat "$out/result.txt"
if [ "$code" -gt 1 ]; then exit "$code"; fi
if [ "$site" -gt 1 ]; then exit "$site"; fi

# GitHub holds back the checks of a pull request that a workflow opens, so run them here and report them.
failed=0
touch "$out/checks.md" "$out/failures.md"
check() {
    name=$1; shift
    if "$@" > "$out/check.log" 2>&1; then
        echo "- $name: passes" >> "$out/checks.md"
    else
        failed=1
        echo "- $name: **fails**" >> "$out/checks.md"
        { echo; echo "$name:"; echo; echo '```text'; tail -c 8000 "$out/check.log"; echo; echo '```'; } >> "$out/failures.md"
    fi
}
in_site() { (cd site && "$@"); }
check "Code" blood check
check "Tests" blood test
check "Lint" blood lint
check "Build" blood build bloodbump.main -o ./bloodbump
# Only a rehearsal can start from before this script was written.
if [ -f scripts/check-patterns.py ]; then check "Examples in PATTERNS.md" scripts/check-patterns.py --write; fi
check "Website packages" in_site blood pkg fetch
check "Website code" in_site blood check
check "Website tests" in_site blood test
check "Website lint" in_site blood lint
check "Website build" in_site blood build site.main -o ../build-site
check "Website pages" ./build-site

subject="chore(deps): Upgrade to Blood $latest"
title=$subject
if [ "$code" -eq 1 ] || [ "$site" -eq 1 ] || [ "$failed" -eq 1 ]; then title="$title (needs edits)"; fi

{
    echo 'Made by `bloodbump upgrade`, built from this repository.'
    echo; echo "Checks on Blood $latest:"; echo
    cat "$out/checks.md"
    head -c 30000 "$out/failures.md"
    echo; echo 'What the upgrade said:'; echo; echo '```text'; head -c 20000 "$out/result.txt"; echo '```'
} > "$out/body.md"
if [ -n "$commit" ]; then
    echo "--- Rehearsal: this pull request was not opened ---"
    echo "$title"; echo; cat "$out/body.md"; echo; git diff --stat
    exit "$failed"
fi
git checkout -q -b "$branch"
# A failed baseline changes nothing, and still deserves a pull request that says so.
git commit -q --allow-empty -a -m "$subject"
git push -q origin "$branch"
gh pr create --head "$branch" --title "$title" --body-file "$out/body.md"
