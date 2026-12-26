extends GutTest
## Drive Pipe Bend's optional round on a small set of handles. Same save
## dictionaries, next-flight card, interactable registry and materials as play.

const Walk := preload("res://planet/planets/rime/jobs/pulse_walk.gd")
const Props := preload("res://planet/planets/rime/jobs/pulse_props.gd")
const REPAIR := {"id": "pulse", "count": 5}


class Page extends Node:
	var is_open := false


class Yard extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch
	var interactables: Interactables
	var objectives: Objectives
	var field: SphereField
	var doc_view: DocumentView
	var codex: Page
	var launching := false


class Pilot extends Patch:
	func _ready() -> void:
		set_physics_process(false)
		set_process(false)


class Jobs extends Node:
	var game: Node3D
	var _laying_out := false


class Pipe extends "res://planet/planets/rime/jobs/rime_job.gd":
	var notes: Array[String] = []

	func sound(_id: String, _else: String, _pitch: float = 1.0, _db: float = -4.0) -> void:
		pass

	func read(_header: String, _title: String, body: String) -> void:
		notes.append(body)


var _old: Array
var _yard: Yard
var _pipe: Pipe
var _host: Treasures
var _stops: Array[Node3D]
var _walk: Walk
var _card: Dictionary
var _flight_step: int


func before_each() -> void:
	_old = [GameState.flags, GameState.orbit, GameState.stats, PlanetCfg.current, HubPlan.active_planet, InputGuard.away]
	GameState.flags = {"rocket_tier": 3}
	GameState.orbit = {"rocket_owned": true}
	GameState.stats = {}
	PlanetCfg.current = "rime"
	HubPlan.active_planet = "rime"
	InputGuard.away = false


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.orbit = _old[1]
	GameState.stats = _old[2]
	PlanetCfg.current = _old[3]
	HubPlan.active_planet = _old[4]
	InputGuard.away = _old[5]


func test_rules_without_a_yard() -> void:
	var marks := PackedFloat32Array([0, 10, 20, 30, 40, 50, 60])
	for bad: Variant in [null, "1", 1.5, -1, 9, INF, NAN]:
		assert_eq(Walk.stage({"next": bad}), Walk.START)
	var s := {}
	assert_false(Walk.advance(s, 1, true))
	assert_true(s.is_empty())
	assert_true(Walk.advance(s, 0, false))
	assert_false(Walk.advance(s, 0, true))
	assert_false(Walk.advance(s, 1, false))
	assert_eq(Walk.resume_front({"next": 2.0, "m": -5}, marks), 10.0)
	assert_eq(Walk.resume_front({"next": 2.0, "m": INF}, marks), 10.0)
	assert_eq(Walk.resume_front({"next": 2.0, "m": 90}, marks), 20.0)
	assert_eq(Walk.flow(8.0, 10.0, false, -1.0), 8.0)
	assert_eq(Walk.flow(8.0, 10.0, true, 60.0), 10.0)
	for i: int in range(1, Walk.RETURN):
		assert_false(Walk.advance(s, i + 1, true))
		assert_false(Walk.advance(s, i, false))
		assert_true(Walk.advance(s, i, true))
	assert_true(Walk.advance(s, Walk.RETURN, false))
	assert_false(Walk.advance(s, Walk.RETURN, true))
	assert_false(Walk.advance(s, Walk.DONE, true))
	assert_eq(Walk.stage(s), Walk.DONE)


