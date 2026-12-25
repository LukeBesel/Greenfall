class_name Goals
extends Node
## The goal chain (data/goals.json): always a few next things to do, in an order that teaches
## clean -> bale -> upgrade -> robots -> command zones -> plant -> watering robots -> sustain ->
## base levels -> rocket. The first `visible` unfinished goals are current; a current goal whose
## condition holds completes (one per beat, so a backlog cascades), pays its reward and the next
## one slides in. Completed ids persist in GameState.flags["goals_done"].

signal completed(index: int)

const BEAT_S: float = 0.7
const Settlement := preload("res://systems/settlement.gd")  # [x018] one-shot Parts receipts

## From this share of a later planet on, too little trash is left to ask for bales by hand.
const NO_BALES_FROM: float = 0.9

var world: Node
var cfg: Dictionary
var chain: Array = []
var visible_count: int = 3
var _done: Dictionary = {}
var _tick: float = 0.0
var _return_pending := false
var _route_start := -1
var _route_end := ""
## [v1guide] One goal timeline (owner 2026-11-08): when the story Objectives drive the chain they
## show one goal at a time on the objective card and complete it themselves; Goals never ticks on
## its own then (no goal finishing in the background while a story step is up).
var driven: bool = false
## [v1guide] Set on a quiet completion (absorb): the HUD skips its own toast for those.
var quiet: bool = false


func _ready() -> void:
	load_chain()
	EventBus.junk_scooped.connect(_on_junk_scooped)  # [v9a] a method: a lambda using no member outlived the node (one more per world load)


func _on_junk_scooped(_t: String, _p: Vector3) -> void:
	GameState.inc_stat("junk_scooped")


func load_chain() -> void:
	cfg = Economy.read_json("res://data/goals.json")
	chain = PlanetSteps.goals(cfg.get("goals", []))  # [v7planet] the shared hub goals are left out where a planet has its own
	chain = chain.filter(func(g: Variant) -> bool: return not Homeward.goal_hidden(str((g as Dictionary).get("id", ""))))  # [v7play] goals for a planet not open yet
	visible_count = int(cfg.get("visible", 3))
	_done.clear()
	for id: Variant in GameState.flags.get("goals_done", []):
		_done[str(id)] = true
	_route_start = -1
	_route_end = ""
	if PlanetSteps.planet() == "verdance":
		for i: int in chain.size():
			match chain[i].id:
				"base_4":
					_route_start = i
				"hub_wake_6", "home_drive_5", "home_land_1":
					_route_end = chain[i].id
	var k := Homeward.current_planet()
	_return_pending = can_revisit(k) if k > 0 else k == 0 and not OnePlanet.on() \
		and Homeward.drive() >= 5 and Homeward.world_of(1) >= 0


## The survey job of a return visit. The id is the first one's (Verdance's) on every planet: goals and
## flags belong to one world, so they never meet.
const RETURN_ID := "verdance_return_"


static func is_return(id: String) -> bool:
	return id.begins_with(RETURN_ID)


## Lumi has flown on from planet k, is back, and there is still land to restore.
static func can_revisit(k: int) -> bool:
	if k == 0:
		return StoryArc.can_revisit_verdance()
	var pid := str(Homeward.planet_def(k).get("id", "")) if k > 0 else ""
	return pid != "" and pid == PlanetSteps.planet() and PlanetSteps.guided(pid) and not OnePlanet.on() \
		and Homeward.drive() >= 5 and Homeward.drive() < 7 and Homeward.world_of(k + 1) >= 0 \
		and not Homeward.restored(k) and not Homeward.done()


