extends GutTest
## [v9intro] The opening film's shot table (data/intro_shots.json) and its timeline: every shot can
## be played, every story line is said once and has its reading time in all six languages, the
## cues exist, and the film's off-world part never comes back once it is on the planet.

const LANGS: Array[String] = ["en", "de", "fr", "es", "pt_BR", "zh_CN", "ja"]
var _locale: String


func before_all() -> void:
	_locale = TranslationServer.get_locale()


func after_each() -> void:
	TranslationServer.set_locale(_locale)


func test_table_loads_and_every_shot_has_its_code() -> void:
	var table: Dictionary = Intro.load_table()
	var shots: Array = table.get("shots", [])
	assert_gt(shots.size(), 12, "a film, not a slide")
	var it := Intro.new()
	var seen: Dictionary = {}
	var on_planet: bool = false
	for s: Dictionary in shots:
		var id: String = str(s["id"])
		assert_false(seen.has(id), "shot ids are unique: %s" % id)
		seen[id] = true
		assert_true(str(s["set"]) in ["space", "vault", "world"], "%s: a known set" % id)
		assert_true(it.has_method("_in_" + id), "%s: _in_%s sets the shot up" % [id, id])
		if str(s["set"]) == "world":
			on_planet = true
		else:
			assert_false(on_planet, "%s: the film never goes back off-world after the landing (the game's pod is placed there)" % id)
		for c: Variant in s.get("cues", []):
			assert_true(it.has_method("_cue_" + str(c[1])), "%s: cue %s exists" % [id, c[1]])
		var cam: Dictionary = s.get("cam", {})
		if cam.has("fov"):
			for f: Variant in cam["fov"]:
				assert_between(float(f), 20.0, 75.0, "%s: a sane lens" % id)
		if cam.has("from") and cam.has("look_from") and str(cam.get("anchor", "")) == str(cam.get("look_anchor", "")):
			assert_gt(Intro._v3(cam["from"]).distance_to(Intro._v3(cam["look_from"])), 0.5, "%s: the camera looks at something" % id)
		assert_true(str(cam.get("ease", "inout")) in ["linear", "in", "out", "inout", "in_cubic", "out_cubic", "out_quint", "inout_cubic", "smoother"], "%s: a known ease" % id)
	for id: String in Intro.PHASE_SHOTS:
		assert_true(seen.has(id), "--intro-from phase shot %s exists" % id)
	assert_true(on_planet)
	assert_eq(str(shots[-1]["id"]), "handoff", "the film ends on the hand-off to the game camera")
	assert_eq(str((shots[-1]["cam"] as Dictionary).get("mode", "")), "handoff")
	it.free()


func test_every_line_is_said_once_in_story_order() -> void:
	var said: Array[String] = []
	for s: Dictionary in Intro.load_table()["shots"]:
		for l: Variant in s.get("lines", []):
			said.append(str(l[1]))
	var want: Array[String] = []
	for key: String in Intro.lines():
		want.append(key)
	assert_eq(said, want, "the shot table says every line of Intro.lines(), once, in order")


func test_lines_have_their_reading_time_in_every_language() -> void:
	for lang: String in LANGS:
		TranslationServer.set_locale(lang)
		var tl: Array = Intro.timeline(Intro.load_table())
		var free_at: float = 0.0  # when the one subtitle line is free again (film time)
		for s: Dictionary in tl:
			assert_gte(float(s["d"]), float(s["dur"]) - 0.001, "%s %s: a shot only grows" % [lang, s["id"]])
			for l: Variant in s.get("lines", []):
				var start: float = float(s["t0"]) + float(l[0])
				assert_gte(start, free_at - 0.001, "%s %s: %s starts after the line before it" % [lang, s["id"], l[1]])
				free_at = maxf(start, free_at) + Intro.line_time(str(l[1]))
				assert_lte(free_at, float(s["t1"]) + 0.001, "%s %s: %s is read before the cut" % [lang, s["id"], l[1]])
			for c: Variant in s["cues"]:
				assert_between(float(c[0]), 0.0, float(s["d"]), "%s %s: cue %s inside its shot" % [lang, s["id"], c[1]])
		var total: float = float(tl[-1]["t1"])
		assert_between(total, 100.0, 150.0, "%s: the film runs about two minutes (%.1f s)" % [lang, total])
	TranslationServer.set_locale("en")
	assert_between(Intro.film_length(), 105.0, 128.0, "English length")


