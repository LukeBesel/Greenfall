extends GutTest
## [C271-C275] Anvil finish. Fixtures on production calls (tools/claude2/c271/anvil_lab.gd).

const Lab := preload("res://tools/claude2/c271/anvil_lab.gd")

var _profile: Dictionary
var _persist: bool
var _planet: String
var _active: String
var _slot: int
var _save: Dictionary
var _research: Variant


func before_each() -> void:
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	_planet = PlanetCfg.current
	_active = HubPlan.active_planet
	_slot = SaveManager.slot
	_save = GameState.to_dict()


func after_each() -> void:
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	PlanetCfg.current = _planet
	HubPlan.active_planet = _active
	SaveManager.slot = _slot
	GameState.from_dict(_save)
	Hub.invalidate_trade_cache()


# --- C271 · first affordable local purchase under a minimum arrival wallet ----------------------

func test_c271_minimum_arrival_wallet_is_the_kit_once() -> void:
	for g: String in ["bare", "half", "max"]:
		var w := Lab.arrive(Lab.gear(g), 0.0)
		assert_eq(Homeward.current_planet(), Lab.ANVIL)
		assert_almost_eq(float(w.ingots), 15000.0, 0.001, "minimum ingots = Anvil kit (%s gear)" % g)
		assert_almost_eq(float(w.parts), 1500.0, 0.001, "minimum Parts = Anvil kit (%s gear)" % g)
		assert_true(Homeward.apply_arrival(Lab.ANVIL).is_empty(), "a second arrival adds nothing")
		assert_eq(Lab.wallet(), w, "the wallet is unchanged by a repeated arrival")
	# A carried balance is added, never replaced, and the kit still arrives once.
	var w2 := Lab.arrive(Lab.gear("half"), 2345.0)
	assert_almost_eq(float(w2.parts), 2345.0 + 1500.0, 0.001, "carried + kit")
	assert_almost_eq(float(w2.ingots), 15000.0, 0.001, "local money never carries")


func test_c271_first_required_purchase_is_the_coilworks_wake_and_fits_the_kit() -> void:
	Lab.arrive(Lab.gear("max"), 0.0)
	var chain := HubPlan.chain("anvil", 1)
	assert_eq(chain, [{"do": "clean", "hexes": 6}, {"do": "wake"}], "Coilworks: clean 6, then wake; no paid build before it")
	var first := HubPlan.wake_cost("anvil")
	gut.p("[c271] first wake (Coilworks) costs %s, wallet %s" % [first, Lab.wallet()])
	assert_eq(first, {"cubes": 600.0, "parts": 30.0})
	assert_true(GameState.can_afford_all(first), "minimum wallet covers the first wake at landing")
	assert_false(HubPlan.at_limit("anvil"), "a Mk III hull (the Verdance minimum) is not at its supply limit")


func test_c271_bench_census_at_landing() -> void:
	for g: String in ["bare", "half", "max"]:
		Lab.arrive(Lab.gear(g), 0.0)
		var rs := Lab.shop()
		var ready := rs.filter(func(r: Dictionary) -> bool: return r.state == "ready")
		var short := rs.filter(func(r: Dictionary) -> bool: return r.state == "short")
		ready.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost_ingots < b.cost_ingots)
		var cheapest: Dictionary = ready[0] if not ready.is_empty() else {}
		gut.p("[c271] gear=%s rows=%d ready=%d short=%d cheapest=%s/%s %d ingots %d Parts; short rows: %s" % [g, rs.size(), ready.size(), short.size(),
			cheapest.get("tab", "-"), cheapest.get("id", "-"), int(cheapest.get("cost_ingots", 0)), int(cheapest.get("cost_parts", 0)),
			", ".join(short.map(func(r: Dictionary) -> String: return "%s %d/%d" % [r.id, int(r.cost_ingots), int(r.cost_parts)]))])
		assert_false(ready.is_empty(), "something is affordable at landing with %s gear" % g)
		for r: Dictionary in ready:
			assert_true(float(r.cost_ingots) <= 15000.0 and float(r.cost_parts) <= 1500.0, "ready means affordable: " + str(r.id))


