extends RefCounted
## C251-C255 (Claude 2, Fable lane): the campaign as a prerequisite graph.
##
## A graph is a set of Horn rules over atoms (strings): rule = {id, needs: [atoms], gives: [atoms],
## src, act, tags}. Every rule is read from the game's own data through the game's own readers
## (PlanetSteps.objectives, HubPlan.entries / chain, RocketTiers, BenchTiers, Research, YardBuilds,
## Economy.upgrade_defs, Homeward, StoryArc), so a data change changes the graph. Nothing here is
## loaded by the game: tests/test_c2_251.gd preloads it.
##
## Atoms:
##   start                         the fresh save (pod, bin, broken bench, Lumi's scoop)
##   card                          the objective card runs (Objectives.revealed)
##   step:<id>:on / step:<id>      a card step is the current one / is done (data/objectives.json order)
##   stat:<key>>=<n>               GameState.stats
##   upgrade:<id>>=<n>  bench>=<n>  tower>=<n>  hub_level>=<n>  rocket_tier>=<n>  drive>=<n>
##   robot:<type>>=<n>  research:<id>  build:<id>  flag:<id>  bench_ok
##   hub:<planet>:<site>:seen / :woken     piece:<id>
##   clean:<planet>>=<pct>         the planet's clean share (Homeward.clean_share) reaches pct
##   stored:<planet>>=<pct>        Homeward.stored_pct (credit; needs Lumi there)
##   visited:<planet>  tech:<id>  given:<planet>  meter_full  restored:<planet>  all_restored  done
##
## Tags: "talk" (the rule fires through an optional line, film or card moment), "reward" (an
## optional gift: hub gifts, goal rewards), "walk" (a hub reached on foot instead of by rocket),
## "side" (an activity this model does not break down: an assumption, listed by assumptions()),
## "legacy" (only an old save has it).

var rules: Array = []
var facts: Dictionary = {"start": true}
var by_give: Dictionary = {}
var _ids: Dictionary = {}

## Stats a fresh save can raise with nothing but the scoop and the bin.
const FREE_STATS: Array[String] = ["junk_scooped", "junk_dumps", "hexes_cleaned", "upgrades_bought"]
## Stats that need the Baler.
const BALE_STATS: Array[String] = ["cubes_made", "cubes_cashed", "perfect_cubes"]


func add(id: String, needs: Array, gives: Array, src: String, act: bool = false, tags: Array = []) -> void:
	if _ids.has(id):
		return
	_ids[id] = rules.size()
	var r := {"id": id, "needs": needs, "gives": gives, "src": src, "act": act, "tags": tags}
	for g: String in gives:
		if not by_give.has(g):
			by_give[g] = []
		(by_give[g] as Array).append(rules.size())
	rules.append(r)


func rule(id: String) -> Dictionary:
	return rules[int(_ids[id])] if _ids.has(id) else {}


static func pct_atom(kind: String, pid: String, v: float) -> String:
	return "%s:%s>=%d" % [kind, pid, roundi(v * 1000.0)]


## The atom a card step or goal waits for (Objectives.value_of >= target_of).
static func cond_atom(def: Dictionary, planet: String = "verdance") -> String:
	var t: String = str(def.get("type", "stat"))
	var key: String = str(def.get("key", ""))
	var n: int = int(def.get("target", 1))
	match t:
		"stat":
			return "stat:%s>=%d" % [key, n]
		"upgrade":
			return "upgrade:%s>=%d" % [key, n]
		"robot":
			return "robot:%s>=%d" % [key, n]
		"tower":
			return "tower>=%d" % n
		"bench":
			return "bench>=%d" % n
		"hub_level":
			return ("hub2_level>=%d" if str(def.get("hub", "")) == "second" else "hub_level>=%d") % n
		"flag":
			return "flag:%s" % key
		"build":
			return "build:%s" % key
		"planet_pct":
			return pct_atom("clean", planet, float(def.get("target", 0.0)))
		"research":
			return "research:%s" % key
	return "cond:%s:%s:%s" % [t, key, str(def.get("target", ""))]


# --- Build -------------------------------------------------------------------------------------

## opts: repair_route (true: a fresh Verdance globe, flags.verdance_repair_route), walk (true: hubs
## may be reached on foot, as HubPurpose.needs_supply_upgrade allows).
func build(opts: Dictionary = {}) -> void:
	var repair: bool = bool(opts.get("repair_route", true))
	var walk: bool = bool(opts.get("walk", true))
	_card()
	_yard()
	_upgrades()
	_research()
	_hubs("verdance", walk)
	_rocket()
	_system(repair)
	_goals()
	_side_stats()