func _yard_at_bend() -> void:
	_yard = Yard.new()
	add_child_autofree(_yard)
	_yard.patch = Pilot.new()
	_yard.add_child(_yard.patch)
	_yard.doc_view = autofree(DocumentView.new())
	_yard.codex = autofree(Page.new())
	_yard.interactables = Interactables.new()
	_yard.add_child(_yard.interactables)
	var grid := SphereGrid.for_freq(4, 10.0)
	_yard.field = SphereField.new(grid, SphereTerrain.new(grid, 17), SphereCells.new(grid.cell_count()), 17)
	_yard.field.hex_hub[1] = 0
	_yard.field.hex_water[1] = 0
	_yard.field.hex_clean[1] = 0
	_yard.orbit = SliceOrbit.new()
	_yard.orbit.w = _yard
	_yard.add_child(_yard.orbit)
	var frame := HubFrame.new()
	frame.name = "HubFrame"
	frame.hub = Walk.SITE
	_yard.add_child(frame)
	frame.set_process(false)
	_yard.orbit.hub_frame = frame
	var sites: OrbitSites = autofree(OrbitSites.new())
	_yard.orbit.sites = sites
	sites.sm = autofree(SiteManager.new())
	sites.sm.planet_id = "rime"
	for i: int in HubPlan.entries("rime").size():
		sites.sm.sites.append({"cell": i})
	sites.purpose = autofree(HubPurpose.new())
	sites.purpose.sites = sites
	sites.purpose.sm = sites.sm
	sites.purpose.site = Walk.SITE
	sites.purpose.planet = "rime"
	var jobs := Jobs.new()
	_yard.add_child(jobs)
	sites.purpose.jobs = jobs
	_pipe = Pipe.new()
	jobs.add_child(_pipe)
	jobs.game = _pipe
	_pipe.setup(jobs, _yard, REPAIR)
	_stops = []
	for i: int in 6:
		var n := Node3D.new()
		_pipe.add_child(n)
		n.position = Vector3(i * 10.0, 1000.0, 0)
		_stops.append(n)
	var arm := Node3D.new()
	arm.name = "Arm"
	_stops[0].add_child(arm)
	_yard.patch.position = _stops[0].position
	_host = Treasures.new()
	_host.name = "Treasures"
	_host.world = _yard
	_host.hub_index = Walk.SITE
	_host.planet = "rime"
	_host.position = Vector3(0, 1000, 0)
	frame.add_child(_host)
	_host.set_process(false)
	var story: Objectives = autofree(Objectives.new())
	_yard.objectives = story
	story.world = _yard
	story.revealed = true
	story.chain = PlanetSteps.objectives([], "rime")
	_card = {}
	for i: int in story.chain.size():
		if story.chain[i].get("id") == "hub_fly_11":
			_card = story.chain[i]
			_flight_step = i
			story.step = i
			break
	assert_false(_card.is_empty())
	HubPlan.finish_job(Walk.SITE, REPAIR)
	HubPlan.state(Walk.SITE)["woken"] = true


func _mount() -> void:
	var mat := Props.frost_mat()
	mat.set_shader_parameter("calm", 1.0)
	_walk = Walk.new()
	_pipe.add_child(_walk)
	_walk.setup(_pipe, _stops, PackedFloat32Array([10, 20, 30, 40, 50]), 60.0, Vector3(60, 1000, 0), mat)
	_walk._process(0.0)


func _save() -> Dictionary:
	return HubPlan.job_peek(Walk.SITE, Walk.KEY)


func _check_flight() -> void:
	assert_eq(_yard.objectives.step, _flight_step)
	assert_eq(_yard.objectives.flight_destination(_card), HubPlan.hub_name("rime", 8))
	assert_eq(HubPlan.job_count(Walk.SITE, REPAIR), Vector2i(5, 5))


func _touch(i: int) -> void:
	_yard.patch.global_position = _stops[i].global_position
	_walk._process(12.0)
	_walk._use()
	assert_eq(Walk.stage(_save()), i + 1)


func test_waits_for_wake_and_yields_the_key_to_the_job() -> void:
	_yard_at_bend()
	HubPlan.state(Walk.SITE)["woken"] = false
	_mount()
	_walk._use()
	assert_false(_walk._enabled())
	assert_true(_save().is_empty())
	HubPlan.state(Walk.SITE)["woken"] = true
	_walk._mat.set_shader_parameter("calm", 0.5)
	_walk._process(1.0)
	assert_false(_walk._enabled())
	_walk._mat.set_shader_parameter("calm", 1.0)
	_walk._process(1.0)
	assert_true(_walk._enabled())
	assert_true(_save().is_empty())
	var priority := _stops[0]
	_yard.interactables.register(priority, 2.4, "test", func() -> void: pass)
	assert_eq(_yard.interactables.nearest(_yard.patch.global_position).get("node"), priority)
	_yard.interactables.unregister(priority)
	assert_eq(_yard.interactables.nearest(_yard.patch.global_position).get("node"), _walk)
	_yard.launching = true
	_walk._use()
	assert_true(_save().is_empty())
	_yard.launching = false
	_check_flight()


