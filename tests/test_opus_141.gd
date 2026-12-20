extends GutTest
## O141 · Validate O007 against legacy saves with wrong towns credited on each later planet.
## A legacy save is a wake history (which hubs are seen/woken, in which order) plus a saved card
## step. On base 6762a034 the hub steps on Ochre, Tidewell, Rime and Anvil count any wake, so a
## legacy save can sit past steps whose named base is asleep. The O007 patch (hub_plan.gd
## story_progress on every planet) must load such saves without moving the card back, without
## a stuck step, and must name only sleeping bases. Production Objectives (value_of, target_of,
## _catch_up, complete) and HubPlan.wake are used as the game uses them.
##
## test_card_on_a_hub_step_names_a_sleeping_base FAILS on 6762a034 (O007's defect seen from a
## legacy save) and passes with the O007 patch; every other test passes on both.

const PLANETS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]
const SEED := 141
const HISTORIES := 60  # random wake histories per planet, plus the hand-made ones

var _gs: Dictionary
var _planet: String
var _income: Array
var _active: String


func before_each() -> void:
	_gs = GameState.to_dict()
	_income = GameState._income_log.duplicate()
	_planet = PlanetCfg.current
	_active = HubPlan.active_planet


func after_each() -> void:
	GameState.from_dict(_gs)
	GameState._income_log = _income
	PlanetCfg.current = _planet
	HubPlan.active_planet = _active


func _setup(p: String) -> void:
	GameState.new_game()
	PlanetCfg.current = p
	HubPlan.active_planet = p
	GameState.orbit["hub_plan"] = {}
	GameState.flags["onboard_brief"] = true


func _sites(p: String, main: bool) -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in HubPlan.entries(p):
		var s := int(e["site"])
		if not HubPlan.is_home(p, s) and HubPlan.is_main(p, s) == main:
			out.append(s)
	return out


## Visit and wake site s as HubPurpose._enter + HubPurpose.wake leave the save.
func _wake(s: int) -> void:
	if not HubPlan.seen(s):
		HubPlan.state(s)["seen"] = true
		GameState.inc_stat("hubs_seen")
	HubPlan.wake(PlanetCfg.current, s)


func _seen_only(s: int) -> void:
	if not HubPlan.seen(s):
		HubPlan.state(s)["seen"] = true
		GameState.inc_stat("hubs_seen")


func _objectives(p: String) -> Objectives:
	var o: Objectives = autofree(Objectives.new())
	o.chain = PlanetSteps.objectives(Economy.read_json(Objectives.PATH)["objectives"], p)
	o.revealed = true
	return o


func _hub_idx(o: Objectives) -> Array[int]:
	var out: Array[int] = []
	for i: int in o.chain.size():
		if str((o.chain[i] as Dictionary).get("key", "")) in ["hubs_woken", "hubs_seen"]:
			out.append(i)
	return out


## The base a hub step names (its plan order), or -1.
func _named(o: Objectives, d: Dictionary) -> int:
	return o.plan_site(int(str(d.get("id", "_0_0")).get_slice("_", 2)))


## Hand-made wrong-credit histories (as tools/opus/o141 made on the real game) and random ones:
## [{"wake": [sites], "seen": [sites]}]. Every main base but at least one stays asleep.
func _histories(p: String, rng: RandomNumberGenerator) -> Array:
	var main := _sites(p, true)
	var opt := _sites(p, false)
	var out: Array = [
		{"name": "optional, then main 2", "wake": [opt[0], main[0]], "seen": []},
		{"name": "main 3 only", "wake": [main[1]], "seen": []},
		{"name": "two optional, then main 2", "wake": [opt[0], opt[1 % opt.size()], main[0]], "seen": []},
		{"name": "optional + every main but the last", "wake": [opt[0]] + main.slice(0, main.size() - 1), "seen": []},
		{"name": "last main only", "wake": [main[main.size() - 1]], "seen": []},
		{"name": "every optional, no main", "wake": opt.duplicate(), "seen": []},
		{"name": "main 2 seen only, optional woken", "wake": [opt[0]], "seen": [main[0]]},
	]
	for n: int in HISTORIES:
		var pool: Array = main + opt
		var order: Array = []
		var k := rng.randi_range(1, pool.size() - 1)
		while order.size() < k:
			var s: int = pool[rng.randi() % pool.size()]
			if not order.has(s):
				order.append(s)
		var asleep := false
		for s: int in main:
			if not order.has(s):
				asleep = true
		if not asleep:
			order.erase(main[rng.randi() % main.size()])
		var seen: Array = []
		for s: int in pool:
			if not order.has(s) and rng.randf() < 0.2:
				seen.append(s)
		out.append({"name": "random %d" % n, "wake": order, "seen": seen})
	return out