## A short job after the first round trip and each newly opened stretch
## of land. The flight itself stays available. A pending job keeps its
## original finish line across Continue and another trip away.
func _offer_return_goal(share: float) -> void:
	var k := maxi(Homeward.current_planet(), 0)
	var limit := roundi(Homeward.cap_for(k) * 100.0)
	var id := RETURN_ID + str(limit)
	var prior: Dictionary = GameState.flags.get("verdance_return_job", {})
	var target := int(prior.get("target", 0))
	var previous := str(prior.get("id", ""))
	# The fuel meters and drive only retire new offers. Restore a job
	# accepted before flying away so the normal goal pass can pay it.
	if is_return(previous) and not _done.has(previous) and target > 0 and target <= limit:
		id = previous
	else:
		if _done.has(id) or not can_revisit(k) or StoryArc.full():
			return
		if k == 0 and Homeward.drive() == 5 and Homeward.progress_blocker(Homeward.drive_def(6)).is_empty():
			return
		if maxf(share, Homeward.stored_pct(k)) >= limit / 100.0 - Homeward.SHARE_EPS:
			return
		# A whole percentage on the card, with at least a quarter point
		# left to earn unless the next tool is already within reach.
		target = mini(limit, ceili(share * 100.0 + 0.25 - 1e-8))
	# A completed survey can still be on this visit's timeline. Keep its
	# index stable for the completion notice and put the new job after it.
	# Another planet's job follows its own goals.
	for i: int in range(chain.size() - 1, -1, -1) if k == 0 else [chain.size() - 1]:
		if k > 0 or chain[i].id == "home_land_1" or is_return(str(chain[i].id)):
			GameState.flags["verdance_return_job"] = {"id": id, "target": target}
			_route_end = id
			chain.insert(i + 1, {"id": id, "type": "planet_pct", "target": target / 100.0,
				"text": (tr("Clean Verdance to %d%%") if k == 0 else tr("Clean %d%% of base areas")) % target, "reward": cfg.verdance_return_reward})
			return


func is_done(i: int) -> bool:
	return _done.has(str(chain[i]["id"])) or _too_late(i)


## A Skimmer nets the trash off the lakes: with the whole planet clean there is none left to net, so
## the card doesn't ask for one. A Skimmer that is already at work still earns the goal's reward.
## The same for "Burn 50 bales" on a later planet: Lumi can't fill them where the crews left no trash,
## and the card would never get to "Clean 100%" and the last base that still sleeps.
func _too_late(i: int) -> bool:
	var g: Dictionary = chain[i]
	var k: int = maxi(Homeward.current_planet(), 0)
	var from: float = 2.0
	if str(g["id"]) == "skimmer_1":
		from = 1.0 - Homeward.SHARE_EPS
	elif k > 0 and str(g.get("key", "")) == "cubes_cashed":
		from = NO_BALES_FROM
	if k > 0 and _pays_nothing(g):
		return value_of(i) < target_of(i)
	return from <= 1.0 and value_of(i) < target_of(i) and Homeward.stored_pct(k) >= from


## A planet's small goals come up after its story. By then "Burn 200 bales" could stand on the card for half an
## hour, for a reward nobody would notice, right after the story's great moment: the card goes on to the next real
## one. A goal that is reached all the same is still paid, without a word.
const SMALL_CHANGE: float = 0.00001


func _pays_nothing(g: Dictionary) -> bool:
	var pay: float = float((g.get("reward", {}) as Dictionary).get("cubes", 0.0))
	if pay <= 0.0 or g.has("trail") or g.get("type") == "planet_pct":
		return false  # it pays in something else, or it is a stretch of the way to 100%
	return pay < BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float() * SMALL_CHANGE


func done_count() -> int:
	var n: int = 0
	for g: Dictionary in chain:
		if _done.has(str(g["id"])):
			n += 1
	return n


## Chain indices of the current goals (first `visible_count` unfinished ones).
func current() -> Array[int]:
	# Goals is built before restore_world applies the crews' away work.
	# Wait for the live survey so no one is paid simply for landing.
	if _return_pending and world:
		var orbit := world.get("orbit") as SliceOrbit
		if orbit and orbit.layers and orbit.sites and orbit.sites.sm:
			_return_pending = false
			_offer_return_goal(orbit.sites.planet_fraction())
	var out: Array[int] = []
	for i: int in chain.size():
		if not is_done(i):
			out.append(i)
			if out.size() >= visible_count:
				break
	return out


