---
name: device-screenshot
description: Take a screenshot of only the keyboard area on the owner's iPhone, to see a visual problem they describe. Run only when the owner asks for it.
disable-model-invocation: true
---
# Screenshot the keyboard on the owner's iPhone

The phone's screen can show private messages. Capture only the keyboard band and never look at a full screenshot.

1. Ask the owner to open an **empty** note with Armenian Phonetic showing (and to hold the key in question, if
   the problem is a pop-up or menu), then reply "ready".
2. Run `"${CLAUDE_SKILL_DIR}/scripts/capture.sh" <scratch-dir> <offset-px> <height-px>`. On an iPhone 15 Pro
   (1179×2556 px) the keyboard's top strip starts around y = 1480 px in portrait; the whole keyboard fits in
   offset 1480, height 1000. The script deletes the full image immediately and refuses to keep a crop of the
   wrong height.
3. View only the printed crop. If it shows anything other than the keyboard (a message field is fine), delete it
   without describing it, tell the owner, and recapture with a lower offset.
4. Delete the crop when done.

Installing a new build closes our keyboard, so a capture right after `make device` shows another keyboard: ask
the owner to switch back first.
