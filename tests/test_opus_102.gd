extends GutTest
## O102 · Perfect versus ordinary compaction with mixed cargo, sorting
## requests and interrupted timing windows. Every case drives the real
## Patch press (start_cube, _handle_cubing, _spawn_cube, _handle_scoop),
## Economy.evaluate_cube, JunkCube save info, WorldEvents sorting credit,
## Contracts counters and AutoBaler._start_press. Values are checked
## against an independent ledger computed here from data/junk.json prices.
##
## Tests named test_f1_* and test_f3_* state the intended invariant. On
## 6762a034 they FAIL (reproduced defects). See docs/opus/O102.md.

class Yard extends Node3D:
	var field = null
	var view = null
	var events = null
	var litter = null
	var depot = null
	var objectives = null
	var cubes: Array[JunkCube] = []

	func add_cube(cube: JunkCube) -> void:
		cubes.append(cube)
		add_child(cube)

	func salvage_materials(_kind: String, _volume: float) -> void:
		pass


## One ordinary flat bite per lock, delivered by the test, so the timing
## window is measured independently of field geometry and frame rate.
class ScoopProbe extends Patch:
	var bites := 0

	func _take_local_salvage() -> bool:
		bites += 1
		_reserve_piece(SphereField.FLAT_BITE_VOL)
		return true


class Taps extends InputSource:
	var cube := false
	var scoop := false

	func cube_pressed() -> bool:
		var c := cube
		cube = false
		return c

	func scoop_held() -> bool:
		return scoop


var yard: Yard
var player: ScoopProbe
var _stats: Dictionary
var _upgrades: Dictionary
var _hold: bool


func before_each() -> void:
	_stats = GameState.stats.duplicate(true)
	_upgrades = GameState.upgrades.duplicate()
	_hold = Settings.hold_to_scoop
	GameState.upgrades = {"baler": 1, "compartment_size": 1}
	yard = Yard.new()
	add_child_autofree(yard)
	player = ScoopProbe.new()
	player.world = yard
	player.input = Taps.new()
	yard.add_child(player)
	player.set_physics_process(false)


func after_each() -> void:
	GameState.stats = _stats
	GameState.upgrades = _upgrades
	Settings.hold_to_scoop = _hold


# --- independent ledger --------------------------------------------------------

static func _price(t: String) -> float:
	return float(Economy.junk_types.get(t, {}).get("value", 1.0))


## Recomputed from the rules in data/patch.json, not from evaluate_cube.
static func _ledger(contents: Dictionary, cap: float, base_mult: float) -> Dictionary:
	var vol := 0.0
	var raw := 0.0
	var kinds := 0
	for t: String in contents:
		if float(contents[t]) > 0.0:
			kinds += 1
			vol += float(contents[t])
			raw += float(contents[t]) * _price(t)
	var r: Dictionary = Economy.cube_rules
	var band: Array = r.get("perfect_band", [0.9, 1.0])
	var fill := vol / cap
	var lumpy := fill > float(band[1]) + 0.0001
	var perfect := not lumpy and fill >= float(band[0])
	var grace := minf(cap * float(r.get("overfill_grace", 0.0)), float(r.get("overfill_grace_max", 0.0)))
	var penalized := lumpy and vol > cap * float(band[1]) + grace + 0.0001
	var m := base_mult
	if kinds == 1:
		m *= float(r.get("pure_mult", 2.0))
	if perfect:
		m *= float(r.get("perfect_mult", 1.5))
	if penalized:
		m *= float(r.get("lumpy_mult", 0.8))
	return {"value": raw * m, "volume": vol, "perfect": perfect, "penalized": penalized, "raw": raw}


func _load(contents: Dictionary) -> void:
	for t: String in contents:
		player.compartment.add(t, float(contents[t]))


## Press with the real input path and run the ram to ejection.
func _press_now() -> JunkCube:
	var before := yard.cubes.size()
	(player.input as Taps).cube = true
	player._handle_cubing(0.0)
	player._crunched = true  # skip shake and particles
	var guard := 0
	while player._cubing > 0.0 and guard < 400:
		player._handle_cubing(1.0 / 60.0)
		guard += 1
	return yard.cubes[before] if yard.cubes.size() > before else null


func _mixed(cap: float, fill: float) -> Dictionary:
	# 45 % metal, 35 % plastic, 20 % glass by volume.
	var v := cap * fill
	return {"metal": v * 0.45, "plastic": v * 0.35, "glass": v * 0.20}


# --- value, Perfect band and mass ----------------------------------------------

