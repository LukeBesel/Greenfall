extends Node
## Data-driven economy: loads tool/upgrade/junk data, computes stats, costs and cube values.
## Pure functions where possible so tests and the balance simulator can call them directly.

var junk_types: Dictionary = {}  # id -> Dictionary
var junk_ids: Array[String] = []
var upgrade_defs: Dictionary = {}  # id -> Dictionary
var upgrade_order: Array[String] = []
var patch_base: Dictionary = {}
var cube_rules: Dictionary = {}
var loose_mult: float = 1.0  # what a loose load makes of its material (data/patch.json, dump)
var planet: Dictionary = {}
var landmarks: Array = []
var landmark_scenery: PackedStringArray = PackedStringArray()  # data/junk.json: landmarks that stay on clean ground
## Wilderness biome junk sets (data/junk.json "biomes"), keyed by PlanetData biome name.
var biome_sets: Dictionary = {}
var parts: Dictionary = {}
var robots: Dictionary = {}  # type id -> def
var robot_order: Array[String] = []
var robot_tiers: Array = []
var robot_cfg: Dictionary = {}


func _ready() -> void:
	load_data()


static func read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing data file: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed
	push_error("Bad JSON in %s" % path)
	return {}


func load_data() -> void:
	junk_types.clear()
	junk_ids.clear()
	var jd: Dictionary = read_json("res://data/junk.json")
	landmarks = jd.get("landmarks", [])
	landmark_scenery = PackedStringArray(jd.get("landmark_scenery", []))
	biome_sets = jd.get("biomes", {})
	for t: Dictionary in jd.get("types", []):
		junk_types[t["id"]] = t
		junk_ids.append(t["id"])
	upgrade_defs.clear()
	upgrade_order.clear()
	for u: Dictionary in read_json("res://data/upgrades.json").get("upgrades", []):
		upgrade_defs[u["id"]] = u
		upgrade_order.append(u["id"])
	var pd: Dictionary = read_json("res://data/patch.json")
	patch_base = pd.get("stats", {})
	cube_rules = pd.get("cube", {})
	loose_mult = float((pd.get("dump", {}) as Dictionary).get("mult", 1.0))
	planet = read_json("res://data/planet.json")
	parts = read_json("res://data/parts.json")
	robot_cfg = read_json("res://data/robots.json")
	robots.clear()
	robot_order.clear()
	robot_tiers = robot_cfg.get("tiers", [])
	for r: Dictionary in robot_cfg.get("types", []):
		robots[r["id"]] = r
		robot_order.append(r["id"])
		# Fleet upgrades become ordinary upgrades on the "bots" tab with stat "<type>.<stat>".
		for u: Dictionary in r.get("upgrades", []):
			var uid: String = "bot_%s_%s" % [r["id"], u["stat"]]
			var d: Dictionary = u.duplicate()
			d["id"] = uid
			d["tab"] = "bots"
			d["robot"] = r["id"]
			d["robot_name"] = str(r["name"])
			d["part_name"] = str(u["name"])
			_word_robot_upgrade(d)
			d["stat"] = "%s.%s" % [r["id"], u["stat"]]
			d["icon"] = "speed"
			upgrade_defs[uid] = d
			upgrade_order.append(uid)
	_index_upgrades()


