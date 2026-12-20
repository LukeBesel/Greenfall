extends GutTest
## O173 · Upgrade combinations that make manual salvage economically irrelevant.
## Production prices and formulas for the non-Lumi Parts sources on base 6762a034:
## - Parts Finder (robots/sphere/sphere_crew.gd _work, role "find"): one find per 15 s / work_rate,
##   2 x (1 + min(5, far bases woken)) Parts per find, one Finder per planet.
## - Recycler (automation/recycler.gd recycle): every bale on the feeder at auto-route 1, yield
##   multiplied by Stations.yield_mult() = Economy.stat("recycler_yield").
## The real-game per-bale figures and Lumi's own rates are in docs/opus/O173.md.


func _finder_rate_level(lv: int) -> float:
	var levels: Dictionary = GameState.upgrades.duplicate()
	for uid: String in Economy.upgrade_defs:
		if str(Economy.upgrade_defs[uid].get("stat", "")) == "finder.work_rate":
			levels[uid] = lv
	return Economy.robot_stat("finder", "work_rate", 0, 0.0, levels)


func test_a_finder_ceiling() -> void:
	var r0 := _finder_rate_level(0)
	var r5 := _finder_rate_level(5)
	gut.p("[o173] finder work_rate L0 %.2f L5 %.2f" % [r0, r5])
	assert_almost_eq(r0, 1.0, 0.001)
	assert_gt(r5, r0)
	# Ceiling with zero travel: finds/min x Parts per find at 5 far bases.
	for far: int in [0, 1, 3, 5]:
		var per_find := 2.0 * (1 + mini(5, far))
		gut.p("[o173] finder ceiling far=%d: L0 %.1f Parts/min, L5 %.1f Parts/min (no travel)" % [far, 60.0 / (15.0 / r0) * per_find, 60.0 / (15.0 / r5) * per_find])
	assert_almost_eq(60.0 / (15.0 / r5) * 12.0, 48.0 * r5, 0.01)


func test_b_recycler_yield_ceiling_and_price() -> void:
	var y0 := Economy.stat("recycler_yield", {})
	var y12 := Economy.stat("recycler_yield", {"recycler_yield": 12})
	var price := 0.0
	for lv: int in 12:
		price += Economy.upgrade_cost("recycler_yield", lv).to_float()
	gut.p("[o173] recycler_yield L0 %.2f L12 %.2f, 12 levels cost %.0f cubes; station %s" % [y0, y12, price,
		Economy.read_json("res://data/stations.json").get("recycler", {}).get("cost", {})])
	assert_almost_eq(y0, 1.0, 0.001)
	assert_almost_eq(y12, 2.8, 0.001)
	# The bale-only part of a recycled bale: parts_per_bale x (0.5 + fill), fill in [0.25, 1.2].
	var ppb := float(Economy.read_json("res://data/stations.json").recycler.parts_per_bale)
	assert_eq(ppb, 10.0)
	gut.p("[o173] flat Parts per bale (before material stock): %.1f..%.1f at L0, %.1f..%.1f at L12" % [ppb * 0.75, ppb * 1.7, ppb * 0.75 * y12, ppb * 1.7 * y12])
