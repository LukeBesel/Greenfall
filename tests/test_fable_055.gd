extends GutTest
## [F055] Narrowing down a buried Part (systems/fable/f055/part_search.gd) on a real globe field
## with real rolled Parts and building footprints (fixture as tests/test_target_reach.gd), and on
## a second, plain layout. docs/fable/F055.md.

const PartSearch := preload("res://systems/fable/f055/part_search.gd")

const RANGE_M: float = 16.0   # data/parts.json detector.range
const DIG_M: float = 1.4      # data/parts.json detector.dig_range

var _grid: SphereGrid
var _terrain: SphereTerrain
var _cells: SphereCells
var _field: SphereField
var _ko: YardKeepOut
var _t: TargetReach
var _dir: Vector3
var _fr: Transform3D
var _parts: Array = []     # [{id, dir, found}] from the field's own roll
var _open: Callable


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)
	_cells = SphereCells.new(_grid.cell_count())
	_field = SphereField.new(_grid, _terrain, _cells, 4471)
	_ko = YardKeepOut.new()
	_ko.radius = _terrain.R
	_field.keep_out = _ko.blocks
	_t = TargetReach.for_field(_field)
	var base: Vector3 = Vector3(0.3, 0.8, 0.2).normalized()
	for k: int in 200:
		var d: Vector3 = (base + Vector3(sin(k * 1.7), cos(k * 2.3), sin(k * 0.9)) * 0.01 * k).normalized()
		if _t.why(d) == "" and _t.reach(d) == "":
			_dir = d
			break
	_fr = Transform3D(SphereGrid.frame(_dir), _terrain.ground(_dir))
	# A small town: 14 x 9 m buildings on 22 x 17 m lots, 5 by 5, before any Part is rolled, so
	# the field places its Parts round them the way the game does.
	var lots: Array = []
	for ix: int in range(-2, 3):
		for iz: int in range(-2, 3):
			lots.append([_fr, Rect2(ix * 22.0 - 7.0, iz * 17.0 - 4.5, 14.0, 9.0)])
	_ko.add_world("town", lots)
	for c: int in _grid.cells_within(_dir, 90.0):
		_field._roll_parts(c)
		for i: int in _field.parts_in(c):
			_parts.append({"id": i, "dir": _field.part_pos[i].normalized(), "found": false})
	_open = func(d: Vector3) -> bool: return _t.why(d) == ""


func _dist(p: Dictionary, at: Vector3) -> float:
	return _field.part_distance(int(p["id"]), _terrain.ground(at))


