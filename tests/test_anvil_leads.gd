extends GutTest
## Real cards, stands in the yard, and both ways the Works counts a first pull.

const Asides := preload("res://story/asides.gd")
const SITES := [13, 11, 10, 17, 18, 14, 15, 9, 19, 7]


class Yard extends Node3D:
	var patch: Patch
	var field: HexField
	var orbit: SliceOrbit
	var objectives: Objectives
	var music: MusicHooks


class Works extends AnvilFun:
	func _ready() -> void:
		set_process(false)


class Station extends FunPart:
	var _site := -1
	var _stand: Node3D
	var busy := false
	var rig: Node3D


class Rig extends Node3D:
	var site := -1
	var stand: Node3D
	var busy := false
	var handles: Array[Dictionary] = []


var _was: Array
var _world: Yard
var _frame: HubFrame
var _purpose: HubPurpose
var _story: Objectives
var _aside: Asides
var _fun: Works
var _on_deck := false


func before_each() -> void:
	_was = [GameState.flags, GameState.orbit, GameState.stats, PlanetCfg.current, InputGuard.away, HubPlan.active_planet]
	GameState.flags = {"rocket_tier": 3}
	GameState.orbit = {"rocket_owned": true}
	GameState.stats = {}
	PlanetCfg.current = "anvil"
	HubPlan.active_planet = "anvil"
	InputGuard.away = false
	_world = Yard.new()
	add_child_autofree(_world)
	_world.field = HexField.new()
	_world.field.hex_clean = PackedByteArray([1])
	_world.patch = autofree(Patch.new())
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.sites = autofree(OrbitSites.new())
	_purpose = autofree(HubPurpose.new())
	_purpose.planet = "anvil"
	var sm: SiteManager = autofree(SiteManager.new())
	sm.planet_id = "anvil"
	for i: int in HubPlan.entries("anvil").size():
		sm.sites.append({"cell": i})
	_purpose.sm = sm
	_world.orbit.sites.sm = sm
	_world.orbit.sites.purpose = _purpose
	_story = autofree(Objectives.new())
	_story.world = _world
	_story.revealed = true
	_story.chain = PlanetSteps.objectives([], "anvil")
	_world.objectives = _story
	_frame = HubFrame.new()
	_frame.name = "HubFrame"
	_frame.set_process(false)
	_world.add_child(_frame)
	_world.orbit.hub_frame = _frame
	_fun = Works.new()
	_fun.world = _world
	_fun.purpose = _purpose
	_fun.name = "AnvilFun"
	_world.add_child(_fun)
	_aside = Asides.new()
	_on_deck = false


func after_each() -> void:
	GameState.flags = _was[0]
	GameState.orbit = _was[1]
	GameState.stats = _was[2]
	PlanetCfg.current = _was[3]
	InputGuard.away = _was[4]
	HubPlan.active_planet = _was[5]


func _visit(site: int) -> Dictionary:
	_fun.site = site
	_frame.hub = site
	_purpose.site = site
	HubPlan.state(site)["woken"] = true
	for row: Dictionary in PlanetFiles.read("anvil", "leads.json")["leads"]:
		if int(row["site"]) == site:
			return row
	fail_test("Missing site %d" % site)
	return {}


func _card(id: String) -> Dictionary:
	for i: int in _story.chain.size():
		if _story.chain[i]["id"] == id:
			_story.step = i
			return _story.chain[i]
	fail_test("No such card " + id)
	return {}


func _line(card: Dictionary) -> String:
	return _aside.line(card, _world)