## Every legacy history x every saved step from the first hub step to past the last.
func _cases(cb: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for p: String in PLANETS:
		_setup(p)
		var hubs := _hub_idx(_objectives(p))
		for h: Dictionary in _histories(p, rng):
			for saved: int in range(hubs[0], hubs[hubs.size() - 1] + 2):
				_setup(p)
				for s: int in h["seen"]:
					_seen_only(s)
				for s: int in h["wake"]:
					_wake(s)
				var o := _objectives(p)
				o.step = saved
				GameState.flags["objective_step"] = saved
				cb.call(p, h, saved, o)


## Continue (_catch_up) never moves the card back, on any legacy history and saved step.
func test_continue_never_moves_the_card_back() -> void:
	var bad: Array[String] = []
	var n := [0]
	_cases(func(p: String, h: Dictionary, saved: int, o: Objectives) -> void:
		n[0] += 1
		o._catch_up()
		if o.step < saved or int(GameState.flags["objective_step"]) != o.step:
			bad.append("%s %s: saved %d -> %d" % [p, h["name"], saved, o.step]))
	gut.p("[O141] Continue on %d legacy saves (4 planets): %d moved back" % [n[0], bad.size()])
	assert_eq(bad, [] as Array[String])


## After Continue, a hub step on the card names a base that is still to do: asleep (wake step)
## or unvisited (fly step). FAILS on 6762a034: the aggregate count stops on steps whose base
## is already awake, so the card asks for a town that has nothing left to give.
func test_card_on_a_hub_step_names_a_sleeping_base() -> void:
	var bad: Array[String] = []
	var per: Dictionary = {}
	var n := [0]
	_cases(func(p: String, h: Dictionary, saved: int, o: Objectives) -> void:
		o._catch_up()
		if o.step >= o.chain.size():
			return
		var d: Dictionary = o.chain[o.step]
		if not str(d.get("key", "")) in ["hubs_woken", "hubs_seen"]:
			return
		n[0] += 1
		var site := _named(o, d)
		var fly := str(d["id"]).begins_with("hub_fly_")
		if site > 0 and (HubPlan.woken(site) or (fly and HubPlan.seen(site))):
			per[p] = int(per.get(p, 0)) + 1
			if bad.size() < 12:
				bad.append("%s %s saved %d: card %s names %s, already %s" % [p, h["name"], saved, d["id"],
					HubPlan.hub_name(p, site), "awake" if HubPlan.woken(site) else "visited"]))
	gut.p("[O141] cards on a hub step after Continue: %d; naming a done base: %s" % [n[0], str(per)])
	for line: String in bad:
		gut.p("[O141]   " + line)
	assert_eq(per, {})


## From any legacy save, waking the sleeping main bases in plan order closes every hub step and
## the card moves past them (no stuck step, no hub step left open).
func test_waking_the_rest_closes_every_hub_step() -> void:
	var bad: Array[String] = []
	var n := [0]
	var extra := [0]
	_cases(func(p: String, h: Dictionary, saved: int, o: Objectives) -> void:
		n[0] += 1
		o._catch_up()
		for s: int in _sites(p, true):
			if not HubPlan.woken(s):
				_wake(s)
				o._catch_up()
		var open: Array[String] = []
		for i: int in _hub_idx(o):
			if o.value_of(o.chain[i]) < o.target_of(o.chain[i]):
				open.append(str(o.chain[i]["id"]))
		var on_hub := o.step < o.chain.size() and str((o.chain[o.step] as Dictionary).get("key", "")) in ["hubs_woken", "hubs_seen"]
		if not open.is_empty() or on_hub:
			bad.append("%s %s saved %d: open %s, card step %d" % [p, h["name"], saved, str(open), o.step]))
	gut.p("[O141] legacy saves finished by waking the rest: %d, stuck %d" % [n[0], bad.size()])
	assert_eq(bad.slice(0, 12), [] as Array[String])


## A legacy save with no per-site plan (only the aggregate totals) reads the aggregate, as before.
func test_aggregate_only_saves_read_as_before() -> void:
	var bad: Array[String] = []
	for p: String in PLANETS:
		_setup(p)
		GameState.orbit.erase("hub_plan")
		GameState.stats["hubs_woken"] = 2.0
		GameState.stats["hubs_seen"] = 3.0
		var o := _objectives(p)
		for i: int in _hub_idx(o):
			var d: Dictionary = o.chain[i]
			var want := float(GameState.stats[str(d["key"])])
			if HubPlan.story_progress(d) != -1 or o.value_of(d) != want:
				bad.append("%s %s: %s vs %s" % [p, d["id"], str(o.value_of(d)), str(want)])
	assert_eq(bad, [] as Array[String])


## The save as written in the real game between a wrong wake and the card's next refresh (0.5 s):
## the card sits on "Wake base k" with the aggregate met. Patched, it stays and names base k;
## waking base k completes it. Reported per planet (base vs patch is in the report).
func test_report_save_between_wake_and_refresh() -> void:
	for p: String in PLANETS:
		_setup(p)
		var o := _objectives(p)
		var main := _sites(p, true)
		var opt := _sites(p, false)
		var at := -1
		for i: int in _hub_idx(o):
			if str(o.chain[i]["id"]) == "hub_wake_2":
				at = i
		_wake(opt[0])
		o.step = at
		GameState.flags["objective_step"] = at
		o._catch_up()
		var first := "step %d %s value %s/%s" % [o.step, str(o.chain[o.step].get("id", "")), str(o.value_of(o.chain[o.step])), str(o.target_of(o.chain[o.step]))]
		_wake(main[0])
		o._catch_up()
		gut.p("[O141] %s saved on hub_wake_2 after waking %s: Continue -> %s; after waking %s -> step %d %s" % [p,
			HubPlan.hub_name(p, opt[0]), first, HubPlan.hub_name(p, main[0]), o.step, str(o.chain[o.step].get("id", "")) if o.step < o.chain.size() else "end"])
	assert_true(true)
