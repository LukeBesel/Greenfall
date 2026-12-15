extends RefCounted
## [F084] Audit of buried-part sites against walking clearance and the detector's own lookup,
## and a deterministic re-seat for sites that fail.
## - A site fails when Lumi cannot walk to it (TargetReach.reach: inside a building, in water,
##   steep, walled in) or when the game's lookup cannot return it to a player standing on it
##   (SphereField.nearest_part searches the hexes around the player for parts by the hex that
##   OWNS them; a part moved more than its lookup rings from its own hex is never returned).
## - reseat() puts a failing, unclaimed part exactly where a fresh load of the same world would
##   put it now (its rolled spot, moved to the nearest reachable open ground by the game's own
##   rule). It draws no random number, never touches a claimed part and changes no key, kind or
##   worth, so earned finds are not reshuffled.
## - nearest() is nearest_part with the moved parts ("strays") included.
## Not wired into the game.

const HEX_STEP_M: float = 17.3  # the ring width SphereField.nearest_part assumes
const DIG_RANGE_M: float = 1.4  # data/parts.json detector.dig_range
const DETECT_RANGE_M: float = 16.0  # data/parts.json detector.range (x the rarity's signal)


static func lookup_rings(max_dist: float) -> int:
	return int(ceil(max_dist / HEX_STEP_M)) + 1


## Whether SphereField.nearest_part can return part i to a player standing at pos.
static func in_lookup(f: SphereField, i: int, pos: Vector3, max_dist: float) -> bool:
	var own: int = f._part_key[i] >> 2
	return f.grid.cells_around(f.grid.cell_at(pos), lookup_rings(max_dist)).has(own)


## How far a part lies from the centre of the hex that owns it (m).
static func off_centre_m(f: SphereField, i: int) -> float:
	return f.grid.great_circle_m(f.part_pos[i].normalized(), f.grid.centers[f._part_key[i] >> 2])


## The spot the seed rolls for a part before any ground rule moves it: the same draws as
## SphereField._roll_parts (tests/test_fable_084.gd holds the two together).
static func raw_dir(f: SphereField, key: int) -> Vector3:
	var cell := key >> 2
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([f.seed_value, cell, 21])
	rng.randf()
	var ctr: Vector3 = f.grid.centers[cell]
	var fr: Basis = SphereGrid.frame(ctr)
	var d := ctr
	for k: int in (key & 3) + 1:
		var off := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * f.hex_size * 0.6
		d = (ctr + (fr.x * off.x + fr.z * off.y) / f.grid.radius_m).normalized()
		rng.randf()
		rng.randi()
	return d


## Where a fresh load would put the part now (SphereField._part_ground's rule).
static func site(f: SphereField, key: int, t: TargetReach = null) -> Vector3:
	if t == null:
		t = TargetReach.for_field(f)
	var d := raw_dir(f, key)
	if f.part_avoid.is_valid():
		var av: Callable = f.part_avoid
		return t.open_spot(d, func(g: Vector3) -> bool: return bool(av.call(g.normalized())))
	return t.open_spot(d)


## Why the site of part i fails ("" when it is fine): "unreachable: <reason>", "cannot be dug"
## (the lookup misses it even standing on it) or "weak signal" (the lookup misses it from some
## side within detector range).
static func why(f: SphereField, i: int, t: TargetReach = null) -> String:
	if t == null:
		t = TargetReach.for_field(f)
	var p: Vector3 = f.part_pos[i]
	var r := t.reach(p)
	if r != "":
		return "unreachable: " + r
	if not in_lookup(f, i, p, DIG_RANGE_M):
		return "cannot be dug"
	var fr: Basis = SphereGrid.frame(p.normalized())
	var reach_m := DETECT_RANGE_M * 0.75
	for k: int in 8:
		var q: Vector3 = p + (fr.x * cos(k * TAU / 8.0) + fr.z * sin(k * TAU / 8.0)) * reach_m
		if not in_lookup(f, i, q, DETECT_RANGE_M):
			return "weak signal"
	return ""


## Every unclaimed part of the made cells among `cells` whose site fails: [{key, index, why, off_m}].
static func audit(f: SphereField, cells: PackedInt32Array) -> Array[Dictionary]:
	var t := TargetReach.for_field(f)
	var out: Array[Dictionary] = []
	for c: int in cells:
		for i: int in f.parts_in(c):
			if f.part_found[i] == 1:
				continue
			var w := why(f, i, t)
			if w != "":
				out.append({"key": f._part_key[i], "index": i, "why": w, "off_m": off_centre_m(f, i)})
	return out


## Re-seats every failing unclaimed part of `cells` where a fresh load would put it.
## Returns key -> [old position, new position] for the parts that moved.
static func reseat(f: SphereField, cells: PackedInt32Array) -> Dictionary:
	var t := TargetReach.for_field(f)
	var out := {}
	for row: Dictionary in audit(f, cells):
		var i: int = row["index"]
		var to := site(f, row["key"], t)
		if to.distance_to(f.part_pos[i]) > 0.01:
			out[row["key"]] = [f.part_pos[i], to]
			f.part_pos[i] = to
	return out


## Unclaimed parts of `cells` lying outside the first ring of the hex that owns them: the ones
## nearest_part can miss. Keep the list and pass it to nearest().
static func strays(f: SphereField, cells: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: int in cells:
		for i: int in f.parts_in(c):
			if f.part_found[i] == 0 and not f.grid.cells_around(c, 1).has(f.grid.cell_at(f.part_pos[i])):
				out.append(i)
	return out


## SphereField.nearest_part, with the strays looked at too.
static func nearest(f: SphereField, pos: Vector3, max_dist: float, stray: PackedInt32Array) -> int:
	var best := f.nearest_part(pos, max_dist)
	var best_d := f.part_distance(best, pos) if best >= 0 else max_dist
	for i: int in stray:
		if f.part_found[i] == 1:
			continue
		var d := f.part_distance(i, pos)
		if d < best_d:
			best_d = d
			best = i
	return best
