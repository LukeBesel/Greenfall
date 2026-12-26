extends GutTest
## Exercise the same two lookups the objective uses, with the real card order, hub
## state and treasure definitions. No terrain or rocket animation needed.

class Yard extends Node3D:
	var orbit: SliceOrbit
	var patch: Node3D


const KEEPSAKE := "treasures_found"
const DISC := "cds_found"
const NEAR := Vector3(2, 0, 0)
const FAR := Vector3(9, 0, 0)

var _was: Dictionary
var _yard: Yard
var _finds: Treasures


func before_each() -> void:
	_was = {"flags": GameState.flags, "orbit": GameState.orbit, "planet": PlanetCfg.current,
		"files": Tunes.file_override}
	GameState.flags = {"songs": {"first_cd": true, "found": []}}
	GameState.orbit = {}
	Tunes.file_override = {}
	for song: Dictionary in Tunes.songs():
		Tunes.file_override[song["id"]] = true
	_yard = Yard.new()
	add_child_autofree(_yard)
	_yard.patch = Node3D.new()
	_yard.add_child(_yard.patch)
	_yard.orbit = SliceOrbit.new()
	_yard.add_child(_yard.orbit)
	var sites := OrbitSites.new()
	sites.set_process(false)
	_yard.orbit.add_child(sites)
	_yard.orbit.sites = sites
	sites.so = _yard.orbit
	var frame := HubFrame.new()
	frame.set_process(false)
	_yard.add_child(frame)
	_yard.orbit.hub_frame = frame
	_finds = Treasures.new()
	_finds.name = "Treasures"
	_finds.set_process(false)
	frame.add_child(_finds)


func after_each() -> void:
	GameState.flags = _was.flags
	GameState.orbit = _was.orbit
	PlanetCfg.current = _was.planet
	Tunes.file_override = _was.files


func _card(p: String, id: String, key: String = KEEPSAKE) -> void:
	PlanetCfg.current = p
	_finds.placed.clear()
	var chain := PlanetSteps.objectives([], p)
	var ids: Array = chain.map(func(d: Dictionary) -> String: return str(d.get("id", "")))
	var index := ids.find(id)
	assert_gte(index, 0, id)
	if index >= 0:
		assert_eq(chain[index].get("key"), key, id)
	GameState.flags["route_ids"] = ids
	GameState.flags["objective_step"] = index


func _place(d: Dictionary, at: Vector3) -> void:
	var item := Node3D.new()
	_finds.add_child(item)
	item.position = at
	item.hide()  # buried under trash until the player cleans this hex
	_finds.placed.append({"id": d["id"], "def": d, "node": item})


func _named(p: String, steps: Array, expected: Array) -> void:
	var items := Treasures.list(p)
	assert_eq(items.size(), 3)
	for i: int in steps.size():
		_card(p, steps[i])
		assert_eq(items[i]["id"], expected[i])
		var site := int(items[i]["site"])
		HubPlan.state(site)["seen"] = true
		_place(items[(i + 1) % items.size()], NEAR)
		assert_null(PlanetSteps.find_spot(_yard, KEEPSAKE), steps[i])
		assert_eq(PlanetSteps.find_site(KEEPSAKE), site, steps[i])
		_place(items[i], FAR)
		assert_eq(PlanetSteps.find_spot(_yard, KEEPSAKE), FAR, steps[i])
		var named: Dictionary = _finds.placed.back()
		named["taken"] = true
		assert_null(PlanetSteps.find_spot(_yard, KEEPSAKE), steps[i])
		named["taken"] = false
		(named["node"] as Node3D).free()
		assert_null(PlanetSteps.find_spot(_yard, KEEPSAKE), steps[i])


func _disc(p: String, id: String, site: int) -> void:
	_card(p, id, DISC)
	var discs := Treasures.cds(p)
	assert_gte(discs.size(), 2)
	if discs.size() < 2:
		return
	assert_eq(int(discs[0]["site"]), site, id)
	HubPlan.state(site)["woken"] = true
	HubPlan.state(int(discs[1]["site"]))["seen"] = true
	_place(discs[1], NEAR)
	_place(Treasures.list(p)[0], Vector3.ONE)
	assert_null(PlanetSteps.find_spot(_yard, DISC), id)
	assert_eq(PlanetSteps.find_site(DISC), site, id)
	_place(discs[0], FAR)
	assert_eq(PlanetSteps.find_spot(_yard, DISC), FAR, id)
	Tunes.st()["found"] = [discs[0]["cd"]]
	assert_eq(PlanetSteps.find_spot(_yard, DISC), NEAR, id)
	assert_eq(PlanetSteps.find_site(DISC), int(discs[1]["site"]), id)


