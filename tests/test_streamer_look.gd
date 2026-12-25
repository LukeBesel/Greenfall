extends GutTest
## [perf] The ground streamer looks round every 0.15 s: which chunks to load, which of them need a
## solid floor, and the near ring of every robot. It asks for the height under a centre once per look
## (it asked again for every wanted chunk), and finds the same chunks and floors as before.

const ROBOTS := 48

var _grid: SphereGrid
var _land: CountedTerrain
var _rng := RandomNumberGenerator.new()


class CountedTerrain extends SphereTerrain:
	var asked: int = 0

	func height(dir: Vector3) -> float:
		asked += 1
		return super.height(dir)


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_land = CountedTerrain.new(_grid, 4471)


func before_each() -> void:
	_rng.seed = 77


func _streamer(land: SphereTerrain = _land) -> SphereStreamer:
	var s := SphereStreamer.new()
	add_child_autofree(s)
	s.set_process(false)
	s.setup(_grid, land, SphereCells.new(_grid.cell_count()), ShaderMaterial.new(), true)
	return s


func _beside(dir: Vector3, metres: float) -> Vector3:
	return (dir + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * (metres / _grid.radius_m)).normalized()


func _put(s: SphereStreamer, key: String, dir: Vector3, up: float, kind: int = SphereStreamer.BODY, ring: float = -1.0) -> void:
	s.set_centre(key, _land.ground(dir) + dir * up, kind, ring)


## Lumi, the camera and the robots round a yard; every eighth one is high in the air.
func _crowd(s: SphereStreamer, yard: Vector3) -> void:
	_put(s, "view", yard, 9.0, SphereStreamer.VIEW)
	_put(s, "lumi", yard, 1.0)
	for i: int in ROBOTS:
		_put(s, "bot:%d" % i, _beside(yard, 250.0), 400.0 if i % 8 == 7 else 0.0, SphereStreamer.BODY, 30.0)


# --- The rules as they were ---------------------------------------------------------------------

func _old_desired(s: SphereStreamer) -> Dictionary:
	var want: Dictionary = {}
	var view_pos := Vector3.ZERO
	var have_view: bool = false
	for key: Variant in s._centres:
		var c: Dictionary = s._centres[key]
		if int(c["kind"]) == SphereStreamer.VIEW:
			view_pos = c["pos"]
			have_view = true
	var R: float = _land.R
	if have_view:
		var vd: Vector3 = view_pos.normalized()
		var alt: float = maxf(2.0, _land.altitude(view_pos))
		if alt < s.shell_only_alt:
			var hmax: float = _land.macro_amp + _land.detail_amp
			var horizon: float = sqrt(2.0 * R * (alt + hmax) + alt * alt) + sqrt(2.0 * R * hmax * 2.0)
			var far: float = minf(horizon, s.far_m)
			for c: int in _grid.chunks_within(vd, far + s.hysteresis_m):
				var d: float = maxf(0.0, (_grid.chunk_center[c].angle_to(vd) - _grid.chunk_radius[c]) * R)
				var cur: int = s.loaded_lod(c)
				if d < s.lod0_m + (s.hysteresis_m if cur == 0 else 0.0):
					want[c] = 0
				elif d < s.lod1_m + (s.hysteresis_m if cur == 1 else 0.0):
					want[c] = 1
				elif d < far + (s.hysteresis_m if cur >= 0 else 0.0):
					want[c] = 2
	for key: Variant in s._centres:
		var cc: Dictionary = s._centres[key]
		if _land.altitude(cc["pos"]) > s.collide_m * 2.0:
			continue
		for c: int in _grid.chunks_within((cc["pos"] as Vector3).normalized(), s.collide_m + s.hysteresis_m * 0.5):
			want[c] = 0
	return want


func _old_solid(s: SphereStreamer, c: int) -> bool:
	for key: Variant in s._centres:
		var p: Vector3 = (s._centres[key] as Dictionary)["pos"]
		if _land.altitude(p) > s.collide_m * 2.0:
			continue
		if (_grid.chunk_center[c].angle_to(p.normalized()) - _grid.chunk_radius[c]) * _land.R < s.collide_m + s.hysteresis_m * 0.5:
			return true
	return false


