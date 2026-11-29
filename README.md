# arm-keyboard

An Armenian phonetic keyboard for iPhone and iPad: Armenian letters on the keys of the Latin letters they sound
like, with taller-feeling touch targets, haptics, digit holds on the top row, and an emoji page. A companion app
walks through enabling it.

## Requirements

- macOS with Xcode 27 (`xcode-select -p` must point at Xcode, not the Command Line Tools)
- XcodeGen: `brew install xcodegen`
- An iPhone or iPad on iOS / iPadOS 17 or later for device testing (free signing with an Apple ID works; builds
  expire after 7 days)

## Commands

| Command | What it does |
|---|---|
| `make generate` | Generate `ArmenianKeyboard.xcodeproj` from `project.yml` |
| `make test` | Core package tests (`swift test`) and simulator tests |
| `make build` | Build for the simulator; fails on warnings from our sources |
| `make lint` / `make format` | Check / apply `swift-format` |
| `make device` | Build and install on the paired iPhone (cable or same Wi-Fi) |
| `make l10n` | Every app string has an Armenian translation |
| `make check-bundle` | The built app carries the keyboard extension with the right identifiers |
| `make snapshots` | Render the keyboard at every real size into `.build/snapshots/` |
| `make help` | All targets |

After `make device`, switch keyboards with the globe key once to load the new build.

## Where things are

- `docs/architecture.md` — modules, a keypress end to end, where state lives, the performance budget
- `docs/decisions/` — why it is built this way
- `docs/superpowers/specs/` and `docs/superpowers/plans/` — product specs and implementation plans, with history
- `docs/acceptance-checklist.md` — the device checklist
- `CLAUDE.md` and `.claude/` — rules and workflows for AI assistants working on this repository
