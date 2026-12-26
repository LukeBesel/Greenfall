extends GutTest
## Two more visions on Ochre's old TVs: "The first roads" at Slag Dunes, long before people, and "Tea by
## sunlight" at Mirror Field. Each plays to its end, can be left early and is counted once; and the small
## story each tells can be seen: who it is about is in the picture when it happens, and nothing flickers.
## What every set must be (whole, measured, freed) is in test_vision_sets.gd.

const NEW: Array[String] = ["ochre_snails", "ochre_tea"]
const OLD: Array[String] = ["ochre_river", "ochre_lamps", "ochre_convoy"]
const Mirrors := preload("res://planet/planets/ochre/moments/ochre_moment_mirrors.gd")
const Bells := preload("res://planet/planets/ochre/moments/ochre_moment_bells.gd")
const Snails := preload("res://story/visions/ochre_snails.gd")
const Tea := preload("res://story/visions/ochre_tea.gd")


## A world with nothing in it but what a vision asks for.
class Yard extends Node3D:
	var patch: Node3D


var _was_enabled: bool
var _dev: Dictionary
var _kept: Array
var _profile: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	SaveManager.enabled = false


func after_all() -> void:
	StorySfx.finish_pending()
	SaveManager.enabled = _was_enabled


func before_each() -> void:
	_dev = DevHooks.args.duplicate(true)
	_kept = [GameState.flags, GameState.stats, GameState.orbit]
	_profile = CradleMode.profile
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {"schema": 1}
	CradleMode.profile = CradleMode.default_profile()
	DevHooks.args["open-planets"] = true


func after_each() -> void:
	Engine.time_scale = 1.0
	if VisionPlayer.playing():
		VisionPlayer.current.close()
		await _wait(func() -> bool: return not VisionPlayer.playing(), 5.0)
	await get_tree().process_frame
	GameState.flags = _kept[0]
	GameState.stats = _kept[1]
	GameState.orbit = _kept[2]
	CradleMode.profile = _profile
	DevHooks.args.clear()
	DevHooks.args.merge(_dev)


