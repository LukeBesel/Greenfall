extends GutTest
## Real camera and HUD, with a fresh world and a single visible handoff point.

const HERE := Vector3(0, 0, -8)

class CleanYard extends Node3D:
	var objectives: Objectives
	var fleet: SphereFleet


var _view: SubViewport
var _hud: CoinFlight
var _old_hud: CoinFlight
var _flags: Dictionary
var _stats: Dictionary
var _currency: Dictionary
var _upgrades: Dictionary
var _income: Array[Vector2]
var _sales: Array[Vector2]
var _planet: String
var _locale: String
var _motion: bool
var _mode: int
var _radius: float


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_currency = GameState.currencies
	_upgrades = GameState.upgrades
	_income = GameState._income_log
	_sales = GameState._crew_sales
	_planet = PlanetCfg.current
	_locale = TranslationServer.get_locale()
	_motion = Settings.reduced_motion
	_mode = Settings.hud_mode
	_radius = JunkCube.planet_radius
	_old_hud = CoinFlight._inst if is_instance_valid(CoinFlight._inst) else null
	GameState.flags = {}
	GameState.stats = {"junk_dumps": 1.0}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState.upgrades = {}
	GameState._income_log = []
	GameState._crew_sales = []
	PlanetCfg.current = "tidewell"
	TranslationServer.set_locale("en")
	Settings.reduced_motion = false
	JunkCube.planet_radius = 0.0
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	add_child_autofree(_view)
	var cam := Camera3D.new()
	_view.add_child(cam)
	cam.make_current()
	_hud = CoinFlight.new()
	_hud.cluster = CurrencyCluster.new()
	_view.add_child(_hud.cluster)
	_view.add_child(_hud)


func after_each() -> void:
	CoinFlight._inst = _old_hud
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _currency
	GameState.upgrades = _upgrades
	GameState._income_log = _income
	GameState._crew_sales = _sales
	PlanetCfg.current = _planet
	TranslationServer.set_locale(_locale)
	Settings.reduced_motion = _motion
	Settings.hud_mode = _mode
	JunkCube.planet_radius = _radius


func test_last_fraction_completes_a_single_salt_without_a_premature_receipt() -> void:
	var at := _view.get_camera_3d().project_position(Vector2(1260, 700), 6.0)
	GameState.add_currency("cubes", BigNum.from_float(0.99999))
	assert_false(CoinFlight.receipt(at, 0.99999))
	GameState.add_currency("cubes", BigNum.from_float(0.00001))
	assert_true(CoinFlight.receipt(at, 0.00001))
	assert_eq(_hud._receipt.text, "+1 salt")


func test_large_payment_does_not_count_the_last_salt_twice() -> void:
	var at := _view.get_camera_3d().project_position(Vector2(1260, 700), 6.0)
	GameState.add_currency("cubes", BigNum.from_float(10.0))
	GameState.add_currency("cubes", BigNum.from_float(64000000.0))
	assert_true(CoinFlight.receipt(at, 64000000.0))
	assert_eq(_hud._receipt_paid, 64000000.0, "the ten already in the wallet are a whole ten")
	assert_true(GameState.spend("cubes", BigNum.from_float(64000000.0)))
	assert_eq(GameState.get_currency("cubes").to_float(), 10.0)


func test_verdance_sale_lights_the_balance_only_as_the_cubes_land() -> void:
	PlanetCfg.current = "verdance"
	var cluster := _hud.cluster
	var paid := BigNum.from_float(20.0)
	GameState.add_currency("cubes", paid)
	EventBus.cube_cashed.emit(paid, HERE)
	assert_true(CoinFlight.receipt(HERE, 20.0))
	var receipt_color := _hud._receipt.get_theme_color("font_color")
	assert_gt(receipt_color.b, receipt_color.r)
	cluster._process(0.1)
	assert_eq(cluster._count.text, "0")
	assert_eq(cluster._count.get_theme_color("font_color"), UITheme.CREAM)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 20.0, 0.001)

	_hud._process(CoinFlight.DUR + 0.001)
	cluster._process(0.02)
	assert_almost_eq(cluster.in_flight, 15.0, 0.001)
	assert_gt(cluster._shown, 0.0)
	assert_lte(cluster._shown, 5.0)
	var impact := cluster._count.get_theme_color("font_color")
	assert_gt(impact.b, impact.r)
	_hud._process(0.3)
	cluster._process(0.2)
	assert_eq(cluster._count.text, "20")
	assert_eq(Currencies.have("cubes"), cluster._count.text)
	assert_true(_hud._coins.is_empty())
	cluster._process(0.5)
	assert_eq(cluster._count.get_theme_color("font_color"), UITheme.CREAM)


func test_first_clean_shows_the_same_whole_cube_gain_at_the_hex_and_on_the_card() -> void:
	PlanetCfg.current = "verdance"
	var yard: CleanYard = autofree(CleanYard.new())
	yard.objectives = autofree(Objectives.new())
	yard.objectives.chain = [{"id": "hex"}]
	yard.objectives.revealed = true
	var grid := SphereGrid.new()
	grid.generate(2)
	grid.radius_m = SphereGrid.radius_for(2, 10.0)
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = yard
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.cells = SphereCells.new(grid.cell_count())
	orbit.globe.field = SphereField.new(grid, SphereTerrain.new(grid, 17), orbit.globe.cells, 17)
	orbit.globe.field.hex_total[1] = 2.0  # 20.5 cubes on Verdance
	GameState.add_currency("cubes", BigNum.from_float(0.75))
	var saved_orbit := GameState.orbit
	GameState.orbit = {}
	var report := {"bonus": 0.0}
	var label := Vfx._texts[Vfx._text_idx]
	watch_signals(EventBus)
	orbit.on_hex_clean(1, false, report, true)
	GameState.orbit = saved_orbit
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 21.25, 0.001)
	assert_almost_eq(float(report.bonus), 20.5, 0.001)
	var bonus: BigNum = get_signal_parameters(EventBus, "hex_cleaned")[2]
	assert_almost_eq(bonus.to_float(), 20.5, 0.001)
	assert_eq(yard.objectives.clear_receipt.to_float(), 21.0)
	assert_eq(label.text, "+21")
	assert_eq(Color(label.modulate, 1.0), CurrencyCluster.gain_color())


