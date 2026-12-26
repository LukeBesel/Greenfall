class_name TreasurePlaces
extends RefCounted
## Where a find lies whose entry says by what (data/planets/<id>/treasures.json "by"): "shore" = in a hex that
## touches the water, "high" = in one of the highest hexes near its base. Always on the base's own island, so
## Lumi walks there, and on dry, level ground: SphereTerrain.ground() knows nothing of the slope of a beach,
## and a thing set down on that height hung over the sand or stood in the water. The place is chosen once and
## saved (story/treasures.gd, which looks on its own way when there is no such place here).

const DRY_M: float = 1.6  # so far round it the ground is as dry
const TRIES: int = 8
const HIGH_HEXES: int = 12
const WIDER: Array[float] = [1.0, 1.4, 2.0, 100.0]  # times max_m, one after the other


## {id, pos (in `frame`), hex, yaw, ..} as EasterEggs.plan_spots_cells gives it, or {}. cells = the base's region.
static func plan(frame: Node3D, f: SphereField, d: Dictionary, cells: PackedInt32Array, avoid: Array[Vector3], min_r: float, seed_v: int) -> Dictionary:
	var out_m: Dictionary = {}  # hex -> metres from the pad
	for c: int in island(f, cells, f.grid.cell_at(frame.global_position)):
		if f.hex_hub[c] == 0:
			out_m[c] = frame.to_local(f.hex_center(c)).length()
	for dirty: bool in [true, false]:  # under the trash; on clean land only where there is no trash left
		var before: int = 0
		for k: float in WIDER:
			var near := PackedInt32Array()
			for c: int in out_m:
				if f.is_clean(c) != dirty and float(out_m[c]) < float(d.get("max_m", 120.0)) * k:
					near.append(c)
			if near.size() == before:
				continue  # nothing new so much farther out
			before = near.size()
			var spot: Dictionary = _spot(frame, f, str(d["id"]), shore(f, near) if str(d["by"]) == "shore" else high(f, near), avoid, min_r, seed_v)
			if not spot.is_empty():
				return spot
	return {}


## The land hexes of `cells` that one can walk to from `start` without crossing water.
static func island(f: SphereField, cells: PackedInt32Array, start: int) -> PackedInt32Array:
	var left: Dictionary = {}
	for c: int in cells:
		if not f.is_water(c):
			left[c] = true
	var out := PackedInt32Array()
	if left.erase(start):
		out.append(start)
	var i: int = 0
	while i < out.size():
		for n: int in f.grid.neighbors(out[i]):
			if left.erase(n):
				out.append(n)
		i += 1
	return out


static func by_water(f: SphereField, c: int) -> bool:
	return Array(f.grid.neighbors(c)).any(f.is_water)


static func shore(f: SphereField, cells: PackedInt32Array) -> PackedInt32Array:
	return PackedInt32Array(Array(cells).filter(func(c: int) -> bool: return by_water(f, c)))


## The highest of `cells`, away from the water.
static func high(f: SphereField, cells: PackedInt32Array) -> PackedInt32Array:
	var up: Array = []
	for c: int in cells:
		if not by_water(f, c):
			up.append([f.terrain.height(f.grid.centers[c]), c])
	up.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return PackedInt32Array(up.slice(0, HIGH_HEXES).map(func(e: Array) -> int: return e[1]))


## The ground at p and DRY_M round it is as high as it is said to be: no slope of a beach, no water.
static func dry(f: SphereField, p: Vector3) -> bool:
	var bank: FaunaBank = FaunaBank.of(f)
	var b: Basis = SphereGrid.frame(p.normalized())
	for k: int in 9:
		var a: float = TAU * k / 8.0
		var q: Vector3 = (p + (b.x * cos(a) + b.z * sin(a)) * (DRY_M if k < 8 else 0.0)).normalized()
		if f.is_water(f.grid.cell_at(q)) or bank.dip(q) > 0.005:
			return false
	return true


static func _spot(frame: Node3D, f: SphereField, id: String, cells: PackedInt32Array, avoid: Array[Vector3], min_r: float, seed_v: int) -> Dictionary:
	if cells.is_empty():
		return {}
	for t: int in TRIES:
		var got: Array[Dictionary] = EasterEggs.plan_spots_cells(frame, f, cells, [id], {id: {"min_spawn_dist": min_r}}, avoid, seed_v + t * 1009)
		if not got.is_empty() and dry(f, frame.to_global(got[0]["pos"])):
			return got[0]
	return {}
