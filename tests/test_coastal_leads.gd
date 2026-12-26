extends GutTest
## The actual expanded cards and live activity records, without terrain placement.

const Asides := preload("res://story/asides.gd")
const Coastal := preload("res://story/coastal_leads.gd")
const Lifts := preload("res://planet/sites/road_folk_lifts.gd")
const Chess := preload("res://planet/planets/tidewell/fun_chess.gd")
const Favours := preload("res://planet/planets/ochre/favours/favours.gd")
const Rules := preload("res://planet/planets/ochre/favours/favour_rules.gd")
const VISITS := [
	["ochre", 0], ["ochre", 1], ["ochre", 2], ["ochre", 3],
	["ochre", 4], ["ochre", 5], ["ochre", 6], ["ochre", 7],
	["tidewell", 0], ["tidewell", 1], ["tidewell", 2], ["tidewell", 3],
	["tidewell", 4], ["tidewell", 5], ["tidewell", 6], ["tidewell", 7],
	["tidewell", 8], ["tidewell", 9], ["tidewell", 10], ["tidewell", 11],
]
const ROAD_STOPS := [["ochre", 0, "boat"], ["ochre", 1, "vane"], ["tidewell", 0, "anchor"], ["tidewell", 1, "helmet"]]
const DONE := {
	2: [0, 0, 0, 0], 3: [3, 3, 3, 3], 4: [2, 2, 2, 2, -1], 5: [2, 2, 2, 2, -1],
	6: [3, 0, 0], 7: [0, 1, 2, 3, 4, 0, 2, 4, 1, 3, 0],
}


class Yard extends Node3D:
	var patch: Patch
	var field: SphereField
	var orbit: SliceOrbit
	var objectives: Objectives
	var music: MusicHooks
	var interactables: Interactables
	var launching := false


class Pilot extends Patch:
	func _ready() -> void:
		set_physics_process(false)
		set_process(false)


class Boards extends YardGames:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)


class Sea extends "res://planet/planets/tidewell/fun.gd":
	func _ready() -> void:
		set_process(false)

	func chapter() -> String:
		return ""


var _was: Array
var _world: Yard
var _frame: HubFrame
var _sites: OrbitSites
var _story: Objectives
var _aside: Asides


func before_each() -> void:
	_was = [GameState.flags, GameState.orbit, GameState.stats, PlanetCfg.current, HubPlan.active_planet, InputGuard.away]
	GameState.flags = {"rocket_tier": 3}
	GameState.orbit = {"rocket_owned": true}
	GameState.stats = {}
	InputGuard.away = false
	_world = Yard.new()
	add_child_autofree(_world)
	_world.patch = Pilot.new()
	_world.add_child(_world.patch)
	_world.interactables = Interactables.new()
	_world.add_child(_world.interactables)
	var grid := SphereGrid.for_freq(4, 10.0)
	_world.field = SphereField.new(grid, SphereTerrain.new(grid, 17), SphereCells.new(grid.cell_count()), 17)
	_world.field.hex_hub[1] = 0
	_world.field.hex_water[1] = 0
	_world.field.hex_clean[1] = 1
	_world.orbit = SliceOrbit.new()
	_world.orbit.w = _world
	_world.add_child(_world.orbit)
	_sites = autofree(OrbitSites.new())
	_world.orbit.sites = _sites
	_sites.sm = autofree(SiteManager.new())
	_sites.purpose = autofree(HubPurpose.new())
	_sites.purpose.sites = _sites
	_sites.purpose.sm = _sites.sm
	_story = autofree(Objectives.new())
	_world.objectives = _story
	_story.world = _world
	_story.revealed = true
	_frame = HubFrame.new()
	_frame.name = "HubFrame"
	_frame.set_process(false)
	_world.add_child(_frame)
	_world.orbit.hub_frame = _frame
	_aside = Asides.new()


func after_each() -> void:
	GameState.flags = _was[0]
	GameState.orbit = _was[1]
	GameState.stats = _was[2]
	PlanetCfg.current = _was[3]
	HubPlan.active_planet = _was[4]
	InputGuard.away = _was[5]


func _visit(planet: String, site: int) -> Dictionary:
	PlanetCfg.current = planet
	HubPlan.active_planet = planet
	_frame.hub = site
	_sites.purpose.planet = planet
	_sites.purpose.site = site
	_sites.sm.planet_id = planet
	for i: int in HubPlan.entries(planet).size():
		_sites.sm.sites.append({"cell": i})
		_sites.sm.regions.append(PackedInt32Array([i]))
		if i > 0 and i <= site:
			HubPlan.state(i)["woken"] = true
	_story.chain = PlanetSteps.objectives([], planet)
	for row: Dictionary in PlanetFiles.read(planet, "leads.json")["leads"]:
		if int(row["site"]) == site:
			return row
	fail_test("Missing lead at %s %d" % [planet, site])
	return {}


func _card(id: String) -> Dictionary:
	for i: int in _story.chain.size():
		if _story.chain[i].get("id") == id:
			_story.step = i
			return _story.chain[i]
	fail_test("Missing card " + id)
	return {}


