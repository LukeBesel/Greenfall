extends GutTest
## [v8hex] Owner item (Nov 13): "This starter hex i cleared but it says 94% and i dont get
## anything". The leftover rule, the bite check, the heal's force_clean and the junk-only clear box
## (the First Seed greenhouse's ground). The in-game audit is `--hex-audit` (CLAUDE.md).

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _field() -> SphereField:
	var cells := SphereCells.new(_grid.cell_count())
	for c: int in _grid.cell_count():
		cells.set_junk(c, 1.0)
	return SphereField.new(_grid, _terrain, cells, 4471)


func test_audit_respects_lift_only_outside_the_starter_area() -> void:
	var f := _field()
	var c := _grid.cell_at(Vector3(0.4, 0.6, -0.7).normalized())
	f.materialize(c)
	var check := HexLeftovers.new()
	check.field = f
	check.reach = TargetReach.for_field(f)
	var audit := HexAudit.new()
	autofree(audit)
	var ids := f.pieces_in(c)
	assert_gt(ids.size(), 1)
	for pid: int in ids:
		f.piece_size[pid] = Pace.SIZE_MEDIUM
	f.piece_size[ids[0]] = Pace.SIZE_LARGE
	var base := audit.audit_hex(check, c, false, Transform3D.IDENTITY)
	var medium := audit.audit_hex(check, c, false, Transform3D.IDENTITY, Pace.SIZE_MEDIUM)
	var heavy := audit.audit_hex(check, c, false, Transform3D.IDENTITY, Pace.SIZE_LARGE)
	assert_eq(base["take"], 0)
	assert_gt(base["why"]["big"], medium["why"]["big"])
	assert_almost_eq(float(medium["why"]["big"]), f.piece_vol[ids[0]], 0.0001)
	assert_false(heavy["why"].has("big"))
	f.small_only[c] = true
	var starter := audit.audit_hex(check, c, false, Transform3D.IDENTITY, Pace.SIZE_LARGE)
	assert_eq(starter["why"], base["why"], "an upgraded test still catches oversized starter junk")


func test_tidy_extends_one_ring_around_the_yard_without_moving_the_lift_gate() -> void:
	var f := _field()
	var c := _grid.cell_at(Vector3(0.4, 0.6, -0.7).normalized())
	var ring := _grid.neighbors(c)
	f.small_only[c] = true
	f.hex_water[ring[0]] = 1
	f.hex_hub[ring[1]] = 1
	var cells := StartJunkTidy.coverage(f)
	assert_true(cells.has(c))
	assert_false(cells.has(ring[0]))
	assert_false(cells.has(ring[1]))
	for i: int in range(2, ring.size()):
		assert_true(cells.has(ring[i]))
	assert_eq(cells.size(), 1 + ring.size() - 2, "no spreading out to a second ring")
	assert_eq(f.small_only.size(), 1, "outside a starter hex the bigger pieces still need Lift")
	assert_eq(f.materialized[ring[2]], 0, "the tidy never forces distant junk into memory")


## Takes pieces of cell c (in list order) until it is at least `upto` cleared. Returns whether it flipped.
func _take_until(f: SphereField, c: int, upto: float) -> bool:
	for pid: int in f.pieces_in(c):
		if f.removed_fraction(c) >= upto:
			break
		if f.piece_alive[pid] == 1 and f.remove_piece(pid):
			return true
	return false


func test_hidden_leftovers_clear_the_hex() -> void:
	var f := _field()
	var c: int = _grid.cell_at(Vector3(0.4, 0.6, -0.7).normalized())
	f.materialize(c)
	f.leftover_from = 0.8
	var hidden: Dictionary = {}
	f.leftover_check = func(pid: int) -> bool: return not hidden.has(pid)
	assert_false(_take_until(f, c, 0.85), "findable pieces left: no flip below 95%")
	assert_eq(f.hex_clean[c], 0)
	var flips: Array = []
	f.hex_became_clean.connect(func(id: int) -> void: flips.append(id))
	var last: int = -1
	for pid: int in f.pieces_in(c):  # the rest hide (under a bench, in a wall) except one
		if f.piece_alive[pid] == 1:
			hidden[pid] = true
			last = pid
	hidden.erase(last)
	assert_true(f.remove_piece(last), "the last findable piece taken: the hex is clean")
	assert_eq(f.hex_clean[c], 1)
	assert_eq(flips, [c], "pays like any clean hex (hex_became_clean)")
	var alive: int = 0
	for pid: int in f.pieces_in(c):
		alive += f.piece_alive[pid]
	assert_eq(alive, 0, "hidden leftovers swept")


