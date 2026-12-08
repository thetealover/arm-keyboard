#!/usr/bin/env python3
"""Tests for Tools/words/generate.py. Run: python3 -I Tools/words/test_generate.py (make hooks-test runs it)."""
import bz2
import os
import sys
import tempfile
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)  # -I drops the script's folder from sys.path

from generate import (  # noqa: E402
    Counts, build, count_text, count_wikipedia, fold, load_or_count, main, preview, read_frequency_words, strip_markup,
    words_in)
from generate import words_and_starts as generate_words_and_starts  # noqa: E402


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


def test_more_look_alikes_between_letters():  # full dump: ի՝նչ (Armenian comma), Ի˚նչ, Ի°նչ
    assert words_in("ի՝նչ Ի˚նչ Ի°նչ բարև՝ ընկեր") == ["ինչ", "Ինչ", "Ինչ", "բարև", "ընկեր"]


def test_headings_are_not_counted():  # == Բնակչություն == gave the word a capital
    assert words_in(strip_markup("== Բնակչություն ==\nբնակչություն աճում է\n=== Ա ===")) == ["բնակչություն", "աճում", "է"]


def test_abbreviations_and_number_endings_are_not_words():  # պր. 1 in citations; 1990-ական թվականներ
    assert words_in("ամսագիր, պր. 1, 1990-ական թվականներին, Տ․ Մ. գիրք") == ["ամսագիր", "թվականներին", "գիրք"]


def test_sentence_starts_say_nothing_about_capitals():  # Բարև usually starts a sentence; Արամ is a name
    c = Counts()
    count_text(c, "Բարև։ " * 6 + "ասաց բարև։ " + "\nԲարև ընկեր " + "տեսավ Արամ։ " * 6)
    words = build(c, Counts(), 10)
    assert "բարև" in words and "Արամ" in words and "Բարև" not in words, words


def test_quotes_and_list_items_start_sentences():  # «Բարև, սեր» and "* Բարև ―" made բարև look like a name
    assert generate_words_and_starts("ասաց «Բարև, սեր»\n* Բարև ― x") == [
        ("ասաց", True), ("Բարև", True), ("սեր", False), ("Բարև", True)]


def test_a_word_counts_at_most_three_times_per_article():  # asteroid lists repeat Սփեյսուոչ 63,000 times
    c = Counts()
    count_text(c, "Սփեյսուոչ " * 10 + "բարև", cap=3)
    assert c.total == {"սփեյսուոչ": 3, "բարեվ": 1}, c.total


def test_acronyms_say_nothing_about_names_and_mostly_acronyms_stay_in_capitals():  # ԱՄՆ became "Ամն"
    c = Counts()
    count_text(c, "տեսավ ԱՄՆ-ը։ " * 0 + "եկավ ԱՄՆ ու " * 10 + "կարող է գա, " * 6 + "ԳԱ նախագահ " * 2)
    words = build(c, Counts(), 20)
    assert "ԱՄՆ" in words and "գա" in words, words


def test_a_name_needs_ninety_percent_and_a_capital_after_a_capital_says_nothing():
    c = Counts()  # Միացյալ Նահանգների: the second word's capital comes from the name, not the word
    count_text(c, "Միացյալ Նահանգների բանակը, տեսավ Արամին, " * 6 + "երեք նահանգների " * 2)
    words = build(c, Counts(), 20)
    assert "նահանգների" in words and "Արամին" in words, words
    assert build(of(("Սուրբ", 8), ("սուրբ", 2)), Counts(), 5) == ["սուրբ"]  # 80 % is not a name


def test_reference_sections_are_not_read():  # thousands of village articles cite the same Western Armenian source
    text = "Գյուղը փոքր է։\n== Ծանոթագրություններ ==\n* Արեւմտահայութեան Կեդրոն\n"
    assert words_in(strip_markup(text)) == ["Գյուղը", "փոքր", "է"]


def test_classical_ev_is_read_as_the_ligature():  # Երեւան, նաեւ, մինչեւ next to Երևան, նաև, մինչև
    assert words_in("Երեւան նաեւ") == ["Երևան", "նաև"] and fold("նաեւ") == fold("նաև")


def test_endings_after_a_hyphen_that_follows_a_non_letter_are_skipped():  # ԱՊՀ-ին, կմ-ից, 20֊րդ, %-ից
    assert words_in("ԱՊՀ-ին 20֊րդ 5%-ից Սայաթ-Նովա հայ-ռուսական") == ["ԱՊՀ", "Սայաթ", "Նովա", "հայ", "ռուսական"]


def test_an_armenian_comma_joins_only_after_a_single_letter():  # թվում՝միջազգային is a missing space
    assert words_in("ի՝նչ թվում՝միջազգային կ'ասեն") == ["ինչ", "թվում", "միջազգային", "կ", "ասեն"]


