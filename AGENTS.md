# Engineering Conventions

Shared conventions first; the repo's own map, invariants, and gotchas follow below (CLAUDE.md stays a thin pointer here).
When this file and an enforcing hook disagree, the hook wins — fix whichever is wrong in the same commit.

## First principles

1. Code self-describes through naming and structure; a comment or docstring earns its place only when it adds what the code cannot say — the why, a non-obvious constraint — and then it is one line, dense, and evergreen.
   Never narrate what the code does, the change you made, or its correctness; a comment that restates the code means delete the comment or rename the code.
2. Never use emojis in generated code.
3. Do not generate markdown files unless instructed to do so.
4. Prose in Markdown is one sentence per line — never hard-wrap.
   Single newlines render as spaces, so this is invisible to readers while keeping diffs and blame line-precise.
   (Tables, code blocks, and list items stay one line each.)

## The gate

- `make check` is the gate: lint + format check + typecheck + tests. The pre-commit hook runs it and remembers the tree that passed, so the same gate is never paid for twice.
- `make fmt` auto-fixes what the gate would flag.
- `make dev` once on a fresh clone: installs dependencies and wires the git hooks; dormant until then.
- The pre-commit hook runs the secret scan and the gate, cached by tree hash; CI still runs the gate.
  `SKIP_GATE=1 git commit` skips the gate alone, for a commit whose one failing case was fixed and re-run on its own; never `--no-verify`, which drops the secret scan and the message check too.
  A `Makefile` that defines `check-staged` gets that instead: nothing for a commit that stages nothing a check reads, and otherwise lint and types in full, and only the tests the staged change reaches.
- The gate is incremental: every tool whose cache cannot pass a failing check caches (eslint, tsc, cspell); Prettier runs uncached because its cache has cleared unformatted files that a cold CI then rejected. A warm no-change gate should cost seconds; treat a slow warm gate as a defect.
- Where CI exists, it runs exactly `make check` — local and CI cannot drift.

## Tests

- Load the `testing` skill before choosing, writing, changing or running tests; it owns the admission bar and the cost rules.
- A change starts from zero new tests and keeps one only for a named consequential mistake no existing test catches, its expected value taken from the contract, never from the code or a stub.
- No vacuous tests: no echo of a constant, a stub's response or the implementation, no test of a library alone, no assertion that cannot fail; a missing test beats one of these.
- Each test lives in a module whose suffix names its layer and opens with `Input: ... Output: ...` and a `Catches:` line naming the mistake it catches.
- Run the smallest set a change reaches: one file while iterating, then the commit, whose hook runs the staged change's tests; the whole gate is CI's, or one run before landing where there is no CI; never rerun a passing gate on an unchanged tree.
- Every test stays within one second measured cold (`make budget`); whole-suite and matrix runs live in `_sweep` modules, outside the gate.

## Commit messages

- Format: `<type>(<scope>): Sentence case ending with period.` — subject only, no trailers.
  Some repos drop the scope; `.githooks/commit-msg` is the source of truth for exact types and scopes.
- Base types: feat, fix, docs, chore, clean, revert. Repos may extend.
- Backtick code identifiers and filenames in the subject.
- One logical change per commit (one fix, one feature, one phase); a snapshot or doc truth-keeping edit rides the commit that caused it.
- For a bug fix, land the failing test with the fix.
- Commit locally and stop: nothing is pushed before the operator reviews it, unless they say otherwise in the session.
- Parallel work lands on the default branch by rebase and fast-forward, never a merge commit.

## This repository

Panoptic is a macOS menu bar system monitor: a status item opens a pane with one row per module (CPU, GPU, memory, disk I/O, storage, network, battery), and each row opens that module's breakdown.

- Work lands directly on `main`: the project is single-threaded, so no feature branches or worktrees.
- The code map is the Layout table in `README.md`; a file that moves or appears changes that table in the same commit.
- `Sources/PanopticCore` reads the system and holds everything testable: counter arithmetic, the config file, formatting. It imports no UI framework, and stays flat because a dozen files need no folders.
- `Sources/Panoptic` is the SwiftUI app, in folders by role: `Monitor` samples on a timer and keeps history, the views only render it.
- Dependencies in the app point one way, `App` → `Pane` → `State` → `MenuBar` and `System`; anything both `State` and `Pane` need sits at the top level beside them.
- One file holds one concept and is named for it; a file named for a pattern, such as components or helpers, is a sign it should be split.
- The menu bar label is one image drawn by `MenuBarImage`; its width must depend on the configuration only, never on a reading, or the status item shifts as figures change.
- Settings persist to `~/Library/Application Support/Panoptic/config.json`; the decoder accepts partial and hand-edited files, so a new setting needs a default there rather than a migration.
- `history.plist` beside it holds a week of chart history: one-minute averages for a day, quarter-hour averages for seven.
- Notifications and launch at login need the app bundle; both are inert under `swift run`, so exercise them from the installed copy.
- `StatusItemController` owns the status item and the pane window, for clicks and the global shortcut alike. SwiftUI's menu bar scene is deliberately not used: its window cannot be opened from code, ignores synthetic clicks, and does not shrink back to its content, which left the pane floating below the menu bar.
- The app declares no SwiftUI scene at all and runs `NSApplication` from `Entry`: a placeholder settings scene opened an empty window on launch.
- The pane window is borderless and pinned by its top edge; a titled window adds a title bar inset above the content.
- The pane window never resizes: it is a transparent canvas as tall as the screen allows, and `PaneCanvas` grows and shrinks the pane inside it on the same animation as the page change. Resizing the window per page made the height jump mid-slide, so the pane also draws its own shadow and the panel closes on a click in its empty part.
- A new module is a case in `ModuleID`, a field in `Snapshot`, a reader, and a detail view; the compiler's exhaustive switches name every other place.
- `make run` starts the app, `make snapshot` prints one reading of every module as JSON, `make app` assembles `dist/Panoptic.app`, `make install` copies it to `/Applications` and starts it.
- `make preview` renders every pane page and the menu bar image to `dist/preview` as PNG files: the way to check layout from a session that cannot capture the screen. Native controls draw as placeholders there.
- The app icon is drawn by `AppIcon` and compiled into the bundle by `make app`; no artwork is checked in, so change the icon in code.
- The installed binary also takes `--login-item on|off` to switch launch at login without opening the pane.
- Strictness lives in two files: `Package.swift` turns every compiler warning into an error and enables the upcoming language rules for all targets, and `.swift-format` holds the lint rules. Tighten either there, never per file.
- The two documentation lint rules stay off: they require a comment on every public declaration, which the first principle above forbids.
- With imports internal by default, a file whose public API exposes a type from another module imports that module with `public import`.
- The package builds with the command line tools alone, which ship no SwiftUI macro plugin: `@State` does not compile there, so view state lives in `@Observable` objects.
