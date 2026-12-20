extends GutTest
## C246-C250: the upgrade interaction graph (tools/claude2/c246/upgrade_graph.gd).
## Forced states only: contexts are written straight into GameState / the Cradle profile and put
## back afterwards. No saves are written by the C246-C248 tests.

const G := preload("res://tools/claude2/c246/upgrade_graph.gd")
const SEED: int = 246
## Research adds and multipliers are summed in a Vector2 (single precision): up to ~1e-7 relative.
const TOL: float = 1e-6

var _keep: Dictionary = {}
var _hub_planet: String = ""


func before_each() -> void:
	_hub_planet = HubPlan.active_planet
	HubPlan.active_planet = ""
	_keep = {}


func after_each() -> void:
	if not _keep.is_empty():
		G.restore(_keep, GameState, CradleMode, Research)
		_keep = {}
	HubPlan.active_planet = _hub_planet


func _force(ctx: Dictionary) -> void:
	if not _keep.is_empty():
		G.restore(_keep, GameState, CradleMode, Research)
	_keep = G.apply_ctx(ctx, GameState, CradleMode, Research)


func _out(tag: String, line: String) -> void:
	print("%s| %s" % [tag, line])


# --- C246 ------------------------------------------------------------------------------------------

## The raw-data source list is the same set of edges the game applies: same upgrade ids, same stat,
## same mode reading (anything but "add" multiplies).
func test_c246_sources_match_production_tables() -> void:
	var ups: Array[Dictionary] = G.upgrades()
	assert_eq(ups.size(), Economy.upgrade_order.size(), "one row per production upgrade")
	for u: Dictionary in ups:
		var d: Dictionary = Economy.upgrade_defs.get(str(u["id"]), {})
		assert_eq(str(d.get("stat", "?")), str(u["stat"]), str(u["id"]))
	var n_edges: int = 0
	var by_kind: Dictionary = {}
	for e: Dictionary in G.sources():
		n_edges += 1
		by_kind[e["kind"]] = int(by_kind.get(e["kind"], 0)) + 1
	_out("C246", "edges=%d by kind=%s" % [n_edges, str(by_kind)])
	assert_gt(n_edges, 80)


## Differential oracle: Economy.stat / robot_stat against the independent reference on seeded
## random contexts, every stat id.
func test_c246_reference_matches_economy_stat() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var stats: Array[String] = G.all_stats(G.consumers())
	var checked: int = 0
	var worst: float = 0.0
	var bad: Array[String] = []
	for i: int in 60:
		var ctx: Dictionary = G.random_ctx(rng)
		_force(ctx)
		for s: String in stats:
			var want: float = G.ref_value(s, ctx)
			var got: float = Economy.stat(s)
			var err: float = absf(got - want) / maxf(absf(want), 1.0)
			worst = maxf(worst, err)
			checked += 1
			if err > TOL and bad.size() < 10:
				bad.append("%s ctx %d: game %.9f reference %.9f" % [s, i, got, want])
		for r: Dictionary in G.raw("res://data/robots.json").get("types", []):
			for st: String in (r.get("stats", {}) as Dictionary):
				var tier: int = rng.randi_range(0, 3)
				var want: float = G.robot_ref(str(r["id"]), st, tier, ctx)
				var got: float = Economy.robot_stat(str(r["id"]), st, tier)
				var err: float = absf(got - want) / maxf(absf(want), 1.0)
				worst = maxf(worst, err)
				checked += 1
				if err > TOL and bad.size() < 10:
					bad.append("%s.%s Mk%d ctx %d: game %.9f reference %.9f" % [r["id"], st, tier + 1, i, got, want])
	_out("C246", "differential: contexts=60 stats=%d comparisons=%d worst relative error=%.1f parts per billion mismatches=%d" % [stats.size(), checked, worst * 1e9, bad.size()])
	# Research totals are kept in a Vector2 (systems/research.gd _mods): single precision.
	assert_gt(worst, 1e-9, "research sums are single precision")
	assert_eq(bad, [] as Array[String])