func test_near_and_distant_workers_leave_personal_salvage_to_lumi() -> void:
	PlanetCfg.current = "verdance"
	var yard: CleanYard = autofree(CleanYard.new())
	var grid := SphereGrid.new()
	grid.generate(2)
	grid.radius_m = SphereGrid.radius_for(2, 10.0)
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = yard
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.cells = SphereCells.new(grid.cell_count())
	orbit.globe.field = SphereField.new(grid, SphereTerrain.new(grid, 17), orbit.globe.cells, 17)
	var saved_orbit := GameState.orbit
	GameState.orbit = {}
	GameState.flags["locker_owned"] = true
	var report := {"bonus": 0.0}
	orbit.on_hex_clean(1, false)
	orbit.on_hex_clean(2, true, report)
	assert_gt(float(report.bonus), 0.0)
	assert_eq(int(report.parts), 0)
	assert_false(GameState.orbit.has("salvage_acc"))
	assert_false(GameState.flags.has("paint_search"))
	orbit.on_hex_clean(3, false, {}, true)
	assert_true(GameState.orbit.has("salvage_acc"))
	assert_eq(int(GameState.flags.get("paint_search", 0)), 1)
	GameState.orbit = saved_orbit


func test_recycler_shows_the_same_gold_parts_gain_as_the_wallet() -> void:
	PlanetCfg.current = "verdance"
	_hud.cluster._process(2.0)
	var recycler := Recycler.new()
	recycler.position = HERE
	_view.add_child(recycler)
	var cube := JunkCube.create(BigNum.from_float(8.0), {"fill": 1.0, "volume": 12.0})
	_view.add_child(cube)
	var label := Vfx._texts[Vfx._text_idx]
	recycler._start(cube)
	recycler._finish()
	var delta_label: Label = _hud.cluster._chip_map.parts.delta_label
	assert_eq(label.text, delta_label.text + " parts")
	assert_eq(Color(label.modulate, 1.0), delta_label.get_theme_color("font_color"))
	assert_gt(label.modulate.r, label.modulate.b)


func test_parts_gear_turns_on_a_find_and_reduced_motion_keeps_the_gain_still() -> void:
	var cluster := _hud.cluster
	cluster._process(2.0)
	GameState.add_currency("parts", BigNum.from_float(3.0))
	cluster._process(0.1)
	var chip: Dictionary = cluster._chip_map.parts
	var icon: CurrencyIcon = chip.icon
	assert_eq(icon.currency, "parts")
	assert_ne(icon.rotation, 0.0)
	var gain: Color = chip.delta_label.get_theme_color("font_color")
	assert_gt(gain.r, gain.b)
	Settings.reduced_motion = true
	GameState.add_currency("parts", BigNum.from_float(2.0))
	cluster._process(0.1)
	assert_eq(icon.rotation, 0.0)
	assert_eq(cluster.chip_count(), 1)
	assert_eq(chip.delta_label.text, "+5")


func test_parts_gained_after_a_purchase_start_a_new_gold_total() -> void:
	PlanetCfg.current = "verdance"
	var cluster := _hud.cluster
	GameState.add_currency("parts", BigNum.from_float(40.0))
	GameState.add_currency("cubes", BigNum.from_float(300.0))
	cluster._process(2.0)
	assert_true(GameState.spend_all({"cubes": 300, "parts": 15}))
	var chip: Dictionary = cluster._chip_map.parts
	assert_eq(chip.delta_label.text, "-15")
	GameState.add_currency("parts", BigNum.from_float(0.75))
	assert_eq(chip.delta_label.text, "-15", "no whole Part yet")
	GameState.add_currency("parts", BigNum.from_float(0.25))
	assert_eq(chip.label.text, "PARTS  26")
	assert_eq(chip.delta_label.text, "+1")
	assert_eq(chip.delta_label.get_theme_color("font_color"), CurrencyCluster.gain_color("parts"))
	GameState.add_currency("cubes", BigNum.from_float(20.0))
	assert_true(CoinFlight.receipt(HERE, 20.0))
	assert_eq(_hud._receipt.text, "+20 cubes")
	GameState.add_currency("parts", BigNum.from_float(1.0))
	assert_eq(cluster.chip_count(), 1)
	assert_eq(chip.label.text, "PARTS  27")
	assert_eq(chip.delta_label.text, "+2")


func test_parts_purchase_and_immediate_credit_keep_the_net_gain() -> void:
	GameState.add_currency("parts", BigNum.from_float(35.0))
	_hud.cluster._process(2.0)
	assert_true(GameState.spend("parts", BigNum.from_float(35.0)))
	var chip: Dictionary = _hud.cluster._chip_map.parts
	GameState.add_currency("parts", BigNum.from_float(40.0))
	assert_eq(chip.delta_label.text, "+5", "the Bot Bay kit includes the purchase price")
	assert_true(GameState.spend("parts", BigNum.from_float(5.0)))
	assert_eq(chip.delta_label.text, "")
	assert_true(GameState.spend("parts", BigNum.from_float(10.0)))
	GameState.refund_currency("parts", BigNum.from_float(10.0))
	assert_eq(chip.delta_label.text, "", "a full refund leaves no gain")


func test_parts_glass_hugs_the_gain_and_fades_with_the_gear() -> void:
	var cluster := _hud.cluster
	cluster.set_process(false)
	cluster.size.x = 400.0
	cluster._process(2.0)
	GameState.add_currency("parts", BigNum.from_float(6.0))
	var chip: Dictionary = cluster._chip_map.parts
	var frame: PanelContainer = chip.node
	var gear: CurrencyIcon = chip.icon
	cluster._process(0.4)
	await get_tree().process_frame
	assert_eq(frame.modulate.a, 1.0)
	assert_lt(frame.size.x, cluster.size.x)
	assert_almost_eq(gear.get_global_rect().get_center().x, cluster.icon_center().x, 0.5)
	assert_true(frame.get_global_rect().encloses(chip.delta_label.get_global_rect()))
	cluster._process(CurrencyCluster.CHIP_LIFE)
	assert_true(frame.is_queued_for_deletion())
	assert_eq(cluster.chip_count(), 0)


func test_upgrade_wait_uses_the_same_automatic_sales_as_the_wallet() -> void:
	PlanetCfg.current = "verdance"
	var card := UpgradeCard.new("compartment_size")
	_view.add_child(card)
	GameState.add_currency("cubes", BigNum.from_float(150.0))
	GameState.currencies.cubes = BigNum.zero()
	card.refresh()
	var cost := Economy.upgrade_cost("compartment_size").to_float()
	var need := "need " + Currencies.missing_text("cubes", cost)
	assert_eq(card._eta.text, need, "a one-time kit does not earn the next upgrade")
	GameState.add_crew_sale(BigNum.from_float(10.0))
	card.refresh()
	var remaining := "need " + Currencies.missing_text("cubes", cost)
	assert_eq(card._eta.text, remaining + " · ~" + card._fmt_time(cost - 10.0))


