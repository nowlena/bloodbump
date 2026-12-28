#!/bin/sh
# Upgrades this repository with the tool built from it, and opens a pull request when Blood has a
# newer release. Needs blood, git, curl and gh (signed in) on PATH, and a clean checkout.
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

blood build bloodbump.main -o ./bloodbump
code=0
./bloodbump status --json > "$out/status.json" || code=$?
if [ "$code" -ne 1 ]; then exit "$code"; fi

latest=$(sed -n 's/.*"latest":"\([0-9.]*\)".*/\1/p' "$out/status.json")
branch="blood-$latest"
if git ls-remote --exit-code --heads origin "$branch" > /dev/null; then
    echo "$branch already exists"
    exit 0
fi

code=0
./bloodbump upgrade --to "$latest" > "$out/result.txt" || code=$?
cat "$out/result.txt"
if [ "$code" -gt 1 ]; then exit "$code"; fi
subject="chore(deps): Upgrade to Blood $latest"
title=$subject
if [ "$code" -eq 1 ]; then title="$title (needs edits)"; fi

{ echo 'Made by `bloodbump upgrade`, built from this repository.'; echo; echo '```text'; head -c 50000 "$out/result.txt"; echo '```'; } > "$out/body.md"
git checkout -q -b "$branch"
# A failed baseline changes nothing, and still deserves a pull request that says so.
git commit -q --allow-empty -a -m "$subject"
git push -q origin "$branch"
gh pr create --head "$branch" --title "$title" --body-file "$out/body.md"