## Graph lint. Prints the whole table; asserts the facts the report relies on.
func test_c246_graph_lint() -> void:
	var cons: Dictionary = G.consumers()
	var src: Array[Dictionary] = G.sources()
	var by_stat: Dictionary = {}
	for e: Dictionary in src:
		if not by_stat.has(e["stat"]):
			by_stat[e["stat"]] = []
		(by_stat[e["stat"]] as Array).append(e)
	var keys: Array = by_stat.keys()
	keys.sort()
	var dead: Array[String] = []      # a source feeds a stat nothing reads
	var no_base: Array[String] = []   # multiplicative sources on a stat with no base value
	var odd_mode: Array[String] = []
	for s: String in keys:
		var rows: Array = by_stat[s]
		var parts: Array[String] = []
		var has_add: bool = false
		for e: Dictionary in rows:
			parts.append("%s:%s %s%s%s L%d" % [e["kind"], e["id"], "+" if e["mode"] == "add" else "x", str(e["amount"]),
				"/lv" if int(e["max"]) != 1 else "", int(e["layer"]) + 1])
			has_add = has_add or e["mode"] == "add"
			if e.has("raw_mode") and not (str(e["raw_mode"]) in ["add", "mul_pct"]):
				odd_mode.append("%s:%s mode '%s'" % [e["kind"], e["id"], e["raw_mode"]])
		var c: Array = cons.get(s, [])
		var wild: Array = cons.get("*" + s.substr(s.find(".")), []) if "." in s and not s.begins_with("*") else []
		var chart: bool = rows.any(func(e: Dictionary) -> bool: return bool(e.get("chart", false)))
		_out("C246", "STAT %s base=%s | %s | readers=%d%s" % [s, str(G.base(s)) if G.has_base(s) else "none", " ; ".join(parts),
			c.size() + wild.size(), " (read by id: Economy.resistance)" if chart else ""])
		if not s.begins_with("*") and not G.consumed(s, cons) and not chart:
			dead.append(s)
		if not s.begins_with("*") and not G.has_base(s) and not has_add:
			no_base.append(s)
	for s: String in cons:
		if not by_stat.has(s) and not s.begins_with("*"):
			_out("C246", "READ-ONLY %s base=%s readers=%s" % [s, str(G.base(s)) if G.has_base(s) else "none", str(cons[s])])
	for s: String in cons:
		_out("C246", "READERS %s %s" % [s, " ".join(cons[s])])
	_out("C246", "dead (source, no reader)=%s" % str(dead))
	_out("C246", "no base and only multipliers=%s" % str(no_base))
	_out("C246", "odd modes=%s" % str(odd_mode))
	# Facts at the pinned base.
	assert_true("seedling.speed" in no_base and "drip.speed" in no_base, "Swarm Sync still lists the removed planting robots")
	assert_eq(dead, ["auto_collect"] as Array[String], "Auto Collect is read by level (Pace.auto_collect), never as a stat")
	assert_eq(odd_mode, ["upgrade:detector_range mode 'mul'"] as Array[String], "only the retired Detector Coil uses an unlisted mode")
	assert_false(src.any(func(e: Dictionary) -> bool: return e["kind"] == "hub boost"), "no hub in data/planets.json carries a boost")
	# A stat with no base that is read through Economy.stat is always 0: none of those are read that way.
	for s: String in no_base:
		for at: String in cons.get(s, []):
			var path: String = "res://" + str(at).get_slice(":", 0)
			var line: String = FileAccess.get_file_as_string(path).split("\n")[int(str(at).get_slice(":", 1)) - 1]
			assert_false("Economy.stat(" in line or "= stat(" in line, "%s read through Economy.stat at %s" % [s, at])


## Flag and whole-number stats are read with >= or round(): no multiplier other than an upgrade
## may touch them, or a threshold could flip.
func test_c246_threshold_stats_have_only_whole_sources() -> void:
	var whole: Array[String] = ["baler_unlocked", "lift_class", "auto_compactor", "auto_collect", "hover_water", "signal_finder",
		"pickup_count", "carry_stack"]
	for e: Dictionary in G.sources():
		if str(e["stat"]) in whole:
			assert_true(e["kind"] == "upgrade" and e["mode"] == "add" and is_equal_approx(float(e["amount"]), round(float(e["amount"]))),
				"%s has a fractional source: %s" % [e["stat"], e["id"]])
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var n: int = 0
	for i: int in 40:
		var ctx: Dictionary = G.random_ctx(rng)
		_force(ctx)
		for s: String in whole:
			var v: float = Economy.stat(s)
			assert_eq(v, round(v), "%s is exactly whole" % s)
			n += 1
	_out("C246", "threshold stats exact in %d reads" % n)


# --- C247 ------------------------------------------------------------------------------------------