func test_timeline_grows_a_shot_for_a_long_line() -> void:
	var table: Dictionary = {"shots": [
		{"id": "a", "set": "space", "dur": 4.0, "lines": [[0.5, "x"], [1.0, "y"]], "cues": [[-1.0, "late"], [0.5, "early"]]},
		{"id": "b", "set": "world", "dur": 3.0},
	]}
	var tl: Array = Intro.timeline(table, func(_k: String) -> float: return 3.0)
	# x: 0.5..3.5, y waits for it: 3.5..6.5, plus a breath.
	assert_almost_eq(float(tl[0]["d"]), 6.75, 0.001)
	assert_almost_eq(float(tl[1]["t0"]), 6.75, 0.001)
	assert_almost_eq(float(tl[1]["t1"]), 9.75, 0.001)
	# Cues are sorted, and a negative second counts back from the (grown) end.
	assert_eq(str(tl[0]["cues"][0][1]), "early")
	assert_almost_eq(float(tl[0]["cues"][1][0]), 5.75, 0.001)


func test_eases_start_and_end_clean() -> void:
	for e: String in ["linear", "in", "out", "inout", "in_cubic", "out_cubic", "out_quint", "inout_cubic", "smoother"]:
		assert_almost_eq(Intro.eased(e, 0.0), 0.0, 0.0001, e)
		assert_almost_eq(Intro.eased(e, 1.0), 1.0, 0.0001, e)
		var prev: float = 0.0
		for i: int in 21:
			var v: float = Intro.eased(e, i / 20.0)
			assert_gte(v, prev - 0.0001, "%s never runs backwards" % e)
			prev = v
	# Out of range is clamped: a late frame cannot overshoot a camera move.
	assert_almost_eq(Intro.eased("inout", 1.7), 1.0, 0.0001)
	assert_almost_eq(Intro.eased("out_cubic", -0.4), 0.0, 0.0001)


func test_fire_fades_in_from_nothing() -> void:
	var fire: Node3D = Intro.build_fire()
	add_child_autofree(fire)
	Intro.set_fire(fire, 0.0, 1.0)
	assert_false(fire.visible, "no fire at all at zero")
	Intro.set_fire(fire, 0.02, 1.0)
	assert_true(fire.visible)
	var light: OmniLight3D = fire.get_node("Glow")
	assert_lt(light.light_energy, 0.3, "it starts faint, it does not pop")
	Intro.set_fire(fire, 1.0, 1.0)
	assert_gt(light.light_energy, 4.0)


func test_each_seedling_settles_before_the_next_note() -> void:
	assert_eq(Intro.seed_response(-0.06), 0.0)
	assert_eq(Intro.seed_response(0.0), 0.0)
	assert_lt(Intro.seed_response(1.0 / 60.0), 0.05)
	assert_almost_eq(Intro.seed_response(0.13), 1.0, 0.0001)
	assert_eq(Intro.seed_response(0.64 - 0.005 * 12), 0.0)


func test_lumi_leaves_the_last_note_for_the_first_green() -> void:
	var model := PatchModel.new()
	autofree(model)
	model.sing_to_seeds(false)
	assert_gt(model._seed_song(0.32, false), 0.0)
	assert_eq(model._song_note, 0)
	model._seed_song(0.64, false)
	assert_eq(model._song_note, 1)
	assert_eq(model._seed_song(0.64, false), 0.0)
	assert_lt(model._song_time, 0.0)
	model.sing_to_seeds()
	for note in 3:
		assert_eq(model._seed_song(0.32 if note == 0 else 0.64, true), 0.0)
		assert_eq(model._song_note, note)
	model._seed_song(0.64, true)
	assert_lt(model._song_time, 0.0)
	assert_eq(model.position, Vector3.ZERO, "a reply never moves the pilot")