func _wait(until: Callable, s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(until.call()):
		if Time.get_ticks_msec() - t0 > s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _yard() -> Yard:
	var y := Yard.new()
	add_child_autofree(y)
	y.patch = Node3D.new()
	y.add_child(y.patch)
	return y


## Opens a vision and waits for its picture.
func _tuned_in(id: String) -> VisionPlayer:
	var p: VisionPlayer = VisionPlayer.open(_yard(), id)
	assert_not_null(p, "%s opens" % id)
	if p == null:
		return null
	await _wait(func() -> bool: return not VisionPlayer.playing() or VisionPlayer.current.phase == VisionPlayer.Phase.PLAY, 90.0)
	assert_true(VisionPlayer.playing() and VisionPlayer.current.phase == VisionPlayer.Phase.PLAY, "%s: the picture comes" % id)
	return VisionPlayer.current if VisionPlayer.playing() else null


func _nothing_left(id: String) -> void:
	assert_false(VisionPlayer.playing(), "%s is over" % id)
	assert_false(get_viewport().disable_3d, "%s: the game's own picture is back" % id)
	assert_false(Audio.is_music_hushed(), "%s: and its music" % id)


# --- Playing them ----------------------------------------------------------------------------------

func test_both_play_to_the_end() -> void:
	for id: String in NEW:
		var p: VisionPlayer = await _tuned_in(id)
		if p == null:
			continue
		var seen: Array = [0.0, false, 0]  # the last second of the picture, whether it was cut short, how often it said it was over
		p.finished.connect(func() -> void:
			seen[1] = p.skipped
			seen[2] += 1)
		Engine.time_scale = 4.0  # the same seconds, sooner
		var over: bool = await _wait(func() -> bool:
			if VisionPlayer.playing():
				seen[0] = maxf(seen[0], VisionPlayer.current.picture_t)
			return not VisionPlayer.playing(), 180.0)
		Engine.time_scale = 1.0
		assert_true(over, "%s ends by itself" % id)
		assert_gte(float(seen[0]), float(VisionTvs.cfg().get("length_s", 20.0)), "%s was shown whole" % id)
		assert_false(seen[1], "%s was not cut short" % id)
		assert_eq(seen[2], 1, "%s ends once" % id)
		await get_tree().process_frame
		_nothing_left(id)


func test_both_can_be_left_early() -> void:
	for id: String in NEW:
		var p: VisionPlayer = await _tuned_in(id)
		if p == null:
			continue
		for k: int in 5:
			await get_tree().process_frame
		var seen: Array = [false]
		p.finished.connect(func() -> void: seen[0] = p.skipped)
		var esc := InputEventKey.new()
		for ev: InputEvent in InputMap.action_get_events("ui_cancel"):
			if ev is InputEventKey:
				esc = ev.duplicate()
				break
		esc.pressed = true
		Input.parse_input_event(esc)
		Input.flush_buffered_events()
		var up := esc.duplicate() as InputEventKey
		up.pressed = false
		Input.parse_input_event(up)
		Input.flush_buffered_events()
		assert_true(await _wait(func() -> bool: return not VisionPlayer.playing(), 20.0), "%s: Esc ends it" % id)
		assert_true(seen[0], "%s was left early" % id)
		await get_tree().process_frame
		_nothing_left(id)


# --- Finding and counting them ---------------------------------------------------------------------

func _page_count() -> String:
	var cx := CodexScreen.new()
	add_child_autofree(cx)
	var list := VBoxContainer.new()
	add_child_autofree(list)
	cx._build_visions(list, "")
	var texts: Array[String] = []
	for n: Node in list.find_children("*", "Label", true, false):
		texts.append((n as Label).text)
	return texts[1] if texts.size() > 1 else str(texts)


func test_the_codex_counts_them() -> void:
	CradleMode.worlds().append({"index": CradleMode.worlds().size(), "planet": "ochre"})
	assert_eq(VisionTvs.total("ochre"), NEW.size() + OLD.size())
	var all_: int = VisionTvs.total("verdance") + VisionTvs.total("ochre")
	# A save from before them: three of three then, three of five now.
	GameState.flags["visions_found"] = OLD.duplicate()
	assert_eq(_page_count(), "3 / %d" % all_)
	for i: int in NEW.size():
		assert_true(VisionTvs.keep(NEW[i]), "%s is new" % NEW[i])
		assert_false(VisionTvs.keep(NEW[i]), "%s counts once" % NEW[i])
		assert_eq(_page_count(), "%d / %d" % [4 + i, all_])
	# Saved and loaded.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(_page_count(), "5 / %d" % all_)
	assert_eq(VisionTvs.found_ids("ochre").size(), 5)
	var x: Dictionary = Museum.shown("ochre").filter(func(e: Dictionary) -> bool: return str(e["kind"]) == "visions")[0]
	assert_eq(Museum.progress(x), Vector2i(5, 5), "and in Ochre's own Museum")


func test_each_has_a_tv_on_ground_of_its_own() -> void:
	var at: Dictionary = {}
	for s: Dictionary in VisionTvs.slots("ochre"):
		assert_false(at.has(int(s["site"])), "one TV at base %d" % int(s["site"]))
		at[int(s["site"])] = s
	assert_eq(str(at[4]["vision"]), "ochre_tea")
	assert_eq(str(at[6]["vision"]), "ochre_snails")
	# Not in the yards of the two side jobs there.
	var field: Rect2 = Mirrors.AREA
	for c: Vector2 in [field.position, field.end, field.get_center(), Vector2(field.position.x, field.end.y), Vector2(field.end.x, field.position.y)]:
		assert_true(VisionTvs.kept_free(at[4], Vector3(c.x, 0, c.y)), "Mirror Field, %s" % c)
	for c: Vector2 in [Vector2.ZERO, Vector2(-19.9, -15.9), Vector2(19.9, 15.9)]:
		assert_true(VisionTvs.kept_free(at[6], Vector3(Bells.YARD.x + c.x, 0, Bells.YARD.y + c.y)), "Slag Dunes, %s" % c)


# --- What can be seen ------------------------------------------------------------------------------

func _stage(kind: String) -> VisionScenes.Stage:
	var st: VisionScenes.Stage = VisionScenes.make(kind)
	add_child_autofree(st)
	for part: Callable in st.steps():
		part.call()
	return st


## Where a point stands in a wide picture: 0, 0 in the middle, 1 at its edges.
func _in_view(st: VisionScenes.Stage, p: Vector3) -> Vector2:
	var l: Vector3 = st.cam.transform.affine_inverse() * p
	if l.z > -0.2:
		return Vector2(9, 9)
	var k: float = tan(deg_to_rad(st.cam.fov) * 0.5)
	return Vector2(l.x / -l.z / k / (16.0 / 9.0), l.y / -l.z / k)


func _assert_seen(st: VisionScenes.Stage, p: Vector3, t: float, what: String) -> void:
	var v: Vector2 = _in_view(st, p)
	assert_true(absf(v.x) < 0.97 and absf(v.y) < 0.97, "%s is in the picture at %.0f s, %s" % [what, t, v])


func test_the_small_snail_sleeps_in_the_big_ones_shade() -> void:
	var st := _stage("ochre_snails") as Snails.Set
	var big: Dictionary = st._snails[0]
	var small: Dictionary = st._snails[1]
	var last: float = INF
	for t: float in [1.0, 5.0, 9.0, 13.0, 17.0, 20.0]:
		st.tick(t)
		var a: Vector3 = (big["shell"] as Node3D).position
		var b: Vector3 = (small["shell"] as Node3D).position
		_assert_seen(st, a, t, "the big one")
		_assert_seen(st, b, t, "the small one")
		assert_lt(a.distance_to(b), last + 0.1, "it catches up")
		last = a.distance_to(b)
	assert_between(last, 2.0, 4.5, "beside it, not in it")
	# From its shell towards the sun: the way goes through the big one's.
	var from: Vector3 = (small["shell"] as Node3D).position
	var to_sun: Vector3 = st.sun.basis.z
	var big_at: Vector3 = (big["shell"] as Node3D).position
	var near: Vector3 = from + to_sun * maxf((big_at - from).dot(to_sun), 0.0)
	assert_lt(near.distance_to(big_at), 1.6, "in its shade")
	for s: Dictionary in st._snails:
		assert_almost_eq(float((s["mat"] as ShaderMaterial).get_shader_parameter("pull")), 1.0, 0.03, "all of them are asleep")


func test_no_flower_opens_under_a_snail() -> void:
	var st := _stage("ochre_snails") as Snails.Set
	var many: MultiMesh
	for n: Node in st.find_children("*", "MultiMeshInstance3D", true, false):
		if (n as MultiMeshInstance3D).material_override == st._bloom:
			many = (n as MultiMeshInstance3D).multimesh
	assert_not_null(many)
	assert_gt(many.instance_count, 400, "whole roads of them")
	var d: Array = Snails.Set.SNAILS[0]
	var way: Curve3D = st._ways[0]
	var end: float = st._gone(0, 20.0)
	assert_lt(end + 1.0, way.get_baked_length(), "the road goes on past where it stops")
	assert_lt(st._gone(1, 20.0) + 2.0, end, "the small one stays behind it")
	for m: float in [2.0, 8.0, 12.0, 15.0]:
		var tail_there: float = (m + Snails.Set.TAIL - float(d[1])) / float(d[2])
		assert_gt(st._opens(0, m, 0.0) - 2.6, tail_there, "at %.0f m the first green comes after its foot has gone" % m)


func test_the_light_reaches_the_tea_and_nobody_walks_into_it() -> void:
	var st := _stage("ochre_tea") as Tea.Set
	var line: Array[Vector3] = Tea.Set.LINE
	var caught: Array[float] = Tea.Set.CAUGHT
	for i: int in caught.size():
		st.tick(caught[i])
		assert_almost_eq(st._reached(i, caught[i]), 1.0, 0.001, "stretch %d is there" % i)
		if i + 1 < caught.size():
			assert_eq(st._reached(i + 1, caught[i]), 0.0, "and the next has not begun")
		_assert_seen(st, line[i], caught[i], "where it comes from")
		_assert_seen(st, line[i + 1], caught[i], "where it goes")
	for t: float in [10.0, 13.0, 16.0, 19.0]:
		st.tick(t)
		_assert_seen(st, Tea.Set.BOILER + Vector3(0, 1.2, 0), t, "the boiler")
		_assert_seen(st, line[3], t, "the last mirror")
	# Nobody stands or walks in the light.
	for k: int in 41:
		var t: float = k * 0.5
		st.tick(t)
		for i: int in Tea.Set.WALKS.size():
			var at: Vector3 = _walker_at(i, t)
			for q: int in line.size() - 1:
				if st._reached(q, t) <= 0.0:
					continue
				var a := Vector2(line[q].x, line[q].z)
				var b := Vector2(line[q + 1].x, line[q + 1].z)
				var on: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), a, b)
				assert_gt(on.distance_to(Vector2(at.x, at.z)), 0.4, "walker %d at %.1f s, stretch %d" % [i, t, q])
	# The first cup comes to the one who cannot leave.
	assert_between(_walker_at(0, 20.0).distance_to(Vector3(line[3].x, 0, line[3].z)), 0.6, 1.8)