func test_c271_spending_adversary_cannot_price_out_the_first_wake_parts() -> void:
	for order: String in ["cheap", "parts"]:
		for g: String in ["bare", "max"]:
			Lab.arrive(Lab.gear(g), 0.0)
			var log_ := Lab.spend_all(order)
			var bought := 0
			var sim := 0
			for e: Dictionary in log_:
				if e.ok:
					bought += 1
					sim += 1 if e.via == "simulated" else 0
					# The price on the row is exactly what the wallet loses.
					assert_almost_eq(float(e.charged_ingots), float(e.row.cost_ingots), 0.5, "charged = listed ingots: " + str(e.row.id))
					assert_almost_eq(float(e.charged_parts), float(e.row.cost_parts), 0.5, "charged = listed Parts: " + str(e.row.id))
			var w := Lab.wallet()
			var wake := HubPlan.wake_cost("anvil")
			gut.p("[c271] spend order=%s gear=%s bought=%d (simulated %d) left %d ingots %d Parts; wake needs %d/%d -> short %d ingots %d Parts; refused: %s" % [
				order, g, bought, sim, int(w.ingots), int(w.parts), int(wake.cubes), int(wake.parts),
				maxi(0, int(wake.cubes - w.ingots)), maxi(0, int(wake.parts - w.parts)),
				", ".join(log_.filter(func(e: Dictionary) -> bool: return not e.ok).map(func(e: Dictionary) -> String: return str(e.row.id)))])
			assert_gte(float(w.parts), float(wake.parts), "no ingot-limited spending order can drain the kit's Parts below the first wake (%s, %s)" % [order, g])


# --- C272 · real finds required for first, middle and last base wake -----------------------------

## O030's real-finder fixture (opus/O030-6762a034 @ 47121fb2d, tests/test_opus_030.gd _finder_world),
## reused: a level-5 grid, terrain seed 7, one SphereCrew, hub and depot at cell 100, no visuals.
func _finder_world(seed_: int = 7) -> SphereCrew:
	var g := SphereGrid.new()
	g.generate(5)
	g.radius_m = SphereGrid.radius_for(5, 10.0)
	var t := SphereTerrain.new(g, seed_)
	var cells := SphereCells.new(g.cell_count())
	var surface := SphereSurface.new(g.radius_m)
	surface.height_fn = t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(g.centers[100])
	crew.focus = lumi
	return crew


## Runs one real finder for `secs` of crew time at `far` far hubs; returns {finds, parts, s_per_find}.
func _run_finder(far: int, secs: float, seed_: int = 7, step: float = 0.1) -> Dictionary:
	GameState.currencies = {}
	var crew := _finder_world(seed_)
	crew.spawn("finder", 0, 100)
	Lab.pin_far(far)
	var first_t := -1.0
	var t := 0.0
	while t < secs:
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(step)
		Lab.pin_far(far)
		crew.tick(step)
		t += step
		if first_t < 0.0 and crew.searched.size() > 0:
			first_t = t
	var n := crew.searched.size()
	return {"finds": n, "parts": GameState.get_currency("parts").to_float(), "first_s": first_t,
		"s_per_find": (t - first_t) / maxf(1.0, float(n - 1)) if n > 1 else INF}