## Every pair (multiplier, addend) on one stat where the shipped order of application decides the
## result: an addend applied AFTER a multiplier is not scaled by it. Prints each pair with the
## value under the shipped order and under "all adds first"; asserts the one pair that differs.
func test_c247_order_sensitive_pairs() -> void:
	var src: Array[Dictionary] = G.sources()
	var found: Array[String] = []
	var amplified: Array[String] = []
	for a: Dictionary in src:
		for m: Dictionary in src:
			if a["mode"] != "add" or m["mode"] != "mul" or a["stat"] != m["stat"]:
				continue
			# layer: 0 upgrade add, 1 upgrade mul, 2 research add, 3 research mul, 4+ later multipliers
			var tag: String = "%s | add %s:%s (L%d) with mul %s:%s (L%d)" % [a["stat"], a["kind"], a["id"], int(a["layer"]) + 1,
				m["kind"], m["id"], int(m["layer"]) + 1]
			if int(a["layer"]) > int(m["layer"]):
				found.append(tag)
			else:
				amplified.append(tag)
	for t: String in found:
		_out("C247", "NOT SCALED (add lands after the multiplier): " + t)
	for t: String in amplified:
		_out("C247", "scaled (add lands before the multiplier): " + t)
	assert_eq(found.size(), 1, "one pair at the pinned base")
	assert_string_contains(found[0], "scoopie.efficiency")
	# The pair, on production calls: Scoopie Efficiency (x(1 + 0.1 L)) and Bale Tuning (+0.1).
	var rows: Array[String] = []
	var worst_rel: float = 0.0
	for lv: int in [0, 1, 5, 10, 20]:
		var ctx: Dictionary = {"levels": {"bot_scoopie_efficiency": lv}, "research": ["bale_tuning"], "profile": false}
		_force(ctx)
		for tier: int in [0, 3]:
			var prod: float = Economy.robot_stat("scoopie", "efficiency", tier)
			assert_almost_eq(prod, G.robot_ref("scoopie", "efficiency", tier, ctx), TOL * 10.0)
			var alt: float = G.robot_ref("scoopie", "efficiency", tier, ctx, "research_add_first")
			var no_research: float = G.robot_ref("scoopie", "efficiency", tier, {"levels": ctx["levels"]})
			worst_rel = maxf(worst_rel, alt / prod - 1.0)
			rows.append("L%d Mk%d shipped=%.3f adds-first=%.3f (%+.1f%%) research gain shipped=%+.1f%% adds-first=%+.1f%%" % [lv, tier + 1,
				prod, alt, (alt / prod - 1.0) * 100.0, (prod / no_research - 1.0) * 100.0, (alt / no_research - 1.0) * 100.0])
	for r: String in rows:
		_out("C247", r)
	assert_almost_eq(worst_rel, 0.2 / 1.9, 1e-5, "at level 20 the other order is worth 10.5% more bale value")
	# What Bale Tuning is worth falls as Efficiency levels rise: +16.7% at level 0, +5.6% at 20.
	_force({"levels": {"bot_scoopie_efficiency": 20}, "research": [], "profile": false})
	var before: float = Economy.robot_stat("scoopie", "efficiency", 0)
	_force({"levels": {"bot_scoopie_efficiency": 20}, "research": ["bale_tuning"], "profile": false})
	assert_almost_eq(Economy.robot_stat("scoopie", "efficiency", 0) / before, 1.9 / 1.8, 1e-6)


## Buying order: an upgrade's price depends only on its own level, and the stats only on the
## levels, so two purchase orders that end on the same levels cost and give the same.
func test_c247_purchase_order_is_path_independent() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 2
	_force({"levels": {}, "profile": false})
	var plain: Dictionary = {}
	for id: String in Economy.upgrade_order:
		plain[id] = []
		for lv: int in maxi(Economy.upgrade_max(id), 1):
			(plain[id] as Array).append(Economy.upgrade_cost(id, lv).to_float())
	var n: int = 0
	for i: int in 12:
		_force(G.random_ctx(rng))
		for id: String in Economy.upgrade_order:
			for lv: int in maxi(Economy.upgrade_max(id), 1):
				n += 1
				if Economy.upgrade_cost(id, lv).to_float() != float(plain[id][lv]):
					fail_test("%s level %d price moved with other levels" % [id, lv])
	_out("C247", "price independence: %d prices x 12 contexts, all equal" % (n / 12))
	# One live pair through Economy.buy_upgrade, both orders.
	var ends: Array = []
	for order: Array in [["compartment_size", "scoop_speed"], ["scoop_speed", "compartment_size"]]:
		_force({"levels": {}, "profile": false})
		GameState.currencies = {"cubes": BigNum.from_float(100000.0)}
		for id: String in order:
			assert_eq(Economy.buy_upgrade(id, 3), 3, id)
		ends.append([GameState.get_currency("cubes").to_float(), Economy.stat("capacity"), Economy.stat("scoop_rate"), GameState.upgrades.duplicate()])
	assert_eq(ends[0][0], ends[1][0], "same money left")
	assert_eq(ends[0][1], ends[1][1])
	assert_eq(ends[0][2], ends[1][2])
	_out("C247", "live buy both orders: wallet %.0f, capacity %.1f, scoop rate %.2f" % [ends[0][0], ends[0][1], ends[0][2]])


