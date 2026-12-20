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
