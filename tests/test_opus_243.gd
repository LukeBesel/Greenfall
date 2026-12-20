extends GutTest
## [O243] Verdance Bot Fabricator with protected funds: what must stay in the wallet (pinned 6762a034).
## Pins the reserve phases that docs/opus/O243.md and tools/opus/o243/protected_spend.py rely on.

var _flags: Dictionary
var _cur: Dictionary
var _homeward: Variant


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_cur = {}
	for id: String in ["cubes", "parts"]:
		_cur[id] = GameState.get_currency(id).to_float()


func after_each() -> void:
	GameState.flags = _flags
	for id: String in _cur:
		GameState.currencies[id] = BigNum.from_float(float(_cur[id]))


func _fab() -> BotFabricator:
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["mix"] = (BotFabricator.settings("verdance").default_mix as Dictionary).duplicate()
	st["paused"] = false
	st["protected"] = true
	var f := BotFabricator.new()
	f.planet_id = "verdance"
	f.set_process(false)
	autofree(f)
	return f


func test_protected_line_keeps_twelve_and_a_half_thousand() -> void:
	GameState.flags.erase("rocket_piece_fuel")
	GameState.flags.erase("rocket_piece_plates")
	var keep := BotFabricator.reserve_for(null, "verdance")
	assert_eq(float(keep.get("cubes", 0.0)), 12500.0)
	assert_eq(float(keep.get("parts", 0.0)), 300.0)
	var f := _fab()
	var need := f._required("scoopie")
	assert_eq(float(need.cubes), 12650.0, "first Scoopie needs price + reserve in the wallet")
	assert_eq(float(need.parts), 330.0)
	GameState.currencies["cubes"] = BigNum.from_float(12649.0)
	GameState.currencies["parts"] = BigNum.from_float(1000.0)
	assert_false(GameState.can_afford_all(need), "a wallet one cube short pays nothing")


func test_fuel_piece_switches_the_reserve_to_the_orbital_drive() -> void:
	if Homeward.drive() >= 5:
		pending("this profile already has the Mk V drive")
		return
	GameState.flags["rocket_piece_fuel"] = true
	assert_true(BotFabricator.saving_for_drive("verdance"))
	var keep := BotFabricator.reserve_for(null, "verdance")
	var mk5: Dictionary = Homeward.drive_def(5).get("cost", {})
	assert_eq(float(keep.cubes), float(mk5.cubes), "the line keeps the whole Mk V price")
	assert_eq(float(keep.cubes), 1200000.0)
	var f := _fab()
	assert_true(f.drive_reserve_active(), "the panel shows 'Drive reserve'")
	GameState.currencies["cubes"] = BigNum.from_float(1000000.0)
	GameState.currencies["parts"] = BigNum.from_float(5000.0)
	assert_false(GameState.can_afford_all(f._required("scoopie")), "a million cubes still pay no robot")


func test_turning_protection_off_needs_only_the_price() -> void:
	GameState.flags["rocket_piece_fuel"] = true
	var f := _fab()
	f.set_protected_funds(false)
	var need := f._required("haulbug")
	assert_eq(float(need.cubes), 400.0)
	assert_eq(float(need.parts), 40.0)
