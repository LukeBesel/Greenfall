extends GutTest
## Claude 2 C289 (Opus 5.5 lane), base 6762a034: cost recovery of scanner investments under the
## no-dig decisions. Scanner investments on this base: Juno's Hex Scanner and Auto-Scan tracks
## (data/glim.json, systems/glim/glim.gd buy), behind Repair Juno (data/camp.json builds.glim).
## The dig-era Detector Coil / Signal Finder upgrades are retired (Economy.is_unlocked false).
## A scan's only Parts effect: a MANUAL scan marks metal pieces purple while Objectives.parts_metal()
## or a metal contract is active (glim_director.gd do_scan); Auto-Scan calls do_scan(false), which
## never marks metal. Rig: tools/claude2/c286/parts_rig.gd (production per-bite pay path).
## Printed lines start with [c289]. Evidence type: simulated result + shipped data.

const Rig := preload("res://tools/claude2/c286/parts_rig.gd")

var _g: SphereGrid
var _t: SphereTerrain
var _saved: Array = []
var rig


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_saved = [GameState.currencies, GameState.orbit, GameState.stats, GameState.flags, PlanetCfg.current]
	GameState.currencies = {}
	GameState.orbit = {"hexes_paid": {}}
	GameState.stats = {"hexes_cleaned": 0.0, "hubs_woken": 0.0, "parts_found": 0.0}
	GameState.flags = {}
	PlanetCfg.current = "verdance"
	rig = Rig.new(_g, _t)


func after_each() -> void:
	rig.free_all()
	rig = null
	GameState.currencies = _saved[0]
	GameState.orbit = _saved[1]
	GameState.stats = _saved[2]
	GameState.flags = _saved[3]
	PlanetCfg.current = _saved[4]


func _per_bite(k: String) -> float:
	var m: Dictionary = (Economy.read_json("res://data/hub.json").get("materials", {}) as Dictionary)
	return Patch.scoop_part_chance(k) * Rig.find_mean() + SphereField.FLAT_BITE_VOL * float((m.get(k, {}) as Dictionary).get("per_unit", 0.0))


## The investments and their Parts prices, straight from data and the production buy path.
func test_c289_scanner_investments_and_prices() -> void:
	for id: String in ["detector_range", "signal_finder"]:
		assert_true(bool(Economy.upgrade_defs[id].get("retired", false)), id + " retired")
		assert_false(Economy.is_unlocked(id), id + " cannot be bought")
	var tot := {"scan": [0.0, 0.0], "auto": [0.0, 0.0]}
	for tr_id: String in ["scan", "auto"]:
		var tiers: Array = Glim.track(tr_id).get("tiers", [])
		var vals: Array = Glim.track(tr_id).get("values", [])
		for i: int in tiers.size():
			var c: Dictionary = (tiers[i] as Dictionary).get("cost", {})
			tot[tr_id][0] += float(c.get("cubes", 0))
			tot[tr_id][1] += float(c.get("parts", 0))
			print("[c289] %s tier %d: cost cubes=%d parts=%d -> %s" % [tr_id, i + 1, int(c.get("cubes", 0)), int(c.get("parts", 0)), str(vals[i + 1])])
	print("[c289] totals: scan cubes=%d parts=%d; auto cubes=%d parts=%d; Repair Juno %s" % [tot.scan[0], tot.scan[1], tot.auto[0], tot.auto[1], str(Economy.read_json("res://data/camp.json")["builds"]["glim"]["cost"])])
	assert_eq(tot.scan[1], 57.0)
	assert_eq(tot.auto[1], 101.0)
	# Jobs whose manual scan can mark metal (Objectives.parts_scan_job) and their Parts prices.
	for job: String in ["bench2", "haul", "base2", "wend_repair", "hex10", "robot2"]:
		print("[c289] parts_scan_job(%s)=%s" % [job, Objectives.parts_scan_job({"id": job})])
	assert_true(Objectives.parts_scan_job({"id": "bench2"}))
	assert_false(Objectives.parts_scan_job({"id": "robot2"}))


