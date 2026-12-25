extends GutTest
## Lumi's earlier bodies (player/designs/) and the rocket pieces of the ship (art/ship_pieces/ship_pieces.gd):
## each one builds whole, has a sensible size and place, stays inside its share of triangles, and is gone when
## freed. How they look is not judged here, only that nothing about them is broken.

const Check := preload("res://tests/support/model_check.gd")
const BODIES := "res://player/designs"

## The same limits as tools/art_guard.gd (docs/ART_BASELINE.md).
const LUMI_TRIS: int = 150000
const SHIP_TRIS: int = 200000
const PIECE_TRIS: int = 60000

const ALL: Array[String] = ["thrusters", "plates", "cell", "fuel", "chart"]


# --- Lumi's earlier bodies ---------------------------------------------------------------------

func _bodies() -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(BODIES):
		if f.get_extension() == "gd":
			out.append(f.get_basename())
	return out


func _body(name: String) -> Node3D:
	var b: Node3D = (load("%s/%s.gd" % [BODIES, name]) as GDScript).new()
	b.name = name
	add_child(b)  # they build themselves in _ready
	return b


func test_every_old_body_is_whole_and_stands_on_the_ground() -> void:
	for name: String in _bodies():
		var b: Node3D = _body(name)
		var m: Dictionary = Check.measure(b)
		var box: AABB = m["box"]
		gut.p("%s: %d triangles in %d meshes, %s" % [name, m["tris"], m["meshes"], box])
		assert_eq(m["faults"], PackedStringArray(), "%s has no fault" % name)
		assert_between(int(m["tris"]), 1000, LUMI_TRIS, "%s stays inside Lumi's share" % name)
		assert_between(box.position.y, -0.06, 0.06, "%s stands on the ground" % name)
		assert_between(box.end.y, 0.7, 1.9, "%s is as tall as Lumi may be" % name)
		assert_between(box.size.z, 0.5, 1.8, "%s: its length" % name)
		assert_between(box.size.x, 0.4, 1.7, "%s: its width" % name)
		assert_lt(absf(box.get_center().x), 0.25, "%s stands in the middle" % name)
		b.free()


## Where the game hangs lids, steam and light on a body.
func test_the_points_of_an_old_body_lie_on_it() -> void:
	for name: String in _bodies():
		var b: Node3D = _body(name)
		var near: AABB = (Check.measure(b)["box"] as AABB).grow(0.25)
		for point: String in ["chest_point", "back_hatch_point", "stack_point", "lens_point"]:
			assert_true(b.get(point) is Vector3 and near.has_point(b.get(point)), "%s: %s" % [name, point])
		var vents: Array = b.get("vent_points")
		assert_gt(vents.size(), 0, "%s has vents" % name)
		for v: Vector3 in vents:
			assert_true(near.has_point(v), "%s: a vent at %s" % [name, v])
		b.free()


func test_an_old_body_stays_whole_while_it_works() -> void:
	for name: String in _bodies():
		var b: Node3D = _body(name)
		var rest: AABB = Check.measure(b)["box"]
		b.call("look_toward", Vector3(3, 1, -4))
		b.call("set_happy", 1.0)
		b.call("set_rust", 0.6)
		b.call("flash")
		b.call("shudder", 0.5)
		b.call("squash", 1.0)
		for i: int in 40:
			b.call("set_motion", 4.0, 0.8, Vector2(2.0, -3.0), 0.05)
			b.call("set_scooping", i < 25)
			b.call("set_fill", i / 30.0, [0.7, 1.0])
			b.call("press", i / 40.0)
			b.call("open_hatch", i / 40.0)
			b.call("_process", 0.05)
		b.call("look_toward", null)
		b.call("_process", 0.05)
		var m: Dictionary = Check.measure(b)
		assert_eq(m["faults"], PackedStringArray(), "%s has no fault after two busy seconds" % name)
		assert_true(rest.grow(0.6).encloses(m["box"]), "%s holds together: %s, at rest %s" % [name, m["box"], rest])
		assert_true(b.transform.is_equal_approx(Transform3D.IDENTITY), "%s does not wander off by itself" % name)
		b.free()


func test_a_freed_body_leaves_nothing_behind() -> void:
	for name: String in _bodies():
		var before: int = Check.orphans()
		var b: Node3D = _body(name)
		var ids: PackedInt64Array = Check.ids(b)
		assert_eq(Check.orphans(), before, "%s: every part hangs on the body" % name)
		b.free()
		assert_eq(Check.left(ids), 0, "%s is gone" % name)
		assert_eq(Check.orphans(), before, "%s left no loose part" % name)


# --- The ship's pieces -------------------------------------------------------------------------

func _ship(tier: int, pieces: Array, condition: int) -> ShipModel:
	var s := ShipModel.new()
	add_child(s)
	s.set_look(tier, PackedStringArray(pieces), condition)
	return s


## Flames reach far behind the ship, and trails that nobody sees are laid out from the start.
func _not_hull(n: Node) -> bool:
	return n is RocketPlume or (n is Node3D and not (n as Node3D).visible)


## The room a ship of this look may take: what the pad and the cameras count on, and a little more.
func _room(tier: int) -> AABB:
	var e: Vector2 = ShipModel.extent(tier)
	var mid: float = (e.x - 6.4) * 0.5 - 0.1
	return AABB(Vector3(-e.y, -0.15, mid - e.x * 0.5), Vector3(e.y * 2.0, 5.0, e.x)).grow(0.8)


func test_the_list_here_is_the_ships_own() -> void:
	assert_eq(ALL, ShipModel.PIECES, "a new piece needs its place in this test")