func _card() -> void:
	add("card:brief", ["start"], ["card"], "story/objectives.gd _play_brief: WREN's last crash line reveals the card", false, ["talk"])
	add("card:timer", ["start"], ["card"], "story/objectives.gd _play_brief 30 s timer, _brief_after(2.0) on a load, _veteran()")
	var chain: Array = PlanetSteps.objectives(Economy.read_json(Objectives.PATH).get("objectives", []), "verdance")
	var prev: String = "card"
	for d: Dictionary in chain:
		var id: String = str(d["id"])
		add("step:%s:on" % id, [prev], ["step:%s:on" % id], "story/objectives.gd current(): one step at a time, in data/objectives.json order")
		add("step:%s" % id, ["step:%s:on" % id, cond_atom(d)], ["step:%s" % id], "story/objectives.gd _refresh: value_of >= target_of -> complete()")
		var sf: String = str(d.get("sets_flag", ""))
		if sf != "":
			add("flag:%s<-step:%s" % [sf, id], ["step:%s:on" % id], ["flag:%s" % sf], "story/objectives.gd _refresh sets_flag (the only writer)")
		prev = "step:%s" % id
	add("card:chain_done", [prev], ["card:chain_done"], "story/objectives.gd step >= chain.size(): the goal chain takes the card")


func _yard() -> void:
	add("bench_ok", ["start"], ["bench_ok"], "systems/camp/camp.gd bench repair (tutorial checklist)", true)
	add("stat:free", ["start"], [], "", false)
	# Signal tower and base levels: a price only (data/signal_tower.json, data/hub.json levels).
	for t: int in range(1, SignalTower.max_tier() + 1):
		add("tower>=%d" % t, ["bench_ok"] + (["tower>=%d" % (t - 1)] if t > 1 else []), ["tower>=%d" % t], "story/signal_tower.gd: cost only", true)
	var levels: Array = Economy.read_json("res://data/hub.json").get("levels", [])
	add("hub_level>=1", ["start"], ["hub_level>=1"], "data/hub.json level 1 (free)")
	for l: int in range(2, levels.size() + 1):
		add("hub_level>=%d" % l, ["bench_ok", "hub_level>=%d" % (l - 1)], ["hub_level>=%d" % l], "automation/hub.gd upgrade(): cost only", true)
	# Workbench tiers (data/workbench.json via BenchTiers).
	add("bench>=1", ["bench_ok"], ["bench>=1"], "ui/bench_tiers.gd tier 1 comes with the repaired bench")
	for t: int in range(2, BenchTiers.max_tier() + 1):
		var td: Dictionary = BenchTiers.def(t)
		var needs: Array = ["bench>=%d" % (t - 1)]
		for c: Variant in td.get("requires", []):
			needs.append(_cond(c as Array))
		var gives: Array = ["bench>=%d" % t]
		if str(td.get("build", "")) != "":
			gives.append("build:%s" % str(td["build"]))
		for r: Variant in td.get("grants_research", []):
			gives.append("research:%s" % str(r))
		add("bench>=%d" % t, needs, gives, "ui/bench_tiers.gd block_reason: data/workbench.json tiers[%d].requires" % (t - 1), true)
	# Yard builds with a flag (data/camp.json via YardBuilds).
	add("flag:glim_ready", ["tower>=1"], ["flag:glim_ready"], "systems/glim/glim_director.gd _tick_repair: SignalTower.tier() >= 1")
	for id: String in ["glim", "shuttle", "composter", "nursery"]:
		var d: Dictionary = YardBuilds.def(id)
		if d.is_empty():
			continue
		var needs2: Array = []
		if bool(d.get("requires_bench", false)):
			needs2.append("bench_ok")
		if str(d.get("requires_flag", "")) != "":
			needs2.append("flag:%s" % str(d["requires_flag"]))
		needs2.append("hub_level>=%d" % int(d.get("requires_level", 1)))
		if bool(d.get("far_pad", false)):
			needs2.append("hub:verdance:%d:seen" % FarYard.rocket_base("verdance"))
		add("build:%s" % id, needs2, ["build:%s" % id], "systems/camp/yard_builds.gd block_reason / planet/sites/far_yard.gd rocket_wanted", true)
	add("flag:glim_repaired", ["build:glim"], ["flag:glim_repaired"], "systems/glim/glim_director.gd _on_yard_built")
	add("flag:first_sprout", ["visited:ochre"], ["flag:first_sprout"], "systems/late_director.gd:173 (planting is gone: no early writer runs)", false, ["side"])
	# Robots (data/robots.json requires_research; the Bot Bay is bench tier 2).
	for type: String in Economy.robots:
		var rq: String = Research.robot_requirement(type)
		var needs3: Array = ["bench>=2"] + (["research:%s" % rq] if rq != "" else [])
		for n: int in [1, 2]:
			add("robot:%s>=%d" % [type, n], needs3, ["robot:%s>=%d" % [type, n], "robot:any>=%d" % n], "systems/research.gd robot_unlocked + systems/camp/bot_bay.gd", true)
	add("robot:any>=2<-any", ["robot:scoopie>=2"], ["robot:any>=2"], "two of any type")


