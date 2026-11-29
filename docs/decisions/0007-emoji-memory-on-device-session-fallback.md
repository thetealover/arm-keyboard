# 0007. Recent emoji kept on the phone, session-only without Full Access

Date: 2026-11-27 · Status: accepted

## Context

Frequently Used means remembering which emoji were typed, against the "nothing typed is stored" promise. The owner chose to keep it, on the phone only. On device, the keyboard cannot write to the App Group without Full Access.

## Decision

At most 30 base emoji with use counts and 30 tone choices, no timestamps (`EmojiMemory`), stored while "Remember recent emoji" is on; turning it off deletes them. `EmojiSession` writes, reads back, and keeps a session-only copy when the store keeps nothing.

## Consequences

With Full Access off, Frequently Used lasts only until the keyboard closes. The privacy note in the app names the exception.
