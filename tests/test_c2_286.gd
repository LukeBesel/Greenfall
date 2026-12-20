extends GutTest
## Claude 2 block C286-C290 · Parts economy (Opus 5.5 lane), base 6762a034.
## Rig: tools/claude2/c286/parts_rig.gd (production SphereField, Patch._piece_arrived, SliceOrbit,
## SphereCrew). Report: docs/claude2/C286.md. Every printed line starts with [c2xx] for the report.

const Rig := preload("res://tools/claude2/c286/parts_rig.gd")
const PLANETS := ["verdance", "ochre", "tidewell", "rime", "anvil"]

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
	EventBus.part_found.connect(rig.on_part_found)


func after_each() -> void:
	EventBus.part_found.disconnect(rig.on_part_found)
	rig.free_all()
	rig = null
	GameState.currencies = _saved[0]
	GameState.orbit = _saved[1]
	GameState.stats = _saved[2]
	GameState.flags = _saved[3]
	PlanetCfg.current = _saved[4]


func _fmt(d: Dictionary, k: String) -> String:
	return "%.2f" % float(d.get(k, 0.0))


## Wipe the wallet and ledger but keep the field (a matched replay needs a fresh field anyway).
func _zero() -> void:
	GameState.currencies = {}
	GameState.flags.erase("whole_carry")
	GameState.orbit = {"hexes_paid": {}}
	GameState.stats = {"hexes_cleaned": 0.0, "hubs_woken": 0.0, "parts_found": 0.0}


# --- C286 · actual electronics and metal yields from matched pickup routes ----------------------

## One route of `n` cells on `planet` with `policy`; returns the ledger plus the wallet delta.
func _route(planet: String, n: int, policy: String, max_bites: int = 0, design := "", echo := false) -> Dictionary:
	_zero()
	if design != "":
		GameState.flags["skins_unlocked"] = ["aurora", "sprout", "patch", "nova"]
		assert_true(Designs.select(design), "wear " + design)
	rig.make_world(self, planet)
	rig.bite_index = 0
	var route: Array[int] = rig.route_cells(n)
	if echo:
		assert_true(Codex.unlock("relics:echo"), "echo coil unlocked")
	var w0: float = rig.wallet()
	rig.lumi_route(route, policy, max_bites)
	var out: Dictionary = rig.led.duplicate(true)
	out["wallet"] = rig.wallet() - w0
	out["route"] = route
	out["bites_total"] = rig.bite_index
	rig.free_world()
	return out


func test_c286_find_mean_and_chances_come_from_shipped_data() -> void:
	assert_almost_eq(Rig.find_mean(), 18.56, 0.0001, "0.50x5 + 0.28x12 + 0.14x30 + 0.06x75 + 0.02x200")
	# Aurora is the default design: its +8% applies on a fresh profile.
	assert_almost_eq(Patch.scoop_part_chance("electronics"), 0.06 * 1.08, 1e-6)
	assert_almost_eq(Patch.scoop_part_chance("metal"), 0.012 * 1.08, 1e-6)
	for k: String in ["plastic", "glass", "rubber", "paper"]:
		assert_eq(Patch.scoop_part_chance(k), 0.0, k)


func test_c286_full_clear_yields_per_planet() -> void:
	var n := 12
	for planet: String in PLANETS:
		var r := _route(planet, n, "nearest")
		var rw: Dictionary = r.rolls_won
		var b: Dictionary = r.bites
		var fp: Dictionary = r.find_parts
		print("[c286] %s cells=%d cleared=%d bites=%d e_bites=%d m_bites=%d e_pieces=%d m_pieces=%d e_vol=%s m_vol=%s e_won=%d m_won=%d e_parts=%s m_parts=%s mat=%.2f hexsal=%d total=%.2f wallet=%.2f swept_pieces=%d swept_vol=%.1f swept_e=%s swept_m=%s" % [
			planet, n, r.cells_cleared, r.bites_total, int(b.get("electronics", 0)), int(b.get("metal", 0)),
			int(r.pieces.get("electronics", 0)), int(r.pieces.get("metal", 0)), _fmt(r.vol, "electronics"), _fmt(r.vol, "metal"),
			int(rw.get("electronics", 0)), int(rw.get("metal", 0)), _fmt(fp, "electronics"), _fmt(fp, "metal"),
			r.material_parts, r.hex_salvage, rig_total(r), r.wallet, r.swept_pieces, r.swept_vol, _fmt(r.swept_by, "electronics"), _fmt(r.swept_by, "metal")])
		assert_eq(r.cells_cleared, n, planet + ": every route cell cleared")
		assert_almost_eq(float(r.wallet), rig_total(r), 0.01, planet + ": wallet == independent ledger")
		assert_eq(int(rw.get("plastic", 0)) + int(rw.get("glass", 0)) + int(rw.get("paper", 0)) + int(rw.get("rubber", 0)), 0, "only electronics and metal roll")


