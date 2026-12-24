class_name HubPlan
extends RefCounted
## [v6hubs] Every hub's purpose, from the planet's data (data/planets.json "<planet>".hubs and
## hub_defaults; docs/ADJUSTING.md). Each hub has a name, a town look, a landmark, what only it
## gives (a rocket piece, a gift, stat boosts) and a short local chain that ends in waking its
## landmark. The wake restores the hub: SiteManager.set_level(i, 2) + set_built(i).
## This class is the data and the saved state (GameState.orbit["hub_plan"], per planet as the
## orbit dictionary is); planet/sites/hub_purpose.gd runs it in the world.
## State per site: {"seen": bool, "base": clean cells at first arrival, "woken": bool}.

# l10n:begin
const Settlement := preload("res://systems/settlement.gd")  # [x018] one-shot Parts receipts
const TOWN_NAMES: Dictionary = {
	"oldtown": "Old town",
	"downtown": "Downtown",
	"industrial": "Industrial town",
	"suburb": "Suburb",
	"harbour": "Harbour town",
	"start": "Old town",
	"rig": "Dredging rig",
}
# l10n:end
const FALLBACK_COST: Array = [1200.0, 2000.0, 3000.0, 4000.0, 5000.0]

## The planet whose boosts apply (set by HubPurpose when a globe comes up).
static var active_planet: String = ""
static var _data: Dictionary = {}
static var _mods: Dictionary = {}
static var _mods_for: String = "?"


static func planet_data(planet: String) -> Dictionary:
	if _data.is_empty():
		_data = PlanetFiles.planets()
	var d: Variant = _data.get(planet, {})
	return d if d is Dictionary else {}


## Tests: drop the cached data and boosts.
static func reload() -> void:
	_data = {}
	_entries_cache = {}
	_reasons = {}
	_mods_for = "?"


static func defaults(planet: String) -> Dictionary:
	# [v7planet] "_default".hub_defaults (data/planets.json) with the planet's own keys on top.
	var out: Dictionary = {}
	var base: Variant = planet_data("_default").get("hub_defaults", {})
	if base is Dictionary:
		out = (base as Dictionary).duplicate(true)
	var d: Variant = planet_data(planet).get("hub_defaults", {})
	if d is Dictionary:
		PlanetCfg.deep_merge(out, d as Dictionary)
	return out


## [v6hubs] The rocket hop's tunables (hub_defaults.hop: flight, arrival title, sting); `def` when unset.
static func hop_cfg(key: String, def: Variant) -> Variant:
	var h: Variant = defaults(active_planet if active_planet != "" else PlanetCfg.current_or("verdance")).get("hop", {})  # [v7planet]
	return (h as Dictionary).get(key, def) if h is Dictionary else def


## [v6hubs] Why Lumi came to hub site (the arrival title's third line): the entry's `reason`, else
## data/story_reasons.json goal_reasons.by_id "hub_fly_<order>" (the card's reason for the flight),
## else the entry's `desc`. English; tr() at display. "" for home.
static func reason(planet: String, site: int) -> String:
	var e: Dictionary = entry(planet, site)
	if e.is_empty() or is_home(planet, site):
		return ""
	if str(e.get("reason", "")) != "":
		return str(e["reason"])
	if _reasons.is_empty():
		var gr: Variant = (Economy.read_json("res://data/story_reasons.json") as Dictionary).get("goal_reasons", {})
		var bid: Variant = (gr as Dictionary).get("by_id", {}) if gr is Dictionary else {}
		_reasons = bid if bid is Dictionary else {"_": ""}
	var r: String = str(_reasons.get("hub_fly_%d" % int(e.get("order", 0)), "")) if str(PlanetCfg.value(planet, "hub_steps", "generated")) == "shared" else PlanetSteps._by_planet(planet, "hub_fly_%d" % int(e.get("order", 0)))  # [v7planet] the shared lines are Verdance's
	return r if r != "" else str(e.get("desc", ""))


static var _reasons: Dictionary = {}


