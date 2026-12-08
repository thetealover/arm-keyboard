# 0010. Learned words kept on the phone, session-only without Full Access

Date: 2026-12-08 · Status: accepted

## Context

Word suggestions (`docs/superpowers/specs/2026-12-08-word-suggestions-design.md`) are only good if the keyboard
learns the words its user types: names, slang, personal vocabulary. That means storing typed words, against the
"nothing typed is stored" promise (`0004`). The owner chose to learn them, on the phone only. iOS offers a
third-party keyboard no Armenian word data, so learning and a shipped list are the only sources.

## Decision

`LearnedWords` keeps single words only, never sentences, word order or timestamps:

- At most 5,000 learned words with a use count and a recency counter.
- At most 1,000 candidates: words not in the built-in list, seen fewer than 3 times, never suggested.
- Only words of 2 or more Armenian letters. Nothing from fields that switch off autocorrection or spell checking.
- Nothing while "Word suggestions" or "Remember my words" is off. Turning "Remember my words" off, or
  "Forget learned words", deletes the store.

`LearnedWordsSession` loads when the keyboard appears and saves after every 10 finished words and when it
disappears. When the store keeps nothing (Full Access off), it keeps a session-only copy, as `EmojiSession` does
(`0007`).

## Consequences

Without Full Access, learned words last only until the keyboard closes; suggestions from the built-in list still
work. The privacy note in the app names learned words alongside recent emoji. Next-word prediction would need
word pairs, which reveal more than single words: it needs its own decision.