## A workbench.json / research.json condition as an atom.
func _cond(c: Array) -> String:
	match str(c[0]):
		"tower":
			return "tower>=%d" % int(c[1])
		"bench_tier":
			return "bench>=%d" % int(c[1])
		"hub_level":
			return "hub_level>=%d" % int(c[1])
		"stat":
			return "stat:%s>=%d" % [str(c[1]), int(c[2])]
		"flag":
			return "flag:%s" % str(c[1])
		"owned":
			return "robot:%s>=%d" % [str(c[1]), int(c[2])]
		"since_first_robot":
			return "robot:any>=1"
		"yard_backlog":
			return "robot:any>=2"
		"always":
			return "start"
	return "cond:%s" % str(c)


func _upgrades() -> void:
	for id: String in Economy.upgrade_defs:
		var u: Dictionary = Economy.upgrade_defs[id]
		if bool(u.get("retired", false)):
			continue
		var needs: Array = ["bench_ok"]
		var req: Dictionary = u.get("requires", {})
		for rid: String in req:
			needs.append("upgrade:%s>=%d" % [rid, int(req[rid])])
		if str(u.get("requires_research", "")) != "":
			needs.append("research:%s" % str(u["requires_research"]))
		if int(u.get("min_base_level", 0)) > 0:
			needs.append("hub_level>=%d" % int(u["min_base_level"]))
		if id in ["magnet_arm", "auto_compactor", "auto_collect"]:
			needs.append("visited:ochre")
		if str(u.get("requires_station", "")) != "":
			needs.append("station:%s" % str(u["requires_station"]))
		var cap: int = mini(Economy.upgrade_max(id), 6)
		for lv: int in range(1, cap + 1):
			add("upgrade:%s>=%d" % [id, lv], needs + (["upgrade:%s>=%d" % [id, lv - 1]] if lv > 1 else []), ["upgrade:%s>=%d" % [id, lv]],
				"autoload/Economy.gd is_unlocked: data/upgrades.json requires / requires_research / min_base_level", true)


func _research() -> void:
	for id: String in Research.ids():
		if Research.is_story(id):
			continue
		var d: Dictionary = Research.def(id)
		var needs: Array = ["bench>=3"]
		for r: Variant in d.get("requires", []):
			needs.append("research:%s" % str(r))
		if str(d.get("requires_tech", "")) != "":
			needs.append("tech:%s" % str(d["requires_tech"]))
		if int(d.get("min_base_level", 0)) > 0:
			needs.append("hub_level>=%d" % int(d["min_base_level"]))
		add("research:%s" % id, needs, ["research:%s" % id, "stat:research_done>=1"], "systems/research.gd: data/research.json nodes", true)
	for id: String in Research.story_ids():
		var d: Dictionary = Research.def(id)
		var base: Array = []
		for r: Variant in d.get("requires", []):
			base.append("research:%s" % str(r))
		var when: Array = base.duplicate()
		for c: Variant in d.get("when", []):
			when.append(_cond(c as Array))
		if not (d.get("when", []) as Array).is_empty():
			add("research:%s<-when" % id, when, ["research:%s" % id, "flag:%s" % id], "systems/research.gd story_ready: every `when` condition")
		var i: int = 0
		for c: Variant in d.get("any", []):
			var needs: Array = base.duplicate()
			needs.append(_cond(c as Array))
			if str((c as Array)[0]) == "yard_backlog":
				needs.append("stat:hexes_cleaned>=%d" % int((c as Array)[1]))
			add("research:%s<-any%d" % [id, i], needs, ["research:%s" % id, "flag:%s" % id], "systems/research.gd story_ready: `any` condition %s" % str(c))
			i += 1


## How many hubs (home included) the rocket tier must keep for the hub with this main-path order
## to be woken: PlanetSteps.steps_for's rule (RocketTiers.hub_limit(tier) >= order).
static func tier_for_order(order: int) -> int:
	var tier: int = 1
	while tier < RocketTiers.max_tier() and RocketTiers.hub_limit(tier) < order:
		tier += 1
	return tier


