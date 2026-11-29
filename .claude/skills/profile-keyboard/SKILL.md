---
name: profile-keyboard
description: Measure the keyboard's speed on the owner's iPhone with Time Profiler — when typing feels laggy, after changing touch handling or drawing, or to check a performance budget.
---
# Profile the keyboard on the device

Measures main-thread work in the keyboard extension while the owner types. The trace holds function and process
names only, never typed text.

1. Install the build to measure (`device-install` skill) and ask the owner to open the keyboard in an app
   (Notes is fine) with Armenian Phonetic showing.
2. Ask the owner to reply "ready" and then type (or use the page being measured) continuously for 30 seconds.
3. On "ready", record and export (pick a scratch folder outside the repository):
   `"${CLAUDE_SKILL_DIR}/scripts/record.sh" <scratch-dir>` — prints the path of `time-profile.xml`.
   (`make profile OUT=<scratch-dir>` runs steps 3 and 4 in one go.)
4. Summarise: `python3 -I "${CLAUDE_SKILL_DIR}/scripts/bursts.py" <scratch-dir>/time-profile.xml`
   and, for where the time goes, `python3 -I "${CLAUDE_SKILL_DIR}/scripts/hotspots.py" <scratch-dir>/time-profile.xml`.
5. Judge against the budget on the iPhone 15 Pro: median burst ≤ 2 ms typing and ≤ 5 ms on the emoji page;
   none over 16 ms except one-off page switches. Very few samples (tens of ms) means the owner was not
   interacting during the recording — ask, don't conclude.
6. Delete the trace and export afterwards; report the numbers, before and after if comparing.

If hotspots.py shows no names from our code, the trace was not symbolicated for our binary; bursts.py still
works because it only needs timings.
