#!/usr/bin/env python3
"""Checks that every example in PATTERNS.md does what it says, on the Blood versions it names.

The line that opens an example says how it goes on each version:

    ```blood 0.0.25=pass 0.0.26=view_escapes before=loop

`pass` means that it compiles and its tests pass. `test-fails` means that it compiles and a test fails.
`package-gone` means that Blood no longer has a package it lists.
`manifest-refused` means that Blood can't read its package.blood.
`needs-approval` means that a package needs a permission that the project has not given it. `approve=PERMISSION` is what
Bloodbump is given to fix it, after a run without it has stopped and changed nothing.
Anything else is the compiler's code for the refusal. With `before=NAME`, Bloodbump must turn the example
into the one marked `after=NAME`. A line such as `// file: lib/package.blood` starts another file.

A later Blood can need less. `after=NAME-VERSION` marks what Bloodbump writes when it moves the example to that version or
a newer one. Each `before` is moved to the newest version it names, and to the pinned one.

Every example also runs on the Blood version that package.blood pins, where it must go as it did on the
newest version it names. So moving this repository to a new Blood shows which examples that Blood changes:
correct the entry, and add the new version to the line that opens the example.

The line near the top of PATTERNS.md that says which Blood the examples were checked on must name that version.
With `--write`, it is updated once every example goes as described.

Bloodbump's advice names entries of PATTERNS.md, as in `see(["Read a private field"])`. Each must be a heading there.

Run it from the top folder, after building ./bloodbump. It needs Blood, Git, and Clang 16 or newer.
"""
import json, os, pathlib, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parent.parent
TOOL = str(ROOT / "bloodbump")
VERSION = re.compile(r"^\d+\.\d+\.\d+$")
CHECKED = re.compile(r"^\*\*Every example was checked on Blood (\d+\.\d+\.\d+)\.\*\*$", re.M)


def order(version):
    return [int(n) for n in version.split(".")]


def run(folder, version, *command):
    env = dict(os.environ, BLOOD_TOOLCHAIN=version, BLOOD_JOBS="2")
    return subprocess.run(command, cwd=folder, env=env, capture_output=True, text=True, timeout=300)


def examples(text):
    for m in re.finditer(r"^```blood ([^\n]+)\n(.*?)^```$", text, re.S | re.M):
        words = dict(w.split("=", 1) for w in m[1].split())
        yield text[: m.start()].count("\n") + 1, words, m[2]


def files(code):
    parts = re.split(r"^// file: (\S+)\n", code, flags=re.M)
    if len(parts) > 1:
        assert not parts[0].strip(), "code before the first `// file:`"
        return {parts[i]: parts[i + 1].strip("\n") + "\n" for i in range(1, len(parts), 2)}
    name = re.search(r"^namespace (\S+)", code, re.M)[1]
    deps = "".join(f"    {d}\n" for d in re.findall(r"^// package.blood: (.+)$", code, re.M))
    return {"package.blood": f'Package {{\n    name: "{name}"\n    version: "0.1.0"\n{deps}}}\n', "example.blood": code}


def write(folder, code):
    for name, text in files(code).items():
        path = pathlib.Path(folder, name)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)


def outcome(code, version):
    with tempfile.TemporaryDirectory() as folder:
        write(folder, code)
        if "source: .Blood" in code:
            locked = run(folder, version, "blood", "pkg", "lock")
            if locked.returncode:
                said = locked.stdout + locked.stderr
                if "official package" in said and "not found" in said: return "package-gone"
                if "authority approval required" in said: return "needs-approval"
                return "manifest-refused" if re.search(r"package\.blood: \d+:\d+: ", said) else "lock failed: " + said[-400:]
        answer = json.loads(run(folder, version, "blood", "check", "--json", "--all-errors").stdout)
        if not answer["ok"]:
            codes = re.findall(r"^\[\w+\] rejected (\w+):", "\n".join(answer["diagnostics"]), re.M)
            # The compiler prints no code for this one, so it has the name that Bloodbump gives it.
            if any("] unsupported ownership: " in d for d in answer["diagnostics"]): codes.append("unsupported_ownership")
            return ",".join(sorted(set(codes))) or str(answer)
        if not re.search(r'^test "', code, re.M):
            return "pass"
        return "pass" if run(folder, version, "blood", "test").returncode == 0 else "test-fails"


