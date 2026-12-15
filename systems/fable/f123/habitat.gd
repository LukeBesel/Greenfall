extends RefCounted
## [F123] Wildlife habitat as connected ground. Domain code only, not wired into the game.
##
## The game's rule (FaunaRules.area_share): look 2 rings round a hex (19 hexes), take the connected
## clean patch under the hex inside that window, and give the hex the patch's share of the window's
## land when the patch has at least 7 hexes. A species comes when the share reaches its min_area
## (0.3 cats, pigeons, sparrows; 0.5 rabbits, frogs, mossbacks; 0.7 deer, foxes, bees, robins).
##
## What the window cannot see is the hex's own footing. The tip of a one-hex strip, or a hex in the
## middle of one, passes as soon as a patch 1 or 2 rings away fills the window: the animal is then
## placed on a single cleaned tile with junk on both sides (docs/fable/F123.md has the counts).
##
## The added test, `roomy`: the hex and two of its neighbours that touch each other are all clean,
## so the hex is part of ground at least two hexes wide. A base yard hex is never counted land and
## keeps the game's rule alone.
##
## All functions take the same three callables FaunaRules.area_share takes.

const Rules := preload("res://fauna/fauna_rules.gd")


## h stands on ground at least two hexes wide: h and two touching neighbours are clean land.
static func roomy(h: int, nbrs: Callable, counted: Callable, clean: Callable) -> bool:
	if not counted.call(h) or not clean.call(h):
		return false
	var ok: Array[int] = []
	for j: int in nbrs.call(h):
		if j >= 0 and counted.call(j) and clean.call(j):
			ok.append(j)
	for a: int in ok:
		var na: Variant = nbrs.call(a)
		for b: int in ok:
			if b > a and b in na:
				return true
	return false


## The share a species' min_area is held against: the game's share, or 0 for counted land that is
## not roomy.
static func share(h: int, nbrs: Callable, counted: Callable, clean: Callable) -> float:
	var s: float = Rules.area_share(h, nbrs, counted, clean)
	if s <= 0.0 or not counted.call(h):
		return s
	return s if roomy(h, nbrs, counted, clean) else 0.0


## Whole connected clean patches over `cells` (no window): cell -> patch id, and patch id -> size.
static func patches(cells: PackedInt32Array, nbrs: Callable, counted: Callable, clean: Callable) -> Dictionary:
	var inside: Dictionary = {}
	for c: int in cells:
		if counted.call(c) and clean.call(c):
			inside[c] = true
	var of: Dictionary = {}
	var sizes: Dictionary = {}
	var next_id := 0
	for c: int in cells:
		if not inside.has(c) or of.has(c):
			continue
		var todo: Array[int] = [c]
		of[c] = next_id
		var i := 0
		while i < todo.size():
			for j: int in nbrs.call(todo[i]):
				if inside.has(j) and not of.has(j):
					of[j] = next_id
					todo.append(j)
			i += 1
		sizes[next_id] = todo.size()
		next_id += 1
	return {"of": of, "sizes": sizes}


## Counts over `cells` for each min_area tier: hexes the game's rule admits, hexes the roomy rule
## admits, and the difference as a list ("thin": admitted today on ground one hex wide).
static func census(cells: PackedInt32Array, nbrs: Callable, counted: Callable, clean: Callable,
		tiers: Array[float] = [0.3, 0.5, 0.7]) -> Dictionary:
	var out: Dictionary = {"clean": 0, "game": {}, "roomy": {}, "thin": {}}
	for t: float in tiers:
		out.game[t] = 0
		out.roomy[t] = 0
		out.thin[t] = PackedInt32Array()
	for c: int in cells:
		if not counted.call(c) or not clean.call(c):
			continue
		out.clean += 1
		var g: float = Rules.area_share(c, nbrs, counted, clean)
		if g <= 0.0:
			continue
		var wide: bool = roomy(c, nbrs, counted, clean)
		for t: float in tiers:
			if g >= t:
				out.game[t] += 1
				if wide:
					out.roomy[t] += 1
				else:
					var list: PackedInt32Array = out.thin[t]
					list.append(c)
					out.thin[t] = list
	return out