func test_leave_after_two_checks_and_reload_mid_pipe() -> void:
	_yard_at_bend()
	_mount()
	_check_flight()
	_touch(0)
	_yard.patch.global_position = _stops[1].global_position
	_walk._use()
	assert_eq(Walk.stage(_save()), 1)
	assert_true(_walk._prompt().begins_with("~ "))
	_touch(1)
	_touch(2)
	_walk._process(2.0)
	var metres := float(_save()["m"])
	assert_gt(metres, 20.0)
	assert_lt(metres, 30.0)
	_check_flight()
	_yard.orbit.hub_frame.hub = 8
	_walk._process(1.0)
	assert_false(_walk._enabled())
	_walk.free()
	assert_eq(_yard.interactables.count(), 0)
	GameState.orbit = JSON.parse_string(JSON.stringify(GameState.orbit))
	_yard.orbit.hub_frame.hub = Walk.SITE
	_mount()
	assert_eq(_walk.global_position, _stops[3].global_position)
	assert_almost_eq(_walk._front, metres, 0.001)
	for i: int in range(3, 6):
		_touch(i)
	_walk._process(12.0)
	assert_eq(Walk.stage(_save()), Walk.COIL)
	_yard.patch.global_position = _walk.global_position
	# A non-pausing page must not consume the bearing for the journey back.
	_yard.codex.is_open = true
	_walk._process(0.3)
	assert_eq(Walk.stage(_save()), Walk.COIL)
	_yard.codex.is_open = false
	_walk._process(0.3)
	assert_eq(Walk.stage(_save()), Walk.RETURN)
	assert_eq(_walk.global_position, _stops[0].global_position)
	_yard.patch.global_position = _walk.global_position
	_walk._use()
	_walk._use()
	assert_eq(Walk.stage(_save()), Walk.DONE)
	assert_false(Treasures.is_kept(Walk.RACK))
	assert_true(_pipe.notes.is_empty())
	_walk.free()
	_mount()
	assert_false(_walk._enabled())
	_check_flight()


func test_buried_rack_cannot_be_found_from_saved_coordinates() -> void:
	_yard_at_bend()
	var rack := Node3D.new()
	_host.add_child(rack)
	rack.position = Vector3(3, 0, 9)
	var spots := {Walk.RACK: {"pos": [3, 0, 9], "hub": Walk.SITE}}
	_host.placed.append({"id": Walk.RACK, "node": rack, "def": Treasures.def(Walk.RACK), "hex": 1})
	assert_eq(Walk.rack_point(_host, _yard, spots), Vector3.INF)
	_yard.field.hex_clean[1] = 1
	rack.hide()
	assert_eq(Walk.rack_point(_host, _yard, spots), Vector3.INF)
	rack.show()
	assert_eq(Walk.rack_point(_host, _yard, spots), rack.global_position)
	assert_false(Treasures.is_kept(Walk.RACK))


func test_kept_rack_returns_to_local_spot_and_reads_only_once() -> void:
	_yard_at_bend()
	GameState.flags["treasures"] = [Walk.RACK]
	var spots := {Walk.RACK: {"pos": [3, 0, 9], "hub": Walk.SITE}}
	GameState.flags["treasure_spots"] = spots
	var flags := GameState.flags.duplicate(true)
	HubPlan.job_state(Walk.SITE, Walk.KEY)["next"] = Walk.RETURN
	_mount()
	assert_eq(_walk.global_position, Vector3(3, 1000, 9))
	_yard.patch.global_position = _walk.global_position
	_walk._use()
	_walk._use()
	assert_eq(_pipe.notes.size(), 1)
	assert_eq_deep(GameState.flags, flags)
	_check_flight()
	_host.hub_index = 8
	assert_eq(Walk.rack_point(_host, _yard, spots), Vector3.INF)
	_host.hub_index = Walk.SITE
	for bad: Variant in [null, {}, {"hub": 8, "pos": [3, 0, 9]}, {"hub": 15, "pos": [0, "x", 9]}]:
		assert_eq(Walk.rack_point(_host, _yard, {Walk.RACK: bad}), Vector3.INF)
