#!/usr/bin/env python3
"""Generate KeyboardExtension/Words/words.txt, the keyboard's built-in Armenian words, most frequent first.

Sources (both CC BY-SA 4.0; see KeyboardExtension/Words/words-LICENSE.txt):
  - Armenian Wikipedia's article dump (hywiki-latest-pages-articles.xml.bz2), counted here: written language.
  - FrequencyWords' OpenSubtitles 2018 list (Tools/words/hy_full.txt): spoken, everyday language, but small (24,458
    words) and noisy, so it only boosts words Wikipedia also has, and never by more than a multiple of their
    Wikipedia score.

Run with `make words` (downloads the dump once, caches its counts), or:
    python3 -I Tools/words/generate.py --wiki DUMP.xml.bz2 --subs Tools/words/hy_full.txt --out FILE

Words are counted by folded form (lowercase, every և as եվ), so և/եվ spellings and capitals merge; each word is
written in its most common spelling. A word is written with a capital first letter when it is a name (90 % of its
Wikipedia uses that say anything about capitals have one), and all in capitals when it is mostly an acronym (ԱՄՆ).
"""
import argparse
import bz2
import os
import pickle
import re
import sys
import xml.etree.ElementTree as ET
from collections import Counter, defaultdict

SIZE = 50_000
WIKI_MINIMUM = 5  # Wikipedia uses a word needs; drops typos and subtitle-only junk such as նչ
SUBTITLE_WEIGHT = 3  # everyday words over encyclopedic ones
SUBTITLE_MINIMUM = 3  # subtitle uses below this are noise
SUBTITLE_BOOST_NEEDS = 50  # Wikipedia uses a word needs before subtitles may boost it
SUBTITLE_BOOST_CAP = 100  # the boost is at most this many times the word's Wikipedia score (one film's words: փոկի)
ABBREVIATION_LENGTH = 3  # a word this short right before "." is an abbreviation (պր. 1); Armenian ends with ։
CAPITAL_SHARE = 0.9  # share of informative Wikipedia uses with a capital that makes a word a name
ACRONYM_SHARE = 0.9  # share of all uses in capitals that makes a word an acronym (ԱՄՆ)
MIN_FOLDED_LENGTH = 2  # one-letter words are never completions; և (folded եվ) stays
PER_ARTICLE_CAP = 3  # uses of a word counted per article: long lists (asteroids: Սփեյսուոչ ×63,000) don't dominate
MIN_ARTICLE_WORDS = 150  # shorter articles are mostly bot-written stubs (villages, asteroids)
COUNT_VERSION = 3  # bump when counting rules change, so a cached count is not reused

LETTERS = "Ա-Ֆա-և"
LOWER = "ա-և"
MARKS = "՚՛՜՞"  # ՚ ՛ ՜ ՞, inside words
WORD = re.compile(f"[{LETTERS}{MARKS}]+")
MARK = re.compile(f"[{MARKS}]")
HAS_LETTER = re.compile(f"[{LETTERS}]")
LOWER_LETTER = re.compile(f"[{LOWER}]")
# Look-alikes some Wikipedia text puts where the Armenian mark belongs (Ի˜նչ, ի’նչ, ի´նչ, Ի˚նչ, Ի°նչ): between two
# letters they are marks inside a word. The Armenian comma only after a single letter (ի՝նչ): elsewhere
# (թվում՝միջազգային) it is a comma missing its space.
LOOK_ALIKE_MARK = re.compile(f"(?<=[{LETTERS}])[˜’´˚°](?=[{LETTERS}])")
COMMA_AS_MARK = re.compile(f"(?<![{LETTERS}])([{LETTERS}])՝(?=[{LETTERS}])")
# Classical spelling ե+ւ is the ligature և of reformed spelling (Երեւան → Երևան); reformed text never has ե+ւ.
CLASSICAL_EV = [("եւ", "և"), ("Եւ", "Եվ"), ("ԵՒ", "ԵՎ")]
ABBREVIATION_DOTS = ".․"  # full stop and the one-dot leader some text uses for it
SENTENCE_ENDS = "։:.!?…․\n"
SPACES = " \t"
QUOTES = "«\"'„“‘"  # a word right after an opening quote starts a title or quoted speech: a sentence start
LIST_MARKERS = "*#(["  # skipped when looking back, so a list item's first word starts a line
HYPHENS = "-‐‑֊–—"  # hyphen, non-breaking hyphen, Armenian hyphen ֊, dashes
# Armenian presentation-form ligatures (ﬓ ﬔ ﬕ ﬖ ﬗ), spelled out; not full NFKC, which would also split և.
LIGATURES = str.maketrans({"ﬓ": "մն", "ﬔ": "մե", "ﬕ": "մի", "ﬖ": "վն", "ﬗ": "մխ"})