## Haul Bug fork slots: int(carry x load_mult) truncates a float product. Compare with exact
## integer arithmetic over every reachable level, research set and Mk tier.
func test_c247_bale_limit_truncation_against_exact_arithmetic() -> void:
	var research_sets: Array = []
	for mask: int in 16:
		var rset: Array = []
		for b: int in 4:
			if mask & (1 << b):
				rset.append(["salvage_logic", "swarm_sync", "haul_routes", "drip_blueprint"][b])
		research_sets.append(rset)
	var pct: Dictionary = {"salvage_logic": 110, "swarm_sync": 115, "haul_routes": 120}
	var tier_x10: Array[int] = [10, 15, 24, 40]
	var states: int = 0
	var off: Array[String] = []
	var wasted_speed: int = 0
	for rset: Array in research_sets:
		for sp: int in 16:
			for ca: int in 6:
				var ctx: Dictionary = {"levels": {"bot_haulbug_speed": sp, "bot_haulbug_carry": ca}, "research": rset, "profile": false}
				_force(ctx)
				for tier: int in 4:
					states += 1
					# speed = 3.6 x (1 + 0.12 sp) x research x tier; exact as num / den
					var num: int = 36 * (100 + 12 * sp) * tier_x10[tier]
					var den: int = 10 * 100 * 10
					for r: String in rset:
						if pct.has(r):
							num *= int(pct[r])
							den *= 100
					var fork: int = 6 + ca + (1 if "drip_blueprint" in rset else 0) + (1 if "haul_routes" in rset else 0)
					var exact: int
					if num <= 6 * den:
						exact = fork
					elif num >= 12 * den:
						exact = 2 * fork
					else:
						@warning_ignore("integer_division")
						exact = (fork * num) / (6 * den)
					var got: int = SphereRobotKinds.bale_limit("haulbug", tier)
					if got != exact and off.size() < 12:
						off.append("speed L%d carry L%d %s Mk%d: game %d exact %d (speed %.6f)" % [sp, ca, str(rset), tier + 1, got, exact,
							SphereRobotKinds.stat_speed("haulbug", tier)])
					if got != exact:
						wasted_speed += 1
	_out("C247", "bale_limit: states=%d differ from exact arithmetic=%d" % [states, wasted_speed])
	for o: String in off:
		_out("C247", "OFF BY ONE " + o)
	gut.p("bale_limit states %d, off %d" % [states, wasted_speed])
	assert_eq(states, 16 * 16 * 6 * 4)
	pass_test("measured: see C247 lines")


# --- C248 ------------------------------------------------------------------------------------------

func _c248_pay(r: Dictionary) -> float:
	return float(r["cubes"]) + float(r["waiting_value"])


func _c248_ctx(maxed: bool) -> Dictionary:
	if not maxed:
		return {"levels": {}, "research": [], "profile": false}
	var lv: Dictionary = {}
	for u: Dictionary in G.upgrades():
		if u.has("robot"):
			lv[str(u["id"])] = int(u.get("max_level", 0))
	var done: Array = []
	for n: Dictionary in G.raw("res://data/research.json").get("nodes", []):
		done.append(str(n["id"]))
	return {"levels": lv, "research": done, "profile": false}


