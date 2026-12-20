extends GutTest
## [opus O158] Carry remainders across the five campaign wallets after repeated fractional sales.
##
## Real production calls on real compressed save files in an isolated profile folder (harness of
## tests/test_campaign_parts.gd): GameState.add_currency / add_crew_sale / spend / _keep_whole
## (flags.whole_carry), HexSalvage.pay (orbit.salvage_acc), SaveManager.save_game / load_game,
## CampaignParts stamp/restore (the shared Parts receipt), Homeward.travel_to_planet /
## CradleMode.switch_world. A departure saves first, as the game does with a SceneTree.
## Independent ledger in this file: Parts credited - spent (+ first-landing kits), cubes per planet,
## the salvage fraction per planet. Seeded random walks; every step checks the ledger.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const FRACS := [0.1, 0.2, 0.3, 0.45, 0.99999, 0.00001, 2.5, 1.0 / 3.0, 1.0 / 7.0, 0.7, 12.25]

var _state: Dictionary
var _previous: Array
var parts_ledger: float = 0.0
var cubes_ledger: Dictionary = {}
var salv_ledger: Dictionary = {}
var visited: Dictionary = {}
var counts: Dictionary = {}
var not_exact: int = 0
var checks: int = 0
var worst := {"parts": 0.0, "cubes": 0.0, "salvage": 0.0}


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_158_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_use(1)


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	for n: int in [1, 2]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _use(profile: int) -> void:
	SaveManager.set_profile(profile)
	CradleMode.reload_for_profile()
	GameState.new_game()
	if SaveManager.has_save():
		assert_true(SaveManager.load_game())


func _parts_now() -> float:
	return GameState.get_currency("parts").to_float() + float(GameState.flags.get("whole_carry", {}).get("parts", 0.0))


func _check(where: String) -> bool:
	var k: int = Homeward.current_planet()
	var p: float = GameState.get_currency("parts").to_float()
	var carry: float = float(GameState.flags.get("whole_carry", {}).get("parts", 0.0))
	var ok := true
	checks += 1
	var dp: float = absf(_parts_now() - parts_ledger)
	if p != floorf(p):
		not_exact += 1  # BigNum keeps whole numbers as mantissa x 10^e: 2002 reads 2001.9999999999998
	worst.parts = maxf(worst.parts, dp)
	if dp > 1e-6 or Currencies.snap_amount(p) != floorf(Currencies.snap_amount(p)) or carry < 0.0 or carry >= 1.0:
		ok = false
		gut.p("O158 PARTS %s: balance %.6f (frac %s) carry %.9f ledger %.9f (diff %.9f)" % [where, p, str(p - floorf(p)), carry, parts_ledger, dp])
	var c: float = GameState.get_currency("cubes").to_float()
	var dc: float = absf(c - float(cubes_ledger.get(k, 0.0)))
	worst.cubes = maxf(worst.cubes, dc)
	if dc > 1e-6 * maxf(1.0, c):
		ok = false
		gut.p("O158 CUBES %s planet %d: wallet %.6f ledger %.6f" % [where, k, c, float(cubes_ledger.get(k, 0.0))])
	var s: float = float(GameState.orbit.get("salvage_acc", 0.0))
	var ds: float = absf(s - float(salv_ledger.get(k, 0.0)))
	worst.salvage = maxf(worst.salvage, ds)
	if ds > 1e-9:
		ok = false
		gut.p("O158 SALVAGE %s planet %d: acc %.9f ledger %.9f" % [where, k, s, float(salv_ledger.get(k, 0.0))])
	return ok