REFERENCES = re.compile(
    r"^=+\s*(?:Ծանոթագրություններ|Աղբյուրներ|Գրականություն|Արտաքին հղումներ|Տես նաև)\s*=+", re.MULTILINE)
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

# Prefixes the preview shows, to judge a list at a glance: what the bar would offer after these letters.
PREVIEW_PREFIXES = ["բա", "բար", "շն", "նե", "ինչ", "որտ", "եր", "երե", "հայ", "սի", "սիր", "լա", "ու", "ուզ", "գի",
                    "կա", "մա", "դա", "սն", "սր", "թա", "գու", "կր", "վար", "սփ", "ռա", "սմ", "մես", "ուս", "նաե",
                    "մինչ", "հանր", "նահ", "դաշ", "միաց", "սուր", "լուս", "խս", "ամ", "հհ", "ր", "գա", "ահ", "ջա",
                    "ապ", "ընկ", "աշխ", "տու", "խնդ", "շատ"]


def fold(word):
    return word.lower().replace("եւ", "և").replace("և", "եվ")


def capitalized(word):
    """First letter capital, in the keyboard's form: և → Եվ (Python would give Եւ)."""
    if not word:
        return word
    return ("Եվ" if word[0] == "և" else word[0].upper()) + word[1:]


def all_capitals(word):
    """All capitals, in the keyboard's form: և → ԵՎ."""
    return word.replace("և", "եվ").upper()


def is_all_capitals(word):
    return len(word) >= 2 and word.isupper()


def strip_markup(wikitext):
    references = REFERENCES.search(wikitext)
    text = wikitext[:references.start()] if references else wikitext  # sources sections repeat across articles
    text = HEADING.sub(" ", text)  # headings are capitalised and repetitive, not running text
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
    """(word, its capital says nothing) in order, marks removed. A capital says nothing about names at a sentence
    start, after an opening quote or list marker, right after another capitalised word (Միացյալ Նահանգներ), or in
    an all-capitals word. Skips abbreviations (պր.) and endings hyphenated to a non-letter (ԱՊՀ-ին, 20֊րդ)."""
    text = text.translate(LIGATURES)
    for classical, reformed in CLASSICAL_EV:
        text = text.replace(classical, reformed)
    text = COMMA_AS_MARK.sub(r"\1", LOOK_ALIKE_MARK.sub("", text))
    found = []
    previous_end, previous_capital = -1, False
    for match in WORD.finditer(text):
        word = MARK.sub("", match.group())
        if not HAS_LETTER.search(word):
            continue
        start, end = match.start(), match.end()
        if len(word) <= ABBREVIATION_LENGTH and end < len(text) and text[end] in ABBREVIATION_DOTS:
            continue
        if start >= 1 and text[start - 1] in HYPHENS and not (start >= 2 and LOWER_LETTER.match(text[start - 2])):
            continue
        i = start - 1
        while i >= 0 and text[i] in SPACES + LIST_MARKERS:
            i -= 1
        sentence_start = i < 0 or text[i] in SENTENCE_ENDS + QUOTES
        after_capital = previous_capital and text[previous_end:start].strip(SPACES) == ""
        found.append((word, sentence_start or after_capital or is_all_capitals(word)))
        previous_end, previous_capital = end, word[:1].isupper()
    return found


def words_in(text):
    return [word for word, _ in words_and_starts(text)]


class Counts:
    """Per folded word: total uses, uses in all capitals, uses of each lowercased spelling, and, among uses whose
    capital says something about names, how many there were and how many had a capital first letter."""

    def __init__(self):
        self.total = Counter()
        self.all_capitals = Counter()
        self.informative = Counter()
        self.capitalised = Counter()
        self.spellings = defaultdict(Counter)

    def add(self, word, times=1, sentence_start=False):
        key = fold(word)
        self.total[key] += times
        if is_all_capitals(word):
            self.all_capitals[key] += times
        else:
            self.spellings[key][word.lower()] += times
        if not sentence_start and not is_all_capitals(word):
            self.informative[key] += times
            if word[:1].isupper():
                self.capitalised[key] += times


