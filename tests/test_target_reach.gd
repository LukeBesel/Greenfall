extends GutTest
## [v4world] Owner playtest 3 #55: every target on the globe is reachable. TargetReach on a
## real globe field with building footprints in the keep-out (as the towns register them).

var _grid: SphereGrid
var _terrain: SphereTerrain
var _cells: SphereCells
var _field: SphereField
var _ko: YardKeepOut
var _t: TargetReach
var _dir: Vector3  # an open, dry, flat spot
var _fr: Transform3D


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)
	_cells = SphereCells.new(_grid.cell_count())
	_field = SphereField.new(_grid, _terrain, _cells, 4471)
	_ko = YardKeepOut.new()
	_ko.radius = _terrain.R
	_field.keep_out = _ko.blocks
	_t = TargetReach.for_field(_field)
	# A spot whose ground leads out in every way (searched near a fixed direction).
	var base: Vector3 = Vector3(0.3, 0.8, 0.2).normalized()
	for k: int in 200:
		var d: Vector3 = (base + Vector3(sin(k * 1.7), cos(k * 2.3), sin(k * 0.9)) * 0.01 * k).normalized()
		if _t.why(d) == "" and _t.reach(d) == "" and _flat(d, 40.0):
			_dir = d
			break
	_fr = Transform3D(SphereGrid.frame(_dir), _terrain.ground(_dir))
	# A 14 x 10 m building right on the spot, and a courtyard walled in by four blocks 30 m east.
	_ko.add_world("b", [[_fr, Rect2(-7, -5, 14, 10)]])
	var cx: float = 30.0
	_ko.add_world("court", [
		[_fr, Rect2(cx - 12, -12, 24, 4)], [_fr, Rect2(cx - 12, 8, 24, 4)],
		[_fr, Rect2(cx - 12, -12, 4, 24)], [_fr, Rect2(cx + 8, -12, 4, 24)]])


func _flat(d: Vector3, r: float) -> bool:
	var f: Basis = SphereGrid.frame(d)
	for k: int in 16:
		var a: float = TAU * k / 16.0
		for rr: float in [r * 0.5, r]:
			var q: Vector3 = (d * _terrain.R + (f.x * cos(a) + f.z * sin(a)) * rr).normalized()
			if _t.why(q) != "":
				return false
	return true


func _at(x: float, z: float) -> Vector3:
	return _fr * Vector3(x, 0, z)


func test_found_an_open_spot() -> void:
	assert_ne(_dir, Vector3.ZERO, "the test needs open ground")


func test_inside_a_building_is_unreachable() -> void:
	assert_true(_ko.in_building(_at(0, 0)), "the footprint is in the keep-out")
	assert_eq(_t.why(_at(0, 0)), "building")
	assert_ne(_t.reach(_at(0, 0)), "", "a target in the middle of a building can't be reached")


func test_next_to_a_wall_is_reachable() -> void:
	assert_eq(_t.reach(_at(9.0, 0)), "", "a target 1 m off the grown footprint is fine")
	assert_eq(_t.reach(_at(7.5, 0)), "", "within reach of open ground counts (Lumi reaches 2 m)")


func test_open_spot_leaves_the_building() -> void:
	var s: Vector3 = _t.open_spot(_at(0, 0))
	assert_false(_ko.in_building(s), "moved out of the footprint")
	assert_eq(_t.reach(s), "", "and onto reachable ground")
	assert_lt(_fr.origin.distance_to(s), 12.0, "the nearest open ground, not somewhere far")
	var alt: float = s.length() - (_terrain.R + _terrain.height(s.normalized()))
	assert_almost_eq(alt, 0.0, 0.05, "on the ground")


func test_walled_courtyard_is_shut() -> void:
	var c: Vector3 = _at(30, 0)
	assert_eq(_t.why(c), "", "the courtyard's own ground is free")
	assert_eq(_t.reach(c), "shut", "but walled in on every side")
	var s: Vector3 = _t.open_spot(c)
	assert_eq(_t.reach(s), "", "open_spot leads out of the courtyard")
	var lp: Vector3 = _fr.affine_inverse() * s
	assert_false(absf(lp.x - 30.0) < 8.0 and absf(lp.z) < 8.0, "not left inside the courtyard")