func test_each_departure_needs_a_visible_local_find_or_control(site: int = use_parameters(SITES)) -> void:
	var row := _visit(site)
	var d := Treasures.def(row["find"])
	assert_eq(int(d["site"]), site)
	var host := Treasures.new()
	host.name = "Treasures"
	host.world = _world
	host.planet = "anvil"
	host.hub_index = site
	host.set_process(false)
	_frame.add_child(host)
	var prop := Node3D.new()
	host.add_child(prop)
	host.placed.append({"id": d["id"], "def": d, "node": prop, "hex": 0})
	var want := tr("Optional: %s at %s") % [tr(d["name"]), HubPlan.hub_name("anvil", site)]
	for id: String in row["steps"]:
		var active := _card(id)
		assert_false(active.has("trail"))
		assert_eq(_line(active), want, id)
	var card := _card(row["steps"].back())
	var destination := _story.flight_destination(card)
	if site != 7:
		assert_ne(destination, "")
	var step := _story.step
	var route := _story.chain.duplicate(true)
	HubPlan.state(site)["woken"] = false
	assert_eq(_line(card), "")
	HubPlan.state(site)["woken"] = true
	_world.field.hex_clean[0] = 0
	assert_eq(_line(card), "")
	_world.field.hex_clean[0] = 1
	prop.hide()
	assert_eq(_line(card), "")
	prop.show()
	assert_eq(_line(card), want)
	assert_eq(_story.flight_destination(card), destination)
	assert_eq(_story.step, step)
	assert_eq_deep(_story.chain, route)
	GameState.flags["treasures"] = [d["id"]]
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	_aside = Asides.new()
	assert_eq(_line(card), "", "kept before the load")
	if not row.has("machine"):
		return

	var key := str(row["machine"])
	var machine := Station.new()
	machine.fun = _fun
	machine._site = site
	_fun.add_child(machine)
	_fun.parts[key] = machine
	var rig := Rig.new()
	machine.add_child(rig)
	rig.site = site
	rig.stand = Node3D.new()
	rig.add_child(rig.stand)
	machine.rig = rig
	machine._stand = rig.stand
	var details: Dictionary = AnvilFun.data(key)["sites"][str(site)]
	var prompt := tr("Optional: %s at %s") % [tr(details["prompt"]), HubPlan.hub_name("anvil", site)]
	var flags := GameState.flags.duplicate(true)
	assert_eq(_line(card), prompt)
	assert_eq_deep(GameState.flags, flags)
	if site == 17:
		rig.handles.append({"node": rig.stand, "prompt": "bell", "enabled": func() -> bool: return _on_deck})
		assert_eq(_line(card), prompt)
		_on_deck = true
		assert_string_contains(_line(card), tr(details["bell"]["prompt"]))
		_on_deck = false
	rig.stand.hide()
	assert_eq(_line(card), "", "the stand must be visible")
	rig.stand.show()
	machine.busy = true
	rig.busy = true
	assert_eq(_line(card), "", "the stand must be ready")
	machine.busy = false
	rig.busy = false
	if key == "machines_a":
		AnvilFun.state(key)[str(site)] = 1
	else:
		AnvilFun.state(key)[str(site)] = {"n": 1, "paid": 1}
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(_line(card), "", "used before load")
	GameState.flags.erase("treasures")
	assert_eq(_line(card), want, "the keepsake is still here")
	assert_eq(_story.flight_destination(card), destination)
	assert_eq(_story.step, step)
	_frame._switching = true
	assert_eq(_line(card), "")


func test_other_planets_and_chapters_never_take_the_local_invitation() -> void:
	_visit(13)
	var card := _card("hub_fly_9")
	var host := Treasures.new()
	host.world = _world
	host.name = "Treasures"
	host.hub_index = 13
	host.planet = "anvil"
	host.set_process(false)
	_frame.add_child(host)
	host.placed.append({"id": "wheel_tooth", "def": Treasures.def("wheel_tooth"), "node": host, "hex": 0})
	assert_ne(_line(card), "")
	var not_here := card.duplicate()
	not_here["_planet"] = "rime"  # this flight id also occurs on Rime
	assert_eq(_line(not_here), "")
	var rocket := card.duplicate()
	rocket["_supply_upgrade"] = true
	assert_eq(_line(rocket), "")
	assert_eq(_line(_card("anvil_nine_run1")), "")
	assert_eq(_line(card), "", "stale card")
	_visit(7)
	host.hub_index = 7
	host.placed[0]["id"] = "no_hands_clock"
	host.placed[0]["def"] = Treasures.def("no_hands_clock")
	assert_ne(_line(_card("anvil_count")), "")
	assert_eq(_line(_card("anvil_light_yard")), "")