func _old_ring(s: SphereStreamer) -> PackedInt32Array:
	var seen: Dictionary = {}
	var out := PackedInt32Array()
	for key: Variant in s._centres:
		var cc: Dictionary = s._centres[key]
		var pos: Vector3 = cc["pos"]
		var rm: float = float(cc["ring_m"]) if float(cc.get("ring_m", -1.0)) >= 0.0 else s.near_m
		if rm <= 0.0 or _land.altitude(pos) >= rm * 2.0:
			continue
		# The ring is laid when a centre enters a cell and stays while it is in that cell.
		for c: int in (cc["ring"] as PackedInt32Array):
			if not seen.has(c):
				seen[c] = true
				out.append(c)
	return out


# --- Tests ----------------------------------------------------------------------------------------

func test_the_same_chunks_and_floors_while_everybody_moves() -> void:
	var s: SphereStreamer = _streamer()
	var yard: Vector3 = _grid.centers[900]
	_crowd(s, yard)
	var wrong: Array[String] = []
	var solid_n: int = 0
	for look: int in 40:
		if look == 15:  # one robot goes home, another comes near
			s.remove_centre("bot:3")
			_put(s, "bot:new", _beside(yard, 100.0), 0.0, SphereStreamer.BODY, 30.0)
		if look == 25:  # the whole yard changes: a flight to another base
			_crowd(s, _grid.centers[4000])
		for key: String in s._centres.keys():
			var p: Vector3 = (s._centres[key] as Dictionary)["pos"]
			var up: float = _land.altitude(p)
			var far: float = 300.0 if _rng.randf() < 0.03 else 6.0
			var ring: float = float((s._centres[key] as Dictionary).get("ring_m", -1.0))
			_put(s, key, _beside(p.normalized(), far), up, SphereStreamer.VIEW if key == "view" else SphereStreamer.BODY, ring)
		var want: Dictionary = _old_desired(s)
		s._update_wants()
		if s._want.keys() != want.keys() or s._want.values() != want.values():
			wrong.append("look %d: other chunks" % look)
		var solid: Variant = s.get("_solid")
		for c: int in want:
			var old: bool = _old_solid(s, c)
			solid_n += 1 if old else 0
			if not solid is Dictionary or (solid as Dictionary).has(c) != old:
				wrong.append("look %d: floor of chunk %d" % [look, c])
		if s.near_cells() != _old_ring(s):
			wrong.append("look %d: other near ring" % look)
	assert_eq(wrong.slice(0, 5), [] as Array[String])
	assert_gt(solid_n, 100, "there were floors to compare")


func test_one_height_for_each_centre() -> void:
	var s: SphereStreamer = _streamer()
	_crowd(s, _grid.centers[900])
	_land.asked = 0
	s._update_wants()
	assert_eq(_land.asked, ROBOTS + 2, "one for each robot, one for Lumi, one for the camera")


func test_floors_come_and_go_with_the_robots() -> void:
	var s: SphereStreamer = _streamer(SphereTerrain.new(_grid, 4471))  # built on worker threads: not the counted one
	s.lod0_m = 120.0
	s.lod1_m = 200.0
	s.far_m = 300.0
	var yard: Vector3 = _grid.centers[900]
	_put(s, "view", yard, 9.0, SphereStreamer.VIEW)
	_put(s, "lumi", yard, 1.0)
	var out_there: Vector3 = _land.local_to_dir(900, 600.0, 0.0)
	for there: bool in [false, true, false]:
		if there:
			_put(s, "bot:1", out_there, 0.0, SphereStreamer.BODY, 30.0)
		else:
			s.remove_centre("bot:1")
		s.settle()
		var wrong: int = 0
		for c: int in s._chunks:
			if s.has_collision(c) != _old_solid(s, c):
				wrong += 1
		assert_eq(wrong, 0, "a solid floor under everybody and nowhere else")
		assert_true(s.has_collision(_grid.cell_chunk[900]), "Lumi's")
		assert_eq(s.has_collision(_grid.cell_chunk[_grid.cell_at(out_there)]), there, "the robot's")


func test_what_it_costs() -> void:
	var s: SphereStreamer = _streamer()
	_crowd(s, _grid.centers[900])
	s._update_wants()
	var looks: int = 20
	var t0: int = Time.get_ticks_usec()
	for i: int in looks:
		var want: Dictionary = _old_desired(s)
		for c: int in want:
			_old_solid(s, c)
	var before: float = (Time.get_ticks_usec() - t0) / float(looks)
	t0 = Time.get_ticks_usec()
	for i: int in looks:
		s.desired()
	var now: float = (Time.get_ticks_usec() - t0) / float(looks)
	gut.p("[cost] one look round with %d robots: %.0f us before, %.0f us now" % [ROBOTS, before, now])
	pass_test("a printed timing, no verdict: other programs may be busy")