func test_water_is_unreachable() -> void:
	var c: int = _grid.cell_at(_at(-25, 0))
	var was: int = _field.hex_water[c]
	_field.hex_water[c] = 1
	assert_eq(_t.why(_grid.centers[c]), "water")
	var s: Vector3 = _t.open_spot(_grid.centers[c])
	assert_ne(_grid.cell_at(s), c, "moved onto dry ground")
	_field.hex_water[c] = was


func test_keep_out_version_bumps() -> void:
	var v: int = _ko.version
	_ko.add_world("later", [[_fr, Rect2(50, 50, 4, 4)]])
	assert_gt(_ko.version, v, "callers can tell footprints were added")



## A solid block of the planet's site, its foot at the ground at (x, z).
func _block(host: Node3D, x: float, z: float, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.SOLID
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = size
	b.add_child(cs)
	host.add_child(b)
	b.global_transform = Transform3D(_fr.basis, _terrain.ground(_at(x, z).normalized())).translated_local(Vector3(0, size.y * 0.5 - 0.3, 0))


## [planet-shared] Anvil: the rescue moved Lumi off raised slabs he could simply step down from.
func test_a_slab_is_no_pocket_and_a_walled_pit_is_one() -> void:
	var was: String = PlanetCfg.current
	PlanetCfg.current = "anvil"
	var host := Node3D.new()
	add_child_autofree(host)
	_block(host, 0.0, 22.0, Vector3(6, 1.1, 6))  # 0.8 m up
	for w: Array in [[-25.0, 2.5, 6.0, 1.0], [-25.0, -2.5, 6.0, 1.0], [-22.5, 0.0, 1.0, 6.0], [-27.5, 0.0, 1.0, 6.0]]:
		_block(host, w[0], w[1], Vector3(w[2], 2.6, w[3]))
	for i: int in 3:
		await get_tree().physics_frame
	var t: TargetReach = TargetReach.for_field(_field, host.get_world_3d().direct_space_state)
	assert_false(t.shut_in(_at(0.0, 22.0).normalized()), "he steps down off the slab")
	assert_false(t.shut_in(_at(0.0, 27.0).normalized()), "beside it he walks away")
	assert_true(t.shut_in(_at(-25.0, 0.0).normalized()), "four walls hold him")
	PlanetCfg.current = was


## [walkfreeze] The walk out looks at ground later and remembers its answers. This is the plain walk
## it replaced: every answer, and so every beacon, must be the same.
func _plain_escapes(d: Vector3) -> bool:
	d = d.normalized()
	if not _t.is_free(d):
		return false
	var f: Basis = SphereGrid.frame(d)
	var lim: int = int(TargetReach.ESCAPE_M / TargetReach.STEP_M)
	var seen: Dictionary = {Vector2i.ZERO: true}
	var stack: Array[Vector2i] = [Vector2i.ZERO]
	var n: int = 0
	while not stack.is_empty() and n < TargetReach.MAX_FLOOD:
		var at: Vector2i = stack.pop_back()
		n += 1
		if at.length_squared() >= lim * lim:
			return true
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = at + o
			if seen.has(q):
				continue
			seen[q] = true
			if _t.why_ground((d * _terrain.R + (f.x * q.x + f.z * q.y) * TargetReach.STEP_M).normalized()) == "":
				stack.append(q)
	return n >= TargetReach.MAX_FLOOD


func test_quicker_walk_out_gives_the_same_answers() -> void:
	var out: int = 0
	var shut: int = 0
	for x: int in range(-20, 48, 4):
		for z: int in range(-16, 17, 4):
			var d: Vector3 = _at(x, z).normalized()
			var want: bool = _plain_escapes(d)
			assert_eq(_t.escapes(d), want, "at %d, %d" % [x, z])
			assert_eq(_t.escapes(d), want, "and again from memory at %d, %d" % [x, z])
			out += 1 if want else 0
			shut += 0 if want else 1
	assert_gt(out, 0, "some places lead out")
	assert_gt(shut, 0, "some do not")


func test_a_new_building_is_noticed() -> void:
	var c: Vector3 = _at(-60, 0)
	assert_eq(_t.escapes(c.normalized()), _plain_escapes(c.normalized()))
	_ko.add_world("later court", [
		[_fr, Rect2(-72, -12, 24, 4)], [_fr, Rect2(-72, 8, 24, 4)],
		[_fr, Rect2(-72, -12, 4, 24)], [_fr, Rect2(-52, -12, 4, 24)]])
	assert_false(_t.escapes(c.normalized()), "walled in now, whatever was remembered")


## A base on stilts (Tidewell): its deck is ground to stand on. The guide beam for the Workbench stood
## 6 m beside its marked spot, because the probe at the globe's ground was inside the deck.
func test_a_deck_is_ground_and_a_bench_on_it_is_not() -> void:
	var fr := Transform3D(SphereGrid.frame(_dir), _terrain.ground(_dir)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 25))
	var d: Vector3 = fr.origin.normalized()
	fr = Transform3D(SphereGrid.frame(d), _terrain.ground(d))
	_body(fr * Vector3(0, 0.4, 0), fr.basis, Vector3(12, 0.8, 12))
	_body(fr * Vector3(3.5, 1.3, 0), fr.basis, Vector3(2.2, 1.0, 0.8))
	await wait_physics_frames(2)
	var t := TargetReach.for_field(_field, get_viewport().world_3d.direct_space_state)
	assert_eq(t.why(d), "", "the deck's middle is free ground")
	assert_eq(t.why(fr * Vector3(0, 0, 5.2)), "", "so is a spot by its edge")
	assert_eq(t.why(fr * Vector3(3.5, 0, 0)), "solid", "a bench on the deck is not")
	var alone := fr * Vector3(0, 0, -14)
	_body(alone + d * 0.5, fr.basis, Vector3(2.2, 1.0, 0.8))
	await wait_physics_frames(2)
	assert_eq(t.why(alone), "solid", "nor is a bench on the ground")