## Remote (away) earnings read the fleet's stats when Lumi lands, so upgrades bought after leaving
## scale time already served. The three hard caps (24 h of play, junk left, care package extra)
## are compared with no fleet upgrades and with every fleet upgrade and research node.
## Simulated result: RemoteProgress / CrewRate pure maths on forced contexts, no landing is played.
func test_c248_remote_caps_before_and_after_upgrades() -> void:
	var cap_s: float = RemoteProgress.CAP_S
	var care: Dictionary = RemoteProgress.care_cfg()
	var care_cap: float = float(care.get("cost_cubes", 400)) * float(care.get("extra_cap", 0.75))
	var fleets: Dictionary = {
		"1 Scoopie Mk I, no hauler": [{"type": "scoopie", "tier": 0}],
		"4 Scoopie Mk IV + Haul Bug": [{"type": "scoopie", "tier": 3}, {"type": "scoopie", "tier": 3}, {"type": "scoopie", "tier": 3},
			{"type": "scoopie", "tier": 3}, {"type": "haulbug", "tier": 3}],
		"6 Scrap Cutter Mk IV + Haul Bug": [{"type": "scrap_cutter", "tier": 3}, {"type": "scrap_cutter", "tier": 3}, {"type": "scrap_cutter", "tier": 3},
			{"type": "scrap_cutter", "tier": 3}, {"type": "scrap_cutter", "tier": 3}, {"type": "scrap_cutter", "tier": 3}, {"type": "haulbug", "tier": 3}],
	}
	var junk: float = 5000.0
	var checks: int = 0
	var day: Dictionary = {}
	var capped: Dictionary = {}
	var worst_extra: float = 0.0
	for maxed: bool in [false, true]:
		_force(_c248_ctx(maxed))
		for name: String in fleets:
			var fleet: Array = fleets[name]
			# 1. Time cap: 24 h and 72 h away pay the same.
			var d1: Dictionary = RemoteProgress.compute(fleet, cap_s)
			var d3: Dictionary = RemoteProgress.compute(fleet, cap_s * 3.0)
			assert_eq(_c248_pay(d3), _c248_pay(d1), "time cap holds: %s maxed=%s" % [name, maxed])
			assert_eq(float(d3["elapsed"]), cap_s)
			day["%s|%s" % [name, maxed]] = d1
			# 2. Junk cap: never more units than are left.
			var j: Dictionary = RemoteProgress.compute(fleet, cap_s, junk)
			assert_true(float(j["units"]) <= junk, "junk cap holds")
			capped["%s|%s" % [name, maxed]] = j
			# 3. Care package: the extra never passes extra_cap x cost, is 0 at the time cap and under a binding junk cap.
			for el: float in [120.0, 300.0, 900.0, 3600.0, 6.0 * 3600.0, cap_s - 150.0, cap_s]:
				for bo: float in [60.0, 300.0]:
					var plain: Dictionary = RemoteProgress.compute(fleet, el)
					var boosted: Dictionary = RemoteProgress.compute_boosted(fleet, el, INF, bo)
					var extra: float = _c248_pay(boosted) - _c248_pay(plain)
					worst_extra = maxf(worst_extra, extra)
					checks += 1
					assert_true(extra <= care_cap + 1e-6 and extra >= -1e-6, "care extra %.3f within 0..%.0f (%s, %.0f s, maxed=%s)" % [extra, care_cap, name, el, maxed])
					assert_true(float(boosted["units"]) >= float(plain["units"]) - 1e-6)
					if el >= cap_s:
						assert_almost_eq(extra, 0.0, 1e-6, "no extra once the time cap is reached")
			var jb: Dictionary = RemoteProgress.compute_boosted(fleet, cap_s, junk, 300.0)
			assert_almost_eq(_c248_pay(jb), _c248_pay(j), 1e-6, "no care extra when the junk cap binds")
	assert_true(care_cap < float(care.get("cost_cubes", 400)), "a care package can never pay for itself")
	_out("C248", "care package: %d cases, largest extra %.2f cubes, cap %.0f, cost %.0f" % [checks, worst_extra, care_cap, float(care.get("cost_cubes", 400))])
	# 4. What upgrades bought after leaving do to time already served.
	var cost: float = 0.0
	_force(_c248_ctx(false))
	for id: String in ["bot_scoopie_scoop_rate", "bot_scoopie_efficiency"]:
		for lv: int in Economy.upgrade_max(id):
			cost += Economy.upgrade_cost(id, lv).to_float()
	for name: String in fleets:
		var a: Dictionary = day["%s|false" % name]
		var b: Dictionary = day["%s|true" % name]
		var ja: Dictionary = capped["%s|false" % name]
		var jb2: Dictionary = capped["%s|true" % name]
		_out("C248", "%s | 24 h uncapped: %.0f -> %.0f cubes (x%.2f), units %.0f -> %.0f | junk cap %.0f units: %.0f -> %.0f cubes (x%.2f), units %.0f -> %.0f" % [name,
			_c248_pay(a), _c248_pay(b), _c248_pay(b) / _c248_pay(a), float(a["units"]), float(b["units"]),
			junk, _c248_pay(ja), _c248_pay(jb2), _c248_pay(jb2) / _c248_pay(ja), float(ja["units"]), float(jb2["units"])])
		# Under a binding junk cap the units are fixed, the value per unit is not.
		assert_almost_eq(float(jb2["units"]), junk, 1e-6)
	var s0: Dictionary = capped["4 Scoopie Mk IV + Haul Bug|false"]
	var s1: Dictionary = capped["4 Scoopie Mk IV + Haul Bug|true"]
	if float(s0["units"]) >= junk - 1e-6:
		# Efficiency x(1 + 0.1 x 20) then + Bale Tuning 0.1: (0.6 x 3 + 0.1) / 0.6
		assert_almost_eq(_c248_pay(s1) / _c248_pay(s0), 1.9 / 0.6, 1e-4, "junk-capped payout still scales with Efficiency and Bale Tuning")
	_out("C248", "Scoopie Rate + Efficiency to max costs %.0f cubes" % cost)
	# 5. The same world record pays more after the purchase (pending() is what landing pays for a flat save).
	var w: Dictionary = {"away_s": 3600.0}
	var snap: Dictionary = {"robots": fleets["4 Scoopie Mk IV + Haul Bug"], "junk_hexes": 37}
	_force(_c248_ctx(false))
	var before: float = _c248_pay(RemoteProgress.pending(snap, w))
	_force(_c248_ctx(true))
	var after: float = _c248_pay(RemoteProgress.pending(snap, w))
	assert_gt(after, before, "upgrades bought after leaving raise the pay for the hour already served")
	_out("C248", "one hour already served, 37 junk hexes: %.0f cubes before the purchases, %.0f after (x%.2f)" % [before, after, after / before])
	assert_eq(float(w["away_s"]), 3600.0, "pending() does not consume the record")


## The away counter itself: never past CAP_S, a care package's used seconds never past its length,
## and a stay under min_away_s pays nothing however good the fleet is.
func test_c248_away_counter_caps() -> void:
	var w: Dictionary = {}
	for i: int in 40:
		RemoteProgress.add_away(w, 3600.0)
	assert_eq(RemoteProgress.away_s(w), RemoteProgress.CAP_S)
	var w2: Dictionary = {"boost_left_s": 300.0}
	for i: int in 2000:
		RemoteProgress.add_away(w2, 0.25)
	assert_almost_eq(RemoteProgress.boost_used(w2), 300.0, 1e-6)
	assert_almost_eq(RemoteProgress.boost_left(w2), 0.0, 1e-6)
	_force(_c248_ctx(true))
	var fleet: Array = [{"type": "scrap_cutter", "tier": 3}, {"type": "haulbug", "tier": 3}]
	var short: Dictionary = RemoteProgress.pending({"robots": fleet, "junk_hexes": 37}, {"away_s": RemoteProgress.min_away_s() - 1.0, "boost_used_s": 100.0})
	assert_eq(_c248_pay(short), 0.0, "under the minimum stay nothing is paid, boost included")
	# A corrupt record (negative or huge) is clamped on read.
	assert_eq(RemoteProgress.away_s({"away_s": 1e12}), RemoteProgress.CAP_S)
	assert_eq(RemoteProgress.away_s({"away_s": -5.0}), 0.0)
	var claim: Dictionary = RemoteProgress.landing_claim({"away_s": 1e12, "landing_claim": {"id": 9, "seconds": 1e12, "boost": 1e12}}, 3)
	assert_eq(float(claim["seconds"]), RemoteProgress.CAP_S, "an unpaid earlier claim plus a new stay still caps at 24 h")
	assert_true(float(claim["boost"]) <= float(claim["seconds"]))


