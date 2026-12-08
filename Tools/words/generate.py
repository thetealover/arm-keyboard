#!/usr/bin/env python3
"""Generate KeyboardExtension/Words/words.txt, the keyboard's built-in Armenian words, most frequent first.

Sources (both CC BY-SA 4.0; see KeyboardExtension/Words/words-LICENSE.txt):
  - Armenian Wikipedia's article dump (hywiki-latest-pages-articles.xml.bz2), counted here: written language.
  - FrequencyWords' OpenSubtitles 2018 list (Tools/words/hy_full.txt): spoken, everyday language, but small and
    noisy, so it only boosts words Wikipedia also has.

Run with `make words` (downloads the dump once), or:
    python3 -I Tools/words/generate.py --wiki DUMP.xml.bz2 --subs Tools/words/hy_full.txt --out FILE

Words are counted by folded form (lowercase, every և as եվ), so և/եվ spellings and capitals merge; each word is
written in its most common spelling, with a capital first letter when most Wikipedia uses away from sentence
starts have one (names).
"""
import argparse
import bz2
import re
import sys
import xml.etree.ElementTree as ET
from collections import Counter, defaultdict

SIZE = 50_000
WIKI_MINIMUM = 5  # Wikipedia uses a word needs; drops typos and subtitle-only junk such as նչ
SUBTITLE_WEIGHT = 3  # everyday words over encyclopedic ones
SUBTITLE_MINIMUM = 3  # subtitle uses below this are noise: the whole list is 24,458 words
SUBTITLE_BOOST_NEEDS = 50  # Wikipedia uses a word needs before subtitles may boost it (keeps subtitle junk low)
ABBREVIATION_LENGTH = 3  # a word this short right before "." is an abbreviation (պր. 1); Armenian ends with ։
CAPITAL_SHARE = 0.6  # a word keeps a capital first letter when this share of Wikipedia uses have one
MIN_FOLDED_LENGTH = 2  # one-letter words are never completions; և (folded եվ) stays
PER_ARTICLE_CAP = 3  # uses of a word counted per article: long lists (asteroids: Սփեյսուոչ ×63,000) don't dominate

LETTERS = "Ա-Ֆա-և"
MARKS = "՚՛՜՞"  # ՚ ՛ ՜ ՞, inside words
WORD = re.compile(f"[{LETTERS}{MARKS}]+")
MARK = re.compile(f"[{MARKS}]")
HAS_LETTER = re.compile(f"[{LETTERS}]")
# Some Wikipedia text puts a look-alike where the Armenian mark belongs (Ի˜նչ, ի’նչ, ի´նչ, ի՝նչ, Ի˚նչ, Ի°նչ);
# between two letters they are marks inside a word, not word breaks.
LOOK_ALIKE_MARK = re.compile(
    f"(?<=[{LETTERS}])[\u02DC\u2019\u00B4\u0027\u0060\u02BC\u055D\u02DA\u00B0](?=[{LETTERS}])")
ABBREVIATION_DOTS = ".\u2024"  # full stop and the one-dot leader some text uses for it
SENTENCE_ENDS = "։:.!?…\u2024\n"
SPACES = " \t"
QUOTES = "«\"'„“‘"  # a word right after an opening quote starts a title or quoted speech: a sentence start
LIST_MARKERS = "*#(["  # skipped when looking back, so a list item's first word starts a line
NUMBER_DASHES = "-–—"
ROMAN = "IVXLCDM"
# Armenian presentation-form ligatures (ﬓ ﬔ ﬕ ﬖ ﬗ), spelled out; not full NFKC, which would also split և.
LIGATURES = str.maketrans({"\uFB13": "մն", "\uFB14": "մե", "\uFB15": "մի", "\uFB16": "վն", "\uFB17": "մխ"})

HEADING = re.compile(r"^=+[^\n]*=+[ \t]*$", re.MULTILINE)
TEMPLATE = re.compile(r"\{\{[^{}]*\}\}")
TABLE = re.compile(r"\{\|.*?\|\}", re.DOTALL)
REF = re.compile(r"<ref[^>]*/>|<ref[^>]*>.*?</ref>", re.DOTALL | re.IGNORECASE)
COMMENT = re.compile(r"<!--.*?-->", re.DOTALL)
FILE_LINK = re.compile(r"\[\[(?:Պատկեր|Ֆայլ|Կատեգորիա|File|Image|Category):[^\[\]]*(?:\[\[[^\]]*\]\][^\[\]]*)*\]\]",
                       re.IGNORECASE)
LINK = re.compile(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]")
EXTERNAL = re.compile(r"\[https?://\S+\s*([^\]]*)\]")
TAG = re.compile(r"<[^>]+>")


def fold(word):
    return word.lower().replace("և", "եվ")


def capitalized(word):
    """First letter capital, in the keyboard's form: և → Եվ (Python would give Եւ)."""
    if not word:
        return word
    return ("Եվ" if word[0] == "և" else word[0].upper()) + word[1:]


