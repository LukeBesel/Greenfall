extends GutTest
## Planet bodies bring both grades on their own joints. Exercise the same swap as
## NearCrew and the still Locker, including the old shared Mk I and eye fittings.

const KINDS: Array[String] = ["frost_plow", "sand_sifter", "dredger", "scrap_cutter", "keeper"]
const LOOKS: Array[String] = ["salvage", "restored", "modern", "hover"]
var _quality: int
var _flags: Dictionary
var _read: int
var _shared: Dictionary


func before_each() -> void:
	_quality = Settings.quality
	_flags = GameState.flags
	GameState.flags = {}
	_read = RobotVisual._mids_read
	_shared = {}


func after_each() -> void:
	Settings.quality = _quality
	GameState.flags = _flags
	# Only the cold-start test takes the shared fittings off the shelf.
	if not _shared.is_empty():
		RobotVisual._mids.merge(_shared, true)
		RobotVisual._mids_read = _read


func _bot(kind: String, look: String) -> RobotVisual:
	var v := RobotVisual.new()
	add_child_autofree(v)
	v.build(kind, look)
	return v


func _tris(v: RobotVisual) -> int:
	var count: int = 0
	for n: Node in v.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi != v._far and mi.mesh != null and mi.is_visible_in_tree():
			count += mi.mesh.get_faces().size() / 3
	return count


func test_low_has_the_right_parts_before_any_animation_or_ranking() -> void:
	Settings.quality = Settings.Quality.LOW
	RobotVisual.load_mids()
	_read = RobotVisual._mids_read
	_shared = RobotVisual._mids.duplicate()
	for key: String in _shared:
		if key.begins_with("eye_0500_") or key.ends_with("_salvage"):
			RobotVisual._mids.erase(key)
	RobotVisual._mids_read = 0
	for kind: String in KINDS:
		var v := _bot(kind, "salvage")
		assert_true(v.middle, kind)
		assert_eq(RobotVisual._mids_read, 0, "leave the shared queue in order")
		var fittings: int = 0
		for part: Array in v._mid_parts:
			var node: MeshInstance3D = part[0]
			var key: String = part[1]
			if not key.begins_with("planet_"):
				key += "_salvage"
				fittings += 1
			assert_not_null(part[2], kind + " remembers " + key)
			assert_same(node.mesh, RobotVisual._mids.get(key), key)
		assert_eq(fittings, 0 if kind == "keeper" else 2, kind)
		assert_eq(PlanetRobots._face_eyes(v).size(), 2, kind)
		if kind == "keeper":
			for eye: MeshInstance3D in PlanetRobots._face_eyes(v):
				assert_same(eye.mesh, RobotVisual._mids.get("eye_0500_open"))
	# An unrelated worker must still wait for its own mesh library.
	assert_false(_bot("scoopie", "restored").middle)


func test_close_low_keeps_the_working_rig_and_high_restores_it() -> void:
	RobotVisual.load_mids()
	var total: int = 0
	for kind: String in KINDS:
		for look: String in LOOKS:
			Settings.quality = Settings.Quality.HIGH
			var v := _bot(kind, look)
			var label := kind + "/" + look
			var head: Node3D = v._head
			var eyes: Node3D = v._eye
			var far_mesh: Mesh = v._far.mesh
			var full: Dictionary = {}
			var mounts: Dictionary = {}
			for part: Array in v._mid_parts:
				var node: MeshInstance3D = part[0]
				full[node] = node.mesh
				mounts[node] = [node.get_parent(), node.transform, node.material_override]
			assert_gt(full.size(), 5, label)
			v.nod()
			PlanetRobots.feel(v, false, 0.02)
			var expression: String = PlanetRobots.expression(v)
			var before: int = _tris(v)
			Settings.quality = Settings.Quality.LOW
			v.show_middle(false)  # the closest robot under the camera
			assert_true(v.middle, label)
			assert_same(v._head, head)
			assert_same(v._eye, eyes)
			assert_same(v._far.mesh, far_mesh)
			assert_eq(PlanetRobots.expression(v), expression)
			for node: MeshInstance3D in full:
				assert_eq([node.get_parent(), node.transform, node.material_override], mounts[node], label)
				assert_eq(node.mesh.get_surface_count(), (full[node] as Mesh).get_surface_count(), label)
			var reduced: int = _tris(v)
			total += reduced
			gut.p("[planet] %s %d -> %d" % [label, before, reduced])
			assert_lt(reduced, before, label)
			assert_lt(reduced, 3300, label)
			Settings.quality = Settings.Quality.HIGH
			v.show_middle(false)
			assert_false(v.middle, label)
			assert_eq(PlanetRobots.expression(v), expression)
			for node: MeshInstance3D in full:
				assert_same(node.mesh, full[node], label)
	assert_lt(total, 2750 * KINDS.size() * LOOKS.size(), "mean jointed Low body")
