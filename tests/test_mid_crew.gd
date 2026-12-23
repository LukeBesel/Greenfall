extends GutTest
## The crew's middle meshes (RobotVisual.show_middle, robots/near_crew.gd): the same nodes, poses and
## paint as the full body, fewer triangles.

const NearCrew := preload("res://robots/near_crew.gd")
const PlanetRobots := preload("res://robots/kinds/planet_robots.gd")
const KINDS: Array[String] = ["scoopie", "haulbug", "seedling", "drip", "multibot", "finder", "skimmer"]
const LOOKS: Array[String] = ["salvage", "restored", "modern", "hover"]
var _q: int


func before_all() -> void:
	RobotVisual._load_wparts()
	RobotVisual.load_mids()


func before_each() -> void:
	_q = Settings.quality


func after_each() -> void:
	Settings.quality = _q


func _bot(kind: String, look: String) -> RobotVisual:
	var v := RobotVisual.new()
	add_child_autofree(v)
	v.build(kind, look)
	return v


func _jointed(v: RobotVisual) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: Node in v.find_children("*", "MeshInstance3D", true, false):
		if n != v._far and (n as MeshInstance3D).mesh != null:
			out.append(n)
	return out


func _tris(v: RobotVisual) -> int:
	var t: int = 0
	for mi: MeshInstance3D in _jointed(v):
		if mi.is_visible_in_tree():
			t += mi.mesh.get_faces().size() / 3
	return t


func test_every_part_has_a_middle_mesh_of_its_own_size() -> void:
	for kind: String in KINDS:
		for look: String in LOOKS:
			var v := _bot(kind, look)
			var near: Dictionary = {}
			for mi: MeshInstance3D in _jointed(v):
				near[mi] = mi.mesh
			var was: int = _tris(v)
			v.show_middle(true)
			assert_true(v.middle)
			var worst: float = 0.0
			var which: String = ""
			var same: int = 0
			for mi: MeshInstance3D in near:
				var a: AABB = (near[mi] as Mesh).get_aabb()
				var b: AABB = mi.mesh.get_aabb()
				same += int(near[mi] == mi.mesh)
				assert_eq(mi.mesh.get_surface_count(), (near[mi] as Mesh).get_surface_count(), "%s/%s %s surfaces" % [kind, look, mi.name])
				var off: float = maxf((a.position - b.position).abs()[(a.position - b.position).abs().max_axis_index()], (a.end - b.end).abs()[(a.end - b.end).abs().max_axis_index()])
				if off > worst:
					worst = off
					which = "%s of %s" % [mi.name, mi.get_parent().name]
			var now: int = _tris(v)
			gut.p("[mid] %s/%s %d -> %d triangles, %d parts, %d kept, worst edge %.0f mm (%s)" % [kind, look, was, now, near.size(), same, worst * 1000.0, which])
			assert_lt(now, 3600, "%s/%s" % [kind, look])
			assert_lt(worst, 0.08, "%s/%s: %s" % [kind, look, which])
			v.show_middle(false)
			for mi: MeshInstance3D in near:
				assert_same(mi.mesh, near[mi], "%s/%s gets %s back" % [kind, look, mi.name])


func test_paint_pose_and_shadows_stay() -> void:
	for kind: String in KINDS:
		var v := _bot(kind, "restored")
		var was: Array = []
		var read := func() -> Array:
			return _jointed(v).map(func(mi: MeshInstance3D) -> Array:
				return [mi, mi.transform, mi.cast_shadow, mi.material_override, mi.visibility_range_end, range(mi.mesh.get_surface_count()).map(func(s: int) -> Material: return mi.get_surface_override_material(s))])
		was = read.call()
		v.show_middle(true)
		assert_eq(read.call(), was, kind)