func test_small_income_rate_and_parts_chip_never_display_fractional_currency() -> void:
	var cluster := _hud.cluster
	GameState.add_currency("cubes", BigNum.from_float(3.0))
	cluster._process(2.0)
	assert_eq(cluster._rate.text, "", "no automatic income label before hiring")
	GameState.stats.robots_built = 1
	GameState.add_currency("cubes", BigNum.from_float(150.0))
	cluster._process(0.1)
	assert_eq(cluster._rate.text, "", "the Bay starter kit is not recurring income")
	GameState.add_crew_sale(BigNum.from_float(3.0))
	cluster._process(0.1)
	assert_eq(cluster._rate.text, "<1/s")
	GameState.add_currency("parts", BigNum.from_float(0.99999))
	assert_false(cluster._chip_map.has("parts"))
	GameState.add_currency("parts", BigNum.from_float(0.00001))
	assert_eq(cluster._chip_map.parts.delta_label.text, "+1")
	assert_true(GameState.spend("parts", BigNum.from_float(1.0)))
	assert_eq(cluster._chip_map.parts.delta_label.text, "", "a cancelled delta never says minus zero")


func test_first_crew_bale_pays_notes_without_faking_a_sale() -> void:
	PlanetCfg.current = "verdance"
	var cluster := _hud.cluster
	var lab := Research.new()
	_view.add_child(lab)
	lab.set_process(false)
	GameState.stats.robots_built = 1
	GameState.inc_stat("robot_bales")
	lab._process(0.6)
	cluster._process(0.1)
	assert_eq(cluster._rate.text, "Bale bonus  +10")
	assert_eq(GameState.get_currency("cubes").to_float(), 10.0)
	assert_true(Once.done(CurrencyCluster.FIRST_BALE_BONUS))
	assert_false(Once.done(CoinFlight.FIRST_HAUL))
	assert_eq(GameState.crew_sale_rate(), 0.0)
	cluster._process(3.0)
	GameState.inc_stat("robot_bales")
	lab._process(0.6)
	cluster._process(0.1)
	assert_eq(cluster._rate.text, "", "subsequent notes stay quiet")
	assert_eq(GameState.get_currency("cubes").to_float(), 20.0)
	var crew := _watched_crew()
	crew.cash(30.0 / Hub.trade_mult(), 4)
	_hud._process(0.01)
	assert_eq(cluster._rate.text, "Haulers  +30")
	GameState.add_currency("cubes", BigNum.from_float(2000.0))
	cluster._process(3.1)
	assert_eq(cluster._rate.text, "+3/s", "only the actual sale contributes")
	assert_eq(GameState.income_rate(), 205.0, "general quotes keep the existing formula")


func test_reduced_motion_keeps_one_still_cube_on_the_verdance_sale_receipt() -> void:
	PlanetCfg.current = "verdance"
	Settings.reduced_motion = true
	_view.size = Vector2i(853, 480)  # 720p with 150% UI scale
	var at := _view.get_camera_3d().project_position(Vector2(8, 470), 6.0)
	GameState.add_currency("cubes", BigNum.from_float(12.0))
	assert_true(FeelFx.crew_sale(at, 12.0))
	assert_true(_hud._coins.is_empty())
	assert_eq(_hud.cluster.in_flight, 0.0)
	var receipt := _hud._receipt
	var icon := _hud._receipt_icon
	assert_eq(receipt.text, "Haulers  +12 cubes")
	assert_true(icon.is_visible_in_tree())
	assert_eq(Currencies.icon(icon.currency), "cube")
	assert_eq(icon.color, Currencies.local_color("verdance"))
	var bounds := icon.get_global_rect()
	assert_true(bounds.has_area())
	assert_true(receipt.get_global_rect().encloses(bounds), "%s should include %s" % [receipt.get_global_rect(), bounds])
	assert_gte(bounds.position.x, _view.size.x * 0.27 - 0.5)
	assert_lt(icon.get_rect().end.x, receipt.get_theme_stylebox("normal").content_margin_left)
	_hud._process(CoinFlight.RECEIPT_S - 0.15)
	assert_eq(icon.get_global_rect(), bounds)
	assert_lt(receipt.modulate.a, 1.0)
	_hud._process(0.2)
	assert_false(icon.is_visible_in_tree())


func test_quick_sales_share_one_whole_local_total_in_clear_space() -> void:
	var low := _view.get_camera_3d().project_position(Vector2(1260, 700), 6.0)
	for payment: float in [4.75, 3.5]:
		GameState.add_currency("cubes", BigNum.from_float(payment))
		assert_true(CoinFlight.receipt(low, payment))
	assert_eq(_hud.get_child_count(), 1)
	assert_eq(_hud._receipt.text, "+8 salt")
	assert_eq(_hud._receipt.get_child_count(), 1)
	assert_eq(Currencies.icon(_hud._receipt_icon.currency), Currencies.local_icon("tidewell"))
	assert_eq(_hud._receipt.get_theme_color("font_color"), Currencies.local_color("tidewell").lerp(Color.WHITE, 0.45))
	var bounds := _hud._receipt.get_rect()
	assert_lte(bounds.end.y, 720.0 * 0.64)
	assert_lte(bounds.end.x, 1280.0 * 0.69)
	assert_false(CoinFlight.receipt(HERE, 2.0, true), "the crew never hides a manual sale")
	assert_false(Once.done(CoinFlight.FIRST_HAUL))
	_hud._process(2.0)
	assert_false(_hud._receipt.visible)


func test_loose_load_pays_once_and_flies_from_the_chest_to_the_actual_chute() -> void:
	var lumi := Patch.new()
	lumi.position = HERE
	lumi.set_physics_process(false)
	_view.add_child(lumi)
	lumi.compartment.add("metal", 7.0)
	var mouth := HERE + Vector3(1.0, 1.8, 0.0)
	var before := lumi.get_child_count()
	var paid := Pace.try_dump(lumi, HERE, 2.0, null, mouth)
	assert_gt(paid, 0.0)
	assert_eq(_hud._receipt_at, mouth)
	assert_eq(lumi.get_child_count(), before + 3)
	assert_true(lumi.compartment.is_empty())
	assert_eq(Pace.try_dump(lumi, HERE, 2.0, null, mouth), 0.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), paid, 0.001)
	assert_almost_eq(_hud.cluster.in_flight, paid, 0.001)
	Settings.reduced_motion = true
	_hud._process(0.01)
	assert_almost_eq(_hud.cluster.in_flight, 0.0, 0.001)
	assert_true(_hud._coins.is_empty())
	lumi.compartment.add("metal", 7.0)
	Pace.try_dump(lumi, HERE, 2.0, null, mouth)
	assert_eq(lumi.get_child_count(), before + 3, "no new toss in reduced motion")
	assert_true(_hud._coins.is_empty())


