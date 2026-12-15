extends RefCounted
## F100: the two shapes of HexLevels' saved sustain rings, and a converter between them.
##
## Today (codex/planet-one): {"rings": {"<hex>": [<base64 buffer>, cursor, count]}, "window": n}
## PR 147 (game/perf-load):  {"rings": {"<hex>": [<index>, cursor, count]}, "ring_bufs": [<base64>...]}
##
## PR 147's reader takes both. Today's reader takes only the first, and it does not fail on the
## second: every ring is dropped without a word, so each watered hex starts its sustain window
## again (tests/test_fable_100.gd measures it on a real HexLevels).
##
## to_inline() turns the second shape into the first, so a profile saved by a PR 147 build can be
## read by a build without that reader. The proposed diff for the reader itself is
## tools/fable/f100/patches/pr147_reader_only.patch. Neither changes what is written.


static func is_indexed(d: Dictionary) -> bool:
	return d.get("ring_bufs") is Array


## A copy of `d` with every ring carrying its own buffer. Entries that name a buffer that is not
## there are left out (the reader would skip them too). Safe on the inline shape (returns a copy).
static func to_inline(d: Dictionary) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	if not is_indexed(d) or not (d.get("rings") is Dictionary):
		return out
	var bufs: Array = d["ring_bufs"]
	var rings: Dictionary = {}
	for k: Variant in d["rings"]:
		var e: Variant = d["rings"][k]
		if not (e is Array) or (e as Array).size() < 3:
			continue
		if e[0] is String:
			rings[k] = (e as Array).duplicate()
			continue
		var bi: int = int(e[0])
		if bi < 0 or bi >= bufs.size():
			continue
		rings[k] = [str(bufs[bi]), int(e[1]), int(e[2])]
	out["rings"] = rings
	out.erase("ring_bufs")
	return out


## What a save file does to a value: saves are JSON (autoload/SaveManager.gd), so whole numbers
## come back as floats. Tests pass every saved dictionary through this before loading it.
static func through_json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))
