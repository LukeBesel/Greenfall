extends RefCounted
## [F100] PR 147 (game/perf-load), commit bead13b2: the save format of a hex's watering history.
##
## Before: GameState.orbit.hex_levels.rings[cell] = [base64 samples, cursor, count].
## PR 147: rings[cell] = [index, cursor, count] and the samples once each in "ring_bufs".
## PR 147's loader reads both. This branch's loader (plants/hex_levels.gd _load) reads only the
## first: a save written by a build with PR 147 loads here with every history dropped, silently
## (levels stay; the 'watered lately' record restarts from nothing).
##
## to_shared() is PR 147's writer applied to a saved block; to_inline() turns a PR 147 block back
## into the form this branch reads. Pure functions on the saved dictionary; nothing is wired in.


## A block in this branch's form -> PR 147's form (what its persist() writes).
static func to_shared(levels: Dictionary) -> Dictionary:
	var out: Dictionary = levels.duplicate(true)
	var index: Dictionary = {}
	var bufs: Array = []
	var rings: Dictionary = {}
	var src: Dictionary = levels.get("rings", {})
	for k: Variant in src:
		var e: Array = src[k]
		if not (e[0] is String):
			return levels.duplicate(true)  # already shared
		if not index.has(e[0]):
			index[e[0]] = bufs.size()
			bufs.append(e[0])
		rings[k] = [int(index[e[0]]), int(e[1]), int(e[2])]
	out["rings"] = rings
	out["ring_bufs"] = bufs
	return out


## A PR 147 block -> the form this branch's loader reads. Blocks already in that form come back
## unchanged; a cell naming a buffer that is not there is left out (as PR 147's loader does).
static func to_inline(levels: Dictionary) -> Dictionary:
	var out: Dictionary = levels.duplicate(true)
	var bufs: Array = levels.get("ring_bufs", []) if levels.get("ring_bufs") is Array else []
	var rings: Dictionary = {}
	var src: Dictionary = levels.get("rings", {})
	for k: Variant in src:
		var e: Array = src[k]
		if e.size() < 3:
			continue
		if e[0] is String:
			rings[k] = e.duplicate()
			continue
		var bi: int = int(e[0])
		if bi < 0 or bi >= bufs.size():
			continue
		rings[k] = [str(bufs[bi]), int(e[1]), int(e[2])]
	out["rings"] = rings
	out.erase("ring_bufs")
	return out


## True when a saved block is in PR 147's form.
static func is_shared(levels: Dictionary) -> bool:
	for k: Variant in levels.get("rings", {}):
		return not ((levels["rings"][k] as Array)[0] is String)
	return levels.has("ring_bufs")
