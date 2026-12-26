extends GutTest
## Snow and icicles that have settled on Rime's bases, and the chimneys' breath once a base is woken
## (planet/planets/rime/rime_settled.gd). How it looks is not tested here.

const Settled := preload("res://planet/planets/rime/rime_settled.gd")
const SITES: Array[String] = ["hub_camp", "hub_depot", "hub_glasshouse", "hub_weather"]

var root: Node3D
var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH
	root = Node3D.new()
	add_child_autofree(root)


func after_each() -> void:
	Settings.quality = _quality


func test_a_pillow_lies_on_its_top_and_faces_outwards() -> void:
	var spots := Settled.Spots.new()
	var bs := Basis(Vector3.UP, 0.7)
	spots.top(Vector3(3, 1, -2), bs, Vector3(0, 0.5, 0), Vector2(2.2, 0.3), 0.1)
	spots.disc(Vector3(-4, 2, 0), 0.1, 0.09)
	spots.eave(Vector3.ZERO, Basis(), Vector3(-3, 3, 2), Vector3(3, 3, 2), Vector3(0, 0, 1))
	spots.eave(Vector3.ZERO, Basis(), Vector3(-3, 3, -2), Vector3(3, 3, -2), Vector3(0, 0, -1))
	var made: Array = Settled.shape(spots, 5, false)
	var a: Array = made[0]
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var from: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	assert_eq(n.size(), v.size())
	assert_eq(from.size(), v.size() * 3)
	assert_gt(int(made[1]), 16, "icicles on both eaves")
	var inside: int = 0
	for t: int in range(0, idx.size(), 3):
		var p: Vector3 = v[idx[t]]
		var face: Vector3 = (v[idx[t + 2]] - p).cross(v[idx[t + 1]] - p)
		if face.length() > 0.000001 and face.dot(n[idx[t]] + n[idx[t + 1]] + n[idx[t + 2]]) <= 0.0:
			inside += 1
	assert_eq(inside, 0, "no triangle shows its back")
	var low: float = INF
	for i: int in v.size():
		assert_almost_eq(n[i].length(), 1.0, 0.01)
		var foot: Vector3 = v[i] - Vector3(from[i * 3], from[i * 3 + 1], from[i * 3 + 2])
		if c[i].r > 0.5:
			low = minf(low, v[i].y)
			assert_almost_eq(foot.y, 3.0, 0.03, "ice shrinks up to its eave")
			assert_almost_eq(absf(v[i].z), 2.0, 0.12, "at the wall")
			assert_gt(absf(v[i].z), 1.95, "not in it")
		elif foot.distance_to(Vector3(3, 1.5, -2)) < 0.01:
			var q: Vector3 = bs.inverse() * (v[i] - foot)
			assert_lt(absf(q.x), 1.16)
			assert_lt(absf(q.z), 0.21)
			assert_between(q.y, -0.02, 0.14, "on the bench")
		else:
			assert_lt(foot.distance_to(Vector3(-4, 2, 0)), 0.01)
			assert_lt(v[i].distance_to(foot), 0.2)
	assert_between(low, 2.2, 2.9, "icicles hang down, none to the ground")


func test_nothing_makes_nothing() -> void:
	var made: Array = Settled.shape(Settled.Spots.new(), 5, false)
	assert_true((made[0] as Array).is_empty())
	var s := Settled.new()
	s.bake(Settled.Spots.new(), 5)
	add_child_autofree(s)
	s.dress(0)
	assert_false(s.visible)
	assert_null(s.breath)


func test_every_pillow_lies_on_something_that_stands_there_in_every_state() -> void:
	for id: String in SITES:
		var s: RimeHubSite = RimeHubSite.place(id, root, 0, 0.0, {})
		var caps: Array = s.settled.caps
		assert_gt(caps.size(), 8, "%s: lamps at least" % id)
		var near: Dictionary = {}  # square metre -> the pillows over it
		for i: int in caps.size():
			var at: Vector3 = caps[i][0]
			for x: int in range(-2, 3):
				for z: int in range(-2, 3):
					near.get_or_add(Vector2i(floori(at.x) + x, floori(at.z) + z), []).append(i)
		var held: Dictionary = {}
		for mi: Node in s.get_node("Always").get_children():
			if not mi is MeshInstance3D or String(mi.name) in ["Settled", "Breath", "SiteIce"]:
				continue
			var m: Mesh = (mi as MeshInstance3D).mesh
			for k: int in m.get_surface_count():
				for p: Vector3 in m.surface_get_arrays(k)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
					for i: int in near.get(Vector2i(floori(p.x), floori(p.z)), []):
						if held.has(i):
							continue
						var cap: Array = caps[i]
						var q: Vector3 = (cap[1] as Basis).inverse() * (p - (cap[0] as Vector3))
						if absf(q.y) < 0.045 and absf(q.x) < (cap[2] as Vector2).x + 0.06 and absf(q.z) < (cap[2] as Vector2).y + 0.06:
							held[i] = true
		for i: int in caps.size():
			assert_true(held.has(i), "%s: pillow %d at %s has something under it" % [id, i, caps[i][0]])
		s.free()


