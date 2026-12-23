extends GutTest
## Real first-clean ledger, earned headwear, travel and the in-world reveal.

const LockerItems := preload("res://systems/locker_items.gd")
const Finds := preload("res://systems/glim/glim_hat_finds.gd")

var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _orbit: Dictionary
var _funds: Dictionary
var _income: Array[Vector2]
var _profile: Dictionary
var _motion: bool
var _planet: String


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_world = GameState.world
	_orbit = GameState.orbit
	_funds = GameState.currencies
	_income = GameState._income_log
	_profile = CradleMode.profile
	_motion = Settings.reduced_motion
	_planet = PlanetCfg.current
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.orbit = {}
	GameState.currencies = {"cubes": BigNum.from_float(12.0), "parts": BigNum.from_float(8.0)}
	GameState._income_log = []
	CradleMode.profile = CradleMode.default_profile()
	PlanetCfg.current = "verdance"


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	GameState.orbit = _orbit
	GameState.currencies = _funds
	GameState._income_log = _income
	CradleMode.profile = _profile
	Settings.reduced_motion = _motion
	PlanetCfg.current = _planet


func _ready_to_find() -> void:
	GameState.flags["locker_owned"] = true
	Glim.set_found()


func _last_chance() -> void:
	var limit := int(Glim.data()["hat_finds"]["first"]["guarantee"])
	Glim.st()["hat_progress"] = {"count": limit - 1}


func test_hats_need_both_a_repaired_companion_and_a_locker_and_are_never_for_sale() -> void:
	GameState.flags["locker_owned"] = true
	assert_eq(Finds.on_clean(0, Vector3.ZERO), "")
	GameState.flags.clear()
	Glim.set_found()
	assert_eq(Finds.on_clean(1, Vector3.ZERO), "")
	assert_false(Glim.st().has("hat_progress"))
	GameState.flags["locker_owned"] = true
	GameState.stats = {"hexes_cleaned": 400000, "glim_scans": 500}
	Glim.remember_designs()
	assert_eq(Glim.hats().size(), 22)
	assert_eq(Glim.hat_families().size(), 9)
	for hat: Dictionary in Glim.hats():
		assert_false(Glim.hat_owned(hat["id"]))
		assert_false(Glim.equip_hat(hat["id"]))
		assert_false(Glim.buy_look("hats", hat["id"]))
	assert_false(Glim.equip_hat("unknown"))
	assert_eq(Glim.equipped_hat(), "")


func test_finds_are_rare_repeatable_and_complete_without_duplicates() -> void:
	_ready_to_find()
	var first_limit := int(Glim.data()["hat_finds"]["first"]["guarantee"])
	var later_limit := int(Glim.data()["hat_finds"]["later"]["guarantee"])
	var start := GameState.flags.duplicate(true)
	var hits: Dictionary = {}
	var families := Glim.hat_families()
	var found_families: Array[String] = []
	var last := 0
	for hid: int in first_limit + later_limit * (families.size() - 1):
		var id := Finds.on_clean(hid, Vector3.ZERO, true)
		if id.is_empty():
			continue
		var first := hits.is_empty()
		var minimum := int(Glim.data()["hat_finds"]["first" if first else "later"]["minimum"])
		assert_between(hid + 1 - last, minimum, first_limit if first else later_limit)
		assert_false(id in hits.values())
		assert_true(Glim.hat_owned(id))
		var shape := str(Glim.look("hats", id).get("shape", id))
		assert_false(shape in found_families)
		found_families.append(shape)
		if first:
			assert_true(shape in ["cap", "beanie", "bucket"])
		for color_id: String in families[shape]:
			assert_true(Glim.hat_owned(color_id))
		hits[hid] = id
		last = hid + 1
		if hits.size() == families.size():
			break
	assert_eq(hits.size(), families.size())
	var end := Glim.st().duplicate(true)
	assert_eq(Finds.on_clean(last + 1, Vector3.ZERO), "")
	assert_eq(Glim.st(), end, "nothing more is banked when the collection is complete")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 12.0, 0.001)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 8.0, 0.001)
	# Replay the first stretch from a save. Different unrelated random draws
	# cannot change which hex pays out or which hat was buried there.
	GameState.flags = JSON.parse_string(JSON.stringify(start))
	var first_hid := int(hits.keys()[0])
	var found := ""
	for hid: int in first_hid + 1:
		randf()
		found = Finds.on_clean(hid, Vector3.ZERO, true)
		if found != "":
			break
	assert_eq(found, hits[first_hid])
	assert_eq(int(Glim.st()["hat_progress"]["count"]), first_hid + 1)