func test_direct_sales_do_not_award_player_xp_or_spend_the_intro_offscreen() -> void:
	var crew := SphereCrew.new()
	_view.add_child(crew)
	crew.set_process(false)
	crew.focus = Node3D.new()
	crew.add_child(crew.focus)
	crew.focus.position = HERE
	var bot := Node3D.new()
	crew.add_child(bot)
	watch_signals(EventBus)
	watch_signals(crew)
	var load_value := 10.0 / Hub.trade_mult()
	crew.cash(load_value, 4)
	bot.position = -HERE
	crew.cash(load_value, 4, bot)
	bot.position = HERE
	_hud.hide()
	crew.cash(load_value, 4, bot)
	assert_false(Once.done(CoinFlight.FIRST_HAUL))
	assert_true(_hud._coins.is_empty(), "no flight from a distant, offscreen or hidden handoff")
	_hud.show()
	crew.cash(load_value, 4, bot)
	assert_eq(_hud._receipt.text, "Haulers  +10 salt")
	assert_true(Once.done(CoinFlight.FIRST_HAUL))
	assert_eq(_hud._coins.size(), CoinFlight.FEW_CUBES)
	assert_almost_eq(_hud.cluster.in_flight, 10.0, 0.001)
	crew.cash(load_value, 4, bot)
	assert_almost_eq(_hud.cluster.in_flight, 10.0, 0.001, "the next load pays silently")
	assert_eq(_hud._receipt.text, "Haulers  +10 salt", "a second crew arrival is quiet")
	_hud._process(5.0)
	assert_almost_eq(_hud.cluster.in_flight, 0.0, 0.001)
	assert_true(_hud._coins.is_empty())
	crew._t += 5.0
	crew.cash(load_value, 4, bot)
	assert_eq(_hud._receipt.text, "+10 salt")
	assert_almost_eq(_hud.cluster.in_flight, 10.0, 0.001, "the next visible delivery flies again")
	assert_signal_not_emitted(EventBus, "cube_cashed")
	assert_signal_emit_count(crew, "bale_cashed", 6)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 60.0, 0.001)
	assert_almost_eq(float(crew.hub_log[4]["cubes"]), 60.0, 0.001)


func _watched_crew(yard: CleanYard = null) -> SphereCrew:
	var crew := SphereCrew.new()
	_view.add_child(crew)
	crew.set_process(false)
	crew.hub_cell = 4
	crew.surface = SphereSurface.new()
	crew.focus = Node3D.new()
	crew.add_child(crew.focus)
	crew.focus.position = HERE
	var fleet := autofree(SphereFleet.new()) as SphereFleet
	fleet.crew = crew
	if yard:
		yard.fleet = fleet
	GameState.stats.robots_built = 3
	_hud.watch_crew(fleet)
	return crew


func test_first_delivery_behind_lumi_briefly_replaces_the_rate_with_the_whole_local_gain() -> void:
	Settings.hud_mode = Settings.HudMode.MINIMAL
	Settings.reduced_motion = true
	var crew := _watched_crew()
	var bot := Node3D.new()
	crew.add_child(bot)
	bot.position = -HERE
	var c := _hud.cluster
	c._process(5.0)
	assert_eq(c._rate.modulate.a, 0.0)
	watch_signals(EventBus)
	crew.cash(0.86 / Hub.trade_mult(), 4, bot)
	_hud._process(0.01)
	assert_false(Once.done(CoinFlight.FIRST_HAUL), "no +0 receipt")
	crew.cash(19.31 / Hub.trade_mult(), 4, bot)
	_hud._process(0.01)
	c._process(0.1)
	assert_eq(c._rate.text, "Haulers  +20")
	assert_true(c._rate.is_visible_in_tree())
	assert_eq(c._rate.modulate.a, 1.0)
	assert_false(_hud._receipt.visible)
	assert_true(Once.done(CoinFlight.FIRST_HAUL))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 20.17, 0.001)
	assert_signal_not_emitted(EventBus, "cube_cashed")
	c._process(3.1)
	assert_string_contains(c._rate.text, "/s")
	crew.cash(5.0 / Hub.trade_mult(), 4, bot)
	_hud._process(0.01)
	assert_string_contains(c._rate.text, "/s")
	bot.position = HERE
	crew.cash(5.0 / Hub.trade_mult(), 4, bot)
	assert_eq(_hud._receipt.text, "+5 salt", "later visible deliveries keep their usual receipt")
	assert_true(_hud._coins.is_empty(), "reduced motion keeps only the receipt")
	assert_eq(c.in_flight, 0.0)


func test_turning_away_before_the_first_haul_is_drawn_moves_the_receipt_to_the_wallet() -> void:
	PlanetCfg.current = "verdance"
	var crew := _watched_crew()
	var bot := Node3D.new()
	crew.add_child(bot)
	bot.position = HERE
	crew.cash(12.0 / Hub.trade_mult(), 4, bot)
	assert_true(_hud._receipt.visible, "the scale was in view at payment")
	_view.get_camera_3d().rotate_y(PI)
	_hud._process(0.01)
	_hud.cluster._process(0.01)
	assert_false(_hud._receipt.visible)
	assert_eq(_hud.cluster._rate.text, "Haulers  +12")
	assert_true(_hud.cluster._rate.is_visible_in_tree())
	assert_true(Once.done(CoinFlight.FIRST_HAUL))
	_hud._process(1.0)
	_hud.cluster._process(1.0)
	assert_eq(_hud.cluster._count.text, "12", "the same delivery reaches the wallet once")


func test_a_quick_turn_moves_the_first_sale_only_while_it_is_hard_to_read(early: bool = use_parameters([true, false])) -> void:
	var crew := _watched_crew()
	var bot := Node3D.new()
	crew.add_child(bot)
	bot.position = HERE
	crew.cash(12.0 / Hub.trade_mult(), 4, bot)
	_hud._process(0.15 if early else 1.15)
	assert_true(_hud._receipt.visible)
	_view.get_camera_3d().rotate_y(PI)
	_hud._process(0.01)
	_hud.cluster._process(0.01)
	assert_false(_hud._receipt.visible)
	if early:
		assert_eq(_hud.cluster._rate.text, "Haulers  +12")
	else:
		assert_string_contains(_hud.cluster._rate.text, "/s", "a legible sale stays at the scale")
	assert_true(Once.done(CoinFlight.FIRST_HAUL))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 12.0, 0.001)


func test_local_hauler_waits_for_lumis_sale(crew_first: bool = use_parameters([true, false])) -> void:
	var crew := _watched_crew()
	var bot := Node3D.new()
	crew.add_child(bot)
	bot.position = HERE
	if crew_first:
		crew.cash(12.0 / Hub.trade_mult(), 4, bot)
	GameState.add_currency("cubes", BigNum.from_float(9.0))
	CoinFlight.receipt(HERE, 9.0)
	CoinFlight.fly(HERE, 9.0)
	if not crew_first:
		crew.cash(12.0 / Hub.trade_mult(), 4, bot)
	_hud._process(0.3)
	assert_eq(_hud._receipt.text, "+9 salt")
	assert_false(Once.done(CoinFlight.FIRST_HAUL))
	for i: int in 15:
		_hud._process(0.1)
		_hud.cluster._process(0.1)
	assert_false(_hud._receipt.visible)
	assert_eq(_hud.cluster._rate.text, "Haulers  +12")
	assert_true(Once.done(CoinFlight.FIRST_HAUL))
	assert_almost_eq(_hud.cluster.in_flight, 0.0, 0.001)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 21.0, 0.001)