def upgraded(code, old, new, approve):
    with tempfile.TemporaryDirectory() as folder:
        write(folder, code)
        git = ["git", "-c", "user.name=check", "-c", "user.email=check@example.invalid"]
        pathlib.Path(folder, ".gitignore").write_text(".blood/\n")
        if "source: .Blood" in code:
            run(folder, old, "blood", "pkg", "lock").check_returncode()
        for args in (["init", "-q", "."], ["add", "-A"], ["commit", "-q", "-m", "Start"]):
            subprocess.run(git + args, cwd=folder, check=True, capture_output=True)
        command = [TOOL, "upgrade", "--from", old, "--to", new, "--no-test", "--json"]
        if approve:
            status = json.loads(run(folder, new, *command).stdout)["status"]
            changed = run(folder, new, "git", "status", "--porcelain").stdout
            if status != "needs_approval" or changed: return f"{status} without approval", changed
            command += ["--approve", approve]
        out = run(folder, new, *command).stdout
        added = run(folder, new, "git", "ls-files", "--others", "--exclude-standard", "--", "*.blood").stdout
        return json.loads(out)["status"], {n: pathlib.Path(folder, n).read_text() for n in [*files(code), *added.split()]}


def expected(after, name, version):
    """The example that `before=name` must turn into on `version`."""
    later = [k for k in after if re.fullmatch(re.escape(name) + r"-[\d.]+", k) and order(k[len(name) + 1 :]) <= order(version)]
    return files(after[max(later, key=lambda k: order(k[len(name) + 1 :]))] if later else after[name])


def main():
    page = ROOT / "PATTERNS.md"
    text = page.read_text()
    found = list(examples(text))
    after = {w["after"]: code for _, w, code in found if "after" in w}
    pinned = re.search(r'^    toolchain: "([\d.]+)"', (ROOT / "package.blood").read_text(), re.M)[1]
    for line, words, _ in found:
        named = [v for v in words if VERSION.match(v)]
        assert named, f"line {line} names no version"
        newest = max(named, key=order)
        words["newest"] = newest
        if order(newest) < order(pinned): words[pinned] = words[newest]
    for version in {v for _, w, _ in found for v in w if VERSION.match(v)}:
        if not pathlib.Path.home().joinpath(".blood/toolchains", f"v{version}").exists():
            subprocess.run(["blood", "toolchain", "install", version], check=True)
    jobs, wrong = [], []
    headings = re.findall(r"^## (.+)$", text, re.M)
    advised = [e for call in re.findall(r"see\(\[(.+?)\]\)", (ROOT / "upgrade.blood").read_text()) for e in re.findall(r'"([^"]+)"', call)]
    assert advised, "found no advice that names an entry"
    unknown = [e for e in advised if e not in headings]
    if unknown: sys.exit(f"upgrade.blood names entries that PATTERNS.md doesn't have: {', '.join(unknown)}")
    with ThreadPoolExecutor(4) as pool:
        for line, words, code in found:
            versions = sorted((v for v in words if VERSION.match(v)), key=order)
            for v in versions:
                jobs.append((line, f"on {v}", words[v], pool.submit(outcome, code, v)))
            if "before" in words:
                for to in sorted({words["newest"], versions[-1]}, key=order):
                    want = ("passes", expected(after, words["before"], to))
                    jobs.append((line, f"upgraded by Bloodbump to {to}", want, pool.submit(upgraded, code, versions[0], to, words.get("approve"))))
    for line, what, want, job in jobs:
        got = job.result()
        if got != want:
            wrong.append(f"PATTERNS.md:{line} {what}\n  wanted {want}\n  got    {got}")
    if CHECKED.findall(text) != [pinned]:
        if wrong or "--write" not in sys.argv[1:]:
            wrong.append(f"PATTERNS.md must say once that every example was checked on Blood {pinned}. When all of them pass, run this with --write")
        else:
            text, changed = CHECKED.subn(f"**Every example was checked on Blood {pinned}.**", text)
            assert changed == 1, "PATTERNS.md needs exactly one line that says which Blood the examples were checked on"
            page.write_text(text)
    print("\n".join(wrong) or f"{len(found)} examples checked in {len(jobs)} ways, up to Blood {pinned}, all as described")
    sys.exit(bool(wrong) or not found)


main()
