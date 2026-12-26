extends GutTest
## The wardrobe belongs to the profile. Builds, local salvage and quest state
## must not follow it. No disk access, including during the JSON round trip.

var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _districts: Dictionary
var _currencies: Dictionary
var _profile: Dictionary
var _persist: bool
var _input_mode: Input.MouseMode
var _planet: String
var _files: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_world = GameState.world
	_districts = GameState.districts
	_currencies = GameState.currencies
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	_input_mode = Input.mouse_mode
	_planet = PlanetCfg.current
	_files = Tunes.file_override
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.currencies = {"parts": BigNum.from_float(200)}
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	GameState.districts = _districts
	GameState.currencies = _currencies
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	Input.mouse_mode = _input_mode
	PlanetCfg.current = _planet
	Tunes.file_override = _files


func test_locker_is_required_even_if_the_crew_mural_was_already_found() -> void:
	GameState.flags["egg_mural"] = true
	GameState.stats["cubes_made"] = 600
	GameState.stats["plants_bloomed"] = 39
	assert_true(Designs.check_unlocks(true).is_empty())
	assert_false(LumiStyle.swatch_unlocked("mural_rose"))
	assert_false(LumiStyle.buy("swatch", "midnight"))
	assert_false(ShipStyle.buy("paints", "coral"))
	assert_false(ShipStyle.wear("paints", "sunset"))
	assert_eq(GameState.get_currency("parts").to_float(), 200.0)
	YardBuilds.mark_built("locker")
	assert_eq(Designs.check_unlocks(true), ["bolt"] as Array[String])
	assert_false(LumiStyle.swatch_unlocked("mural_rose"))
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	GameState.flags = {}
	CradleMode.restore_locker()
	assert_false(GameState.flags.has("egg_mural"))
	GameState.stats["plants_bloomed"] = 40
	assert_true(LumiStyle.swatch_unlocked("mural_rose"))
	assert_true(Designs.check_unlocks(true).is_empty())
	assert_false(Designs.is_unlocked("pixel"))


func test_ordinary_first_jobs_show_progress_toward_rare_designs() -> void:
	GameState.flags["locker_owned"] = true
	GameState.stats = {"robots_built": 3, "cubes_made": 8, "plants_bloomed": 8, "hexes_cleaned": 10}
	assert_true(Designs.check_unlocks(true).is_empty())
	assert_eq(Designs.progress_text("bolt"), "3 / 15 robots")
	assert_almost_eq(Designs.progress("sprout"), 0.1, 0.001)
	Designs.remember_progress()
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	GameState.stats = {}
	GameState.flags = {}
	CradleMode.restore_locker()
	assert_eq(Designs.progress_text("bolt"), "3 / 15 robots")
	assert_false(Designs.is_unlocked("bolt"))


func test_travel_keeps_owned_and_worn_looks_without_buying_twice() -> void:
	GameState.flags = {"locker_owned": true, "egg_mural": true, "skins_unlocked": ["aurora", "sprout"]}
	GameState.stats["plants_bloomed"] = 40
	LumiStyle.remember_earned()
	assert_true(LumiStyle.buy("swatch", "midnight"))
	var draft := LumiStyle.preset("sprout")
	LumiStyle.set_value(draft, "accent", LumiStyle.swatch_color(LumiStyle.swatch("mural_rose")))
	LumiStyle.set_current(draft)
	LumiStyle.save_look(1, draft, "Garden")
	Designs.set_looks_only(true)
	GameState.flags["robot_designs"] = {"scoopie": {"theme": "sprout", "parts": {"arm": "old"}}}
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	GameState.flags = {"skins_unlocked": ["aurora", "bolt"], "patch_skin": "bolt",
		"robot_designs": {"scoopie": {"glow": "cyan", "parts": {"arm": "new"}}}}
	CradleMode.restore_locker()
	assert_true(Designs.is_unlocked("bolt"))
	assert_true(LumiStyle.same(LumiStyle.current(), draft))
	assert_true(LumiStyle.allowed(draft))
	assert_true(Designs.looks_only())
	assert_eq(LumiStyle.look(1)["name"], "Garden")
	assert_true(LumiStyle.swatch_unlocked("mural_rose"))
	assert_false(GameState.flags.has("egg_mural"), "local discovery stays local")
	assert_false(YardBuilds.built("locker"), "the physical cabinet stays behind")
	assert_false(LumiStyle.buy("swatch", "midnight"))
	assert_eq(GameState.get_currency("parts").to_float(), 160.0)
	var job: Dictionary = GameState.flags["robot_designs"]["scoopie"]
	assert_eq(job["theme"], "sprout")
	assert_eq(job["glow"], "cyan")
	assert_eq(job["parts"]["arm"], "new")
	LumiStyle.delete_look(1)
	LumiStyle.wear_preset("bolt")
	CradleMode.restore_locker()
	assert_eq(Designs.current(), "bolt", "a reload keeps this slot's newer edit")
	assert_true(LumiStyle.look(1).is_empty(), "a deleted look stays deleted")


