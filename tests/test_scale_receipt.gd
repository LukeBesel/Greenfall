extends GutTest
## Follow a single known load into a live local wallet. The yard changes
## between pressing and selling. No frame or save slot is needed.

const MIX := {"metal": 8.8, "plastic": 2.0}  # 10.8 volume, 10 material value
const PLANETS := ["verdance", "ochre", "tidewell", "rime", "anvil"]
const MONEY := ["cubes", "glass", "salt", "ice", "ingots"]
const BASE := [1.0, 1.3, 0.3, 0.33, 0.396]  # own_bale with the fixed world modifiers
const HERE := Vector3(0, 0, -8)


class Yard extends Node3D:
	var hub := Hub.new()
	var field: Node
	var fleet: SphereFleet


class ScaleOnly extends Depot:
	func _build() -> void:
		pass  # Skip the meshes. Keep the real bin tier, hub, intake and payment.


var _old: Array
var _view: SubViewport
var _hud: CoinFlight
var _yard: Yard
var _scale: Depot
var _lumi: Patch


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, GameState.world, GameState.orbit, GameState.upgrades,
		GameState.currencies, GameState._income_log, GameState._crew_sales, CradleMode.profile,
		PlanetCfg.current, HubPlan.active_planet, HubPlan._mods, HubPlan._mods_for, Hub._far_frame,
		Hub._far_n, Settings.reduced_motion, Settings.number_format, TranslationServer.get_locale(),
		CoinFlight._inst if is_instance_valid(CoinFlight._inst) else null, JunkCube.planet_radius,
		Currencies._hud_shown, Currencies._hud_parts_held, Currencies._hud_frame, BenchLists.amount]
	GameState.flags = {}
	GameState.stats = {"junk_dumps": 1.0}
	GameState.world = {}
	GameState.orbit = {}
	GameState.upgrades = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero(), "seeds": BigNum.zero()}
	GameState._income_log = []
	GameState._crew_sales = []
	CradleMode.profile = CradleMode.default_profile()
	HubPlan._mods_for = "?"
	HubPlan._mods = {}
	Settings.reduced_motion = true
	Settings.number_format = BigNum.Format.SHORT
	TranslationServer.set_locale("en")
	JunkCube.planet_radius = 0.0
	Currencies._hud_frame = -10
	BenchLists.amount = 1


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	GameState.world = _old[2]
	GameState.orbit = _old[3]
	GameState.upgrades = _old[4]
	GameState.currencies = _old[5]
	GameState._income_log = _old[6]
	GameState._crew_sales = _old[7]
	CradleMode.profile = _old[8]
	PlanetCfg.current = _old[9]
	HubPlan.active_planet = _old[10]
	HubPlan._mods = _old[11]
	HubPlan._mods_for = _old[12]
	Hub._far_frame = _old[13]
	Hub._far_n = _old[14]
	Settings.reduced_motion = _old[15]
	Settings.number_format = _old[16]
	TranslationServer.set_locale(_old[17])
	CoinFlight._inst = _old[18]
	JunkCube.planet_radius = _old[19]
	Currencies._hud_shown = _old[20]
	Currencies._hud_parts_held = _old[21]
	Currencies._hud_frame = _old[22]
	BenchLists.amount = _old[23]


func _land(k: int) -> void:
	# Seed the same-frame count read by Hub.trade_mult without replacing the test runner's scene.
	Hub._far_frame = Engine.get_process_frames()
	Hub._far_n = 0
	if k > 0:
		Homeward.make_planet_world(k, 1)
		CradleMode.profile["current"] = 1
	PlanetCfg.current = PLANETS[k]
	HubPlan.active_planet = PlanetCfg.current
	assert_eq(Homeward.current_planet(), k)
	assert_eq(Currencies.local_money(), MONEY[k])
	assert_almost_eq(Hub.own_bale(), 0.3 if k >= 2 else 1.0, 0.000001)
	assert_almost_eq(Economy.stat("cube_value_mult"), float(BASE[k]), 0.000001)
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	add_child_autofree(_view)
	var camera := Camera3D.new()
	_view.add_child(camera)
	camera.make_current()
	_hud = CoinFlight.new()
	_hud.cluster = CurrencyCluster.new()
	_view.add_child(_hud.cluster)
	_view.add_child(_hud)
	_yard = Yard.new()
	_view.add_child(_yard)
	_yard.hub.visuals = false
	_yard.add_child(_yard.hub)
	_scale = ScaleOnly.new()
	_scale.position = HERE
	_scale.world = _yard
	_yard.add_child(_scale)
	_lumi = autofree(Patch.new()) as Patch


