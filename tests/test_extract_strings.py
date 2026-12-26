"""Run from the project root with python3 -m unittest discover -s tests -p test_extract_strings.py."""
import json
import os
import re
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "tools"))

import extract_strings  # noqa: E402  (it looks for polish_words.py beside itself)

# One small file of each kind: {path: (what is in it, the texts a player reads)}. Every other word in it is an id.
SAMPLES = {
    "data/planets/rime/evenings.json": (
        {"_doc": "Not a text.", "script": "res://planet/planets/rime/evenings.gd", "party_at": 0.5, "flags": ["#c9503f"],
         "towns": {"main_camp": {"layout": "arc", "table": "glasses", "hats": "cone", "at": [[12, -4, 90]], "call": "The crew has made soup.",
                                 "prompt": "E   Try the soup", "juno": "It is mostly ice.", "caption": "Main Camp. Second helpings."}}},
        {"The crew has made soup.", "E   Try the soup", "It is mostly ice.", "Main Camp. Second helpings."}),
    "data/planets/ochre/marks.json": (
        {"_doc": "Not a text.", "marks": [
            {"id": "board", "pct": 0.02, "site": 0, "title": "Wipe this board", "wren": "We could do a few.",
             "juno": "It has steam again.", "lumi": "This one has chairs.", "call": "There is writing under it."}]},
        {"Wipe this board", "We could do a few.", "It has steam again.", "This one has chairs.", "There is writing under it."}),
    "data/planets/ochre/odd_finds.json": (
        {"series": [{"id": "gloves", "name": "Left Behind", "done": "That makes one pair."}],
         "finds": [{"id": "glove_left", "name": "Left Glove", "line": "The right one can't be far.", "lumi": "It is cold.",
                    "juno": "There's a drawing.", "where": "haul road", "rarity": "common", "act": "flip", "series": "gloves"}]},
        {"Left Behind", "That makes one pair.", "Left Glove", "The right one can't be far.", "It is cold.", "There's a drawing."}),
    "data/wakes/_kinds.json": (
        {"any": [{"acts": [{"do": "radio", "when": 1.2, "says": ["Tomorrow dry."]}]}]},
        {"Tomorrow dry."}),
    "data/wakes/ochre.json": (
        {"depot": {"line": "{base} is awake.", "sound": {"name": "Big Horn", "pitch": 1.0}, "acts": [{"do": "robots", "lumi": False}],
                   "chat": [{"juno": "Listen."}, {"lumi": "I hear it."}]}},
        {"{base} is awake.", "Listen.", "I hear it."}),
    "planet/planets/tidewell/fun_regatta.json": (
        {"title": "Tidewell Regatta", "boats": ["Flat Out"], "start": "start the regatta", "again_for": "cheer for %s",
         "invite": ["There are boats at %s."], "weather": [{"id": "dry", "when": "clear", "board": "Rain: none.", "radio": "No rain today."}],
         "acts": {"duck": ["%s has stopped for a duck."]}, "finish": ["%s wins!"], "chat_won": [[{"juno": "Your boat won."}]]},
        {"Tidewell Regatta", "start the regatta", "cheer for %s", "There are boats at %s.", "Rain: none.", "No rain today.",
         "%s has stopped for a duck.", "%s wins!", "Your boat won."}),
    "planet/planets/tidewell/fun_catch.json": (
        {"board": "ODD CATCHES", "empty": "Reserved", "found": ["Something came up %s of you."], "prize_name": "First prize",
         "things": [{"id": "light", "name": "Traffic light", "take": "take the traffic light", "label": "Still on red."}],
         "talk": [{"id": "sofa", "when": ["juno", "!told"], "beats": [{"lumi": "More sofas."}]}]},
        {"ODD CATCHES", "Reserved", "Something came up %s of you.", "First prize", "Traffic light", "take the traffic light",
         "Still on red.", "More sofas."}),
    "data/planets/anvil/fun/awards.json": (
        {"reasons": [{"id": "idle", "of": "idle_s", "unit": "min", "note": "Minutes: %s", "lines": [{"line": "Did it well."}]}],
         "read": {"prompt": "read the notice board"}},
        {"Minutes: %s", "Did it well.", "read the notice board"}),
    "data/planets/anvil/fun/events.json": (
        {"cart": {"found": "Caught it.", "hello": [{"juno": "That cart isn't tied to anything."}]}, "valve": {"off": "Quiet again."},
         "sill": ["kettle", "radio"], "paint": "paint:#8a5a44"},
        {"Caught it.", "That cart isn't tied to anything.", "Quiet again."}),
}


class ExtractStringsTests(unittest.TestCase):
    def test_new_data_files_give_their_texts_and_nothing_else(self):
        files = {path: data for path, (data, _texts) in SAMPLES.items()}
        # build() always reads these two.
        files["planet/planets/rime/tales/hall.json"] = files["planet/planets/rime/tales/tracks.json"] = {}
        with tempfile.TemporaryDirectory() as root:
            for path, data in files.items():
                p = os.path.join(root, *path.split("/"))
                os.makedirs(os.path.dirname(p), exist_ok=True)
                with open(p, "w", encoding="utf-8") as fh:
                    json.dump(data, fh)
            with mock.patch.object(extract_strings, "ROOT", root):
                entries = extract_strings.build().entries
        found = {path: set() for path in SAMPLES}
        for (_ctx, text), entry in entries.items():
            for ref in entry["refs"]:
                found[ref.split(":")[0]].add(text)
        for path, (_data, texts) in SAMPLES.items():
            with self.subTest(path=path):
                self.assertEqual(found[path], texts)

    def test_no_text_of_the_template_is_lost(self):
        """Each text locale/greenfall.pot has from a data file is still found, as long as it stands in a data file."""
        with open(extract_strings.POT_PATH, encoding="utf-8") as fh:
            blocks = fh.read().split("\n\n")
        known = set()
        for block in blocks:
            if re.search(r"^#: .*\.json:", block, re.M):
                lines = re.findall(r'^(?:msgid )?"(.*)"$', block.split("\nmsgstr")[0], re.M)
                known.add("".join(extract_strings.po_unescape(x) for x in lines))
        self.assertGreater(len(known), 1000)
        standing = set()

        def collect(value):
            if isinstance(value, str):
                standing.add(value)
            elif isinstance(value, (list, dict)):
                for x in value.values() if isinstance(value, dict) else value:
                    collect(x)

        for path in extract_strings.walk_files(".json"):
            if extract_strings.rel(path).startswith(("data/", "planet/planets/")):
                with open(path, encoding="utf-8") as fh:
                    collect(json.load(fh))
        found = {text for _ctx, text in extract_strings.build().entries}
        self.assertEqual(sorted((known & standing) - found), [])


if __name__ == "__main__":
    unittest.main()