func test_delayed_crew_label_stays_in_its_yard_and_expires(reason: String = use_parameters(["hidden", "save", "busy", "yard"])) -> void:
	var crew := _watched_crew()
	GameState.add_currency("cubes", BigNum.from_float(9.0))
	CoinFlight.receipt(HERE, 9.0)
	crew.cash(12.0 / Hub.trade_mult(), 4)
	_hud._process(0.1)
	match reason:
		"yard":
			crew.hub_cell = 11
		"hidden":
			_hud.cluster.hide()
		"save":
			GameState.flags = {}
		"busy":
			for i: int in 4:
				_hud._process(1.0)
				CoinFlight.receipt(HERE, 9.0)
	_hud._process(0.1)
	_hud.cluster.show()
	_hud._process(2.0)
	_hud._process(0.01)
	assert_false(Once.done(CoinFlight.FIRST_HAUL))
	crew.cash(3.0 / Hub.trade_mult(), crew.hub_cell)
	_hud._process(0.01)
	assert_eq(_hud.cluster._rate.text, "Haulers  +3")


func test_belt_delivery_behind_lumis_receipt_shows_only_the_real_crew_gain() -> void:
	_watched_crew()
	GameState.add_currency("cubes", BigNum.from_float(9.0))
	CoinFlight.receipt(HERE, 9.0)
	var depot := Depot.new()
	depot.bare = true
	depot.position = HERE
	_view.add_child(depot)
	var cube := JunkCube.create(BigNum.from_float(12.0 / depot.sell_factor()), {})
	cube.set_meta("crew_delivery", true)
	_view.add_child(cube)
	depot._swallow(cube)
	_hud._process(0.1)
	assert_eq(_hud._receipt.text, "+9 salt")
	assert_false(Once.done(CoinFlight.FIRST_HAUL))
	_hud._process(1.5)
	_hud._process(0.01)
	assert_eq(_hud.cluster._rate.text, "Haulers  +12")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 21.0, 0.001)
	assert_eq(GameState.stats.cubes_cashed, 1.0)


func test_hiding_the_wallet_before_the_first_haul_defers_the_introduction() -> void:
	var crew := _watched_crew()
	var bot := Node3D.new()
	crew.add_child(bot)
	bot.position = HERE
	crew.cash(12.0 / Hub.trade_mult(), 4, bot)
	_hud.cluster.hide()
	_hud._process(0.01)
	assert_false(Once.done(CoinFlight.FIRST_HAUL))
	assert_false(_hud._receipt.visible)
	_hud.cluster.show()
	crew._t += 5.0
	crew.cash(3.0 / Hub.trade_mult(), 4, bot)
	_hud._process(0.01)
	assert_eq(_hud._receipt.text, "Haulers  +3 salt")
	assert_true(Once.done(CoinFlight.FIRST_HAUL))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 15.0, 0.001)


func test_the_scale_still_introduces_a_visible_hauler_instead_of_the_counter() -> void:
	var crew := _watched_crew()
	var bot := Node3D.new()
	crew.add_child(bot)
	bot.position = HERE
	crew.cash(10.0 / Hub.trade_mult(), 4, bot)
	_hud._process(0.01)
	_hud.cluster._process(0.01)
	assert_eq(_hud._receipt.text, "Haulers  +10 salt")
	assert_string_contains(_hud.cluster._rate.text, "/s")


func test_other_yards_menus_and_lumis_own_sale_leave_the_crew_intro_available() -> void:
	var crew := _watched_crew()
	var raw := 5.0 / Hub.trade_mult()
	crew.cash(raw, 11)
	_hud._process(0.01)
	assert_false(Once.done(CoinFlight.FIRST_HAUL))
	_hud.cluster.hide()
	crew.cash(raw, 4)
	_hud.cluster.show()
	_hud._process(0.01)
	assert_false(Once.done(CoinFlight.FIRST_HAUL))
	crew.cash(raw, 4)
	_hud.hide()
	_hud._process(0.01)
	_hud.show()
	assert_false(Once.done(CoinFlight.FIRST_HAUL))
	crew.cash(raw, 4)
	GameState.add_currency("cubes", BigNum.from_float(9.0))
	assert_true(CoinFlight.receipt(HERE, 9.0))
	_hud._process(0.01)
	assert_false(Once.done(CoinFlight.FIRST_HAUL))
	assert_eq(_hud._receipt.text, "+9 salt")
	_hud._process(2.0)
	crew.cash(raw, 4)
	_hud._process(0.01)
	assert_eq(_hud.cluster._rate.text, "Haulers  +5", "no deferred earnings from another screen")


func test_a_localized_first_haul_fits_the_counter_at_720p_with_large_ui() -> void:
	Settings.hud_mode = Settings.HudMode.FULL
	TranslationServer.set_locale("pt_BR")
	_view.size = Vector2i(853, 480)
	var c := _hud.cluster
	c.theme = HudReadable.theme()
	var crew := _watched_crew()
	GameState.add_currency("cubes", BigNum.from_float(9320.0))
	crew.cash(674.0 / Hub.trade_mult(), 4)
	crew.cash(4.0 / Hub.trade_mult(), 4)
	_hud._process(0.01)
	c._process(1.0)
	await get_tree().process_frame
	assert_eq(c._rate.text, tr("Haulers") + "  +678")
	assert_eq(c._rate.get_theme_color("font_color"), CurrencyCluster.gain_color())
	assert_gte(c._rate.get_theme_font_size("font_size"), HudReadable.PX_BODY)
	assert_lt(c.get_combined_minimum_size().x + HudReadable.SAFE, _view.size.x * 0.5)


func test_first_conveyor_sale_behind_lumi_introduces_haulers_at_the_wallet_once(turn: bool = use_parameters([false, true])) -> void:
	var crew := _watched_crew()
	var depot := Depot.new()
	depot.bare = true
	depot.position = HERE if turn else -HERE
	_view.add_child(depot)
	var cube := JunkCube.create(BigNum.from_float(12.0 / depot.sell_factor()), {})
	cube.set_meta("crew_delivery", true)
	_view.add_child(cube)
	watch_signals(crew)
	depot._swallow(cube)
	if turn:
		assert_true(_hud._receipt.visible)
		_view.get_camera_3d().rotate_y(PI)
	_hud._process(0.01)
	assert_false(_hud._receipt.visible)
	assert_eq(_hud.cluster._rate.text, "Haulers  +12")
	assert_true(Once.done(CoinFlight.FIRST_HAUL))
	assert_signal_not_emitted(crew, "hub_bale_cashed")
	assert_almost_eq(GameState.crew_sale_rate(), 1.2, 0.0001)
	assert_eq(GameState.stats.cubes_cashed, 1.0)