func _prop(parent: Node) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	return n


func _want(title: String) -> String:
	return tr("Optional: %s at %s") % [title, HubPlan.hub_name(_sites.purpose.planet, _frame.hub)]


func _line(card: Dictionary) -> String:
	return _aside.line(card, _world)


func _reload() -> void:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	_aside = Asides.new()


func test_every_declaration_belongs_to_a_real_quiet_card_and_its_own_yard(visit: Array = use_parameters(VISITS)) -> void:
	var site := int(visit[1])
	var row := _visit(visit[0], site)
	var want := ""
	var prop: Node3D
	if row.has("find"):
		var d := Treasures.def(row["find"])
		assert_eq(int(d["site"]), site)
		var host := Treasures.new()
		host.world = _world
		host.name = "Treasures"
		host.planet = visit[0]
		host.hub_index = site
		host.set_process(false)
		_frame.add_child(host)
		prop = _prop(host)
		host.placed.append({"def": d, "id": d["id"], "node": prop, "hex": 1})
		want = _want(tr(d["name"]))
	var chain := _story.chain.duplicate(true)
	var plan := GameState.orbit.duplicate(true)
	var flags := GameState.flags.duplicate(true)
	for id: String in row["steps"]:
		var active := _card(id)
		assert_false(active.has("trail"))
		assert_eq(_line(active), want, id)
	var card := _card(row["steps"].back())
	var step := _story.step
	var destination := _story.flight_destination(card)
	if site + 1 < HubPlan.main_total(visit[0]):
		assert_eq(card["id"], "hub_fly_%d" % (site + 2))
		assert_eq(destination, HubPlan.hub_name(visit[0], site + 1))
	assert_eq_deep(GameState.flags, flags)
	assert_eq_deep(_story.chain, chain)
	assert_eq_deep(GameState.orbit, plan)
	if prop != null:
		_world.field.hex_clean[1] = 0
		assert_eq(_line(card), "", "still covered")
		_world.field.hex_clean[1] = 1
		prop.hide()
		assert_eq(_line(card), "")
		prop.show()
		assert_eq(_line(card), want)
		if site > 0:
			HubPlan.state(site)["woken"] = false
			assert_eq(_line(card), "")
			HubPlan.state(site)["woken"] = true
		GameState.flags["treasures"] = [row["find"]]
		_reload()
		assert_eq(_line(card), "", "already kept")
		GameState.flags.erase("treasures")
		assert_eq(_line(card), want)
	_frame._switching = true
	assert_eq(_line(card), "")
	_frame._switching = false
	assert_eq(_story.step, step)
	assert_eq(_story.flight_destination(card), destination)
	for d: Dictionary in _story.chain:
		if d.has("trail"):
			assert_eq(_line(_card(d["id"])), "")
	if destination != "":
		assert_eq(_line(card), "", "stale departure")


func test_a_lift_requires_the_waiting_item_on_its_own_road(pair: Array = use_parameters(ROAD_STOPS)) -> void:
	var row := _visit(pair[0], pair[1])
	var id := str(pair[2])
	assert_eq(row["lift"], id)
	var card := _card(row["steps"].back())
	var lifts := Lifts.new()
	lifts.name = "RoadFolk"
	lifts.orbit = _world.orbit
	lifts.sm = _sites.sm
	lifts.registry = _world.interactables
	lifts.planet = pair[0]
	lifts.folk = PlanetFiles.read(pair[0], "road_folk.json")["folk"]
	_world.orbit.add_child(lifts)
	var prop := _prop(lifts)
	lifts.live[id] = {"node": prop}
	assert_eq(_line(card), "")
	assert_false(GameState.flags.has(Lifts.OWN))
	Lifts.kept(id)
	if id == "vane":
		assert_eq(_line(card), "", "cushion gets first turn")
		GameState.flags["treasures"] = ["seat_cushion"]
	_reload()
	var flags := GameState.flags.duplicate(true)
	var title := tr(lifts.folk[id]["prompt"]).trim_prefix("E ").strip_edges()
	assert_eq(Coastal.title(row, _world, _frame, _sites), title)
	assert_eq(_line(card), _want(title))
	assert_eq_deep(GameState.flags, flags)
	prop.hide()
	assert_eq(_line(card), "")
	prop.show()
	lifts.live[id]["leaving"] = true
	assert_eq(_line(card), "")
	lifts.live[id].erase("leaving")
	_world.patch.set_meta("aboard", true)
	assert_eq(_line(card), "")
	_world.patch.remove_meta("aboard")
	assert_eq(_line(card), _want(title))
	for state: int in [1, 2]:
		Lifts.kept(id)["s"] = state
		_reload()
		assert_eq(_line(card), "", "riding or delivered")


