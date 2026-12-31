#!/bin/sh
# Adds today's download counts to downloads.csv on the branch `stats`, one line per release. GitHub keeps
# only a running total for each file, so the history has to be saved. A second run on the same day replaces
# that day's lines. Changes nothing in the checkout. Needs git and gh (signed in) on PATH.
#
# `installs` counts SHA256SUMS.txt, which the install script downloads once each time. `files` counts
# every file of the release. Both are totals since the release.
#
# Usage: scripts/save-downloads.sh [--dry-run]
#
# --dry-run prints the file instead of saving it.
set -eu
cd "$(dirname "$0")/.."

dry=
case "${1:-}" in
    "") ;;
    --dry-run) dry=1 ;;
    *) echo "Usage: scripts/save-downloads.sh [--dry-run]" >&2; exit 2 ;;
esac
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
today=$(date -u +%Y-%m-%d)

gh api --paginate 'repos/{owner}/{repo}/releases?per_page=100' --jq '.[] | select(.draft | not)
    | [.tag_name, ([.assets[] | select(.name == "SHA256SUMS.txt") | .download_count] | add // 0),
       ([.assets[].download_count] | add // 0)] | @csv' > "$out/quoted"
tr -d '"' < "$out/quoted" > "$out/counts"
if [ ! -s "$out/counts" ]; then
    echo "GitHub listed no releases, so nothing was saved. Run this again later." >&2
    exit 1
fi

# Only a missing branch may start a new file. Any other failure stops here, so the history is never replaced.
git ls-remote origin refs/heads/stats > "$out/branch"
parent=$(cut -f1 "$out/branch")
echo "date,release,installs,files" > "$out/downloads.csv"
if [ -n "$parent" ]; then
    git fetch -q --depth=1 origin "$parent"
    git show "$parent:downloads.csv" > "$out/saved"
    awk -F, -v today="$today" 'NR > 1 && $1 != today' "$out/saved" >> "$out/downloads.csv"
fi
sed "s/^/$today,/" "$out/counts" >> "$out/downloads.csv"

if [ -n "$dry" ]; then cat "$out/downloads.csv"; exit 0; fi
if [ -n "$parent" ] && cmp -s "$out/saved" "$out/downloads.csv"; then
    echo "The counts for $today are already saved."
    exit 0
fi
blob=$(git hash-object -w "$out/downloads.csv")
tree=$(printf '100644 blob %s\tdownloads.csv\n' "$blob" | git mktree)
commit=$(git commit-tree "$tree" ${parent:+-p "$parent"} -m "chore(release): Save the download counts of $today")
git push -q origin "$commit:refs/heads/stats"
echo "Saved the counts for $today."
