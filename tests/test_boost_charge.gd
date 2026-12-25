extends GutTest
## The boost charge (player/boost_charge.gd): drains while boosting, refills by itself, a bigger
## cell lasts longer, and a dry charge waits for `restart` before the boost comes back.


func _run(c: BoostCharge, pushing: bool, seconds: float, cell: float) -> float:
	var on: float = 0.0
	var t: float = 0.0
	while t < seconds:
		if c.tick(1.0 / 60.0, pushing, cell):
			on += 1.0 / 60.0
		t += 1.0 / 60.0
	return on


func test_a_full_charge_lasts_its_seconds_and_then_stops() -> void:
	var c := BoostCharge.new()
	assert_almost_eq(_run(c, true, 5.3, 5.0), 5.0, 0.05, "5 s of boost from a 5 s cell")
	assert_true(c.dry)
	assert_almost_eq(c.charge, 0.0, 0.001)


func test_a_bigger_cell_lasts_longer() -> void:
	var small := BoostCharge.new()
	var big := BoostCharge.new()
	assert_almost_eq(_run(big, true, 20.3, 20.0), 20.0, 0.05)
	assert_almost_eq(_run(small, true, 5.3, 5.0), 5.0, 0.05)


func test_it_refills_by_itself_and_the_gauge_goes_away() -> void:
	var c := BoostCharge.new()
	assert_false(c.needs_gauge(), "full and unused: no bar")
	_run(c, true, 6.0, 5.0)
	assert_true(c.needs_gauge())
	var cfg: Dictionary = BoostCharge.cfg()
	var full_s: float = float(cfg["refill_delay_s"]) + float(cfg["refill_s"]) + 5.0 * float(cfg["refill_per_second"])
	_run(c, false, full_s + 0.2, 5.0)
	assert_almost_eq(c.charge, 1.0, 0.001, "full again after the documented time")
	_run(c, false, float(cfg["gauge_linger_s"]) + 0.2, 5.0)
	assert_false(c.needs_gauge())


func test_a_dry_charge_waits_for_restart_so_a_held_key_does_not_stutter() -> void:
	var c := BoostCharge.new()
	_run(c, true, 6.0, 5.0)
	# Key still held: the boost is refused, the charge rests and refills, and the boost returns
	# only at `restart`.
	var first_on: float = -1.0
	var t: float = 0.0
	while t < 10.0 and first_on < 0.0:
		if c.tick(1.0 / 60.0, true, 5.0):
			first_on = c.charge
		t += 1.0 / 60.0
	assert_gt(first_on, float(BoostCharge.cfg()["restart"]) - 0.02, "back only once `restart` is there")


## E at a run put him in a machine's seat in the middle of the boost, and its rush stayed on as long as he sat there.
func test_the_rush_ends_when_lumi_is_switched_off() -> void:
	for way: String in ["seat", "left"]:
		var p := Patch.new()
		p.sphere_motor = SphereMotor.new()
		add_child(p)
		p.set_physics_process(false)
		p._boost_sound(true, 1.0)
		var rush: AudioStreamPlayer = Audio._loop_players["boost_loop"]
		assert_true(rush.playing, "he boosts")
		if way == "seat":
			p.process_mode = Node.PROCESS_MODE_DISABLED  # planet/planets/anvil/machine_seat.gd, systems/late/late_ride.gd
			assert_false(rush.playing, "he sits")
			p.process_mode = Node.PROCESS_MODE_INHERIT
			p._boost_sound(false, 0.016)
			assert_false(rush.playing, "and nothing of it is left when he gets up")
		p.free()
		assert_false(rush.playing, "the world is left (%s)" % way)
		Audio.loop("boost_loop", 0.0)


func test_the_upgrade_adds_seconds() -> void:
	var def: Dictionary = Economy.upgrade_defs.get("boost_cell", {})
	assert_eq(str(def.get("stat", "")), "boost_seconds")
	var base: float = float(Economy.read_json("res://data/patch.json")["stats"]["boost_seconds"])
	assert_gt(base, 0.0)
	assert_gt(float(def.get("amount", 0.0)) * int(def.get("max_level", 0)), base, "maxed, it more than doubles")
