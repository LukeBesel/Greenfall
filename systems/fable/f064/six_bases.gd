extends RefCounted
## [F064] The first six bases of Verdance as a scheduling problem, filled from the game's own data
## and rules (read only):
## - the goal card's order: data/objectives.json from hub_fly_2 on, data/goals.json from base_4 to
##   hub_wake_6, and the Wend's three jobs (Bellford.crossing_task) in front of the walk;
## - places: HubPlan.entries("verdance") up to HubPlan.main_total, plus the east bank's town;
## - links: on foot before the rocket (metres from tools/fable/f064/six_ground.gd over
##   data/patch.json move_speed; the east bank only over the repaired bridge or round the Wend);
##   by rocket after it, to the bases the rocket lists (HubPlan.listed: home, a base already seen,
##   the next base of the main path) and that it can supply (HubPlan.at_limit, RocketTiers.hub_limit);
## - a launch: the tier's countdown, HubHop.duration(), and before it whatever is left of the
##   recharge the launch before started (RocketTiers.mark_launched / recharge_left);
## - story dependencies: the walk waits for the banks (Objectives, crossing_due), the rocket for
##   the Windpump (FarYard.rocket_wanted), a refit for the rocket (RocketTiers.can_refit), base
##   levels one after the other;
## - where a bench job can be done: `bench` "any" = home or an awake base's own bench (what
##   Objectives._resolve does today), "home" = the home bench only (what it does when the base has
##   no bench, and what a player does who flies home to upgrade);
## - when an upgrade can be paid: `money` "card" = no sooner than the wake the card puts in front
##   of it (prices rise 9,000, 60,000, 100,000, 150,000 cubes), "free" = any time.

const Scheduler := preload("res://systems/fable/f064/route_scheduler.gd")
const PLANET := "verdance"
const WEND: Array[String] = ["wend_approach", "wend_repair", "wend_east"]
const BENCH: Array[String] = ["tower2", "research1", "rocket_tier_2", "base3", "base_4", "rocket_tier_3", "base_5"]
const WHEREVER: Array[String] = ["hex20"]

var bases: Array[Dictionary] = []
var east_bank := -1
var foot_open: Array = []
var foot_closed: Array = []
var speed := 4.6
var card: Array[String] = []
var rocket_place := -1
## A save whose west bank is still under the banks goal once the east bank is done gets the
## west bank again (Bellford.crossing_task "wend_west"): true puts that job on the card.
var west_again := false


## tables: six_ground.gd tables() run twice, {open: foot table with the bridge, closed: without}.
func load_rules(open: Array, closed: Array) -> void:
	bases.clear()
	for e: Dictionary in HubPlan.entries(PLANET):
		if int(e.get("order", 99)) <= HubPlan.main_total(PLANET):
			bases.append(e)
	east_bank = bases.size()
	foot_open = open
	foot_closed = closed
	speed = _find(Economy.read_json("res://data/patch.json"), "move_speed", 4.6)
	var rb := FarYard.rocket_base(PLANET)
	for i: int in bases.size():
		if int(bases[i].site) == rb:
			rocket_place = i
	card = card_order(west_again)


static func _find(d: Variant, key: String, def: float) -> float:
	if d is Dictionary:
		if (d as Dictionary).has(key):
			return float((d as Dictionary)[key])
		for v: Variant in (d as Dictionary).values():
			var got := _find(v, key, NAN)
			if not is_nan(got):
				return got
	return def


## The card's jobs from the first one that needs a trip, in the order the card gives them.
static func card_order(with_west: bool = false) -> Array[String]:
	var out: Array[String] = []
	out.append_array(WEND)
	if with_west:
		out.append("wend_west")
	var on := false
	for o: Variant in (Economy.read_json("res://data/objectives.json") as Dictionary).get("objectives", []):
		var id := str((o as Dictionary).get("id", ""))
		on = on or id == "hub_fly_2"
		if on:
			out.append(id)
	on = false
	for g: Variant in (Economy.read_json("res://data/goals.json") as Dictionary).get("goals", []):
		var id := str((g as Dictionary).get("id", ""))
		on = on or id == "base_4"
		if on:
			out.append(id)
		if id == "hub_wake_6":
			break
	return out


static func tier_of(done: Dictionary) -> int:
	return 3 if done.has("rocket_tier_3") else (2 if done.has("rocket_tier_2") else 1)


## The lowest rocket tier that lets base `order` of the main path be flown to and woken:
## HubPlan.at_limit is woken far bases + 1 >= RocketTiers.hub_limit, with order - 2 awake by then.
static func tier_for(order: int) -> int:
	for t: int in range(1, RocketTiers.max_tier() + 1):
		if order - 1 < RocketTiers.hub_limit(t):
			return t
	return RocketTiers.max_tier()