func test_c272_real_finder_pays_the_formula_at_first_middle_last_wake() -> void:
	Lab.arrive(Lab.gear("bare"), 0.0)
	var n_far := Lab.far_sites().size()
	var picks := [0, (n_far - 1) / 2, n_far - 1]
	for far: int in picks:
		var r := _run_finder(far, 120.0)
		gut.p("[c272] real finder far=%d: %d finds in 120 s crew time, %.1f Parts (%.2f/find), first find at %.1f s, %.1f s/find after" % [
			far, int(r.finds), float(r.parts), float(r.parts) / maxf(1.0, float(r.finds)), float(r.first_s), float(r.s_per_find)])
		assert_gt(int(r.finds), 1, "the real finder searches several blocks in 2 minutes")
		assert_almost_eq(float(r.parts) / float(r.finds), Lab.find_yield(far), 0.001, "real pay per find = production formula at far=%d" % far)


func test_c272_anvil_wake_ladder_in_finds() -> void:
	for uncapped: bool in [false, true]:
		for salv: bool in [false, true]:
			Lab.arrive(Lab.gear("bare"), 0.0)
			var hw0 := int(GameState.stats.get("hubs_woken", 0))
			assert_eq(hw0, 0, "a fresh Anvil world starts with no hubs woken (salvage per hex starts at 1)")
			var rows := Lab.wake_finds(uncapped, salv)
			var n := rows.size()
			var total := 0
			var total_salv := 0
			var lines: PackedStringArray = []
			for r: Dictionary in rows:
				total += int(r.finds)
				total_salv += int(r.salvage)
				assert_true(r.paid and r.woken, "wake %d paid and woken through HubPlan.wake" % int(r.n))
				lines.append("%d:%s%s P=%d y=%d salv=%d have=%d finds=%d solo=%d gift=%d" % [int(r.n), r.name, "*" if r.main else "", int(r.parts),
					int(r.yield), int(r.salvage), int(r.have), int(r.finds), int(r.solo_finds), int(r.gift_parts)])
			var mid: Dictionary = rows[(n - 1) / 2]
			gut.p("[c272] uncapped=%s salvage=%s hubs=%d total finds=%d salvage Parts=%d | first %d / middle(n=%d) %d / last %d finds (solo %d/%d/%d)" % [
				uncapped, salv, n, total, total_salv, int(rows[0].finds), int(mid.n), int(mid.finds), int(rows[n - 1].finds),
				int(rows[0].solo_finds), int(mid.solo_finds), int(rows[n - 1].solo_finds)])
			gut.p("[c272]   " + " | ".join(lines))
			assert_eq(n, 19, "Anvil has 19 far hubs (O030 table)")
			assert_eq(int(rows[0].finds), 0, "the first wake needs no find: the minimum kit covers it")
			assert_eq(int(GameState.stats.get("hubs_woken", 0)), n, "every wake counted once")


func test_c272_find_supply_per_hub_region_on_anvil() -> void:
	var spec := GlobeSpec.of("anvil")
	var cells := GlobeSpec.cells_for(int(spec.frequency))
	var hubs := int(spec.hub_count)
	var rings := SphereWork.region_rings(cells, hubs)
	var region := 1 + 3 * rings * (rings + 1)  # hex cells within `rings` (pentagons aside), water included
	var need := 0
	var need_u := 0
	var last := 0
	var last_u := 0
	Lab.arrive(Lab.gear("bare"), 0.0)
	var rows := Lab.wake_finds(false, true)
	for r: Dictionary in rows:
		need += int(r.finds)
	last = int(rows[rows.size() - 1].finds)
	Lab.arrive(Lab.gear("bare"), 0.0)
	rows = Lab.wake_finds(true, true)
	for r: Dictionary in rows:
		need_u += int(r.finds)
	last_u = int(rows[rows.size() - 1].finds)
	gut.p("[c272] anvil globe freq=%d cells=%d hubs=%d region rings=%d -> <=%d cells per hub region (%d over all hubs); finds needed base %d (last wake %d) / O030 %d (last %d) = %.1f / %.1f regions" % [
		int(spec.frequency), cells, hubs, rings, region, region * hubs, need, last, need_u, last_u, float(need) / region, float(need_u) / region])
	assert_eq(hubs, 20, "Anvil: home + 19 far hubs")
	assert_lt(last, region, "the last wake alone fits in one untouched hub region")
	assert_gt(need, region, "base: the whole ladder needs more finds than one hub region holds, so the finder must work several regions")
	assert_lt(need_u, region, "O030 uncapped: the whole ladder fits in one untouched region")
	assert_lt(need, region * hubs, "but the whole ladder fits in the planet's regions if nothing else cleans them first")