func test_far_robot_first_clean_gives_one_notice_and_reclears_never_roll() -> void:
	_ready_to_find()
	var grid := SphereGrid.new()
	grid.generate(2)
	grid.radius_m = SphereGrid.radius_for(2, 10.0)
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = autofree(Node3D.new())
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.cells = SphereCells.new(grid.cell_count())
	orbit.globe.field = SphereField.new(grid, SphereTerrain.new(grid, 17), orbit.globe.cells, 17)
	GameState.orbit["hexes_paid"] = {"1": true}
	_last_chance()
	watch_signals(Glim.hat_events)
	var notices: Array[String] = []
	var capture := func(line: String, kind: String) -> void:
		if kind == "story":
			notices.append(line)
	EventBus.toast.connect(capture)
	orbit.on_hex_clean(1, true)
	assert_true(notices.is_empty())
	orbit.on_hex_clean(2, true)
	var progress: Dictionary = Glim.st()["hat_progress"].duplicate()
	GameState.orbit = JSON.parse_string(JSON.stringify(GameState.orbit))
	orbit.on_hex_clean(2, true)
	EventBus.toast.disconnect(capture)
	assert_eq(Glim.st()["hat_progress"], progress)
	assert_eq(notices.size(), 1)
	var owned: Array = Glim.st()["owned"]
	assert_eq(owned.size(), 1)
	var id := str(owned[0]).trim_prefix("hats:")
	assert_true(notices[0].contains(tr(Glim.look("hats", id)["name"])))
	assert_false(Subtitles.cut(notices[0], "story"))
	assert_signal_emit_count(Glim.hat_events, "found_nearby", 0)


func test_discovery_stows_without_equipping_and_survives_both_legs_of_travel() -> void:
	_ready_to_find()
	Glim.st()["owned"].append("tops:halo")
	assert_true(Glim.wear("tops", "halo"))
	_last_chance()
	watch_signals(Glim.hat_events)
	var hat := Finds.on_clean(71, Vector3.UP)
	assert_ne(hat, "")
	assert_signal_emitted_with_parameters(Glim.hat_events, "found_nearby", [hat, Vector3.UP])
	assert_eq(Glim.equipped_hat(), "")
	var shape := str(Glim.look("hats", hat)["shape"])
	var other_color := shape + ("_red" if hat.ends_with("_mint") else "_mint")
	assert_true(Glim.equip_hat(other_color))
	assert_true(Glim.equip_hat(other_color))
	assert_signal_emit_count(Glim.hat_events, "changed", 1)
	LockerItems.archive(CradleMode.profile, GameState.flags)
	var home := GameState.flags
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	GameState.flags = {}
	PlanetCfg.current = "ochre"
	CradleMode.restore_locker()
	assert_true(Glim.hat_owned(hat))
	assert_eq(Glim.equipped_hat(), other_color)
	assert_true(Glim.equip_hat(""))
	assert_eq(Glim.worn("tops"), "halo")
	assert_signal_emit_count(Glim.hat_events, "changed", 2)
	assert_eq(Finds.on_clean(71, Vector3.ZERO), "")
	LockerItems.archive(CradleMode.profile, GameState.flags)
	GameState.flags = home
	PlanetCfg.current = "verdance"
	CradleMode.restore_locker()
	assert_eq(Glim.equipped_hat(), "", "an old world cannot put a removed hat back on")
	assert_true(Glim.hat_owned(hat))
	var progress: Dictionary = Glim.st()["hat_progress"]
	assert_eq(int(progress["count"]) - int(progress["last"]), 1)
	assert_eq(Glim.st()["owned"].count(Glim.key_of("hats", hat)), 1)


func test_early_color_families_preserve_older_hats_and_do_not_unlock_one_another() -> void:
	_ready_to_find()
	Glim.st()["owned"] = ["hats:sleepy_fox"]
	assert_true(Glim.equip_hat("sleepy_fox"))
	_last_chance()
	var hat := Finds.on_clean(9, Vector3.ZERO, true)
	var shape: String = Glim.look("hats", hat)["shape"]
	assert_eq(Glim.equipped_hat(), "sleepy_fox")
	for family: String in ["cap", "beanie", "bucket"]:
		var colors := {}
		for id: String in Glim.hat_families()[family]:
			var color := str(Glim.look("hats", id)["color"])
			assert_true(Color.html_is_valid(color))
			colors[color] = true
			assert_eq(Glim.hat_owned(id), family == shape)
		assert_eq(colors.size(), 4)
	assert_false(Glim.hat_owned("cherry_bucket"))