## The planet's hub entries in main-path order.
## [perf] entries() is asked many times a frame (the HUD's "Bases n/6" walks the hubs and asks
## is_main / main_total for each, each of which sorted the list again: 1-3 ms a frame headless).
## The sorted list is kept per planet while its "hubs" array is the same one, same size.
static var _entries_cache: Dictionary = {}


static func entries(planet: String) -> Array:
	var hs: Variant = planet_data(planet).get("hubs", [])
	var hit: Variant = _entries_cache.get(planet)
	if hit is Array and hs is Array and is_same((hit as Array)[0], hs) and int((hit as Array)[1]) == (hs as Array).size():
		return ((hit as Array)[2] as Array).duplicate()
	var out: Array = []
	if hs is Array:
		for e: Variant in hs:
			if e is Dictionary and (e as Dictionary).has("site"):
				out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("order", 99)) < int(b.get("order", 99)))
	if hs is Array:
		_entries_cache[planet] = [hs, (hs as Array).size(), out.duplicate()]
	return out


static func has_plan(planet: String) -> bool:
	return not entries(planet).is_empty()


static func entry(planet: String, site: int) -> Dictionary:
	for e: Dictionary in entries(planet):
		if int(e["site"]) == site:
			return e
	return {}


static func is_home(planet: String, site: int) -> bool:
	var e: Dictionary = entry(planet, site)
	return bool(e.get("home", false)) or (e.is_empty() and site == 0)


## Hubs on the main path (the start hub included).
static func main_total(planet: String) -> int:
	# One number of defaults(), read without copying and merging the rest of it: is_main() asks for
	# every base, the objective card several times a second.
	var most: int = 6
	for p: String in ["_default", planet]:
		var d: Variant = planet_data(p).get("hub_defaults", {})
		if d is Dictionary:
			most = int((d as Dictionary).get("main_path", most))
	return mini(most, maxi(entries(planet).size(), 1))


static func is_main(planet: String, site: int) -> bool:
	var e: Dictionary = entry(planet, site)
	return not e.is_empty() and int(e.get("order", 99)) <= main_total(planet)


static func hub_name(planet: String, site: int) -> String:
	var e: Dictionary = entry(planet, site)
	return TranslationServer.translate(str(e["name"])) if e.has("name") else ""


## The town type's display name. `actual`: the look the town really has when it differs from the
## data (a harbour where the lake reaches in). Only a planet with streets has one: Rime's camps and
## Tidewell's rigs read "Industrial town".
static func town_name(planet: String, site: int, actual: String = "") -> String:
	if not PlanetCfg.uses_towns(planet):
		return ""
	var t: String = actual if actual != "" else str(entry(planet, site).get("town", ""))
	return TranslationServer.translate(str(TOWN_NAMES[t])) if TOWN_NAMES.has(t) else ""


static func landmark_kind(planet: String, site: int) -> String:
	var lm: Variant = entry(planet, site).get("landmark", {})
	return str((lm as Dictionary).get("kind", "")) if lm is Dictionary else ""


static func landmark_name(planet: String, site: int) -> String:
	var lm: Variant = entry(planet, site).get("landmark", {})
	var n: String = str((lm as Dictionary).get("name", "")) if lm is Dictionary else ""
	return TranslationServer.translate(n) if n != "" else TranslationServer.translate("landmark")


