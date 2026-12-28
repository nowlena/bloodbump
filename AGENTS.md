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

## Rules

- The JSON fields, status names and exit codes are what agents rely on. Change them only with the README.
- Every stop must say what to do next and whether files changed.
- Advice must come from a fix that was tried and passed. Say less rather than guess.
- Never run code from a compared project. Only `blood check`, inside the sandbox.
- Keep out personal data, local paths, tokens, and the names of projects a report covers.
- Don't change the Blood version by hand. Run `./bloodbump upgrade`, so we use our own tool.