## Once Signal Heights wakes, unfinished starter challenges can wait until
## free play. For example, a Haul Bug may have taken over after nine manual
## sales. Only the quiet reward pass looks for a real tenth sale, so it
## never replaces the current destination, even for a frame.
func verdance_card_index(fold_earned: bool = false) -> int:
	var pending := current()
	if pending.is_empty():
		return -1
	var first := pending[0]
	if first >= _route_start or _route_start >= chain.size() or _route_end.is_empty() or _done.has(_route_end):
		return first
	for i: int in range(first if fold_earned else _route_start, chain.size()):
		if is_done(i):
			continue
		if i >= _route_start or (fold_earned and value_of(i) >= target_of(i)):
			return i
	return first


func target_of(i: int) -> float:
	return float(chain[i].get("target", 1))


func value_of(i: int) -> float:
	var g: Dictionary = chain[i]
	var key: String = str(g.get("key", ""))
	match str(g.get("type", "stat")):
		"stat":
			if key == "rocket_tier":
				return maxf(RocketTiers.tier(), float(GameState.stats.get(key, 0.0)))
			if key in ["hubs_seen", "hubs_woken"]:
				var named := HubPlan.story_progress(g)
				if named >= 0:
					return float(named)
			# The Baler replaces loose loads. Retire the bin goal without
			# recording a sale the player never made.
			if g.get("id", "") == "dump_1" and not Pace.dump_allowed():
				return target_of(i)
			var here := PlanetSteps.finds_here(key)
			var v: Variant = here if here >= 0 else GameState.stats.get(key, 0.0)
			return float(v) if (v is float or v is int) else 0.0
		"earned":
			return BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float()
		"upgrade":
			return float(GameState.level_of(key))
		"robot":
			var fl: Node = world.get("fleet") if world else null
			if fl == null:
				return 0.0
			return float(fl.call("robot_total")) if key == "any" else float(fl.call("count", key))  # [v3qa] globe crews count
		"tier":
			var best: int = 0
			for k: String in GameState.flags:
				if k.begins_with("tier_") and (key == "any" or k == "tier_" + key):
					best = maxi(best, int(GameState.flags[k]))
			return float(best)
		"zone":
			return float(zone_hex_count())
		"hub_level":
			if str(g.get("hub", "")) == "second":  # [v5play] "the new base": never the first hub's level
				return float(second_base_level())
			return float(GameState.world.get("hub_level", 1))
		"planet_pct":  # [missions] the HUD's planet % (0..1): the share of this planet's land that is clean
			return planet_pct(world)
		"hex_level":
			var hl: HexLevels = (world.get("hex_levels") as HexLevels) if world else null
			return float(hl.count_at_least(int(g.get("key", 1)))) if hl else 0.0
		"flag":
			return 1.0 if GameState.flags.get(key, false) else 0.0
		"districts":
			# [v5play] On the globe a district is a hub: the start hub plus every hub flown to
			# (GameState.districts stays empty there, so "Launch the rocket onward" never completed).
			var flown := OrbitSites.landing_history()
			var hubs: float = 0.0
			if not GameState.orbit.is_empty():
				hubs = 1.0 + float(flown.filter(func(h: Variant) -> bool: return int(h) != 0).size())
			return maxf(float(GameState.districts.size()), hubs)
		# [beat] late-game goals (frontiers, the Cradle)
		"research":
			return 1.0 if Research.has(key) else 0.0
		"bases_l5":
			return float(Frontiers.bases_at_level(5))
		"frontier_base":
			var fh: Dictionary = _frontier_hubs()
			return float(Frontiers.base_level(int(fh[key]))) if fh.has(key) else 0.0
		"frontier_growing":
			var fh2: Dictionary = _frontier_hubs()
			var worst: float = 1.0
			for fid: String in ["dust_flats", "frozen_port", "sunken_city"]:
				var hi: int = int(fh2.get(fid, -1))
				var gf: float = Frontiers.growing_frac(hi) if hi >= 0 else 0.0
				worst = minf(worst, gf)
			return worst
	return 0.0