## The local steps of a far hub: [{do: "clean", hexes}, {do: "build", id}, {do: "robot", count},
## {do: "outposts", count}, {do: "job", id, count, text, ..}, {do: "wake"}]. A "job" is work only this
## base has (HubPurpose.jobs does it; Tidewell: planet/planets/tidewell/island_jobs.gd).
## Always starts with the base's trash bin and ends in the wake. The home hub has none.
static func chain(planet: String, site: int) -> Array:
	var e: Dictionary = entry(planet, site)
	if e.is_empty() or is_home(planet, site):
		return []
	var out: Array = []
	var df: Dictionary = defaults(planet)
	var own: Variant = e.get("chain", null)
	if own is Array:
		for s: Variant in own:
			if s is Dictionary and str((s as Dictionary).get("do", "")) in ["clean", "outposts", "build", "robot", "job"]:
				out.append(s)
	else:
		if int(df.get("clean_hexes", 8)) > 0:
			out.append({"do": "clean", "hexes": int(df.get("clean_hexes", 8))})
		var bl: Variant = df.get("build", [])  # [v10base] the base's own machines to build before the wake (FarYard ids)
		if bl is Array:
			for b: Variant in bl:
				out.append({"do": "build", "id": str(b)})
		if int(df.get("robots", 0)) > 0:  # the base's first robots, built at its own Bot Bay before the wake
			out.append({"do": "robot", "count": int(df.get("robots", 0))})
		if int(df.get("outposts", 0)) > 0:
			out.append({"do": "outposts", "count": int(df.get("outposts", 0))})
	# Get the local crew working early, including in custom chains like Gantry Works.
	# The second target still counts every hex cleaned since arrival.
	var early: int = int(df.get("clean_before_crew", 0))
	if early > 0 and not out.is_empty() and out[0]["do"] == "clean" and early < int(out[0].get("hexes", 8)):
		for i: int in range(1, out.size()):
			if out[i]["do"] == "robot":
				out.insert(i + 1, out[0])
				out[0] = {"do": "clean", "hexes": early}
				break
	out.push_front({"do": "build", "id": FarYard.BIN})  # nothing can be emptied or sold at a base before this
	out.append({"do": "wake"})
	return out


# --- Saved state -------------------------------------------------------------------------------

static func all_state() -> Dictionary:
	var d: Variant = GameState.orbit.get("hub_plan", null)
	if not (d is Dictionary):
		d = {}
		GameState.orbit["hub_plan"] = d
	return d


static func state(site: int) -> Dictionary:
	var all: Dictionary = all_state()
	var k: String = str(site)
	if not (all.get(k) is Dictionary):
		all[k] = {}
	return all[k]


## Read-only look at a site's state (never creates the save key).
static func peek(site: int) -> Dictionary:
	var d: Variant = GameState.orbit.get("hub_plan", null)
	var s: Variant = (d as Dictionary).get(str(site), null) if d is Dictionary else null
	return s if s is Dictionary else {}


## A base's own job in the save (job_id: the chain step's id): {spots, done}. Never created here.
static func job_peek(site: int, job_id: String) -> Dictionary:
	var jobs: Variant = peek(site).get("jobs", null)
	var job: Variant = (jobs as Dictionary).get(job_id, null) if jobs is Dictionary else null
	return job if job is Dictionary else {}


static func job_state(site: int, job_id: String) -> Dictionary:
	var own: Dictionary = state(site)
	if not own.get("jobs") is Dictionary:
		own["jobs"] = {}
	var jobs: Dictionary = own["jobs"]
	if not jobs.get(job_id) is Dictionary:
		jobs[job_id] = {}
	return jobs[job_id]


## (done, asked): a base with room for fewer spots than its step asks for only asks for those.
static func job_count(site: int, step: Dictionary) -> Vector2i:
	var job: Dictionary = job_peek(site, str(step.get("id", "")))
	var need: int = int(step.get("count", 1))
	if job.get("spots") is Array:
		need = mini(need, (job["spots"] as Array).size())
	return Vector2i(mini((job.get("done", []) as Array).size(), need), need)


## Every spot of the job finished (tools and tests that skip the work).
static func finish_job(site: int, step: Dictionary) -> void:
	job_state(site, str(step.get("id", "")))["done"] = range(int(step.get("count", 1)))


static func woken(site: int) -> bool:
	return bool(peek(site).get("woken", false))


static func seen(site: int) -> bool:
	return bool(peek(site).get("seen", false))


## Named hub jobs require their own landmark, on every planet. Visiting an
## optional town, or a later base first, cannot substitute for the Windpump,
## the crane, The Fallen Wheel or any other stop the card names.
## Return -1 for legacy saves with only aggregate totals.
static func story_progress(job: Dictionary) -> int:
	var sid := str(job.get("id", ""))
	if not (sid.begins_with("hub_fly_") or sid.begins_with("hub_wake_")):
		return -1
	if not GameState.orbit.get("hub_plan") is Dictionary:
		return -1
	var planet := PlanetSteps.planet()
	var order := int(sid.get_slice("_", 2))
	var visit := sid.begins_with("hub_fly_")
	var recorded := false
	for e: Dictionary in entries(planet):
		var i := int(e["site"])
		if i > 0 and (woken(i) or (visit and seen(i))):
			recorded = true
			if int(e["order"]) == order:
				return order - 1
	return maxi(0, order - 2) if recorded else -1


