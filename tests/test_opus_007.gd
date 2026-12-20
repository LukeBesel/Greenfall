extends GutTest
## O007 · Out-of-order hub repairs and pre-earned story steps.
## The card's hub steps on every planet are built by production PlanetSteps.objectives from
## data/objectives.json and scored by production Objectives.value_of. HubPlan.wake marks the
## hubs as the game does (flags, stats.hubs_woken). Real-game replays of the same orders with
## the live card are tools/opus/o007 (docs/opus/O007.md).
##
## test_card_never_finishes_the_main_path_while_a_main_base_sleeps documents defect F1: on
## Ochre, Tidewell, Rime and Anvil, "Wake base k of N" counts every wake, optional towns
## included, so the last one ticks with a main base asleep. It FAILS on 6762a034 and passes
## with the patch in docs/opus/O007.md.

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


func _far(p: String, main: bool) -> Array[int]:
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


## The planet's hub steps on the card: its objectives, then (Verdance) the shared goal chain.
func _hub_steps(p: String) -> Array:
	var out: Array = []
	var all: Array = PlanetSteps.objectives(Economy.read_json(Objectives.PATH)["objectives"], p)
	all.append_array(PlanetSteps.goals(Economy.read_json("res://data/goals.json")["goals"], p))
	for d: Variant in all:
		if d is Dictionary and str((d as Dictionary).get("key", "")) in ["hubs_woken", "hubs_seen"]:
			out.append(d)
	return out


func _planets() -> Array[String]:
	var out: Array[String] = []
	for k: int in Homeward.planets().size():
		out.append(str(Homeward.planet_def(k)["id"]))
	return out


## One optional town and every main base but the last: the card must still ask for a base.
func test_card_never_finishes_the_main_path_while_a_main_base_sleeps() -> void:
	var o: Objectives = autofree(Objectives.new())
	var bad: Array[String] = []
	for p: String in _planets():
		_setup(p)
		var main := _far(p, true)
		var opt := _far(p, false)
		_wake(opt[0])
		for i: int in main.size() - 1:
			_wake(main[i])
		var steps := _hub_steps(p)
		var open: Array[String] = []
		for d: Dictionary in steps:
			if o.value_of(d) < float(d.get("target", 0)):
				open.append(str(d["id"]))
		gut.p("[O007] %s: optional %s + %d of %d main bases awake (bases %d/%d), hubs_woken %d; open hub steps %s" % [p,
			HubPlan.hub_name(p, opt[0]), main.size() - 1, main.size(), HubPlan.restored_main(p), HubPlan.main_total(p),
			int(GameState.stats.get("hubs_woken", 0)), str(open)])
		if open.is_empty():
			bad.append("%s: every hub step done with %s asleep" % [p, HubPlan.hub_name(p, main[main.size() - 1])])
	assert_eq(bad, [] as Array[String])


## Any order of the main bases alone ends with every hub step done and nothing left open.
func test_every_main_order_closes_the_hub_steps() -> void:
	var o: Objectives = autofree(Objectives.new())
	var bad: Array[String] = []
	for p: String in _planets():
		var main := _far(p, true)
		var orders: Array = [main.duplicate()]
		var rev := main.duplicate()
		rev.reverse()
		orders.append(rev)
		var sw := main.duplicate()
		var t: int = sw[0]
		sw[0] = sw[1]
		sw[1] = t
		orders.append(sw)
		for ord: Array in orders:
			_setup(p)
			for s: int in ord:
				_wake(s)
			for d: Dictionary in _hub_steps(p):
				if o.value_of(d) < float(d.get("target", 0)):
					bad.append("%s order %s: %s still open" % [p, str(ord), d["id"]])
	assert_eq(bad, [] as Array[String])


## The step an out-of-order wake leaves on the card still has a sleeping base of its own.
## Counting only (today): reported, not asserted, for the report's table.
func test_report_steps_ticked_by_the_wrong_base() -> void:
	var o: Objectives = autofree(Objectives.new())
	for p: String in _planets():
		_setup(p)
		var main := _far(p, true)
		var last: int = main[main.size() - 1]
		_wake(last)
		var ticked: Array[String] = []
		for d: Dictionary in _hub_steps(p):
			if str(d["id"]).begins_with("hub_wake_") and o.value_of(d) >= float(d.get("target", 0)):
				var site := o.plan_site(int(str(d["id"]).get_slice("_", 2)))
				ticked.append("%s (plans %s, awake %s)" % [d["id"], HubPlan.hub_name(p, site), str(HubPlan.woken(site))])
		gut.p("[O007] %s: waking only %s ticks %s" % [p, HubPlan.hub_name(p, last), str(ticked)])
	assert_true(true)
