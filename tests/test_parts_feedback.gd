extends GutTest
## A found gear leaves Lumi at once and floats to the Parts counter. The wallet is paid before
## anything flies, so nothing here may ever change a balance.

const HERE := Vector3(0, 0, -8)

var _stats: Dictionary
var _planet: String
var _motion: bool
var _patch: Patch
var _saved: Dictionary
var _old_hud: CoinFlight
var _hud: CoinFlight
var _wallet: CurrencyCluster


func before_each() -> void:
	_stats = GameState.stats
	GameState.stats = {"parts_found": 7}
	_saved = GameState.currencies
	GameState.currencies = {}
	_planet = PlanetCfg.current
	_motion = Settings.reduced_motion
	PlanetCfg.current = "verdance"
	Settings.reduced_motion = false
	_patch = Patch.new()
	_patch.set_physics_process(false)
	add_child_autofree(_patch)
	_old_hud = CoinFlight._inst if is_instance_valid(CoinFlight._inst) else null
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	add_child_autofree(view)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.make_current()
	_hud = CoinFlight.new()
	_wallet = CurrencyCluster.new()
	_hud.cluster = _wallet
	view.add_child(_wallet)
	view.add_child(_hud)
	_hud.set_process(false)
	_wallet.set_process(false)
	_wallet._process(2.0)


func after_each() -> void:
	CoinFlight._inst = _old_hud
	GameState.stats = _stats
	GameState.currencies = _saved
	PlanetCfg.current = _planet
	Settings.reduced_motion = _motion


func _find(parts: float) -> bool:
	GameState.add_currency("parts", BigNum.from_float(parts))
	return CoinFlight.fly_parts(HERE, parts)


func _shows(parts: int) -> void:
	assert_eq(_wallet._parts_count.text, "%s  %d" % [Currencies.short_name("parts"), parts])


func test_a_find_is_paid_at_once_and_counted_when_the_gear_lands() -> void:
	_find(4.0)
	_hud._process(2.0)
	_wallet._process(CurrencyCluster.CHIP_LIFE + 1.0)
	assert_true(_find(10.0))
	assert_eq(GameState.get_currency("parts").to_float(), 14.0, "a save made now already has it")
	_shows(4)
	assert_eq(_wallet.chip_count(), 0, "no gain beside the counter before the gear arrives")
	assert_true(_wallet._parts_frame.visible)
	_wallet._process(0.016)
	assert_eq(Currencies.shown("parts"), 4.0, "the goal card does not run ahead of the corner")
	_hud._process(CoinFlight.GEAR_DUR - 0.05)
	_shows(4)
	_hud._process(0.1)
	_shows(14)
	assert_eq(_wallet._chip_map.parts.delta_label.text, "+10")
	assert_eq(_wallet._chip_map.parts.label.text, _wallet._parts_count.text)
	assert_true(_hud._gears.is_empty())
	assert_eq(GameState.get_currency("parts").to_float(), 14.0, "landing pays nothing")


func test_the_gear_is_gone_within_a_second_and_a_burst_shares_a_few() -> void:
	assert_lte(CoinFlight.GEAR_DUR, 1.0)
	_find(1.0)
	_find(2.0)
	assert_eq(_hud._gears.size(), 1, "one gear for finds in the same moment")
	for i: int in 6:
		_hud._process(CoinFlight.GEAR_SHOW_S + 0.01)
		_find(1.0)
		assert_lte(_hud._gears.size(), CoinFlight.MAX_GEARS)
	assert_almost_eq(_wallet.parts_in_flight + float(_wallet._parts_count.text.get_slice("  ", 1)), 9.0, 0.001)
	for i: int in 10:
		_hud._process(0.2)
	_shows(9)
	assert_eq(_wallet.parts_in_flight, 0.0)


func test_a_menu_mid_flight_shows_the_whole_balance() -> void:
	_find(6.0)
	_hud._process(0.3)
	_wallet.hide()
	_hud._process(0.016)
	_shows(6)
	assert_eq(_wallet.parts_in_flight, 0.0)
	assert_true(_hud._gears.is_empty())
	assert_false(_find(2.0), "a find behind a menu is just counted")
	_shows(8)


func test_leaving_mid_flight_keeps_the_find() -> void:
	_find(6.0)
	_hud.free()
	_wallet.free()
	assert_false(CoinFlight.fly_parts(HERE, 6.0))
	var fresh := CurrencyCluster.new()
	add_child_autofree(fresh)
	assert_eq(fresh._parts_count.text, "%s  6" % Currencies.short_name("parts"))