func rig_total(r: Dictionary) -> float:
	var s := float(r.material_parts) + float(r.hex_salvage)
	for k: String in r.find_parts:
		s += float(r.find_parts[k])
	return s


## Matched chance variants: the same route and the same per-bite random numbers under no design
## bonus (Patch design, x1.0), the default Aurora (x1.08) and Aurora + Echo coil (x1.296).
## With common random numbers every win at a lower chance must also be a win at a higher one.
func test_c286_matched_chance_variants_are_monotone_on_one_route() -> void:
	var runs := {}
	for v: Array in [["patch", false], ["aurora", false], ["aurora", true]]:
		var r := _route("verdance", 12, "nearest", 0, v[0], v[1])
		var key := "%s%s" % [v[0], "+echo" if v[1] else ""]
		r["chance_e"] = Patch.scoop_part_chance("electronics")
		runs[key] = r
		print("[c286] matched %s chance_e=%.4f bites=%d e_won=%d m_won=%d e_parts=%s m_parts=%s mat=%.2f total=%.2f wallet=%.2f" % [key, r.chance_e, r.bites_total,
			int(r.rolls_won.get("electronics", 0)), int(r.rolls_won.get("metal", 0)), _fmt(r.find_parts, "electronics"), _fmt(r.find_parts, "metal"),
			r.material_parts, rig_total(r), r.wallet])
		assert_almost_eq(float(r.wallet), rig_total(r), 0.01, key + ": wallet == ledger")
	assert_eq(runs["patch"].bites_total, runs["aurora+echo"].bites_total, "identical route")
	assert_almost_eq(float(runs["patch"].material_parts), float(runs["aurora+echo"].material_parts), 0.001, "materials do not depend on the chance")
	for k: String in ["electronics", "metal"]:
		assert_true(int(runs["patch"].rolls_won.get(k, 0)) <= int(runs["aurora"].rolls_won.get(k, 0)), k + " monotone 1.0 -> 1.08")
		assert_true(int(runs["aurora"].rolls_won.get(k, 0)) <= int(runs["aurora+echo"].rolls_won.get(k, 0)), k + " monotone 1.08 -> 1.296")


## Matched pickup order over the same cells: nearest first vs metal first vs electronics first.
## Budget 1: one chest (Patch.capacity() at base stats, in bites). Budget 2: every cell cleared.
func test_c286_matched_pickup_order_first_chest_and_full_clear() -> void:
	var cap: float = Economy.stat("capacity")
	assert_gt(cap, 0.0, "base chest capacity")
	var chest_bites := int(ceil(cap / SphereField.FLAT_BITE_VOL))
	for budget: int in [chest_bites, 0]:
		var exp := {}
		for policy: String in ["nearest", "metal_first", "electronics_first"]:
			# 4 independent field seeds per policy so one legendary roll does not decide it.
			var tot := 0.0
			var e_exp := 0.0
			var mat := 0.0
			var bites := 0
			for fs: int in [17, 18, 19, 20]:
				_zero()
				rig.make_world(self, "verdance", fs)
				rig.bite_index = 0
				var w0: float = rig.wallet()
				rig.lumi_route(rig.route_cells(1 if budget > 0 else 3), policy, budget)
				var r: Dictionary = rig.led
				assert_almost_eq(rig.wallet() - w0, rig.total_parts(), 0.01, policy + " ledger")
				tot += rig.total_parts()
				mat += float(r.material_parts)
				bites += rig.bite_index
				# Expected find value of the bites actually taken (chance x mean), the noise-free yield.
				e_exp += (float(r.bites.get("electronics", 0)) * Patch.scoop_part_chance("electronics") + float(r.bites.get("metal", 0)) * Patch.scoop_part_chance("metal")) * Rig.find_mean()
				rig.free_world()
			exp[policy] = e_exp + mat
			print("[c286] order budget=%s policy=%s bites=%d measured_parts=%.1f expected_parts=%.1f (finds %.1f + materials %.1f) per_bite_expected=%.3f" % [
				"chest(%d)" % budget if budget > 0 else "3 cells", policy, bites, tot, e_exp + mat, e_exp, mat, (e_exp + mat) / maxf(1.0, float(bites))])
		if budget > 0:
			assert_gt(float(exp["electronics_first"]), float(exp["nearest"]), "electronics first pays more per chest")


func test_c286_expected_yield_per_bite_by_material() -> void:
	var m: Dictionary = (Economy.read_json("res://data/hub.json").get("materials", {}) as Dictionary)
	for k: String in Economy.junk_ids:
		var find := Patch.scoop_part_chance(k) * Rig.find_mean()
		var mat := SphereField.FLAT_BITE_VOL * float((m.get(k, {}) as Dictionary).get("per_unit", 0.0))
		print("[c286] per_full_bite %s find=%.3f material=%.3f total=%.3f" % [k, find, mat, find + mat])
	assert_gt(Patch.scoop_part_chance("electronics") * Rig.find_mean(), 0.0)