## Two texts in one, so they don't follow a change of language by themselves.
func _word_robot_upgrade(d: Dictionary) -> void:
	d["name"] = "%s: %s" % [tr(str(d["robot_name"])), tr(str(d["part_name"]))]
	d["desc"] = tr("Every %s you have.") % tr(str(d["robot_name"]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for d: Dictionary in upgrade_defs.values():
			if d.has("robot_name"):
				_word_robot_upgrade(d)


## [health] stat id -> upgrade ids in upgrade_order order, so stat() doesn't scan every upgrade
## (robots call it each physics frame). Rebuilt whenever the tables are loaded.
var _by_stat: Dictionary = {}


func _index_upgrades() -> void:
	_by_stat.clear()
	for uid: String in upgrade_order:
		var sid: String = str(upgrade_defs[uid]["stat"])
		if not _by_stat.has(sid):
			_by_stat[sid] = [] as Array[String]
		(_by_stat[sid] as Array[String]).append(uid)


# --- Stats --------------------------------------------------------------------

## Effective value of a stat given the current upgrade levels (or an override map).
func stat(stat_id: String, levels: Variant = null) -> float:
	var lv: Dictionary = levels if levels is Dictionary else GameState.upgrades
	var value: float = base_stat(stat_id)
	var mul: float = 1.0
	if _by_stat.is_empty() and not upgrade_order.is_empty():  # [health] tables filled by hand (tests)
		_index_upgrades()
	for uid: String in _by_stat.get(stat_id, []):
		var u: Dictionary = upgrade_defs[uid]
		var level: int = int(lv.get(uid, 0))
		if level <= 0:
			continue
		if u["mode"] == "add":
			value += float(u["amount"]) * level
		else:
			mul *= 1.0 + float(u["amount"]) * level
	# Research bonuses (systems/research.gd) apply on top of upgrades.
	# The worn design's small buff (systems/designs.gd) last.  [skins]  Heirlooms/world mods/decor charm  [late]
	return HubPlan.stat_mod(stat_id, Designs.apply(stat_id, CradleMode.stat_mod(stat_id, Research.stat_mod(stat_id, value * mul))))  # [v6hubs] woken hubs' boosts (data/planets.json hubs[].boosts)


## Base value of a stat before upgrades: Patch stats come from data/patch.json, dotted robot
## stats ("<type>.<stat>") from data/robots.json (Mk I, before tier and rarity multipliers).
func base_stat(stat_id: String) -> float:
	if "." in stat_id:
		var parts_id: PackedStringArray = stat_id.split(".")
		return float(robots.get(parts_id[0], {}).get("stats", {}).get(parts_id[1], 0.0))
	return float(patch_base.get(stat_id, 0.0))


## Where a stat comes from: [{source, text}], for the "no hidden multipliers" tooltip.
func stat_breakdown(stat_id: String) -> Array[Dictionary]:
	var base_label: String = tr("Base (Mk I, before tier and part rarity)") if "." in stat_id else tr("Base value")
	var out: Array[Dictionary] = [{"source": base_label, "text": _fmt_stat(base_stat(stat_id))}]
	for uid: String in upgrade_order:
		var u: Dictionary = upgrade_defs[uid]
		var level: int = GameState.level_of(uid)
		if u["stat"] != stat_id or level <= 0:
			continue
		if u["mode"] == "add":
			out.append({"source": tr("%s Lv %d") % [tr(str(u["name"])), level], "text": "+" + _fmt_stat(float(u["amount"]) * level)})
		else:
			out.append({"source": tr("%s Lv %d") % [tr(str(u["name"])), level], "text": "x%.2f" % (1.0 + float(u["amount"]) * level)})
	out.append_array(Research.breakdown(stat_id))
	out.append_array(Designs.breakdown(stat_id))  # [skins]
	out.append_array(HubPlan.breakdown(stat_id))  # [v6hubs]
	return out


func _fmt_stat(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return str(int(round(v)))
	return "%.2f" % v


# --- Upgrades -----------------------------------------------------------------

func upgrade_max(id: String) -> int:
	return int(upgrade_defs[id].get("max_level", -1))


func is_maxed(id: String) -> bool:
	var m: int = upgrade_max(id)
	return m >= 0 and GameState.level_of(id) >= m


## Fraction of incoming heat or cold blocked by the fitted equipment.
func resistance(id: String, level: int = -1) -> float:
	var lv: int = GameState.level_of(id) if level < 0 else level
	if lv <= 0:
		return 0.0
	var tiers: Array = upgrade_defs.get(id, {}).get("chart_levels", [])
	if tiers.is_empty():
		return 0.0
	return clampf(float(tiers[mini(lv, tiers.size()) - 1].get("resistance", 0.0)), 0.0, 1.0)


## Each level of travel gear opens from its destination's chart, before buying the
## drive. Already visited worlds remain eligible on older saves with partial charts.
func _chart_lock(u: Dictionary, level: int) -> String:
	var gates: Array = u["chart_levels"]
	if level >= gates.size():
		return ""
	var gate: Dictionary = gates[level]
	var k: int = Homeward.planet_index(str(gate["planet"]))
	var wi: int = Homeward.world_of(k)
	if k < 1 or not Homeward.planet_open(k) or (
			wi < 0 and Homeward.current_planet() < k and not Homeward.charted(k, Homeward.pct_list())):
		return tr("Chart %s") % Homeward.planet_name(k)
	if gate.get("wake", false):
		var stats: Dictionary = GameState.stats if k == Homeward.current_planet() else (
				CradleMode.worlds()[wi].get("stats", {}) if wi >= 0 else {})
		if int(stats.get("hubs_woken", 0)) < 1:
			return tr("Wake a base on %s") % Homeward.planet_name(k)
	return ""


## The Lumi level that the next level of a tool waits for, 0 when nothing holds it ("lumi_levels" in
## data/upgrades.json: from this tool level on, this Lumi level). The best level Lumi has reached on
## any planet counts, and what is bought stays bought.
func lumi_level_for(id: String, next_level: int) -> int:
	var out: int = 0
	for gate: Array in upgrade_defs[id].get("lumi_levels", []):
		if next_level >= int(gate[0]):
			out = maxi(out, int(gate[1]))
	return out


func _lumi_locked(id: String, next_level: int) -> bool:
	var needed: int = lumi_level_for(id, next_level)
	return needed > 0 and next_level <= upgrade_max(id) and LumiLevel.best() < needed


## The tools (their names) with levels that open when Lumi reaches `lumi_level`.
func opened_by(lumi_level: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in upgrade_order:
		for gate: Array in upgrade_defs[id].get("lumi_levels", []):
			if int(gate[1]) == lumi_level and not is_maxed(id):
				out.append(tr(str(upgrade_defs[id]["name"])))
	return out


## The workbench counter and Buy Max can include only levels open on this route.
func available_levels(id: String) -> int:
	if _automation_locked(id):
		return GameState.level_of(id)
	var u: Dictionary = upgrade_defs[id]
	var cap: int = upgrade_max(id)
	var lv: int = GameState.level_of(id)
	if u.has("lumi_levels"):
		while lv < cap and not _lumi_locked(id, lv + 1):
			lv += 1
		return lv
	if not u.has("chart_levels"):
		return cap
	while lv < cap and _chart_lock(u, lv) == "":
		lv += 1
	return lv


# Unlock on landing, not when the chart or the 15% gate first opens.
# The visited world stays in the profile when Lumi returns to Verdance.
func field_automation_open() -> bool:
	return Homeward.current_planet() != 0 or Homeward.world_of(1) >= 0


func _automation_locked(id: String) -> bool:
	return id in ["magnet_arm", "auto_compactor", "auto_collect"] and not field_automation_open()


## Field automation stays off the lists until Ochre is within reach: its chart is open, or Verdance
## is clean enough to leave. One already fitted always shows.
func upgrade_hidden(id: String) -> bool:
	return _automation_locked(id) and GameState.level_of(id) == 0 \
		and not Homeward.unlocked(1) and not Homeward.leave_ready(0)


func is_unlocked(id: String) -> bool:
	if _automation_locked(id):
		return false
	var u: Dictionary = upgrade_defs[id]
	if u.get("retired", false):
		return false
	if u.has("chart_levels") and _chart_lock(u, GameState.level_of(id)) != "":
		return false
	if _lumi_locked(id, GameState.level_of(id) + 1):
		return false
	# [camp] Machine upgrades (Belt Drive, Baler Hydraulics, Recycler Yield) need their machine
	# built first: they used to sell with nothing in the yard to show for it.
	var sid: String = str(upgrade_defs[id].get("requires_station", ""))
	if sid != "" and not Stations.built_in_state(sid):
		return false
	var req: Dictionary = u.get("requires", {})
	for rid: String in req:
		if GameState.level_of(rid) < int(req[rid]):
			return false
	# [pace] Late upgrades (automation) can also wait for research or a base level.
	var rr: String = str(u.get("requires_research", ""))
	if rr != "" and not Research.has(rr):
		return false
	var mb: int = int(u.get("min_base_level", 0))
	if mb > 0 and int(GameState.world.get("hub_level", 1)) < mb and Frontiers.bases_at_level(mb) == 0:
		return false
	return true


## [pace] Why an upgrade is locked, for the workbench ("" when unlocked).
func lock_reason(id: String) -> String:
	if _automation_locked(id):
		return tr("Land on Ochre")
	var u: Dictionary = upgrade_defs[id]
	if u.has("chart_levels"):
		var why: String = _chart_lock(u, GameState.level_of(id))
		if why != "":
			return why
	var req: Dictionary = u.get("requires", {})
	for rid: String in req:
		if GameState.level_of(rid) < int(req[rid]) and upgrade_defs.has(rid):
			return tr("Needs %s Lv %d") % [tr(str(upgrade_defs[rid].get("name", rid))), int(req[rid])]
	if _lumi_locked(id, GameState.level_of(id) + 1):
		return tr("Reach Lumi Level %d") % lumi_level_for(id, GameState.level_of(id) + 1)
	var rr: String = str(u.get("requires_research", ""))
	if rr != "" and not Research.has(rr):
		return tr("Needs research: %s") % tr(str(Research.def(rr).get("name", rr)))
	var mb: int = int(u.get("min_base_level", 0))
	if mb > 0 and int(GameState.world.get("hub_level", 1)) < mb and Frontiers.bases_at_level(mb) == 0:
		return tr("Needs base level %d") % mb
	return ""


static func cost_at(base_cost: float, growth: float, level: int) -> BigNum:
	return BigNum.from_float(base_cost).mul(BigNum.new(pow(growth, level), 0)) if level < 300 \
		else BigNum.from_float(base_cost).mul(BigNum.new(1.0, int(level * log(growth) / log(10.0))))


func upgrade_cost(id: String, level: int = -1) -> BigNum:
	var u: Dictionary = upgrade_defs[id]
	var lv: int = level if level >= 0 else GameState.level_of(id)
	var raw := BigNum.from_float(float(u["first_cost"])) if lv == 0 and u.has("first_cost") \
		else cost_at(float(u["base_cost"]), float(u["growth"]), lv)
	return raw if raw.exponent >= 15 else BigNum.from_float(Currencies.price_units(raw.to_float()))


## Charge exactly the displayed whole price for each level, also in bulk.
func cost_for_n(id: String, n: int) -> BigNum:
	var lv: int = GameState.level_of(id)
	var total := BigNum.zero()
	for i: int in n:
		total = total.add(upgrade_cost(id, lv + i))
	return total


## How many levels the player can buy right now, respecting max level.
func max_affordable(id: String, budget: BigNum = null) -> int:
	var money: BigNum = budget if budget != null else GameState.get_currency("cubes")
	var purse := budget == null
	var m: int = available_levels(id)
	var room: int = 1000 if m < 0 else m - GameState.level_of(id)
	var n: int = 0
	var spent: BigNum = BigNum.zero()
	var lv: int = GameState.level_of(id)
	while n < room:
		var c: BigNum = upgrade_cost(id, lv + n)
		var bill := spent.add(c)
		# The wallet's own rule: above 2.5e14 gte() waives a missing cube and the payment is then refused.
		if not (GameState.can_afford("cubes", bill) if purse else money.gte(bill)):
			break
		spent = spent.add(c)
		n += 1
	return n


## Buys up to n levels (n <= 0 means max). Returns levels bought.
func buy_upgrade(id: String, n: int = 1) -> int:
	if not upgrade_defs.has(id) or not is_unlocked(id) or is_maxed(id):
		return 0
	var can: int = max_affordable(id)
	var count: int = can if n <= 0 else mini(n, can)
	if count <= 0:
		return 0
	var cost: BigNum = cost_for_n(id, count)
	if not GameState.spend("cubes", cost):
		return 0
	GameState.upgrades[id] = GameState.level_of(id) + count
	GameState.inc_stat("upgrades_bought", count)
	Pace.sync_flags()  # [pace]
	EventBus.upgrade_bought.emit(id, GameState.level_of(id))
	return count


## Stat value if this upgrade were at `level` (others unchanged). For before/after display.
func stat_with_upgrade_level(id: String, level: int) -> float:
	if upgrade_defs[id].has("chart_levels"):
		return resistance(id, level) * 100.0
	var lv: Dictionary = GameState.upgrades.duplicate()
	lv[id] = level
	return stat(upgrade_defs[id]["stat"], lv)


# --- Cubes --------------------------------------------------------------------

## Last volume that earns full price. A single bite can land just past the
## Perfect band. The volume cap keeps that margin small on a large chest.
func overfill_limit(capacity: float, perfect_max: float) -> float:
	var grace := minf(capacity * float(cube_rules.get("overfill_grace", 0.0)), float(cube_rules.get("overfill_grace_max", 0.0)))
	return capacity * perfect_max + grace + 0.0001


## contents: type_id -> volume. Returns {value: BigNum, pure: bool, perfect: bool, lumpy: bool,
## dominant: type_id, colors: Array[Color], volume: float}.
## graded = false: machines and crews press to size with no Perfect timing,
## so neither the flag nor perfect_mult applies.
func evaluate_cube(contents: Dictionary, capacity: float, value_mult: float = -1.0, graded: bool = true) -> Dictionary:
	var vol: float = 0.0
	var base_value: float = 0.0
	var dominant: String = ""
	var dom_vol: float = -1.0
	var types_present: int = 0
	for t: String in contents:
		var v: float = float(contents[t])
		if v <= 0.0:
			continue
		types_present += 1
		vol += v
		base_value += v * float(junk_types.get(t, {}).get("value", 1.0))
		# Equal shares: the pricier material leads, then the id, never scoop order.
		var tie := absf(v - dom_vol) <= 0.0001
		if (v > dom_vol and not tie) or (tie and _leads(t, dominant)):
			dom_vol = maxf(v, dom_vol)
			dominant = t
	var fill: float = vol / maxf(capacity, 0.001)
	var band: Array = cube_rules.get("perfect_band", [0.9, 1.0])
	var pure: bool = types_present == 1
	var lumpy: bool = fill > float(band[1]) + 0.0001
	var perfect: bool = graded and not lumpy and fill >= float(band[0])
	var base_mult: float = value_mult if value_mult >= 0.0 else stat("cube_value_mult")
	var mult := base_mult
	if pure:
		mult *= float(cube_rules.get("pure_mult", 2.0))
	if perfect:
		mult *= float(cube_rules.get("perfect_mult", 1.5))
	# A little over still counts as Lumpy for the collection.
	var penalized := lumpy and vol > overfill_limit(capacity, float(band[1]))
	if penalized:
		mult *= float(cube_rules.get("lumpy_mult", 0.8))
	# The Baler is the first thing a player saves up for. A load he presses never makes less than the
	# same load thrown in loose, as before he had it. Machines and crews never threw loose loads.
	var plain := graded and mult < base_mult * loose_mult
	if plain:
		mult = base_mult * loose_mult
	var colors: Array[Color] = []
	var sorted_types: Array = contents.keys()
	sorted_types.sort_custom(func(a: String, b: String) -> bool: return float(contents[a]) > float(contents[b]))
	for t: String in sorted_types:
		if float(contents[t]) > 0.0 and colors.size() < 3:
			colors.append(Color.html(str(junk_types.get(t, {}).get("cube_color", "#888888"))))
	return {
		"value": BigNum.from_float(base_value * mult),
		"press_mult": 1.0 if plain or base_mult <= 0.0 else mult / base_mult, "penalized": penalized,
		"pure": pure, "perfect": perfect, "lumpy": lumpy,
		"dominant": dominant, "colors": colors, "volume": vol, "fill": fill,
	}


func _leads(a: String, b: String) -> bool:
	var pa := float(junk_types.get(a, {}).get("value", 1.0))
	var pb := float(junk_types.get(b, {}).get("value", 1.0))
	return pa > pb or (pa == pb and a < b)


func rarity(idx: int) -> Dictionary:
	var r: Array = parts.get("rarities", [])
	return r[clampi(idx, 0, r.size() - 1)] if not r.is_empty() else {}


func part_type(idx: int) -> Dictionary:
	var t: Array = parts.get("types", [])
	return t[clampi(idx, 0, t.size() - 1)] if not t.is_empty() else {}


## A robot's effective stat: fleet upgrades x tier multiplier x part-rarity bonus.
const _TIER_STATS: Array[String] = ["speed", "scoop_rate", "work_rate", "capacity", "efficiency"]  # [health] no per-call array; work_rate: searching, planting, watering


func robot_stat(type_id: String, stat_id: String, tier: int = 0, rarity_bonus: float = 0.0, levels: Variant = null) -> float:
	var v: float = stat(type_id + "." + stat_id, levels)
	if stat_id in _TIER_STATS:
		v *= float(robot_tiers[clampi(tier, 0, robot_tiers.size() - 1)].get("mult", 1.0)) if not robot_tiers.is_empty() else 1.0
	return v * (1.0 + rarity_bonus)


func tier_name(tier: int) -> String:
	return tr(str(robot_tiers[clampi(tier, 0, robot_tiers.size() - 1)].get("name", "Mk I"))) if not robot_tiers.is_empty() else tr("Mk I")


func hex_bonus(junk_volume: float) -> BigNum:
	var f: Dictionary = planet.get("slice_field", {})
	return BigNum.from_float(float(f.get("bonus_base", 4.0)) + junk_volume * float(f.get("bonus_per_volume", 0.3)))


## Biome set for a wilderness district ({} for cities or unknown biomes).
func biome_set(biome: String) -> Dictionary:
	return biome_sets.get(biome, {})


## Landmark list for a district: the biome's own wrecks in the wilderness, else the city list.
func landmarks_for(biome: String) -> Array:
	return biome_set(biome).get("landmarks", landmarks)


## Whether a landmark model is junk that goes when its hex is cleaned (stoves, barrels, cans,
## tanks, chairs...) rather than scenery that stays (cars, barriers, trunks: landmark_scenery).
func landmark_is_junk(model: String) -> bool:
	return not landmark_scenery.has(model)
