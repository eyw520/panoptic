# Panoptic

A configurable macOS menu bar system monitor: small live charts in the menu bar, and a pane that breaks each one down.

## What it shows

Each module is a chart in the menu bar and a row in the pane; clicking a row opens its breakdown.

| Module | Breakdown |
| --- | --- |
| CPU | User, system and idle load, load average, a bar per core, top apps by CPU |
| GPU | Utilisation, renderer and tiler load, memory in use |
| Memory | App, wired, compressed, cached and free memory, pressure, swap, top apps by memory |
| Disk I/O | Read and write rates, per-disk rates and totals since boot |
| Storage | Used, available and total capacity of every mounted volume |
| Network | Download and upload rates, top apps by traffic, per-interface rates and totals |
| Battery | Charge, state, time remaining, power draw, health, cycle count, connected device levels |

Process lists are grouped by the app that owns each process, so a browser's helpers count as one row.
Right-click a row to quit or force quit it.

## Install

Panoptic needs macOS 14 or later and a Swift 6.2 or later toolchain; the command line tools are enough.

```sh
make install
```

This builds a release, copies `Panoptic.app` to `/Applications` and starts it.

## Configure

Open the pane and click the gear.

- **Modules**: show or hide each module in the pane, choose whether the menu bar draws its chart, its value or both, drag modules into order, and click a module's icon to change its colour.
- **Menu Bar**: pick a layout, choose per module whether the dense layout draws a chart or a gauge, pick filled or bar charts, set the chart width, and hide the captions.
  Dense, the default, fits every module in about a third of the width of Charts: a narrow bare chart for readings that move fast, a thin gauge for those that drift, and one row of small labels underneath.
  Charts draws a wide chart per module with its caption beside it, and Gauges one thin gauge per module.
- **Alerts**: get a notification when CPU, memory or storage stays above a threshold, or the battery drops below one.
- **General**: launch at login, a global shortcut that opens the pane, the refresh interval, history length, number of top processes, and byte units.

Settings are stored in `~/Library/Application Support/Panoptic/config.json`.
The file can be edited by hand and reloaded from the General tab; missing keys fall back to their defaults.
Chart history for the last week is kept beside it in `history.plist`.

## Develop

| Command | Does |
| --- | --- |
| `make dev` | Wires the git hooks and builds, once after cloning |
| `make run` | Runs the app from the build directory |
| `make check` | Lint, typecheck and tests: the gate the pre-commit hook runs |
| `make lint` | Formatting and lint rules from `.swift-format` |
| `make typecheck` | Compiles every target with warnings as errors |
| `make test` | Runs the tests |
| `make fmt` | Formats the sources |
| `make snapshot` | Prints one reading of every module as JSON |
| `make preview` | Renders every pane page and menu bar variant to `dist/preview` as PNG files |
| `make app` | Assembles `dist/Panoptic.app` |

## Layout

`Sources/PanopticCore` reads the system and holds the logic that is tested; it imports no UI framework.
`Sources/Panoptic` is the app, and depends on the core in one direction only.

| Path | Holds |
| --- | --- |
| `PanopticCore/Snapshot.swift`, `Counters.swift` | What one reading of the machine contains, and the arithmetic that turns raw counters into loads and rates |
| `PanopticCore/SystemSampler.swift`, `SystemReaders.swift`, `PowerReaders.swift` | The sampler and the system calls behind it: CPU, memory, disks, interfaces and volumes, then GPU and batteries |
| `PanopticCore/ProcessSampler.swift`, `ProcessGroups.swift` | The process list, and its grouping by owning app |
| `PanopticCore/Config.swift`, `HotKeySpec.swift` | The settings file and its lenient decoding, and the shortcut syntax |
| `PanopticCore/HistoryStore.swift`, `Alerts.swift`, `Formatting.swift` | A week of chart history, alert rules and their firing logic, and number formatting |
| `Panoptic/App` | The entry point with its command line flags, and the controller that owns the status item and the pane window |
| `Panoptic/State` | `Monitor`, which samples on a timer and keeps history, and the store that persists settings |
| `Panoptic/MenuBar` | The single image the status item shows, and the items it is drawn from |
| `Panoptic/Pane` | The pane: navigation, the overview, each module's detail page, `Settings` with one file per tab, and the shared `Parts` |
| `Panoptic/System` | The global shortcut, launch at login and notifications |
| `Panoptic/Tooling` | Renderers that run from the command line: the layout previews and the app icon |
| `Panoptic/ModuleAppearance.swift` | Each module's title, symbol and colour, shared by the state and the pane |

The arrows run `App` → `Pane` → `State` → `MenuBar` and `System`.

Notifications and launch at login only work from the installed app bundle, not from `make run`.
Conventions for contributors are in `AGENTS.md`.