func _walker_at(i: int, t: float) -> Vector3:
	var w: Array = Tea.Set.WALKS[i]
	var way := Curve3D.new()
	for p: Vector2 in w[1]:
		way.add_point(Vector3(p.x, 0, p.y))
	var k: float = clampf((t - float(w[2])) / (float(w[3]) - float(w[2])), 0.0, 1.0)
	return way.sample_baked(lerpf(k, smoothstep(0.0, 1.0, k), 0.35) * way.get_baked_length())


## Everything that gives light goes up or down slowly: none turns round more than twice in a vision.
func test_nothing_flickers() -> void:
	for kind: String in NEW:
		var st: VisionScenes.Stage = _stage(kind)
		var before: Array[float] = []
		var way: Array[int] = []
		var turns: Array[int] = []
		for k: int in 601:
			st.tick(k / 30.0)
			var now: Array[float] = _lights(st)
			for i: int in now.size():
				if k == 0:
					way.append(0)
					turns.append(0)
					continue
				var step: float = now[i] - before[i]
				if absf(step) >= 0.12:
					fail_test("%s: light %d jumps by %.2f at %.1f s" % [kind, i, step, k / 30.0])
				if absf(step) > 0.0005:
					if way[i] != 0 and way[i] != int(signf(step)):
						turns[i] += 1
					way[i] = int(signf(step))
			before = now
		assert_gt(before.size(), 1, "%s has lights" % kind)
		for i: int in turns.size():
			assert_lte(turns[i], 2, "%s: light %d is steady" % [kind, i])


func _lights(st: VisionScenes.Stage) -> Array[float]:
	var out: Array[float] = [st.env.ambient_light_energy]
	for n: Node in st.find_children("*", "Light3D", true, false):
		out.append((n as Light3D).light_energy)
	for n: Node in st.find_children("*", "MeshInstance3D", true, false):
		var m: Material = (n as MeshInstance3D).material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path == Tea.MIRROR:
			out.append(float((m as ShaderMaterial).get_shader_parameter("lit")))
		elif m is StandardMaterial3D and (m as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			out.append((m as StandardMaterial3D).albedo_color.a)
	return out