func test_mixed_cargo_value_matches_ledger_across_the_band() -> void:
	var cap := player.capacity()
	var mult := Economy.stat("cube_value_mult")
	var rows := 0
	for fill: float in [0.30, 0.6, 0.8999, 0.9, 0.95, 1.0, 1.0 + 0.5 / cap, 1.0 + 0.09 + 0.01, 1.25]:
		var c := _mixed(cap, fill)
		var got := Economy.evaluate_cube(c, cap)
		var want := _ledger(c, cap, mult)
		assert_almost_eq((got.value as BigNum).to_float(), float(want.value), 0.0005 * maxf(1.0, float(want.value)), "fill %.4f value" % fill)
		assert_eq(bool(got.perfect), bool(want.perfect), "fill %.4f perfect" % fill)
		assert_eq(bool(got.penalized), bool(want.penalized), "fill %.4f penalized" % fill)
		assert_almost_eq(float(got.volume), float(want.volume), 0.0001, "fill %.4f volume" % fill)
		assert_false(bool(got.pure), "three materials are never Pure")
		rows += 1
	assert_eq(rows, 9)


func test_perfect_press_earns_exactly_perfect_mult_per_unit_over_any_ordinary_press() -> void:
	var cap := player.capacity()
	var pm := float(Economy.cube_rules.get("perfect_mult", 1.5))
	var perfect_rate := 0.0
	var best_ordinary := 0.0
	for i: int in 41:
		var fill := 0.3 + i * 0.025  # 0.30 .. 1.30
		var c := _mixed(cap, fill)
		var got := Economy.evaluate_cube(c, cap, 1.0)
		var rate := (got.value as BigNum).to_float() / float(_ledger(c, cap, 1.0).raw)
		if bool(got.perfect):
			perfect_rate = rate
		else:
			best_ordinary = maxf(best_ordinary, rate)
	assert_almost_eq(perfect_rate, pm, 0.0001)
	assert_almost_eq(best_ordinary, 1.0, 0.0001, "no ordinary or overstuffed press beats raw value")
	assert_gt(perfect_rate, best_ordinary)


func test_real_press_conserves_mass_and_value_and_credits_perfect_once() -> void:
	var cap := player.capacity()
	var mult := Economy.stat("cube_value_mult")
	var cases := [[0.95, true], [0.6, false], [1.0 + 0.5 / cap, false]]
	for row: Array in cases:
		var c := _mixed(cap, float(row[0]))
		var want := _ledger(c, cap, mult)
		var made0 := int(GameState.stats.get("cubes_made", 0))
		var perf0 := int(GameState.stats.get("perfect_cubes", 0))
		var lumpy0 := int(GameState.stats.get("lumpy_cubes", 0))
		_load(c)
		var cube := _press_now()
		assert_not_null(cube, "fill %.3f ejected" % row[0])
		if cube == null:
			continue
		assert_true(player.compartment.is_empty(), "chest emptied once")
		assert_almost_eq(float(cube.info.volume), float(want.volume), 0.0001, "mass conserved")
		assert_almost_eq(cube.value.to_float(), float(want.value), 0.0005 * float(want.value), "value from ledger")
		assert_eq(bool(cube.info.perfect), bool(row[1]))
		assert_eq(int(GameState.stats.get("cubes_made", 0)) - made0, 1)
		assert_eq(int(GameState.stats.get("perfect_cubes", 0)) - perf0, 1 if row[1] else 0, "Perfect credit only for a band press")
		assert_eq(int(GameState.stats.get("lumpy_cubes", 0)) - lumpy0, 1 if float(row[0]) > 1.0 else 0)
		# The bale survives a save with its grade, size and price.
		var back := JunkCube.from_dict(cube.to_dict())
		assert_almost_eq(back.value.to_float(), cube.value.to_float(), 0.0001)
		assert_eq(bool(back.info.perfect), bool(cube.info.perfect))
		assert_almost_eq(float(back.info.volume), float(cube.info.volume), 0.0001)
		assert_eq(str(back.info.dominant), str(cube.info.dominant))
		back.free()


func test_perfect_contract_counts_ejections_not_sales_and_ignores_ordinary_presses() -> void:
	var cap := player.capacity()
	var slot := Contracts.make_offer(Contracts.template("perfect_bales"), 0)
	Contracts.accept_slot(slot, Contracts.value_of(slot, GameState.stats, 0))
	for fill: float in [0.6, 0.95, 1.2, 0.91, 0.5]:
		_load(_mixed(cap, fill))
		_press_now()
	assert_eq(Contracts.count_of(slot, Contracts.value_of(slot, GameState.stats, 0)), 2.0, "two band presses of five")
	var team := Contracts.make_offer(Contracts.template("team_press"), 0)
	Contracts.accept_slot(team, Contracts.value_of(team, GameState.stats, 0))
	_load(_mixed(cap, 0.95))
	_press_now()
	_load(_mixed(cap, 0.4))
	_press_now()
	assert_eq(Contracts.count_of(team, Contracts.value_of(team, GameState.stats, 0)), 2.0, "team presses count Perfect and ordinary alike")


