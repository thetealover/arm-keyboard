# 0004. No third-party dependencies, no network, nothing typed stored

Date: 2026-11-27 · Status: accepted

## Context

A keyboard sees everything a person types. iOS shows a privacy warning for Full Access; the owner wants the keyboard to deserve trust and to pass App Store review without rework.

## Decision

No third-party code in any target, no network code, no logging (`print`, `os_log`, `Logger`), public APIs only. Nothing typed is stored, except the capped emoji memory (`0007`). Dev tools are limited to the Swift toolchain, XcodeGen and Python scripts.

## Consequences

Some features cost more to build (our own emoji page, our own word suggestions). Privacy promises in the app are
literally true. The two exceptions to "nothing typed is stored" are recent emoji (`0007`) and learned words
(`0010`), both kept only on the phone.