## [missions] The planet % the HUD shows (SiteManager.planet_fraction(): clean share of every hub
## region's land), 0..1. 0 off the globe or before the sites are up.
static func planet_pct(w: Node) -> float:
	if w == null:
		return 0.0
	var orb: Variant = w.get("orbit")
	if orb is SliceOrbit and (orb as SliceOrbit).sites:
		var sites := (orb as SliceOrbit).sites
		return earned_departure(sites.sm, sites.planet_fraction())
	return 0.0


## A paid departure remains earned if a building replaces clean land.
## Keep later restoration goals and map statistics tied to live ground.
static func earned_departure(sm: SiteManager, live: float) -> float:
	var k := Homeward.current_planet()
	if not sm or k < 0 or sm.planet_id != str(Homeward.planet_def(k).get("id", "")):
		return live
	var need := Homeward.leave_pct(k)
	if live < need and Homeward.stored_pct(k) >= need - Homeward.SHARE_EPS:
		return need
	return live


## [beat] Frontier kind id -> hub index (empty before the planet is built).
func _frontier_hubs() -> Dictionary:
	var pl: Variant = world.get("planet") if world else null
	return (pl as PlanetData).frontier_hubs if pl is PlanetData else {}


## Distinct hexes painted into any Command zone (crew or single robot) in this district.
static func zone_hex_count() -> int:
	var o: Dictionary = GameState.world.get("orders", {})
	var seen: Dictionary = {}
	for kind: String in ["groups", "bots"]:
		var d: Dictionary = o.get(kind, {})
		for k: Variant in d:
			var ord_: Variant = d[k]
			if ord_ is Dictionary:
				for h: Variant in (ord_ as Dictionary).get("zone", []):
					seen[int(h)] = true
	if SphereCrew.active != null and is_instance_valid(SphereCrew.active):  # [v3qa] round planets
		seen.merge(SphereCrew.active.zone_cells())
	return seen.size()


func progress(i: int) -> float:
	return clampf(value_of(i) / maxf(target_of(i), 0.0001), 0.0, 1.0)


## With "pay_least" a late goal's money stays under a tenth of all that was earned on this planet (and never
## under that number): who cleans far ahead of the bases must not get the rest of the planet for nothing.
const PAY_SHARE: float = 0.1


func reward_of(i: int) -> Dictionary:
	var r: Dictionary = chain[i].get("reward", {})
	if not chain[i].has("pay_least"):
		return r
	var earned: float = BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float()
	var most: float = maxf(earned * PAY_SHARE, float(chain[i]["pay_least"]))
	if most >= float(r.get("cubes", 0.0)):
		return r
	r = r.duplicate()
	var step: float = pow(10.0, floorf(log(most) / log(10.0)) - 1.0)
	r["cubes"] = floorf(most / step + 0.001) * step  # two digits: the card's number does not run
	return r


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= BEAT_S:
		_tick = 0.0
		check()


## Completes at most one current goal whose condition holds. Returns its index or -1.
func check() -> int:
	if driven:
		return -1
	for i: int in current():
		if value_of(i) >= target_of(i):
			complete(i)
			return i
	return -1