func test_verdance_keeps_its_own_intro_and_ignores_foreign_and_other_finds() -> void:
	PlanetCfg.current = "verdance"
	assert_eq(PlanetSteps.finds_here(KEEPSAKE), -1)
	assert_eq(PlanetSteps.finds_here(DISC), -1)
	_place(Treasures.list("ochre")[0], NEAR)
	_place(Treasures.cds("verdance")[0], Vector3.ONE)
	_place(Treasures.list("verdance")[0], FAR)
	assert_eq(PlanetSteps.find_spot(_yard, KEEPSAKE), FAR)
	GameState.flags["treasures"] = ["tin_rocket"]
	assert_null(PlanetSteps.find_spot(_yard, KEEPSAKE))


func test_ochre_prefers_sams_named_thing_then_the_missing_one_on_continue() -> void:
	_named("ochre", ["ochre_sam_1", "ochre_sam_2", "ochre_sam_3"], ["lunch_tin", "shift_tally", "dust_goggles"])
	_card("ochre", "ochre_sam_2")
	GameState.flags["treasures"] = ["shift_tally"]
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	_place(Treasures.others("ochre")[0], NEAR)
	_place(Treasures.list("ochre")[0], FAR)
	assert_eq(PlanetSteps.find_site(KEEPSAKE), 0)
	assert_eq(PlanetSteps.find_spot(_yard, KEEPSAKE), FAR)


func test_tidewell_ruths_things_and_the_ore_barge_disc() -> void:
	_named("tidewell", ["tw_keepsake", "tw_keepsake2", "tw_keepsake3"], ["keeper_log", "oil_can", "headset"])
	_disc("tidewell", "tw_cd", 3)


func test_rime_drill_camp_thaw_springs_then_any_remaining_keepsake() -> void:
	_named("rime", ["rime_keepsake"], ["thermos"])
	_disc("rime", "rime_cd", 1)
	_card("rime", "rime_keepsakes")
	_place(Treasures.list("rime")[1], NEAR)
	_place(Treasures.list("rime")[0], FAR)
	assert_eq(PlanetSteps.find_spot(_yard, KEEPSAKE), NEAR)


func test_anvil_edwins_things_and_the_tipple_junction_disc() -> void:
	_named("anvil", ["anvil_stamp", "anvil_roll", "anvil_edwin"], ["approved_stamp", "adding_roll", "name_plate"])
	_disc("anvil", "anvil_disc", 3)


func test_unseen_base_and_finished_route_do_not_override_an_available_find() -> void:
	_card("anvil", "anvil_roll")
	_place(Treasures.list("anvil")[0], NEAR)
	assert_eq(PlanetSteps.find_site(KEEPSAKE), 0)
	assert_eq(PlanetSteps.find_spot(_yard, KEEPSAKE), NEAR)
	HubPlan.state(1)["seen"] = true
	assert_eq(PlanetSteps.find_site(KEEPSAKE), 1)
	GameState.flags["objective_step"] = GameState.flags["route_ids"].size()
	assert_eq(PlanetSteps.find_site(KEEPSAKE), 0)
	assert_eq(PlanetSteps.find_spot(_yard, KEEPSAKE), NEAR)


func test_a_missing_track_changes_the_disc_at_thaw_springs_not_the_destination() -> void:
	_card("rime", "rime_cd", DISC)
	var original := Treasures.cds("rime")
	assert_gte(original.size(), 2)
	if original.size() < 2:
		return
	Tunes.file_override[original[0]["cd"]] = false
	var discs := Treasures.cds("rime")
	HubPlan.state(1)["seen"] = true
	assert_eq(discs[0]["id"], original[1]["id"])
	assert_eq(PlanetSteps.find_site(DISC), 1)
	_place(discs[0], FAR)
	assert_eq(PlanetSteps.find_spot(_yard, DISC), FAR)
