"""python3 art/models/fauna/sculpt/build.py [id ...]   (no id: all). See sculpt.py."""
import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sculpt

KINDS = ["reptiles", "crab", "hoppers", "canids", "birds_town", "birds_water", "birds_big", "birds_land", "pond", "sea", "natives", "cervids", "cats", "anvil"]
specs = {}
for k in KINDS:
	if os.path.exists(os.path.join(sculpt.HERE, k + ".py")):
		specs.update(importlib.import_module(k).SPECS)
for sid in sys.argv[1:] or list(specs):
	sculpt.build(specs[sid]())
