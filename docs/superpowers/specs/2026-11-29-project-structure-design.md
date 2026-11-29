# Project Structure, Conventions and AI Setup — Design

Date: 2026-11-29
Status: approved by the owner on 2026-11-29 ("create a plan with the actions", CI and branching excluded)

## Intent

The owner is a Java backend engineer and this is their first iOS project. The keyboard works and is on device; the goal now is a codebase that follows iOS/Swift conventions, is easy to change safely, and carries its rules for AI assistants in the repository rather than in conversation history.

## Goals

- **One test command.** Every test runs through one documented command; no host-side workaround scripts.
- **Conventional layout.** Folder names match target names, and tests sit next to the code they test.
- **Small, focused files** and a shared style, with no file doing touch routing, timers and drawing at once.
- **Testable keyboard behaviour.** The keyboard's behaviour against the host text field is testable without UIKit.
- **Identifiers defined once.**
- **Swift 6 language mode**, with compiler-checked data-race safety.
- **Formatting enforced by a tool** that ships with Swift.
- **Recorded reasons.** The architecture and the main decisions are written down where a newcomer finds them.
- **AI rules in the repo.** `CLAUDE.md` files, project skills for the repeated device workflows, and settings (permission allowlist and guard hooks) are committed.

## Non-goals

- CI and branching conventions (excluded by the owner for now).
- Any change to keyboard or app behaviour. Every step is behaviour-preserving; the owner's device check at the end confirms it.
- Third-party dependencies, including dev tools that are not part of the Swift toolchain.

## Approaches

- **A. Incremental, behaviour-preserving steps with tests green after each — chosen.** Each step is small enough to review and revert.
- B. Recreate the project from a template and port code across. Rejected: loses history and risks behaviour drift.
- C. Only add docs and AI rules, leaving the code as is. Rejected: the owner asked for the structure to be done "the proper way" first.

## Decisions

Approved by the owner; numbering as proposed:

1. `TouchTracker` moves into `KeyboardCore` (it is UIKit-free). Its tests run with `swift test`, and `scripts/test-tracker.sh` is removed.
2. **Layout:** `ArmenianKeyboard/` (app), `KeyboardExtension/`, `KeyboardExtensionTests/` (the render and re-entrancy tests), and `Packages/KeyboardCore/Sources/KeyboardCore/{Layout,Typing,Geometry,Touch,Emoji,Settings}/` with tests mirroring those folders.
3. **Splitting large files:**
   - `KeyboardView` splits into touch handling, drawing, and a shared `KeyboardStyle` (colours, fonts, radii) that `EmojiView` also uses.
   - `EmojiView` splits into grid, bottom bar, tone strip and cell.
4. **The controller's logic moves into `KeyboardSession` in `KeyboardCore`,** which talks to the host field through a `TextProxy` protocol.
   - The extension adapts `UITextDocumentProxy` to that protocol.
   - The controller keeps only view wiring and the system calls (next keyboard, dismiss, input-mode list).
5. **Identifiers live in `Config/Identifiers.xcconfig`:** bundle-ID prefix, App Group, team.
   - Entitlements and bundle IDs expand them.
   - `SharedSettings` reads the App Group from an `AppGroupIdentifier` Info.plist key at runtime.
   - The built values must stay exactly as they are today, so the owner's installed keyboard and settings carry over.
6. **Swift 6 language mode** for the package and both targets, with zero warnings.
7. **App settings:** one `@Observable` `AppSettings`, injected through the SwiftUI environment. No view creates `SharedSettings()` inline.
8. **Formatting:** `swift-format`, from the toolchain, with a committed `.swift-format`. `make lint` checks it, and the generated `EmojiData.swift` is excluded.
9. **A `Makefile` as the single entry point:** `generate`, `test`, `build`, `device`, `lint`, `format`, `l10n`, `profile`.
10. **Docs:** `docs/architecture.md` and short decision records in `docs/decisions/`.
11. **AI setup:**
    - a root `CLAUDE.md`, plus path-scoped rules in `.claude/rules/` for the extension, the core package and the app (each loads when Claude touches a matching file);
    - project skills: `device-install`, `profile-keyboard`, `device-screenshot`, `regenerate-emoji`, `change-layout`;
    - `.claude/settings.json` with a permission allowlist for the build and test commands, deny rules and a hook that block edits to generated files (`*.xcodeproj`, `*.entitlements`, `EmojiData.swift`), and a hook that formats edited Swift files. Hook scripts use Python (part of macOS), not `jq`.

## Constraints

- All existing constraints stand: iOS 17 minimum, public APIs only, no network, no logging, nothing typed stored except the capped emoji memory, `KeyboardCore` without UIKit or SwiftUI.
- Bundle IDs, App Group and team must come out byte-identical after the move to xcconfig.
- Git history of moved files is kept (`git mv`).

## Left to the builder

- Exact `swift-format` rule choices beyond the defaults (indent 4, line length 120).
- The exact split points inside the large files, following the responsibilities above.
- The wording of the docs and `CLAUDE.md` files, kept short.