## [v5play] The level of the second-best base: every hub's level (the globe's sites, or the flat
## districts and the one Lumi is in), highest first, the second of them. 0 with a single hub.
func second_base_level() -> int:
	var lv: Array[int] = []
	var so: Variant = world.get("orbit") if world else null
	var sm: Variant = (so as Object).get("globe").get("site_manager") if so != null and (so as Object).get("globe") != null else null
	if sm != null and sm.get("levels") != null:
		for l: int in sm.get("levels"):
			lv.append(l)
	else:
		var seen: Dictionary = {}
		for k: Variant in GameState.districts:
			seen[int(k)] = true
			var d: Variant = GameState.world if int(k) == GameState.current_hub else GameState.districts[k]
			lv.append(int((d as Dictionary).get("hub_level", 1)) if d is Dictionary else 1)
		if not seen.has(GameState.current_hub):
			lv.append(int(GameState.world.get("hub_level", 1)))
	if lv.size() < 2:
		return 0
	lv.sort()
	return lv[lv.size() - 2]


## [v1guide] Folds goals that already hold into the step just finished: completes them quietly and
## returns their summed rewards (already paid).
## [v5play] Only the goals that come next in chain order, stopping at the first that doesn't hold,
## and at most ABSORB_MAX a step. It used to take every goal in the whole chain whose condition
## held: finishing "base 3" late paid 31 goals at once (138,100 cubes), and base 4 and 5 were
## bought within half a minute. Goals further on come up one per step, each on the card.
const ABSORB_MAX: int = 3
func absorb(max_n: int = ABSORB_MAX) -> Dictionary:
	var total: Dictionary = {}
	quiet = true
	var n: int = 0
	for i: int in chain.size():
		if is_done(i):
			continue
		if n >= max_n or value_of(i) < target_of(i):
			break
		var r: Dictionary = reward_of(i)
		for k: String in r:
			total[k] = float(total.get(k, 0.0)) + float(r[k])
		complete(i)
		n += 1
	quiet = false
	return total


## Only advertise the optional job that this lesson could still pay.
func first_perfect_index() -> int:
	if _done.has("perfect_1") or PlanetSteps.planet() != "verdance":
		return -1
	for i: int in chain.size():
		if chain[i].id == "perfect_1":
			return i
	return -1


## Fold the existing one-time goal into the three-sale lesson if earned.
## A player who misses it can still finish the original goal later. Never
## move another goal or advance the queue to reach this one.
func fold_first_perfect() -> int:
	var i := first_perfect_index()
	if i < 0 or value_of(i) < target_of(i):
		return 0
	var bonus := int(reward_of(i).get("cubes", 0))
	var was := quiet
	quiet = true
	complete(i)
	quiet = was
	return bonus


func complete(i: int) -> void:
	if is_done(i):
		return
	var id: String = str(chain[i]["id"])
	_done[id] = true
	var arr: Array = GameState.flags.get("goals_done", [])
	arr.append(id)
	GameState.flags["goals_done"] = arr
	if is_return(id):
		# A crew may have finished the old job while Lumi earned a tool.
		# Check for a newly opened stretch at the next live survey, just
		# as Continue would. _done prevents a second offer at the same cap.
		_return_pending = true
	var r: Dictionary = reward_of(i)
	for k: String in r:
		if float(r[k]) <= 0.0:
			continue
		# [O234] A goal reward counts as earned but not as production: like requests, events and
		# levels it must not raise the income window that the next request or event quote reads.
		if Currencies.canonical(k) == Currencies.CUBES:
			GameState.award_scaled_cubes(float(r[k]))
		else:
			if k == Currencies.CUBES:
				# [opus O159] A one-time reward counts toward lifetime earnings, never toward the
				# production rate and floor that price requests and events (as HubPlan.grant).
				GameState.award_scaled_cubes(float(r[k]))
			elif k == "parts":
				Settlement.pay_parts_once("goal:" + id, float(r[k]))  # [x018] goals_done is world state
			else:
				GameState.add_currency(k, BigNum.from_float(float(r[k])))
	GameState.inc_stat("goals_completed")
	if not quiet:
		Audio.play("coin", 1.15, -6.0)
		Audio.play_turn("chime", 1.3, -10.0)  # [sound] takes its turn with the stingers
	completed.emit(i)
