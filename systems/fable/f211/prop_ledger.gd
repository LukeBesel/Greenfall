extends RefCounted
## [F211] Which hex owns a big prop (a wreck landmark), and whether every way of reaching the
## same ground state shows the same props. Reads the game's SphereField, changes nothing in it.
##
## The game's rules (planet/orbit/sphere_field.gd):
## - A hex rolls at most one landmark, from its own seed, the first time it is laid out, and only
##   while it is dirty (_roll_landmark). Landmarks are not saved.
## - "Junk" landmarks (stove, barrel, can, tank, chair, aircon) go when their hex turns clean.
##   "Scenery" landmarks (covered car, road barrier, tree trunk: Economy.landmark_scenery) stay.

const PERMANENT := "permanent"  # scenery: stays on clean ground
const DEBRIS := "debris"        # junk: goes with its hex


static func kind(model: String) -> String:
	return DEBRIS if Economy.landmark_is_junk(model) else PERMANENT


## The standing landmark of each of `cells`: cell -> {model, kind, pos, radius}.
static func standing(field: SphereField, cells: PackedInt32Array) -> Dictionary:
	var out: Dictionary = {}
	for c: int in cells:
		if not field._cell_landmark.has(c):
			continue
		var lm: Dictionary = field.landmarks[field._cell_landmark[c]]
		out[c] = {"model": str(lm.model), "kind": kind(str(lm.model)), "pos": lm.pos, "radius": maxf(0.0, float(lm.get("clear", 2.2)) - 0.5)}
	return out


## What the same hexes would show had each been laid out while dirty: the hex's own roll, read
## from a field where nothing has been cleaned yet (`fresh`). The reference for "same ground".
static func expected_after_clean(fresh_standing: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for c: int in fresh_standing:
		if fresh_standing[c].kind == PERMANENT:
			out[c] = fresh_standing[c]
	return out


## Cells where two views of the same ground disagree: {cell: [model in a or "", model in b or ""]}.
static func disagreements(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for c: int in a:
		if not b.has(c) or b[c].model != a[c].model:
			out[c] = [a[c].model, str(b[c].model) if b.has(c) else ""]
	for c: int in b:
		if not a.has(c):
			out[c] = ["", b[c].model]
	return out


## Landmarks whose footprint reaches onto a neighbour's ground, and loose pieces of OTHER hexes
## lying inside a landmark's footprint. Returns {"spill": [[cell, neighbour, metres over]],
## "foreign_pieces": [[owner cell of the piece, landmark cell, pid]]}.
static func overlaps(field: SphereField, stand: Dictionary) -> Dictionary:
	var spill: Array = []
	var foreign: Array = []
	var g: SphereGrid = field.grid
	for c: int in stand:
		var s: Dictionary = stand[c]
		var dir: Vector3 = (s.pos as Vector3).normalized()
		for nb: int in g.cells_around(c, 1):
			if nb == c:
				continue
			# Distance from the landmark to the border with nb = half the gap between the two
			# distances to the centres (flat approximation, fine at 8 m hexes on a 1.8 km globe).
			var d_own: float = g.great_circle_m(dir, g.centers[c])
			var d_nb: float = g.great_circle_m(dir, g.centers[nb])
			var gap: float = g.great_circle_m(g.centers[c], g.centers[nb])
			var to_border: float = (d_nb * d_nb - d_own * d_own) / (2.0 * gap)
			if to_border < float(s.radius):
				spill.append([c, nb, float(s.radius) - to_border])
			if nb < field.hex_pieces.size():
				for pid: int in field.pieces_in(nb):
					if field.piece_alive[pid] == 1 and g.great_circle_m(field.piece_pos[pid].normalized(), dir) < float(s.radius):
						foreign.append([nb, c, pid])
	return {"spill": spill, "foreign_pieces": foreign}


## The landmark hex `cell` rolls, whatever its state: the same draws as SphereField._roll_landmark
## (seed [seed_value, cell, 7]), without its "only while dirty" exit. {} when the hex rolls none
## or may not hold one (start area, site street, hub ground, an outpost's cleared ground).
static func roll(field: SphereField, cell: int) -> Dictionary:
	if field.landmark_defs.is_empty() or field.small_only.has(cell) or field.hex_hub[cell] != 0 \
			or field.cells.has_flag(cell, SphereCells.F_SITE):
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([field.seed_value, cell, 7])
	var left: float = rng.randf()
	for d: Dictionary in field.landmark_defs:
		left -= float(d.get("count", 1)) / SphereField.FLAT_DISTRICT_HEXES
		if left > 0.0:
			continue
		var ctr: Vector3 = field.grid.centers[cell]
		var f: Basis = SphereGrid.frame(ctr)
		var off := Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)) * field.hex_size * 0.4
		var dir: Vector3 = (ctr + (f.x * off.x + f.z * off.y) / field.grid.radius_m).normalized()
		var yaw: float = rng.randf() * TAU
		var model: String = str(d["id"])
		if model in ["covered_car", "concrete_road_barrier", "concrete_road_barrier_02"]:
			yaw = (PI * 0.5 if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.25, 0.25)
		var lf: Basis = SphereGrid.frame(dir)
		var clear: float = 2.2
		if AssetLib.has_model(model):
			var bb: AABB = AssetLib.model_aabb(model)
			clear = maxf(bb.size.x, bb.size.z) * 0.5 + 0.5
		if field._clear_hit(dir, clear):
			return {}
		return {"model": model, "pos": field.terrain.ground(dir), "yaw": yaw, "hex": cell, "clear": clear,
			"basis": Basis(lf.y, yaw) * lf, "junk": Economy.landmark_is_junk(model)}
	return {}


## Prototype of the fix: a clean, laid-out hex that holds no landmark gets its permanent one back.
## Debris is never brought back. Returns true when one was placed.
static func restore_permanent(field: SphereField, cell: int) -> bool:
	if field._cell_landmark.has(cell) or field.cells.is_dirty(cell):
		return false
	for lm: Dictionary in field.landmarks:
		if int(lm.hex) == cell:
			return false  # it had one this session and lost it for a reason (marked "gone")
	var lm := roll(field, cell)
	if lm.is_empty() or bool(lm.junk):
		return false
	field._cell_landmark[cell] = field.landmarks.size()
	field.landmarks.append(lm)
	return true
