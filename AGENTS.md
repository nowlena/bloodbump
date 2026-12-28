# Working on this repository

This is a Blood package. To *use* the tool on another project, read "Instructions for agents" in
`README.md` instead.

Blood is newer than most models' training data, so look things up rather than guess:

- `blood guide` for syntax, `blood guide std` for the standard library, `blood guide list` for all topics.
- `blood show NAME` for a definition's source, `blood map --sig 'std.sys.*'` for signatures.

In a new checkout, run `blood pkg fetch` once to download packages.

After every edit, run all of these. They must pass with no lint findings:

```sh
blood check && blood test && blood lint && blood build bloodbump.main -o ./bloodbump
```

## Where things are

| File | Purpose |
|---|---|
| `main.blood` | Command line |
| `upgrade.blood` | `status` and `upgrade`: steps, JSON output, advice |
| `repair.blood` | Guesses `.clone()` edits for the compiler to accept or refuse |
| `fault.blood` | Reads the compiler's diagnostics |
| `lab.blood`, `project.blood` | `compare`: sandboxed checks of many projects |
| `verdict.blood`, `history.blood` | `compare`: judging and saving outcomes |
| `*_tests.blood` | Tests, beside the file they cover |
| `scripts/install.sh` | What people run to install the program |
| `scripts/package.sh` | Builds the program for one system; the release job runs it |
| `scripts/smoke.sh` | Upgrades a small broken project from start to finish |
| `scripts/stay-current.sh` | Upgrades this repository with its own tool |

## Rules

- The JSON fields, status names and exit codes are what agents rely on. Change them only with the README.
- Every stop must say what to do next and whether files changed.
- Advice must come from a fix that was tried and passed. Say less rather than guess.
- Never run code from a compared project. Only `blood check`, inside the sandbox.
- Keep out personal data, local paths, tokens, and the names of projects a report covers.
- The version is in both `package.blood` and `main.blood`. Change them together.
- Don't change the Blood version by hand. Run `./bloodbump upgrade`, so we use our own tool.