def strip_markup(wikitext):
    text = HEADING.sub(" ", wikitext)  # headings are capitalised and repetitive, not running text
    text = COMMENT.sub(" ", text)
    text = REF.sub(" ", text)
    while True:
        stripped = TEMPLATE.sub(" ", text)
        if stripped == text:
            break
        text = stripped
    text = TABLE.sub(" ", text)
    text = FILE_LINK.sub(" ", text)
    text = LINK.sub(r"\1", text)
    text = EXTERNAL.sub(r"\1", text)
    return TAG.sub(" ", text)


def words_and_starts(text):
    """(word, at a sentence start) in order, marks removed. Skips abbreviations (պր.) and number endings
    (1990-ական, XIX-ական)."""
    text = LOOK_ALIKE_MARK.sub("", text.translate(LIGATURES))
    found = []
    for match in WORD.finditer(text):
        word = MARK.sub("", match.group())
        if not HAS_LETTER.search(word):
            continue
        start, end = match.start(), match.end()
        if len(word) <= ABBREVIATION_LENGTH and end < len(text) and text[end] in ABBREVIATION_DOTS:
            continue
        if start >= 2 and text[start - 1] in NUMBER_DASHES and (text[start - 2].isdigit() or text[start - 2] in ROMAN):
            continue
        i = start - 1
        while i >= 0 and text[i] in SPACES + LIST_MARKERS:
            i -= 1
        found.append((word, i < 0 or text[i] in SENTENCE_ENDS + QUOTES))
    return found


def words_in(text):
    return [word for word, _ in words_and_starts(text)]


class Counts:
    """Per folded word: total uses, uses of each lowercased spelling, and, away from sentence starts (where a
    capital says nothing about names), how many uses there were and how many had a capital first letter."""

    def __init__(self):
        self.total = Counter()
        self.informative = Counter()
        self.capitalised = Counter()
        self.spellings = defaultdict(Counter)

    def add(self, word, times=1, sentence_start=False):
        key = fold(word)
        self.total[key] += times
        self.spellings[key][word.lower()] += times
        if not sentence_start:
            self.informative[key] += times
            if word[:1].isupper():
                self.capitalised[key] += times


def count_text(counts, text, cap=None):
    """Adds the words of one text; with `cap`, at most that many uses of each word."""
    seen = Counter()
    for word, at_start in words_and_starts(text):
        key = fold(word)
        if cap is not None and seen[key] >= cap:
            continue
        seen[key] += 1
        counts.add(word, sentence_start=at_start)


def _local(tag):
    return tag.rsplit("}", 1)[-1]


def count_wikipedia(path):
    counts = Counts()
    pages = 0
    root = None
    for event, element in ET.iterparse(bz2.open(path, "rb"), events=("start", "end")):
        if root is None:
            root = element
        if event != "end" or _local(element.tag) != "page":
            continue
        namespace, redirect, text = None, False, ""
        for child in element.iter():
            name = _local(child.tag)
            if name == "ns":
                namespace = (child.text or "").strip()
            elif name == "redirect":
                redirect = True
            elif name == "text":
                text = child.text or ""
        if namespace == "0" and not redirect:
            count_text(counts, strip_markup(text), cap=PER_ARTICLE_CAP)
            pages += 1
            if pages % 10_000 == 0:
                print(f"{pages} articles, {len(counts.total)} distinct words", file=sys.stderr)
        root.clear()
    return counts


def read_frequency_words(path):
    counts = Counts()
    with open(path, encoding="utf-8") as f:
        for line in f:
            parts = line.split()
            if len(parts) == 2 and parts[1].isdigit() and HAS_LETTER.search(parts[0]):
                counts.add(MARK.sub("", parts[0]), int(parts[1]))
    return counts


def build(wiki, subs, size):
    wiki_total = sum(wiki.total.values()) or 1
    subs_total = sum(subs.total.values()) or 1
    scored = []
    for key, uses in wiki.total.items():
        if uses < WIKI_MINIMUM or len(key) < MIN_FOLDED_LENGTH:
            continue
        informative = wiki.informative[key]
        name = informative > 0 and wiki.capitalised[key] >= CAPITAL_SHARE * informative
        # Subtitles boost everyday words, not names: film names (Ռոմեո) would crowd the top.
        boosted = subs.total[key] >= SUBTITLE_MINIMUM and uses >= SUBTITLE_BOOST_NEEDS and not name
        spoken = subs.total[key] if boosted else 0
        score = uses / wiki_total * 1e6 + SUBTITLE_WEIGHT * spoken / subs_total * 1e6
        spelling = (wiki.spellings[key] + subs.spellings[key]).most_common(1)[0][0]
        if name:
            spelling = capitalized(spelling)
        scored.append((-score, key, spelling))
    scored.sort()
    return [spelling for _, _, spelling in scored[:size]]


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--wiki", required=True, help="hywiki-latest-pages-articles.xml.bz2")
    parser.add_argument("--subs", required=True, help="FrequencyWords hy_full.txt")
    parser.add_argument("--out", required=True)
    parser.add_argument("--size", type=int, default=SIZE)
    args = parser.parse_args(argv)
    words = build(count_wikipedia(args.wiki), read_frequency_words(args.subs), args.size)
    with open(args.out, "w", encoding="utf-8") as f:
        f.write("".join(word + "\n" for word in words))
    print(f"{len(words)} words written to {args.out}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