func test_one_draw_a_base_and_lighter_on_low() -> void:
	for id: String in SITES:
		var count: Array[int] = []
		var hung: Array[int] = []
		for q: int in [Settings.Quality.HIGH, Settings.Quality.LOW]:
			Settings.quality = q
			var s: RimeHubSite = RimeHubSite.place(id, root, 0, 0.0, {})
			assert_eq(s.cold.mesh.get_surface_count(), 1, "%s: one surface" % id)
			assert_eq(s.cold.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert_gt(s.cold.visibility_range_end, 44.0)
			assert_lt(s.cold.triangles, 9000, "%s: %d triangles" % [id, s.cold.triangles])
			count.append(s.cold.triangles)
			hung.append(s.cold.icicles)
			if s.cold.breath != null:
				assert_eq(s.cold.breath.mesh.get_surface_count(), 1)
				assert_lt((s.cold.breath.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size(), 6 * 5 * 8, "%s: a few puffs" % id)
			s.free()
		assert_lte(count[1], count[0], id)
		if hung[0] > 0:
			assert_lt(hung[1], hung[0], "%s: fewer icicles on Low" % id)
		gut.p("%s: %s triangles, %s icicles (High, Low)" % [id, count, hung])


func test_the_state_shows_at_once_after_a_load_and_melts_slowly_in_play() -> void:
	var s: RimeHubSite = RimeHubSite.place("hub_camp", root, 0, 0.0, {})
	assert_true(s.cold.visible, "the ruin has its snow")
	assert_eq(s.cold.melt, 0.0)
	assert_not_null(s.cold.breath)
	assert_false(s.cold.breath.visible, "nobody heats a ruin")
	s.set_state(1, 0.4)
	assert_true(s.cold.breath.visible, "the stoves are lit")
	assert_lt(s.cold.melt, 0.1, "the snow does not vanish at a stroke")
	s.cold._easing.custom_step(Settled.THAW_S + 1.0)
	assert_almost_eq(s.cold.melt, 1.0, 0.001)
	assert_false(s.cold.visible, "all melted: nothing left to draw")
	s.free()
	var again: RimeHubSite = RimeHubSite.place("hub_camp", root, 1, 1.0, {})
	assert_false(again.cold.visible, "a loaded save with a woken base: no snow from the first frame")
	assert_true(again.cold.breath.visible)
	again.free()


func test_after_continue_nothing_melts_a_second_time() -> void:
	# The home base goes up as a ruin on every load and gets its saved level later, still behind the screen.
	var was: bool = Loader.active
	Loader.active = true
	var s: RimeHubSite = RimeHubSite.place("hub_camp", root, 0, 0.0, {})
	s.set_state(1, 0.4)
	Loader.active = was
	assert_eq(s.cold.melt, 1.0)
	assert_false(s.cold.visible, "no snow when the screen lifts")
	assert_null(s.cold._easing, "and nothing still melting")
	assert_true(s.cold.breath.visible)
	s.free()


func test_the_next_level_does_not_start_the_thaw_again() -> void:
	var s: RimeHubSite = RimeHubSite.place("hub_camp", root, 0, 0.0, {})
	s.set_state(1, 0.4)
	var thaw: Tween = s.cold._easing
	thaw.custom_step(3.0)
	var so_far: float = s.cold.melt
	assert_between(so_far, 0.1, 0.9)
	s.set_state(2, 0.5)
	assert_eq(s.cold._easing, thaw, "the same thaw goes on")
	assert_eq(s.cold.melt, so_far)
	thaw.custom_step(Settled.THAW_S)
	assert_eq(s.cold.melt, 1.0)
	assert_false(s.cold.visible)
	s.free()


func test_in_the_film_it_changes_at_the_cut() -> void:
	var s: RimeHubSite = RimeHubSite.place("hub_glasshouse", root, 1, 0.0, {})
	s.cold.at_once = true
	s.set_state(0, 0.0)
	assert_true(s.cold.visible)
	assert_eq(s.cold.melt, 0.0)
	s.set_state(1, 1.0)
	assert_false(s.cold.visible)
	s.free()


func test_the_yard_thaws_before_the_edge_and_a_woken_base_wholly() -> void:
	assert_lt(Settled.order(Vector3(4, 3, 2)), Settled.order(Vector3(20, 1, 9)))
	assert_eq(Settled.thawed(0), 0.0)
	assert_eq(Settled.thawed(1), 1.0)
	assert_eq(Settled.thawed(2), 1.0)
	# Woken on dirty land: nothing may stay lying at the base's edge, it would never go.
	var s: RimeHubSite = RimeHubSite.place("hub_depot", root, 1, 0.0, {})
	assert_false(s.cold.visible)
	s.free()


func test_the_same_base_gets_the_same_snow() -> void:
	var a: RimeHubSite = RimeHubSite.place("hub_camp", root, 0, 0.0, {})
	var b: RimeHubSite = RimeHubSite.place("hub_camp", root, 0, 0.0, {})
	assert_eq(a.settled.caps.size(), b.settled.caps.size())
	assert_eq(a.cold.triangles, b.cold.triangles, "the same base, the same snow")
	assert_true(a.cold.has_meta("no_collide"), "nothing to walk against")
	a.free()
	b.free()


## A shader that does not compile has no parameters to set.
func test_the_shaders_compile_with_what_the_scripts_set() -> void:
	var want: Dictionary = {"rime_settled": ["melt", "snow_tex"], "rime_breath": ["rise_m", "thick"], "rime_trails": ["now", "sun", "life_s", "reach_m"]}
	for id: String in want:
		var has: Array = (load("res://planet/planets/rime/%s.gdshader" % id) as Shader).get_shader_uniform_list().map(func(u: Dictionary) -> String: return u["name"])
		for u: String in want[id]:
			assert_has(has, u, id)