func test_job_paint_and_glow_keep_independent_resets_when_an_older_world_returns() -> void:
	GameState.flags = {"locker_owned": true, "skins_unlocked": ["bolt", "sprout", "nova"]}
	assert_true(RobotDesign.set_theme(null, "scoopie", "bolt"))
	assert_true(RobotDesign.set_field(null, "scoopie", "glow", "mint"))
	assert_true(RobotDesign.set_field(null, "haulbug", "glow", "violet"))
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	var first := GameState.flags.duplicate(true)
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	GameState.flags = {"robot_designs": {"scoopie": {"glow": "cyan", "livery": "livery_neon"}}}
	CradleMode.restore_locker()
	assert_eq(RobotDesign.theme_for("scoopie"), "bolt")
	assert_eq(RobotDesign.of("scoopie")["glow"], "mint")
	assert_eq(RobotDesign.of("scoopie")["livery"], "livery_neon")
	assert_eq(RobotDesign.of("haulbug")["glow"], "violet")
	assert_eq(RobotDesign.theme_for("haulbug"), "")
	assert_true(RobotDesign.set_field(null, "scoopie", "glow", ""))
	assert_true(RobotDesign.set_theme(null, "haulbug", "sprout"))
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	GameState.flags = first
	CradleMode.restore_locker()
	assert_eq(RobotDesign.theme_for("scoopie"), "bolt")
	assert_eq(RobotDesign.of("scoopie")["glow"], "")
	assert_false(RobotDesign.of("scoopie").has("livery"))
	assert_eq(RobotDesign.theme_for("haulbug"), "sprout")
	assert_eq(RobotDesign.of("haulbug")["glow"], "violet")


func test_glim_and_music_cross_worlds_without_local_pickups_or_double_grants() -> void:
	var flags := {"glim": {"found": true, "designs": "bumble", "owned": ["designs:bumble"], "tiers": {"music": 1}},
		"songs": {"found": ["a", "b"], "plays": {"b": 3}, "first_cd": true, "pending": [73]},
		"radio": {"song": "b"}, "egg_lost_cat": true}
	var local := {"glim": {"found": false, "tiers": {"light": 2}, "owned": ["shells:sunset"]},
		"songs": {"found": ["b", "c"], "plays": {"b": 1}, "pending": [22]}}
	CradleMode.LockerItems.archive(CradleMode.profile, flags)
	for i: int in 2:
		CradleMode.LockerItems.restore(CradleMode.profile, local, GameState.stats)
	assert_true(local["glim"]["found"])
	assert_eq(local["glim"]["designs"], "bumble")
	assert_eq(local["glim"]["owned"], ["designs:bumble", "shells:sunset"])
	assert_eq(local["glim"]["tiers"], {"music": 1, "light": 2})
	assert_eq(local["songs"]["found"], ["a", "b", "c"])
	assert_eq(local["songs"]["plays"]["b"], 3)
	assert_eq(local["songs"]["pending"], [22])
	assert_eq(local["songs"]["secrets"], ["egg_lost_cat"])
	assert_false(local.has("egg_lost_cat"))
	assert_true(local["songs"]["first_cd"])
	assert_eq(local["radio"]["song"], "b")
	assert_eq(GameState.stats["cds_found"], 3)


