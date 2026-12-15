extends RefCounted
## [F061] Search of quest states from the crash to Garden Row on systems/fable/f061/quest_world.gd.
##
## From a start state it visits every state a player can reach by following the card, with up to
## `budget` moves the card did not ask for (any move the game allows, in any order). In each state:
##   blank   the card is empty before Garden Row is done
##   stuck   the card asks for a move this state does not allow, and no other asked move is open
##   loop    following the card from here comes back to a state it already passed
##   back    a move lowered the saved step
##   reload  Continue changes the saved step or the card
##   coil    a rocket stands that this save did not start with, and the Windpump is still asleep
## and the trip the card makes (bank and Garden Row visits) is recorded for each state.
## Every finding carries the shortest list of moves that reaches it (fewest off-card moves first).

const QuestWorld := preload("res://systems/fable/f061/quest_world.gd")

var q: QuestWorld
var states: Dictionary = {}  # key -> {s, parent, move, off, card}
var next_on_card: Dictionary = {}  # key -> [key, move] following the card
var findings: Array[Dictionary] = []
var limit := 60000
var hit_limit := false
var rocket_at_start := false


func _init(world: QuestWorld) -> void:
	q = world


## The moves the card in the current state asks for, most direct first. Each is a move name of
## QuestWorld. Standing in the wrong place adds the trip there (see _go).
func asked() -> Array[String]:
	if q.can("repair_bench"):
		return ["repair_bench"]  # the restart checklist comes before every bench job
	var def: Dictionary = q.card()
	match str(def.get("id", "")):
		"dump3":
			return ["dump"]
		"compartment":
			return ["buy_chest"]
		"baler":
			return ["buy_baler"]
		"power":
			return ["sell"]
		"tower", "tower2":
			return ["tower"]
		"glim":
			return ["juno"]
		"hex", "hex3", "hex10", "hex20":
			return ["clean"]
		"bench2":
			if BenchTiers.block_reason(q.world) == "":
				return ["bot_bay"]
			return ["tower"] if SignalTower.tier() < 1 else ["clean"]  # the card shows the reason
		"robot":
			return ["scoopie"]
		"robot2":
			return ["haulbug", "scoopie"] if def.get("_partner") == "haulbug" else ["scoopie"]
		"haul":
			if Research.robot_unlocked("haulbug"):
				return ["haulbug"]
			return ["clean", "wait"]  # "Keep cleaning. WREN is looking for Haul Bug plans."
		"base2":
			return ["base2"]
		"wend_approach", "wend_west":
			return ["west_bank"]
		"wend_repair":
			return ["bridge"]
		"wend_east":
			return ["east_bank"]
		"hub_fly_2":
			return ["walk"]
		"hub_wake_2":
			if q.supply_short(q.garden_site):
				return ["mk2"]  # the card shows the rocket's supply limit and the bench row
			return ["garden_work"] if not q.garden_next().is_empty() else ["wake"]
	return []


const PLACE: Dictionary = {"east_bank": QuestWorld.EAST, "walk": QuestWorld.GARDEN_BANK, "wake": QuestWorld.GARDEN,
	"garden_work": QuestWorld.GARDEN, "wait": ""}


## The one move that follows the card now: the asked move if Lumi stands where it happens, else the
## next leg of the trip there. "" when nothing asked can be done or travelled to.
func card_move() -> String:
	for want: String in asked():
		var place: String = PLACE.get(want, QuestWorld.WEST)
		if place == "" or place == q.loc:
			if q.can(want):
				return want
			continue
		var leg := _go(place)
		if leg != "" and q.can(leg):
			return leg
	return ""


func _go(place: String) -> String:
	if q.loc == QuestWorld.GARDEN:
		return "walk_home"
	if place == QuestWorld.GARDEN:
		return "walk" if q.loc == QuestWorld.GARDEN_BANK else "cross"
	return "cross"


## Visits every state within `budget` off-card moves of `start`. Returns the number of states.
func explore(start: Dictionary, budget: int, name: String = "") -> int:
	states.clear()
	next_on_card.clear()
	findings.clear()
	hit_limit = false
	q.restore(start)
	rocket_at_start = Hub.rocket_built()
	var k0 := q.key(start)
	states[k0] = {"s": start, "parent": "", "move": "", "off": 0}
	var layers: Array = []
	for i: int in budget + 1:
		layers.append([])
	(layers[0] as Array).append(k0)
	for off: int in budget + 1:
		var queue: Array = layers[off]
		var at := 0
		while at < queue.size():
			var k: String = queue[at]
			at += 1
			if int(states[k].off) != off:
				continue  # reached again with fewer off-card moves
			_visit(k, off, budget, layers, name)
			if states.size() >= limit:
				hit_limit = true
				return states.size()
	_loops(name)
	return states.size()


