extends GutTest
## A later planet's "Build the signal tower" step (data/planets/<id>/route.json, type "tower") is bought
## at the workbench, like Verdance's. Its beam stood on a trash hex and the workbench opened on no row.

const BENCH := Vector3(7, 0, 3)


class Yard extends Node3D:
	var patch: Patch
	var fleet: Fleet
	func bench_pos() -> Vector3:
		return BENCH


class Walker extends Patch:
	func _ready() -> void:
		pass


var _save: Dictionary
var _prev: Array


func before_each() -> void:
	_save = GameState.to_dict()
	_prev = [CradleMode.profile, CradleMode.persist, PlanetCfg.current, HubPlan.active_planet]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()


func after_each() -> void:
	CradleMode.profile = _prev[0]
	CradleMode.persist = _prev[1]
	PlanetCfg.current = _prev[2]
	HubPlan.active_planet = _prev[3]
	GameState.from_dict(_save)


func _card(planet: String) -> Objectives:
	Homeward.make_planet_world(Homeward.planet_index(planet))
	CradleMode.profile["current"] = 1
	PlanetCfg.current = planet
	HubPlan.active_planet = planet
	GameState.flags["signal_tower"] = 0
	YardBuilds.state()["bin"] = true
	YardBuilds.state()["bench"] = false
	var w: Yard = add_child_autofree(Yard.new())
	w.process_mode = Node.PROCESS_MODE_DISABLED
	w.patch = Walker.new()
	w.add_child(w.patch)
	var o: Objectives = autofree(Objectives.new())
	o.world = w
	o.revealed = true
	o.chain = PlanetSteps.objectives([], planet)
	o.step = o.chain.map(func(d: Dictionary) -> String: return str(d.id)).find("tower")
	return o


func test_the_tower_step_leads_to_the_workbench_once_it_can_be_paid(planet: String = use_parameters(["ochre", "tidewell", "rime", "anvil"])) -> void:
	var o := _card(planet)
	assert_eq(o.current().id, "tower")
	assert_false(SignalTower.next_cost().is_empty(), "the tower has a price")
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	assert_eq(o.step_target(o.current()).to, "hex", "short of the price: out to earn it")
	assert_eq(o.bench_row(), ["patch", "signal_tower"], "the workbench opens on the tower's row")
	for id: String in SignalTower.next_cost():
		GameState.currencies[id] = BigNum.from_float(float(SignalTower.next_cost()[id]))
	var t := o.step_target(o.current())
	assert_eq(t.to, "bench", "it can be paid: the beam stands on the workbench")
	assert_eq(t.pos, BENCH)
	if Camp.bench_missing():
		assert_eq(o.situation_hint(), o.tr("Build the workbench on its marked spot first."), "and the card says to build the bench")