func test_conveyor_receipt_starts_at_the_scale_and_keeps_one_bale_credit() -> void:
	var depot := Depot.new()
	depot.bare = true
	depot.position = HERE
	_view.add_child(depot)
	var cube := JunkCube.create(BigNum.from_float(12.0 / depot.sell_factor()), {})
	cube.set_meta("crew_delivery", true)
	_view.add_child(cube)
	watch_signals(EventBus)
	assert_false(_hud._receipt.visible)
	depot._swallow(cube)
	assert_eq(_hud._receipt.text, "Haulers  +12 salt")
	assert_almost_eq(GameState.crew_sale_rate(), 1.2, 0.0001, "conveyor counts a delivered bale once")
	assert_signal_emit_count(EventBus, "cube_cashed", 1)
	assert_eq(GameState.stats["cubes_cashed"], 1.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 12.0, 0.001)
	assert_almost_eq(_hud.cluster.in_flight, 12.0, 0.001)


func test_belt_sale_joins_the_paying_yards_return_report_once_after_continue() -> void:
	PlanetCfg.current = "verdance"
	var yard: CleanYard = autofree(CleanYard.new())
	var crew := _watched_crew(yard)
	crew.grid = SphereGrid.for_freq(4, 10.0)
	var home := crew.grid.cell_at(HERE.normalized())
	var away := crew.grid.cell_at(-HERE.normalized())
	crew.hub_cell = home
	crew.hubs = PackedInt32Array([home, away])
	crew.focus.position = -HERE
	var depot := Depot.new()
	depot.bare = true
	depot.world = yard
	depot.position = HERE
	depot.value_bonus = 0.25
	_view.add_child(depot)
	var belt := JunkCube.create(BigNum.from_float(8.0 / depot.sell_factor()), {})
	_view.add_child(belt)
	belt.set_meta("crew_delivery", true)
	# The rest of the load sold directly. Only the belt bale is still in transit.
	crew.cash(5.0 / Hub.trade_mult(), home)
	var saved: Dictionary = JSON.parse_string(JSON.stringify({"crew": crew.to_dict(), "belt": belt.to_dict()}))
	belt.queue_free()
	crew.from_dict(saved.crew)
	assert_almost_eq(crew.cashed, 5.0, 0.001)
	var restored := JunkCube.from_dict(saved.belt)
	_view.add_child(restored)
	watch_signals(crew)
	watch_signals(EventBus)
	depot._swallow(restored)
	depot._swallow(restored)
	assert_signal_emit_count(EventBus, "cube_cashed", 1)
	assert_signal_not_emitted(crew, "hub_bale_cashed")
	assert_signal_not_emitted(crew, "bale_cashed")
	assert_almost_eq(GameState.crew_sale_rate(), 1.3, 0.001)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 13.0, 0.001)
	var manual := JunkCube.create(BigNum.from_float(4.0 / depot.sell_factor()), {})
	_view.add_child(manual)
	depot._swallow(manual)
	crew.from_dict(crew.to_dict())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 17.0, 0.001)
	assert_almost_eq(crew.cashed, 13.0, 0.001)
	var orbit: OrbitCrews = autofree(OrbitCrews.new())
	orbit.crew = crew
	assert_eq(orbit.take_return_report(away), "")
	assert_eq(orbit.take_return_report(home), "+13 cubes")
	assert_eq(orbit.take_return_report(home), "")


func test_save_during_the_intake_includes_every_bale_once() -> void:
	var depot := Depot.new()
	depot.bare = true
	depot.position = HERE
	_view.add_child(depot)
	watch_signals(EventBus)
	var saved_stamp := GameState.saved_unix
	# Several sales can overlap. The next arrival can be accepted well
	# before the previous 540 ms animation finishes.
	var snapshots: Array[Dictionary] = []
	for i in 3:
		var cube := JunkCube.create(BigNum.from_float(16.0 / depot.sell_factor()),{})
		_view.add_child(cube)
		cube.position = HERE + Vector3.ONE
		depot._swallow(cube)
		assert_true(cube.claimed and cube.carried and not cube.is_queued_for_deletion())
		var snapshot: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
		snapshots.append(snapshot)
		var saved := BigNum.from_serialized(snapshot["currencies"]["cubes"])
		assert_almost_eq(saved.to_float(),16.0*(i+1),0.001)
		assert_eq(float(snapshot["stats"]["cubes_cashed"]),float(i+1))
		depot._swallow(cube)  # repeated physics scan of the same object
		assert_eq(depot.cashed,i+1)
	GameState.saved_unix = saved_stamp
	await get_tree().create_timer(0.64).timeout
	assert_eq(depot.cashed,3)
	assert_signal_emit_count(EventBus,"cube_cashed",3)
	assert_almost_eq(GameState.get_currency("cubes").to_float(),48.0,0.001)
	assert_almost_eq(BigNum.from_serialized(snapshots.front()["currencies"]["cubes"]).to_float(),16.0,0.001)


func test_reduced_motion_is_a_single_sale_without_a_flying_cube() -> void:
	var depot := Depot.new()
	depot.bare = true
	depot.position = HERE
	_view.add_child(depot)
	var cube := JunkCube.create(BigNum.from_float(5.0 / depot.sell_factor()),{})
	_view.add_child(cube)
	Settings.reduced_motion = true
	depot._swallow(cube)
	assert_true(cube.is_queued_for_deletion())
	assert_eq(depot.cashed,1)
	assert_eq(GameState.stats["outpost_bales"],1.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(),5.0,0.001)


