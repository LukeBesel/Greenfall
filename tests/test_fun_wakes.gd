extends GutTest
## Every Verdance landmark's own moment when its base wakes (planet/sites/wake_moments.gd): plays once,
## in the world, on the live wake only; an awake base that loads or streams in shows how it ended.

const SITES: Array[int] = [9, 7, 8, 2, 4, 5, 1, 3, 6]


func before_all() -> void:
	FaunaSounds.ensure()


func after_each() -> void:
	Settings.reduced_motion = false


func _landmark(site: int, level: int) -> HubLandmarkNode:
	var kind: String = str((HubPlan.entry("verdance", site)["landmark"] as Dictionary)["kind"])
	var lm: HubLandmarkNode = HubLandmarks.create(kind, level, site + 1, "verdance")
	add_child_autofree(lm)
	return lm


## What the player can see of a moment: every part's place, size and whether it shows.
func _picture(m: WakeMoments) -> Dictionary:
	var out: Dictionary = {}
	for key: String in m._p:
		if m._p[key] is Node3D:
			var n: Node3D = m._p[key]
			out[key] = [n.visible, n.transform if n.visible else Transform3D.IDENTITY]
	return out


## The birds, the rings and the mast's lamps are not places of their own.
func _crowd(m: WakeMoments) -> Array:
	var out: Array = []
	for key: String in m._p:
		if m._p[key] is MultiMeshInstance3D:
			out.append((m._p[key] as MultiMeshInstance3D).multimesh.buffer)
		elif key.begins_with("lamp"):
			out.append((m._p[key] as MeshInstance3D).material_override.get_instance_id())
	return out


func test_the_data_fits_the_nine_landmarks() -> void:
	var made: Dictionary = WakeMoments.all()["moments"]
	assert_eq(made.size(), SITES.size())
	for site: int in SITES:
		var id: String = str(HubPlan.entry("verdance", site)["id"])
		assert_true(made.has(id), id)
		var c: Dictionary = made[id]
		assert_between(float(c["seconds"]), 6.0, 13.0, id)
		for cue: Array in c["cues"]:
			assert_true(Audio.has_sound(str(cue[1])), "%s plays %s" % [id, cue[1]])
			assert_lt(float(cue[0]), float(c["seconds"]), id)
		for puff: Array in c["puffs"]:
			assert_true(Vfx._pools.has(str(puff[1])), "%s puffs %s" % [id, puff[1]])


func test_the_home_tower_and_other_planets_have_none() -> void:
	var lm: HubLandmarkNode = _landmark(3, 1)
	assert_null(WakeMoments.attach(lm, 0), "Landing Yard never wakes")
	assert_null(WakeMoments.attach(lm, 1, "testworld"))


func test_each_plays_once_on_its_own_wake_and_ends_as_a_loaded_one_looks() -> void:
	for calm: bool in [false, true]:
		Settings.reduced_motion = calm
		for site: int in SITES:
			var lm: HubLandmarkNode = _landmark(site, 1)
			var m: WakeMoments = WakeMoments.attach(lm, site)
			assert_false(m.playing(), m.id)
			m.on_woke(site + 1)
			assert_false(m.playing(), "%s: another base's wake is not its own" % m.id)
			lm.set_level(2)
			m.on_woke(site)
			m.level_changed()
			assert_true(m.playing(), "%s plays" % m.id)
			var seen: Dictionary = {}
			for i: int in int(m.seconds() * 10.0) + 3:
				if m.playing():
					m._process(0.1)
				lm._process(0.1)
				seen[hash([str(_picture(m)), _crowd(m), lm._angle])] = true
			assert_false(m.playing(), "%s ends" % m.id)
			assert_eq(lm.spin_k, 1.0, "%s: the landmark turns by itself again" % m.id)
			assert_gt(seen.size(), 1 if m.id == "stack_works" else 8, "%s moves" % m.id)  # headless keeps no puffs to compare
			var again: HubLandmarkNode = _landmark(site, 2)
			var loaded: WakeMoments = WakeMoments.attach(again, site)
			assert_false(loaded.playing(), "%s: nothing replays on load" % m.id)
			var a: Dictionary = _picture(m)
			var b: Dictionary = _picture(loaded)
			for key: String in b:
				assert_eq(a[key][0], b[key][0], "%s: %s shows the same after a load" % [m.id, key])
				assert_true((a[key][1] as Transform3D).is_equal_approx(b[key][1]), "%s: %s stands where a load puts it" % [m.id, key])


func test_quitting_in_the_middle_needs_nothing_saved() -> void:
	var before: String = str(GameState.flags)
	var lm: HubLandmarkNode = _landmark(9, 1)
	var m: WakeMoments = WakeMoments.attach(lm, 9)
	lm.set_level(2)
	m.on_woke(9)
	m._process(3.0)
	assert_eq(str(GameState.flags), before)
	var again: WakeMoments = WakeMoments.attach(_landmark(9, 3), 9)
	assert_false(again.playing())
	assert_true((again._p["boot"] as Node3D).visible, "the boot is there")
	assert_almost_eq((again._p["boot"] as Node3D).position, WakeMoments.BOOT, Vector3.ONE * 0.001)


func test_an_old_save_catching_up_settles_without_a_show() -> void:
	var lm: HubLandmarkNode = _landmark(7, 1)
	var m: WakeMoments = WakeMoments.attach(lm, 7)
	assert_false((m._p["piano"] as Node3D).visible, "asleep it hangs in its bundle")
	lm.set_level(2)
	m.level_changed()
	assert_false(m.playing())
	assert_true((m._p["piano"] as Node3D).visible)
	assert_eq((m._p["piano"] as Node3D).position.y, 0.0, "on the ground")


func test_the_wheel_stops_with_a_cabin_at_the_deck() -> void:
	var lm: HubLandmarkNode = _landmark(2, 1)
	var m: WakeMoments = WakeMoments.attach(lm, 2)
	lm.set_level(2)
	m.on_woke(2)
	for i: int in 60:
		m._process(0.1)
		lm._process(0.1)
	assert_almost_eq(fposmod(lm._angle + TAU * 8.0 / 12.0, TAU), TAU * 0.75, 0.01, "the ninth cabin is lowest")


func test_far_from_lumi_nothing_runs() -> void:
	var m: WakeMoments = WakeMoments.attach(_landmark(4, 3), 4)
	m._near = false
	m.set_process(true)
	m._process(0.1)
	assert_false(m.is_processing())


func test_the_signs_fit_in_every_language() -> void:
	var locale: String = TranslationServer.get_locale()
	for lang: String in ["en", "de", "fr", "es", "pt_BR", "zh_CN", "ja"]:
		TranslationServer.set_locale(lang)
		var bus: WakeMoments = WakeMoments.attach(_landmark(5, 2), 5)
		var crane: WakeMoments = WakeMoments.attach(_landmark(1, 2), 1)
		for w: Array in [[bus._p["words"], 3.11], [crane._p["words0"], 1.45], [crane._p["words1"], 1.45]]:
			var l: Label3D = w[0]
			assert_ne(l.text, "")
			assert_lt(l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size, float(w[1]), "%s: %s" % [lang, l.text])
	TranslationServer.set_locale(locale)
