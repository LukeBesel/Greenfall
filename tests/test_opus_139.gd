extends GutTest
## O139 (docs/opus/O139.md): a paid Bot Bay order still pending when the Mk VII homeward launch
## and the ending play, then postgame free play. One charge, one robot (one over the crew limit at
## most), the order clock across takeoff / ending film / credits, and a usable Bay after credits.
## Lab: tools/opus/o139/bay_lab.gd (O017's real SphereFleet + BotBay + crew, plus Yard.launching).
## The real-game side is tools/opus/o139/bay_ending_probe.gd (see the report).

const Lab := preload("res://tools/opus/o139/bay_lab.gd")
const KEYS := ["flags", "stats", "currencies", "upgrades", "orbit", "world"]

var lab: Node3D
var _saved := {}
var _was_playing := false
var _paid := []  # the price quoted and charged at start_order (prices climb with the crew size)


func before_all() -> void:
	for k: String in KEYS:
		_saved[k] = GameState.get(k)
	_was_playing = Homecoming.playing
	lab = Lab.new()
	add_child(lab)
	lab.prepare()


func after_all() -> void:
	for k: String in KEYS:
		GameState.set(k, _saved[k])
	Homecoming.playing = _was_playing
	lab.queue_free()


func after_each() -> void:
	Homecoming.playing = false
	if lab.yard:
		lab.yard.launching = false


func _wallet() -> Array:
	return [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]


## Quit and Continue for the order book: the world's state through a save dictionary.
func _reload() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.from_dict(SaveManager.migrate(d))


## A paid order with one free slot, then another hire fills that slot during assembly.
func _order_at_cap() -> Array:
	lab.reset(20.0)
	lab.hire(lab.fleet.crew_cap() - 1)
	var before := _wallet()
	_quote()
	assert_true(lab.fleet.start_order(lab.bay, "scoopie"), "paid order accepted")
	assert_eq([float(lab.order().paid.cubes), float(lab.order().paid.parts)], _paid, "the receipt is the quoted price")
	lab.hire(1)
	assert_eq(lab.cleaners(), lab.fleet.crew_cap(), "crew full while the Bay works")
	return before


## The ending: Homecoming.play sets these before the credits; the world save after the film keeps them.
func _finish_campaign() -> void:
	GameState.flags["home_last_seed"] = true
	GameState.flags["bloom_finale_seen"] = true
	GameState.flags["credits_seen"] = true


func _quote() -> void:
	_paid = [lab.fleet.build_cost("scoopie").to_float(), lab.fleet.build_parts("scoopie").to_float()]


func _charged_once(before: Array) -> void:
	var paid := _paid
	assert_almost_eq(_wallet()[0], before[0] - paid[0], 0.001, "cubes charged exactly once")
	assert_almost_eq(_wallet()[1], before[1] - paid[1], 0.001, "parts charged exactly once")


func test_order_clock_stops_for_takeoff_runs_under_the_film_and_survives_the_ending_save() -> void:
	var before := _order_at_cap()
	lab.fleet._process(10.0)
	var left := float(lab.order().left)
	assert_almost_eq(left, SphereFleet.ASSEMBLY_SECONDS - 10.0, 0.001)
	# OrbitSites._begin_launch sets world.launching through the takeoff.
	lab.yard.launching = true
	lab.fleet._process(30.0)
	assert_almost_eq(float(lab.order().left), left, 0.001, "takeoff: clock stands still")
	# OrbitSites.launch_home clears launching 0.5 s after Homecoming starts; the film runs on the
	# live planet, so the clock (like crew earnings) keeps running. Current behaviour, documented.
	lab.yard.launching = false
	Homecoming.playing = true
	lab.fleet._process(25.0)
	assert_almost_eq(float(lab.order().left), left - 25.0, 0.001, "ending film: clock runs (base behaviour)")
	_finish_campaign()
	_reload()  # Homecoming.play's SaveManager.save_game after the film, then Continue
	assert_almost_eq(float(lab.order().left), left - 25.0, 0.001, "the clock is saved with the ending flags")
	assert_false(lab.fleet.release_order(lab.bay, "scoopie"), "not ready yet")
	assert_false(lab.fleet.start_order(lab.bay, "scoopie"), "no second order at the same Bay")
	_charged_once(before)


func test_ready_at_launch_releases_one_robot_after_credits_and_mash_adds_nothing() -> void:
	var before := _order_at_cap()
	lab.fleet.advance_orders(SphereFleet.ASSEMBLY_SECONDS)
	assert_eq(float(lab.order().left), 0.0, "ready, not released, when the rocket lifts off")
	Homecoming.playing = true
	lab.fleet._process(50.0)
	_finish_campaign()
	_reload()
	Homecoming.playing = false
	var n: int = lab.cleaners()
	assert_true(lab.fleet.release_order(lab.bay, "scoopie"), "release in postgame free play")
	assert_false(lab.fleet.release_order(lab.bay, "scoopie"), "a mashed second release does nothing")
	assert_eq(lab.cleaners(), n + 1, "exactly one robot")
	assert_eq(lab.cleaners(), lab.fleet.crew_cap() + 1, "the paid robot is the one allowed over the limit")
	assert_true(lab.order().is_empty())
	_charged_once(before)
	assert_false(lab.fleet.start_order(lab.bay, "scoopie"), "crew full: no new order")
	assert_eq(lab.fleet.build_block_reason("scoopie"), tr("No room for more robots."))
	_reload()
	assert_true(lab.order().is_empty(), "a reload after release brings no order back")
	assert_eq(lab.cleaners(), lab.fleet.crew_cap() + 1)
	_charged_once(before)


## O009's F1 window: the profile says done, the world file is the one OrbitSites._begin_launch wrote
## before takeoff. That older world snapshot must still hold the order and the single charge.
func test_kill_between_profile_done_and_world_save_keeps_the_pad_snapshot_order() -> void:
	var before := _order_at_cap()
	lab.fleet.advance_orders(20.0)
	var pad_save: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	Homecoming.playing = true
	lab.fleet._process(40.0)  # the film runs the clock to ready; then the process dies
	_finish_campaign()
	GameState.from_dict(SaveManager.migrate(pad_save))  # Continue: the pad save
	assert_almost_eq(float(lab.order().left), SphereFleet.ASSEMBLY_SECONDS - 20.0, 0.001, "pad-save clock")
	assert_false(GameState.flags.get("credits_seen", false), "world from before the ending")
	_charged_once(before)
	Homecoming.playing = false
	lab.fleet.advance_orders(40.0)
	var n: int = lab.cleaners()
	assert_true(lab.fleet.release_order(lab.bay, "scoopie"))
	assert_eq(lab.cleaners(), n + 1, "one robot")
	_charged_once(before)


## Postgame free play with an empty book: the Bay sells normally below the limit.
func test_postgame_bay_still_sells_below_the_limit() -> void:
	lab.reset(20.0)
	lab.hire(lab.fleet.crew_cap() - 2)
	_finish_campaign()
	_reload()
	var before := _wallet()
	_quote()
	assert_true(lab.fleet.start_order(lab.bay, "scoopie"))
	lab.fleet.advance_orders(SphereFleet.ASSEMBLY_SECONDS)
	assert_true(lab.fleet.release_order(lab.bay, "scoopie"))
	assert_eq(lab.cleaners(), lab.fleet.crew_cap() - 1)
	_charged_once(before)
