extends GutTest
## O142 · Visit every optional town before its nearest required landmark; the next destination.
## Fixture half of the evidence (the real-game half is tools/opus/o142, docs/opus/O142.md): for
## every later planet, every optional town O and every main base M (not only the nearest, which
## needs the globe), with the main bases before M awake, the card's two steps for M
## (hub_fly_<order M>, hub_wake_<order M>) must stay open after Lumi visits or wakes O, and
## HubPlan.next_site must stay M. Production Objectives.value_of / target_of and HubPlan.
## test_optional_town_never_closes_a_step_for_the_next_main_base FAILS on 6762a034 and passes
## with the O007 patch (docs/opus/O007.md).

const PLANETS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]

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


func _sites(p: String, main: bool) -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in HubPlan.entries(p):
		var s := int(e["site"])
		if not HubPlan.is_home(p, s) and HubPlan.is_main(p, s) == main:
			out.append(s)
	return out


func _mark(p: String, s: int, wake: bool) -> void:
	if not HubPlan.seen(s):
		HubPlan.state(s)["seen"] = true
		GameState.inc_stat("hubs_seen")
	if wake:
		HubPlan.wake(p, s)


## The card's hub steps by id (objectives, plus Verdance's shared goal chain).
func _steps(p: String) -> Dictionary:
	var out := {}
	var all: Array = PlanetSteps.objectives(Economy.read_json(Objectives.PATH)["objectives"], p)
	all.append_array(PlanetSteps.goals(Economy.read_json("res://data/goals.json")["goals"], p))
	for d: Variant in all:
		if d is Dictionary and str((d as Dictionary).get("key", "")) in ["hubs_woken", "hubs_seen"]:
			out[str(d["id"])] = d
	return out


func test_optional_town_never_closes_a_step_for_the_next_main_base() -> void:
	var o: Objectives = autofree(Objectives.new())
	var per := {}
	var cases := 0
	var lines: Array[String] = []
	for p: String in PLANETS:
		_setup(p)
		var main := _sites(p, true)
		var opt := _sites(p, false)
		var steps := _steps(p)
		for m: int in main:
			var order := int(HubPlan.entry(p, m)["order"])
			for oi: int in opt:
				for wake_o: bool in [false, true]:
					_setup(p)
					for s: int in main:
						if int(HubPlan.entry(p, s)["order"]) < order:
							_mark(p, s, true)
					_mark(p, oi, wake_o)
					cases += 1
					var closed: Array[String] = []
					for id: String in ["hub_fly_%d" % order, "hub_wake_%d" % order]:
						if steps.has(id) and o.value_of(steps[id]) >= float(steps[id].get("target", 0)):
							closed.append(id)
					if HubPlan.next_site(p) != m:
						closed.append("next_site %s" % HubPlan.hub_name(p, HubPlan.next_site(p)))
					if not closed.is_empty():
						per[p] = int(per.get(p, 0)) + 1
						if lines.size() < 10:
							lines.append("%s: %s %s before %s closes %s" % [p, "waking" if wake_o else "visiting", HubPlan.hub_name(p, oi), HubPlan.hub_name(p, m), str(closed)])
	gut.p("[O142] %d cases (5 planets, every optional town x every main base x visit/wake); closing a step for the next main base: %s" % [cases, str(per)])
	for l: String in lines:
		gut.p("[O142]   " + l)
	assert_eq(per, {})
