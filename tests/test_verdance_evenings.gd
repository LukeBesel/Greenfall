extends GutTest
## The new pieces rest entirely on the old posts, including at the tight
## fallback sites and on old saves with their positions already chosen.

const SITES := {9: "frames", 4: "shutters", 3: "gauge", 6: "ferry"}
const Dusk := preload("res://planet/planets/verdance/evenings.gd")
const LANGS := ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const WORDS := "res://tools/words/new/astra-evenings-verdance.json"

var _before: Dictionary
var _settings: Array


func before_each() -> void:
	for key: String in ["flags", "stats", "currencies", "orbit"]:
		_before[key] = GameState.get(key)
		GameState.set(key, (_before[key] as Dictionary).duplicate(true))
	GameState.flags = {}
	_settings = [Settings.quality, Settings.reduced_motion, Settings.subtitles_enabled, PlanetCfg.current]
	Settings.subtitles_enabled = false
	Settings.reduced_motion = false
	PlanetCfg.current = "verdance"
	TownEvenings._cfgs = {}


func after_each() -> void:
	for key: String in _before:
		GameState.set(key, _before[key])
	Settings.quality = _settings[0]
	Settings.reduced_motion = _settings[1]
	Settings.subtitles_enabled = _settings[2]
	PlanetCfg.current = _settings[3]
	TownEvenings._cfgs = {}


func _up(site: int) -> TownEvenings:
	var e := TownEvenings.new()
	e.world = autofree(Node.new())
	e.planet = "verdance"
	e.hub_index = site
	e.def = TownEvenings.town(site)
	add_child_autofree(e)
	e.set_process(false)
	e.trace = e.act.trace(str(e.def["caption"]), TownEvenings.cfg()["flags"], 4)
	e.add_child(e.trace)
	e._photo().visible = false
	e.party = e.act.party()
	e.add_child(e.party)
	e._anchor = Node3D.new()
	e._anchor.position = e.act.use_at()
	e.party.add_child(e._anchor)
	return e


func test_the_same_ten_gatherings_have_four_working_models() -> void:
	var found := 0
	for row: Dictionary in HubPlan.entries("verdance"):
		var site := int(row["site"])
		var e := _up(site)
		assert_eq(e.act.get_script(), EveningAct)
		assert_eq(e.act.rooms(), [TownEvenings.ROOM, TownEvenings.ROOM_TIGHT])
		assert_eq(e.act.use_at(), Vector3(0, 0.6, TownEveningProps.TABLE_Z))
		assert_eq(e.def.get("dusk", ""), SITES.get(site, ""))
		assert_not_null(e.party.get_node_or_null("Flash"))
		if site in SITES:
			assert_true(e.party.get_node_or_null("ClosingTime") is Dusk)
			assert_eq(e.def["extra"], "")
			found += 1
		else:
			assert_null(e.party.get_node_or_null("ClosingTime"))
	assert_eq(found, 4)


func test_every_motion_settles_before_the_photo_and_keeps_its_pose() -> void:
	for site: int in SITES:
		var e := _up(site)
		var dusk := e.act._dusk
		var first := dusk._moving[0]
		var before := first.transform
		e.act.step(4.0, -1.0, 0.0)
		assert_eq(first.transform, before)
		e.act.step(0.1, 3.0, 1.0)
		assert_ne(first.transform, before)
		e.act.step(0.1, 7.0, 0.0)
		match site:
			9:
				for sash: Node3D in dusk._moving:
					assert_almost_eq(sash.rotation_degrees.x, 13.0, 0.001)
			4:
				assert_almost_eq(first.position.y, 0.194, 0.001)
				assert_gt(dusk._moving[2].position.y, first.position.y)
			3:
				assert_almost_eq(first.rotation_degrees.z, -60.0, 0.001)
				assert_almost_eq(dusk._moving[1].position.y, 0.973, 0.001)
			6:
				assert_almost_eq(first.position.x, 1.71, 0.001)
		var last := first.transform
		e.act.step(4.0, -1.0, 0.0)
		assert_eq(first.transform, last)


func test_low_and_high_need_no_more_floor_and_no_lights() -> void:
	for site: int in SITES:
		Settings.quality = Settings.Quality.HIGH
		var high := _check_piece(_up(site))
		Settings.quality = Settings.Quality.LOW
		var low := _check_piece(_up(site))
		assert_lt(low, high)
		assert_lt(low, 10000)


func _check_piece(e: TownEvenings) -> int:
	var dusk := e.act._dusk
	var pieces := dusk.find_children("*", "MeshInstance3D", true, false)
	assert_between(pieces.size(), 3, 6)
	assert_true(dusk.find_children("*", "Light3D", true, false).is_empty())
	assert_true(dusk.find_children("*", "CollisionObject3D", true, false).is_empty())
	var n := 0
	for item: Node in pieces:
		var piece := item as MeshInstance3D
		var mesh := piece.mesh
		for surface: int in mesh.get_surface_count():
			n += (mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for t: float in [0.0, 1.2, 3.3, 5.7, 7.0]:
		dusk.show_at(t, false)
		for item: Node in pieces:
			var part := item as MeshInstance3D
			var xf := e.party.global_transform.affine_inverse() * part.global_transform
			var box: AABB = xf * part.get_aabb()
			assert_gt(box.position.y, 2.42)
			var footprint := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			assert_true(TownEvenings.ROOM_TIGHT.encloses(footprint), str(footprint))
	return n


func test_still_mode_shows_the_end_from_the_start_and_the_party_pays_once() -> void:
	Settings.reduced_motion = true
	for site: int in SITES:
		TownEvenings.note(site, 0.5)
		assert_false(TownEvenings.waiting(site))
		TownEvenings.note(site, 1.0)
		assert_true(TownEvenings.waiting(site))
		var e := _up(site)
		var first := e.act._dusk._moving[0]
		var still := first.transform
		e.use()
		assert_eq(e.dance_t, 0.0)
		e._animate(4.0)
		assert_eq(first.transform, still)
		e._animate(6.2)
		assert_eq(first.transform, still)
		assert_lt(e.dance_t, 0.0)
		assert_true(e._photo().visible)
		var flags: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags))
		GameState.flags = flags
		assert_true(TownEvenings.peek(site)["done"])
		assert_false(TownEvenings.finish(site))


func test_four_lines_and_four_captions_in_six_languages() -> void:
	var bank: Dictionary = Economy.read_json(WORDS) if FileAccess.file_exists(WORDS) else {}
	for lang: String in LANGS:
		var po: Translation = load("res://locale/%s.po" % lang)
		for site: int in SITES:
			for field: String in ["juno", "caption"]:
				var en := str(TownEvenings.town(site)[field])
				var words := str(po.get_message(en))
				if words.is_empty():
					words = str((bank.get(en, {}) as Dictionary).get(lang, ""))
				assert_false(words.strip_edges().is_empty(), lang + " " + en)