func _hubs(planet: String, walk: bool) -> void:
	var base: int = FarYard.rocket_base(planet)
	var prev_main: String = ""
	var n: int = 0
	for e: Dictionary in HubPlan.entries(planet):
		var site: int = int(e["site"])
		if HubPlan.is_home(planet, site):
			continue
		var a: String = "hub:%s:%d" % [planet, site]
		var main: bool = HubPlan.is_main(planet, site)
		n += 1
		# Seen: on foot (the journey: Garden Row is always a walk), or by rocket once the picker lists it.
		if site == base:
			add(a + ":seen<-walk", ["start"], [a + ":seen"], "story/objectives.gd walk_to (the journey): Lumi walks to the first_rocket base", true)
		elif walk:
			add(a + ":seen<-walk", ["start"], [a + ":seen"], "planet/sites/hub_purpose.gd needs_supply_upgrade: 'a walker might wake two optional towns'", true, ["walk"])
		var listed: Array = ["build:shuttle"]
		if main and prev_main != "":
			listed.append(prev_main + ":woken")
		elif not main:
			listed.append("hubs_main_awake:%s" % planet)
		add(a + ":seen<-rocket", listed, [a + ":seen"], "planet/sites/hub_plan.gd listed(): next main-path hub, extras after the main path", true)
		# Woken: the hub's local chain, the price, the rocket's supply limit.
		var needs: Array = [a + ":seen"]
		for s: Dictionary in HubPlan.chain(planet, site):
			match str(s["do"]):
				"clean":
					needs.append("stat:hexes_cleaned>=1")
				"build":
					needs.append("bench_ok")
				"robot":
					needs.append("research:salvage_logic")
				"outposts":
					needs.append("start")
		var tier: int = tier_for_order(int(e["order"])) if main else RocketTiers.max_tier() - 1
		if site != base and tier > 1:
			needs.append("rocket_tier>=%d" % tier)
		var gives: Array = [a + ":woken"]
		var piece: Variant = e.get("piece", null)
		if piece is Dictionary and str((piece as Dictionary).get("id", "")) != "":
			gives.append("piece:%s" % str(piece["id"]))
		if main:
			gives.append("stat:hubs_seen>=%d" % (int(e["order"]) - 1))
			gives.append("stat:hubs_woken>=%d" % (int(e["order"]) - 1))
		add(a + ":woken", needs, gives, "planet/sites/hub_plan.gd chain() + wake(); HubPlan.at_limit (rocket supply)", true)
		if main:
			add("stat:hubs_seen>=%d" % (int(e["order"]) - 1), [a + ":seen"], ["stat:hubs_seen>=%d" % (int(e["order"]) - 1)], "planet/sites/hub_plan.gd story_progress: the named hub seen")
			prev_main = a
		var gift: Variant = e.get("gift", null)
		if gift is Dictionary:
			var got: Array = []
			if str((gift as Dictionary).get("research", "")) != "":
				got.append("research:%s" % str(gift["research"]))
			if str((gift as Dictionary).get("flag", "")) != "":
				got.append("flag:%s" % str(gift["flag"]))
			got.append("gift:%s:%d" % [planet, site])
			add("gift:%s:%d" % [planet, site], [a + ":woken"], got, "planet/sites/hub_plan.gd grant(gift)", false, ["reward"])
	var all_main: Array = []
	for e: Dictionary in HubPlan.entries(planet):
		if HubPlan.is_main(planet, int(e["site"])) and not HubPlan.is_home(planet, int(e["site"])):
			all_main.append("hub:%s:%d:woken" % [planet, int(e["site"])])
	add("hubs_main_awake:%s" % planet, all_main, ["hubs_main_awake:%s" % planet], "planet/sites/hub_plan.gd restored_main >= main_total")


func _rocket() -> void:
	add("rocket", ["build:shuttle", "hub_level>=%d" % Hub.rocket_level()], ["rocket"], "scenes/slice.gd rocket_status: Hub.rocket_open(level) = level >= rocket_level() and rocket_built()")
	add("rocket_tier>=1", ["build:shuttle"], ["rocket_tier>=1", "stat:rocket_tier>=1"], "automation/hub.gd rocket_built(): the Shuttle build is Mk I")
	for t: int in range(2, RocketTiers.max_tier() + 1):
		var d: Dictionary = RocketTiers.def(t)
		var needs: Array = ["build:shuttle", "rocket_tier>=%d" % (t - 1)]
		if str(d.get("requires_research", "")) != "":
			needs.append("research:%s" % str(d["requires_research"]))
		add("rocket_tier>=%d" % t, needs, ["rocket_tier>=%d" % t, "stat:rocket_tier>=%d" % t], "automation/rocket_tiers.gd blocker(): can_refit, requires_research, cost", true)


## Clean-share levels worth an atom on planet k: its leave gate, its tools' `at`, every cap, 100%.
static func levels(k: int) -> Array[float]:
	var out: Array[float] = []
	var pid: String = str(Homeward.planet_def(k)["id"])
	var add_l := func(v: float) -> void:
		if v > 0.0 and not out.has(v):
			out.append(v)
	add_l.call(Homeward.leave_pct(k))
	add_l.call(float(Homeward.cfg().get("chart_at", 0.5)))
	for t: Dictionary in Homeward.tech_defs():
		if str(t.get("planet", "")) == pid:
			add_l.call(float(t.get("at", 0.25)))
	for pair: Variant in Homeward.planet_def(k).get("needs_tech", []):
		add_l.call(float((pair as Array)[1]))
	for d: Dictionary in Homeward.drive_defs():
		var pp: Variant = d.get("requires_planet_pct")
		if pp is Array and int((pp as Array)[0]) == k:
			add_l.call(float((pp as Array)[1]))
	add_l.call(1.0)
	out.sort()
	return out


