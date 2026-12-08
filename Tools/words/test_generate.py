#!/usr/bin/env python3
"""Tests for Tools/words/generate.py. Run: python3 -I Tools/words/test_generate.py (make hooks-test runs it)."""
import bz2
import os
import sys
import tempfile
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)  # -I drops the script's folder from sys.path

from generate import Counts, build, count_wikipedia, fold, main, read_frequency_words, strip_markup, words_in  # noqa: E402


def of(*pairs):
    """Counts from (word, times) pairs."""
    c = Counts()
    for word, times in pairs:
        c.add(word, times)
    return c


def test_strips_nested_templates_tables_refs_and_file_links():  # Review Focus 1
    text = ("Բարև {{a|{{b|ձոր}}}} <ref>աղբյուր</ref> <ref name=\"x\"/> <!-- մեկնաբանություն --> "
            "{| class=x\n| սյուն\n|} [[Պատկեր:x.jpg|նկար]] [[Երևան|Երևանը]] [[Կատեգորիա:Քաղաք]]")
    assert words_in(strip_markup(text)) == ["Բարև", "Երևանը"], words_in(strip_markup(text))


def test_folds_ev_and_drops_marks():  # Review Focus 3
    assert fold("Երևան") == "երեվան"
    assert words_in("ինչո՞ւ, Hello 123 և") == ["ինչու", "և"]
    assert build(of(("Երևան", 4), ("Երեվան", 2)), Counts(), 10) == ["Երևան"]


def test_look_alike_marks_and_ligatures_inside_words():  # found in the real dump: Ի˜նչ, ի’նչ, ի´նչ, ﬕնչ
    assert words_in("Ի˜նչ ոչի’նչ ի´նչ ﬕնչ «Բարև» ու՝") == ["Ինչ", "ոչինչ", "ինչ", "մինչ", "Բարև", "ու"]


def test_rare_subtitle_words_get_no_boost():  # the subtitle list has 24,458 words; a single use is noise
    wiki = of(("տարածք", 60), ("պարտեզի", 5))
    assert build(wiki, of(("պարտեզի", 2)), 10) == ["տարածք", "պարտեզի"]


def test_counts_only_articles_not_redirects_or_other_namespaces():  # Review Focus 2
    xml = """<mediawiki xmlns="http://www.mediawiki.org/xml/export-0.11/">
  <page><title>Ա</title><ns>0</ns><revision><text>բարև բարև</text></revision></page>
  <page><title>Քննարկում:Ա</title><ns>1</ns><revision><text>քննարկում</text></revision></page>
  <page><title>Բ</title><ns>0</ns><redirect title="Ա" /><revision><text>#ՎԵՐԱՀՂՈՒՄ [[բարև]]</text></revision></page>
</mediawiki>"""
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "dump.xml.bz2")
        with bz2.open(path, "wt", encoding="utf-8") as f:
            f.write(xml)
        c = count_wikipedia(path)
    assert c.total == {"բարեվ": 2}, c.total


def test_subtitle_only_words_need_wikipedia():  # Review Focus 4
    assert build(of(("ինչ", 10)), of(("նչ", 127), ("ինչ", 50)), 10) == ["ինչ"]


def test_subtitles_outweigh_wikipedia_three_to_one():
    # Wikipedia: տարածք 750k per million, բարև 250k; subtitles: բարև 1M per million, × 3.
    assert build(of(("տարածք", 60), ("բարև", 20)), of(("բարև", 10)), 10) == ["բարև", "տարածք"]


def test_capital_needs_sixty_percent_and_one_letter_words_go():
    wiki = of(("Արամ", 7), ("արամ", 3), ("Այն", 5), ("այն", 5), ("ի", 20), ("և", 20))
    assert set(build(wiki, Counts(), 10)) == {"Արամ", "այն", "և"}, build(wiki, Counts(), 10)


def test_reads_frequency_words():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "hy.txt")
        with open(path, "w", encoding="utf-8") as f:
            f.write("ես 496\nեվ 98\n")
        c = read_frequency_words(path)
    assert c.total == {"ես": 496, "եվ": 98}


def test_size_cuts_the_tail_and_main_writes_one_word_per_line():
    wiki = of(("բարև", 30), ("բարի", 20), ("բարձր", 10))
    assert build(wiki, Counts(), 2) == ["բարև", "բարի"]
    with tempfile.TemporaryDirectory() as tmp:
        dump = os.path.join(tmp, "dump.xml.bz2")
        with bz2.open(dump, "wt", encoding="utf-8") as f:
            f.write('<mediawiki><page><ns>0</ns><revision><text>'
                    + "բարև " * 9 + "բարի " * 6 + "բարձր " * 5 + "</text></revision></page></mediawiki>")
        subs = os.path.join(tmp, "subs.txt")
        with open(subs, "w", encoding="utf-8") as f:
            f.write("բարձր 100\n")
        out = os.path.join(tmp, "words.txt")
        assert main(["--wiki", dump, "--subs", subs, "--out", out, "--size", "2"]) == 0
        with open(out, encoding="utf-8") as f:
            assert f.read() == "բարձր\nբարև\n"


if __name__ == "__main__":
    failures = 0
    for name, test in sorted(globals().items()):
        if name.startswith("test_") and callable(test):
            try:
                test()
            except Exception:
                failures += 1
                print(f"FAIL {name}", file=sys.stderr)
                traceback.print_exc()
    print("generate.py tests " + ("failed" if failures else "passed"))
    sys.exit(1 if failures else 0)
