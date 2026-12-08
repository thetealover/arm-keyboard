---
name: regenerate-words
description: Regenerate the keyboard's built-in word list (KeyboardExtension/Words/words.txt) from a fresh Armenian Wikipedia dump, or after tuning the generator's weights — and check the result before shipping it.
---
# Regenerate the word list

1. To tune, change the constants at the top of `Tools/words/generate.py` (size, Wikipedia minimum, subtitle
   weight, capital share) and add or adjust a test in `Tools/words/test_generate.py`; run
   `python3 -I Tools/words/test_generate.py`.
2. For a fresh dump, delete `.build/words/hywiki-latest-pages-articles.xml.bz2`. `make words` downloads it again
   (~612 MB) when missing, counts it (~6 minutes; the counts are cached in `.build/words/counts.pickle`, so a
   rerun after changing only `build`'s weights takes seconds — bump `COUNT_VERSION` when counting rules change),
   then rewrites `KeyboardExtension/Words/words.txt`. Never edit that file by hand.
3. Look at the result. `make words` prints what the bar would offer after about 50 common prefixes: check that
   everyday words lead, names and acronyms keep their capitals and common nouns don't, and no single film's or bot
   article's words crowd in. Also `head -50` and `tail -50` of the list, for markup leaking through and broken
   words. Fix the generator with a test, not the list.
4. Update the dump date in `KeyboardExtension/Words/words-LICENSE.txt`.
5. `make test` (`theShippedListIsTheRealOne` checks the size and a few known words), then the `device-install`
   skill and let the owner type with it.