func place_names() -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in bases:
		out.append(str(e.get("name", e.id)))
	out.append("East bank")
	return out


func scheduler(bench: String = "any", money: String = "card") -> Scheduler:
	var s := Scheduler.new()
	s.places = place_names()
	var stage := ""
	for id: String in card:
		var job := {"id": id, "at": [] as Array[int], "at_needs": {}, "needs": [] as Array[String], "long": false}
		var needs: Array[String] = job.needs
		if id == "wend_west":
			(job.at as Array[int]).append(0)
			needs.append("wend_east")
			job.long = true
		elif id in WEND:
			var k := WEND.find(id)
			(job.at as Array[int]).append(east_bank if id == "wend_east" else 0)
			if k > 0:
				needs.append(WEND[k - 1])
			job.long = true
		elif id.begins_with("hub_fly_") or id.begins_with("hub_wake_"):
			var order := int(id.get_slice("_", 2))
			(job.at as Array[int]).append(order - 1)
			if id.begins_with("hub_wake_"):
				needs.append("hub_fly_%d" % order)
				job.long = true
				stage = id
			elif order == 2:
				needs.append("wend_west" if "wend_west" in card else WEND[WEND.size() - 1])
			elif order - 1 == rocket_place + 1:
				needs.append("shuttle")
			else:
				needs.append("hub_wake_%d" % (order - 1))
			if tier_for(order) > 1:
				needs.append("rocket_tier_%d" % tier_for(order))
		elif id == "shuttle":
			(job.at as Array[int]).append(rocket_place)
			needs.append("hub_wake_%d" % (rocket_place + 1))
			job.long = true
		elif id in BENCH:
			(job.at as Array[int]).append(0)
			if bench == "any":
				for p: int in range(1, bases.size()):
					(job.at as Array[int]).append(p)
					job.at_needs[p] = "hub_wake_%d" % (p + 1)
			match id:
				"rocket_tier_2":
					needs.append("shuttle")
				"rocket_tier_3":
					needs.append("rocket_tier_2")
				"base_4":
					needs.append("base3")
				"base_5":
					needs.append("base_4")
			job.long = id == "research1"
			if money == "card" and stage != "" and stage not in needs:
				needs.append(stage)
		elif id in WHEREVER:
			if money == "card" and stage != "":
				needs.append(stage)
		else:
			push_error("F064: a card step this model does not know: %s" % id)
		s.jobs.append(job)
	s.leg = _leg
	s.settle = _settle
	s.setup()
	return s


## Whether the rocket lists place `to` (HubPlan.listed, and orbit_sites' at_limit rule for a new base).
func listed(to: int, done: Dictionary) -> bool:
	if to == 0 or to >= bases.size():
		return to == 0
	if done.has("hub_fly_%d" % (to + 1)):
		return true
	var before := "shuttle" if to == rocket_place + 1 else "hub_wake_%d" % to
	return done.has(before) and tier_of(done) >= tier_for(to + 1)


func _leg(from: int, to: int, done: Dictionary, owed: float) -> Dictionary:
	if done.has("shuttle"):
		if not listed(to, done) or from >= bases.size():
			return {}
		var t := RocketTiers.def(tier_of(done))
		var fly := float(t.get("countdown_s", 0.0)) + HubHop.duration()
		return {"s": owed + fly, "mode": "fly", "m": 0.0, "wait": owed, "owed": float(t.get("recharge_s", 0.0))}
	var m := float(((foot_open if done.has("wend_repair") else foot_closed)[from] as Array)[to])
	if m < 0.0:
		return {}
	return {"s": m / speed, "mode": "walk", "m": m, "wait": 0.0, "owed": 0.0}


func _settle(done: Dictionary, owed: float) -> float:
	return minf(owed, float(RocketTiers.def(tier_of(done)).get("recharge_s", 0.0)))


## The card's order against the best order under the same rules.
func compare(bench: String = "any", money: String = "card") -> Dictionary:
	var s := scheduler(bench, money)
	var c: Dictionary = s.follow(card, 0)
	var b: Dictionary = s.best(0)
	return {"bench": bench, "money": money, "card_ok": bool(c.ok), "card_why": str(c.get("why", "")), "best_ok": bool(b.ok),
		"card": s.tally(c.steps, 0), "best": s.tally(b.steps, 0), "best_order": s.order_of(b.steps), "states": s.states,
		"card_steps": c.steps, "best_steps": b.steps}