## Far hubs woken on this planet.
static func woken_count(planet: String) -> int:
	var n: int = 0
	for e: Dictionary in entries(planet):
		if not is_home(planet, int(e["site"])) and woken(int(e["site"])):
			n += 1
	return n


## Bases restored on the main path, the home hub included: the HUD's "Bases n/6".
static func restored_main(planet: String) -> int:
	var n: int = 0
	for e: Dictionary in entries(planet):
		var s: int = int(e["site"])
		if is_main(planet, s) and (is_home(planet, s) or woken(s)):
			n += 1
	return n


## Keep the main path's repairs as the flight goal. Once Lumi has flown on to
## the next planet, or wakes a side town, count the whole network without changing story gates.
static func awake_progress(planet: String) -> Vector2i:
	var main := Vector2i(restored_main(planet), main_total(planet))
	if main.x < main.y or not PlanetSteps.guided(planet):
		return main
	var awake := 1 + woken_count(planet)
	if awake > main.y or Homeward.world_of(Homeward.planet_index(planet) + 1) >= 0:
		return Vector2i(awake, entries(planet).size())
	return main


## The next hub on the path that is not woken yet (-1: all are).
static func next_site(planet: String) -> int:
	for e: Dictionary in entries(planet):
		var s: int = int(e["site"])
		if not is_home(planet, s) and not woken(s):
			return s
	return -1


## Whether the rocket lists this hub: home, every woken or visited hub, the next hub of the main
## path, and the extras once the main path is restored.
static func listed(planet: String, site: int) -> bool:
	var e: Dictionary = entry(planet, site)
	if e.is_empty():
		return not has_plan(planet)
	if is_home(planet, site) or woken(site) or seen(site):
		return true
	if is_main(planet, site):
		return next_site(planet) == site
	return restored_main(planet) >= main_total(planet)


## Calls a static function of another helper's script if the game has it (Hub.far_cost,
## Hub.trade_mult, RocketTiers.hub_limit: v6pace's), else returns null.
static func opt_static(path: String, method: String, args: Array = []) -> Variant:
	var sc: Script = load(path) as Script if ResourceLoader.exists(path) else null
	if sc == null:
		return null
	for m: Dictionary in sc.get_script_method_list():
		if str(m.get("name", "")) == method:
			return sc.callv(method, args)
	return null


## Price of the next wake: Hub.far_cost(n) when the game has it (n = far hubs already restored),
## else data/hub.json far_hub {cost_base, cost_growth} or the far_hub_cost table. A cost dictionary.
static func wake_cost(planet: String) -> Dictionary:
	var n: int = woken_count(planet)
	var v: Variant = opt_static("res://automation/hub.gd", "far_cost", [n])
	if v is Dictionary:
		return v
	if v is BigNum:
		return {"cubes": (v as BigNum).to_float()}
	if v is float or v is int:
		return {"cubes": float(v)}
	var hj: Dictionary = Economy.read_json("res://data/hub.json")
	var fh: Variant = hj.get("far_hub", null)
	if fh is Dictionary and (fh as Dictionary).has("cost_base"):
		return {"cubes": roundf(float(fh["cost_base"]) * pow(float((fh as Dictionary).get("cost_growth", 4.0)), n))}
	var t: Variant = hj.get("far_hub_cost", FALLBACK_COST)
	var arr: Array = t if t is Array and not (t as Array).is_empty() else FALLBACK_COST
	if n < arr.size():
		return {"cubes": float(arr[n])}
	return {"cubes": roundf(float(arr[arr.size() - 1]) * pow(1.4, n - arr.size() + 1))}


## How many hubs (the start hub included) the rocket can keep restored: RocketTiers.hub_limit()
## when the game has it, else no limit.
static func rocket_limit() -> int:
	var v: Variant = opt_static("res://automation/rocket_tiers.gd", "hub_limit")
	return int(v) if v is int or v is float else 999


