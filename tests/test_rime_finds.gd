extends GutTest
## [rime-fun] Rime's twenty finds (data/planets/rime/finds.json, planet/planets/rime/find_props.gd): the
## data is whole and new, the shares rise, the text is short and plain, and every kind has a model of its
## own with a sane size that stands on the ground and leaves nothing behind.

const PATH := "res://data/planets/rime/finds.json"
const Props := preload("res://planet/planets/rime/find_props.gd")

var _cfg: Dictionary
var _finds: Array


func before_all() -> void:
	_cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_finds = _cfg["finds"]


func test_twenty_whole_finds() -> void:
	assert_eq(_finds.size(), 20)
	for d: Dictionary in _finds:
		for k: String in ["id", "kind", "name", "note", "hint", "reveal", "at"]:
			assert_true(d.has(k), "%s has %s" % [d.get("id", "?"), k])
		# The globe's id is in saves; its model is "rime_globe", because Verdance's trinket is "snow_globe".
		assert_eq(str(d["id"]), "ri_" + str(d["kind"]).replace("rime_globe", "snow_globe"))
		assert_eq(str(d["reveal"]), "crew")


## Every "id" (and "kind") anywhere in the other data that holds things to find.
func _taken(node: Variant, key: String, out: Dictionary) -> void:
	if node is Array:
		for v: Variant in node as Array:
			_taken(v, key, out)
	elif node is Dictionary:
		if (node as Dictionary).get(key) is String:
			out[node[key]] = true
		for v: Variant in (node as Dictionary).values():
			_taken(v, key, out)


func test_ids_and_kinds_are_new_in_the_whole_game() -> void:
	var ids: Dictionary = {}
	var kinds: Dictionary = {}
	for path: String in ["res://data/treasures.json", "res://data/eggs.json", "res://data/museum.json"]:
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert_not_null(v, path)
		_taken(v, "id", ids)
		_taken(v, "kind", kinds)
	for pid: String in DirAccess.get_directories_at("res://data/planets"):
		for file: String in DirAccess.get_files_at("res://data/planets/" + pid):
			if file.ends_with(".json") and not (pid == "rime" and file == "finds.json"):
				_taken(JSON.parse_string(FileAccess.get_file_as_string("res://data/planets/%s/%s" % [pid, file])), "id", ids)
	assert_true(ids.has("mitten") and ids.has("duck"), "it did read the others")
	for d: Dictionary in _finds:
		assert_false(ids.has(d["id"]), "%s is new" % d["id"])
		assert_false(kinds.has(d["kind"]), "%s is a new model" % d["kind"])
		ids[d["id"]] = true
		kinds[d["kind"]] = true


## The first two come during "Clean 3%", the longest quiet stretch; the rest reach almost to the end.
func test_shares_rise() -> void:
	var last: float = 0.01
	for d: Dictionary in _finds:
		var at: float = float(d["at"])
		assert_between(at - last, 0.004, 0.065, "%s comes a little after the one before" % d["id"])
		last = at
	assert_lt(float(_finds[1]["at"]), 0.03)
	assert_almost_eq(last, 0.97, 0.001)
	assert_lt(last, 0.98)


func test_text_is_short_and_plain() -> void:
	var all: Array[String] = []
	for d: Dictionary in _finds:
		assert_between(str(d["name"]).split(" ").size(), 1, 3, str(d["name"]))
		assert_lt(str(d["name"]).length(), 24, str(d["name"]))
		assert_between(str(d["note"]).length(), 30, 119, "%s: its note" % d["id"])
		assert_between(str(d["hint"]).length(), 15, 89, "%s: its hint" % d["id"])
		all.append_array([str(d["name"]), str(d["note"]), str(d["hint"])])
	var s: Dictionary = _cfg["set"]
	for k: String in ["title", "body", "done"]:
		assert_ne(str(s.get(k, "")), "", "the letter has its " + k)
		all.append(str(s[k]))
	assert_lt(str(s["body"]).split(" ").size(), 90, "the letter stays short")
	var plain := RegEx.create_from_string("^[A-Za-z0-9 .,:;?'\\n-]+$")
	var never := RegEx.create_from_string("(?i)\\b(junk|garbage|station|outpost|cubes|credits|dead|died|die|kill\\w*)\\b| - ")
	for t: String in all:
		assert_not_null(plain.search(t), "only plain letters: " + t)
		assert_null(never.search(t), "a word that doesn't belong here: " + t)


func test_every_kind_has_a_model() -> void:
	var seen: Array = []
	for d: Dictionary in _finds:
		var kind: String = d["kind"]
		assert_true(kind in Props.KINDS, "%s has a model" % kind)
		var n: Node3D = Props.build(kind)
		var parts: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
		assert_eq(parts.size(), 1, "%s is one mesh" % kind)
		var m: ArrayMesh = (parts[0] as MeshInstance3D).mesh
		assert_false(m in seen, "%s doesn't look like another" % kind)
		seen.append(m)
		assert_between(m.get_surface_count(), 1, 5, "%s: few draw calls" % kind)
		var box: AABB = m.get_aabb()
		assert_between(box.position.y, -0.035, 0.012, "%s stands on the ground" % kind)
		assert_between(maxf(box.size.x, maxf(box.size.y, box.size.z)), 0.25, 0.75, "%s: its size" % kind)
		assert_between(Props.height(kind), 0.22, 0.66, "%s: its height" % kind)
		assert_almost_eq(Props.height(kind), box.end.y, 0.001)
		var corners: int = 0
		for i: int in m.get_surface_count():
			corners += m.surface_get_array_len(i)
			assert_not_null(m.surface_get_material(i))
			for v: Vector3 in m.surface_get_arrays(i)[Mesh.ARRAY_NORMAL]:
				if not v.is_finite() or absf(v.length() - 1.0) > 0.01:
					fail_test("%s: a broken normal %s" % [kind, v])
					break
		assert_between(corners / 3, 300, 8000, "%s: triangles" % kind)
		n.free()
	assert_eq(Props.KINDS.size(), _finds.size(), "no model without a find")


func test_models_are_shared_and_leave_nothing() -> void:
	var before: int = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var a: Node3D = Props.build("ukulele")
	var b: Node3D = Props.build("ukulele")
	assert_eq((a.get_child(0) as MeshInstance3D).mesh, (b.get_child(0) as MeshInstance3D).mesh)
	a.free()
	b.free()
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), before)
	var odd: Node3D = Props.build("no_such_thing")
	assert_gt(Props.height("no_such_thing"), 0.0, "an unknown kind is a plain box, not a crash")
	odd.free()


func test_a_model_can_be_made_ahead_on_another_thread() -> void:
	var plain: ArrayMesh = Props.mesh("sawn_cake")
	Props._meshes.erase("sawn_cake")
	var turns: int = 0
	while not Props.prepare("sawn_cake") and turns < 600:
		turns += 1
		await get_tree().process_frame
	assert_gt(turns, 0, "it is not made on the spot")
	assert_lt(turns, 600, "it gets done")
	assert_eq(Props.mesh("sawn_cake").get_aabb(), plain.get_aabb(), "the same model")
	Props._meshes.erase("sawn_cake")
	Props.prepare("sawn_cake")
	assert_eq(Props.mesh("sawn_cake").get_aabb(), plain.get_aabb(), "asked for too early: it waits for the thread")
	assert_true(Props._jobs.is_empty(), "no job left over")
