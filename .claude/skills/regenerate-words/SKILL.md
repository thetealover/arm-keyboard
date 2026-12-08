---
name: regenerate-words
description: Regenerate the keyboard's built-in word list (KeyboardExtension/Words/words.txt) from a fresh Armenian Wikipedia dump, or after tuning the generator's weights — and check the result before shipping it.
---
# Regenerate the word list

1. To tune, change the constants at the top of `Tools/words/generate.py` (size, Wikipedia minimum, subtitle
   weight, capital share) and add or adjust a test in `Tools/words/test_generate.py`; run
   `python3 -I Tools/words/test_generate.py`.
2. For a fresh dump, delete `.build/words/hywiki-latest-pages-articles.xml.bz2`. `make words` downloads it again
   (~612 MB) when missing, then rewrites `KeyboardExtension/Words/words.txt` (tens of minutes). Never edit that
   file by hand.
3. Look at the result: `wc -l`, `head -50` and `tail -50` of the list. Watch for markup leaking through (template
   or parameter names), Latin-looking junk, and broken words. Fix the generator with a test, not the list.
4. Update the dump date in `KeyboardExtension/Words/words-LICENSE.txt`.
5. `make test` (`theShippedListIsTheRealOne` checks the size and a few known words), then the `device-install`
   skill and let the owner type with it.
