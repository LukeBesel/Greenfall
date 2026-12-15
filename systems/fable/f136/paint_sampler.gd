extends RefCounted
## F136. Where the paints found by cleaning lie on a planet, as a pure function of the
## new-game map. Not wired: LumiStyle.find_paint (the live rule) is untouched.
##
## The live rule counts Lumi's first clears and gives a paint on the 3rd, 14th and 40th,
## wherever those happen. It is stable over a reload (the count is saved) but a paint has
## no place: two routes find the same paint on different tiles, so nothing can be shown,
## hinted at or kept "lying there" for later.
##
## place() gives each paint a host tile and an id that depend on nothing that streams in:
## not on piece ids (SphereField hands those out in the order tiles are made), not on
## which chunks or footprints are loaded, not on the order neighbours or candidates are
## listed, and not on progress. It reads only
##   - the grid,
##   - the NEW-GAME tile states (PlanetData.state before a save is applied),
##   - the start tile, a seed, and tiles to keep clear.
## Tiles are ranked by walking distance from the start over dry land, so every host can be
## walked to from the landing without a bridge (F137 checks that on the real map).
##
## paint_for() says which paint a find gives; claim() makes ownership happen once.

const JUNK: int = 0   # PlanetData.State.JUNK
const WATER: int = 5  # PlanetData.State.WATER
## Walking distance bands (in tiles from the start), one find per band. They follow the
## live rule's pacing: about the 3rd, the 14th and the 40th tile cleaned outward.
const BANDS := [[2, 3], [4, 6], [7, 10]]
## The live rule's paints, in its order (LumiStyle.find_paint).
const ORDER := ["copper", "midnight", "rosegold"]


## Walking distance in tiles from `start` over dry land, out to `limit` tiles.
## `shuffle`: test only, lists neighbours in another order (the result must not change).
static func walk_rings(grid: Object, state: PackedByteArray, start: int, limit: int, shuffle: RandomNumberGenerator = null) -> Dictionary:
	var dist := {start: 0}
	var queue := PackedInt32Array([start])
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var d: int = dist[c]
		if d >= limit:
			continue
		var next: Array = Array(grid.neighbors(c))
		if shuffle != null:
			for i: int in range(next.size() - 1, 0, -1):
				var j := shuffle.randi_range(0, i)
				var t: Variant = next[i]
				next[i] = next[j]
				next[j] = t
		for nb: int in next:
			if not dist.has(nb) and state[nb] != WATER:
				dist[nb] = d + 1
				queue.append(nb)
	return dist


static func score(seed_value: int, cell: int) -> int:
	return hash([seed_value, "f136 paint", cell])


## The finds, one per band: [{id, cell, slot, ring}]. A band with no junk tile gives none.
## `state`: the new-game tile states. `keep_clear`: {cell: true} tiles that may not host
## one (yards, CD spots).
static func place(grid: Object, state: PackedByteArray, start: int, seed_value: int, keep_clear: Dictionary = {}, bands: Array = BANDS, shuffle: RandomNumberGenerator = null) -> Array[Dictionary]:
	var far := 0
	for b: Array in bands:
		far = maxi(far, int(b[1]))
	var dist := walk_rings(grid, state, start, far, shuffle)
	var cells: Array = dist.keys()
	if shuffle != null:
		for i: int in range(cells.size() - 1, 0, -1):
			var j := shuffle.randi_range(0, i)
			var t: Variant = cells[i]
			cells[i] = cells[j]
			cells[j] = t
	var out: Array[Dictionary] = []
	for slot: int in bands.size():
		var best := -1
		var best_score := 0
		for c: int in cells:
			var d: int = dist[c]
			if d < int(bands[slot][0]) or d > int(bands[slot][1]):
				continue
			if state[c] != JUNK or keep_clear.has(c):
				continue
			var s := score(seed_value, c)
			if best < 0 or s < best_score or (s == best_score and c < best):
				best = c
				best_score = s
		if best >= 0:
			out.append({"id": find_id(best), "cell": best, "slot": slot, "ring": dist[best]})
	return out


## A find's id: its host tile, nothing else.
static func find_id(cell: int) -> String:
	return "paint:%d" % cell


## The paint find number `slot` gives a player who owns `owned` ({paint id: true}, bought
## or found): its own paint, else the next one in order he lacks, else "" (the caller's
## fallback). With nothing bought, a slot always gives the same paint whatever the order
## the finds are taken in.
static func paint_for(slot: int, owned: Dictionary, order: Array = ORDER) -> String:
	for i: int in order.size():
		var id := str(order[(slot + i) % order.size()])
		if not owned.has(id):
			return id
	return ""


## Marks a find taken. True the first time only.
static func claim(taken: Dictionary, id: String) -> bool:
	if taken.has(id):
		return false
	taken[id] = true
	return true
