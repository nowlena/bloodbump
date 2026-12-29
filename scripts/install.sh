#!/bin/sh
# Installs the newest bloodbump program, after checking it against its published SHA-256.
#
#   BLOODBUMP_DIR  where to put it (default: ~/.local/bin)
#   BLOODBUMP_URL  where to download it from
set -eu

fail() { echo "bloodbump install: $*" >&2; exit 1; }

# Everything runs from main, so a download that was cut short does nothing.
main() {
    url=${BLOODBUMP_URL:-https://bloodbump.com/download}
    dir=${BLOODBUMP_DIR:-$HOME/.local/bin}

    case "$(uname -s)-$(uname -m)" in
        Linux-x86_64) name=bloodbump-linux-x86_64 ;;
        Linux-aarch64 | Linux-arm64) name=bloodbump-linux-arm64 ;;
        Darwin-arm64) name=bloodbump-macos-arm64 ;;
        *) fail "there is no program for $(uname -s) $(uname -m). Build it from source instead." ;;
    esac

    temp=$(mktemp -d)
    trap 'rm -rf "$temp"' EXIT
    get "$url/$name.tar.gz" "$temp/$name.tar.gz"
    get "$url/SHA256SUMS.txt" "$temp/SHA256SUMS.txt"

    wanted=$(awk -v file="$name.tar.gz" '$2 == file { print $1 }' "$temp/SHA256SUMS.txt")
    [ "${#wanted}" -eq 64 ] || fail "SHA256SUMS.txt has no single checksum for $name.tar.gz"
    if command -v sha256sum > /dev/null; then actual=$(sha256sum "$temp/$name.tar.gz"); else actual=$(shasum -a 256 "$temp/$name.tar.gz"); fi
    [ "${actual%% *}" = "$wanted" ] || fail "the checksum of $name.tar.gz is wrong, so nothing was installed"

    tar -xzf "$temp/$name.tar.gz" -C "$temp" bloodbump
    version=$("$temp/bloodbump" --version) || fail "the program does not run on this machine. Build it from source instead."
    mkdir -p "$dir"
    # Copy beside the old program first, so replacing it is a single step.
    cp "$temp/bloodbump" "$dir/.bloodbump.new"
    chmod 755 "$dir/.bloodbump.new"
    mv -f "$dir/.bloodbump.new" "$dir/bloodbump"

    echo "Installed $version to $dir/bloodbump"
    case ":$PATH:" in
        *":$dir:"*) ;;
        *) echo "Add it to your PATH: export PATH=\"$dir:\$PATH\"" ;;
    esac
    echo "Then run this in a Blood project's top folder: bloodbump upgrade"
}

get() {
    case "$1" in
        https://*) curl -fsSL --proto =https --max-time 300 -o "$2" "$1" || fail "could not download $1" ;;
        file://*) cp "${1#file://}" "$2" || fail "could not read $1" ;;
        *) fail "BLOODBUMP_URL must start with https://" ;;
    esac
}

main