## True when one more wake needs a better rocket first.
static func at_limit(planet: String) -> bool:
	return woken_count(planet) + 1 >= rocket_limit()


## "Everything sells for x2.5 now." once Hub.trade_mult() exists and is above 1, else "".
static func trade_line() -> String:
	if opt_static("res://automation/hub.gd", "trade_mult") == null:
		return ""
	# Show growth relative to the starting price. Both prices include the same pace factor.
	var cfg: Variant = opt_static("res://automation/hub.gd", "far_cfg")
	var v: float = pow(float((cfg as Dictionary).get("sell_growth", 1.0)), float(woken_count(active_planet))) if cfg is Dictionary else 1.0
	if v > 1.001:
		var t: String = ("%.2f" % v).rstrip("0").rstrip(".") if v < 10.0 else "%d" % int(round(v))  # [v7play] x43, not x42.88
		return TranslationServer.translate("Every bale makes x%s money now.") % t
	return ""


# --- The wake's rewards --------------------------------------------------------------------------

## The ship carries the fittings earned at each workshop. Read the original
## rocket_piece_* receipts too, so old saves gain the same visible repairs.
static func rocket_fittings(flags: Dictionary) -> PackedStringArray:
	var fitted := PackedStringArray()
	for e: Dictionary in entries("verdance"):
		var piece: Dictionary = e.get("piece", {})
		for id: String in piece.get("fit", []):
			if flags.get("rocket_piece_" + str(piece["id"]), false) or id in flags.get("ship_fittings", []):
				fitted.append(id)
	return fitted


## [calm] What a wake gave, as ONE line for the message bar ("Rocket piece: Seed Stock · +30 Seeds").
## Sentences lose their full stop so the parts read as a list. "" when it gave nothing.
static func gain_line(lines: Array[String]) -> String:
	var parts: PackedStringArray = []
	for ln: String in lines:
		var t: String = ln.strip_edges().trim_suffix(".").trim_suffix("。")
		if t != "":
			parts.append(t)
	return " · ".join(parts)


## Marks the hub woken and gives what only it gives. Returns the lines to show the player.
static func wake(planet: String, site: int) -> Array[String]:
	var out: Array[String] = []
	var e: Dictionary = entry(planet, site)
	if e.is_empty() or woken(site):
		return out
	# The base's yard record starts here if nothing was built first, so FarYard.is_built's
	# fallback for saves from before the build spots (a free bench) never applies to a new wake.
	if not (state(site).get("yard") is Dictionary):
		state(site)["yard"] = {"bench": false, FarYard.BIN: FarYard.is_built(site, FarYard.BIN)}
	state(site)["woken"] = true
	GameState.flags["hub_woken_%d" % site] = true
	GameState.inc_stat("hubs_woken")
	var piece: Variant = e.get("piece", null)
	if piece is Dictionary and str((piece as Dictionary).get("id", "")) != "":
		GameState.flags["rocket_piece_" + str(piece["id"])] = true
		if "plates" in piece.get("fit", []):
			GameState.flags.erase("rocket_frame_bent")
			GameState.flags.erase("wren_gantry")
		GameState.flags["rocket_pieces"] = int(GameState.flags.get("rocket_pieces", 0)) + 1
		var pl: String = str(piece.get("line", ""))  # [missions] the piece's own found line (WREN), in place of the plain one
		if pl != "":
			out.append(TranslationServer.translate(pl))
		else:
			# [one planet] Each base on the route makes the signal stronger; all of them awake bring the
			# Cradle home. (The flags keep their old names for the saves.)
			out.append(TranslationServer.translate("Signal: %d of %d bases") % [restored_main(planet), main_total(planet)])

	var gift: Variant = e.get("gift", null)
	if gift is Dictionary:
		out.append_array(grant(gift, "hub_gift:%s:%d" % [planet, site]))  # [x018]
	var bs: Variant = e.get("boosts", [])
	if bs is Array:
		for b: Variant in bs:
			if b is Dictionary and str((b as Dictionary).get("text", "")) != "":
				out.append(TranslationServer.translate(str(b["text"])))
	_mods_for = "?"
	return out


