#!/bin/sh
# Builds dist/bloodbump-SYSTEM.tar.gz with the Blood version this repository pins, installing it first.
# Usage: scripts/package.sh linux-x86_64|linux-arm64|macos-arm64
set -eu
cd "$(dirname "$0")/.."
system=$1
blood_version=$(sed -n 's/^ *toolchain: "\([0-9.]*\)".*/\1/p' package.blood)
version=$(sed -n 's/^ *version: "\([0-9.]*\)".*/\1/p' package.blood)

temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
if ! command -v blood > /dev/null; then
    curl -fsSL --proto =https -o "$temp/install.sh" "https://raw.githubusercontent.com/anomalyco/blood/v$blood_version/tools/install/install.sh"
    sh "$temp/install.sh" --version "$blood_version"
    PATH="$HOME/.blood/bin:$PATH"
fi
blood pkg fetch
blood build bloodbump.main -o "$temp/bloodbump"

[ "$("$temp/bloodbump" --version)" = "$version" ] || { echo "main.blood and package.blood disagree about the version" >&2; exit 1; }
if strings "$temp/bloodbump" | grep -F -e "$HOME/" -e "$PWD/"; then echo "the program contains paths from this machine" >&2; exit 1; fi
case "$system" in
    linux-*)
        newest=$(objdump -T "$temp/bloodbump" | grep -oE 'GLIBC_[0-9.]+' | sed 's/GLIBC_//' | sort -Vu | tail -1)
        echo "needs glibc $newest"
        [ "$(printf '%s\n' "$newest" 2.28 | sort -V | tail -1)" = 2.28 ] || { echo "that is newer than 2.28" >&2; exit 1; }
        ;;
esac

mkdir -p dist
cp LICENSE README.md "$temp/"
tar -czf "dist/bloodbump-$system.tar.gz" -C "$temp" bloodbump LICENSE README.md
echo "built dist/bloodbump-$system.tar.gz"
