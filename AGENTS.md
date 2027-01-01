# Working on this repository

This is a Blood package. To *use* the tool on another project, read "Instructions for agents" in
`README.md` instead.

Blood is newer than most models' training data, so look things up rather than guess:

- `blood guide` for syntax, `blood guide std` for the standard library, `blood guide list` for all topics.
- `blood show NAME` for a definition's source, `blood map --sig 'std.sys.*'` for signatures.

In a new checkout, run `blood pkg fetch` once to download packages.

After every edit, run all of these. They must pass with no lint findings:

```sh
blood check && blood test && blood lint && blood build bloodbump.main -o ./bloodbump && scripts/check-patterns.sh
```

The website is a package of its own. After editing `site/`, run this and look at `site/dist`:

```sh
(cd site && blood check && blood test && blood lint && blood build site.main -o ../build-site) && ./build-site
```

## Where things are

| File | Purpose |
|---|---|
| `main.blood` | Command line |
| `upgrade.blood` | `status` and `upgrade`: steps, JSON output, advice |
| `declare.blood` | Lists packages in `package.blood` that the code uses, and says where granted ones come from. Never approves a new permission |
| `approve.blood` | Permissions that packages need on the new version. Finds the lines that give them, and leaves them only when `--approve` names them |
| `bounds.blood` | Adds the bound `std.Storable` to generic code, and to its callers |
| `writers.blood` | Finds the function that stores a generic value, when a refused line only calls it |
| `supply.blood` | Hands a service that a library now needs, such as `tls.Tls`, up through `needs`, and provides it in tests. Never chooses the TLS or cryptography of a `main` |
| `replaced.blood` | Types and methods that a release replaced with ones that do the same, compared by hand |
| `walked.blood` | Paths and depth limits of the package `walk`, which changed type in 0.0.26 |
| `sealed.blood` | Reads another package's private field through its function |
| `visible.blood` | Takes `pub` off an `impl` and its functions, which 0.0.29 refuses, before the move |
| `root.blood` | Names a refused program in a `package.blood` at the top, so its package can be a program again |
| `newer.blood` | The notice that a newer Bloodbump is out |
| `repair.blood` | Guesses `.clone()` edits for the compiler to accept or refuse |
| `rename.blood` | Applies Blood's own list of renames, and replaces removed syntax |
| `meaning.blood` | Changes that compile and work differently: the `warnings`, and constants in patterns |
| `shortcuts.blood` | Finds shortcuts that a text field takes since 0.0.23, for the `warnings` |
| `code.blood` | Reads Blood code without its comments and texts. Every search in code goes through it |
| `safety.blood` | The project's own files, undoing an edit that a stopped run was trying, and the note that lets later runs go on with a move |
| `pins.blood` | Finds the version a project uses, where it is named, and copies of Blood's packages |
| `fault.blood` | Reads the compiler's diagnostics |
| `lab.blood`, `project.blood` | `compare`: sandboxed checks of many projects |
| `seatbelt.blood` | The sandbox of `compare` on a Mac, and its limits on time and memory |
| `verdict.blood`, `history.blood` | `compare`: judging and saving outcomes |
| `*_tests.blood` | Tests, beside the file they cover |
| `PATTERNS.md` | The best fix for each kind of problem. Also served as `/patterns.md` |
| `scripts/check-patterns.sh` | Runs every example in `PATTERNS.md`, also on the Blood version pinned here, and checks that the tool writes the same fixes. `--write` updates the line that names that version, and `--width` sets how many tries run at once (4) |
| `scripts/patterns/` | `bloodbump.patterns`: the program that `check-patterns.sh` builds and runs |
| `site/release.blood` | What each release broke, as shown on the site. Keep it the same as `reports/` |
| `site/upgraded.blood` | Example upgrades of named projects. Every figure and line of code comes from a real run |
| `site/pages.blood`, `site/home.blood`, `site/layout.blood` | The pages of bloodbump.com, and `/llms.txt` |
| `site/www/` | Forwards www.bloodbump.com to bloodbump.com |
| `site/vendor/` | blood-web's copy script, from the commit in `site/package.blood`. Change both together |
| `.github/ISSUE_TEMPLATE/problem.yml` | The form for reporting a problem. Its headings are also in `README.md` and `report_steps` in `site/pages.blood` |
| `scripts/install.sh` | What people run to install the program |
| `scripts/package.sh` | Builds the program for one system; the release job runs it |
| `scripts/smoke.sh` | Upgrades a small broken project from start to finish |
| `scripts/deploy-site.sh` | Builds the website and puts it on bloodbump.com, with Wrangler. Deploy only when asked to. `--dry-run` uploads nothing |
| `scripts/stay-current.sh` | Upgrades this repository with its own tool, runs every check and opens a pull request. `--rehearse COMMIT` replays an older move |
| `scripts/save-downloads.sh` | Adds the day's download counts to `downloads.csv` on the branch `stats`, once a day on GitHub. `--dry-run` saves nothing |

## Commits

Write `type(scope): Summary`, as in `fix(repair): Keep the comment after a cloned value`. A changelog can
be made from these, so say what changed for the person running the tool. Mark a change that breaks how
people use it with `!`, as in `feat(cli)!: Rename a status`.

- Types: `feat`, `fix`, `perf`, `refactor`, `docs`, `test`, `ci`, `chore`.
- Scopes: `cli`, `upgrade`, `repair`, `compare`, `install`, `release`, `site`, `docs`, `deps`, `ci`.

`commitlint.config.js` holds the rules. Run `pnpm install` once in a new checkout to check each commit as you
make it. GitHub checks them too, and pull request titles.

## Rules

- The JSON fields, status names and exit codes are what agents rely on. Change them only with the README and `site/pages.blood`.
- Every stop must say what to do next and whether files changed.
- Advice must come from a fix that was tried and passed. Say less rather than guess.
- A new repair or piece of advice gets an example in `PATTERNS.md`. If the script can't prove it, leave it out.
- Don't rename a heading in `PATTERNS.md`. Released programs name them in their advice, and people look them up on the site.
- Try the fix that copies nothing before the one that copies.
- A change that compiles goes in `known_changes` only after running the same code on both versions shows it.
- Write an edit that the compiler has not judged with `try_text` or `try_texts`, and call `settle` after, so a run that is killed leaves nothing behind.
- Never run code from a compared project. Only `blood check`, inside the sandbox.
- Keep out personal data, local paths, tokens, and the names of projects a report covers. Only
  the projects in `site/upgraded.blood` are named.
- The version is in both `package.blood` and `main.blood`. Change them together.
- Don't change the Blood version by hand. Run `./bloodbump upgrade`, so we use our own tool.
