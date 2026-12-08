# Walkthrough Redesign — Design

Date: 2026-11-29
Amends: the walkthrough in `2026-11-27-keyboard-revisions-design.md` (Task 7 of that plan) — flow and wording stay, the look changes.

## Intent

The first-launch walkthrough works but looks like stock settings screens. The owner wants a presentable first impression. A throwaway spike (branch `spike/walkthrough`, screenshots in `.build/walkthrough-spike/`) was shown and approved by the owner ("looks good").

## Decided by the owner

- The spike's direction, as shown: apricot accent; per step a large symbol in a soft tinted circle, big bold title, one-line subtitle; numbered step cards; status pills; page dots; one full-width primary button with Back / Open Settings / Skip as text links; swipe between steps; Welcome shows the keyboard preview typing «Բարև» on a loop with three short feature rows.

## Approaches

- **A. Rebuild the spike properly — chosen** (owner approved the spike's look).
- B. Polish the stock screens only (spacing, larger buttons). Rejected: the owner asked for presentable, and the spike was preferred.
- C. Custom illustrations. Rejected: the app has no image assets (rule in `.claude/rules/app.md`); SF Symbols and the drawn keyboard preview carry the visuals.

## Design

- Same four steps, same logic: Welcome, Add the keyboard, Allow Full Access (optional, Skip), Try it (field focuses, ticks refresh, Done sets `onboardingCompleted`). The same view serves "Show setup guide" from Home.
- Copy is the spike's (English below); Armenian translations for every string in `ArmenianKeyboard/Localizable.xcstrings` (builder writes them in plain reformed orthography; `make l10n` must pass). Steps' system names ("Settings", "Keyboards", "Allow Full Access") stay as iOS shows them.
- The accent (`Color.apricot`, sRGB 0.95 / 0.53 / 0.18) lives in `ArmenianKeyboard/Style/` and is the app-wide tint, so Home and Settings buttons match (builder's call, for consistency).
- Building blocks are small views in their own files under `ArmenianKeyboard/Onboarding/` (page scaffold, hero, feature row, step card, status pill, typing demo).
- The spike's `-WalkthroughStep` launch argument is dropped; screenshots of each step for review come from a SwiftUI preview or by tapping through.
- Must hold: light and dark; English and Armenian (Armenian strings are longer); the smallest available iPhone simulator (iPhone 17e) with no content hidden under the bottom bar (content scrolls; bar stays fixed); Dynamic Type up to Accessibility sizes scrolls rather than clips; VoiceOver reads each step's title first and the typing demo is hidden from it.

## Left to the builder

Exact spacing, font weights and animation timing, close to the spike.

## To verify

Simulator screenshots of all steps in light/dark × en/hy on iPhone 18 Pro and iPhone 17e; then the owner's device check (Show setup guide).

## Changes from the owner's colour request (2026-12-08)

- The apricot accent is gone. The app uses the system tint (`Color.accentColor`, blue, which adapts to dark mode
  and Increase Contrast) wherever apricot was: buttons and links, symbols, step numbers, page dots, the top wash
  and the pressed key in the typing demo. iOS has no user-chosen accent colour, so the system default is the
  closest thing. Home's orange "!" stays: it is the system warning colour, not the accent.