# --- C273 · O030 finder change vs manual harvest, identical seeds --------------------------------

## Real finder, identical seeds: which cells it searches, how many, and the Parts it pays.
## Run once on the base and once with the O030 diff applied: cells and finds must match, pay differs.
func test_c273_real_finder_identical_seeds() -> void:
	Lab.arrive(Lab.gear("bare"), 0.0)
	for seed_: int in [7, 11, 29]:
		for far: int in [5, 9, 19]:
			var crew_r := _run_finder_cells(far, 150.0, seed_)
			gut.p("[c273] seed=%d far=%d finds=%d parts=%.1f per_find=%.2f cells_hash=%d first=%s" % [seed_, far, int(crew_r.finds),
				float(crew_r.parts), float(crew_r.parts) / maxf(1.0, float(crew_r.finds)), int(crew_r.hash), str(crew_r.first)])
			assert_gt(int(crew_r.finds), 1, "finder works on seed %d" % seed_)
			var per := float(crew_r.parts) / float(crew_r.finds)
			var base := Lab.find_yield(far, false)
			var o030 := Lab.find_yield(far, true)
			assert_true(is_equal_approx(per, base) or is_equal_approx(per, o030), "pay per find is base %.0f or O030 %.0f, got %.2f" % [base, o030, per])


func _run_finder_cells(far: int, secs: float, seed_: int) -> Dictionary:
	var r := _run_finder(far, secs, seed_)
	var crew: SphereCrew = null
	for ch in get_children():
		if ch is SphereCrew:
			crew = ch
	var keys: Array = crew.searched.keys() if crew else []
	keys.sort()
	r["hash"] = hash(keys)
	r["first"] = keys.slice(0, 5)
	return r


## Actions per wake on Anvil's ladder: base finder / O030 finder / Lumi's first-clear salvage only.
func test_c273_anvil_ladder_actions_finder_vs_lumi() -> void:
	var res := {}
	for src: String in ["finder", "o030", "lumi"]:
		Lab.arrive(Lab.gear("bare"), 0.0)
		res[src] = Lab.wake_actions(src)
		for r: Dictionary in res[src]:
			assert_true(r.paid, "%s: wake %d paid" % [src, int(r.n)])
	var lines: PackedStringArray = []
	var tot := {"finder": 0, "o030": 0, "lumi": 0}
	for i: int in (res["finder"] as Array).size():
		var row := "%d:%s P=%d" % [i, res["finder"][i].name, int(res["finder"][i].parts)]
		for src: String in ["finder", "o030", "lumi"]:
			var r: Dictionary = res[src][i]
			tot[src] += int(r.acts)
			row += " %s=%d(@%.1f)" % [src, int(r.acts), float(r.per)]
		lines.append(row)
	gut.p("[c273] totals finds base=%d finds O030=%d Lumi hexes=%d" % [tot.finder, tot.o030, tot.lumi])
	for l in lines:
		gut.p("[c273]   " + l)
	var last := (res["finder"] as Array).size() - 1
	assert_lt(int(tot.o030), int(tot.finder), "O030 needs fewer finds than base")
	assert_gt(float(res["lumi"][last].per), 0.0, "Lumi salvage still pays at the last wake")