def test_short_articles_are_not_counted():  # bot-written stubs: Ռադայի, Բաշկորտոստան
    xml = ("<mediawiki><page><ns>0</ns><revision><text>" + "գյուղ " * 20 + "</text></revision></page>"
           "<page><ns>0</ns><revision><text>" + "քաղաք " * 200 + "</text></revision></page></mediawiki>")
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "dump.xml.bz2")
        with bz2.open(path, "wt", encoding="utf-8") as f:
            f.write(xml)
        assert count_wikipedia(path, min_words=150).total == {"քաղաք": 3}


def test_counts_are_cached_beside_the_dump():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "dump.xml.bz2")
        with bz2.open(path, "wt", encoding="utf-8") as f:
            f.write("<mediawiki><page><ns>0</ns><revision><text>բարև բարև</text></revision></page></mediawiki>")
        cache = os.path.join(tmp, "counts.pickle")
        first = load_or_count(path, cache, min_words=0)
        os.utime(path, (1, 1))  # an older dump is a different dump
        assert load_or_count(path, cache, min_words=0).total == first.total == {"բարեվ": 2}
        with open(cache, "rb") as f:
            assert f.read(2)  # written


def test_a_cache_written_by_make_words_can_be_read_by_another_script():  # it pickled __main__.Counts
    import subprocess
    with tempfile.TemporaryDirectory() as tmp:
        dump = os.path.join(tmp, "dump.xml.bz2")
        with bz2.open(dump, "wt", encoding="utf-8") as f:
            f.write("<mediawiki><page><ns>0</ns><revision><text>բարև բարև</text></revision></page></mediawiki>")
        cache, subs, out = (os.path.join(tmp, n) for n in ("counts.pickle", "subs.txt", "words.txt"))
        open(subs, "w").close()
        subprocess.run([sys.executable, "-I", os.path.join(HERE, "generate.py"), "--wiki", dump, "--subs", subs,
                        "--out", out, "--cache", cache, "--min-article-words", "0"], check=True, capture_output=True)
        with open(cache, "rb") as f:
            assert b"__main__" not in f.read()  # plain data, not a class only the script itself knows
        loaded = load_or_count(dump, cache, min_words=0)
        assert loaded.total == {"բարեվ": 2} and loaded.all_capitals["missing"] == 0  # counters, not plain dicts


def test_preview_shows_what_the_bar_would_offer():
    assert preview(["բարև", "բարի", "Բարսեղ", "բար", "բաժակ"], ["բար", "բա"]) == {
        "բար": ["բարև", "բարի", "Բարսեղ"], "բա": ["բարև", "բարի", "Բարսեղ"]}


def test_subtitle_boost_is_capped_by_the_wikipedia_score():  # փոկի: 6 subtitle uses, 64 Wikipedia uses, rank 512
    wiki = of(("փոկի", 64), ("դժվար", 10_000), ("ես", 2000), ("տարածք", 1_000_000))
    subs = of(("փոկի", 6), ("ես", 496))  # uncapped, 6 subtitle uses would put փոկի above դժվար
    words = build(wiki, subs, 10)
    assert words.index("ես") < words.index("դժվար") < words.index("փոկի"), words


def test_names_get_no_subtitle_boost():  # a subtitled Romeo and Juliet put Ռոմեո at rank 84
    assert build(of(("Ռոմեո", 60), ("տարածք", 600)), of(("ռոմեո", 45)), 10) == ["տարածք", "Ռոմեո"]


def test_dashes_and_roman_numerals_make_number_endings():
    assert words_in("1990–ական XIX-ական դարում") == ["դարում"]


def test_subtitle_boost_needs_fifty_wikipedia_uses():  # junk that survives in the subtitles stays low
    assert build(of(("նչ", 10), ("տարածք", 60)), of(("նչ", 127)), 10) == ["տարածք", "նչ"]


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
        c = count_wikipedia(path, min_words=0)
    assert c.total == {"բարեվ": 2}, c.total


def test_subtitle_only_words_need_wikipedia():  # Review Focus 4
    assert build(of(("ինչ", 10)), of(("նչ", 127), ("ինչ", 50)), 10) == ["ինչ"]


def test_subtitles_outweigh_wikipedia_three_to_one():
    # Wikipedia: տարածք 750k per million, բարև 250k; subtitles: բարև 1M per million, × 3.
    assert build(of(("տարածք", 600), ("բարև", 200)), of(("բարև", 10)), 10) == ["բարև", "տարածք"]


def test_capital_needs_ninety_percent_and_one_letter_words_go():
    wiki = of(("Արամ", 9), ("արամ", 1), ("Այն", 7), ("այն", 3), ("ի", 20), ("և", 20))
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
            page = "<page><ns>0</ns><revision><text>բարև բարև բարև բարի բարի բարձր</text></revision></page>"
            f.write("<mediawiki>" + page * 60 + "</mediawiki>")  # 180, 120 and 60 uses, 3 at most per article
        subs = os.path.join(tmp, "subs.txt")
        with open(subs, "w", encoding="utf-8") as f:
            f.write("բարձր 100\n")
        out = os.path.join(tmp, "words.txt")
        assert main(["--wiki", dump, "--subs", subs, "--out", out, "--size", "2", "--min-article-words", "0"]) == 0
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
