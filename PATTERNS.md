# Patterns for upgrading Blood code

What to write when a new Blood version refuses your code, or changes what it does. Each entry gives the
best fix first and says when to use another.

**Every example was checked on Blood 0.0.30.**

Only proven fixes are here. `scripts/check-patterns.sh` runs every example on the versions named above it,
and on the version that Bloodbump itself uses.
Where an entry says that Bloodbump does it for you, the script also checks that Bloodbump writes that same
code. The line that opens each example records the result: `pass`, `test-fails`, `package-gone` when Blood no
longer has a package it lists, `manifest-refused` when it can't read `package.blood`,
`needs-approval` when a package needs a permission that it hasn't been given, or the compiler's code.

| The compiler says | Go to |
|---|---|
| `view_escapes` in a loop | [Keep part of a list's items](#keep-part-of-a-lists-items) |
| `view_escapes` at `..value` | [Copy the rest of a struct](#copy-the-rest-of-a-struct) |
| `non_exhaustive_match` | [An enum has a new case](#an-enum-has-a-new-case) |
| `unreachable_match_arm`, `unreachable_catch_arm`, `unsupported_pattern`, or nothing | [Compare a field with a constant](#compare-a-field-with-a-constant) |
| `dot_call` at `.to_owned()` | [Read a number from a borrowed value](#read-a-number-from-a-borrowed-value) |
| `view_escapes` for a value of a generic type | [Keep a generic value](#keep-a-generic-value) |
| `dot_call` at another method | [Call a method that has a new name](#call-a-method-that-has-a-new-name) |
| `cannot_mutate_immutable_borrow` in generic code | [Change a generic value](#change-a-generic-value) |
| The same, although the bound is there | [Change a generic value in a helper](#change-a-generic-value-in-a-helper) |
| `undeclared_dep` | [Use a package that another one brought in](#use-a-package-that-another-one-brought-in) |
| `unbound_name`, for a name that moved | [Use a name that moved to another package](#use-a-name-that-moved-to-another-package) |
| `unbound_name` for `std.bytes.Writer` or `arrow.Int64Builder` and the like | [Build bytes with `Vec<u8>`](#build-bytes-with-vecu8) |
| `type_mismatch` with `walk` | [List files with `walk`](#list-files-with-walk) |
| `unbound_name` for `http.FetchRequest`, `http.Pool` and the like | [Send a request with the new HTTP client](#send-a-request-with-the-new-http-client) |
| `Grant needs a field 'source'` | [Say where a granted package comes from](#say-where-a-granted-package-comes-from) |
| `authority approval required`, or `own caps ceiling` | [Approve a permission that a package now needs](#approve-a-permission-that-a-package-now-needs) |
| `missing_provider` or `service_wiring` for `tls.Tls` | [Say which TLS to use](#say-which-tls-to-use) |
| `service_wiring` for `std.os.Libc` | [Take over a file descriptor](#take-over-a-file-descriptor) |
| `missing_provider` for `std.sys.Random`, or `service_wiring` at `sql.sqlite.Open` | [Open a database with SQLite](#open-a-database-with-sqlite) |
| `official package '...' not found` | [A package that Blood deleted](#a-package-that-blood-deleted) |
| `sealed_field_read` | [Read a private field](#read-a-private-field) |
| "cannot be marked `pub`", or `privacy_violation` at `priv impl` | [Leave out who can use an `impl`](#leave-out-who-can-use-an-impl) |
| `service_wiring` at `main` | [A library that is also a program](#a-library-that-is-also-a-program) |
| `service_wiring` at an exported function | [Call an exported function](#call-an-exported-function) |
| Nothing: a test fails | [Shortcuts while typing](#shortcuts-while-typing), [Hashes from `wyhash`](#hashes-from-wyhash), [TOML layers](#toml-layers-with-arrays), [Sizes of text and icon runs](#sizes-of-text-and-icon-runs) |

## Keep part of a list's items

Since 0.0.24, a loop lends you each item, so you can't take a part out of it.

```blood 0.0.23=pass 0.0.26=view_escapes before=loop-owned
namespace shapes

pub struct Part { pub mesh: Vec<u8>, pub n: u64 }

pub fn numbered(move parts: Vec<Part>) -> Vec<Part> {
    let out: Vec<Part> = []
    for p in parts { out.push(Part { mesh: move p.mesh, n: out.len() }) }
    out
}
```

**Best, when the function owns the list and is done with it:** loop over `move parts`. Nothing is copied.
Bloodbump does this for you.

```blood 0.0.23=pass 0.0.26=pass after=loop-owned
namespace shapes

pub struct Part { pub mesh: Vec<u8>, pub n: u64 }

pub fn numbered(move parts: Vec<Part>) -> Vec<Part> {
    let out: Vec<Part> = []
    for p in move parts { out.push(Part { mesh: move p.mesh, n: out.len() }) }
    out
}
```

**When the list is only borrowed, or is used again:** clone the part you keep, not the whole item. Bloodbump
does this for you.

```blood 0.0.23=pass 0.0.26=view_escapes before=loop-lent
namespace shapes

pub struct Part { pub mesh: Vec<u8>, pub n: u64 }

pub fn numbered(parts: Vec<Part>) -> Vec<Part> {
    let out: Vec<Part> = []
    for p in parts { out.push(Part { mesh: move p.mesh, n: out.len() }) }
    out
}
```

```blood 0.0.23=pass 0.0.26=pass after=loop-lent
namespace shapes

pub struct Part { pub mesh: Vec<u8>, pub n: u64 }

pub fn numbered(parts: Vec<Part>) -> Vec<Part> {
    let out: Vec<Part> = []
    for p in parts { out.push(Part { mesh: p.mesh.clone(), n: out.len() }) }
    out
}
```

If that copy is too slow and no caller needs the list afterwards, make the parameter `move parts` and use the
first fix. Every caller must then write `move` too, so this is your decision. Bloodbump won't make it.

## Copy the rest of a struct

Since 0.0.24, `..s` can't take fields out of a borrowed `s`.

```blood 0.0.23=pass 0.0.26=view_escapes before=rest
namespace screens

pub struct Screen { pub name: str, pub scale: u64 }

pub fn doubled(all: Vec<Screen>) -> Option<Screen> {
    for s in all { return .Some(Screen { scale: s.scale * 2, ..s }) }
    .None
}
```

**Best, when `s` is borrowed:** `..s.clone()`. Bloodbump does this for you.

```blood 0.0.23=pass 0.0.26=pass after=rest
namespace screens

pub struct Screen { pub name: str, pub scale: u64 }

pub fn doubled(all: Vec<Screen>) -> Option<Screen> {
    for s in all { return .Some(Screen { scale: s.scale * 2, ..s.clone() }) }
    .None
}
```

**When the function owns `s`:** `..s` still works, and copies nothing.

```blood 0.0.23=pass 0.0.26=pass
namespace screens

pub struct Screen { pub name: str, pub scale: u64 }

pub fn doubled(move s: Screen) -> Screen { Screen { scale: s.scale * 2, ..s } }
```

## Text that is sometimes borrowed

Since 0.0.27, one name can't stand for borrowed text on one path and new text on another. Blood says
`unsupported ownership`, and often points at a later use of the name, not at the borrowed text.

```blood 0.0.26=pass 0.0.28=unsupported_ownership before=sometimes
namespace labels

priv const NAMES: [str; 3] = ["a", "b", "ab"]

pub fn joined(n: u64) -> str {
    let out = NAMES[n]
    for i in 0..n { out = "${NAMES[i]}.$out" }
    out
}

pub fn first(all: Vec<str>) -> str {
    let shown = if all.len() > 0 { all[0] } else { "none of ${all.len()}" }
    "first: $shown"
}

pub fn last(all: Vec<str>) -> str {
    let shown = if all.len() > 0 {
        all[all.len() - 1]
    } else {
        "none of ${all.len()}"
    }
    "last: $shown"
}

pub fn folder(path: str) -> str {
    let out = ""
    if path == "/" { out = "root of $path" }
    else {
        let end = std.text.rfind(path, "/") catch { std.NotFound => return "" }
        out = path[..end]
    }
    out
}
```

**Best:** write `.clone()` on the borrowed text, where the variable gets it, or in the branch that has it. That copies only what was
borrowed, and not the text made from it. Bloodbump does this for you.

```blood 0.0.26=pass 0.0.28=pass after=sometimes
namespace labels

priv const NAMES: [str; 3] = ["a", "b", "ab"]

pub fn joined(n: u64) -> str {
    let out = NAMES[n].clone()
    for i in 0..n { out = "${NAMES[i]}.$out" }
    out
}

pub fn first(all: Vec<str>) -> str {
    let shown = if all.len() > 0 { all[0].clone() } else { "none of ${all.len()}" }
    "first: $shown"
}

pub fn last(all: Vec<str>) -> str {
    let shown = if all.len() > 0 {
        all[all.len() - 1].clone()
    } else {
        "none of ${all.len()}"
    }
    "last: $shown"
}

pub fn folder(path: str) -> str {
    let out = ""
    if path == "/" { out = "root of $path" }
    else {
        let end = std.text.rfind(path, "/") catch { std.NotFound => return "" }
        out = path[..end].clone()
    }
    out
}
```

## An enum has a new case

A release can add a case to one of Blood's enums. A `match` that names every case is then refused. In 0.0.24
`std.sys.IoKind` gained `NotPermitted`.

```blood 0.0.23=pass 0.0.26=non_exhaustive_match
namespace errors

pub fn code(kind: std.sys.IoKind) -> u32 {
    match kind {
        .NotFound => 1,
        .Denied => 2,
        .Exists | .NotDir | .IsDir | .Invalid | .Other { .. } | .NotEmpty => 3,
        .TimedOut | .BrokenPipe | .UnexpectedEof | .WouldBlock => 4,
    }
}
```

**Best:** run `blood show std.sys.IoKind` to read what the new case means, then give it an arm. The compiler
will tell you again the next time a case is added.

```blood 0.0.26=pass
namespace errors

pub fn code(kind: std.sys.IoKind) -> u32 {
    match kind {
        .NotFound => 1,
        .Denied | .NotPermitted => 2,
        .Exists | .NotDir | .IsDir | .Invalid | .Other { .. } | .NotEmpty => 3,
        .TimedOut | .BrokenPipe | .UnexpectedEof | .WouldBlock => 4,
    }
}
```

**Only when one answer is right for every case, now and later:** end with `_ =>`. You won't be told about new
cases after that.

## Compare a field with a constant

Since 0.0.26, `{ LIMIT }` in a pattern matches any value, even when `LIMIT` is a constant or an enum variant without
fields. **Some of this code still compiles and gives other answers:**

```blood 0.0.25=pass 0.0.26=test-fails before=constant
namespace loads

const LIMIT: u64 = 10

pub enum Load { Some { LIMIT: u64 }, Empty }

pub fn is_full(l: Load) -> bool { if l is .Some { LIMIT } { true } else { false } }

test "only ten is full" {
    assert is_full(.Some { LIMIT: 10 })
    assert !is_full(.Some { LIMIT: 3 })
}
```

**Best:** write the name twice. It means the same on every version, so do it before you upgrade. Bloodbump does
this for you.

```blood 0.0.23=pass 0.0.25=pass 0.0.26=pass after=constant
namespace loads

const LIMIT: u64 = 10

pub enum Load { Some { LIMIT: u64 }, Empty }

pub fn is_full(l: Load) -> bool { if l is .Some { LIMIT: LIMIT } { true } else { false } }

test "only ten is full" {
    assert is_full(.Some { LIMIT: 10 })
    assert !is_full(.Some { LIMIT: 3 })
}
```

In a `match`, 0.0.26 instead refuses the arm *after* it and says to delete that arm.

```blood 0.0.25=pass 0.0.26=unreachable_match_arm
namespace loads

const LIMIT: u64 = 10

pub struct Load { pub LIMIT: u64 }

pub fn is_full(l: Load) -> bool {
    match l {
        Load { LIMIT } => true,
        _ => false,
    }
}
```

**Don't delete it.** The code would compile, and everything would count as full:

```blood 0.0.26=test-fails
namespace loads

const LIMIT: u64 = 10

pub struct Load { pub LIMIT: u64 }

pub fn is_full(l: Load) -> bool {
    match l {
        Load { LIMIT } => true,
    }
}

test "three is not full" { assert !is_full(Load { LIMIT: 3 }) }
```

Keep the arm and write `Load { LIMIT: LIMIT } => true`.

The same goes for an arm of a `catch`:

```blood 0.0.25=pass 0.0.26=unreachable_catch_arm
namespace loads

const LIMIT: u64 = 10

pub struct Bad { pub LIMIT: u64 }

priv fn load(n: u64) -> u64 fails { Bad } { if n > 0 { fail Bad { LIMIT: n } } else { 0 } }

pub fn is_full(n: u64) -> bool {
    let code = load(n) catch {
        Bad { LIMIT } => 1,
        Bad { .. } => 2,
    }
    code == 1
}
```

## Read a number from a borrowed value

Since 0.0.26, a number or a `bool` found in a borrowed value is the value itself, so there is nothing to copy.

```blood 0.0.25=pass 0.0.26=dot_call before=number
namespace ids

pub fn find(ids: Map<str, u32>, name: str) -> u32 {
    if ids.get_view(name) is .Some(id) { return id.to_owned() }
    0
}
```

**Best:** drop `.to_owned()`. Bloodbump does this for you.

```blood 0.0.26=pass after=number
namespace ids

pub fn find(ids: Map<str, u32>, name: str) -> u32 {
    if ids.get_view(name) is .Some(id) { return id }
    0
}
```

## Change a generic value

Since 0.0.26, a value of a generic type can't be passed as `mut`, because it might be borrowed.

```blood 0.0.25=pass 0.0.26=cannot_mutate_immutable_borrow before=generic
namespace readers

pub trait Quick {
    fn blank() -> Self
    fn fill(mut x: Self, n: u64)
}

pub fn read<T: Quick>(n: u64) -> T {
    let x = T.blank()
    T.fill(mut x, n)
    x
}
```

**Best:** require `std.Storable`, which says that the value is owned. `T` then has two traits, so name the one
you mean in each call. Don't add a `.clone()`, even where the message offers it. Callers with a type parameter
of their own need the bound too. Bloodbump does all of this for you.

```blood 0.0.25=pass 0.0.26=pass after=generic
namespace readers

pub trait Quick {
    fn blank() -> Self
    fn fill(mut x: Self, n: u64)
}

pub fn read<T: Quick + std.Storable>(n: u64) -> T {
    let x = Quick.blank<T>()
    Quick.fill<T>(mut x, n)
    x
}
```

When the type parameters span lines, Bloodbump keeps them that way:

```blood 0.0.25=pass 0.0.26=cannot_mutate_immutable_borrow before=generic-lines
namespace readers

pub trait Quick {
    fn blank() -> Self
    fn fill(mut x: Self, n: u64)
}

pub fn read<
    T: Quick,
>(n: u64) -> T {
    let x = T.blank()
    T.fill(mut x, n)
    x
}
```

```blood 0.0.25=pass 0.0.26=pass after=generic-lines
namespace readers

pub trait Quick {
    fn blank() -> Self
    fn fill(mut x: Self, n: u64)
}

pub fn read<
    T: Quick + std.Storable,
>(n: u64) -> T {
    let x = Quick.blank<T>()
    Quick.fill<T>(mut x, n)
    x
}
```

## Change a generic value in a helper

0.0.26 can refuse a call even when the function around it requires `std.Storable`. Here it refuses `put_all` at a call,
but the value that might be borrowed is stored in `put`.

```blood 0.0.25=pass 0.0.26=cannot_mutate_immutable_borrow before=generic-helper
namespace dots

pub trait Dot {
    fn of(x: i32) -> Self
    fn put_eight(mut d: [Self], at: u64, x: i32)
}

fn put<T: Dot>(mut d: [T], at: u64, x: i32) { d[at] = T.of(x) }

fn put_row<T: Dot>(mut d: [T], at: u64, x: i32) { T.put_eight(mut d, at, x) }

pub fn put_all<T: Dot>(mut d: [T], rows: u64, whole: bool) {
    for i in 0..rows {
        if whole { put_row(mut d, i * 8, 1) } else { put(mut d, i, 1) }
    }
}
```

**Best:** require `std.Storable` in the function that stores the value, then in those that call it. Look for the one
that has `d[at] = `, `d.push(` or `d = ` with the `mut` argument. It can be several calls away from the line that
Blood names. A function that only hands the value to a trait, such as `put_row`, doesn't need the bound.

```blood 0.0.25=pass 0.0.26=pass after=generic-helper
namespace dots

pub trait Dot {
    fn of(x: i32) -> Self
    fn put_eight(mut d: [Self], at: u64, x: i32)
}

fn put<T: Dot + std.Storable>(mut d: [T], at: u64, x: i32) { d[at] = Dot.of<T>(x) }

fn put_row<T: Dot>(mut d: [T], at: u64, x: i32) { T.put_eight(mut d, at, x) }

pub fn put_all<T: Dot + std.Storable>(mut d: [T], rows: u64, whole: bool) {
    for i in 0..rows {
        if whole { put_row(mut d, i * 8, 1) } else { put(mut d, i, 1) }
    }
}
```

Since 0.0.28, Blood asks for the bound only where the value's type is passed on, here in `put_all`. Bloodbump then
leaves `put` as it was:

```blood 0.0.28=pass after=generic-helper-0.0.28
namespace dots

pub trait Dot {
    fn of(x: i32) -> Self
    fn put_eight(mut d: [Self], at: u64, x: i32)
}

fn put<T: Dot>(mut d: [T], at: u64, x: i32) { d[at] = T.of(x) }

fn put_row<T: Dot>(mut d: [T], at: u64, x: i32) { T.put_eight(mut d, at, x) }

pub fn put_all<T: Dot + std.Storable>(mut d: [T], rows: u64, whole: bool) {
    for i in 0..rows {
        if whole { put_row(mut d, i * 8, 1) } else { put(mut d, i, 1) }
    }
}
```

## Keep a generic value

A value whose type is a parameter might be borrowed, so 0.0.26 refuses to keep one that a closure made.

```blood 0.0.25=pass 0.0.26=view_escapes before=kept
namespace rows

pub trait Row { fn read(id: u64) -> Self }

priv fn timed(work: () -> u64 from { work }) -> u64 { work() }

pub fn load<R: Row>(id: u64) -> Option<R> {
    let row: Option<R> = .None
    let _ = timed({ =>
        row = .Some(Row.read<R>(id))
        1
    })
    row
}
```

**Best:** require `std.Storable`, which says that the value is owned. Nothing is copied.

```blood 0.0.25=pass 0.0.26=pass after=kept
namespace rows

pub trait Row { fn read(id: u64) -> Self }

priv fn timed(work: () -> u64 from { work }) -> u64 { work() }

pub fn load<R: Row + std.Storable>(id: u64) -> Option<R> {
    let row: Option<R> = .None
    let _ = timed({ =>
        row = .Some(Row.read<R>(id))
        1
    })
    row
}
```

## Read a private field

Since 0.0.22, only the package that marks a field `priv` can read it.

```blood 0.0.21=pass 0.0.26=sealed_field_read before=private-field
// file: workspace.blood
Workspace {
    members: ["page", "app"]
}
// file: page/package.blood
Package {
    name: "page"
}
// file: page/page.blood
namespace page

pub struct Page { priv text: str, priv edits: u64 }

pub fn Page.new(move text: str) -> Page { Page { text: move text, edits: 0 } }

pub fn Page.text(p: Page) -> view str from { p } { p.text }

pub fn Page.edits(p: Page) -> u64 { p.edits }
// file: app/package.blood
Package {
    name: "app"
    deps: [Dep { name: "page" }]
}
// file: app/app.blood
namespace app

pub fn size(p: page.Page) -> u64 { p.text.len() }

pub fn changed(p: page.Page, seen: u64) -> bool { p.edits != seen }

pub struct Editor { page: page.Page, shown: str }

pub fn show(mut e: Editor) { e.shown = e.page.text.clone() }
```

**Best:** call the function that the package offers for it. One that answers with a view, such as `Page.text` here,
copies nothing. Bloodbump does this when the function has the same name as the field and only returns it. Where the
old line made a copy with `.clone()`, `.to_owned()` makes the same one from a view.

Read the function first. One that also trims or counts still compiles in the field's place, and gives another value.

```blood 0.0.21=pass 0.0.26=pass after=private-field
// file: workspace.blood
Workspace {
    members: ["page", "app"]
}
// file: page/package.blood
Package {
    name: "page"
}
// file: page/page.blood
namespace page

pub struct Page { priv text: str, priv edits: u64 }

pub fn Page.new(move text: str) -> Page { Page { text: move text, edits: 0 } }

pub fn Page.text(p: Page) -> view str from { p } { p.text }

pub fn Page.edits(p: Page) -> u64 { p.edits }
// file: app/package.blood
Package {
    name: "app"
    deps: [Dep { name: "page" }]
}
// file: app/app.blood
namespace app

pub fn size(p: page.Page) -> u64 { p.text().len() }

pub fn changed(p: page.Page, seen: u64) -> bool { p.edits() != seen }

pub struct Editor { page: page.Page, shown: str }

pub fn show(mut e: Editor) { e.shown = e.page.text().to_owned() }
```

## Use a package that another one brought in

Since 0.0.26, a package must list every package that its code names. Here `app` uses `units`, which only
`shapes` lists.

```blood 0.0.25=pass 0.0.26=undeclared_dep before=declare
// file: workspace.blood
Workspace {
    members: ["units", "shapes", "app"]
}
// file: units/package.blood
Package {
    name: "units"
    version: "0.1.0"
}
// file: units/units.blood
namespace units

pub fn inches(cm: u64) -> u64 { cm * 100 / 254 }
// file: shapes/package.blood
Package {
    name: "shapes"
    version: "0.1.0"
    deps: [Dep { name: "units" }]
}
// file: shapes/shapes.blood
namespace shapes

pub fn width() -> u64 { units.inches(254) }
// file: app/package.blood
Package {
    name: "app"
    version: "0.1.0"
    deps: [Dep { name: "shapes" }]
}
// file: app/app.blood
namespace app

pub fn total() -> u64 { shapes.width() + units.inches(508) }
```

**Best:** list it in the `package.blood` of the package that uses it. Bloodbump does this for you, unless it needs
a permission you haven't given before. Then it shows you the line, and you decide.

```blood 0.0.25=pass 0.0.26=pass after=declare
// file: workspace.blood
Workspace {
    members: ["units", "shapes", "app"]
}
// file: units/package.blood
Package {
    name: "units"
    version: "0.1.0"
}
// file: units/units.blood
namespace units

pub fn inches(cm: u64) -> u64 { cm * 100 / 254 }
// file: shapes/package.blood
Package {
    name: "shapes"
    version: "0.1.0"
    deps: [Dep { name: "units" }]
}
// file: shapes/shapes.blood
namespace shapes

pub fn width() -> u64 { units.inches(254) }
// file: app/package.blood
Package {
    name: "app"
    version: "0.1.0"
    deps: [Dep { name: "units" }, Dep { name: "shapes" }]
}
// file: app/app.blood
namespace app

pub fn total() -> u64 { shapes.width() + units.inches(508) }
```

One of Blood's own packages also needs `source: .Blood`, and `blood pkg lock` afterwards.

If the project grants that package something already, the `Dep` takes over what the `Grant` gave, and the `Grant` goes. A
package in `deps` can't have one.

```blood 0.0.25=pass 0.0.26=undeclared_dep 0.0.28=manifest-refused before=declare-grant
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: [Dep { name: "tui", source: .Blood, caps: [.Env], allow_ffi: true }]
    grants: [Grant { via: ["tui", "terminal"], caps: [.Env], allow_ffi: true }]
}
// file: notes.blood
namespace notes

pub fn same(move s: terminal.Style) -> terminal.Style { s }
```

```blood 0.0.25=pass 0.0.28=pass after=declare-grant
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: [Dep { name: "terminal", source: .Blood, caps: [.Env], allow_ffi: true }, Dep { name: "tui", source: .Blood, caps: [.Env], allow_ffi: true }]
    grants: []
}
// file: notes.blood
namespace notes

pub fn same(move s: terminal.Style) -> terminal.Style { s }
```

## Use a name that moved to another package

Some new names are in a package of their own. 0.0.26 moved sending over HTTP from `otel` to `otel.http`.

```blood 0.0.25=pass 0.0.26=unbound_name 0.0.28=manifest-refused
// file: package.blood
Package {
    name: "sender"
    version: "0.1.0"
    deps: [
        Dep { name: "otel", source: .Blood, caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler] }
    ]
    grants: [
        Grant { via: ["otel", "http"], caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
        Grant { via: ["otel", "http", "schedule"], caps: [.Clock] }
        Grant { via: ["otel", "http", "tls"], caps: [.Fs] }
        Grant { via: ["otel", "http", "tls.io"], caps: [.Fs, .Net] }
    ]
}
// file: sender.blood
namespace sender

pub fn retry(status: u16) -> bool { otel.is_otlp_retryable_status(status) }
```

**Best:** list the new package, and drop the old one if nothing else uses it. `blood pkg lock` prints the `Dep` and
each `Grant` to add. They give permissions, so read them before you approve them. Versions before 0.0.27 take the same
lines without `source` in a `Grant`.

```blood 0.0.26=manifest-refused 0.0.28=pass
// file: package.blood
Package {
    name: "sender"
    version: "0.1.0"
    deps: [
        Dep { name: "otel.http", source: .Blood, caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio] }
    ]
    grants: [
        Grant { via: ["otel.http", "http"], source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
        Grant { via: ["otel.http", "log"], source: .Blood, caps: [.Clock, .Env, .Fs, .Stdio] }
        Grant { via: ["otel.http", "otel"], source: .Blood, caps: [.Clock, .Env, .Random] }
        Grant { via: ["otel.http", "schedule"], source: .Blood, caps: [.Clock] }
        Grant { via: ["otel.http", "http", "tls"], source: .Blood, caps: [.Fs] }
        Grant { via: ["otel.http", "http", "tls.io"], source: .Blood, caps: [.Fs, .Net] }
    ]
}
// file: sender.blood
namespace sender

pub fn retry(status: u16) -> bool { otel.http.is_retryable_status(status) }
```

Bloodbump changes the names for you when the new package needs no permission. When it does, it shows you the lines
to approve, and changes the names once they are in.

## Send a request with the new HTTP client

0.0.24 removed `http.Pool` and the `http.Fetch...` types.

```blood 0.0.23=pass 0.0.26=unbound_name 0.0.28=manifest-refused
// file: package.blood
Package {
    name: "news"
    version: "0.1.0"
    caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio, .Tty]
    deps: [
        Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
        Dep { name: "tls", source: .Blood, caps: [.Fs] }
    ]
    grants: [
        Grant { via: ["http", "schedule"], caps: [.Clock] }
        Grant { via: ["http", "tls.io"], caps: [.Fs, .Net] }
    ]
}
// file: news.blood
namespace news

/// The page at `url`, or none when it can't be read.
pub fn page(url: str) -> Option<Vec<u8>> needs { std.sys.Host } {
    let reply = try {
        let roots = tls.TrustStore.system()?
        let pool = http.Pool.new(1, 0)
        defer http.Pool.close(move pool)
        provide { http.DnsLookup } { pool.send(http.FetchRequest { url: url.clone(), headers: "Accept: text/html\r\n", timeout_ms: 5_000 }, roots)? }
    } catch { _ => return .None }
    if reply.status == 200 { .Some(reply.body) } else { .None }
}
```

**Best:** use `http.ClientRequest`, and send it with `http.execute_with_redirects`. `http.ClientFetch` reads the
system's certificates by itself, so `tls` is no longer needed for that. This compiles on 0.0.23 too, so you can
make the change before you upgrade. Since 0.0.27, each `Grant` also needs its [`source`](#say-where-a-granted-package-comes-from),
and the code must [say which TLS to use](#say-which-tls-to-use).

```blood 0.0.23=pass 0.0.26=pass 0.0.28=manifest-refused
// file: package.blood
Package {
    name: "news"
    version: "0.1.0"
    caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio, .Tty]
    deps: [
        Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
    ]
    grants: [
        Grant { via: ["http", "schedule"], caps: [.Clock] }
        Grant { via: ["http", "tls"], caps: [.Fs] }
        Grant { via: ["http", "tls.io"], caps: [.Fs, .Net] }
    ]
}
// file: news.blood
namespace news

/// The page at `url`, or none when it can't be read.
pub fn page(url: str) -> Option<Vec<u8>> needs { std.sys.Host } {
    let reply = try {
        let headers = http.ClientHeaders.new()
        headers.set("Accept", "text/html")?
        let timeout = http.ClientTimeout { connect_ms: 5_000, headers_ms: 5_000, total_ms: 5_000, idle_ms: 5_000 }
        let request = http.ClientRequest { method: .Get, url: url.clone(), headers, timeout }
        provide { http.DnsLookup, http.ClientFetch(http.ClientFetchConfig {}) } { http.execute_with_redirects(request, http.RedirectConfig { max_redirects: 5 })? }
    } catch { _ => return .None }
    if reply.status == 200 { .Some(reply.body) } else { .None }
}
```

- **Redirects:** the old call followed up to 5. `http.Client.execute` follows none and answers with the redirect
  itself, such as a 302. Use it only where the old request set `max_redirects: 0`.
- **Time limits:** `timeout_ms` is `total_ms` now. Set the other three too. Otherwise their defaults of 10 to 30
  seconds can end a long request early.
- **`allow_http` and `allow_private_ips`:** these moved to `http.ClientFetchConfig`, which holds for every request.

## Say which TLS to use

Since 0.0.27, `http.tls.Live`, `http.ClientFetch`, `sql.pg.Open` and others that make secure connections need the service
`tls.Tls`. Before, they brought Blood's own TLS with them.

```blood 0.0.28=missing_provider
// file: package.blood
Package {
    name: "news"
    version: "0.1.0"
    caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio, .Tty]
    deps: [
        Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
    ]
    grants: [
        Grant { via: ["http", "schedule"], source: .Blood, caps: [.Clock] }
        Grant { via: ["http", "tls"], source: .Blood, caps: [.Fs] }
        Grant { via: ["http", "tls.io"], source: .Blood, caps: [.Fs, .Net] }
    ]
}
// file: news.blood
namespace news

/// The page at `url`, or none when it can't be read.
pub fn page(url: str) -> Option<Vec<u8>> needs { std.sys.Host } {
    let reply = try {
        let headers = http.ClientHeaders.new()
        headers.set("Accept", "text/html")?
        let timeout = http.ClientTimeout { connect_ms: 5_000, headers_ms: 5_000, total_ms: 5_000, idle_ms: 5_000 }
        let request = http.ClientRequest { method: .Get, url: url.clone(), headers, timeout }
        provide { http.DnsLookup, http.ClientFetch(http.ClientFetchConfig {}) } { http.execute_with_redirects(request, http.RedirectConfig { max_redirects: 5 })? }
    } catch { _ => return .None }
    if reply.status == 200 { .Some(reply.body) } else { .None }
}
```

**Best, in a library or a helper:** add `tls.Tls` to `needs`, here and in every caller that Blood then names. That leaves
the choice to the program. List `tls` in `deps` too. A package in `deps` can't have a `Grant`, so take that one out.

```blood 0.0.28=pass
// file: package.blood
Package {
    name: "news"
    version: "0.1.0"
    caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio, .Tty]
    deps: [
        Dep { name: "tls", source: .Blood, caps: [.Fs] }
        Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
    ]
    grants: [
        Grant { via: ["http", "schedule"], source: .Blood, caps: [.Clock] }
        Grant { via: ["http", "tls.io"], source: .Blood, caps: [.Fs, .Net] }
    ]
}
// file: news.blood
namespace news

/// The page at `url`, or none when it can't be read.
pub fn page(url: str) -> Option<Vec<u8>> needs { std.sys.Host, tls.Tls } {
    let reply = try {
        let headers = http.ClientHeaders.new()
        headers.set("Accept", "text/html")?
        let timeout = http.ClientTimeout { connect_ms: 5_000, headers_ms: 5_000, total_ms: 5_000, idle_ms: 5_000 }
        let request = http.ClientRequest { method: .Get, url: url.clone(), headers, timeout }
        provide { http.DnsLookup, http.ClientFetch(http.ClientFetchConfig {}) } { http.execute_with_redirects(request, http.RedirectConfig { max_redirects: 5 })? }
    } catch { _ => return .None }
    if reply.status == 200 { .Some(reply.body) } else { .None }
}
```

Bloodbump does this for you, up to each `main`. In tests it provides `tls.Unaudited`, the TLS they used before:

```blood 0.0.26=pass 0.0.28=manifest-refused before=tls
// file: package.blood
Package {
    name: "news"
    version: "0.1.0"
    deps: [Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }]
    grants: [
        Grant { via: ["http", "schedule"], caps: [.Clock] }
        Grant { via: ["http", "tls"], caps: [.Fs] }
        Grant { via: ["http", "tls.io"], caps: [.Fs, .Net] }
    ]
}
// file: news.blood
namespace news

fn page(url: str) -> bool needs { std.sys.Host } {
    let reply = try {
        let request = http.ClientRequest { method: .Get, url: url.clone(), headers: http.ClientHeaders.new() }
        provide { http.DnsLookup, http.ClientFetch(http.ClientFetchConfig {}) } { http.execute_with_redirects(request, http.RedirectConfig { max_redirects: 5 })? }
    } catch { _ => return false }
    reply.status == 200
}

pub fn both(a: str, b: str) -> bool needs { std.sys.Host } { page(a) && page(b) }

test "nothing answers there" {
    provide { std.sys.Host } { assert !both("https://127.0.0.1:1/", "https://127.0.0.1:1/") }
}
```

```blood 0.0.28=pass after=tls
// file: package.blood
Package {
    name: "news"
    version: "0.1.0"
    deps: [Dep { name: "tls", source: .Blood, caps: [.Fs] }, Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }]
    grants: [
        Grant { via: ["http", "schedule"], source: .Blood, caps: [.Clock] }
        Grant { via: ["http", "tls.io"], source: .Blood, caps: [.Fs, .Net] }
    ]
}
// file: news.blood
namespace news

fn page(url: str) -> bool needs { std.sys.Host, tls.Tls } {
    let reply = try {
        let request = http.ClientRequest { method: .Get, url: url.clone(), headers: http.ClientHeaders.new() }
        provide { http.DnsLookup, http.ClientFetch(http.ClientFetchConfig {}) } { http.execute_with_redirects(request, http.RedirectConfig { max_redirects: 5 })? }
    } catch { _ => return false }
    reply.status == 200
}

pub fn both(a: str, b: str) -> bool needs { std.sys.Host, tls.Tls } { page(a) && page(b) }

test "nothing answers there" {
    provide { tls.Unaudited, std.sys.Host } { assert !both("https://127.0.0.1:1/", "https://127.0.0.1:1/") }
}
```

**At `main` or in a test, choose one.** `tls.Unaudited` is Blood's own TLS, as before 0.0.27, and Blood says not to use it in
production. `tls.Disabled` refuses every secure connection, which suits tests and programs that make none. The
package `tls.awslc` uses AWS-LC, and needs permission to run native code.

```blood 0.0.28=pass
// file: package.blood
Package {
    name: "news"
    version: "0.1.0"
    caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio, .Tty]
    deps: [
        Dep { name: "tls", source: .Blood, caps: [.Fs] }
        Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
    ]
    grants: [
        Grant { via: ["http", "schedule"], source: .Blood, caps: [.Clock] }
        Grant { via: ["http", "tls.io"], source: .Blood, caps: [.Fs, .Net] }
    ]
}
// file: news.blood
namespace news

/// The page at `url`, or none when it can't be read.
pub fn page(url: str) -> Option<Vec<u8>> needs { std.sys.Host, tls.Tls } {
    let reply = try {
        let headers = http.ClientHeaders.new()
        headers.set("Accept", "text/html")?
        let timeout = http.ClientTimeout { connect_ms: 5_000, headers_ms: 5_000, total_ms: 5_000, idle_ms: 5_000 }
        let request = http.ClientRequest { method: .Get, url: url.clone(), headers, timeout }
        provide { http.DnsLookup, http.ClientFetch(http.ClientFetchConfig {}) } { http.execute_with_redirects(request, http.RedirectConfig { max_redirects: 5 })? }
    } catch { _ => return .None }
    if reply.status == 200 { .Some(reply.body) } else { .None }
}

pub fn main() {
    provide { std.sys.Host, tls.Unaudited } { let _ = page("https://example.com") }
}
```

## Say which cryptography to use

Since 0.0.27, `jwt`, `pg`, `sql.pg` and others need the service `crypto.Crypto` to sign and hash. Before, they brought
Blood's own code with them.

```blood 0.0.26=pass 0.0.28=service_wiring before=crypto
// file: package.blood
Package {
    name: "session"
    version: "0.1.0"
    deps: [Dep { name: "jwt", source: .Blood }]
}
// file: session.blood
namespace session

/// `payload` signed with `secret`, or none when `secret` can't be a key.
priv fn signed(secret: str, payload: str) -> Option<str> {
    try {
        let key = jwt.SigningKey.hs256(std.bytes.of_str(secret).view_of())?
        .Some(jwt.sign_raw_payload(jwt.Header.new(.HS256), std.bytes.of_str(payload).view_of(), key)?)
    } catch { _ => .None }
}

pub fn start(user: str) -> Option<str> { signed("a secret that is long enough for it", "{\"sub\":\"$user\"}") }

test "a session is signed" {
    assert start("ann") is .Some(token) && token.split(".").len() == 3
}
```

**In a library or a helper:** add `crypto.Crypto` to `needs`, there and in its callers, and list `crypto`. In a test, provide
`crypto.Unaudited`, the code they used before. Bloodbump does this for you, up to each `main`.

```blood 0.0.28=pass after=crypto
// file: package.blood
Package {
    name: "session"
    version: "0.1.0"
    deps: [Dep { name: "crypto", source: .Blood }, Dep { name: "jwt", source: .Blood }]
}
// file: session.blood
namespace session

/// `payload` signed with `secret`, or none when `secret` can't be a key.
priv fn signed(secret: str, payload: str) -> Option<str> needs { crypto.Crypto } {
    try {
        let key = jwt.SigningKey.hs256(std.bytes.of_str(secret).view_of())?
        .Some(jwt.sign_raw_payload(jwt.Header.new(.HS256), std.bytes.of_str(payload).view_of(), key)?)
    } catch { _ => .None }
}

pub fn start(user: str) -> Option<str> needs { crypto.Crypto } { signed("a secret that is long enough for it", "{\"sub\":\"$user\"}") }

test "a session is signed" {
    provide { crypto.Unaudited } {
        assert start("ann") is .Some(token) && token.split(".").len() == 3
    }
}
```

When a test signs before its first `provide`, a layer in that `provide` comes too late. Bloodbump puts the whole test
in one instead:

```blood 0.0.26=pass 0.0.28=service_wiring before=crypto-first
// file: package.blood
Package {
    name: "session"
    version: "0.1.0"
    deps: [Dep { name: "jwt", source: .Blood }]
}
// file: session.blood
namespace session

/// `payload` signed with `secret`, or none when `secret` can't be a key.
priv fn signed(secret: str, payload: str) -> Option<str> {
    try {
        let key = jwt.SigningKey.hs256(std.bytes.of_str(secret).view_of())?
        .Some(jwt.sign_raw_payload(jwt.Header.new(.HS256), std.bytes.of_str(payload).view_of(), key)?)
    } catch { _ => .None }
}

pub fn start(user: str) -> Option<str> { signed("a secret that is long enough for it", "{\"sub\":\"$user\"}") }

test "a session is signed before the clock is read" {
    let token = start("ann") ?? ""
    provide { std.sys.Host } { assert token.split(".").len() == 3 && std.sys.Clock.now() > 0 }
}
```

```blood 0.0.28=pass after=crypto-first
// file: package.blood
Package {
    name: "session"
    version: "0.1.0"
    deps: [Dep { name: "crypto", source: .Blood }, Dep { name: "jwt", source: .Blood }]
}
// file: session.blood
namespace session

/// `payload` signed with `secret`, or none when `secret` can't be a key.
priv fn signed(secret: str, payload: str) -> Option<str> needs { crypto.Crypto } {
    try {
        let key = jwt.SigningKey.hs256(std.bytes.of_str(secret).view_of())?
        .Some(jwt.sign_raw_payload(jwt.Header.new(.HS256), std.bytes.of_str(payload).view_of(), key)?)
    } catch { _ => .None }
}

pub fn start(user: str) -> Option<str> needs { crypto.Crypto } { signed("a secret that is long enough for it", "{\"sub\":\"$user\"}") }

test "a session is signed before the clock is read" {
    provide { crypto.Unaudited } {
        let token = start("ann") ?? ""
        provide { std.sys.Host } { assert token.split(".").len() == 3 && std.sys.Clock.now() > 0 }
    }
}
```

**At `main`, choose one.** Blood says not to use `crypto.Unaudited` in production. The package `crypto.awslc` uses AWS-LC, and
needs permission to run native code.

## Take over a file descriptor

Since 0.0.29, `std.os.from_raw` needs the service `std.os.Libc`, and so does every function that calls it, up to `main`.

```blood 0.0.28=pass 0.0.30=service_wiring before=descriptor
// file: package.blood
Package {
    name: "handed"
    version: "0.1.0"
    caps: [.Fs]
    ffi: Ffi {}
}
// file: handed.blood
namespace handed

pub fn adopt(raw: i32) -> std.os.Fd { std.os.from_raw(raw) }

pub fn finish(raw: i32) -> i32 needs { std.sys.Fs } {
    std.sys.Fs.close_quiet(adopt(raw))
    raw
}

test "a descriptor is closed" {
    provide { std.sys.Host } { assert finish(900) == 900 }
}
```

**Best:** name it in `needs`, and provide it in tests. A `main` names it in `needs` too. Bloodbump does this for you in a
package that has `ffi` in its `package.blood`.

```blood 0.0.28=pass 0.0.30=pass after=descriptor
// file: package.blood
Package {
    name: "handed"
    version: "0.1.0"
    caps: [.Fs]
    ffi: Ffi {}
}
// file: handed.blood
namespace handed

pub fn adopt(raw: i32) -> std.os.Fd needs { std.os.Libc } { std.os.from_raw(raw) }

pub fn finish(raw: i32) -> i32 needs { std.sys.Fs, std.os.Libc } {
    std.sys.Fs.close_quiet(adopt(raw))
    raw
}

test "a descriptor is closed" {
    provide { std.os.Libc, std.sys.Host } { assert finish(900) == 900 }
}
```

A package without `ffi` can name the service in `needs`, but can't provide it in a test or a `main`:

```blood 0.0.28=pass 0.0.30=service_wiring
// file: package.blood
Package {
    name: "handed"
    version: "0.1.0"
    caps: [.Fs]
}
// file: handed.blood
namespace handed

pub fn adopt(raw: i32) -> std.os.Fd { std.os.from_raw(raw) }

pub fn finish(raw: i32) -> i32 needs { std.sys.Fs } {
    std.sys.Fs.close_quiet(adopt(raw))
    raw
}

test "a descriptor is closed" {
    provide { std.sys.Host } { assert finish(900) == 900 }
}
```

**First, decide whether the package should have it.** With `ffi: Ffi {}` in `package.blood`, its code can call C. Every
`Dep` that leads to the package then needs `allow_ffi: true`. Bloodbump leaves this to a person.

## Open a database with SQLite

Since 0.0.27, the layers of `sql.sqlite` also need `std.sys.Random`, for `random()` in SQL. For `sql.sqlite.Open`, Blood's message
asks for `sql.Db` and `sql.sqlite.Sqlite` instead. Those aren't what is missing.

```blood 0.0.28=missing_provider,service_wiring
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: [
        Dep { name: "sql", source: .Blood, caps: [.Clock] }
        Dep { name: "sql.sqlite", source: .Blood, caps: [.Clock, .Fs, .Random, .Stdio] }
    ]
    grants: [Grant { via: ["sql.sqlite", "bsqlite"], source: .Blood, caps: [.Clock, .Fs, .Random, .Stdio] }]
}
// file: notes.blood
namespace notes

priv fn fill() needs { sql.Db } fails { sql.Error } { let _ = sql.exec("create table note (text text)", [])? }

pub fn make(path: str) needs { std.sys.Clock, std.sys.Fs } fails { sql.Error } {
    provide { sql.sqlite.Open(path, .{}) } { fill()? }
}

test "a table is made" {
    provide { std.sys.Clock.Fixed, sql.sqlite.Memory } { fill()? }
}
```

**Best:** add `std.sys.Random` to the `needs` of the function that opens the database, and of its callers. In a test, provide
`std.sys.Random.Fixed`, which gives the same numbers each time. A `main` that provides `std.sys.Host` has it already.

```blood 0.0.28=pass
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: [
        Dep { name: "sql", source: .Blood, caps: [.Clock] }
        Dep { name: "sql.sqlite", source: .Blood, caps: [.Clock, .Fs, .Random, .Stdio] }
    ]
    grants: [Grant { via: ["sql.sqlite", "bsqlite"], source: .Blood, caps: [.Clock, .Fs, .Random, .Stdio] }]
}
// file: notes.blood
namespace notes

priv fn fill() needs { sql.Db } fails { sql.Error } { let _ = sql.exec("create table note (text text)", [])? }

pub fn make(path: str) needs { std.sys.Clock, std.sys.Fs, std.sys.Random } fails { sql.Error } {
    provide { sql.sqlite.Open(path, .{}) } { fill()? }
}

test "a table is made" {
    provide { std.sys.Clock.Fixed, std.sys.Random.Fixed, sql.sqlite.Memory } { fill()? }
}
```

Bloodbump does this for you, once the package has the permission `.Random`. A `main` that opens the database itself gets
`std.sys.Random.Live`:

```blood 0.0.26=pass 0.0.28=manifest-refused before=sqlite approve=bsqlite:.Random,sql.sqlite:.Random
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: [
        Dep { name: "sql", source: .Blood, caps: [.Clock] }
        Dep { name: "sql.sqlite", source: .Blood, caps: [.Clock, .Fs, .Stdio] }
    ]
    grants: [Grant { via: ["sql.sqlite", "bsqlite"], caps: [.Clock, .Fs, .Stdio] }]
}
// file: notes.blood
namespace notes

priv fn fill() needs { sql.Db } fails { sql.Error } { let _ = sql.exec("create table note (text text)", [])? }

pub fn make(path: str) needs { std.sys.Clock, std.sys.Fs } fails { sql.Error } {
    provide { sql.sqlite.Open(path, .{}) } { fill()? }
}

pub fn main() needs { std.sys.Clock, std.sys.Fs } fails { sql.Error } {
    provide { sql.sqlite.Open("notes.db", .{}) } { fill()? }
}

test "a table is made" {
    provide { std.sys.Clock.Fixed, sql.sqlite.Memory } { fill()? }
}
```

```blood 0.0.28=pass after=sqlite
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: [
        Dep { name: "sql", source: .Blood, caps: [.Clock] }
        Dep { name: "sql.sqlite", source: .Blood, caps: [.Clock, .Fs, .Random, .Stdio] }
    ]
    grants: [Grant { via: ["sql.sqlite", "bsqlite"], source: .Blood, caps: [.Clock, .Fs, .Random, .Stdio] }]
}
// file: notes.blood
namespace notes

priv fn fill() needs { sql.Db } fails { sql.Error } { let _ = sql.exec("create table note (text text)", [])? }

pub fn make(path: str) needs { std.sys.Clock, std.sys.Fs, std.sys.Random } fails { sql.Error } {
    provide { sql.sqlite.Open(path, .{}) } { fill()? }
}

pub fn main() needs { std.sys.Clock, std.sys.Fs } fails { sql.Error } {
    provide { std.sys.Random.Live, sql.sqlite.Open("notes.db", .{}) } { fill()? }
}

test "a table is made" {
    provide { std.sys.Random.Fixed, std.sys.Clock.Fixed, sql.sqlite.Memory } { fill()? }
}
```

## Call a method that has a new name

When a type is replaced, some of its methods can have other names on the new one. 0.0.26 replaced `bitmap.Dense` with
`std.BitSet`. Blood's own rewrite changes the type and leaves calls on a value.

```blood 0.0.25=pass 0.0.26=unbound_name before=method
namespace seats
// package.blood: deps: [Dep { name: "bitmap", source: .Blood }]

pub fn lowest(taken: bitmap.Dense) -> Option<u64> { if taken.contains(3) { taken.min() } else { .None } }
```

**Best:** use the name in Blood's note, which `problems[].advice` quotes. Bloodbump writes it for you, unless the note
says that the new method also works differently.

```blood 0.0.26=pass after=method
namespace seats
// package.blood: deps: [Dep { name: "bitmap", source: .Blood }]

pub fn lowest(taken: std.BitSet) -> Option<u64> { if taken.get(3) { taken.first_set() } else { .None } }
```

## Build bytes with `Vec<u8>`

0.0.26 removed `std.bytes.Writer`. `Vec<u8>` does the same, and three methods have other names there.

```blood 0.0.25=pass 0.0.26=unbound_name before=writer
namespace packets

pub fn packet(tag: u8, body: [u8]) -> Vec<u8> {
    let w = std.bytes.Writer.with_capacity(body.len() + 5)
    w.push_u8(tag)
    w.push_u32_be(0)
    w.push_bytes(body)
    w.resize(8, 0)
    w.into_vec()
}

test "a packet is filled up to 8 bytes" { assert packet(7, [1u8, 2u8]) == [7u8, 0u8, 0u8, 0u8, 0u8, 1u8, 2u8, 0u8] }
```

**Best:** use the new names. Nothing else changes. Bloodbump does this for you.

```blood 0.0.25=pass 0.0.26=pass after=writer
namespace packets

pub fn packet(tag: u8, body: [u8]) -> Vec<u8> {
    let w = Vec.with_capacity<u8>(body.len() + 5)
    w.push(tag)
    w.push_u32_be(0)
    w.push_bytes(body)
    w.resize_u8(8, 0)
    w
}

test "a packet is filled up to 8 bytes" { assert packet(7, [1u8, 2u8]) == [7u8, 0u8, 0u8, 0u8, 0u8, 1u8, 2u8, 0u8] }
```

Two methods need their arguments written in another way, which Bloodbump leaves to you. This is
`w.put_u8(0, 9)` and then `w.put_bytes(1, xs)`:

```blood 0.0.26=pass
namespace packets

pub fn patch(mut w: Vec<u8>, xs: [u8]) {
    w[0] = 9
    w.copy_from_slice(1, xs, 0, xs.len())
}

test "bytes are written over the old ones" {
    let w: Vec<u8> = [1, 2, 3, 4]
    patch(mut w, [5u8, 6u8])
    assert w == [9u8, 5u8, 6u8, 4u8]
}
```

The builders of `arrow` changed in the same way: `arrow.Int64Builder` is `arrow.PrimitiveBuilder<i64>`, with the
same methods. Bloodbump writes these for you too.

```blood 0.0.25=pass 0.0.26=unbound_name before=builder
namespace columns
// package.blood: deps: [Dep { name: "arrow", source: .Blood }]

pub fn count(xs: [i64]) -> u64 {
    let b = arrow.Int64Builder.new()
    b.append_slice(xs)
    b.append_null()
    b.len()
}

test "an empty place counts" { assert count([1i64, 2i64]) == 3 }
```

```blood 0.0.26=pass after=builder
namespace columns
// package.blood: deps: [Dep { name: "arrow", source: .Blood }]

pub fn count(xs: [i64]) -> u64 {
    let b = arrow.PrimitiveBuilder.new<i64>()
    b.append_slice(xs)
    b.append_null()
    b.len()
}

test "an empty place counts" { assert count([1i64, 2i64]) == 3 }
```

## List files with `walk`

Since 0.0.26, `walk.Options.new` takes paths instead of texts, and each entry's `path`, `rel` and `name` is a
`std.path.OsPath`.

```blood 0.0.25=pass 0.0.26=type_mismatch before=walk
// file: package.blood
Package {
    name: "files"
    version: "0.1.0"
    deps: [Dep { name: "walk", source: .Blood, caps: [.Env, .Fs], allow_ffi: true }]
}
// file: files.blood
namespace files

pub fn sizes(root: str) -> Vec<(str, u64)> needs { std.sys.Fs } fails { std.sys.IoError } {
    let w = walk.Walk.new(walk.Options.new([root.clone()]))
    let out: Vec<(str, u64)> = []
    while w.next() is .Some(e) {
        if e.name == "skip" { continue }
        let st = std.sys.Fs.stat(e.path)?
        out.push((e.path.clone(), st.len))
    }
    out
}
```

**Best:** give the texts to `from_strs`, and add `.to_str_lossy()` where the code needs text. `Walk.next` leaves out
names that aren't valid text, as it did before, so nothing is lost. Bloodbump does this for you.

```blood 0.0.26=pass after=walk
// file: package.blood
Package {
    name: "files"
    version: "0.1.0"
    deps: [Dep { name: "walk", source: .Blood, caps: [.Env, .Fs], allow_ffi: true }]
}
// file: files.blood
namespace files

pub fn sizes(root: str) -> Vec<(str, u64)> needs { std.sys.Fs } fails { std.sys.IoError } {
    let w = walk.Walk.new(walk.Options.from_strs([root.clone()]))
    let out: Vec<(str, u64)> = []
    while w.next() is .Some(e) {
        if e.name.to_str_lossy() == "skip" { continue }
        let st = std.sys.Fs.stat(e.path.to_str_lossy())?
        out.push((e.path.to_str_lossy(), st.len))
    }
    out
}
```

Where the code needs bytes, use `.view_of()`, which copies nothing.

**`max_depth` needs care.** It is an `Option<u64>` now. Before, 0 meant no limit. `.Some(0)` compiles and finds
nothing inside a folder, so write `.None` for the old 0, and `.Some(n)` for any other number:

```blood 0.0.25=pass 0.0.26=type_mismatch
namespace files
// package.blood: deps: [Dep { name: "walk", source: .Blood, caps: [.Env, .Fs], allow_ffi: true }]

pub fn limit(mut opts: walk.Options, only_top: bool) { opts.max_depth = if only_top { 1 } else { 0 } }
```

```blood 0.0.26=pass
namespace files
// package.blood: deps: [Dep { name: "walk", source: .Blood, caps: [.Env, .Fs], allow_ffi: true }]

pub fn limit(mut opts: walk.Options, only_top: bool) { opts.max_depth = if only_top { .Some(1) } else { .None } }
```

## Say where a granted package comes from

Since 0.0.27, every `Grant` in `package.blood` and `workspace.blood` names the source of the package it is for. That is
the last one in `via`. Blood stops before it reads any code, so nothing else is reported until this is done.

```blood 0.0.26=pass 0.0.28=manifest-refused before=grant-source
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: [Dep { name: "tui", source: .Blood, caps: [.Env], allow_ffi: true }]
    grants: [Grant { via: ["tui", "terminal"], caps: [.Env], allow_ffi: true }]
}
// file: notes.blood
namespace notes

pub fn count(all: Vec<str>) -> u64 { all.len() }
```

**Best:** add the `source` that `package.lock` has for that package. For one of Blood's own, write `source: .Blood`. For
another, write `source: .Git { url: "..." }`, with its `path` if the lock file gives one. Older versions refuse the
field, so add it when you move. Bloodbump does this for you.

```blood 0.0.26=manifest-refused 0.0.28=pass after=grant-source
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: [Dep { name: "tui", source: .Blood, caps: [.Env], allow_ffi: true }]
    grants: [Grant { via: ["tui", "terminal"], source: .Blood, caps: [.Env], allow_ffi: true }]
}
// file: notes.blood
namespace notes

pub fn count(all: Vec<str>) -> u64 { all.len() }
```

## Approve a permission that a package now needs

A new version of a package can need a permission that its older version didn't. Since 0.0.27, `bsqlite` and `sql.sqlite`
need `.Random`. Blood doesn't update any package until the project gives it.

```blood 0.0.26=pass 0.0.28=needs-approval before=permission approve=bsqlite:.Random
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: [Dep { name: "bsqlite", source: .Blood, caps: [.Clock, .Fs, .Stdio] }]
}
// file: notes.blood
namespace notes

pub fn count(all: Vec<str>) -> u64 { all.len() }
```

**First, decide whether the package should have it.** This is a choice for whoever is responsible for the project, not a
mistake in the code. Then add it to the package's `Dep`. If another package brings it in, add it to its `Grant`. If the
package that uses it has its own `caps`, add it there too, because it can't hand on what it lacks itself. Bloodbump
stops and lists these lines, and writes them only when you run it again with `--approve bsqlite:.Random`.

```blood 0.0.26=pass 0.0.28=pass after=permission
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: [Dep { name: "bsqlite", source: .Blood, caps: [.Clock, .Fs, .Random, .Stdio] }]
}
// file: notes.blood
namespace notes

pub fn count(all: Vec<str>) -> u64 { all.len() }
```

## A package that Blood deleted

`blood pkg update` stops when the new version no longer has a package you list. 0.0.26 deleted `log.otlp`,
`ui.inbox` and `ui.inbox.darwin`.

```blood 0.0.25=pass 0.0.26=package-gone before=deleted
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: [Dep { name: "ui.inbox", source: .Blood }]
}
// file: notes.blood
namespace notes

pub fn count(all: Vec<str>) -> u64 { all.len() }
```

**Best:** take it out of `deps`, along with any `Grant` that goes through it. Such a grant does nothing any more.
Bloodbump does this for you.

```blood 0.0.25=pass 0.0.26=pass after=deleted
// file: package.blood
Package {
    name: "notes"
    version: "0.1.0"
    deps: []
}
// file: notes.blood
namespace notes

pub fn count(all: Vec<str>) -> u64 { all.len() }
```

If your code used the package, search the `to-*.blood` files in Blood's `share/migrations` folder for its name.
They say what replaces each part. `otel` and `otel.http` replace `log.otlp`. Nothing replaces `ui.inbox`.

## Leave out who can use an `impl`

Since 0.0.29, Blood refuses `pub` on an `impl`, and on a function in an `impl` or a `layer`. It also refuses `priv impl`
when everything that the `impl` names is public. `blood rewrite` can't read a file with `pub impl`, and then it applies
none of its renames anywhere in the project.

```blood 0.0.28=pass 0.0.30=syntax_error before=visible
namespace shapes

pub struct Point { x: i64, y: i64 }

pub struct Side { n: i64 }

pub trait Area { fn area(shape: Self) -> i64 }

pub impl Area for Point {
    pub fn area(shape: Point) -> i64 { shape.x * shape.y }
}

priv impl Area for Side {
    fn area(shape: Side) -> i64 { shape.n }
}

test "areas" {
    assert Point { x: 2, y: 3 }.area() == 6
    assert Side { n: 5 }.area() == 5
}
```

**Best:** leave the word out. The trait or the service says who can call the functions. This passes on the older version
too, so take `pub` out before you run `blood rewrite`. Bloodbump does this for you.

```blood 0.0.28=pass 0.0.30=pass after=visible
namespace shapes

pub struct Point { x: i64, y: i64 }

pub struct Side { n: i64 }

pub trait Area { fn area(shape: Self) -> i64 }

impl Area for Point {
    fn area(shape: Point) -> i64 { shape.x * shape.y }
}

impl Area for Side {
    fn area(shape: Side) -> i64 { shape.n }
}

test "areas" {
    assert Point { x: 2, y: 3 }.area() == 6
    assert Side { n: 5 }.area() == 5
}
```

`priv impl` stays right when the `impl` names something private. To keep an `impl` for a public type to yourself, write
it for a `priv` struct that holds the value.

## A library that is also a program

Since 0.0.26, a package that another package depends on can be a program only when the `package.blood` at the
project's top names it.

```blood 0.0.25=pass 0.0.26=service_wiring before=root
// file: workspace.blood
Workspace {
    members: ["lib", "app"]
}
// file: lib/package.blood
Package {
    name: "lib"
    version: "0.1.0"
    entry: "lib.main"
}
// file: lib/lib.blood
namespace lib

pub fn hello() -> str { "hello" }

pub fn main() {
    provide { std.sys.Host } {
        std.sys.Stdio.eprintln(hello())
    }
}
// file: app/package.blood
Package {
    name: "app"
    version: "0.1.0"
    deps: [Dep { name: "lib" }]
}
// file: app/app.blood
namespace app

pub fn twice() -> str { "${lib.hello()} ${lib.hello()}" }
```

**Best:** if the project has no `package.blood` at its top, add one that names the program. The program keeps its
name, so nothing that builds it has to change. Bloodbump does this when every refused `main` is in one package.

```blood 0.0.25=pass 0.0.26=pass after=root
// file: package.blood
// Since Blood 0.0.26, a package that others depend on can be a program only when this file names it.
Package {
    name: "root"
    entry: "lib.main"
}
// file: workspace.blood
Workspace {
    members: ["lib", "app"]
}
// file: lib/package.blood
Package {
    name: "lib"
    version: "0.1.0"
    entry: "lib.main"
}
// file: lib/lib.blood
namespace lib

pub fn hello() -> str { "hello" }

pub fn main() {
    provide { std.sys.Host } {
        std.sys.Stdio.eprintln(hello())
    }
}
// file: app/package.blood
Package {
    name: "app"
    version: "0.1.0"
    deps: [Dep { name: "lib" }]
}
// file: app/app.blood
namespace app

pub fn twice() -> str { "${lib.hello()} ${lib.hello()}" }
```

`entry` can name only one package. It covers every `main` in that package.

**For any other package:** move its `main` into a small package of its own. The program gets a new name, so
change the scripts that build it.

```blood 0.0.25=pass 0.0.26=pass
// file: workspace.blood
Workspace {
    members: ["lib", "app", "lib_cli"]
}
// file: lib/package.blood
Package {
    name: "lib"
    version: "0.1.0"
}
// file: lib/lib.blood
namespace lib

pub fn hello() -> str { "hello" }
// file: lib_cli/package.blood
Package {
    name: "lib_cli"
    version: "0.1.0"
    entry: "lib_cli.main"
    deps: [Dep { name: "lib" }]
}
// file: lib_cli/main.blood
namespace lib_cli

pub fn main() {
    provide { std.sys.Host } {
        std.sys.Stdio.eprintln(lib.hello())
    }
}
// file: app/package.blood
Package {
    name: "app"
    version: "0.1.0"
    deps: [Dep { name: "lib" }]
}
// file: app/app.blood
namespace app

pub fn twice() -> str { "${lib.hello()} ${lib.hello()}" }
```

If `lib` has `caps` that only `main` used, move those to the new package too.

## Call an exported function

In Blood code, only a program's `main`, the root of a native library and tests can call an `@export` function. Since
0.0.26, a package that another package depends on is neither, so its `main` or root can't call one.

```blood 0.0.25=pass 0.0.26=service_wiring
// file: workspace.blood
Workspace {
    members: ["lib", "app"]
}
// file: lib/package.blood
Package {
    name: "lib"
    version: "0.1.0"
    entry: "lib.main"
    ffi: Ffi { symbols: ["lib_add"] }
}
// file: lib/lib.blood
namespace lib

@export("lib_add")
pub fn lib_add(a: u32, b: u32) -> u32 { a + b }

pub fn sum(a: u32, b: u32) -> u32 { a + b }

pub fn main() -> u8 { if lib_add(1, 1) == 2 { 0 } else { 1 } }
// file: app/package.blood
Package {
    name: "app"
    version: "0.1.0"
    deps: [Dep { name: "lib" }]
}
// file: app/app.blood
namespace app

pub fn four() -> u32 { lib.sum(2, 2) }
```

**Best:** put the work in a plain function, and call that from both.

```blood 0.0.25=pass 0.0.26=pass
// file: workspace.blood
Workspace {
    members: ["lib", "app"]
}
// file: lib/package.blood
Package {
    name: "lib"
    version: "0.1.0"
    entry: "lib.main"
    ffi: Ffi { symbols: ["lib_add"] }
}
// file: lib/lib.blood
namespace lib

@export("lib_add")
pub fn lib_add(a: u32, b: u32) -> u32 { sum(a, b) }

pub fn sum(a: u32, b: u32) -> u32 { a + b }

pub fn main() -> u8 { if sum(1, 1) == 2 { 0 } else { 1 } }
// file: app/package.blood
Package {
    name: "app"
    version: "0.1.0"
    deps: [Dep { name: "lib" }]
}
// file: app/app.blood
namespace app

pub fn four() -> u32 { lib.sum(2, 2) }
```

If the calls are only there to keep the functions in the build, delete them. `@export` is enough.

## Hashes from `wyhash`

Since 0.0.26, `std.hash.wyhash` and `std.hash.WyHash` give other numbers for the same input. It compiles.

```blood 0.0.25=pass 0.0.26=test-fails
namespace keys

test "the key of a saved record" { assert std.hash.wyhash([1u8, 2u8, 3u8], 1) == 4750508962700907252 }
```

Compute saved numbers again on the new version, and don't compare old ones with new ones. Bloodbump lists each
place that uses it.

## TOML layers with arrays

Since 0.0.24, an array in a higher layer of `config` replaces the array below it. Before, items that only the lower
layer had were kept. It compiles.

```blood 0.0.23=pass 0.0.24=test-fails 0.0.26=test-fails
namespace settings
// package.blood: deps: [Dep { name: "config", source: .Blood, caps: [.Env, .Fs] }]

test "the second port comes from the lower layer" {
    let low = config.parse_toml_config("ports = [1, 2]\n", "low")?
    let high = config.parse_toml_config("ports = [9]\n", "high")?
    let both = low.merge(move high)
    assert both.get_str("ports.1") is .Some("2")
}
```

**Best:** list every item in the layer that wins. This gives the same answer on every version.

```blood 0.0.23=pass 0.0.24=pass 0.0.26=pass
namespace settings
// package.blood: deps: [Dep { name: "config", source: .Blood, caps: [.Env, .Fs] }]

test "the top layer lists every port" {
    let low = config.parse_toml_config("ports = [1, 2]\n", "low")?
    let high = config.parse_toml_config("ports = [9, 2]\n", "high")?
    let both = low.merge(move high)
    assert both.get_str("ports.1") is .Some("2")
}
```

Bloodbump lists each place that reads TOML.

## Sizes of text and icon runs

Since 0.0.26, `size_milli` in `ui.engine.TextRun` and `ui.engine.IconRun` counts 1/64 pt. Before, it counted 1/16 pt:
a 12 pt run held 192, and now holds 768. It compiles.

```blood 0.0.25=pass 0.0.26=test-fails
namespace sizes
// package.blood: deps: [Dep { name: "ui", source: .Blood, allow_ffi: true, allow_callbacks: ["blood_ui_live_relayout_cb"] }]

pub fn points(run: ui.engine.TextRun) -> f32 { run.size_milli.to_f64().to_f32() / 16.0 }

test "a 12 pt run" {
    let r = ui.Rect { x: 0.0, y: 0.0, w: 100.0, h: 20.0 }
    assert points(ui.engine.text_run(r, r, 0, 5, 12.0, 0, 0, 0, 0, 0, 255)) == 12.0
}
```

**Best:** divide by 64 on the new version, and check code that writes `size_milli`. `ui.engine.text_run` and
`ui.engine.icon_run` take the size in points on every version.

```blood 0.0.26=pass
namespace sizes
// package.blood: deps: [Dep { name: "ui", source: .Blood, allow_ffi: true, allow_callbacks: ["blood_ui_live_relayout_cb"] }]

pub fn points(run: ui.engine.TextRun) -> f32 { run.size_milli.to_f64().to_f32() / 64.0 }

test "a 12 pt run" {
    let r = ui.Rect { x: 0.0, y: 0.0, w: 100.0, h: 20.0 }
    assert points(ui.engine.text_run(r, r, 0, 5, 12.0, 0, 0, 0, 0, 0, 255)) == 12.0
}
```

Bloodbump lists each place that reads or writes `size_milli`.

## Shortcuts while typing

Since 0.0.23, a single-line text field that has the focus takes its own keys before `View.key` does, so a shortcut on
one of them no longer works there. Those are letters, Space, Backspace, Delete, Left, Right, Home and End, and Cmd
with a key that edits, such as Cmd+A or Cmd+Z. Cmd+K, Enter and Escape still work. It compiles.

```blood 0.0.21=pass 0.0.23=test-fails 0.0.26=test-fails
namespace shop
// package.blood: deps: [Dep { name: "ui", source: .Blood, allow_ffi: true, allow_callbacks: ["blood_ui_live_relayout_cb"] }]
// package.blood: ffi: .Some { value: Ffi {} }

pub enum Msg { Next, Typed { change: ui.FieldChange } }

pub struct Shop { nexts: u64 = 0, name: ui.TextField = ui.TextField {} }

fn typed(move change: ui.FieldChange) -> Msg { .Typed { change } }

impl ui.App<Msg> for Shop {
    fn draw(s: Shop, mut v: ui.View<Msg>) {
        v.col("root", ui.Box { gap: 4.0 }, |mut v| {
            v.key(ui.KeyIn.Char { ch: 'j' }, ui.Mods {}, Msg.Next)
            v.key(ui.KeyIn.Space, ui.Mods {}, Msg.Next)
            v.text_field("name", "Name", s.name, ui.FieldSpec {}, typed)
        })
    }
    fn on(mut s: Shop, msg: Msg, mut cmds: ui.Cmds<Msg>) {
        let _ = cmds
        match msg { .Next => { s.nexts += 1 }, .Typed { .. } => {} }
    }
}

test "a letter shortcut works while a field has the keys" {
    let app = Shop {}
    let w = ui.Scene.open<Msg>(64, 400.0, 200.0)
    let sh = ui.FakeShell {}
    let _ = w.step(app, mut sh, ui.OutlineText {})
    w.input(mut app, ui.Input.Key { key: ui.KeyIn.Char { ch: 'j' }, mods: ui.Mods {} })
    assert app.nexts == 1
    w.input(mut app, ui.Input.Focus { id: ui.key("root").child("name") })
    let _ = w.step(app, mut sh, ui.OutlineText {})
    w.input(mut app, ui.Input.Key { key: ui.KeyIn.Char { ch: 'j' }, mods: ui.Mods {} })
    assert app.nexts == 2
    w.input(mut app, ui.Input.Key { key: ui.KeyIn.Space, mods: ui.Mods {} })
    assert app.nexts == 3
}
```

Often this is what you want, because the letter now reaches the field. Then there is nothing to change.

**If the shortcut must work in the field:** add it to the field too, with `View.on_key` right after the field. This
works on every version.

```blood 0.0.21=pass 0.0.23=pass 0.0.26=pass
namespace shop
// package.blood: deps: [Dep { name: "ui", source: .Blood, allow_ffi: true, allow_callbacks: ["blood_ui_live_relayout_cb"] }]
// package.blood: ffi: .Some { value: Ffi {} }

pub enum Msg { Next, Typed { change: ui.FieldChange } }

pub struct Shop { nexts: u64 = 0, name: ui.TextField = ui.TextField {} }

fn typed(move change: ui.FieldChange) -> Msg { .Typed { change } }

impl ui.App<Msg> for Shop {
    fn draw(s: Shop, mut v: ui.View<Msg>) {
        v.col("root", ui.Box { gap: 4.0 }, |mut v| {
            v.key(ui.KeyIn.Char { ch: 'j' }, ui.Mods {}, Msg.Next)
            v.key(ui.KeyIn.Space, ui.Mods {}, Msg.Next)
            v.text_field("name", "Name", s.name, ui.FieldSpec {}, typed)
            v.on_key(ui.KeyIn.Char { ch: 'j' }, ui.Mods {}, Msg.Next)
            v.on_key(ui.KeyIn.Space, ui.Mods {}, Msg.Next)
        })
    }
    fn on(mut s: Shop, msg: Msg, mut cmds: ui.Cmds<Msg>) {
        let _ = cmds
        match msg { .Next => { s.nexts += 1 }, .Typed { .. } => {} }
    }
}

test "a letter shortcut works while a field has the keys" {
    let app = Shop {}
    let w = ui.Scene.open<Msg>(64, 400.0, 200.0)
    let sh = ui.FakeShell {}
    let _ = w.step(app, mut sh, ui.OutlineText {})
    w.input(mut app, ui.Input.Key { key: ui.KeyIn.Char { ch: 'j' }, mods: ui.Mods {} })
    assert app.nexts == 1
    w.input(mut app, ui.Input.Focus { id: ui.key("root").child("name") })
    let _ = w.step(app, mut sh, ui.OutlineText {})
    w.input(mut app, ui.Input.Key { key: ui.KeyIn.Char { ch: 'j' }, mods: ui.Mods {} })
    assert app.nexts == 2
    w.input(mut app, ui.Input.Key { key: ui.KeyIn.Space, mods: ui.Mods {} })
    assert app.nexts == 3
}
```

Bloodbump lists each such shortcut, if the project has a text field.