func test_an_occupied_shuttle_crossing_the_yard_keeps_its_cargo_until_touchdown() -> void:
	# Anvil, Kiln Street to Bucket Bend. The ship crosses the scale on
	# departure. Ground automation continues while Lumi rides through it.
	var cam := SphereCam.new()
	var hop := HubHop.new()
	var lumi := Patch.new()
	var depot := Depot.new()
	var cubes := Node3D.new()
	cubes.name = "Cubes"
	_view.add_child(cubes)
	_view.add_child(cam)
	_view.add_child(hop)
	_view.add_child(lumi)
	_view.add_child(depot)
	lumi.world = _view
	lumi.enable_sphere(cam.surface, cam)
	lumi.set_physics_process(false)
	depot.patch = lumi
	var grid := SphereGrid.new()
	grid.radius_m = cam.surface.radius
	JunkCube.planet_radius = grid.radius_m
	var terrain := SphereTerrain.new(grid)
	var sm: SiteManager = autofree(SiteManager.new())
	var up := Vector3(1, -2, 1).normalized()
	sm.sites.append({"transform": Transform3D(SphereGrid.frame(up), up * grid.radius_m)})
	var pad := sm.pad_xf(0)
	depot.global_transform = pad.translated_local(Vector3(6.0, 0.75, 11.4))
	lumi.place_on_sphere(pad * HubHop.STEP_OFF, -pad.basis.z)
	var cargo := JunkCube.create(BigNum.from_float(7.0), {})
	cubes.add_child(cargo)
	cargo.global_position = lumi.global_position
	lumi.pick_up(cargo)
	var load := lumi.capacity()  # a full chest, so the bin trip counts
	lumi.compartment.add("metal", load)
	hop.park(pad)
	hop.flying = true
	hop._board(pad, lumi, cam)
	assert_false(lumi.can_process())
	for altitude: float in [40.0, 0.6]:
		lumi.global_position = depot.to_global(Vector3.UP * altitude)
		hop.ship.global_position = lumi.global_position
		depot._physics_process(1.0)
		lumi.global_position = depot.bin_world() + up * altitude
		depot._physics_process(1.0)
	assert_eq(depot.cashed, 0)
	assert_eq(lumi.carried.size(), 1)
	assert_eq(lumi.compartment.fill, load)
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	var delivery := JunkCube.create(BigNum.from_float(5.0), {})
	cubes.add_child(delivery)
	delivery.global_position = depot.to_global(Vector3.UP * 0.4)
	depot._physics_process(1.0)
	assert_true(delivery.claimed)
	assert_eq(depot.cashed, 1, "the scale still takes a delivered bale")
	hop.cancel_departure(sm, lumi, cam, terrain, 0)
	assert_true(lumi.can_process())
	# One ordinary physics tick at the edge of the raised pad is sufficient.
	lumi.global_position = depot.to_global(Vector3(1.6, 0.75, 0.0))
	depot._physics_process(1.0 / 60.0)
	assert_true(lumi.carried.is_empty())
	assert_eq(depot.cashed, 2)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 12.0 * depot.sell_factor(), 0.0001)
	lumi.global_position = depot.bin_world()
	depot._physics_process(1.0)
	assert_true(lumi.compartment.is_empty())
	assert_eq(GameState.stats["junk_dumps"], 2.0)


func test_intakes_on_a_globe_ignore_the_opposite_side_of_the_planet() -> void:
	JunkCube.planet_radius = 1840.0
	var depot := Depot.new()
	var belt := Conveyor.new()
	var recycler := Recycler.new()
	depot.bare = true
	var up := Vector3(3, -1, 1).normalized()
	for intake: Node3D in [depot, belt, recycler]:
		_view.add_child(intake)
		intake.global_transform = Transform3D(SphereGrid.frame(up), up * JunkCube.planet_radius)
		var pad := Vector3.ZERO
		if intake == belt:
			pad = belt.hopper_pos()
		elif intake == recycler:
			pad = Recycler.PAD_LOCAL
		assert_true(intake.pad_contains(intake.to_global(pad + Vector3.UP * 0.8)))
		assert_false(intake.pad_contains(intake.to_global(pad + Vector3.UP * 40.0)))
		assert_false(intake.pad_contains(intake.to_global(pad - Vector3.UP * JunkCube.planet_radius * 2.0)))


func test_the_crew_receipt_survives_a_save_while_the_belt_owns_the_bale() -> void:
	var depot := Depot.new()
	depot.bare = true
	depot.position = HERE
	_view.add_child(depot)
	var original := JunkCube.create(BigNum.from_float(8.0 / depot.sell_factor()),{"perfect":true})
	_view.add_child(original)
	original.set_meta("crew_delivery",true)
	original.claimed = true
	original.set_carried(true)
	var record: Dictionary = JSON.parse_string(JSON.stringify(original.to_dict()))
	original.queue_free()
	var bale := JunkCube.from_dict(record)
	_view.add_child(bale)
	assert_true(bale.has_meta("crew_delivery"))
	assert_true(bale.info.perfect)
	assert_false(bale.claimed)
	assert_false(bale.carried)
	depot._swallow(bale)
	assert_true(Once.done(CoinFlight.FIRST_HAUL))
	assert_almost_eq(GameState.get_currency("cubes").to_float(),8.0,0.001)
	record.erase("crew_delivery")
	var legacy := JunkCube.from_dict(record)
	_view.add_child(legacy)
	assert_false(legacy.has_meta("crew_delivery"))


func _automatic_scoopie() -> BotFabricator:
	var line := BotFabricator.new()
	add_child_autofree(line)
	line.set_process(false)
	line.planet_id = "verdance"
	line.only_types = ["scoopie"]
	line.cap = 2
	line.count_fn = func() -> int: return 0
	line.spawn_fn = func(_model: String, _tier: int) -> bool: return true
	BotFabricator.state(line.planet_id).built = true
	line.set_protected_funds(true)
	return line


func test_builder_refund_replaces_the_debit_in_one_wallet_row() -> void:
	PlanetCfg.current = "verdance"
	var line := _automatic_scoopie()
	var wallet := _hud.cluster
	GameState.add_currency("cubes", BigNum.from_float(20000))
	GameState.add_currency("parts", BigNum.from_float(500))
	line.tick(1.0)
	var chip: Dictionary = wallet._chip_map.parts
	var debit: Control = chip.order
	line.set_paused(true)
	wallet.hide()
	line.count_fn = func() -> int: return 2
	line.tick(0.01)
	wallet._process(5.0)
	wallet.show()
	assert_false(debit.visible)
	var row: HBoxContainer = chip.order
	assert_true(row.is_visible_in_tree())
	assert_eq(row.get_child(0).text, "Refund")
	assert_eq(row.get_child(1).currency, "cubes")
	assert_eq(row.get_child(2).text, "+150")
	assert_eq(row.get_child(3).currency, "parts")
	assert_eq(row.get_child(4).text, "+30")
	assert_string_contains(row.accessibility_name, "Scoopie")
	assert_string_contains(row.accessibility_name, "refunded")
	assert_eq(wallet.chip_count(), 1)
	wallet._process(1.6)
	GameState.add_currency("parts", BigNum.from_float(2))
	assert_false(row.visible)
	assert_eq(chip.delta_label.text, "+2", "a refund is separate from new earnings")


func test_automatic_payment_during_a_delivery_never_dips_below_the_reserve() -> void:
	PlanetCfg.current = "verdance"
	var wallet := _hud.cluster
	var crew := _watched_crew()
	var bot := Node3D.new()
	crew.add_child(bot)
	bot.position = HERE
	var line := _automatic_scoopie()
	var cost := BotFabricator.robot_cost("scoopie", line.planet_id)
	var keep := line.reserve()
	GameState.add_currency("cubes", BigNum.from_float(keep.cubes + 50.0))
	GameState.add_currency("parts", BigNum.from_float(keep.parts + cost.parts))
	wallet._process(1.0)
	var load_value: float = cost.cubes - 50.0
	crew.cash(load_value / Hub.trade_mult(), 4, bot)
	assert_almost_eq(wallet.in_flight, load_value, 0.001)
	line.tick(1.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), keep.cubes, 0.001)
	for i: int in 36:
		wallet._process(1.0 / 30.0)
		assert_gte(wallet._shown, float(keep.cubes), "the price only comes out once")
		_hud._process(1.0 / 30.0)
	assert_almost_eq(wallet.in_flight, 0.0, 0.001)
	assert_eq(wallet._shown, float(keep.cubes))


