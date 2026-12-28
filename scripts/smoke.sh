#!/bin/sh
# Upgrades a small project that Blood 0.0.24 breaks, using the bloodbump on PATH.
# Needs blood, git and Clang.
set -eu
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
cd "$dir"

cat > package.blood <<'BLOOD'
Package {
    name: "smoke"
    version: "0.1.0"
    toolchain: "0.0.23"
}
BLOOD
cat > screens.blood <<'BLOOD'
namespace smoke

pub struct Screen { pub name: str, pub scale: u64 }

pub fn doubled(all: Vec<Screen>) -> Option<Screen> {
    for s in all { return .Some(Screen { scale: s.scale * 2, ..s }) }
    .None
}

test "doubling keeps the name" {
    let all: Vec<Screen> = [Screen { name: "left", scale: 1 }]
    let .Some(s) = doubled(all) else { assert false; return }
    assert s.name == "left"
    assert s.scale == 2
}
BLOOD
echo ".blood/" > .gitignore
echo 'BLOOD_VERSION: "0.0.23"' > ci.yml
git init -q .
git add -A
git -c user.name=smoke -c user.email=smoke@example.invalid commit -q -m "Start"

code=0
bloodbump upgrade --to 0.0.25 --json > result.json || code=$?
cat result.json
[ "$code" -eq 0 ]
grep -q '"status":"passes"' result.json
grep -q '"tests_before":"passed"' result.json
grep -q '"kind":"clone"' result.json
grep -q '"tests":"passed"' result.json
grep -q '\.\.s\.clone()' screens.blood
grep -q 'toolchain: "0.0.25"' package.blood
grep -q '"file":"ci.yml"' result.json

# With nothing named, it finds the project and the newest version by itself. This project has no tests.
sed -i.bak '/^test /,$d' screens.blood
rm screens.blood.bak
git add -A
git -c user.name=smoke -c user.email=smoke@example.invalid commit -q -m "Upgrade"
bloodbump upgrade > again.txt
cat again.txt
grep -q 'It compiles. It has no tests to run.' again.txt
bloodbump | grep -q '^Usage: bloodbump'
echo "smoke test passed"