func test_metal_sorting_credit_needs_metal_plurality_and_is_independent_of_grade() -> void:
	var events: WorldEvents = autofree(WorldEvents.new())
	var cap := player.capacity()
	var base := int(GameState.stats.get("ev_metal_bales", 0))
	# Perfect mixed, ordinary mixed, overstuffed mixed: all metal-plurality.
	for fill: float in [0.95, 0.5, 1.2]:
		events._on_cube_made(Economy.evaluate_cube(_mixed(cap, fill), cap))
	# Plastic plurality, whatever the grade.
	events._on_cube_made(Economy.evaluate_cube({"plastic": cap * 0.5, "metal": cap * 0.45}, cap))
	assert_eq(int(GameState.stats.get("ev_metal_bales", 0)) - base, 3)


## F3: a bale with equal metal and plastic counts as metal-heavy only when
## metal entered the chest first. The same cargo should earn the same credit.
func test_f3_equal_split_sorting_credit_does_not_depend_on_scoop_order() -> void:
	var cap := player.capacity()
	var credit := []
	for order: Array in [["metal", "plastic"], ["plastic", "metal"]]:
		var events: WorldEvents = autofree(WorldEvents.new())
		var base := int(GameState.stats.get("ev_metal_bales", 0))
		for t: String in order:
			player.compartment.add(t, cap * 0.475)
		var cube := _press_now()
		assert_true(cube != null and bool(cube.info.perfect))
		if cube:
			events._on_cube_made(cube.info)
		credit.append(int(GameState.stats.get("ev_metal_bales", 0)) - base)
	assert_eq(credit[0], credit[1], "O102-F3 scoop order decided the metal-request credit: %s" % [credit])


# --- interrupted windows --------------------------------------------------------

## Fill to just below the band and take the bite that enters it.
func _enter_band() -> float:
	yard.field = HexField.new()
	yard.field.hex_size = 10.0
	var cap := player.capacity()
	player.compartment.add("metal", cap * 0.9 - SphereField.FLAT_BITE_VOL * 0.5)
	player._handle_scoop(0.016)
	assert_true(player.compartment.reserved_ratio(cap) >= 0.9 and player.compartment.reserved_ratio(cap) <= 1.0, "bite entered the band")
	assert_almost_eq(player._scoop_timer, float(Economy.cube_rules.perfect_window_s), 0.0001, "Perfect window opened")
	return player.compartment.reserved_fill()


func _player_input(toggle: bool) -> PlayerInput:
	var pin := PlayerInput.new()
	Settings.hold_to_scoop = not toggle
	pin._scoop_toggled = toggle
	player.input = pin
	return pin


func test_control_toggle_scoop_keeps_the_window_without_interruption() -> void:
	_player_input(true)
	var held := _enter_band()
	player._handle_scoop(0.016)  # one frame later
	player._handle_scoop(0.30)
	assert_almost_eq(player.compartment.reserved_fill(), held, 0.0001, "no bite inside the window")
	assert_gt(player._scoop_timer, 0.0)


func test_pause_and_cinematic_hold_freeze_the_window() -> void:
	_player_input(true)
	var held := _enter_band()
	var left := player._scoop_timer
	# Tree pause: physics never runs, so nothing calls _handle_scoop.
	player.cine_hold = true
	for i: int in 120:
		player._handle_scoop(0.016)
	player.cine_hold = false
	assert_almost_eq(player._scoop_timer, left, 0.0001, "a film keeps the remaining window")
	player._handle_scoop(0.016)
	assert_almost_eq(player.compartment.reserved_fill(), held, 0.0001)


## F1: a modal (workbench, Codex, command view, garden placer, camp,
## broadcasts) sets PlayerInput.enabled = false. scoop_held() then reads
## false and _handle_scoop zeroes the window as if Scoop were released.
## With toggle scoop (or the key still held) the first frame after the
## modal closes bites past the band, while the press is still swallowed
## for two physics frames by _fresh().
func test_f1_modal_does_not_spend_the_perfect_window_toggle() -> void:
	var pin := _player_input(true)
	var held := _enter_band()
	pin.enabled = false
	player._handle_scoop(0.016)
	pin.enabled = true
	player._handle_scoop(0.016)
	assert_almost_eq(player.compartment.reserved_fill(), held, 0.0001,
		"O102-F1 a bite landed on the first frame after a modal: %.3f -> %.3f" % [held, player.compartment.reserved_fill()])
	assert_gt(player._scoop_timer, 0.0, "O102-F1 window survives a modal")