func test_the_stand_has_to_be_real_and_the_favour_unfinished(site: int = use_parameters(Rules.JOBS)) -> void:
	var row := _visit("ochre", site)
	assert_true(row["favour"])
	var card := _card(row["steps"].back())
	var yard := SitePrefab.new()
	_world.add_child(yard)
	_sites.sm.prefabs.resize(8)
	_sites.sm.prefabs[site] = yard
	yard.content = _prop(yard)
	yard.is_built = true
	var host := Favours.hub(_frame, {"world": _world, "planet": "ochre", "hub": site}) as Favours
	host.name = "PlanetHub"
	host.set_physics_process(false)
	host._content_id = yard.content.get_instance_id()
	assert_eq(_line(card), "", "not placed")
	for i: int in Rules.stands(site) + 1:
		host._stands.append(_prop(host))
	var title := host._words.title(site)
	assert_ne(title, "")
	assert_eq(Coastal.title(row, _world, _frame, _sites), title)
	assert_eq(_line(card), _want(title))
	assert_false(GameState.flags.has(host._flag))
	host._stands[0].hide()
	assert_eq(_line(card), "")
	host._stands[0].show()
	host.add_to_group(Favours.BUSY)
	assert_eq(_line(card), "")
	host.remove_from_group(Favours.BUSY)
	GameState.flags[host._flag] = DONE[site]
	_reload()
	assert_eq(_line(card), "", "stale host")
	host._flags = GameState.flags
	host._row = Rules.read(site, GameState.flags[host._flag])
	assert_true(Rules.done(site, host._row))
	assert_eq(_line(card), "", "finished on a prior visit")


func test_beetle_bop_needs_a_clear_board_and_stops_after_a_win() -> void:
	var row := _visit("ochre", 3)
	var card := _card("hub_fly_5")
	var boards := Boards.new()
	boards.name = "YardGames"
	boards.world = _world
	boards.so = _world.orbit
	boards.lumi = _world.patch
	boards.planet = "ochre"
	_world.add_child(boards)
	for d: Dictionary in YardGames.all():
		if d["id"] == "bop":
			boards.defs.append(d.duplicate(true))
	var game := boards.def_of("bop")
	assert_eq(row["game"], game["id"])
	assert_eq(int(game["site"]), _frame.hub)
	boards._cells["bop"] = [1]
	game["_left"] = 0
	assert_eq(_line(card), "")
	var board := _prop(boards)
	boards._boards["bop"] = board
	var title := tr(game["name"])
	var flight := _story.flight_destination(card)
	assert_eq(Coastal.title(row, _world, _frame, _sites), title)
	assert_eq(_line(card), _want(title))
	assert_false(GameState.flags.has("yard_games"))
	board.hide()
	assert_eq(_line(card), "")
	board.show()
	_world.field.hex_clean[1] = 0
	assert_eq(_line(card), "", "new litter since the last poll")
	_world.field.hex_clean[1] = 1
	game["_left"] = 1
	assert_eq(_line(card), "")
	game["_left"] = 0
	boards._result_t = 1.0
	assert_eq(_line(card), "")
	boards._result_t = 0.0
	_world.patch.hands_busy = true
	assert_eq(_line(card), "")
	_world.patch.hands_busy = false
	assert_eq(_line(card), _want(title))
	GameState.flags["games_won"] = ["bop"]
	_reload()
	assert_eq(_line(card), "")
	assert_eq(_story.flight_destination(card), flight)


func test_corran_letter_then_board_only_until_the_pieces_catch_up() -> void:
	var row := _visit("tidewell", 2)
	var card := _card("hub_fly_4")
	var sea := Sea.new()
	sea.world = _world
	sea.purpose = _sites.purpose
	sea.lumi = _world.patch
	sea._site = 2
	sea.ready_ = true
	_world.add_child(sea)
	var game := Chess.new()
	game.fun = sea
	game.id = "chess"
	sea.add_child(game)
	sea.parts["chess"] = game
	game.table = _prop(game)
	assert_eq(_line(card), "")
	assert_false(GameState.flags.has("tw_fun"))
	GameState.flags["tw_fun"] = {"chess": {}}
	var board := _want(tr("look at the chess board"))
	assert_eq(_line(card), board)
	game.bottle = _prop(game)
	game._from = 2
	assert_eq(_line(card), "", "still drifting")
	game._ashore = true
	var flags := GameState.flags.duplicate(true)
	assert_eq(Coastal.title(row, _world, _frame, _sites), tr("open the bottle"))
	assert_eq(_line(card), _want(tr("open the bottle")))
	assert_eq_deep(GameState.flags, flags)
	game.bottle.hide()
	assert_eq(_line(card), board)
	game.bottle.show()
	game.table.hide()
	assert_eq(_line(card), "")
	game.table.show()
	HubPlan.state(1)["woken"] = false
	assert_eq(_line(card), "", "needs two far bases")
	HubPlan.state(1)["woken"] = true
	game.mine()["found"] = [2]
	_reload()
	assert_eq(_line(card), board, "letter already read")
	game.moving = true
	assert_eq(_line(card), "")
	game.moving = false
	game.mine()["shown"] = 1
	_reload()
	assert_eq(_line(card), "", "move already played")