func _open_trade(k: int) -> float:
	_yard.hub.level = 2
	GameState.world["trash_bin"] = {"level": 2}
	HubPlan.state(9 if k == 0 else 1)["woken"] = true
	Hub._far_frame = Engine.get_process_frames()
	Hub._far_n = 1
	assert_eq(HubPlan.woken_count(PlanetCfg.current), 1)
	assert_string_contains(HubPlan.trade_line(), "x2 " if k == 3 else "x3.5 ")
	var trade := (2.0 if k == 3 else 3.5) / 3.2
	assert_almost_eq(Hub.trade_mult(), trade, 0.000001)
	assert_almost_eq(RemoteProgress.away_trade_mult(PlanetCfg.current, [1, 1]), trade, 0.000001)
	assert_almost_eq(_scale.sell_factor(), 1.18 * trade, 0.000001)
	return trade


func _dump(contents: Dictionary) -> float:
	for kind: String in contents:
		_lumi.compartment.add(kind, float(contents[kind]))
	return Pace.dump_compartment(_lumi, HERE)


func _sell(info: Dictionary, belt: bool = false) -> void:
	var bale := JunkCube.create(info["value"], info)
	if belt:
		bale.set_meta("crew_delivery", true)
	_yard.add_child(bale)
	bale.position = HERE
	var count := _scale.cashed
	_scale._swallow(bale)
	_scale._swallow(bale)
	assert_eq(_scale.cashed, count + 1)


func _check(total: float, previous: float = 0.0) -> void:
	assert_almost_eq(GameState.get_currency("cubes").to_float(), total, 0.000001)
	var gain := floorf(total) - floorf(previous)
	assert_eq(_hud._receipt.visible, gain > 0.0)
	if gain > 0.0:
		assert_eq(_hud._receipt_paid, gain)
		assert_true(_hud._receipt.text.ends_with(Currencies.local_amount(gain, "", true)))
	_hud.cluster._process(1.0)
	assert_eq(_hud.cluster._count.text, str(floori(total)) if total < 1000.0 else Currencies.have_text(total))
	_hud._process(2.0)


func test_one_load_at_the_start_and_after_a_wake(k: int = use_parameters([0, 1, 2, 3, 4])) -> void:
	_land(k)
	var base := float(BASE[k])
	assert_true(Pace.dump_allowed())
	var loose := 13.0 * base / 3.2
	assert_almost_eq(_dump(MIX), loose, 0.000001)
	_check(loose)
	GameState.upgrades[Pace.UP_BALER] = 1
	assert_false(Pace.dump_allowed())
	var pressed := Economy.evaluate_cube(MIX, _lumi.capacity())
	assert_true(pressed.perfect)
	assert_false(pressed.pure)
	assert_string_contains(_lumi.press_grade(pressed), "×1.5")
	assert_almost_eq(pressed.value.to_float(), 15.0 * base, 0.000001)
	var ordinary := Economy.evaluate_cube(MIX, 17.0)
	assert_false(ordinary.perfect)
	assert_almost_eq(ordinary.value.to_float() * _scale.sell_factor(), loose, 0.000001)
	GameState.currencies["cubes"] = BigNum.zero()
	_sell(pressed)
	_check(15.0 * base / 3.2)
	# A waiting bale keeps its pressure. The receiving scale and today's trade apply at intake.
	var waiting := Economy.evaluate_cube(MIX, _lumi.capacity())
	var trade := _open_trade(k)
	var quote := BenchLists._upgrade_item("compactor_pressure", "lumi")
	assert_almost_eq(float(quote.price.cubes), 10.0, 0.000001)
	assert_eq(quote.table[1][1], ["1x", "1.30x", "0.30x", "0.33x", "0.40x"][k])
	assert_eq(quote.table[2][1], ["1.12x", "1.46x", "0.34x", "0.37x", "0.44x"][k])
	assert_almost_eq(Economy.stat_with_upgrade_level("compactor_pressure", 1), base * 1.12, 0.000001)
	GameState.upgrades["compactor_pressure"] = 1
	GameState.currencies["cubes"] = BigNum.zero()
	_sell(waiting)
	var late := 15.0 * base * 1.18 * trade
	_check(late)
	_sell(Economy.evaluate_cube(MIX, _lumi.capacity()))
	_check(late + late * 1.12, late)
	GameState.upgrades = {}
	GameState.currencies["cubes"] = BigNum.zero()
	assert_almost_eq(_dump(MIX), 13.0 * base * trade, 0.000001)
	_check(13.0 * base * trade)