## Owner decision (OPUS_REPLY): "A finder leaves junk for Lumi to salvage." Same seed, real finder:
## every searched cell stays dirty, and Lumi's salvage state (hexes_paid, salvage_acc) is untouched.
func test_c273_finder_leaves_junk_for_lumi() -> void:
	Lab.arrive(Lab.gear("bare"), 0.0)
	var paid0: int = (GameState.orbit.get("hexes_paid", {}) as Dictionary).size()
	var acc0 := float(GameState.orbit.get("salvage_acc", 0.0))
	var r := _run_finder(19, 90.0, 7)
	var crew: SphereCrew = null
	for ch in get_children():
		if ch is SphereCrew:
			crew = ch
	assert_not_null(crew)
	var dirty := 0
	for c: int in crew.searched.keys():
		if crew.cells.is_dirty(c):
			dirty += 1
	gut.p("[c273] finder searched %d cells in 90 s; still dirty %d; hexes_paid %d->%d; salvage_acc %.2f->%.2f" % [
		crew.searched.size(), dirty, paid0, (GameState.orbit.get("hexes_paid", {}) as Dictionary).size(), acc0, float(GameState.orbit.get("salvage_acc", 0.0))])
	assert_gt(int(r.finds), 0)
	assert_eq(dirty, crew.searched.size(), "every searched cell is still dirty for Lumi to clean and salvage")
	assert_eq((GameState.orbit.get("hexes_paid", {}) as Dictionary).size(), paid0, "the finder pays no first-clean")
	assert_almost_eq(float(GameState.orbit.get("salvage_acc", 0.0)), acc0, 0.0001, "the finder does not touch Lumi's salvage accumulator")


# --- C274 · late objectives stay actionable after optional earlier rewards -----------------------

func _c274_chain() -> Array:
	return PlanetSteps.objectives([], "anvil")


func _c274_stat_val(d: Dictionary) -> float:
	return float(GameState.stats.get(str(d.get("key", "")), 0.0))


func test_c274_anvil_chain_census() -> void:
	for rt: int in [1, 3, 5]:
		Lab.arrive(Lab.gear("bare"), 0.0, {}, rt)
		var chain := _c274_chain()
		var lines: PackedStringArray = []
		for d: Dictionary in chain:
			var v := _c274_stat_val(d) if str(d.get("type", "")) == "stat" else -1.0
			lines.append("%s[%s %s>=%s v=%s]" % [d.get("id", "?"), d.get("type", ""), d.get("key", ""), str(d.get("target", "")), str(v)])
		gut.p("[c274] carried rocket Mk%d: stats.rocket_tier=%s Homeward rocket=%s max=%d main=%d | %s" % [rt, str(GameState.stats.get("rocket_tier", null)),
			str(Homeward.state().get("rocket_tier", null)), RocketTiers.max_tier(), HubPlan.main_total("anvil"), " ".join(lines)])
		assert_gt(chain.size(), 4, "Anvil has its own chain")


## Wakes `sites` on Anvil through production HubPlan.wake, price forced into the wallet.
func _c274_wake(sites: Array) -> void:
	for site: int in sites:
		var cost := HubPlan.wake_cost("anvil")
		for cur: String in cost:
			GameState.add_currency(cur, BigNum.from_float(float(cost[cur])))
		assert_true(GameState.spend_all(cost), "wake paid")
		HubPlan.wake("anvil", site)


func _c274_eval(ob: Objectives, chain: Array) -> Dictionary:
	var done: PackedStringArray = []
	var open: PackedStringArray = []
	for d: Dictionary in chain:
		if str(d.get("type", "")) != "stat":
			continue
		if ob.value_of(d) >= ob.target_of(d):
			done.append(str(d.get("id", "")))
		else:
			open.append(str(d.get("id", "")))
	return {"done": done, "open": open}