func _system(repair: bool) -> void:
	var ps: Array = Homeward.planets()
	add("visited:verdance", ["start"], ["visited:verdance"], "the pod lands on Verdance")
	for k: int in ps.size():
		var pid: String = str(ps[k]["id"])
		for v: float in levels(k):
			var needs: Array = ["visited:%s" % pid]
			for pair: Variant in ps[k].get("needs_tech", []):
				if float((pair as Array)[1]) < v:
					needs.append("tech:%s" % str((pair as Array)[0]))
			add(pct_atom("clean", pid, v), needs, [pct_atom("clean", pid, v), pct_atom("stored", pid, v)],
				"systems/homeward.gd store_current: min(share, cap_for(k)) on the planet Lumi stands on", true)
		for t: Dictionary in Homeward.tech_defs():
			if str(t.get("planet", "")) == pid:
				add("tech:%s" % str(t["id"]), [pct_atom("stored", pid, float(t.get("at", 0.25)))], ["tech:%s" % str(t["id"])], "systems/homeward.gd grant_techs")
		add("restored:%s" % pid, [pct_atom("stored", pid, 1.0)], ["restored:%s" % pid], "systems/homeward.gd restored()")
		var gate: float = Homeward.leave_pct(k) if Homeward.leave_pct(k) > 0.0 else float(Homeward.cfg().get("chart_at", 0.5))
		var open: Array = [pct_atom("clean", pid, gate)]
		if k == 0 and repair:
			open.append("repairs:verdance")
		add("given:%s<-beat" % pid, open, ["given:%s" % pid], "systems/homeward_director.gd record_survey -> _exit_beat (queued until WREN is free)", false, ["talk"])
		add("given:%s<-restored" % pid, ["restored:%s" % pid] + (["repairs:verdance"] if k == 0 and repair else []), ["given:%s" % pid], "systems/story_arc.gd given(): restored(k)")
	# Verdance's workshops (repair_blocker): every main-path hub woken, its piece, the rocket built.
	var rep: Array = ["build:shuttle"]
	for e: Dictionary in HubPlan.entries("verdance"):
		var site: int = int(e["site"])
		if site == 0 or not HubPlan.is_main("verdance", site):
			continue
		rep.append("hub:verdance:%d:woken" % site)
		var piece: String = str((e.get("piece", {}) as Dictionary).get("id", ""))
		if piece != "":
			rep.append("piece:%s" % piece)
	add("repairs:verdance", rep if repair else ["start"], ["repairs:verdance"], "systems/homeward.gd repair_blocker()" if repair else "systems/homeward.gd first_repair_route() false (an older globe)")
	# Drives.
	var prev: String = ""
	for d: Dictionary in Homeward.drive_defs():
		var t: int = int(d["tier"])
		var needs: Array = [prev] if prev != "" else []
		var pp: Variant = d.get("requires_planet_pct")
		if pp is Array:
			var k: int = int((pp as Array)[0])
			var need: float = Homeward.leave_pct(k) if Homeward.leave_pct(k) > 0.0 else float((pp as Array)[1])
			needs.append(pct_atom("clean", str(ps[k]["id"]), need))
			if k == 0:
				needs.append("repairs:verdance")
		if bool(d.get("requires_home", false)):
			needs.append("meter_full")
		if float(d.get("requires_system", 0.0)) >= 1.0:
			needs.append("all_restored")
		add("drive>=%d" % t, needs, ["drive>=%d" % t, "stat:drive_tier>=%d" % t], "systems/homeward.gd drive_blocker(): data/homeward.json drive[%d]" % t, true)
		prev = "drive>=%d" % t
	# Flights to a new planet: the drive's reach and the previous planet's chart.
	for k: int in range(1, ps.size()):
		var pid: String = str(ps[k]["id"])
		var before: String = str(ps[k - 1]["id"])
		var gate: float = Homeward.leave_pct(k - 1) if Homeward.leave_pct(k - 1) > 0.0 else float(Homeward.cfg().get("chart_at", 0.5))
		var needs: Array = ["drive>=%d" % int(ps[k].get("nav", 5)), pct_atom("clean", before, gate), "visited:%s" % before]
		if k == 1:
			needs.append("repairs:verdance")
		needs.append("rocket")
		add("visited:%s" % pid, needs, ["visited:%s" % pid], "ui/system_map.gd launch_blocker -> Homeward.discovered / flight_blocker / reach_blocker", true)
		add("kit:%s" % pid, ["visited:%s" % pid], ["kit:%s" % pid, "research:salvage_logic", "bench_ok", "rocket"], "systems/homeward.gd apply_arrival (the arrival kit)")
	add("stat:planets_visited>=2", ["visited:%s" % str(ps[1]["id"])], ["stat:planets_visited>=2"], "systems/homeward.gd mirror_stats")
	var given: Array = []
	var restored: Array = []
	for p: Dictionary in ps:
		given.append("given:%s" % str(p["id"]))
		restored.append("restored:%s" % str(p["id"]))
	add("meter_full", given, ["meter_full"], "systems/story_arc.gd full(): data/story_arc.json gives sum to home.fuel / home.power")
	add("all_restored", restored, ["all_restored"], "systems/homeward.gd all_restored()")
	add("flag:home_last_seed", ["drive>=7"], ["flag:home_last_seed", "stat:last_seed>=1"], "systems/homeward_director.gd _build_home_site (drive >= 7) + _use_bed", true)
	add("done", ["drive>=7", "flag:home_last_seed"], ["done", "stat:homecoming>=1"], "systems/homeward_director.gd home_ready -> launch_home -> story/homecoming.gd", true)


