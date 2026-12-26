extends GutTest
## What the old TVs show of the later planets (story/visions/*.gd): each set is built part by part as the
## player does it, played from the first second to the last, measured, and gone when freed. No world is needed.
## Who finds which vision, and playing one in the game, is in test_visions.gd.

const Check := preload("res://tests/support/model_check.gd")
const FOLDER := "res://story/visions"

const MOST_TRIS: int = 4000000  # one whole set, every copy counted, also those behind the eye
const LENGTH: float = 20.0


func _kinds() -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(FOLDER):
		if f.get_extension() == "gd":
			out.append(f.get_basename())
	return out


func _stage(kind: String) -> VisionScenes.Stage:
	var st: VisionScenes.Stage = VisionScenes.make(kind)
	st.length_s = LENGTH
	add_child(st)
	for part: Callable in st.steps():
		part.call()
	return st


## The sky is a ball round everything, and what is still hidden may lie anywhere.
func _not_land(n: Node) -> bool:
	return n.name == "Sky" or (n is Node3D and not (n as Node3D).visible)


## Plays a set through and looks at the eye on the way: how far it travels, and where it was.
func _play(st: VisionScenes.Stage, kind: String) -> Dictionary:
	var been: Array[Vector3] = []
	var way: float = 0.0
	for i: int in 11:
		st.tick(LENGTH * i / 10.0)
		var eye: Transform3D = st.cam.transform
		assert_true(eye.is_finite(), "%s: the eye is somewhere after %d seconds" % [kind, i * 2])
		assert_between(st.cam.fov, 20.0, 100.0, "%s: a view a lens can have" % kind)
		if i > 0:
			way += eye.origin.distance_to(been[-1])
		been.append(eye.origin)
	return {"been": been, "way": way}


func test_every_set_belongs_to_a_tv() -> void:
	var shown: Array[String] = []
	for pid: String in VisionTvs.planets():
		for d: Dictionary in VisionTvs.visions(pid):
			shown.append(str(d["scene"]))
	assert_gt(_kinds().size(), 0, "there are sets")
	for kind: String in _kinds():
		assert_true(kind in shown, "%s can be found on a TV" % kind)


## One test for all of it, because building a set is the slow part.
func test_every_set_is_whole_from_the_first_second_to_the_last() -> void:
	for kind: String in _kinds():
		var before: int = Check.orphans()
		var from: int = Time.get_ticks_msec()
		var st: VisionScenes.Stage = _stage(kind)
		var built: int = Time.get_ticks_msec() - from
		var trip: Dictionary = _play(st, kind)
		var m: Dictionary = Check.measure(st, null, _not_land)
		var box: AABB = m["box"]
		gut.p("%s: built in %d ms, %d triangles in %d meshes, eye travels %.1f m, %s" % [kind, built, m["tris"], m["meshes"], trip["way"], box])
		assert_eq(m["faults"], PackedStringArray(), "%s has no fault" % kind)
		assert_between(int(m["tris"]), 1000, MOST_TRIS, "%s stays inside its share" % kind)

		# Its place: high above the globe, round the eye, no farther than the eye can see.
		assert_true(st.position.is_equal_approx(VisionScenes.LIFT), "%s stands out of the world's way" % kind)
		assert_gt(box.get_longest_axis_size(), 10.0, "%s is a place, not a thing" % kind)
		assert_lt(box.get_longest_axis_size(), st.cam.far * 2.0, "%s ends where the eye does" % kind)
		var land: AABB = box.grow(40.0)
		for eye: Vector3 in trip["been"]:
			assert_true(eye.x > land.position.x and eye.x < land.end.x and eye.z > land.position.z and eye.z < land.end.z, "%s: the eye is at the set, %s" % [kind, eye])
			assert_gt(eye.y, box.position.y, "%s: there is ground below the eye" % kind)

		# With reduced motion the eye moves less.
		st.calm = true
		assert_lt(float(_play(st, kind)["way"]), float(trip["way"]), "%s is calmer when asked" % kind)

		var ids: PackedInt64Array = Check.ids(st)
		assert_eq(Check.orphans(), before, "%s: every part hangs on the set" % kind)
		st.free()
		assert_eq(Check.left(ids), 0, "%s is gone" % kind)
		assert_eq(Check.orphans(), before, "%s left no loose part" % kind)


## The sounds take long to make, so here only that each has a name and a loudness that fit.
func test_every_set_names_its_sounds() -> void:
	for kind: String in _kinds():
		var own: GDScript = VisionScenes.own_script(kind)
		var beds: Array = StorySfx.vision_beds(kind)
		assert_gt(beds.size(), 0, "%s can be heard" % kind)
		var seen: Array[String] = []
		for b: Array in beds:
			var id: String = str(b[0])
			assert_true(id.begins_with(kind + "_") or id.begins_with("v_"), "%s: %s is its own or a shared sound" % [kind, id])
			assert_false(id in seen, "%s: %s once" % [kind, id])
			seen.append(id)
			assert_between(float(b[1]), -60.0, 12.0, "%s: how loud %s is" % [kind, id])
		assert_null(own.call("bed", "v_no_such_sound", RandomNumberGenerator.new()), "%s makes only its own" % kind)


## The people of the visions (VisionKit.settler) are set out with their feet at the origin.
func test_the_people_stand_on_their_feet() -> void:
	for kind: int in 4:
		var who: String = ["someone in trousers", "someone in a long skirt", "a child", "someone sitting"][kind]
		var mi := MeshInstance3D.new()
		mi.mesh = VisionKit.settler(kind, Color.BEIGE, Color.BROWN, Color.BLACK)
		mi.material_override = StandardMaterial3D.new()
		var m: Dictionary = Check.measure(mi)
		var box: AABB = m["box"]
		gut.p("%s: %d triangles, %s" % [who, m["tris"], box])
		assert_eq(m["faults"], PackedStringArray(), who)
		assert_between(int(m["tris"]), 100, 4000, "%s stays light, there are many of them" % who)
		if kind < 3:  # who sits hangs their feet from the bench
			assert_between(box.position.y, -0.1, 0.06, "%s stands on the ground" % who)
		assert_between(box.end.y, 1.0 if kind == 2 else 1.5, 1.4 if kind == 2 else 2.0, "%s is as tall as people are" % who)
		assert_lt(maxf(box.size.x, box.size.z), 1.2, "%s takes a person's room" % who)
		mi.free()


## PI, TAU and E are the shader language's own words: a shader that calls something of its own that does not
## compile, and what it paints is bare and white. Tests without a window don't see it.
func test_no_vision_shader_takes_the_languages_own_names() -> void:
	var own := RegEx.create_from_string("(?m)^\\s*(const\\s+)?(float|int|vec[234]|mat[34])\\s+(PI|TAU|E)\\b")
	for f: String in DirAccess.get_files_at("res://art/shaders/visions"):
		if f.get_extension() in ["gdshader", "gdshaderinc"]:
			assert_null(own.search(FileAccess.get_file_as_string("res://art/shaders/visions/" + f)), f)
