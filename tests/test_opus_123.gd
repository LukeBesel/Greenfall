extends GutTest
## [O123] Rebuilding a profile's worlds index from the world slot files when profile.save and its
## backup are both lost (systems/opus/o123/index_recovery.gd). Profiles are built with the game's
## own flights (tools/opus/o123/fixture.gd: SaveManager.save_game, Homeward.travel_to_planet,
## OrbitSites.prepare_arrival). Checks: a unique recovery equals the original index (worlds,
## current, slot mapping, Parts receipt) and, adopted, continues and flies exactly like the intact
## profile; every ambiguity is refused with no index; the recovery never writes.

const Fixture := preload("res://tools/opus/o123/fixture.gd")
const Recovery := preload("res://systems/opus/o123/index_recovery.gd")

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override, Homeward.hud_override, Economy.planet.get("name", "Verdance"),
		GameState.reload_in_memory]
	SaveManager.dev_dir = "o123_test"
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	Homeward.hud_override = 0.0


func after_each() -> void:
	Fixture.wipe()
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	Homeward.hud_override = _keep[7]
	Economy.planet["name"] = _keep[8]
	GameState.reload_in_memory = _keep[9]
	GameState.from_dict(_before)


func _build(nm: String, mode: String) -> Dictionary:
	var b := {}
	assert_eq(Fixture.build(nm, mode, b), "", "%s/%s built by real flights" % [nm, mode])
	return b


func _slots(ws: Array) -> Array:
	return ws.map(func(w: Dictionary) -> int: return int(w["slot"]))


## Continue as a fresh launch (optionally with a recovered profile), then fly to every other planet.
func _play(pristine: Dictionary, recovered: Dictionary = {}) -> Dictionary:
	Fixture.relaunch()
	if not recovered.is_empty():
		CradleMode.profile = CradleMode.from_dict(recovered)
		CradleMode.apply_current()
	var ok := not CradleMode.read_continue_save().is_empty() and SaveManager.load_game()
	var out := {"ok": ok, "planet": Homeward.current_planet(), "slot": SaveManager.slot, "marker": GameState.orbit.get("o123_marker")}
	for w: Dictionary in pristine["worlds"]:
		var k: int = 0 if not w.has("planet") else Fixture.PLANET_IDS.find(str(w["planet"]))
		if k != Homeward.current_planet():
			assert_true(Homeward.travel_to_planet(k, null))
			OrbitSites.prepare_arrival()
	out["slots"] = _slots(CradleMode.worlds())
	out["parts"] = GameState.get_currency("parts").to_float()
	return out


func test_unique_recovery_equals_the_original_index() -> void:
	for nm: String in ["W2", "W2o", "W3", "W3gap"]:
		for mode: String in ["headless", "globe"]:
			var b := _build(nm, mode)
			var pristine: Dictionary = b["profile"]
			var intact := _play(pristine)
			Fixture.restore(b["files"])
			assert_eq(Fixture.apply_case("lost", pristine, mode), "")
			var r := Recovery.reconstruct(Fixture.dir())
			var tag := "%s/%s" % [nm, mode]
			assert_true(r["ok"], "%s recovers: %s" % [tag, str(r["refusals"])])
			assert_eq(Recovery.identity(r["worlds"]), Recovery.identity(pristine["worlds"]), tag + " same worlds, order and records")
			assert_eq(_slots(r["worlds"]), _slots(pristine["worlds"]), tag + " same slot mapping")
			assert_eq(int(r["current"]), int(pristine["current"]), tag + " same current world")
			assert_eq(JSON.stringify(r["campaign_parts"]), JSON.stringify(CradleMode.CampaignParts.receipt(pristine)), tag + " same Parts receipt")
			# Adopted, the recovered index plays exactly like the intact profile: no second planet, no second kit.
			var adopted := _play(pristine, r["profile"])
			for key: String in ["ok", "planet", "slot", "marker", "slots"]:
				assert_eq(adopted[key], intact[key], "%s adopted %s" % [tag, key])
			assert_almost_eq(float(adopted["parts"]), float(intact["parts"]), 0.0001, tag + " adopted Parts")