func test_rule_waits_for_leftover_from() -> void:
	var f := _field()
	var c: int = _grid.cell_at(Vector3(-0.2, 0.9, 0.3).normalized())
	f.materialize(c)
	f.leftover_from = 0.8
	f.leftover_check = func(_pid: int) -> bool: return false  # nothing findable
	var pids: PackedInt32Array = f.pieces_in(c)
	assert_false(f.remove_piece(pids[0]), "early in a hex the rule doesn't fire")
	assert_true(_take_until(f, c, 0.99), "it fires once 80% is cleared")
	assert_almost_eq(f.removed_fraction(c), 1.0, 0.001)


func test_lakes_keep_their_floaters() -> void:
	var f := _field()
	var c: int = -1
	for i: int in f.hex_count():
		if f.hex_water[i] == 1 and f.cells.junk[i] > 0.5:
			c = i
			break
	if c < 0:
		pass_test("no lake cell on this grid")
		return
	f.materialize(c)
	f.leftover_check = func(_pid: int) -> bool: return false
	assert_false(f._leftover_flip(c), "lakes wait for Hover Jets (not the leftover rule)")


func test_bite_over_95_flips() -> void:
	var f := _field()
	var c: int = _grid.cell_at(Vector3(0.7, -0.1, 0.7).normalized())
	f.materialize(c)
	f.hex_left[c] = f.hex_total[c] * 0.049  # a bite carried it past 95% without a piece going
	assert_true(f.check_clean(c), "check_clean flips it")
	assert_eq(f.hex_clean[c], 1)
	assert_false(f.check_clean(c), "once")


func test_force_clean_for_the_heal() -> void:
	var f := _field()
	var c: int = _grid.cell_at(Vector3(-0.6, -0.6, 0.5).normalized())
	f.cells.set_junk(c, 0.06)  # the owner's save: 94% cleared, saved
	var n0: int = f.cleaned_count
	assert_true(f.force_clean(c))
	assert_eq(f.hex_clean[c], 1)
	assert_eq(f.cleaned_count, n0 + 1)
	assert_false(f.force_clean(c), "a clean hex stays as it is")


func test_big_prop_check_leaves_out_the_yards_own_litter() -> void:
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	var at := Vector3(0, 1800, 0)
	globe.sites.assign([{"transform": Transform3D(Basis(), at)}])
	var world := Node3D.new()
	add_child_autofree(world)
	var litter := Node3D.new()
	world.add_child(litter)
	var crate := MeshInstance3D.new()
	crate.name = "crate_parts"
	crate.mesh = BoxMesh.new()
	litter.add_child(crate)
	crate.global_position = at + Vector3(7, 0, 3)
	assert_eq(StartArea.junk_props(globe, world).size(), 1, "a crate Lumi can't take")
	litter.add_to_group("local_salvage")
	assert_eq(StartArea.junk_props(globe, world), [], "one the scoop takes bit by bit")


func test_clear_box_keeps_junk_off_but_lets_lumi_in() -> void:
	var c0: int = _grid.cell_at(Vector3(0.1, 0.95, 0.2).normalized())
	var xf := Transform3D(SphereGrid.frame(_grid.centers[c0]), _terrain.ground(_grid.centers[c0]))
	var k := YardKeepOut.new()
	k.xf_inv = xf.affine_inverse()
	k.radius = _terrain.R
	var bx := Transform3D(xf.basis.rotated(xf.basis.y.normalized(), 0.5), xf * Vector3(14.0, 0.0, 11.0))
	k.add_clear_box(bx, Vector2(3.7, 5.2))
	var inside: Vector3 = (bx * Vector3(2.0, 0.0, -4.0)).normalized()
	var outside: Vector3 = (bx * Vector3(5.0, 0.0, 0.0)).normalized()
	assert_true(k.blocks(inside), "no junk in the greenhouse")
	assert_false(k.in_building(inside), "but it isn't a building (the seed tin must stay reachable)")
	assert_false(k.blocks(outside))


func test_start_area_data() -> void:
	assert_gte(StartArea.radius_m(), YardKeepOut.SMALL_ONLY_M, "at least the old 40 m")
	assert_between(StartArea.leftover_from(), 0.5, 0.95)
	assert_gte(StartArea.heal_from(), StartArea.leftover_from())
	assert_false((StartArea.cfg().get("junk_look", []) as Array).is_empty())