func test_only_the_first_guided_loose_dump_makes_up_the_chest_price(k: int = use_parameters([0, 1, 2, 3, 4])) -> void:
	_land(k)
	GameState.stats = {}
	GameState.flags["tutorial_step"] = 2
	var small := {"paper": 1.0}
	var ordinary := 0.5 * 1.3 * float(BASE[k]) / 3.2
	var first := 35.0 if k == 0 else ordinary
	assert_almost_eq(_dump(small), first, 0.000001)
	_check(first)
	assert_almost_eq(_dump(small), ordinary, 0.000001)
	_check(first + ordinary, first)
	assert_eq(GameState.can_afford("cubes", Economy.upgrade_cost("compartment_size")), k == 0)


func test_a_weak_first_bale_carries_its_fraction_into_the_first_whole_salt() -> void:
	_land(2)
	GameState.stats = {}
	GameState.upgrades[Pace.UP_BALER] = 1
	var small := Economy.evaluate_cube({"paper": 1.0}, _lumi.capacity())
	assert_string_contains(_lumi.press_grade(small), "×2")
	for i: int in 11:
		_sell(small)
		_check((i + 1) * 0.09375, i * 0.09375)
	assert_eq(_hud._receipt.text, "+1 salt")
	assert_eq(_scale.cashed, 11)


func test_crew_station_and_conveyor_use_one_trade_factor(k: int = use_parameters([0, 1, 2, 3, 4])) -> void:
	_land(k)
	var trade := _open_trade(k)
	GameState.upgrades = {"baler": 1, "compactor_pressure": 4}
	var press := autofree(AutoBaler.new()) as AutoBaler
	press.store = MIX.duplicate()
	press.store_fill = 10.8
	press._start_press()
	assert_almost_eq(press._bale_info.value.to_float(), 8.5, 0.000001)
	_sell(press._bale_info)
	var station := 8.5 * 1.18 * trade
	_check(station)
	var crew := autofree(SphereCrew.new()) as SphereCrew
	crew.visuals = false
	var raw := CrewRate.units_value([{"type": "scoopie", "tier": 0}], 10.8)
	assert_almost_eq(raw, 4.86, 0.000001)
	crew.cash(raw, 0)
	var direct := 4.86 * trade
	assert_almost_eq(crew.cashed, direct, 0.000001)
	assert_false(_hud._receipt.visible)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), station + direct, 0.000001)
	_sell({"value": BigNum.from_float(raw)}, true)
	_check(station + direct + direct * 1.18, station + direct)
	assert_true(_hud._receipt_crew)
	crew.cash(0.0, 0, null, raw * _scale.sell_factor())
	assert_almost_eq(crew.cashed, direct + direct * 1.18, 0.000001)


func test_two_more_units_buy_the_exact_level_five_pressure_quote() -> void:
	_land(2)
	GameState.upgrades = {"baler": 1, "compactor_pressure": 4}
	GameState.currencies["cubes"] = BigNum.from_float(1108.0)
	_sell(Economy.evaluate_cube(MIX, _lumi.capacity()))
	_check(1110.08125, 1108.0)
	assert_eq(_hud.cluster._count.text, "1.11K")
	assert_eq(_hud._receipt.text, "+2 salt")
	var item := BenchLists._upgrade_item("compactor_pressure", "lumi")
	assert_eq(item.state, "short")
	assert_almost_eq(float(item.price.cubes), 1112.0, 0.000001)
	assert_eq(Currencies.missing("cubes", float(item.price.cubes)), 2.0)
	assert_string_contains(ListDetail.tag_tip(item), Currencies.exact_text(1112.0))
	assert_eq(Economy.buy_upgrade("compactor_pressure"), 0)
	_sell(Economy.evaluate_cube(MIX, _lumi.capacity()))
	_check(1112.1625, 1110.08125)
	assert_eq(Economy.buy_upgrade("compactor_pressure"), 1)
	assert_eq(GameState.level_of("compactor_pressure"), 5)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 0.1625, 0.000001)