func _visit(k: String, off: int, budget: int, layers: Array, name: String) -> void:
	var node: Dictionary = states[k]
	q.restore(node.s)
	var id := q.card_id()
	node["card"] = id
	if Hub.rocket_built() and not HubPlan.woken(q.garden_site) and not rocket_at_start:
		_find("coil", k, name, "the rocket is built before the lift coil is recovered (card '%s')" % id)
	if q.arrived():
		return
	if id == "":
		_find("blank", k, name, "no card at saved step '%s'" % q.step_id())
	# Continue from here.
	q.make("reload")
	var after := q.snapshot()
	if int(after.step) != int(node.s.step) or q.card_id() != id:
		_find("reload", k, name, "Continue moves the card from '%s' to '%s'" % [id, q.card_id()])
	q.restore(node.s)
	var follow := card_move()
	if follow == "":
		_find("stuck", k, name, "card '%s' asks for %s, which this state does not allow" % [id, str(asked())])
	for move: String in QuestWorld.MOVES:
		if move == "reload":
			continue
		var on_card := move == follow
		if not on_card and off >= budget:
			continue
		q.restore(node.s)
		if not q.can(move):
			continue
		q.make(move)
		var s2 := q.snapshot()
		var k2 := q.key(s2)
		if int(s2.step) < int(node.s.step):
			_find("back", k, name, "'%s' takes the saved step from %d to %d" % [move, int(node.s.step), int(s2.step)])
		if on_card:
			next_on_card[k] = [k2, move]
		var cost := off + (0 if on_card else 1)
		if not states.has(k2) or int(states[k2].off) > cost:
			states[k2] = {"s": s2, "parent": k, "move": move if on_card else "*" + move, "off": cost}
			(layers[cost] as Array).append(k2)


## Following the card from every visited state must end past Garden Row without a repeat.
func _loops(name: String) -> void:
	var fate: Dictionary = {}  # key -> true (arrives) / false
	for k0: String in states:
		var path: Array[String] = []
		var k := k0
		var ok := true
		while true:
			if fate.has(k):
				ok = fate[k]
				break
			if k in path:
				_find("loop", k, name, "the card leads back to this state")
				ok = false
				break
			path.append(k)
			if not next_on_card.has(k):
				q.restore(states[k].s)
				ok = q.arrived()
				break
			k = next_on_card[k][0]
		for p: String in path:
			fate[p] = ok


func _find(kind: String, k: String, name: String, detail: String) -> void:
	findings.append({"kind": kind, "start": name, "detail": detail, "trace": trace(k), "off": int(states[k].off)})


## The moves from the start to state `k`. A leading * marks a move the card did not ask for.
func trace(k: String) -> Array[String]:
	var out: Array[String] = []
	while states.has(k) and str(states[k].parent) != "" or (states.has(k) and str(states[k].move) != ""):
		out.push_front(str(states[k].move))
		k = str(states[k].parent)
	return out


## The moves the card asks for from state `k` until Garden Row is done (or it cannot go on).
func card_path(k: String) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	while next_on_card.has(k) and not seen.has(k):
		seen[k] = true
		out.append(str(next_on_card[k][1]))
		k = next_on_card[k][0]
	return out


## Where a list of moves takes Lumi, as letters: H home bank, E east bank, G Garden Row.
static func trip(moves: Array[String], from: String = QuestWorld.WEST) -> String:
	var at := from
	var out := _letter(at)
	for m: String in moves:
		match m.trim_prefix("*"):
			"cross":
				at = QuestWorld.EAST if at == QuestWorld.WEST else QuestWorld.WEST
			"walk":
				at = QuestWorld.GARDEN
			"walk_home":
				at = QuestWorld.GARDEN_BANK
			_:
				continue
		out += _letter(at)
	return out


static func _letter(place: String) -> String:
	return {QuestWorld.WEST: "H", QuestWorld.EAST: "E", QuestWorld.GARDEN: "G"}[place]