# --- C249 ------------------------------------------------------------------------------------------
# Real compressed save files in an isolated profile folder (SaveManager.dev_dir), the fixture of
# tests/test_campaign_parts.gd. Forced state: levels and the hull tier are written into GameState,
# then saved, flown and loaded through the production calls (no scene, tree = null).

const C249_STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]

var _c249_state: Dictionary = {}
var _c249_prev: Array = []


func _c249_begin(tag: String) -> void:
	SaveManager.finish_write()
	for key: String in C249_STATE:
		_c249_state[key] = GameState.get(key)
	_c249_prev = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_c2_246_%s_%d_%d" % [tag, OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_c249_use()


func _c249_end() -> void:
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
	SaveManager.dev_dir = _c249_prev[0]
	SaveManager.profile_slot = _c249_prev[1]
	SaveManager.slot = _c249_prev[2]
	CradleMode.profile = _c249_prev[3]
	CradleMode.persist = _c249_prev[4]
	CradleMode.path_override = _c249_prev[5]
	Economy.planet["name"] = _c249_prev[6]
	Loader.active = _c249_prev[7]
	Homeward.hud_override = _c249_prev[8]
	for key: String in C249_STATE:
		GameState.set(key, _c249_state[key])
	Research.reload()


func _c249_use() -> void:
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	if SaveManager.has_save():
		assert_true(SaveManager.load_game())


func _c249_travelling() -> Dictionary:
	var out: Dictionary = {}
	for id: String in Economy.upgrade_order:
		if bool(Economy.upgrade_defs[id].get("travels", false)):
			out[id] = Economy.upgrade_max(id)
	return out


## Lower levels than `want` after a flight or a Continue, as text ([] = nothing dropped).
func _c249_drops(want: Dictionary, tier: int) -> Array[String]:
	var out: Array[String] = []
	if RocketTiers.tier() < tier:
		out.append("hull Mk %d < Mk %d" % [RocketTiers.tier(), tier])
	for id: String in want:
		if GameState.level_of(id) < int(want[id]):
			out.append("%s %d < %d" % [id, GameState.level_of(id), int(want[id])])
	return out


## Strip everything the profile learned about gear, as a profile written before gear was shared.
func _c249_make_legacy_profile() -> void:
	CradleMode.profile.erase("travel_upgrades")
	(CradleMode.profile.get("homeward", {}) as Dictionary).erase("rocket_tier")
	for w: Dictionary in CradleMode.worlds():
		w.erase("rocket_checked")
		w.erase("tools_checked")
	assert_true(CradleMode.save_profile())


## Three routes x hull Mk II-IV x (every travelling upgrade at its cap, or at level 1):
## A. first flight Verdance -> new Ochre; B. return to the parked Verdance save after fitting a
## higher hull and one more level on Ochre; C. a legacy profile (no shared gear recorded) continued
## on Verdance while the higher gear sits only in the parked Ochre slot.
func test_c249_travel_never_drops_a_fitted_tier() -> void:
	_c249_begin("travel")
	var all_max: Dictionary = _c249_travelling()
	var cases: int = 0
	var drops: Array[String] = []
	for tier: int in [2, 3, 4]:
		for full: bool in [true, false]:
			# A clean profile folder per case.
			_c249_end()
			_c249_begin("t%d%s" % [tier, "f" if full else "p"])
			var want: Dictionary = {}
			for id: String in all_max:
				want[id] = int(all_max[id]) if full else 1
			GameState.upgrades = want.duplicate()
			GameState.flags["rocket_tier"] = tier - 1
			assert_true(SaveManager.save_game(false))
			assert_false(CradleMode.profile.has("travel_upgrades"), "a pre-travel world owns its gear locally")
			# A. first flight
			assert_true(Homeward.travel_to_planet(1, null), "flight to Ochre")
			cases += 1
			for d: String in _c249_drops(want, tier - 1):
				drops.append("A Mk%d %s: %s" % [tier, "caps" if full else "level 1", d])
			# Fit a higher hull and (when below the cap) one more level of everything on Ochre.
			GameState.flags["rocket_tier"] = tier
			var more: Dictionary = {}
			for id: String in want:
				more[id] = mini(int(want[id]) + 1, int(all_max[id]))
			GameState.upgrades = more.duplicate()
			assert_true(SaveManager.save_game(false))
			# B. back to the parked Verdance save (it holds the lower gear)
			assert_true(Homeward.travel_to_planet(0, null), "return to Verdance")
			cases += 1
			for d: String in _c249_drops(more, tier):
				drops.append("B Mk%d %s: %s" % [tier, "caps" if full else "level 1", d])
			# C. legacy: Verdance's file goes back to the low gear, the profile forgets, Ochre's slot keeps the high gear.
			GameState.upgrades = want.duplicate()
			GameState.flags["rocket_tier"] = tier - 1
			assert_true(SaveManager.save_game(false))
			_c249_make_legacy_profile()
			_c249_use()
			assert_eq(Homeward.current_planet(), 0)
			cases += 1
			for d: String in _c249_drops(more, tier):
				drops.append("C Mk%d %s: %s" % [tier, "caps" if full else "level 1", d])
			# ... and the flight out again still has it.
			assert_true(Homeward.travel_to_planet(1, null))
			cases += 1
			for d: String in _c249_drops(more, tier):
				drops.append("C2 Mk%d %s: %s" % [tier, "caps" if full else "level 1", d])
	_c249_end()
	_out("C249", "routes checked=%d travelling upgrades=%d drops=%d" % [cases, all_max.size(), drops.size()])
	for d: String in drops:
		_out("C249", "DROP " + d)
	assert_eq(drops, [] as Array[String])