func _rng(seed_n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	return r


## An open place `m` metres from a Part, tried round the compass from a seeded bearing.
func _stand(p: Dictionary, m: float, r: RandomNumberGenerator, open: Callable, radius: float) -> Vector3:
	var d: Vector3 = (p["dir"] as Vector3).normalized()
	var f: Basis = SphereGrid.frame(d)
	var a0: float = r.randf() * TAU
	for k: int in 24:
		var a: float = a0 + TAU * k / 24.0
		var q: Vector3 = (d * radius + (f.x * cos(a) + f.z * sin(a)) * m).normalized()
		if bool(open.call(q)):
			return q
	return Vector3.ZERO


## Walk a search to the Part: scan, go to the open spot of the area nearest its centre (a short
## step at a time, sideways when already there), scan again. Returns what happened.
func _hunt(p: Dictionary, from: Vector3, tier: int, open: Callable, radius: float, dist: Callable, upgrade_at: int = -1) -> Dictionary:
	var s := PartSearch.new(radius, open)
	s.start(from, RANGE_M)
	var at: Vector3 = from
	var walked: float = 0.0
	var first: float = float(dist.call(p, at))
	var last_spots: int = s.spots()
	var out: Dictionary = {"ok": true, "why": "", "scans": 0, "walked": 0.0, "first": first, "after3": -1, "start_spots": last_spots, "found": false}
	for n: int in 14:
		var a: Dictionary = s.scan(at, float(dist.call(p, at)), tier + (1 if upgrade_at >= 0 and n >= upgrade_at else 0))
		out["scans"] = n + 1
		if s.gap_m(p["dir"]) > PartSearch.SLACK_M:
			out["ok"] = false
			out["why"] = "the Part's own spot was ruled out at scan %d (gap %.2f m)" % [n + 1, s.gap_m(p["dir"])]
			return out
		if int(a["spots"]) > last_spots:
			out["ok"] = false
			out["why"] = "the area grew"
			return out
		last_spots = int(a["spots"])
		if not bool(open.call(a["centre"])):
			out["ok"] = false
			out["why"] = "the centre is not open ground"
			return out
		if n == 2:
			out["after3"] = int(a["spots"])
		if float(dist.call(p, at)) <= DIG_M:
			out["found"] = true
			break
		var want: Vector2 = s.to_local(a["centre"])
		var me: Vector2 = s.to_local(at)
		if want.distance_to(me) < 1.0:
			want = me + Vector2(4.0, 0.0).rotated(float(n) * 2.1)
		elif want.distance_to(me) > 6.0:
			want = me + (want - me).normalized() * 6.0
		var best := Vector3.ZERO
		var bd: float = INF
		for q: Vector3 in s.spot_dirs():
			var d: float = s.to_local(q).distance_to(want)
			if d < bd:
				bd = d
				best = q
		walked += s.to_local(best).distance_to(me)
		at = best
	out["walked"] = walked
	out["final_spots"] = s.spots()
	out["final_radius"] = float(s.area()["radius_m"])
	return out


func _median(a: Array) -> float:
	if a.is_empty():
		return -1.0
	a.sort()
	return float(a[a.size() / 2])


# --- Real field ---------------------------------------------------------------------------------

func test_the_field_rolled_real_parts_round_the_buildings() -> void:
	assert_ne(_dir, Vector3.ZERO)
	assert_gt(_parts.size(), 15, "enough rolled Parts to measure on")
	var in_town: int = 0
	for p: Dictionary in _parts:
		assert_true(bool(_open.call(p["dir"])), "the field keeps its own Parts on open ground")
		in_town += 1 if (_fr.affine_inverse() * (_terrain.ground(p["dir"]))).length() < 60.0 else 0
	assert_gt(in_town, 5, "some lie among the buildings")
	gut.p("[F055] %d real Parts rolled within 90 m, %d among the 25 buildings" % [_parts.size(), in_town])


func test_recall_and_narrowing_by_tier_on_the_real_field() -> void:
	var r := _rng(5501)
	var rows: Array = []
	var hunts: int = 0
	for tier: int in 4:
		var after3: Array = []
		var walked: Array = []
		var scans: Array = []
		var found: int = 0
		var n: int = 0
		for p: Dictionary in _parts:
			for trial: int in 2:
				var from: Vector3 = _stand(p, r.randf_range(8.0, 15.0), r, _open, _terrain.R)
				if from == Vector3.ZERO:
					continue
				var h: Dictionary = _hunt(p, from, tier, _open, _terrain.R, _dist)
				if not bool(h["ok"]):
					fail_test("tier %d part %d: %s" % [tier, int(p["id"]), h["why"]])
					return
				after3.append(int(h["after3"]) if int(h["after3"]) >= 0 else int(h["final_spots"]))
				walked.append(float(h["walked"]) / maxf(float(h["first"]), 1.0))
				scans.append(int(h["scans"]))
				found += 1 if bool(h["found"]) else 0
				n += 1
				hunts += 1
		rows.append({"tier": tier, "band_m": PartSearch.band_m(tier), "hunts": n, "found": found, "m2_after_3_scans": _median(after3),
			"walk_ratio": snappedf(_median(walked), 0.01), "scans": _median(scans)})
	for i: int in range(1, rows.size()):
		assert_lte(float(rows[i]["m2_after_3_scans"]), float(rows[i - 1]["m2_after_3_scans"]), "a better scanner leaves a smaller area after the same three scans")
	assert_lt(float(rows[3]["m2_after_3_scans"]), float(rows[0]["m2_after_3_scans"]) * 0.5)
	assert_eq(int(rows[3]["found"]), int(rows[3]["hunts"]), "the top tier walks every hunt to the Part")
	for row: Dictionary in rows:
		gut.p("[F055] %s" % str(row))
	gut.p("[F055] %d hunts: the Part's spot was never ruled out, the area never grew, its centre was always open ground" % hunts)


func test_no_spot_of_any_area_is_inside_a_structure() -> void:
	var r := _rng(5502)
	var spots: int = 0
	var shut_out: int = 0
	for p: Dictionary in _parts:
		var from: Vector3 = _stand(p, 10.0, r, _open, _terrain.R)
		if from == Vector3.ZERO:
			continue
		var s := PartSearch.new(_terrain.R, _open)
		s.start(from, RANGE_M)
		var ring: int = int(ceil(PI * pow(RANGE_M + PartSearch.SLACK_M, 2.0)))
		shut_out += maxi(0, ring - s.spots())
		s.scan(from, _dist(p, from), 1)
		for q: Vector3 in s.spot_dirs():
			if not bool(_open.call(q)):
				fail_test("a spot that is not open ground is in the area")
				return
			var local: Vector3 = _fr.affine_inverse() * _terrain.ground(q)
			for ix: int in range(-2, 3):
				for iz: int in range(-2, 3):
					# Well inside a footprint (1 m from every wall): never a candidate.
					if Rect2(ix * 22.0 - 6.0, iz * 17.0 - 3.5, 12.0, 7.0).has_point(Vector2(local.x, local.z)):
						fail_test("a spot deep inside a building is in the area")
						return
			spots += 1
	assert_gt(spots, 1000)
	assert_gt(shut_out, 500, "the buildings did remove candidates")
	gut.p("[F055] %d area spots checked, none in a structure; about %d lattice spots were shut out by buildings" % [spots, shut_out])


func test_pick_gives_no_phantom_found_hidden_or_impossible_target() -> void:
	var r := _rng(5503)
	var parts: Array = _parts.duplicate(true)
	# Mark a third found, and add Parts that lie in the middle of buildings (an old save, a bad roll).
	for i: int in parts.size():
		parts[i]["found"] = i % 3 == 0
	var bad_ids: Dictionary = {}
	for k: int in 6:
		var mid: Vector3 = (_fr * Vector3((k % 5 - 2) * 22.0, 0.0, (k / 2 - 1) * 17.0)).normalized()
		assert_false(bool(_open.call(mid)))
		parts.append({"id": 9000 + k, "dir": mid, "found": false})
		bad_ids[9000 + k] = true
	var dist := func(p: Dictionary, at: Vector3) -> float:
		return _terrain.ground(p["dir"]).distance_to(_terrain.ground(at))
	var hidden := func(d: Vector3) -> bool: return (_fr.affine_inverse() * _terrain.ground(d)).x < 20.0
	var asked: int = 0
	var none: int = 0
	var flagged: int = 0
	for n: int in 600:
		var at: Vector3 = (_fr * Vector3(r.randf_range(-80, 80), 0.0, r.randf_range(-80, 80))).normalized()
		var got: Dictionary = PartSearch.pick(parts, at, RANGE_M, dist, _open, hidden)
		var want: int = -1
		var wd: float = INF
		for p: Dictionary in parts:
			var d: float = float(dist.call(p, at))
			if bool(p["found"]) or d > RANGE_M or bad_ids.has(int(p["id"])) or not bool(hidden.call(p["dir"])):
				continue
			if d < wd:
				wd = d
				want = int(p["id"])
		assert_eq(int(got["id"]), want)
		for id: int in got["impossible"]:
			assert_true(bad_ids.has(id))
		flagged += (got["impossible"] as Array).size()
		none += 1 if want < 0 else 0
		asked += 1
	assert_gt(none, 50, "many places have nothing to find, and say so")
	assert_gt(flagged, 10, "Parts inside buildings are reported, not hunted")
	gut.p("[F055] %d picks equal the reference: %d with nothing in range, %d reports of Parts inside structures, no found or out-of-signal Part offered" % [asked, none, flagged])


func test_same_scans_same_area_and_an_upgrade_only_shrinks_it() -> void:
	var r := _rng(5504)
	var p: Dictionary = _parts[0]
	var from: Vector3 = _stand(p, 12.0, r, _open, _terrain.R)
	var a: Dictionary = _hunt(p, from, 1, _open, _terrain.R, _dist)
	var b: Dictionary = _hunt(p, from, 1, _open, _terrain.R, _dist)
	assert_eq(var_to_str(a), var_to_str(b), "no randomness: a reload cannot reroll the hint")
	var runs: int = 0
	for q: Dictionary in _parts:
		var at: Vector3 = _stand(q, 12.0, r, _open, _terrain.R)
		if at == Vector3.ZERO:
			continue
		var h: Dictionary = _hunt(q, at, 0, _open, _terrain.R, _dist, 2)  # upgraded after two scans
		assert_true(h["ok"], str(h["why"]))
		runs += 1
	assert_eq(PartSearch.band_m(-2), 10.0)
	assert_eq(PartSearch.band_m(99), 2.0)
	assert_eq(PartSearch.band_m(2, [5.0, 9.0, 7.0] as Array[float]), 5.0, "a higher tier never reads coarser")
	gut.p("[F055] %d hunts with the scanner upgraded mid-search: the area only shrank and kept the Part" % runs)


# --- A second, different layout: flat ground, a walled courtyard, no field ----------------------

func test_a_walled_courtyard_on_plain_ground() -> void:
	var radius: float = 600.0
	var home: Vector3 = Vector3(0.2, 0.5, -0.84).normalized()
	var fr := Transform3D(SphereGrid.frame(home), home * radius)
	var walls: Array[Rect2] = [Rect2(-12, -12, 24, 3), Rect2(-12, 9, 24, 3), Rect2(-12, -12, 3, 24), Rect2(9, -12, 3, 9), Rect2(9, 3, 3, 9), Rect2(20, -30, 10, 60)]
	var open := func(d: Vector3) -> bool:
		var l: Vector3 = fr.affine_inverse() * (d.normalized() * radius / maxf(d.normalized().dot(home), 0.05))
		for w: Rect2 in walls:
			if w.has_point(Vector2(l.x, l.z)):
				return false
		return true
	var dist := func(p: Dictionary, at: Vector3) -> float:
		return (p["dir"] as Vector3).angle_to(at) * radius
	var r := _rng(5505)
	var hunts: int = 0
	var found: int = 0
	for n: int in 60:
		var spot: Vector3 = (fr * Vector3(r.randf_range(-18, 18), 0.0, r.randf_range(-18, 18))).normalized()
		if not bool(open.call(spot)):
			continue
		var p: Dictionary = {"id": n, "dir": spot, "found": false}
		var from: Vector3 = _stand(p, r.randf_range(6.0, 14.0), r, open, radius)
		if from == Vector3.ZERO:
			continue
		for tier: int in [0, 3]:
			var h: Dictionary = _hunt(p, from, tier, open, radius, dist)
			assert_true(h["ok"], "part %d tier %d: %s" % [n, tier, h["why"]])
			found += 1 if bool(h["found"]) else 0
			hunts += 1
	assert_gt(hunts, 60)
	gut.p("[F055] courtyard: %d hunts, %d walked to the Part, the Part never ruled out, no centre in a wall" % [hunts, found])