func test_f1_modal_does_not_spend_the_perfect_window_held_key() -> void:
	var pin := _player_input(false)
	Input.action_press("scoop")
	var held := _enter_band()
	pin.enabled = false
	player._handle_scoop(0.016)
	pin.enabled = true
	player._handle_scoop(0.016)
	Input.action_release("scoop")
	assert_almost_eq(player.compartment.reserved_fill(), held, 0.0001,
		"O102-F1 held key: a bite landed on the first frame after a modal")


func test_a_deliberate_release_still_ends_the_window() -> void:
	var pin := _player_input(false)
	Input.action_press("scoop")
	var held := _enter_band()
	Input.action_release("scoop")
	player._handle_scoop(0.016)
	assert_eq(player._scoop_timer, 0.0, "letting go ends the wait")
	Input.action_press("scoop")
	player._handle_scoop(0.016)
	Input.action_release("scoop")
	assert_gt(player.compartment.reserved_fill(), held, "a new tap acts immediately (existing design)")
	assert_true(pin.enabled)


func test_save_mid_press_restores_the_load_once_with_the_same_grade_and_value() -> void:
	var cap := player.capacity()
	var c := _mixed(cap, 0.95)
	_load(c)
	var want := Economy.evaluate_cube(c, cap)
	(player.input as Taps).cube = true
	player._handle_cubing(0.0)
	player._crunched = true
	player._handle_cubing(Patch.CUBE_TIME * 0.5)  # ram down, not yet ejected
	assert_eq(yard.cubes.size(), 0)
	var saved := player.to_dict()
	var made0 := int(GameState.stats.get("cubes_made", 0))
	# Continue into a fresh Lumi. The interrupted ram is not saved.
	var again := ScoopProbe.new()
	again.world = yard
	again.input = Taps.new()
	yard.add_child(again)
	again.set_physics_process(false)
	again.restore_cargo(saved)
	assert_eq(again._cubing, 0.0, "Continue never resumes a half press")
	assert_almost_eq(again.compartment.fill, float(want.volume), 0.0001, "the whole load is back in the chest")
	player.queue_free()  # the old session is gone
	player = again
	var cube := _press_now()
	assert_not_null(cube)
	if cube:
		assert_true(bool(cube.info.perfect))
		assert_almost_eq(cube.value.to_float(), (want.value as BigNum).to_float(), 0.0001)
	assert_eq(int(GameState.stats.get("cubes_made", 0)) - made0, 1, "exactly one bale for the load")
	assert_eq(yard.cubes.size(), 1)


func test_capacity_change_between_band_and_press_regrades_the_load() -> void:
	# Documented behaviour: the grade uses the chest size at ejection.
	var cap := player.capacity()
	var c := {"metal": cap * 0.95, "plastic": cap * 0.07}  # 1.02: overfilled, not Perfect
	assert_false(bool(Economy.evaluate_cube(c, cap).perfect))
	GameState.upgrades["compartment_size"] = 2
	var bigger := player.capacity()
	_load(c)
	var cube := _press_now()
	var fill := (cap * 1.02) / bigger
	assert_eq(bool(cube.info.perfect) if cube else false, fill >= 0.9 and fill <= 1.0001,
		"regraded at %.3f of the larger chest" % fill)


# --- automation keeps a hidden Perfect multiplier -------------------------------

## F2: the Auto-baler station and robot hoppers clear info.perfect after
## evaluate_cube has already multiplied the value by perfect_mult. A full
## station press (take == bale_capacity, fill 1.0) always carries x1.5
## while saying it is not Perfect. A timed-out partial press does not.
func test_f2_station_bale_value_matches_its_grade() -> void:
	var baler := AutoBaler.new()
	add_child_autofree(baler)
	var cap := baler.bale_cap()
	var vm := float(baler.cfg().get("value_mult", 0.85))
	for fill: float in [1.0, 0.6]:
		baler.store = {"metal": cap * fill * 0.6, "plastic": cap * fill * 0.4}
		baler.store_fill = cap * fill
		baler._start_press()
		var info: Dictionary = baler._bale_info
		var raw := cap * fill * (0.6 * _price("metal") + 0.4 * _price("plastic"))
		var flagged_mult := float(Economy.cube_rules.perfect_mult) if bool(info.perfect) else 1.0
		assert_almost_eq(float(baler._press_take), cap * fill, 0.0001, "station takes the load")
		assert_almost_eq((info.value as BigNum).to_float(), raw * vm * flagged_mult, 0.001,
			"O102-F2 station fill %.2f: value %.3f but grade says x%.2f of %.3f (press_mult %.2f)" % [fill, (info.value as BigNum).to_float(), flagged_mult, raw * vm, float(info.press_mult)])
		baler.phase = "idle"
		baler._press_contents = {}
		baler._press_take = 0.0