## Whole trips (the way here plus the card's way on) of every visited state, counted by shape.
func trips() -> Dictionary:
	var out: Dictionary = {}
	for k: String in states:
		var whole: Array[String] = trace(k)
		whole.append_array(card_path(k))
		var t := trip(whole, str(_root().loc))
		out[t] = int(out.get(t, 0)) + 1
	return out


func _root() -> Dictionary:
	for k: String in states:
		if str(states[k].parent) == "" and str(states[k].move) == "":
			return states[k].s
	return {}


func count(kind: String) -> int:
	var n := 0
	for f: Dictionary in findings:
		if f.kind == kind:
			n += 1
	return n


## The finding of `kind` with the fewest off-card moves, then the fewest moves.
func shortest(kind: String) -> Dictionary:
	var best: Dictionary = {}
	for f: Dictionary in findings:
		if f.kind != kind:
			continue
		if best.is_empty() or int(f.off) < int(best.off) or (int(f.off) == int(best.off) and (f.trace as Array).size() < (best.trace as Array).size()):
			best = f
	return best


# --- Older saves --------------------------------------------------------------------------------

const BEFORE_WALK := "before the walk"
## The goal orders a save can come from, oldest first, with the version flags it carries.
const FAMILIES: Dictionary = {
	"v3 order": ["objectives_v2", "objectives_v3"],
	"v4 order": ["objectives_v2", "objectives_v3", "objectives_v4"],
	BEFORE_WALK: ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5"],
	"today": ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5", "objectives_journey"],
}
## The river and bridge a save can carry. west/east are clean blocks in sixteenths of the legacy
## repair mark, set in old_saves.
const RIVERS: Array[String] = ["no river", "old shore", "bridge down", "bridge up, east bank untouched", "both banks done", "new route"]


func order_of(family: String) -> Array[String]:
	var now: Array[String] = []
	for d: Dictionary in q.ob.chain:
		now.append(str(d.get("id", "")))
	match family:
		"v3 order":
			return Objectives.ORDER_V3
		"v4 order":
			return Objectives.ORDER_V4
		BEFORE_WALK:
			var before := now.duplicate()
			before.erase("shuttle")
			before.insert(before.find("hub_fly_2"), "shuttle")
			return before
	return now


## What a save holds once it has finished step `id` (of any goal order).
func _done(d: Dictionary, id: String, old_rocket: bool) -> void:
	var flags: Dictionary = d.flags
	var stats: Dictionary = d.stats
	match id:
		"dump3":
			stats["junk_dumps"] = 3
		"compartment":
			d.upgrades["compartment_size"] = 1
			stats["upgrades_bought"] = int(stats.get("upgrades_bought", 0)) + 1
		"scoop_size":
			d.upgrades["scoop_size"] = 1
		"baler":
			d.upgrades["baler"] = 1
		"power":
			stats["cubes_cashed"] = 3
		"tower":
			flags["signal_tower"] = 1
		"glim":
			flags["glim_ready"] = true
			flags["glim_repaired"] = true
			flags["yard_global"] = {"glim": true}
		"hex", "hex2", "hex3", "hex10", "hex20":
			stats["hexes_cleaned"] = maxi(int(stats.get("hexes_cleaned", 0)), {"hex": 1, "hex2": 2, "hex3": 3, "hex10": 10, "hex20": 20}[id])
		"bench2":
			flags["bench_tier"] = 2
			flags["research"] = {"done": ["salvage_logic"], "queue": [], "active": {}}
		"robot", "robot2":
			d.robots["scoopie"] = 1 if id == "robot" else 2
			stats["robots_built"] = int(d.robots.scoopie) + int(d.robots.haulbug)
			flags["first_robot_t"] = 0.0
			stats["time_played"] = 3600.0
		"seed":
			flags["seeds_unlocked"] = true
			stats["plants_planted"] = 1
		"haul":
			d.robots["haulbug"] = 1
			stats["robots_built"] = int(d.robots.scoopie) + 1
			flags["haul_requested"] = true
			flags["haul_rig"] = true
			(flags["research"].done as Array).append("haul_rig")
		"base2":
			d.world["hub_level"] = 2
		"shuttle":
			flags["shuttle_plans"] = true
			if old_rocket:
				(flags["yard_global"] as Dictionary)["shuttle"] = true
		"hub_fly_2":
			d.orbit["hub_plan"] = {str(q.garden_site): {"seen": true}}
			stats["hubs_seen"] = 1
			if old_rocket or not flags.has("objectives_v4"):
				d.orbit["rocket_owned"] = true  # it flew there


