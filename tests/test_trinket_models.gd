extends GutTest
## The small trinkets of the collection (story/things/trinkets_a.gd and trinkets_b.gd): each one is made in
## one of the two files, stands on the ground at the size the shelf counts on, stays light, and is gone when freed.

const Check := preload("res://tests/support/model_check.gd")

const MOST_TRIS: int = 60000  # one trinket, seen close up on its shelf


var _halves: Array = []  # the two files, as the game itself loads them


func before_all() -> void:
	_halves = TreasureProps.THINGS.filter(func(t: GDScript) -> bool: return t.resource_path.get_file().begins_with("trinkets_"))


## Every trinket of the collection that has a model. The photos are pictures.
func _kinds() -> Array[String]:
	var out: Array[String] = []
	for d: Dictionary in Collection.defs():
		if not MuseumSmall.is_photo(str(d["id"])):
			out.append(str(d["id"]))
	return out


func _made(kind: String) -> Node3D:
	var b := Node3D.new()
	b.name = kind
	for half: GDScript in _halves:
		if half.call("build", kind, b):
			break
	return b


func test_every_trinket_is_made_in_one_of_the_two_files() -> void:
	assert_eq(_halves.size(), 2, "both files are there")
	var kinds: Array[String] = _kinds()
	assert_gt(kinds.size(), 20, "the collection has its trinkets")
	for kind: String in kinds:
		var makers: int = 0
		for half: GDScript in _halves:
			var b := Node3D.new()
			var here: bool = half.call("build", kind, b)
			makers += 1 if here else 0
			assert_eq(b.get_child_count() > 0, here, "%s: parts only where it is made" % kind)
			assert_eq(float(half.call("height", kind)) > 0.0, here, "%s: a height only where it is made" % kind)
			b.free()
		assert_eq(makers, 1, "%s is made once" % kind)


func test_every_trinket_is_whole_and_stands_on_the_ground() -> void:
	for kind: String in _kinds():
		var b: Node3D = _made(kind)
		var m: Dictionary = Check.measure(b)
		var box: AABB = m["box"]
		var tall: float = TreasureProps.height(kind)
		gut.p("%s: %d triangles in %d meshes, %.2f m tall (told %.2f), %s" % [kind, m["tris"], m["meshes"], box.end.y, tall, box])
		assert_eq(m["faults"], PackedStringArray(), "%s has no fault" % kind)
		assert_between(int(m["tris"]), 12, MOST_TRIS, "%s stays light" % kind)
		assert_between(box.position.y, -0.03, 0.03, "%s stands on the ground" % kind)
		assert_between(box.end.y, tall * 0.6, tall * 1.5, "%s is as tall as the shelf is told" % kind)
		assert_lt(maxf(box.size.x, box.size.z), 0.9, "%s fits on a shelf" % kind)
		var mid: Vector3 = box.get_center()
		assert_lt(Vector2(mid.x, mid.z).length(), 0.2, "%s stands over its own place" % kind)
		b.free()


func test_a_freed_trinket_leaves_nothing_behind() -> void:
	for kind: String in _kinds():
		var before: int = Check.orphans()
		var b: Node3D = _made(kind)
		var ids: PackedInt64Array = Check.ids(b)
		assert_eq(Check.orphans() - before, ids.size(), "%s: every part hangs on the trinket" % kind)
		b.free()
		assert_eq(Check.left(ids), 0, "%s is gone" % kind)
		assert_eq(Check.orphans(), before, "%s left no loose part" % kind)


## Pictures and materials are kept for the next one, so the second must not differ from the first.
func test_the_second_one_looks_like_the_first() -> void:
	for kind: String in _kinds():
		var a: Node3D = _made(kind)
		var one: Dictionary = Check.measure(a)
		a.free()
		var b: Node3D = _made(kind)
		var two: Dictionary = Check.measure(b)
		b.free()
		assert_eq(two["tris"], one["tris"], "%s: as many triangles" % kind)
		assert_eq(two["faults"], PackedStringArray(), "%s: no fault either" % kind)
		assert_true((two["box"] as AABB).is_equal_approx(one["box"]), "%s: the same size" % kind)


func test_the_game_finds_them_all() -> void:
	for kind: String in _kinds():
		var root: Node3D = TreasureProps.build(kind)
		assert_true(bool(root.get_meta("made", false)), "%s is its own model, not the plain box" % kind)
		root.free()


func test_a_word_nobody_knows_makes_nothing() -> void:
	for half: GDScript in _halves:
		var b := Node3D.new()
		assert_false(bool(half.call("build", "no_such_trinket", b)))
		assert_eq(b.get_child_count(), 0)
		assert_eq(float(half.call("height", "no_such_trinket")), 0.0)
		b.free()