func test_a_ship_with_all_its_pieces_is_whole_in_every_condition() -> void:
	for tier: int in [1, 4, ShipTiers.MAX_LOOK]:
		for condition: int in [ShipModel.COND_SOUND, ShipModel.COND_WRECK, ShipModel.COND_PATCHED]:
			var what: String = "Mk %d, %s" % [tier, ["sound", "wreck", "patched"][condition]]
			var s: ShipModel = _ship(tier, ALL, condition)
			var m: Dictionary = Check.measure(s, null, _not_hull)
			var box: AABB = m["box"]
			gut.p("%s: %d triangles in %d meshes, %s" % [what, m["tris"], m["meshes"], box])
			assert_eq(m["faults"], PackedStringArray(), "%s has no fault" % what)
			assert_between(int(m["tris"]), 5000, SHIP_TRIS, "%s stays inside its share" % what)
			assert_true(_room(tier).encloses(box), "%s keeps to its pad: %s" % [what, box])
			if condition == ShipModel.COND_WRECK:
				assert_between(box.position.y, -0.9, 0.2, "%s lies in the ground, not above it" % what)
			else:
				assert_between(box.position.y, -0.12, 0.12, "%s stands on its gear" % what)
			s.free()


func test_each_piece_alone_sits_where_it_belongs() -> void:
	for tier: int in [1, ShipTiers.MAX_LOOK]:
		var at: Dictionary = {}
		for id: String in ALL:
			var what: String = "%s on Mk %d" % [id, tier]
			var s: ShipModel = _ship(tier, [id], ShipModel.COND_PATCHED)
			var n: Node3D = s.piece_node(id)
			assert_not_null(n, "%s is there" % what)
			if n == null:
				s.free()
				continue
			for other: String in ALL:
				assert_eq(s.piece_node(other) != null, other == id, "%s comes without %s" % [what, other])
			var m: Dictionary = Check.measure(n, s, _not_hull)
			var box: AABB = m["box"]
			at[id] = box.get_center()
			gut.p("%s: %d triangles in %d meshes, %s" % [what, m["tris"], m["meshes"], box])
			assert_eq(m["faults"], PackedStringArray(), "%s has no fault" % what)
			assert_between(int(m["tris"]), 50, PIECE_TRIS, "%s stays light" % what)
			assert_true(_room(tier).encloses(box), "%s stays on the ship: %s" % [what, box])
			assert_gt(box.position.y, 0.0, "%s does not touch the ground" % what)
			assert_gt(box.get_longest_axis_size(), 0.3, "%s is big enough to see" % what)
			s.free()
		if at.size() < ALL.size():
			continue
		for id: String in ["thrusters", "fuel"]:
			assert_almost_eq((at[id] as Vector3).x, 0.0, 0.15, "%s: one on each side" % id)
		assert_lt((at["thrusters"] as Vector3).z, 0.0, "the engines push from behind")
		assert_lt((at["fuel"] as Vector3).y, (at["cell"] as Vector3).y, "the tanks hang lower than the cell on the back")
		assert_gt((at["chart"] as Vector3).z, (at["cell"] as Vector3).z, "the dish looks ahead, in front of the cell")


func test_pieces_come_off_again() -> void:
	var plain: ShipModel = _ship(1, [], ShipModel.COND_SOUND)
	var want: Dictionary = Check.measure(plain, null, _not_hull)
	plain.free()
	var s: ShipModel = _ship(1, ALL, ShipModel.COND_PATCHED)
	assert_gt(int(Check.measure(s, null, _not_hull)["tris"]), int(want["tris"]), "the pieces can be seen")
	var ids := PackedInt64Array()
	for id: String in ALL:
		ids.append_array(Check.ids(s.piece_node(id)))
	s.set_look(1, PackedStringArray(), ShipModel.COND_SOUND)
	assert_eq(Check.left(ids), 0, "every part of the pieces is gone")
	for id: String in ALL:
		assert_null(s.piece_node(id), "%s is off" % id)
	assert_null(s.find_child("Pieces", true, false), "and nothing holds a place for them")
	var now: Dictionary = Check.measure(s, null, _not_hull)
	assert_eq(now["tris"], want["tris"], "the plain ship again")
	assert_eq(now["meshes"], want["meshes"])
	s.free()


func test_a_ship_with_pieces_stays_whole_while_it_starts() -> void:
	var s: ShipModel = _ship(ShipTiers.MAX_LOOK, ALL, ShipModel.COND_SOUND)
	for i: int in 30:
		s.set_preflight(i / 30.0)
		s.set_charge(i / 30.0)
		s.set_lift(i / 30.0)
		s.set_legs(1.0 - i / 30.0)
		s._process(1.0 / 30.0)
	assert_eq(Check.measure(s)["faults"], PackedStringArray(), "no fault with the engines running")
	for id: String in ALL:
		assert_true(s.piece_node(id).scale.is_equal_approx(Vector3.ONE), "%s keeps its size" % id)
	s.free()


func test_a_freed_ship_leaves_nothing_behind() -> void:
	for condition: int in [ShipModel.COND_SOUND, ShipModel.COND_WRECK, ShipModel.COND_PATCHED]:
		var before: int = Check.orphans()
		var s: ShipModel = _ship(1, ALL, condition)
		var ids: PackedInt64Array = Check.ids(s)
		assert_eq(Check.orphans(), before, "every part hangs on the ship")
		s.free()
		assert_eq(Check.left(ids), 0, "the ship and its pieces are gone")
		assert_eq(Check.orphans(), before, "no loose part is left")