func test_standalone_opening_keeps_its_captions_above_the_black_bars() -> void:
	var film: Intro = autofree(Intro.new())
	var subs := Subtitles.new()
	film.add_child(subs)
	film.running = true
	assert_true(subs._is_low())
	film.running = false
	assert_false(subs._is_low())


func _shot(id: String) -> Dictionary:
	return Intro.timeline(Intro.load_table()).filter(func(s: Dictionary) -> bool: return s["id"] == id)[0]


func test_the_strike_on_the_engines_is_in_the_picture() -> void:
	var storm := _shot("storm")
	var cam: Dictionary = storm["cam"]
	assert_eq(str(cam["anchor"]), "ark", "the camera keeps up with the ship")
	assert_eq(str(cam["look_anchor"]), "ark")
	var hit: float = float((storm["cues"] as Array).filter(func(c: Variant) -> bool: return c[1] == "engine_hit")[0][0])
	var engine := Vector3(-22.6, 0, 0)  # the main bell, from the ship's middle (it flies along +X)
	for t: float in [hit - 0.4, hit, hit + 1.0]:
		var e: float = Intro.eased(str(cam["ease"]), t / float(storm["d"]))
		var eye: Vector3 = Intro._v3(cam["from"]).lerp(Intro._v3(cam["to"]), e)
		var look: Vector3 = Intro._v3(cam["look_from"]).lerp(Intro._v3(cam["look_to"]), e)
		assert_lt(rad_to_deg((look - eye).angle_to(engine - eye)), 18.0, "the engines are well inside the frame at %.1f s" % t)
		assert_lt(eye.x, engine.x - 10.0, "seen from behind the ship: nothing stands in front of them")


func test_the_fall_stays_above_the_planets_shell_of_air() -> void:
	# The air is drawn from outside only: a camera inside the shell sees it vanish in one frame.
	var fall := _shot("reentry")
	var p: Dictionary = fall["p"]
	var shell: float = SpaceStage.PLANET_R * float(p["planet_scale"]) * (SpaceStage.ATMO_K - 1.0)
	var cam: Dictionary = fall["cam"]
	var low: float = minf(float(cam["from"][1]), float(cam["to"][1]))
	var bottom: float = float(p["pod_from"][1]) + float(p["pod_vel"][1]) * float(fall["d"]) + low
	assert_gt(bottom, shell + 5.0)


func test_the_pod_never_comes_between_the_camera_and_lumi() -> void:
	var cam: Dictionary = _shot("look")["cam"]
	var pod_back: float = absf(float(Intro.load_table()["door_spot"][2]))
	for i: int in 21:
		var e: float = Intro.eased(str(cam["ease"]), i / 20.0)
		var a: float = deg_to_rad(lerpf(float(cam["angle"][0]), float(cam["angle"][1]), e))
		var eye: Vector2 = Vector2(cos(a), sin(a)) * lerpf(float(cam["radius"][0]), float(cam["radius"][1]), e)
		var pod := Vector2(-pod_back, 0.0)  # behind Lumi, who looks along +X here
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(pod, Vector2.ZERO, eye)
		assert_gt(near.distance_to(pod), 1.9, "the hull stays out of the line of sight at step %d" % i)


func test_yard_marks_are_out_of_the_picture_and_come_back_as_they_were() -> void:
	var film: Intro = add_child_autofree(Intro.new())
	var spot := BuildSpot.new()
	var hidden := BuildSpot.new()
	add_child_autofree(spot)
	add_child_autofree(hidden)
	hidden.visible = false
	film._hide_yard_marks()
	assert_false(spot.visible)
	assert_eq(spot.process_mode, Node.PROCESS_MODE_DISABLED, "its own clock must not show it again")
	film._show_yard_marks()
	assert_true(spot.visible)
	assert_false(hidden.visible, "one that was hidden stays hidden")
	assert_eq(spot.process_mode, Node.PROCESS_MODE_INHERIT)


