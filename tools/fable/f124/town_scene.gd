extends RefCounted
## [F124] The start town of a real globe as a scene for the shore oracle: its tiles (home survey,
## both banks, the water among them), and the game's own ways of changing them.

const World := preload("res://systems/fable/f121/real_world.gd")
const Oracle := preload("res://systems/fable/f124/shore_oracle.gd")

var w: World
var field: SphereField
var tiles := PackedInt32Array()
var restored := PackedInt32Array()
var _in_tiles: Dictionary = {}
var _state_before: PackedByteArray


func _init(p_w: World) -> void:
	w = p_w
	field = w.globe.field
	for c: int in w.sm.regions[0]:
		_in_tiles[c] = true
	for c: int in w.town.west_cells + w.town.east_cells:
		_in_tiles[c] = true
	# The water among them: every water tile that touches one of those, and its water neighbours.
	var wet: Dictionary = {}
	for c: int in _in_tiles.keys():
		for j: int in field.grid.neighbors(c):
			if field.cells.state[j] == 5:
				wet[j] = true
	for c: int in wet.keys():
		for j: int in field.grid.neighbors(c):
			if field.cells.state[j] == 5:
				wet[j] = true
	for c: int in wet:
		_in_tiles[c] = true
	tiles = PackedInt32Array(_in_tiles.keys())


## Floating trash over every aquatic tile of the scene, against a scoop reach in metres.
func floating(reach: float) -> Dictionary:
	var out := {"tiles": 0, "pieces": 0, "far": 0, "stuck": 0}
	for c: int in tiles:
		if Oracle.kind(field, c) != Oracle.AQUATIC:
			continue
		var fr := Oracle.floating_reach(field, c, reach)
		out.tiles += 1
		out.pieces += int(fr.pieces)
		out.far += int(fr.far)
		if float(fr.far_share) > SphereCells.CLEAN_LEFT:
			out.stuck += 1
	return out


## The home survey cleaned the way OrbitCrews.tick cleans a tile that is not laid out: the cells are
## written, then the field is told (settle).
func crew_cleans_home() -> void:
	for c: int in w.sm.regions[0]:
		if not field.cells.is_dirty(c):
			continue
		field.cells.set_junk(c, 0.0)
		field.cells.set_state(c, 1)
		field.settle(c)


## Lumi stands on the West Bank just outside the home survey: the tiles within `ring_m` of him are
## laid out (their pieces exist), as the streamer does round the player.
func lumi_stands_on_bank(ring_m: float) -> int:
	var home: Dictionary = {}
	for c: int in w.sm.regions[0]:
		home[c] = true
	var spot := -1
	var pad: int = int(w.sm.sites[0]["cell"])
	var best := INF
	for c: int in w.town.west_cells:
		if home.has(c) or not field.cells.is_dirty(c):
			continue
		var d: float = field.grid.distance_m(c, pad)
		if d < best:
			best = d
			spot = c
	var n := 0
	for c: int in field.grid.cells_within(field.grid.centers[spot], ring_m, spot):
		if field.materialized[c] == 0:
			field.materialize(c)
			n += 1
	return n


## SiteManager.grow() on the game's 2 s tick for `minutes`. Returns how many tiles it restored.
func greening(minutes: float) -> int:
	_state_before = field.cells.state.duplicate()
	var n := 0
	var t := 0.0
	while t < minutes * 60.0:
		n += w.sm.grow(2.0)
		t += 2.0
	restored = PackedInt32Array()
	for c: int in field.cells.n:
		if field.cells.state[c] == 4 and _state_before[c] != 4:
			restored.append(c)
	return n


func restored_in_tiles() -> int:
	var n := 0
	for c: int in restored:
		if _in_tiles.has(c):
			n += 1
	return n