func _goals() -> void:
	var prev: String = "card:chain_done"
	for d: Dictionary in PlanetSteps.goals(Economy.read_json("res://data/goals.json").get("goals", []), "verdance"):
		var id: String = str(d["id"])
		add("goal:%s" % id, [prev, cond_atom(d)], ["goal:%s" % id], "story/goals.gd: data/goals.json", false, ["reward"])


func _side_stats() -> void:
	for s: String in FREE_STATS:
		for r: Dictionary in rules.duplicate():
			for a: String in r["needs"]:
				if a.begins_with("stat:%s>=" % s):
					add(a, ["start"], [a], "Lumi's own work: no gate", true)
	for s: String in BALE_STATS:
		for r: Dictionary in rules.duplicate():
			for a: String in r["needs"]:
				if a.begins_with("stat:%s>=" % s):
					add(a, ["upgrade:baler>=1"], [a], "player/patch.gd: bales need the Baler", true)
	# Whatever is still asked for and has no producer: an activity outside this model.
	for r: Dictionary in rules.duplicate():
		for a: String in r["needs"]:
			if a.begins_with("clean:") and not by_give.has(a):
				add(a, ["visited:%s" % a.get_slice(":", 1).get_slice(">", 0)], [a], "a goal's own clean share, below every cap", true)
			if not by_give.has(a) and not facts.has(a):
				add(a, ["start"], [a], "not broken down by this model", true, ["side"])


# --- History (C253) ----------------------------------------------------------------------------

## What an older profile can already hold, as facts (call after build()). h: drive (int),
## visited ([planet ids] besides Verdance), stored ({planet id: share}). Mirrors production:
## clean_share = max(stored_pct, ...) so stored credit is clean credit (systems/homeward.gd
## clean_share); a visited planet keeps its route (flight_blocker); with the Orbital drive and
## Ochre on record the ship is recovered (planet/sites/orbit_sites.gd prepare_arrival ->
## orbit.rocket_owned -> YardBuilds.built("shuttle")). Tools are NOT facts here: they follow from
## stored credit through the same tech rule a live survey uses (Homeward.sanitize -> _grant_tools).
func add_history(h: Dictionary) -> void:
	var d: int = int(h.get("drive", 0))
	for t: int in range(5, d + 1):
		facts["drive>=%d" % t] = true
	var vis: Array = h.get("visited", [])
	for pid: String in vis:
		facts["visited:%s" % pid] = true
	if d >= 5 and vis.has(str(Homeward.planet_def(1)["id"])):
		facts["rocket"] = true
		facts["build:shuttle"] = true
	var st: Dictionary = h.get("stored", {})
	for pid: String in st:
		var k: int = Homeward.planet_index(pid)
		for v: float in levels(k):
			if v <= float(st[pid]) + 1e-9:
				facts[pct_atom("stored", pid, v)] = true
				facts[pct_atom("clean", pid, v)] = true


# --- Solve -------------------------------------------------------------------------------------

## Least fixpoint, by layers: a rule fires in the first round at whose start all its needs are had.
## off: rule ids or "tag:<t>" left out. only: if not empty, the rule ids allowed.
## Returns {have: {atom: round}, fired: {rule id: round}}.
var _wait: Dictionary = {}
var _uniq: Array = []
var _indexed: int = -1

func _index() -> void:
	if _indexed == rules.size():
		return
	_wait = {}
	_uniq = []
	for i: int in rules.size():
		var u: Dictionary = {}
		for n: String in rules[i]["needs"]:
			u[n] = true
		_uniq.append(u.keys())
		for n: String in u:
			if not _wait.has(n):
				_wait[n] = []
			(_wait[n] as Array).append(i)
	_indexed = rules.size()