func _body(at: Vector3, b: Basis, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.WORLD
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	add_child_autofree(body)
	body.global_transform = Transform3D(b, at)


## A corner by a bin (tools/explore.gd, 23 Dec 2026): the gap out is Lumi's width and a hand more, at a
## slant. The quick look calls that shut and lifted him away from places he walks out of. Asked with his
## own body it is open; the same yard with the gap closed is shut either way.
func test_a_slanted_gap_he_fits_is_a_way_out() -> void:
	for wide: float in [1.2, 0.8]:
		var host := Node3D.new()
		add_child(host)
		var yard := Transform3D(_fr.basis, _terrain.ground(_at(-25.0, 25.0).normalized())).rotated_local(Vector3.UP, PI / 4.0)
		for w: Array in [[0.0, 1.5, 4.0, 1.0], [0.0, -1.5, 4.0, 1.0], [-1.5, 0.0, 1.0, 4.0],
				[1.5, 1.0 + wide * 0.5, 1.0, 2.0], [1.5, -1.0 - wide * 0.5, 1.0, 2.0]]:
			var b := StaticBody3D.new()
			b.collision_layer = PhysLayers.PROP
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			(cs.shape as BoxShape3D).size = Vector3(w[2], 2.6, w[3])
			b.add_child(cs)
			host.add_child(b)
			b.global_transform = yard.translated_local(Vector3(w[0], 1.0, w[1]))
		for i: int in 3:
			await get_tree().physics_frame
		var t: TargetReach = TargetReach.for_field(_field, host.get_world_3d().direct_space_state)
		assert_true(t.shut_in(yard.origin), "the quick look finds no way through a slanted gap of %.1f m" % wide)
		assert_eq(t.shut_in_close(yard.origin), wide < 1.0, "his own body and a gap of %.1f m" % wide)
		host.free()