def count_words(counts, words, cap=None):
    """Adds (word, capital says nothing) pairs; with `cap`, at most that many uses of each word."""
    seen = Counter()
    for word, says_nothing in words:
        key = fold(word)
        if cap is not None and seen[key] >= cap:
            continue
        seen[key] += 1
        counts.add(word, sentence_start=says_nothing)


def count_text(counts, text, cap=None):
    count_words(counts, words_and_starts(text), cap)


def _local(tag):
    return tag.rsplit("}", 1)[-1]


def count_wikipedia(path, min_words=MIN_ARTICLE_WORDS):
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
            words = words_and_starts(strip_markup(text))
            if len(words) >= min_words:
                count_words(counts, words, cap=PER_ARTICLE_CAP)
            pages += 1
            if pages % 10_000 == 0:
                print(f"{pages} articles, {len(counts.total)} distinct words", file=sys.stderr)
        root.clear()
    return counts


def load_or_count(path, cache, min_words=MIN_ARTICLE_WORDS):
    """The dump's counts, from `cache` when it was made from this same dump with today's counting rules."""
    stat = os.stat(path)
    key = (stat.st_size, stat.st_mtime_ns, COUNT_VERSION, min_words)
    if cache and os.path.exists(cache):
        with open(cache, "rb") as f:
            stored_key, fields = pickle.load(f)
        if stored_key == key:
            counts = Counts()
            for name, value in fields.items():
                setattr(counts, name, defaultdict(Counter, {k: Counter(v) for k, v in value.items()})
                        if name == "spellings" else Counter(value))
            return counts
    counts = count_wikipedia(path, min_words=min_words)
    if cache:
        # Plain dicts, not the Counts class: run as a script, the class would be pickled as __main__.Counts,
        # which other scripts can't load.
        fields = {name: dict(value) if not isinstance(value, defaultdict) else {k: dict(v) for k, v in value.items()}
                  for name, value in counts.__dict__.items()}
        with open(cache, "wb") as f:
            pickle.dump((key, fields), f)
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
        written = wiki.spellings[key] + subs.spellings[key]
        spelling = written.most_common(1)[0][0] if written else key
        acronym = wiki.all_capitals[key] >= ACRONYM_SHARE * uses
        informative = wiki.informative[key]
        name = not acronym and informative > 0 and wiki.capitalised[key] >= CAPITAL_SHARE * informative
        written_score = uses / wiki_total * 1e6
        spoken_score = 0.0
        # Subtitles boost everyday words, not names or acronyms: film names (Ռոմեո) would crowd the top.
        if subs.total[key] >= SUBTITLE_MINIMUM and uses >= SUBTITLE_BOOST_NEEDS and not (name or acronym):
            spoken_score = min(SUBTITLE_WEIGHT * subs.total[key] / subs_total * 1e6, SUBTITLE_BOOST_CAP * written_score)
        if acronym:
            spelling = all_capitals(spelling)
        elif name:
            spelling = capitalized(spelling)
        scored.append((-(written_score + spoken_score), key, spelling))
    scored.sort()
    return [spelling for _, _, spelling in scored[:size]]


def preview(words, prefixes):
    """What the bar would offer after each prefix: the first three words, in list order, that start with it
    (folded), never the prefix itself — as the keyboard's WordList does."""
    shown = {}
    for prefix in prefixes:
        folded = fold(prefix)
        shown[prefix] = [w for w in words if fold(w).startswith(folded) and fold(w) != folded][:3]
    return shown


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--wiki", required=True, help="hywiki-latest-pages-articles.xml.bz2")
    parser.add_argument("--subs", required=True, help="FrequencyWords hy_full.txt")
    parser.add_argument("--out", required=True)
    parser.add_argument("--size", type=int, default=SIZE)
    parser.add_argument("--min-article-words", type=int, default=MIN_ARTICLE_WORDS)
    parser.add_argument("--cache", help="where to keep the dump's counts between runs")
    parser.add_argument("--preview", action="store_true", help="print what the bar would offer for common prefixes")
    args = parser.parse_args(argv)
    wiki = load_or_count(args.wiki, args.cache, min_words=args.min_article_words)
    words = build(wiki, read_frequency_words(args.subs), args.size)
    with open(args.out, "w", encoding="utf-8") as f:
        f.write("".join(word + "\n" for word in words))
    print(f"{len(words)} words written to {args.out}", file=sys.stderr)
    if args.preview:
        for prefix, offered in preview(words, PREVIEW_PREFIXES).items():
            print(f"{prefix:>6} → {' · '.join(offered)}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
