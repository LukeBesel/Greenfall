extends RefCounted
## F061: where the search starts. A fresh crash on each kind of ground, and saves an older build
## could have left behind: an honest save on every card with one older fact changed under it.

const Rig := preload("res://systems/fable/f061/story_rig.gd")
const Search := preload("res://tools/fable/f061/quest_search.gd")

## name -> [inland, local_route]
const GROUNDS: Dictionary = {
	"new landing (river, home side first)": [true, true],
	"river profile from before the home-side route": [true, false],
	"globe from before the river": [false, false],
}


## Older facts laid under an honest save. Each returns false when it changes nothing there.
static func tweaks() -> Dictionary:
	return {
		"bridge already repaired, banks never counted": func(_r: Rig) -> bool:
			if Bellford.bridge_fixed():
				return false
			GameState.flags[Bellford.FLAG_FIXED] = true
			return true,
		"banks counted, bridge never repaired": func(_r: Rig) -> bool:
			if GameState.flags.get(Bellford.FLAG_BANKS, false):
				return false
			GameState.flags[Bellford.FLAG_BANKS] = true
			return true,
		"river jobs forgotten (flags from before the crossing)": func(_r: Rig) -> bool:
			if not Bellford.bridge_fixed() and not GameState.flags.get(Bellford.FLAG_BANKS, false):
				return false
			GameState.flags.erase(Bellford.FLAG_FIXED)
			GameState.flags.erase(Bellford.FLAG_BANKS)
			return true,
		"banks flag lost, bridge kept": func(_r: Rig) -> bool:
			if not GameState.flags.get(Bellford.FLAG_BANKS, false):
				return false
			GameState.flags.erase(Bellford.FLAG_BANKS)
			return true,
		"rocket built at home by an older build": func(_r: Rig) -> bool:
			if Hub.rocket_built():
				return false
			YardBuilds.mark_built("shuttle")
			GameState.flags["shuttle_plans"] = true
			return true,
		"rocket plans open, no rocket (older order)": func(_r: Rig) -> bool:
			if GameState.flags.get("shuttle_plans", false):
				return false
			GameState.flags["shuttle_plans"] = true
			return true,
		"Juno found before her repair step": func(_r: Rig) -> bool:
			if GameState.flags.get("glim_repaired", false):
				return false
			GameState.flags["glim_repaired"] = true
			return true,
		"Bot Bay from before workbench tiers (no Salvage Logic)": func(r: Rig) -> bool:
			if r.fleet.robot_total() < 1 or not Research.has("salvage_logic"):
				return false
			GameState.flags.erase("bench_tier")
			(GameState.flags["research"]["done"] as Array).erase("salvage_logic")
			Research._mods_size = -1
			return true,
		"Haul Bug plans from an older build, nothing asked": func(_r: Rig) -> bool:
			if Research.has("haul_rig") or not Research.has("salvage_logic"):
				return false
			Research.grant("haul_rig")
			return true,
		"step counter from the order before the walk": func(r: Rig) -> bool:
			var now: Array[String] = []
			for d: Dictionary in r.o.chain:
				now.append(str(d["id"]))
			var before: Array[String] = now.duplicate()
			before.erase("shuttle")
			before.insert(before.find("hub_fly_2"), "shuttle")
			var id := now[r.o.step] if r.o.step < now.size() else ""
			if id == "" or before.find(id) == r.o.step:
				return false
			GameState.flags["objective_step"] = before.find(id)
			GameState.flags.erase("objectives_journey")
			return true,
	}


## The honest saves of one ground: the first state on each card when the card is followed.
static func honest(search: Search) -> Dictionary:
	var out: Dictionary = {}
	var k := search.start
	var guard := 0
	while not bool(search.nodes[k].done) and guard < 400:
		guard += 1
		var id := str(search.nodes[k].card)
		if not out.has(id):
			out[id] = search.nodes[k].snap
		var f := search.follow(k)
		if bool(f.stuck):
			break
		k = f.to
	return out


static func _findings(search: Search, name: String, lines: Array[String], totals: Dictionary, verbose: bool) -> void:
	var dead := search.dead_ends()
	var dead_set: Dictionary = {}
	for k: String in dead:
		dead_set[k] = true
	var lost := search.misdirected(dead_set)
	var back := search.steps_back()
	var route := search.card_route()
	totals.starts += 1
	totals.states += search.order.size()
	totals.dead += dead.size()
	totals.misdirected += lost.size()
	totals.back += back.size()
	var trip: bool = int(route.crossings) > 1
	if trip:
		totals.trips += 1
	var clean := dead.is_empty() and lost.is_empty() and back.is_empty() and not trip and str(route.stuck_at) == "" and not search.truncated
	if clean and not verbose:
		return
	lines.append("%s: %d states%s, dead ends %d, misdirected cards %d, steps back %d, river crossings by the card %d (%s)" % [name,
		search.order.size(), " (CUT SHORT)" if search.truncated else "", dead.size(), lost.size(), back.size(), int(route.crossings), " > ".join(route.sides)])
	if verbose or trip:
		lines.append("    cards: " + " > ".join(route.cards))
	if not dead.is_empty():
		lines.append("    shortest dead end: " + "; ".join(search.trace(dead[0])))
	if not lost.is_empty():
		var by_card: Dictionary = {}
		for k: String in lost:
			var c := str(search.nodes[k].card)
			if not by_card.has(c):
				by_card[c] = k
		for c: String in by_card:
			lines.append("    card '%s' cannot be moved by its own job: %s" % [c, "; ".join(search.trace(by_card[c]))])
	if not back.is_empty():
		var t: String = search.nodes[back[0]].out["continue"]
		lines.append("    Continue steps back from step %d to %d: %s" % [int(search.nodes[back[0]].step), int(search.nodes[t].step), "; ".join(search.trace(back[0]))])


static func run_all(rig: Rig, verbose: bool = false, grounds: Array = [], with_tweaks: bool = true, budget: int = 2) -> Dictionary:
	var lines: Array[String] = []
	var totals := {"starts": 0, "states": 0, "dead": 0, "misdirected": 0, "back": 0, "trips": 0}
	for ground: String in GROUNDS:
		if not grounds.is_empty() and ground not in grounds:
			continue
		var cfg: Array = GROUNDS[ground]
		rig.fresh(bool(cfg[0]), bool(cfg[1]))
		var search := Search.new(rig)
		search.explore(true, budget)
		_findings(search, "fresh crash, " + ground, lines, totals, true)
		print("[f061] explored %s: %d states" % [ground, search.order.size()])
		if not with_tweaks:
			continue
		var saves := honest(search)
		var all := tweaks()
		for card: String in saves:
			for tweak: String in all:
				rig.restore(saves[card], true)
				if not bool((all[tweak] as Callable).call(rig)):
					continue
				rig.load_story()
				var s2 := Search.new(rig)
				s2.explore(true, 0)
				var label := "%s | save on '%s' | %s" % [ground, card, tweak]
				if s2.dead_ends().is_empty():
					_findings(s2, label, lines, totals, verbose)
					continue
				# The card's own job goes nowhere. Is there any way out at all?
				var first: Dictionary = s2.nodes[s2.start].snap
				rig.restore(first, true)
				var wide := Search.new(rig)
				wide.max_nodes = 12000
				wide.explore(false, 4)
				_findings(wide, label + " | card's own job goes nowhere, any four other moves allowed", lines, totals, true)
	var out := totals.duplicate()
	out["lines"] = lines
	return out