class TidyWorld extends Node3D:
	var field: SphereField
	var patch: Node3D


func test_tidy_queues_only_start_hexes_and_releases_the_field_on_unload() -> void:
	var w := TidyWorld.new()
	var so := SliceOrbit.new()
	w.add_child(so)
	so.w = w
	so.globe = OrbitPlanet.new()
	w.add_child(so.globe)
	w.field = _field()
	so.globe.field = w.field
	w.field.small_only[1] = true
	var tidy := StartJunkTidy.attach(so)
	tidy.start(null)
	w.field.after_lay.call(0)
	w.field.after_lay.call(1)
	assert_eq(tidy._q, [1] as Array[int])
	var observed: WeakRef = weakref(w.field)
	w.free()
	assert_null(observed.get_ref(), "the former field and its texture can be released")


## The start area's big-prop check reads a pool's copies where they stand. A headless run gets the
## identity back from a MultiMesh, so a barrel anywhere on the planet counted as one at the pad.
func test_big_prop_check_knows_where_pooled_junk_stands() -> void:
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	var at := Vector3(0, 1800, 0)
	globe.sites.assign([{"transform": Transform3D(Basis(), at)}])
	var world := Node3D.new()
	add_child_autofree(world)
	var pool := InstancePool.new()
	world.add_child(pool)
	var g: int = pool.group("barrel", func() -> Mesh: return BoxMesh.new())
	var far: int = pool.add(g, Transform3D(Basis(), at + Vector3(StartArea.radius_m() + 30.0, 0, 0)))
	assert_eq(StartArea.junk_props(globe, world), [], "a barrel outside the start area is no fault")
	pool.add(g, Transform3D(Basis(), at + Vector3(7, 0, 3)))
	pool.drop(far)
	var found: Array = StartArea.junk_props(globe, world)
	assert_eq(found.size(), 1, "a barrel by the pad is")
	if found.size() == 1:
		assert_almost_eq((found[0][1] as Vector3).distance_to(Vector3(7, 0, 3)), 0.0, 0.001)


## Trash under a building the player placed goes with it. Pushed out like the rest, a wide hall's
## would lie in one heap before its own door.
func test_bare_ground_takes_its_trash_away() -> void:
	var site := {"pos": Vector3(0, 100, 0), "basis": Basis()}
	var k := YardKeepOut.new()
	k.radius = 100.0
	k.xf_inv = Transform3D(Basis(), site["pos"]).affine_inverse()
	k.add_clear_box(Transform3D(Basis(), site["pos"]), Vector2(3.0, 3.0))
	k.add_clear_box(Transform3D(Basis(), Vector3(10, 100, 0)), Vector2(3.0, 3.0), true)
	assert_true(k.blocks(Vector3(0, 1, 0)), "the greenhouse's ground is kept clear")
	assert_false(k.bare_ground(Vector3(0, 1, 0)), "but its trash moves aside")
	assert_true(k.bare_ground(Vector3(10, 100, 0)), "the hall's trash goes")
	assert_false(k.bare_ground(Vector3(20, 100, 0)), "and nothing beyond its walls")


## Rime's story ice stands bases away from the pad: its cleared ground must be where it stands, all of
## it, and not also on the pad's side of the planet or out beyond its bank.
func test_ground_cleared_far_from_the_pad_is_only_where_it_stands() -> void:
	var k := YardKeepOut.new()
	k.radius = 3000.0
	k.xf_inv = Transform3D(Basis(), Vector3(0, k.radius, 0)).affine_inverse()
	for deg: float in [60.0, 88.0, 150.0]:
		k.boxes.clear()
		var at: Vector3 = Vector3.UP.rotated(Vector3.BACK, deg_to_rad(deg))
		k.add_clear_box(Transform3D(SphereGrid.frame(at), at * k.radius), Vector2(20.0, 20.0), true)
		assert_true(k.bare_ground(at), "%d degrees out: the middle" % deg)
		var out: Vector3 = at.rotated(Vector3.BACK, 60.0 / k.radius)
		assert_false(k.bare_ground(out), "%d degrees out: 60 m on lies trash" % deg)
		assert_false(k.blocks(out), "%d degrees out: and new trash is laid there" % deg)
		assert_false(k.blocks(Vector3(at.x, -at.y, at.z)), "%d degrees out: nothing on the other side of the planet" % deg)