func test_a_purchase_mid_flight_never_counts_the_find_twice() -> void:
	_find(20.0)
	assert_true(GameState.spend("parts", BigNum.from_float(5.0)))
	_shows(15)
	assert_eq(_wallet._chip_map.parts.delta_label.text, "+15")
	_hud._process(2.0)
	_shows(15)
	assert_eq(_wallet._chip_map.parts.delta_label.text, "+15")


func test_no_flight_with_reduced_motion_or_out_of_view() -> void:
	Settings.reduced_motion = true
	assert_false(_find(3.0))
	_shows(3)
	Settings.reduced_motion = false
	GameState.add_currency("parts", BigNum.from_float(2.0))
	assert_false(CoinFlight.fly_parts(Vector3(0, 0, 8), 2.0), "behind the camera")
	_shows(5)
	assert_eq(_wallet._chip_map.parts.delta_label.text, "+5")
	assert_false(CoinFlight.fly_parts(HERE, 0.0))


func test_many_cube_payments_share_the_cubes_in_the_air() -> void:
	for i: int in 20:
		GameState.add_currency("cubes", BigNum.from_float(50.0))
		CoinFlight.fly(HERE, 50.0, CoinFlight.FEW_CUBES)
	assert_eq(_hud._coins.size(), CoinFlight.MAX_CUBES)
	assert_almost_eq(_wallet.in_flight, 1000.0, 0.001)
	assert_eq(_wallet._bump, 0.0, "the counter waits for the cubes before it glows")
	_hud._process(2.0)
	assert_almost_eq(_wallet.in_flight, 0.0, 0.001)
	assert_eq(_wallet._bump, 1.0)
	assert_eq(GameState.get_currency("cubes").to_float(), 1000.0)


func test_only_lumis_legendary_scoop_shows_its_own_parts_gain(still: bool = use_parameters([false, true])) -> void:
	Settings.reduced_motion = still
	_patch.global_position = Vector3(55, 0, 70)
	var next := Vfx._text_idx
	_patch._maybe_salvage_part("no_drop")
	assert_eq(GameState.stats.parts_found, 7)
	_patch._pay_scoop_part(0, 3)
	RobotParts.salvage(0, 4)  # A remote find shares the wallet.
	assert_eq(GameState.stats.parts_found, 8.0, "one scoop find, no remote reward credit")
	PlanetCfg.current = "ochre"
	_patch._pay_scoop_part(0, 4)
	assert_eq(Vfx._text_idx, next, "ordinary scoops, other worlds and remote finds stay quiet")
	PlanetCfg.current = "verdance"
	var before := GameState.get_currency("parts").to_float()
	_patch._pay_scoop_part(0, 4)
	assert_eq(GameState.get_currency("parts").to_float() - before, RobotParts.value(4))
	assert_eq(GameState.stats.parts_found, 10.0)
	assert_eq(Vfx._text_idx, (next + 1) % Vfx._texts.size())
	var label := Vfx._texts[next]
	assert_eq(label.text, RobotParts.gain_text(4))
	assert_eq(Color(label.modulate, 1.0), UITheme.rarity_color(4))
	var start := label.global_position
	var tw := label.get_meta("tween") as Tween
	tw.custom_step(0.7)
	assert_eq(label.global_position.is_equal_approx(start), still)
	tw.custom_step(1.0)


func test_regular_metal_shows_the_first_spendable_part_and_keeps_the_fraction() -> void:
	var flags := GameState.flags
	GameState.flags = {}
	var yard = autofree(preload("res://scenes/slice.gd").new())
	yard.hub = autofree(Hub.new())
	yard.hub.data = Economy.read_json("res://data/hub.json")
	_patch.world = yard
	_patch.global_position = HERE
	for i in 3:
		_patch._salvage_materials("metal", 1.0)
		assert_true(_hud._gears.is_empty())
	_patch._salvage_materials("metal", 1.0)
	assert_eq(_hud._gears.size(), 1)
	assert_eq(GameState.get_currency("parts").to_float(), 1.0)
	assert_almost_eq(float(GameState.flags.whole_carry.parts), 0.2, 0.00001)
	_hud._process(2.0)
	yard.salvage_materials("metal", 3.0)
	assert_eq(GameState.get_currency("parts").to_float(), 2.0)
	assert_almost_eq(float(GameState.flags.whole_carry.parts), 0.1, 0.00001)
	assert_true(_hud._gears.is_empty(), "a remote worker sends no gear from Lumi")
	assert_eq(GameState.stats.parts_found, 7, "fractional salvage does not count as a find")
	GameState.flags = flags