func closure(off: Array = [], only: Dictionary = {}) -> Dictionary:
	_index()
	var have: Dictionary = {}
	for f: String in facts:
		have[f] = 0
	var fired: Dictionary = {}
	var cnt: PackedInt32Array = PackedInt32Array()
	cnt.resize(rules.size())
	var ready: Array = []
	for i: int in rules.size():
		var r: Dictionary = rules[i]
		if (not only.is_empty() and not only.has(r["id"])) or _is_off(r, off):
			cnt[i] = -1
			continue
		var miss: int = 0
		for n: String in _uniq[i]:
			if not have.has(n):
				miss += 1
		cnt[i] = miss
		if miss == 0:
			ready.append(i)
	var round_i: int = 0
	while not ready.is_empty():
		round_i += 1
		var fresh: Array = []
		for i: int in ready:
			fired[rules[i]["id"]] = round_i
			for g: String in rules[i]["gives"]:
				if not have.has(g):
					have[g] = round_i
					fresh.append(g)
		ready = []
		for a2: String in fresh:
			for i: int in _wait.get(a2, []):
				if cnt[i] > 0:
					cnt[i] -= 1
					if cnt[i] == 0:
						ready.append(i)
	return {"have": have, "fired": fired}


static func _is_off(r: Dictionary, off: Array) -> bool:
	if r["id"] in off:
		return true
	for t: String in r["tags"]:
		if ("tag:" + t) in off:
			return true
	return false


## Why an atom cannot be derived with `off` left out: the atoms on the way that have no live
## producer at all ("dry"), and the ones whose every live producer waits on another missing atom
## ("ring": a prerequisite cycle or a chain down to a dry atom).
func explain(goal: String, off: Array = []) -> Dictionary:
	var have: Dictionary = closure(off)["have"]
	var dry: Array = []
	var ring: Array = []
	var seen: Dictionary = {}
	var todo: Array = [goal]
	while not todo.is_empty():
		var a: String = todo.pop_back()
		if seen.has(a) or have.has(a):
			continue
		seen[a] = true
		var live: int = 0
		for ri: int in by_give.get(a, []):
			var r: Dictionary = rules[ri]
			if _is_off(r, off):
				continue
			live += 1
			for n: String in r["needs"]:
				if not have.has(n):
					todo.append(n)
		if live == 0:
			dry.append(a)
		else:
			ring.append(a)
	dry.sort()
	ring.sort()
	return {"dry": dry, "ring": ring}


## Cycles in the prerequisite graph (atom -> the atoms its producers need), as strongly connected
## components with more than one atom, or one atom needing itself. Tarjan, iterative.
func cycles(off: Array = []) -> Array:
	var adj: Dictionary = {}
	for r: Dictionary in rules:
		if _is_off(r, off):
			continue
		for g: String in r["gives"]:
			if not adj.has(g):
				adj[g] = {}
			for n: String in r["needs"]:
				(adj[g] as Dictionary)[n] = true
				if not adj.has(n):
					adj[n] = {}
	var index: Dictionary = {}
	var low: Dictionary = {}
	var on: Dictionary = {}
	var stack: Array = []
	var out: Array = []
	var counter: int = 0
	for root: String in adj:
		if index.has(root):
			continue
		var work: Array = [[root, 0]]
		while not work.is_empty():
			var top: Array = work[-1]
			var v: String = top[0]
			if int(top[1]) == 0:
				index[v] = counter
				low[v] = counter
				counter += 1
				stack.append(v)
				on[v] = true
			var ns: Array = (adj[v] as Dictionary).keys()
			var advanced: bool = false
			while int(top[1]) < ns.size():
				var w: String = ns[int(top[1])]
				top[1] = int(top[1]) + 1
				if not index.has(w):
					work.append([w, 0])
					advanced = true
					break
				elif on.has(w):
					low[v] = mini(int(low[v]), int(index[w]))
			if advanced:
				continue
			work.pop_back()
			if not work.is_empty():
				var parent: String = work[-1][0]
				low[parent] = mini(int(low[parent]), int(low[v]))
			if int(low[v]) == int(index[v]):
				var comp: Array = []
				while true:
					var w2: String = stack.pop_back()
					on.erase(w2)
					comp.append(w2)
					if w2 == v:
						break
				if comp.size() > 1 or (adj[v] as Dictionary).has(v):
					comp.sort()
					out.append(comp)
	return out


## The fewest player actions (rules with act) that prove `goal`, by branch and bound over the
## producer chosen for each atom; a choice is kept only if the chosen rules alone derive the goal
## (so no proof leans on a cycle). Returns {cost, rules: [ids in firing order], leaves}.
var _best_cost: int = 0
var _best: Dictionary = {}
var _leaves: int = 0
var _have_all: Dictionary = {}
var _off: Array = []
var _deadline: int = 0
## min_proof stops searching after this long; timed_out says the answer is then only an upper bound.
var budget_ms: int = 20000
var timed_out: bool = false