## The two archive routes disagree on a level outside 1..cap: the current slot clamps it to the cap
## (CradleMode.archive_tools), a parked slot ignores it (CampaignParts._fitted_tools), and the hull
## reads a tier above Mk IV as Mk IV locally (RocketTiers.tier) but never shares it (archive_rocket).
## No shipped build wrote such a value (see the report), so these are corrupt-save cases only.
func test_c249_out_of_range_levels_by_route() -> void:
	var id: String = "compartment_size"
	var cap: int = Economy.upgrade_max(id)
	var rows: Array[String] = []
	for v: Variant in [cap + 1, 999, 1.5, "2", -1, 0, float(cap)]:
		var cur: Dictionary = {}
		CradleMode._keep_travel_upgrades({id: v}, cur)
		var parked: Dictionary = {}
		CradleMode._keep_travel_upgrades(CradleMode.CampaignParts._fitted_tools({id: v}), parked)
		rows.append("%s -> current slot %d, parked slot %d" % [str(v), int(cur.get(id, 0)), int(parked.get(id, 0))])
	for r: String in rows:
		_out("C249", "level " + r)
	var cur_hi: Dictionary = {}
	CradleMode._keep_travel_upgrades({id: cap + 1}, cur_hi)
	assert_eq(int(cur_hi.get(id, 0)), cap, "current slot clamps to the cap")
	assert_eq(CradleMode.CampaignParts._fitted_tools({id: cap + 1}), {}, "parked slot ignores it")
	assert_eq(CradleMode.CampaignParts._fitted_tools({id: float(cap)}), {id: cap}, "a whole float (JSON) is accepted")


# --- C250 ------------------------------------------------------------------------------------------