## [x018] key: the one-shot receipt of the gift's Parts (a base's wake); "" pays them as before.
static func grant(gift: Dictionary, key: String = "") -> Array[String]:
	var out: Array[String] = []
	var pay: Dictionary = {}
	for c: String in ["cubes", "parts", "seeds"]:
		if float(gift.get(c, 0.0)) > 0.0:
			pay[c] = float(gift[c])
	if not pay.is_empty():
		if pay.has("cubes"):
			# A landmark gift counts toward lifetime earnings. Keep it out
			# of the production rate and floor used for events and requests.
			GameState.award_scaled_cubes(float(pay["cubes"]))
			# TRANSLATORS: a gift of the planet's money: {amount} is a number, {money} the money by name (Cubes, Glass, Salt, Ice, Ingots).
			out.append(TranslationServer.translate("+{amount} {money}").format({"amount": BigNum.from_float(float(pay["cubes"])).format(), "money": Currencies.local_name()}))  # [planets-money]
			pay.erase("cubes")
		var parts_paid := float(pay.get("parts", 0.0))
		if key != "" and pay.has("parts"):
			# [x018] The base's flag is world state; the Parts are the shared wallet's.
			parts_paid = Settlement.pay_parts_once(key, parts_paid)
			pay.erase("parts")
		GameState.add_all(pay)
		if parts_paid > 0.0:
			out.append(TranslationServer.translate("+%d Parts") % int(parts_paid))
		if pay.has("seeds"):
			out.append(TranslationServer.translate("+%d Seeds") % int(pay["seeds"]))
	var rid: String = str(gift.get("research", ""))
	if rid != "" and Research.exists(rid) and not Research.has(rid):
		Research.grant(rid)
		out.append(TranslationServer.translate("New: %s") % TranslationServer.translate(str(Research.def(rid).get("name", rid))))
	var did: String = str(gift.get("design", ""))
	if did != "" and LockerCabinet.owned() and not Designs.def(did).is_empty() and not Designs.is_unlocked(did):
		Designs.unlocked().append(did)
		out.append(TranslationServer.translate("New Lumi design: %s") % TranslationServer.translate(str(Designs.def(did).get("name", did))))
	var fl: String = str(gift.get("flag", ""))
	if fl != "":
		GameState.flags[fl] = true
	return out


# --- Boosts --------------------------------------------------------------------------------------

## Stat multipliers of the woken hubs on the active planet (Economy.stat calls this).
static func stat_mod(stat_id: String, value: float) -> float:
	if active_planet == "":
		return value
	var hp: Variant = GameState.orbit.get("hub_plan", null)
	if not (hp is Dictionary):
		return value
	var key: String = active_planet + ":" + str((hp as Dictionary).hash())
	if key != _mods_for:
		_mods_for = key
		_mods = {}
		for e: Dictionary in entries(active_planet):
			if not woken(int(e["site"])):
				continue
			var bs: Variant = e.get("boosts", [])
			if bs is Array:
				for b: Variant in bs:
					if b is Dictionary:
						var st: String = str((b as Dictionary).get("stat", ""))
						_mods[st] = float(_mods.get(st, 1.0)) * float((b as Dictionary).get("mult", 1.0))
	if _mods.is_empty():
		return value
	var m: float = float(_mods.get(stat_id, 1.0))
	var dot: int = stat_id.find(".")
	if dot >= 0:
		m *= float(_mods.get("*" + stat_id.substr(dot), 1.0))
	return value * m


## Lines for the stat tooltip ("no hidden multipliers").
static func breakdown(stat_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if active_planet == "":
		return out
	var dot: int = stat_id.find(".")
	var wild: String = "*" + stat_id.substr(dot) if dot >= 0 else "?"
	for e: Dictionary in entries(active_planet):
		if not woken(int(e["site"])):
			continue
		var bs: Variant = e.get("boosts", [])
		if bs is Array:
			for b: Variant in bs:
				if b is Dictionary and str((b as Dictionary).get("stat", "")) in [stat_id, wild]:
					out.append({"source": TranslationServer.translate(str(e.get("name", ""))), "text": "x%.2f" % float((b as Dictionary).get("mult", 1.0))})
	return out