## Is the scan ring ever the limit? Measure, per fresh Verdance cell, the metal Lumi's OWN hex holds
## (ring 0, every Scan tier) and, for nearest-first clearing, how many bites she takes while her
## own dirty hex has no metal left (only then would ring 1-2 show metal ring 0 cannot).
func test_c289_own_hex_metal_supply() -> void:
	var cells_n := 0
	var metal_pieces := 0
	var metal_vol := 0.0
	var bites := 0
	var bites_no_metal := 0
	var min_metal := 1 << 30
	for fs: int in [17, 18, 19, 20]:
		rig.make_world(self, "verdance", fs)
		rig.bite_index = 0
		var from: Vector3 = _g.centers[Rig.HUB] * _g.radius_m
		for c: int in rig.route_cells(6):
			cells_n += 1
			var m_here := 0
			for pid: int in rig.order(c, "nearest", from):
				if rig.type_id(pid) == "metal":
					m_here += 1
					metal_vol += rig.field.piece_vol[pid]
			metal_pieces += m_here
			min_metal = mini(min_metal, m_here)
			for pid: int in rig.order(c, "nearest", from):
				if rig.field.hex_clean[c] == 1:
					break
				while rig.field.piece_alive[pid] == 1 and rig.field.hex_clean[c] == 0:
					var has_metal := false
					for q: int in rig.field.pieces_in(c):
						if rig.field.piece_alive[q] == 1 and rig.type_id(q) == "metal":
							has_metal = true
							break
					bites += 1
					if not has_metal:
						bites_no_metal += 1
					if rig.lumi_bite(pid).whole:
						break
		rig.free_world()
	print("[c289] own-hex metal: cells=%d metal pieces=%d (min %d per cell) metal vol=%.1f (%.1f per cell = %.0f full bites) bites=%d bites with no metal left in own dirty hex=%d (%.2f%%)" % [
		cells_n, metal_pieces, min_metal, metal_vol, metal_vol / cells_n, metal_vol / cells_n / SphereField.FLAT_BITE_VOL, bites, bites_no_metal, 100.0 * bites_no_metal / maxf(1, bites)])
	assert_gt(min_metal, 0, "every fresh cell holds metal")


## Recovery model. Parts gain of following metal marks = (metal-first - nearest-first) expected
## Parts per bite x bites taken during marking windows. A window is a Parts-only shortfall of one
## parts_scan_job (it closes when the price is reached), so its bites = shortfall / metal-first rate.
func test_c289_recovery_model() -> void:
	var e := _per_bite("electronics")
	var m := _per_bite("metal")
	# C286 measured expected per-bite yields over one chest (4 seeds): nearest 0.288, metal-first 0.520.
	var nearest := 0.288
	var metal_first := 0.520
	var gain_per_bite := metal_first - nearest
	var prices := {"bench2": 35.0, "haul": float(Economy.robots["haulbug"].get("parts", 0)), "base2": 80.0, "wend_repair": 25.0}
	var shortfall := 0.0
	for k: String in prices:
		shortfall += float(prices[k])
	var window_bites := shortfall / metal_first
	var max_gain := window_bites * gain_per_bite
	print("[c289] per bite: electronics %.3f metal %.3f; chest-window nearest %.3f metal-first %.3f gain %.3f/bite" % [e, m, nearest, metal_first, gain_per_bite])
	print("[c289] windows (Parts-only shortfall from 0): %s sum=%.0f Parts -> %.0f metal-first bites; nearest-first would need %.0f bites; max Parts-equivalent gain %.1f (bites saved %.0f)" % [
		str(prices), shortfall, window_bites, shortfall / nearest, max_gain, shortfall / nearest - window_bites])
	for inv: Array in [["Repair Juno (scan tier 0 marks metal)", 25.0], ["Scan tiers 2+3 (ring 1, ring 2)", 57.0], ["Auto-Scan 1-3 (never marks metal)", 101.0]]:
		print("[c289] invest %s: %.0f Parts; max recovery %.1f Parts-equivalent; recovered=%s" % [inv[0], inv[1], max_gain if inv[1] == 25.0 else 0.0, (max_gain if inv[1] == 25.0 else 0.0) >= float(inv[1])])
	assert_almost_eq(m, 0.607, 0.001)
	assert_almost_eq(e, 1.203, 0.001)