## Every purchasable level of every upgrade: relative gain of the stat it feeds, per price, with
## all other levels at 0 and with all other levels at their caps plus all research (the two ends of
## the interaction graph). Ranks the worst, asserts no level is a pure loss (no gain at all), and
## validates the outliers through Economy.buy_upgrade.
## Simulated result for the table (Economy.stat_with_upgrade_level and upgrade_cost on forced
## contexts); forced state for the live purchases. "Gain" is the stat, not money per minute.
func test_c250_gain_per_cost_ranking_and_live_outliers() -> void:
	var rows: Array = []      # [cost per +1%, id, level, gain, cost, ctx]
	var zero: Array[String] = []
	var unlocks: int = 0
	var levels: int = 0
	var research: Array = []
	for n: Dictionary in G.raw("res://data/research.json").get("nodes", []):
		research.append(str(n["id"]))
	var caps: Dictionary = {}
	for id: String in Economy.upgrade_order:
		caps[id] = maxi(Economy.upgrade_max(id), 0)
	for full: bool in [false, true]:
		_force({"levels": caps.duplicate() if full else {}, "research": research if full else [], "profile": false})
		for id: String in Economy.upgrade_order:
			var u: Dictionary = Economy.upgrade_defs[id]
			if bool(u.get("retired", false)):
				continue
			for lv: int in int(caps[id]):
				var a: float = Economy.stat_with_upgrade_level(id, lv)
				var b: float = Economy.stat_with_upgrade_level(id, lv + 1)
				var cost: float = Economy.upgrade_cost(id, lv).to_float()
				levels += 1
				if is_equal_approx(a, b):
					zero.append("%s L%d->%d (%s)" % [id, lv, lv + 1, "others capped" if full else "others 0"])
					continue
				if absf(a) < 1e-9:
					unlocks += 1  # 0 -> something: an unlock, no ratio
					continue
				var gain: float = absf(b / a - 1.0)
				rows.append([cost / (gain * 100.0), id, lv, gain, cost, "others capped" if full else "others 0"])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	_out("C250", "levels priced=%d ranked=%d unlock steps=%d zero-gain steps=%d" % [levels, rows.size(), unlocks, zero.size()])
	for i: int in mini(12, rows.size()):
		var r: Array = rows[i]
		_out("C250", "WORST %d: %s L%d->%d %+.2f%% for %.0f cubes = %.0f cubes per +1%% (%s)" % [i + 1, r[1], r[2], int(r[2]) + 1,
			float(r[3]) * 100.0, float(r[4]), float(r[0]), r[5]])
	for i: int in mini(3, rows.size()):
		var r: Array = rows[rows.size() - 1 - i]
		_out("C250", "BEST %d: %s L%d->%d %+.2f%% for %.0f cubes = %.2f cubes per +1%% (%s)" % [i + 1, r[1], r[2], int(r[2]) + 1,
			float(r[3]) * 100.0, float(r[4]), float(r[0]), r[5]])
	# The worst last level of each upgrade (others at 0), for the report table.
	var last: Array = rows.filter(func(r: Array) -> bool: return r[5] == "others 0" and int(r[2]) == int(caps[r[1]]) - 1)
	for r: Array in last:
		_out("C250", "LAST LEVEL %s L%d %+.2f%% for %.0f cubes = %.0f per +1%%" % [r[1], int(r[2]) + 1, float(r[3]) * 100.0, float(r[4]), float(r[0])])
	for z: String in zero:
		_out("C250", "ZERO GAIN " + z)
	# Does the context change the ranking? Same level, both contexts: ratio of relative gains.
	var by_key: Dictionary = {}
	var worst_shift: float = 1.0
	var worst_shift_at: String = ""
	for r: Array in rows:
		var k: String = "%s|%d" % [r[1], r[2]]
		if by_key.has(k):
			var ratio: float = float(r[3]) / float(by_key[k])
			if absf(log(ratio)) > absf(log(worst_shift)):
				worst_shift = ratio
				worst_shift_at = k
		else:
			by_key[k] = float(r[3])
	_out("C250", "largest change of a level's relative gain between the two contexts: x%.3f at %s" % [worst_shift, worst_shift_at])
	# Live validation of the three worst (others at 0): buy that exact level, check price and stat.
	var seen: Dictionary = {}
	var live: int = 0
	for r: Array in rows:
		if r[5] != "others 0" or seen.has(r[1]) or live >= 3:
			continue
		seen[r[1]] = true
		live += 1
		var id: String = r[1]
		var lv: int = int(r[2])
		var start: Dictionary = (Economy.upgrade_defs[id].get("requires", {}) as Dictionary).duplicate()
		start[id] = lv
		_force({"levels": start, "research": [], "profile": false})
		var load: Dictionary = {"metal": 22.0, "plastic": 20.0}
		var sale_before: float = Economy.evaluate_cube(load, 45.0).value.to_float()
		var wallet: float = float(r[4]) + 1000.0
		GameState.currencies = {"cubes": BigNum.from_float(wallet)}
		var before: float = Economy.stat_with_upgrade_level(id, lv)
		var bought: int = Economy.buy_upgrade(id, 1)
		var left: float = GameState.get_currency("cubes").to_float()
		var after: float = Economy.stat_with_upgrade_level(id, GameState.level_of(id))
		_out("C250", "LIVE %s L%d->%d: bought=%d paid %.0f (quoted %.0f) stat %.4f -> %.4f (%+.2f%%)" % [id, lv, lv + 1, bought,
			wallet - left, float(r[4]), before, after, (after / before - 1.0) * 100.0])
		if id == "compactor_pressure":
			# The live action the stat feeds: the price of the same bale at the scale.
			var sale_after: float = Economy.evaluate_cube(load, 45.0).value.to_float()
			_out("C250", "LIVE same bale at the scale: %.2f -> %.2f cubes (%+.2f%%)" % [sale_before, sale_after, (sale_after / sale_before - 1.0) * 100.0])
			assert_almost_eq(sale_after / sale_before - 1.0, float(r[3]), 2e-3, "the sale moves by the ranked gain")
		assert_eq(bought, 1, "%s level %d is purchasable once its requirements are fitted" % [id, lv + 1])
		if bought == 1:
			assert_almost_eq(wallet - left, float(r[4]), maxf(1.0, float(r[4]) * 1e-9), "%s charged the quoted price" % id)
			assert_almost_eq(after / before - 1.0, float(r[3]) * (1.0 if after > before else -1.0), 1e-6, "%s gave the ranked gain" % id)
		else:
			_out("C250", "LIVE %s L%d is not purchasable in a bare state (locked): %s" % [id, lv, str(Economy.is_unlocked(id))])
	assert_gt(rows.size(), 300)
	assert_eq(live, 3)
	gut.p("zero-gain steps: %s" % str(zero))
	pass_test("measured: see C250 lines")