func test_automatic_order_explains_both_debits_in_one_wallet_row() -> void:
	PlanetCfg.current = "verdance"
	var wallet := _hud.cluster
	wallet.set_process(false)
	var line := _automatic_scoopie()
	var cost := BotFabricator.robot_cost("scoopie", line.planet_id)
	var keep := line.reserve()
	GameState.add_currency("cubes", BigNum.from_float(keep.cubes + cost.cubes - 1))
	GameState.add_currency("parts", BigNum.from_float(keep.parts + cost.parts))
	line.tick(1.0)
	assert_eq(wallet.chip_count(), 0, "waiting for savings is silent")
	GameState.add_currency("cubes", BigNum.from_float(1))
	wallet.hide()
	line.tick(1.0)
	wallet._process(5.0)
	wallet.show()
	assert_eq(wallet.chip_count(), 1, "the paid order survives reading the Bot Bay")
	var chip: Dictionary = wallet._chip_map.parts
	var row: HBoxContainer = chip.order
	assert_false(chip.icon.is_visible_in_tree())
	assert_eq(row.get_child(0).text, "Scoopie")
	assert_eq(row.get_child(1).currency, "cubes")
	assert_eq(row.get_child(2).text, "−150")
	assert_eq(row.get_child(3).currency, "parts")
	assert_eq(row.get_child(4).text, "−30")
	assert_string_contains(row.accessibility_name, Currencies.cost_text(cost, 1.0, true))
	assert_lte(row.get_combined_minimum_size().x, 240.0)
	GameState.add_currency("parts", BigNum.from_float(1))
	wallet._process(0.3)
	GameState.add_currency("parts", BigNum.from_float(2))
	assert_true(row.is_visible_in_tree(), "an immediate cleanup payment cannot hide the receipt")
	assert_false(chip.icon.is_visible_in_tree())
	line.set_paused(true)
	line.set_paused(false)
	line.tick(1.0)
	assert_eq(chip.order, row, "resuming a paid order does not announce another charge")
	wallet._process(1.3)
	assert_false(row.visible)
	assert_true(chip.icon.is_visible_in_tree())
	assert_eq(chip.delta_label.text, "+3", "both finds are independent of the builder receipt")
	assert_eq(chip.label.text, "PARTS  303")
	assert_eq(wallet.chip_count(), 1)
	wallet._process(CurrencyCluster.CHIP_LIFE)
	assert_eq(wallet.chip_count(), 0)


func test_lumi_keeps_the_receipt_in_either_sale_order_without_losing_the_crew_intro() -> void:
	var crew := _watched_crew()
	var bot := Node3D.new()
	crew.add_child(bot)
	bot.position = HERE
	var load_value := 10.0 / Hub.trade_mult()
	for crew_first: bool in [false, true]:
		if crew_first:
			crew.cash(load_value, 4, bot)
			assert_eq(_hud._receipt.text, "Haulers  +10 salt")
			assert_true(Once.done(CoinFlight.FIRST_HAUL))
		GameState.add_currency("cubes", BigNum.from_float(9))
		assert_true(CoinFlight.receipt(HERE, 9.0))
		CoinFlight.fly(HERE, 9.0)
		if not crew_first:
			crew.cash(load_value, 4, bot)
		_hud._process(0.01)
		assert_eq(_hud._receipt.text, "+9 salt")
		assert_false(Once.done(CoinFlight.FIRST_HAUL))
		_hud._process(2.0)
		crew._t += 5.0
	_hud.cluster._process(1.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 38.0, 0.001)
	assert_almost_eq(_hud.cluster.in_flight, 0.0, 0.001)
	assert_almost_eq(_hud.cluster._shown, 38.0, 0.001)
	crew.cash(load_value, 4, bot)
	_hud._process(0.01)
	assert_eq(_hud._receipt.text, "Haulers  +10 salt")
	GameState.add_currency("cubes", BigNum.from_float(3))
	assert_true(CoinFlight.receipt(HERE, 3.0))
	assert_true(Once.done(CoinFlight.FIRST_HAUL), "a line already shown stays introduced")


func test_a_world_change_keeps_crew_introductions_separate() -> void:
	var crew := _watched_crew()
	crew.cash(8.0 / Hub.trade_mult(), 4)
	GameState.flags = {}
	_hud._process(0.01)
	assert_false(Once.done(CoinFlight.FIRST_HAUL), "the previous world's pending payout stays there")
	GameState.add_currency("cubes", BigNum.from_float(6))
	assert_true(CoinFlight.receipt(HERE, 6.0, true))
	assert_true(Once.done(CoinFlight.FIRST_HAUL))
	GameState.flags = GameState.flags.duplicate(true)
	GameState.add_currency("cubes", BigNum.from_float(3))
	assert_true(CoinFlight.receipt(HERE, 3.0))
	assert_true(Once.done(CoinFlight.FIRST_HAUL), "replacing the old receipt cannot clear a loaded flag")


func test_parts_balance_survives_pickups_and_spending() -> void:
	var wallet := _hud.cluster
	wallet._process(2.0)
	assert_true(wallet._parts_frame.visible)
	GameState.add_currency("parts", BigNum.from_float(85))
	assert_false(wallet._parts_frame.visible, "the pickup includes the live balance")
	assert_eq(wallet._chip_map.parts.label.text, wallet._parts_count.text)
	wallet._process(CurrencyCluster.CHIP_LIFE + 1.0)
	assert_true(wallet._parts_frame.visible)
	assert_eq(wallet._parts_count.text, Currencies.short_name("parts") + "  85")
	assert_true(GameState.spend("parts", BigNum.from_float(85)))
	wallet._process(CurrencyCluster.CHIP_LIFE + 1.0)
	assert_true(wallet._parts_frame.visible)
	assert_eq(wallet._parts_count.text, Currencies.short_name("parts") + "  0")


func test_wallet_responds_to_direct_gains_and_settles_without_replaying_spending() -> void:
	var wallet := _hud.cluster
	wallet._warm = 0.0
	wallet._on_currency("cubes", BigNum.from_float(12.0))
	assert_eq(wallet._bump, 1.0)
	wallet._on_currency("parts", BigNum.from_float(5.0))
	wallet._process(0.05)
	var gear: CurrencyIcon = wallet._chip_map.parts.icon
	assert_gt(gear.gain, 0.0)
	Settings.reduced_motion = true
	wallet._process(0.5)
	assert_eq(gear.gain, 0.0)
	assert_eq(gear.rotation, 0.0)
	wallet._on_currency("cubes", BigNum.from_float(4.0))
	assert_eq(wallet._bump, 0.0)