func test_one_cap_find_covers_both_directions_and_saves_the_selected_color() -> void:
	_ready_to_find()
	# A cap discovered before the backwards versions existed is sufficient.
	Glim.st()["owned"] = ["hats:cap_cobalt"]
	assert_eq(Glim.hat_families()["cap"].size(), 8)
	for shade: String in ["cobalt", "red", "mint", "yellow"]:
		var front := "cap_" + shade
		var back := "cap_back_" + shade
		assert_true(Glim.hat_owned(front))
		assert_true(Glim.hat_owned(back))
		assert_false(Glim.look("hats", front).get("backward", false))
		assert_true(Glim.look("hats", back)["backward"])
		assert_eq(Glim.look("hats", front)["color"], Glim.look("hats", back)["color"])
		assert_true(Glim.equip_hat(front))
		assert_true(Glim.equip_hat(back))
	LockerItems.archive(CradleMode.profile, GameState.flags)
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	GameState.flags = {}
	PlanetCfg.current = "ochre"
	CradleMode.restore_locker()
	assert_eq(Glim.equipped_hat(), "cap_back_yellow")
	assert_eq(Glim.st()["owned"], ["hats:cap_cobalt"])
	assert_true(Glim.equip_hat("cap_yellow"))
	assert_false(Glim.hat_owned("bucket_yellow"))
	Glim.st()["owned"] = ["hats:cap_back_red"]
	assert_true(Glim.equip_hat("cap_mint"), "a backwards cap also unlocks its forward colors")
	assert_eq(Glim.st()["owned"].size(), 1)


func test_initial_accepts_one_letter_and_rejects_invalid_input_without_changing_the_hat() -> void:
	assert_eq(Glim.hat_initial(), "")
	Glim.set_found()
	assert_false(Glim.set_hat_initial("c"), "no customization before the Locker")
	_ready_to_find()
	Glim.st()["owned"] = ["hats:cap_red"]
	assert_true(Glim.equip_hat("cap_back_cobalt"))
	watch_signals(Glim.hat_events)
	assert_true(Glim.set_hat_initial("  é "))
	assert_eq(Glim.hat_initial(), "É")
	assert_true(Glim.set_hat_initial("É"))
	for invalid: String in ["AB", "a b", "9", "/", "_", "🌱", "[b]A", "A\nA"]:
		assert_eq(Glim.clean_initial(invalid), "")
		assert_false(Glim.set_hat_initial(invalid))
		assert_eq(Glim.hat_initial(), "É")
	assert_signal_emit_count(Glim.hat_events, "changed", 1)
	assert_true(Glim.set_hat_initial("水"))
	assert_eq(Glim.hat_initial(), "水")
	assert_true(Glim.set_hat_initial(" "))
	assert_eq(Glim.hat_initial(), "")
	assert_signal_emit_count(Glim.hat_events, "changed", 3)
	assert_eq(Glim.equipped_hat(), "cap_back_cobalt")
	assert_eq(Glim.st()["owned"], ["hats:cap_red"])
	Glim.st()["hat_initial"] = "too long"
	assert_eq(Glim.hat_initial(), "")
	Glim.st()["hat_initial"] = 7
	assert_eq(Glim.hat_initial(), "")
	assert_true(Glim.set_hat_initial("j"))
	assert_eq(Glim.hat_initial(), "J")


func test_initial_survives_color_changes_save_and_travel_and_can_be_removed_permanently() -> void:
	_ready_to_find()
	Glim.st()["owned"] = ["hats:cap_yellow"]
	assert_true(Glim.equip_hat("cap_red"))
	assert_true(Glim.set_hat_initial("x"))
	assert_true(Glim.equip_hat(""))
	assert_true(Glim.equip_hat("cap_back_mint"))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(Glim.hat_initial(), "X")
	LockerItems.archive(CradleMode.profile, GameState.flags)
	var home := GameState.flags
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	GameState.flags = {}
	PlanetCfg.current = "ochre"
	CradleMode.restore_locker()
	assert_eq(Glim.hat_initial(), "X")
	assert_eq(Glim.equipped_hat(), "cap_back_mint")
	assert_true(Glim.set_hat_initial(""))
	LockerItems.archive(CradleMode.profile, GameState.flags)
	GameState.flags = home
	PlanetCfg.current = "verdance"
	CradleMode.restore_locker()
	assert_eq(Glim.hat_initial(), "", "the old letter on Verdance stays removed")
	assert_eq(Glim.equipped_hat(), "cap_back_mint")


func test_nearby_hat_is_visible_then_stowed_with_or_without_motion() -> void:
	_ready_to_find()
	var root := Node3D.new()
	add_child_autofree(root)
	var director := GlimDirector.new()
	director.world = root
	director.set_process(false)
	root.add_child(director)
	director.bot = GlimBot.new()
	root.add_child(director.bot)
	director.bot.position = Vector3.UP * 1.7
	director.bot.set_process(false)
	for reduced: bool in [false, true]:
		Settings.reduced_motion = reduced
		director._show_hat_find("baker", Vector3.RIGHT * 3.0)
		var prop := root.get_node("HatFind") as Node3D
		assert_eq(prop.get_child_count(), 1)
		var start := prop.global_position
		await wait_seconds(0.5)
		assert_eq(prop.global_position == start, reduced)
		await wait_seconds(1.6)
		assert_false(is_instance_valid(prop), "no pickup left behind")
