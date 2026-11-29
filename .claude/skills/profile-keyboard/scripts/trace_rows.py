"""Shared reader for `xctrace export` time-profile XML: yields (time_ms, frame_names) for the keyboard's main thread.

The export deduplicates elements: the first occurrence carries id="N", later ones ref="N"; this resolves them.
"""
import xml.etree.ElementTree as ET


def keyboard_main_thread_samples(path, process="KeyboardExtension"):
    ids = {}

    def resolve(element):
        ref = element.get("ref")
        return ids[ref] if ref is not None else element

    for _, el in ET.iterparse(path, events=("end",)):
        if el.get("id") is not None:
            ids[el.get("id")] = el
        if el.tag != "row":
            continue
        thread = el.find("thread")
        if thread is None:
            continue
        label = resolve(thread).get("fmt", "")
        if "Main Thread" not in label or process not in label:
            continue
        time_ms = int(resolve(el.find("sample-time")).text) / 1e6
        backtrace = el.find("tagged-backtrace")
        if backtrace is None:
            backtrace = el.find("backtrace")
        frames = [resolve(f).get("name", "") for f in resolve(backtrace).findall("frame")] if backtrace is not None else []
        yield time_ms, frames
