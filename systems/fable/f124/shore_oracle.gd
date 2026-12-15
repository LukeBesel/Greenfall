extends RefCounted
## [F124] What is really on a tile, held against what the tile shows. Domain code only, not wired in.
##
## A tile on the globe shows green from SphereCells alone (the map, the ground, the plants and every
## recovery count read `not is_dirty`). The trash itself lives in SphereField: the per-hex ledger
## (hex_clean), the laid pieces (piece_alive) and a junk landmark. The two are kept in step by the
## code that cleans (SphereWork / OrbitCrews call settle or flip the ledger). This oracle reads both
## and says, per tile, what kind of thing is there and whether a green tile is truly empty.
##
## Kinds:
##   dry       land that counts, with trash left (cells.is_dirty)
##   green     land that counts, shown clean
##   aquatic   water with floating trash (never part of any recovery count)
##   water     water with none
##   decor     base ground: whatever stands there is the yard's, not a trash hex, never counted
##
## A false green tile is a `green` tile where the field still holds trash:
##   pieces    laid pieces are still alive on it (visible, scoopable trash on a green tile)
##   landmark  a junk landmark (stove, tank, barrel...) still stands on it
##   ledger    nothing laid, but the field's ledger never heard it was cleaned (hex_clean == 0):
##             wildlife and anything else that asks the field still sees a dirty hex

const DRY := "dry"
const GREEN := "green"
const AQUATIC := "aquatic"
const WATER := "water"
const DECOR := "decor"


static func kind(field: SphereField, c: int) -> String:
	var cs: SphereCells = field.cells
	if cs.state[c] == 5:
		return AQUATIC if cs.junk[c] > SphereCells.CLEAN_LEFT else WATER
	if (cs.flags[c] & SphereCells.F_HUB) != 0 or field.hex_hub[c] != 0:
		return DECOR
	return DRY if cs.is_dirty(c) else GREEN


static func alive_pieces(field: SphereField, c: int) -> int:
	if field.materialized[c] == 0:
		return 0
	var n := 0
	for pid: int in field.pieces_in(c):
		if field.piece_alive[pid] == 1:
			n += 1
	return n


static func junk_landmark(field: SphereField, c: int) -> bool:
	if not field._cell_landmark.has(c):
		return false
	var lm: Dictionary = field.landmarks[field._cell_landmark[c]]
	return bool(lm.get("junk", false)) and not bool(lm.get("gone", false))


## "" for a tile that is not green or is truly empty, else the first reason it is a false green.
static func false_green(field: SphereField, c: int) -> String:
	if kind(field, c) != GREEN:
		return ""
	if alive_pieces(field, c) > 0:
		return "pieces"
	if junk_landmark(field, c):
		return "landmark"
	if field.hex_clean[c] == 0:
		return "ledger"
	return ""


## Counts per kind and per false-green reason over a list of tiles.
static func census(field: SphereField, tiles: PackedInt32Array) -> Dictionary:
	var out := {DRY: 0, GREEN: 0, AQUATIC: 0, WATER: 0, DECOR: 0, "false_green": 0, "pieces": 0, "landmark": 0, "ledger": 0}
	for c: int in tiles:
		out[kind(field, c)] += 1
		var why := false_green(field, c)
		if why != "":
			out.false_green += 1
			out[why] += 1
	return out


## The shoreline inside `tiles`: land tiles with a water neighbour, and water tiles with a land one.
static func shore(field: SphereField, tiles: PackedInt32Array) -> Dictionary:
	var land := PackedInt32Array()
	var wet := PackedInt32Array()
	var cs: SphereCells = field.cells
	for c: int in tiles:
		var is_water: bool = cs.state[c] == 5
		for j: int in field.grid.neighbors(c):
			if (cs.state[j] == 5) != is_water:
				if is_water:
					wet.append(c)
				else:
					land.append(c)
				break
	return {"land": land, "water": wet}


## Whether someone standing on dry land can come within `reach` metres of world point `p`:
## p itself is over land, or a point on one of the rings round it (reach, 2/3, 1/3) is.
static func reachable_from_land(field: SphereField, p: Vector3, reach: float) -> bool:
	var cs: SphereCells = field.cells
	var d: Vector3 = p.normalized()
	if cs.state[field.grid.cell_at_exact(d)] != 5:
		return true
	var f: Basis = SphereGrid.frame(d)
	for ring: int in [3, 2, 1]:
		var r: float = reach * float(ring) / 3.0 / field.grid.radius_m
		for k: int in 24:
			var a: float = TAU * float(k) / 24.0
			var q: Vector3 = (d + (f.x * cos(a) + f.z * sin(a)) * r).normalized()
			if cs.state[field.grid.cell_at_exact(q)] != 5:
				return true
	return false


## A water tile's floating pieces (laid now if needed) as (pieces, pieces out of reach from land,
## share of the tile's trash volume out of reach).
static func floating_reach(field: SphereField, c: int, reach: float) -> Dictionary:
	if field.materialized[c] == 0:
		field.materialize(c)
	var n := 0
	var far := 0
	var vol := 0.0
	var far_vol := 0.0
	for pid: int in field.pieces_in(c):
		if field.piece_alive[pid] == 0:
			continue
		n += 1
		vol += field.piece_vol[pid]
		if not reachable_from_land(field, field.piece_pos[pid], reach):
			far += 1
			far_vol += field.piece_vol[pid]
	return {"pieces": n, "far": far, "far_share": far_vol / vol if vol > 0.0 else 0.0}