func _walk(seed_value: int, steps: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	parts_ledger = 0.0
	cubes_ledger = {0: 0.0}
	salv_ledger = {0: 0.0}
	visited = {0: true}
	counts = {}
	var bad := 0
	for step: int in steps:
		var k: int = Homeward.current_planet()
		var op: int = rng.randi_range(0, 9)
		var name := ""
		match op:
			0, 1:
				var f: float = FRACS[rng.randi_range(0, FRACS.size() - 1)]
				GameState.add_currency("parts", BigNum.from_float(f))
				parts_ledger += f
				name = "parts+%.6f" % f
			2, 3:
				var v: float = float(rng.randi_range(1, 500000)) / 1000.0
				GameState.add_crew_sale(BigNum.from_float(v))
				cubes_ledger[k] = float(cubes_ledger.get(k, 0.0)) + v
				name = "sale+%.3f" % v
			4:
				var acc0: float = float(GameState.orbit.get("salvage_acc", 0.0)) + HexSalvage.per_hex()
				var whole: int = HexSalvage.pay()
				parts_ledger += float(whole)
				salv_ledger[k] = acc0 - float(whole)
				name = "salvage %d" % whole
			5:
				var have: float = GameState.get_currency("parts").to_float()
				if have >= 1.0:
					var n: float = float(rng.randi_range(1, int(minf(have, 50.0))))
					assert_true(GameState.spend("parts", BigNum.from_float(n)))
					parts_ledger -= n
					name = "spend parts %d" % int(n)
			6:
				var c: float = GameState.get_currency("cubes").to_float()
				var price: float = floorf(c * rng.randf())
				if price >= 1.0 and GameState.spend("cubes", BigNum.from_float(price)):
					cubes_ledger[k] = float(cubes_ledger[k]) - price
					name = "spend cubes %d" % int(price)
			7:
				assert_true(SaveManager.save_game(false, rng.randf() < 0.5))
				_use(1)
				name = "continue"
			8, 9:
				var to: int = rng.randi_range(0, 4)
				if to == k:
					continue
				assert_true(SaveManager.save_game())  # the departure checkpoint (tree != null in play)
				var first := not visited.has(to)
				assert_true(Homeward.travel_to_planet(to, null), "travel %d -> %d" % [k, to])
				if first:
					var kit: Dictionary = Homeward.arrival_kit(to)
					parts_ledger += float(kit.get("parts", 0.0))
					cubes_ledger[to] = float(kit.get("cubes", 0.0))
					salv_ledger[to] = 0.0
					visited[to] = true
				name = "travel %d->%d" % [k, to]
		counts[op] = int(counts.get(op, 0)) + 1
		if not _check("seed %d step %d %s" % [seed_value, step, name]):
			bad += 1
			if bad > 5:
				return bad
	# Final: save, Continue, then tour every visited planet once more.
	assert_true(SaveManager.save_game())
	_use(1)
	if not _check("seed %d final continue" % seed_value):
		bad += 1
	for to: int in visited:
		if to != Homeward.current_planet():
			assert_true(SaveManager.save_game())
			assert_true(Homeward.travel_to_planet(to, null))
			if not _check("seed %d tour %d" % [seed_value, to]):
				bad += 1
	return bad


func test_random_walk_seed_158() -> void:
	var bad := _walk(158, 160)
	gut.p("O158 seed 158: visited %s, ops %s, worst parts %.9f cubes %.9f salvage %.9f; Parts balance not an exact float integer at %d of %d checks" % [str(visited.keys()), str(counts), worst.parts, worst.cubes, worst.salvage, not_exact, checks])
	assert_eq(bad, 0)


func test_random_walk_seed_1581() -> void:
	var bad := _walk(1581, 160)
	gut.p("O158 seed 1581: visited %s, ops %s, worst parts %.9f cubes %.9f salvage %.9f; Parts balance not an exact float integer at %d of %d checks" % [str(visited.keys()), str(counts), worst.parts, worst.cubes, worst.salvage, not_exact, checks])
	assert_eq(bad, 0)


func test_random_walk_seed_15801() -> void:
	var bad := _walk(15801, 160)
	gut.p("O158 seed 15801: visited %s, ops %s, worst parts %.9f cubes %.9f salvage %.9f; Parts balance not an exact float integer at %d of %d checks" % [str(visited.keys()), str(counts), worst.parts, worst.cubes, worst.salvage, not_exact, checks])
	assert_eq(bad, 0)


## Large local balances: _change_balance snaps a total within |v| x 4e-15 of a whole number
## (Currencies.snap_amount). Measures what 100 fractional sales of 0.3 and of 0.7 add per magnitude.
func test_fractional_sales_on_large_balances() -> void:
	for b: float in [1e6, 1e9, 1e12, 1e13, 1e14, 5e14, 9.9e14]:
		var rows: Array[String] = []
		for f: float in [0.3, 0.7, 2.5]:
			GameState.currencies["cubes"] = BigNum.from_float(b)
			var start := GameState.get_currency("cubes").to_float()
			for i: int in 100:
				GameState.add_crew_sale(BigNum.from_float(f))
			var got := GameState.get_currency("cubes").to_float() - start
			rows.append("%.1f x100 -> %+.4f (ledger %+.1f)" % [f, got, 100.0 * f])
			# The error per credit is at most half a unit plus float noise, in either direction.
			assert_lte(absf(got - 100.0 * f), 100.0 * (0.5 + b * 4e-15) + 1e-6)
		gut.p("O158 balance %s: %s" % [str(b), "; ".join(rows)])