## W3gap really has slot-number gaps (Ochre 2, Tidewell 4), assigned by production's _next_slot.
func test_gap_profile_has_real_slot_gaps() -> void:
	var b := _build("W3gap", "globe")
	assert_eq(_slots(b["profile"]["worlds"]), [0, 2, 4])


func test_every_ambiguity_is_refused() -> void:
	var n := 0
	for nm: String in ["W2", "W2o", "W3", "W3gap"]:
		for mode: String in ["globe", "bare"]:
			var b := _build(nm, mode)
			for c: String in Fixture.CASES:
				Fixture.restore(b["files"])
				var expect := Fixture.apply_case(c, b["profile"], mode)
				if expect == "" or expect == "undetectable" or expect == "skip":
					continue
				var r := Recovery.reconstruct(Fixture.dir())
				var reasons: Array = (r["refusals"] as Array).map(func(x: Dictionary) -> String: return x["reason"])
				var tag := "%s/%s/%s" % [nm, mode, c]
				assert_false(r["ok"], tag + " refused")
				assert_has(reasons, expect, tag + " names " + expect)
				assert_false(r.has("profile"), tag + " offers no index")
				assert_eq(r["worlds"], [], tag + " guesses no worlds")
				n += 1
	assert_eq(n, 102, "refusal cases checked")


func test_unique_cases_with_damaged_slot_copies_still_recover() -> void:
	for nm: String in ["W2", "W3gap"]:
		var b := _build(nm, "globe")
		for c: String in ["legacy_nine", "tmp_only", "main_garbage"]:
			Fixture.restore(b["files"])
			assert_eq(Fixture.apply_case(c, b["profile"], "globe"), "")
			var r := Recovery.reconstruct(Fixture.dir())
			assert_true(r["ok"], "%s/%s: %s" % [nm, c, str(r["refusals"])])
			assert_eq(Recovery.identity(r["worlds"]), Recovery.identity(b["profile"]["worlds"]))
			assert_eq(int(r["current"]), int(b["profile"]["current"]))


func test_recovery_never_writes_or_changes_the_live_profile() -> void:
	var b := _build("W3", "globe")
	Fixture.restore(b["files"])
	Fixture.apply_case("main_garbage", b["profile"], "globe")
	var before := Fixture.snapshot()
	var live := CradleMode.profile.duplicate(true)
	var r := Recovery.reconstruct(Fixture.dir())
	assert_true(r["ok"])
	assert_eq(Fixture.snapshot(), before, "no file written, moved or mended")
	assert_eq(CradleMode.profile, live)
	assert_true(CradleMode.persist)


func test_the_flight_guard_names_the_planets_an_unlisted_slot_could_be() -> void:
	var b := _build("W2", "globe")
	var ochre := Fixture.slot_of(b["profile"], 1)
	Fixture.restore(b["files"])
	Fixture.apply_case("dup_planet", b["profile"], "globe")
	var r := Recovery.reconstruct(Fixture.dir())
	assert_false(r["ok"])
	assert_eq(Recovery.could_hold(r, [0]), {ochre: 1, 6: 1}, "both Ochre copies hold Ochre only")
	Fixture.restore(b["files"])
	Fixture.apply_case("planet_unknown", b["profile"], "globe")
	assert_eq(Recovery.could_hold(Recovery.reconstruct(Fixture.dir()), [0]), {ochre: -1}, "an unnamed slot could be any planet")


func test_on_base_a_lost_index_makes_a_second_ochre_with_a_second_kit() -> void:
	# Characterises this SHA (6762a034): the outcome the recovery prevents. Flips once integrated.
	var b := _build("W2", "globe")
	var intact := _play(b["profile"])
	Fixture.restore(b["files"])
	Fixture.apply_case("lost", b["profile"], "globe")
	var lost := _play(b["profile"])
	assert_eq(intact["slots"], [0, 1])
	assert_eq(lost["slots"], [0, 2], "Ochre made again in slot 2 while slot 1 is on disk")
	assert_almost_eq(float(lost["parts"]) - float(intact["parts"]), 400.0, 0.0001, "the arrival kit paid twice")