func test_thrown_trash_flies_and_comes_to_rest() -> void:
	var film: Intro = add_child_autofree(Intro.new())
	film._throw_junk()
	assert_gt(film._thrown.size(), 10)
	var highest: float = 0.0
	for i: int in 60 * 5:
		film._fly_thrown(1.0 / 60.0)
		for p: Dictionary in film._thrown:
			highest = maxf(highest, (p["at"] as Vector3).y)
	assert_gt(highest, 0.8)
	for p: Dictionary in film._thrown:
		assert_eq(p["vel"], Vector3.ZERO, "every piece lies still in the end")
		assert_almost_eq((p["at"] as Vector3).y, 0.05, 0.001)
	film._clear_fx()
	assert_true(film._thrown.is_empty())


## Every corner of a pod's solid parts, in the pod's own frame.
func _corners(n: Node, inv: Transform3D, out: PackedVector3Array) -> void:
	if n.name in [&"Spill", &"Scorch"]:
		return  # flat light and soot, only for the ground
	if n is Node3D and not (n as Node3D).visible:
		return  # repair parts, not fitted yet
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var x: Transform3D = inv * (n as Node3D).global_transform
		for v: Vector3 in (n as MeshInstance3D).mesh.get_faces():
			out.append(x * v)
	for c: Node in n.get_children():
		_corners(c, inv, out)


## Shortest corner to corner distance between two pods, looking only near the gap between them.
func _gap(pts: PackedVector3Array, a: Transform3D, b: Transform3D) -> float:
	var axis: Vector3 = b.origin - a.origin
	var mid: float = axis.length() * 0.5
	axis = axis.normalized()
	var near_a: Dictionary = {}
	var near_b: Dictionary = {}
	for p: Vector3 in pts:
		var pa: Vector3 = a * p
		var pb: Vector3 = b * p
		if (pa - a.origin).dot(axis) > mid - 0.4:
			near_a[pa.snappedf(0.02)] = true
		if (b.origin - pb).dot(axis) > mid - 0.4:
			near_b[pb.snappedf(0.02)] = true
	var best: float = INF
	for pa: Vector3 in near_a:
		for pb: Vector3 in near_b:
			best = minf(best, pa.distance_squared_to(pb))
	return sqrt(best)


## Lucas, 23 Dec: "the pod when escaping clips through other pods".
func test_the_freed_pod_never_touches_the_pods_beside_it() -> void:
	var ark := CradleShip.new()
	add_child_autofree(ark)
	ark.rotation.y = -PI * 0.5  # as the film flies it
	var pts := PackedVector3Array()
	var home: Transform3D = ark.pod_xform(2)
	_corners(ark._pods[2].get_child(0), home.affine_inverse(), pts)
	assert_gt(pts.size(), 1000, "the pod's own shape is measured")
	var least: float = INF
	for f: int in 29:  # up to 2.8 s: past there it is more than two metres under the rack
		var tau: float = f * 0.1
		var at: Transform3D = home
		at.origin += Intro.release_offset(tau)
		at.basis = Basis(Vector3(1, 0, 0.4).normalized(), Intro.release_tilt(tau)) * home.basis
		for k: int in [1, 3]:
			least = minf(least, _gap(pts, at, ark.pod_xform(k)))
	assert_between(least, 0.2, 1.0, "always air between the freed pod and the next ones (%.2f m)" % least)
	assert_lt(Intro.release_offset(2.0).y, -EscapePod.HEIGHT, "it is under the others before it drops behind")
	for f: int in 21:
		assert_eq(Intro.release_offset(f * 0.1).x, 0.0, "straight down until then")