func test_first_cd_travels_without_filling_ochres_local_find_goal() -> void:
	var first := str(Tunes.first_cd_cfg()["song"])
	var bonus := str(Tunes.first_cd_cfg()["bonus_track"])
	var local_cd := ""  # another disc that lies on Ochre
	for id: String in Tunes.available():
		if local_cd == "" and id != first and id != bonus and Tunes.where_found(id) == "ochre":
			local_cd = id
	Tunes.file_override = {first: true, bonus: true, local_cd: true}
	PlanetCfg.current = "verdance"
	var home := {"songs": {"first_cd": true, "first_id": first, "found": [first, bonus]}}
	CradleMode.LockerItems.archive(CradleMode.profile, home)
	CradleMode.profile["current"] = 1
	PlanetCfg.current = "ochre"
	CradleMode.LockerItems.restore(CradleMode.profile, GameState.flags, GameState.stats)
	var goals: Goals = autofree(Goals.new())
	goals.chain = PlanetSteps.goals([]).filter(func(d: Dictionary) -> bool: return d["id"] == "ochre_cd_1")
	assert_eq(goals.chain.size(), 1)
	if goals.chain.is_empty():
		return
	assert_true(Tunes.is_found(first))
	assert_eq(GameState.stats["cds_found"], 2, "the whole collection travels")
	assert_eq(goals.value_of(0), 0.0, "the landing pad CD was picked up on Verdance")
	Tunes.st()["found"].append(local_cd)
	assert_eq(goals.value_of(0), 1.0, "a real Ochre CD counts")
	# Visit Verdance, then return to an older Ochre snapshot with the same local CD.
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	CradleMode.profile["current"] = 0
	PlanetCfg.current = "verdance"
	CradleMode.LockerItems.restore(CradleMode.profile, home, {})
	CradleMode.LockerItems.archive(CradleMode.profile, home)
	CradleMode.profile["current"] = 1
	PlanetCfg.current = "ochre"
	CradleMode.LockerItems.restore(CradleMode.profile, GameState.flags, GameState.stats)
	assert_eq(goals.value_of(0), 1.0, "revisiting must not count the same CD twice")
	assert_eq(GameState.stats["cds_found"], 3)


func test_lunar_paint_needs_the_orbital_drive_and_a_locker() -> void:
	GameState.flags["rocket_tier"] = 4
	Homeward.state()["drive"] = 5
	assert_false(ShipStyle.unlocked("paints", "lunar"))
	GameState.flags["locker_owned"] = true
	assert_true(ShipStyle.unlocked("paints", "lunar"))
	Homeward.state()["drive"] = 0
	assert_false(ShipStyle.unlocked("paints", "lunar"))


func test_ship_keeps_fitted_parts_and_paint_but_not_local_wake_receipts() -> void:
	GameState.flags = {"rocket_piece_plates": true, "rocket_piece_chart": true, "rocket_piece_fuel": true,
		"ship_style": {"paint": "coral", "owned": ["paints:coral"]}}
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	GameState.flags = {"ship_style": {"paint": "sunset", "owned": ["glows:violet"]}}
	CradleMode.restore_locker()
	assert_false(GameState.flags.has("rocket_piece_plates"))
	assert_eq(HubPlan.rocket_fittings(GameState.flags), PackedStringArray(["plates", "chart", "thrusters", "fuel"]))
	assert_eq(ShipStyle.worn("paints"), "coral")
	assert_true(ShipStyle.unlocked("glows", "violet"))
	assert_true(ShipStyle.unlocked("paints", "coral"))


func test_builder_trials_and_cancel_leave_the_player_unchanged() -> void:
	GameState.flags = {"locker_owned": true, "skins_unlocked": ["aurora", "bolt"]}
	var b := LumiBuilder.new()
	add_child_autofree(b)
	var original := LumiStyle.current()
	b._try_preset("nova")
	assert_true(b._trial.is_empty(), "a locked preset never reaches the turntable")
	assert_eq(b._info.text, Designs.unlock_text("nova"))
	b._try_preset("bolt")
	b._process(0.2)
	assert_eq(b._preview.model.variant, "bolt")
	assert_true(LumiStyle.same(b.edit, original))
	assert_true(LumiStyle.same(LumiStyle.current(), original))
	b._end_trial()
	b._process(0.2)
	assert_eq(b._preview.model.variant, "aurora")
	b._set_style(LumiStyle.preset("bolt"))
	b._looks_only = true
	b._cancel()
	assert_false(Designs.looks_only())
	assert_true(LumiStyle.same(LumiStyle.current(), original))