## Every older save this search starts from: each goal order, each step up to "Recover the lift
## coil", each river state, and (where the order had it) a rocket already built at home.
func old_saves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for family: String in FAMILIES:
		var order := order_of(family)
		for river: String in RIVERS:
			if river == "new route" and family != "today":
				continue
			for rocket: bool in [false, true]:
				if rocket and (not order.has("shuttle") or order.find("shuttle") > order.find("hub_fly_2")):
					continue
				var built_early: bool = order.has("shuttle") and order.find("shuttle") < order.find("hub_fly_2")
				for i: int in order.find("hub_wake_2") + 1:
					# In these orders the rocket was built at home before the first flight.
					if built_early and rocket != (i > order.find("shuttle")):
						continue
					var d := {"flags": {"objective_step": i, "onboard_brief": true}, "stats": {}, "world": {}, "orbit": {},
						"upgrades": {}, "robots": {"scoopie": 0, "haulbug": 0}, "river": river != "no river", "inland": river != "old shore",
						"west": 0, "east": 0}
					for f: String in FAMILIES[family]:
						d.flags[f] = true
					if i > 0:
						d.world["camp"] = {"bench": true, "built": {}}
					for j: int in i:
						_done(d, order[j], rocket)
					if order[i] == "shuttle":
						d.flags["shuttle_plans"] = true  # set as that step started
					match river:
						"bridge up, east bank untouched":
							d.flags[Bellford.FLAG_FIXED] = true
							d["west"] = 16
						"both banks done":
							d.flags[Bellford.FLAG_FIXED] = true
							d.flags[Bellford.FLAG_BANKS] = true
							d["west"] = 32
							d["east"] = 12
						"new route":
							d.flags["wend_local_route"] = true
					out.append({"name": "%s, on '%s', %s%s" % [family, order[i], river, ", rocket built at home" if rocket else ""], "save": d,
						"family": family, "step": order[i], "river": river, "rocket": rocket})
	return out


# --- Things a player does before the card asks -----------------------------------------------

## Whole errands a player can run early, as lists of moves. The search starts again from the state
## after each one, at every point of the card's own path.
const DETOURS: Dictionary = {
	"looks at Garden Row": ["walk", "walk_home"],
	"cleans one hex at Garden Row": ["walk", "garden_work", "walk_home"],
	"builds Garden Row's bench": ["walk", "garden_work", "garden_work", "walk_home"],
	"builds Garden Row's Bot Bay": ["walk", "garden_work", "garden_work", "garden_work", "walk_home"],
	"hires at Garden Row": ["walk", "garden_work", "garden_work", "garden_work", "garden_work", "walk_home"],
	"readies the Windpump": ["walk", "garden_work", "garden_work", "garden_work", "garden_work", "garden_work", "walk_home"],
	"wakes the Windpump": ["walk", "garden_work", "garden_work", "garden_work", "garden_work", "garden_work", "wake", "walk_home"],
	"wakes another town": ["other_town"],
	"wakes two other towns": ["other_town", "other_town"],
	"wakes two other towns and the Windpump": ["other_town", "other_town", "walk", "garden_work", "garden_work", "garden_work", "garden_work", "garden_work", "wake", "walk_home"],
	"repairs the bridge": ["west_bank", "west_bank", "bridge"],
	"finishes both banks": ["west_bank", "west_bank", "bridge", "cross", "east_bank", "cross"],
}


## The states of the card's own path from `start` (which must be explored with budget 0 first).
func card_states(start: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var k := q.key(start)
	var seen: Dictionary = {}
	while states.has(k) and not seen.has(k):
		seen[k] = true
		out.append(states[k].s)
		if not next_on_card.has(k):
			break
		k = next_on_card[k][0]
	return out


## The state after running `moves` from `from` (moves the state does not allow are left out), and
## the moves that were made.
func after(from: Dictionary, moves: Array) -> Dictionary:
	q.restore(from)
	var made: Array[String] = []
	for m: String in moves:
		if q.can(m):
			q.make(m)
			made.append(m)
	return {"s": q.snapshot(), "made": made}