func test_live_parts_move_the_same_at_both_levels() -> void:
	for kind: String in KINDS:
		var a := _bot(kind, "restored")
		var b := _bot(kind, "restored")
		b._seed = a._seed
		b.show_middle(true)
		var start: Array = _jointed(b).map(func(mi: MeshInstance3D) -> Transform3D: return b.global_transform.affine_inverse() * mi.global_transform)
		for i: int in 50:
			for v: RobotVisual in [a, b]:
				v.animate(0.6, i > 15, 1.0 / 30.0)
		var pa := _jointed(a)
		var pb := _jointed(b)
		assert_eq(pa.size(), pb.size(), kind)
		var moved: int = 0
		for i: int in mini(pa.size(), pb.size()):
			var now: Transform3D = b.global_transform.affine_inverse() * pb[i].global_transform
			moved += int(not now.is_equal_approx(start[i]))
		assert_false(b._is_far, "its springs run")
		assert_gt(moved, 5, "%s: %d parts moved" % [kind, moved])


func test_the_face_keeps_its_expression_across_the_switch() -> void:
	for kind: String in KINDS:
		var v := _bot(kind, "restored")
		for ex: String in PlanetRobots.EXPRESSIONS:
			PlanetRobots.express(v, ex)
			var eyes: Array = PlanetRobots._face_eyes(v)
			assert_eq(eyes.size(), 2, kind)
			var full: Array = eyes.map(func(e: MeshInstance3D) -> Mesh: return e.mesh)
			v.show_middle(true)
			assert_eq(PlanetRobots.expression(v), ex)
			for i: int in 2:
				assert_ne(eyes[i].mesh, full[i], "%s %s has its own middle eye" % [kind, ex])
				assert_lt((eyes[i].mesh.get_aabb().get_center() - full[i].get_aabb().get_center()).length(), 0.01, "%s %s eye %d" % [kind, ex, i])
			v.show_middle(false)
			for i: int in 2:
				assert_same(eyes[i].mesh, full[i])


func test_only_the_nearest_wear_full_meshes_and_nobody_flickers() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	var bots: Array[RobotVisual] = []
	for i: int in 12:
		var v := _bot(KINDS[i % 7], LOOKS[i % 4])
		v.position = Vector3(0, 0, -3.0 - 0.8 * i)
		bots.append(v)
	for q: int in 4:
		Settings.quality = q
		NearCrew.rank()
		NearCrew.rank()
		var whole: Array = bots.filter(func(v: RobotVisual) -> bool: return v.full_body and not v.middle)
		assert_eq(whole, bots.slice(0, NearCrew.FULL_MOST[q]), "preset %d" % q)
		assert_eq(bots.filter(func(v: RobotVisual) -> bool: return v.full_body).size(), mini(12, NearCrew.CLOSE_MOST[q]))
	var one: RobotVisual = bots[0]
	one.position.z = -(NearCrew.FULL_M + 0.5)
	for v: RobotVisual in bots.slice(1):
		v.position.z = -30.0
	NearCrew.rank()
	assert_false(one.middle, "keeps its full meshes a little longer")
	one.position.z = -(NearCrew.FULL_M + NearCrew.FULL_KEEP_M + 0.1)
	NearCrew.rank()
	assert_true(one.middle)
	one.position.z = -(NearCrew.FULL_M + 0.5)
	NearCrew.rank()
	assert_true(one.middle, "and gets them back only closer up")


func test_two_robots_at_the_limit_do_not_trade_meshes() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	Settings.quality = 0
	var bots: Array[RobotVisual] = []
	for i: int in 3:
		var v := _bot("scoopie", "restored")
		v.position = Vector3(0, 0, -4.0 - 0.1 * i)
		bots.append(v)
	NearCrew.rank()
	assert_true(bots[2].middle)
	bots[2].position.z = -3.9
	NearCrew.rank()
	assert_true(bots[2].middle)
	bots[2].position.z = -2.7  # nearer than the other two by more than they are favoured
	NearCrew.rank()
	assert_false(bots[2].middle)


func test_a_rebuilt_robot_starts_with_its_full_body() -> void:
	var v := _bot("drip", "salvage")
	v.show_middle(true)
	v.build("drip", "modern")
	assert_false(v.middle)
	v.show_middle(true)
	assert_lt(_tris(v), 3600)