func test_every_eye_style_uses_one_visor_and_keeps_the_red_beacon() -> void:
	var model := PatchModel.new()
	add_child_autofree(model)
	for shape: String in PatchModel.EYE_SHAPES:
		var style := LumiStyle.preset("aurora")
		LumiStyle.set_value(style, "eye_shape", shape)
		LumiStyle.set_value(style, "head", "none")
		LumiStyle.apply(model, style)
		assert_null(model._face_mat.next_pass, shape)
		assert_eq(int(model._face_mat.get_shader_parameter("eye_shape")), PatchModel.EYE_SHAPES.find(shape))
		assert_almost_eq(float(model._face_mat.get_shader_parameter("eye_radius")), 0.55, 0.001)
		assert_true(model._head.is_ancestor_of(model._beacon), shape)
		model.set_beacon(0.0)
		assert_true(model._beacon.visible)
		assert_gt(model._beacon_mat.emission_energy_multiplier, 0.5)
		assert_gt(model._beacon_mat.emission.r, model._beacon_mat.emission.g)


func test_found_visions_travel_with_the_codex() -> void:
	GameState.flags = {"codex": ["a:b"], "visions_found": ["sea", "town"], "vision_spots": {"3": {"hex": 5}}}
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	CradleMode.profile = JSON.parse_string(JSON.stringify(CradleMode.profile))
	GameState.flags = {}  # the next planet's own save
	CradleMode.restore_locker()
	assert_eq(VisionTvs.found_ids(), ["sea", "town"] as Array[String], "the Codex still has them there")
	assert_false(GameState.flags.has("vision_spots"), "where this world's TVs stood stays here")
	assert_true(VisionTvs.keep("birds"), "one more found there")
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	GameState.flags = {"visions_found": ["sea", "town"]}  # back home: the older save there
	CradleMode.restore_locker()
	assert_eq(VisionTvs.found_ids().size(), 3)


func test_pointing_at_a_choice_tries_it_on_and_only_a_press_keeps_it() -> void:
	GameState.flags = {"locker_owned": true, "skins_unlocked": ["aurora"]}
	var b := LumiBuilder.new()
	add_child_autofree(b)
	await wait_process_frames(2)
	assert_true(b._done_btn.disabled, "nothing new to wear yet")
	b._select("head")
	await wait_process_frames(2)
	assert_true(b._trial.is_empty(), "opening a page tries nothing on")
	var worn := str(b.edit["head"])
	var other: Button = null
	for row: Button in b._choices():
		if LumiStyle.option_unlocked("head", "none") and worn != "none" and row.accessibility_name == tr("None"):
			other = row
	assert_not_null(other)
	other.mouse_entered.emit()
	assert_eq(str(b._trial["head"]), "none")
	assert_eq(str(b.edit["head"]), worn)
	other.mouse_exited.emit()
	assert_true(b._trial.is_empty())
	assert_true(b._done_btn.disabled)
	other.pressed.emit()
	assert_eq(str(b.edit["head"]), "none")
	assert_false(b._done_btn.disabled, "now there is something to wear")
	assert_ne(str(LumiStyle.current()["head"]), "none")
	b._done()
	assert_eq(str(LumiStyle.current()["head"]), "none")
	assert_true(b._done_btn.disabled)


func test_a_tip_goes_with_the_screen_that_showed_it() -> void:
	var tip := TipPanel.new()
	add_child_autofree(tip)
	var b := Button.new()
	add_child(b)
	tip._target = b
	tip._shown_for = b
	tip._panel.visible = true
	b.free()
	tip._process(0.1)
	assert_false(tip._panel.visible)
