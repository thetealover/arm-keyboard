# 0005. A header strip above the top row for pop-ups

Date: 2026-11-27 · Status: accepted

## Context

A keyboard extension cannot draw above its own bounds, so pop-ups for the top row had to go beside the key, where the thumb covered them. Apple's keyboard and other keyboards keep a strip above the keys. Source: `docs/superpowers/specs/2026-11-27-keyboard-revisions-design.md`, Changes from the second device check.

## Decision

A 32 pt strip above the top row (top margin 40 pt). Top-row pop-ups and menus are compact tiles inside the strip; other rows pop up above their key. The owner chose this over a more compact keyboard.

## Consequences

The keyboard is 282 pt tall in iPhone portrait. The strip is where word suggestions will go later.
