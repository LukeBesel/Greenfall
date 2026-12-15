extends GutTest
## F014. Cleaners a driver can keep up with, by distance and Mk tier
## (systems/fable/f014/crew_bench.gd).

const Bench := preload("res://systems/fable/f014/crew_bench.gd")

var _old: Array


func before_each() -> void:
	_old = [GameState.currencies.duplicate(true), GameState.stats.duplicate(true), GameState._income_log.duplicate(true), SphereCrew.active]


func after_each() -> void:
	GameState.currencies = _old[0]
	GameState.stats = _old[1]
	GameState._income_log = _old[2]
	SphereCrew.active = _old[3]


func _bench(overrides: Dictionary) -> Dictionary:
	var r := Bench.run(self, overrides)
	var line := {}
	for key: String in r:
		line[key] = snappedf(float(r[key]), 0.01)
	print("[f014] ", JSON.stringify(line))
	return r


func _mk1(ring: int, scoopies: int, drivers: int) -> Dictionary:
	return _bench({"ring": ring, "scoopies": scoopies, "drivers": drivers})


func test_a_scoopie_presses_two_bales_a_minute_at_every_tier() -> void:
	var value := []
	for tier: int in [0, 1, 2]:
		var r := _bench({"ring": 2, "scoopies": 2, "drivers": 1, "scoopie_tier": tier, "driver_tier": tier})
		assert_between(float(r["pressed_min"]) / 2.0, 1.8, 2.2, "Mk %d: bales a minute per Scoopie" % (tier + 1))
		value.append(float(r["sold_min"]) / maxf(float(r["hauled_min"]), 0.01))
	assert_gt(value[1], 2.0 * value[0], "a Mk II bale sells for over twice a Mk I bale")
	assert_gt(value[2], 5.0 * value[0], "a Mk III bale for over five times")


func test_one_driver_keeps_up_with_three_scoopies_near_and_one_far() -> void:
	assert_lte(float(_mk1(1, 3, 1)["queue_growth_min"]), 0.5, "three cleaners two hexes out: the queue holds")
	assert_gt(float(_mk1(1, 5, 1)["queue_growth_min"]), 1.5, "five: it grows by over a bale and a half a minute")
	assert_lte(float(_mk1(8, 1, 1)["queue_growth_min"]), 0.25, "one cleaner 150 m out: the queue holds")
	assert_gt(float(_mk1(8, 3, 1)["queue_growth_min"]), 1.0, "three out there: it grows")
	var near := _mk1(1, 6, 1)
	var far := _mk1(8, 6, 1)
	assert_gt(float(near["hauled_min"]), 1.5 * float(far["hauled_min"]), "a saturated driver moves over half as much again near the scale")
	assert_lt(float(near["idle_driver"]), 0.15, "and rests under a sixth of the time")


func test_a_second_driver_is_a_trap_until_the_first_is_saturated() -> void:
	for ring: int in [1, 4]:
		var two := _mk1(ring, 2, 1)
		var two_drivers := _mk1(ring, 2, 2)
		assert_lt(float(two_drivers["sold_min"]) - float(two["sold_min"]), 1.0, "two cleaners: a second driver adds under a cube a minute")
		assert_almost_eq(float(two_drivers["cells_hour"]), float(two["cells_hour"]), 0.01, "and cleans nothing")
		var five := _mk1(ring, 5, 1)
		var five_drivers := _mk1(ring, 5, 2)
		var six := _mk1(ring, 6, 1)
		var by_driver := float(five_drivers["sold_min"]) - float(five["sold_min"])
		assert_gt(by_driver, 3.0, "five cleaners: a second driver adds over three cubes a minute")
		assert_gt(by_driver, float(six["sold_min"]) - float(five["sold_min"]) + 2.0, "and beats a sixth Scoopie, whose bales would only wait")
		assert_gt(float(six["cells_hour"]), float(five["cells_hour"]), "though the sixth Scoopie still cleans more hexes")


func test_a_better_driver_raises_the_limit_and_the_bench_replays() -> void:
	var mk1 := _mk1(1, 6, 1)
	var mk2 := _bench({"ring": 1, "scoopies": 6, "drivers": 1, "driver_tier": 1})
	assert_gt(float(mk2["hauled_min"]), 1.2 * float(mk1["hauled_min"]), "a Mk II Haul Bug moves a fifth more")
	var again := _mk1(1, 6, 1)
	for key: String in ["pressed_min", "hauled_min", "sold_min", "queue_end", "cells_hour"]:
		assert_almost_eq(float(again[key]), float(mk1[key]), 0.001, key)


const RINGS: Array[int] = [1, 2, 4, 6, 8]
const TIERS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 2)]


## The whole grid for tools/fable/f014/sweep.sh (330 runs, about 3 minutes).
func test_sweep() -> void:
	for tier: Vector2i in TIERS:
		for ring: int in RINGS:
			for scoopies: int in range(1, 7):
				for drivers: int in [1, 2, 3]:
					if tier != Vector2i(0, 0) and drivers == 3:
						continue
					_bench({"ring": ring, "scoopies": scoopies, "drivers": drivers, "scoopie_tier": tier.x, "driver_tier": tier.y})
	assert_true(true)
