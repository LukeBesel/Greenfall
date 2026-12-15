extends RefCounted
## [F123] Two clean patches and a strip between them on the real Verdance ground, cleaned through
## the game's SphereField (force_clean), read back through its own is_clean / is_water / hex_hub.

const World := preload("res://systems/fable/f121/real_world.gd")

var field: SphereField
var grid: SphereGrid
var region: PackedInt32Array
var a: int = -1          # centre of the first patch
var b: int = -1          # centre of the second
var path := PackedInt32Array()   # every hex walked from a (not included) to b (included)
var strip := PackedInt32Array()  # the hexes strictly between the two patches, one hex wide
var nbrs: Callable
var counted: Callable
var clean: Callable


func _init(w: World, yard: int, gap: int = 9) -> void:
	field = w.globe.field
	grid = w.globe.grid
	region = w.sm.regions[yard]
	nbrs = grid.neighbors
	counted = func(c: int) -> bool: return not field.is_water(c) and field.hex_hub[c] == 0
	clean = func(c: int) -> bool: return field.is_clean(c)
	var inr: Dictionary = {}
	for c: int in region:
		inr[c] = true
	# A first centre with open land all round, and a second `gap` hexes away along a straight walk.
	for c: int in region:
		if not _open(c, 4, inr):
			continue
		for dir: int in 6:
			var p := _walk(c, dir, gap)
			if p.size() == gap and _open(p[gap - 1], 4, inr) and _all_open(p, inr):
				path = p
				a = c
				b = path[gap - 1]
				strip = path.slice(2, gap - 3)  # leave out the hexes inside either 2-ring patch
				return


func _open(c: int, rings: int, inr: Dictionary) -> bool:
	for k: int in grid.cells_around(c, rings):
		if not inr.has(k) or not counted.call(k) or clean.call(k):
			return false
	return true


func _all_open(path: PackedInt32Array, inr: Dictionary) -> bool:
	for c: int in path:
		if not _open(c, 2, inr):
			return false
	return true


## `steps` hexes from c, always to the neighbour that lies furthest along the first step's heading.
func _walk(c: int, dir: int, steps: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var first: int = grid.nbr[c * 6 + dir]
	if first < 0:
		return out
	var heading: Vector3 = (grid.centers[first] - grid.centers[c]).normalized()
	var at := c
	for _s: int in steps:
		var best := -1
		var best_d := -INF
		for j: int in grid.neighbors(at):
			var d: float = (grid.centers[j] - grid.centers[at]).normalized().dot(heading)
			if d > best_d:
				best_d = d
				best = j
		at = best
		out.append(at)
	return out


func clean_cells(list: PackedInt32Array) -> void:
	for c: int in list:
		field.force_clean(c)


func patch(centre: int, rings: int = 2) -> PackedInt32Array:
	return grid.cells_around(centre, rings)


## The game's own hex contexts for the yard, every clean hex at hex level `level`.
func contexts(level: int) -> Array:
	return FaunaRules.contexts(field, func(h: int) -> int: return level if field.is_clean(h) else 0, region)