## Optional earlier rewards on Anvil = the optional (non-main) far hubs and their landmark gifts.
## History A wakes every optional hub first, history B only the main path. Production value_of.
func test_c274_hub_steps_after_optional_wakes() -> void:
	var ob := Objectives.new()
	autofree(ob)
	for hist: String in ["optional_first", "main_only"]:
		Lab.arrive(Lab.gear("bare"), 0.0, {}, 3)
		var main: Array = []
		var opt: Array = []
		for s: int in Lab.far_sites():
			(main if HubPlan.is_main("anvil", s) else opt).append(s)
		var chain := _c274_chain()
		var before := _c274_eval(ob, chain)
		if hist == "optional_first":
			_c274_wake(opt)
		var mid := _c274_eval(ob, chain)
		var main_steps_left := 0
		for s: int in main:
			for st: Dictionary in HubPlan.chain("anvil", s):
				if str(st.get("do", "")) == "wake":
					main_steps_left += 1
		_c274_wake(main)
		var after := _c274_eval(ob, chain)
		gut.p("[c274] %s: main=%d opt=%d hubs_woken=%d | at landing done=%s | after optional done=%s open=%s | main wake steps still offered=%d | after main open=%s" % [
			hist, main.size(), opt.size(), int(GameState.stats.get("hubs_woken", 0)), ",".join(before.done), ",".join(mid.done), ",".join(mid.open),
			main_steps_left, ",".join(after.open)])
		assert_eq(main_steps_left, main.size(), "%s: every main hub still offers its wake step" % hist)
		for id: String in after.open:
			assert_true(id.begins_with("hub_fly_") or id == "anvil_gate", "%s: only fly/clean steps (no flight or cleaning in this fixture) stay open, got %s" % [hist, id])


# --- C275 · final launch eligibility through partial and full restoration histories -------------

## Stores v on planet k through production Homeward.store_current (cap_for and tech grants apply).
func _c275_store(k: int, v: float) -> float:
	CradleMode.profile["current"] = k
	Homeward.store_current(v)
	return Homeward.stored_pct(k)


func _c275_line(tag: String) -> String:
	var pct: PackedStringArray = []
	for k: int in Homeward.planets().size():
		pct.append("%.4f" % Homeward.stored_pct(k))
	CradleMode.profile["current"] = 4
	return "%s pct=[%s] techs=%s all_restored=%s system=%.6f next=%s blocker(home)='%s'" % [tag, ",".join(pct), str(Homeward.techs()),
		Homeward.all_restored(), Homeward.system_pct(), str(Homeward.next_drive().get("tier", "-")), Homeward.drive_blocker(true)]


func test_c275_launch_eligibility_histories() -> void:
	var n := 5
	for hist: String in ["partial", "verdance_first", "anvil_first", "one_short"]:
		Lab.arrive(Lab.gear("bare"), 0.0, {}, 3)
		Homeward.state()["drive"] = 6
		Homeward.state()["techs"] = []
		var log_: PackedStringArray = []
		log_.append(_c275_line("landing"))
		match hist:
			"partial":
				_c275_store(4, 1.0)
				for k: int in 4:
					_c275_store(k, 0.9)
			"verdance_first":
				for k: int in n:  # in planet order; Anvil (no cap) last
					_c275_store(k, 1.0)
				log_.append(_c275_line("pass1"))
				for k: int in n:  # second pass: caps lifted by the techs
					_c275_store(k, 1.0)
			"anvil_first":
				for k: int in [4, 3, 2, 1, 0]:
					_c275_store(k, 1.0)
			"one_short":
				for k: int in [4, 3, 2, 1, 0]:
					_c275_store(k, 1.0)
				Homeward.state()["pct"]["tidewell"] = 1.0 - 1e-7  # forced: a share one cell short
		log_.append(_c275_line("end"))
		for l in log_:
			gut.p("[c275] %s: %s" % [hist, l])
		var all_ok := Homeward.all_restored()
		var b := Homeward.drive_blocker(true)
		match hist:
			"partial", "one_short":
				assert_false(all_ok, "%s: not all restored" % hist)
				assert_ne(b, "", "%s: Mk VII stays blocked" % hist)
			_:
				assert_true(all_ok, "%s: all five restored through production caps" % hist)
				assert_false(b.contains("Restore every planet"), "%s: system gate passed" % hist)