## A proof of `goal` without search: each atom takes its earliest-firing live producer (a rule that
## is not a player action wins a tie). The chosen rules alone derive the goal (asserted by the
## caller); the count of `act` rules is an upper bound on the shortest route.
func slice(goal: String, off: Array = []) -> Dictionary:
	var c: Dictionary = closure(off)
	if not c["have"].has(goal):
		return {"cost": -1, "rules": []}
	var fired: Dictionary = c["fired"]
	var chosen: Dictionary = {}
	var seen: Dictionary = {}
	var todo: Array = [goal]
	while not todo.is_empty():
		var a: String = todo.pop_back()
		if seen.has(a) or facts.has(a):
			continue
		seen[a] = true
		var best: Dictionary = {}
		for ri: int in by_give.get(a, []):
			var r: Dictionary = rules[ri]
			if not fired.has(r["id"]):
				continue
			if chosen.has(r["id"]):
				best = r
				break
			if best.is_empty() or int(fired[r["id"]]) < int(fired[best["id"]]) or (int(fired[r["id"]]) == int(fired[best["id"]]) and bool(best["act"]) and not bool(r["act"])):
				best = r
		chosen[best["id"]] = true
		for n: String in best["needs"]:
			todo.append(n)
	var ids: Array = chosen.keys()
	ids.sort_custom(func(x: String, y: String) -> bool:
		return int(fired[x]) < int(fired[y]) or (int(fired[x]) == int(fired[y]) and x < y))
	var cost: int = 0
	for id: String in ids:
		if bool(rule(id)["act"]):
			cost += 1
	return {"cost": cost, "rules": ids, "set": chosen}

func min_proof(goal: String, off: Array = []) -> Dictionary:
	_off = off
	_have_all = closure(off)["have"]
	if not _have_all.has(goal):
		return {"cost": -1, "rules": [], "leaves": 0}
	_best_cost = 1 << 30
	_best = {}
	_leaves = 0
	_deadline = Time.get_ticks_msec() + budget_ms
	timed_out = false
	_branch([goal], {}, {}, 0)
	if _best.is_empty():
		return {"cost": -1, "rules": [], "leaves": _leaves}
	var order: Dictionary = closure([], _best)["fired"]
	var ids: Array = _best.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(order.get(a, 0)) < int(order.get(b, 0)) or (int(order.get(a, 0)) == int(order.get(b, 0)) and a < b))
	return {"cost": _best_cost, "rules": ids, "leaves": _leaves}


func _branch(agenda: Array, chosen: Dictionary, proven: Dictionary, cost: int) -> void:
	if cost >= _best_cost:
		return
	if Time.get_ticks_msec() > _deadline:
		timed_out = true
		return
	var todo: Array = agenda.duplicate()
	var a: String = ""
	while not todo.is_empty():
		var c: String = todo.pop_back()
		if not facts.has(c) and not proven.has(c):
			a = c
			break
	if a == "":
		_leaves += 1
		if closure([], chosen)["have"].has(agenda[0]):
			_best_cost = cost
			_best = chosen.duplicate()
		return
	var options: Array = []
	for ri: int in by_give.get(a, []):
		var r: Dictionary = rules[ri]
		if _is_off(r, _off):
			continue
		var ok: bool = true
		for n: String in r["needs"]:
			if not _have_all.has(n):
				ok = false
				break
		if ok:
			options.append(r)
	# A rule already chosen proves it for free; else cheapest first.
	options.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var cx: int = 0 if chosen.has(x["id"]) else (1 if x["act"] else 0) + x["needs"].size()
		var cy: int = 0 if chosen.has(y["id"]) else (1 if y["act"] else 0) + y["needs"].size()
		return cx < cy)
	for r: Dictionary in options:
		var ch: Dictionary = chosen.duplicate()
		var pr: Dictionary = proven.duplicate()
		var add_cost: int = 0
		if not ch.has(r["id"]):
			ch[r["id"]] = true
			add_cost = 1 if r["act"] else 0
		for g: String in r["gives"]:
			pr[g] = true
		var next: Array = todo.duplicate()
		next.insert(0, agenda[0])
		for n: String in r["needs"]:
			next.append(n)
		_branch(next, ch, pr, cost + add_cost)


## Atoms this model takes from `start` without breaking them down (tag "side").
func assumptions() -> Array:
	var out: Array = []
	for r: Dictionary in rules:
		if "side" in r["tags"]:
			out.append(r["id"])
	out.sort()
	return out


func tagged(tag: String) -> Array:
	var out: Array = []
	for r: Dictionary in rules:
		if tag in r["tags"]:
			out.append(r["id"])
	return out


## Plain text: one line per rule, for the report and for diffing two builds.
func dump() -> PackedStringArray:
	var out: PackedStringArray = []
	for r: Dictionary in rules:
		out.append("%s <- %s%s%s" % [", ".join(PackedStringArray(r["gives"])), " & ".join(PackedStringArray(r["needs"])),
			"  [%s]" % ",".join(PackedStringArray(r["tags"])) if not (r["tags"] as Array).is_empty() else "", "  {act}" if r["act"] else ""])
	return out
