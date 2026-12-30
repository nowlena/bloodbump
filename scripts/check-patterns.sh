#!/bin/sh
# Checks that every example in PATTERNS.md does what it says, and that Bloodbump writes the same fixes.
# Usage: scripts/check-patterns.sh [--write] [--width TRIES_AT_ONCE]
#
# Builds the checker, `bloodbump.patterns.main` in scripts/patterns, as ./check-patterns, then runs it from the
# top folder. Build ./bloodbump first. It needs Blood, Git, and Clang 16 or newer. `--write` updates the line of
# PATTERNS.md that names the Blood version the examples were checked on, once all of them pass. `--width` says how many
# tries run at once, 4 unless it is given.
set -eu
cd "$(dirname "$0")/.."
blood build bloodbump.patterns.main -o ./check-patterns > /dev/null
exec ./check-patterns "$@"
