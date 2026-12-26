extends GutTest
## The new bin's message is chosen when the reveal ends. Use the
## travelling upgrades and the actual pickup and press labels.

class Yard extends Node:
	var patch: Patch
	var depot: Depot


var _saved: Array
var _yard: Yard
var _camp: Camp


func before_each() -> void:
	_saved = [GameState.stats, GameState.upgrades, CradleMode.profile, Settings.last_input_pad]
	GameState.stats = {}
	GameState.upgrades = {}
	CradleMode.profile = CradleMode.default_profile()
	_yard = autofree(Yard.new())
	_yard.depot = autofree(Depot.new())
	_camp = autofree(Camp.new())
	_camp.world = _yard


func after_each() -> void:
	GameState.stats = _saved[0]
	GameState.upgrades = _saved[1]
	CradleMode.profile = _saved[2]
	Settings.last_input_pad = _saved[3]


func _pilot() -> Patch:
	_yard.patch = add_child_autofree(Patch.new())
	_yard.patch.set_physics_process(false)
	return _yard.patch


func _manual() -> String:
	return tr("Trash bin built. Press [%s] for a bale and take it to the scale.") % Settings.bale_prompt()


func test_loose_dump_is_taught_only_while_allowed() -> void:
	assert_true(Pace.dump_allowed())
	assert_eq(_camp._bin_instruction(), tr("Trash bin built. Walk up to it to empty your chest."))
	GameState.stats["junk_dumps"] = 1
	assert_eq(_camp._bin_instruction(), "")


func test_travelling_baler_uses_the_current_binding_and_auto_bale_switch() -> void:
	GameState.upgrades = {"baler": 1}
	assert_false(Pace.dump_allowed())
	for pad: bool in [false, true]:
		Settings.last_input_pad = pad
		assert_eq(_camp._bin_instruction(), _manual())
	GameState.upgrades["auto_compactor"] = 1
	assert_true(Pace.automatic_press())
	assert_eq(_camp._bin_instruction(), tr("Trash bin built. Take bales to the scale."))
	CradleMode.profile[Pace.HAND_PRESS] = true
	assert_false(Pace.automatic_press())
	assert_eq(_camp._bin_instruction(), _manual())


func test_press_pickup_and_handoff_during_the_reveal() -> void:
	GameState.upgrades = {"baler": 1}
	var pilot := _pilot()
	var carry := tr("Trash bin built. Take bales to the scale.")
	assert_eq(_camp._bin_instruction(), _manual())
	pilot._cubing = 0.4
	assert_eq(_camp._bin_instruction(), carry)
	var bale := autofree(JunkCube.new()) as JunkCube
	pilot._cube_spawned = true
	pilot._ejected_bale = bale
	pilot.prompt = "pick_up"
	for pad: bool in [false, true]:
		Settings.last_input_pad = pad
		var pickup := _camp._bin_instruction()
		assert_eq(pickup, Tutorial.glyphs(tr("Pick up with {interact}. Carry the bale to the scale.")))
		assert_string_contains(pickup, Settings.glyph("interact"))
	pilot._cubing = 0.0
	pilot._ejected_bale = null
	pilot.carried.append(bale)
	assert_eq(_camp._bin_instruction(), carry, "a carried bale wins over the last pickup prompt")
	pilot.prompt = ""
	pilot.carried.append(autofree(JunkCube.new()))
	assert_eq(_camp._bin_instruction(), carry)
	pilot.carried.clear()
	_yard.depot.cashed = 1
	assert_eq(_camp._bin_instruction(), "", "the scale has already taken a bale")


func test_outpost_receipts_do_not_silence_this_bin() -> void:
	GameState.upgrades = {"baler": 1}
	GameState.stats = {"cubes_cashed": 2, "outpost_bales": 2}
	assert_eq(_camp._bin_instruction(), _manual())
	_camp.world = null
	assert_eq(_camp._bin_instruction(), "")
