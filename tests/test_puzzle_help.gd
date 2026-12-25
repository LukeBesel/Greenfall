extends GutTest
## Settings > Puzzles (systems/puzzle_help.gd): a puzzle finished for the player ends in the same save as
## one that was played, nothing is offered unless Settings says so, a second time does nothing, and
## easier puzzles leave the numbers of NORMAL alone.

const Jobs := preload("res://planet/planets/tidewell/island_jobs.gd")
const Foundry := preload("res://planet/planets/anvil/foundry_jobs.gd")
const Beetles := preload("res://planet/sites/scrap_beetles.gd")
const FAR := Vector3(0, 0, -5000)


## The planet as far as a puzzle asks it.
class World extends Node3D:
	var objectives: Objectives
	var tutorial: Tutorial
	var interactables: Interactables
	var patch: Node3D
	var field: HexField


class Steps extends Objectives:
	func _process(_delta: float) -> void:
		pass

	func current() -> Dictionary:
		return chain[step]


## A base whose chain has come to its job.
class Purpose extends HubPurpose:
	var job: Dictionary

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func current_step(i: int) -> Dictionary:
		var n: Vector2i = HubPlan.job_count(i, job)
		return job if n.x < n.y else {"do": "wake"}


class Walker extends Node3D:
	func up() -> Vector3:
		return Vector3.UP


class Boat extends Node3D:
	var flags: int = 0
	var aboard: bool = true
	var lumi: Walker

	func spot() -> Vector3:
		return Vector3(0, 100, 0)


## The mail round without a sea: only where the boat was brought is noted.
class Round extends "res://planet/planets/tidewell/mail_run.gd":
	var brought: Array[int] = []

	func _process(_delta: float) -> void:
		pass

	func _hopping() -> bool:
		return false

	func _bring_boat(stop: int) -> void:
		brought.append(stop)


var world: World
var _kept: Array
var _said: Array[String] = []


func before_each() -> void:
	_kept = [Settings.puzzle_help, GameState.flags, GameState.stats, GameState.orbit]
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = (_kept[3] as Dictionary).duplicate(true)
	GameState.orbit.erase("hub_plan")
	Settings.puzzle_help = Access.Puzzles.SKIP
	_said = []
	EventBus.toast.connect(_on_toast)
	world = World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	world.patch = Walker.new()
	world.add_child(world.patch)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	Settings.puzzle_help = _kept[0]
	GameState.flags = _kept[1]
	GameState.stats = _kept[2]
	GameState.orbit = _kept[3]


func _on_toast(text: String, _kind: String = "") -> void:
	_said.append(text)


func _ask(def: Dictionary) -> void:
	if world.objectives == null:
		world.objectives = autofree(Steps.new())
	world.objectives.chain = [def]
	world.objectives.step = 0
	world.objectives.revealed = true


## What a save would hold.
func _saved() -> String:
	return JSON.stringify([GameState.flags, GameState.stats, GameState.orbit], "", true)


# --- Bases' own jobs -----------------------------------------------------------------------------

func _all_jobs() -> Array:
	var out: Array = []
	for planet: String in ["tidewell", "anvil"]:
		for e: Dictionary in HubPlan.entries(planet):
			for step: Dictionary in HubPlan.chain(planet, int(e["site"])):
				if step["do"] == "job" and not step.has("play"):  # a play of its own is not offered (docs/PUZZLE_HELP.md)
					out.append([planet, int(e["site"]), step])
	return out


## The job laid out at its base, on clean ground.
func _job(planet: String, site: int, step: Dictionary) -> Node3D:
	GameState.orbit.erase("hub_plan")
	world.field = HexField.new()
	world.field.hex_clean = PackedByteArray([1])
	var script: GDScript = Jobs if planet == "tidewell" else Foundry
	var jobs: Node3D = script.new()
	jobs.set_process(false)
	world.add_child(jobs)
	var purpose: Purpose = autofree(Purpose.new())
	purpose.site = site
	purpose.job = step
	jobs.set("_purpose", purpose)
	jobs.set("_site", site)
	jobs.set("_step", step)
	var spots: Array = []
	for k: int in int(step["count"]):
		spots.append([10.0 * k, 500.0, 0.0, 0])
	(jobs.call("_state") as Dictionary)["spots"] = spots
	var nodes: Array[Node3D] = []
	for k: int in spots.size():
		var n := Node3D.new()
		jobs.add_child(n)
		n.position = Vector3(10.0 * k, 500.0, 0.0)
		nodes.append(n)
	jobs.set("_nodes", nodes)
	for k: int in nodes.size():
		jobs.call("_dress", k)
	if step.has("carry"):
		var dock := Node3D.new()
		jobs.add_child(dock)
		dock.position = Vector3(0, 500, 20)
		jobs.set("_dock", dock)
		jobs.call("_dress_dock")
	return jobs


## The save of a job, its spots in the order they were laid.
func _job_save(site: int, step: Dictionary) -> Dictionary:
	var out: Dictionary = HubPlan.job_peek(site, str(step["id"])).duplicate(true)
	if out.has("done"):
		(out["done"] as Array).sort()
	return out


func test_a_base_job_finished_for_the_player_is_saved_as_if_played() -> void:
	assert_eq(_all_jobs().size(), 22, "Tidewell's and Anvil's jobs without a play of their own")
	for found: Array in _all_jobs():
		var site: int = found[1]
		var step: Dictionary = found[2]
		var id: String = "%s %s" % [found[0], step["id"]]
		var jobs: Node3D = _job(found[0], site, step)
		for i: int in 60:
			jobs.call("use_focus")
		var played: Dictionary = _job_save(site, step)
		assert_eq((played["done"] as Array).size(), int(step["count"]), id + " can be played here")
		jobs.free()
		jobs = _job(found[0], site, step)
		for i: int in 3:  # part of it done, for some with a thing in hand
			jobs.call("use_focus")
		_said = []
		assert_true(jobs.call("can_skip_step", {}), id)
		jobs.call("skip_step", {})
		assert_eq(_job_save(site, step), played, id)
		assert_eq(_said.count(tr(str(step["done"]))), 1, id + " says once that it is done")
		var once: String = _saved()
		assert_false(jobs.call("can_skip_step", {}), id + " is over")
		jobs.call("skip_step", {})
		assert_eq(_saved(), once, id + ": a second time does nothing")
		jobs.free()


func test_a_base_job_is_only_offered_at_its_base() -> void:
	var found: Array = _all_jobs()[0]
	var jobs: Node3D = _job(found[0], found[1], found[2])
	(jobs.get("_purpose") as Purpose).site = -1
	assert_false(jobs.call("can_skip_step", {}))


func test_only_easier_puzzles_ring_the_next_spot_of_a_round() -> void:
	for found: Array in _all_jobs():
		var jobs: Node3D = _job(found[0], found[1], found[2])
		Settings.puzzle_help = Access.Puzzles.NORMAL
		jobs.call("_tend_ring")
		assert_null(jobs.get("_ring"))
		Settings.puzzle_help = Access.Puzzles.EASIER
		jobs.call("_tend_ring")
		assert_eq(int(jobs.get("_ringed")), 0 if (found[2] as Dictionary).get("in_order", false) else -1, str(found[2]["id"]))
		jobs.free()


# --- Ochre ---------------------------------------------------------------------------------------

## Sam's line on a small globe with three bases, as in test_ochre_lamps.gd.
func _lamps() -> OchreLampLine:
	var grid := SphereGrid.for_freq(40, 20.0)
	var terrain := SphereTerrain.new(grid)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var step: float = 620.0 / terrain.R
	var hubs: Array[Vector3] = [Vector3.UP, Vector3(sin(step), cos(step), 0), Vector3(0, cos(step), sin(step))]
	var land := OchreHinter.new()
	world.add_child(land)
	land.setup(grid, terrain, cells, hubs, 4471, null)
	land._finish_plan()
	land.set_process(false)
	land.focus = world.patch
	return _line(land)


func _line(land: OchreHinter) -> OchreLampLine:
	var out := OchreLampLine.new()
	out.land = land
	world.add_child(out)
	out.set_process(false)
	for i: int in 200:
		if out.ready_:
			break
		out._build(12)
	return out


## One road only: walking it may wake a lamp of the next one, where they meet at a base.
func _road_save(key: String) -> Array:
	return [int(GameState.stats[key]), str(GameState.flags[OchreLampLine.LIT][key])]


func test_a_road_of_lamps_finished_for_the_player_is_saved_as_if_walked() -> void:
	GameState.flags["ochre_line_open"] = true
	var line: OchreLampLine = _lamps()
	var land: OchreHinter = line.land
	var road: Dictionary = line.roads[0]
	for k: int in int(road["n"]):
		line._wake_near(line._xf[int(road["from"]) + k].origin)
	var walked: Array = _road_save(road["key"])
	line.free()
	GameState.flags = {"ochre_line_open": true}
	GameState.stats = {}
	line = _line(land)
	world.patch.global_position = FAR
	_ask({"id": "road", "trail": "road", "type": "stat", "key": road["key"], "from": 0, "target": int(road["n"]), "text": "Light the road"})
	assert_true(PuzzleHelp.offers_skip(world))
	assert_eq(PuzzleHelp.current(world)["text"], "Light the road")
	assert_true(PuzzleHelp.skip_current(world))
	assert_eq(_road_save(road["key"]), walked)
	var once: String = _saved()
	assert_false(PuzzleHelp.offers_skip(world), "it is lit")
	assert_false(PuzzleHelp.skip_current(world))
	assert_eq(_saved(), once, "a second time does nothing")


func test_half_a_road_leaves_the_other_half_for_the_next_step() -> void:
	GameState.flags["ochre_line_open"] = true
	var line: OchreLampLine = _lamps()
	var road: Dictionary = line.roads[0]
	line.skip_step({"trail": "road", "key": road["key"], "from": 0, "target": 3})
	assert_eq(line._lit.count(1), 3)
	assert_eq(int(GameState.stats[road["key"]]), 3)


func test_the_switch_is_left_to_the_player() -> void:
	GameState.flags["ochre_line_open"] = true
	assert_false(_lamps().can_skip_step({"trail": "switch", "key": "ochre_switch", "target": 1}))


## OH-3 on a straight road made by hand, as in test_ochre_last_haul.gd.
func _truck(land: OchreHinter, snags: Array) -> OchreLastHaul:
	GameState.flags = {"ochre_line_open": true, OchreLampLine.DONE: true}
	GameState.stats = {}
	var haul: OchreLastHaul = _line(land)._haul
	haul.set_process(false)
	GameState.stats = {}
	var r: float = land.terrain.R
	for i: int in 151:
		haul._path.append(Vector3(sin(i * 4.0 / r), cos(i * 4.0 / r), 0.0))
		haul._along.append(i * 4.0)
	haul._stop_m = [0.0, 150.0, 300.0, 450.0, 600.0]
	haul._leave_m = [0.0, 150.0, 300.0, 450.0, 600.0]
	haul._snags.assign(snags)
	_ask({"id": "ochre_haul_1", "trail": "haul", "part": "drive", "key": "ochre_haul_1", "type": "stat", "target": OchreLastHaul.TENTHS, "text": "Drive"})
	haul._build_truck()
	return haul


func _drive(haul: OchreLastHaul, seconds: float) -> void:
	for i: int in int(seconds * 10.0):
		world.patch.global_position = haul.truck.global_position + haul.truck.global_basis.x * 12.0
		haul._roll(0.1)


func test_a_drive_finished_for_the_player_is_saved_as_if_driven() -> void:
	GameState.flags = {"ochre_line_open": true, OchreLampLine.DONE: true}
	var first: OchreLampLine = _lamps()
	var land: OchreHinter = first.land
	first.free()
	var snags: Array = [{"m": 60.0, "kind": "stone"}, {"m": 220.0, "kind": "stone"}]
	var haul: OchreLastHaul = _truck(land, snags)
	_drive(haul, 20.0)
	haul._tend_snags(world.interactables)
	haul._clear_snag(0)
	_drive(haul, 30.0)
	var played: Dictionary = haul._state.duplicate(true)
	var stats: Dictionary = GameState.stats.duplicate(true)
	haul.line.free()
	haul = _truck(land, snags)
	world.patch.global_position = FAR
	assert_true(PuzzleHelp.skip_current(world))
	assert_almost_eq(float(haul._state["at"]), float(played["at"]), 0.5)
	assert_eq(haul._state["done"], played["done"], "the stone of the next drive still lies there")
	assert_eq(float(haul._state["off"]), float(played["off"]))
	assert_eq(int(GameState.stats["ochre_haul_1"]), int(stats["ochre_haul_1"]))
	var once: String = _saved()
	assert_false(PuzzleHelp.skip_current(world))
	assert_eq(_saved(), once, "a second time does nothing")


func test_a_fallen_crate_is_back_on_the_bed_after_a_skip() -> void:
	GameState.flags = {"ochre_line_open": true, OchreLampLine.DONE: true}
	var first: OchreLampLine = _lamps()
	var land: OchreHinter = first.land
	first.free()
	var haul: OchreLastHaul = _truck(land, [{"m": 40.0, "kind": "crate"}])
	_drive(haul, 15.0)
	assert_gte(float(haul._state["off"]), 0.0, "it fell")
	haul._tend_fallen(world.interactables)
	assert_true(PuzzleHelp.skip_current(world))
	assert_eq(float(haul._state["off"]), -1.0)
	assert_null(haul._fallen)
	assert_eq((haul._state["done"] as Array).size(), 1, "it does not fall again")


# --- The mail round --------------------------------------------------------------------------------

func _round() -> Round:
	GameState.flags = {}
	GameState.stats = {}
	var run := Round.new()
	world.add_child(run)
	run._world = world
	run.boat = Boat.new()
	world.add_child(run.boat)
	(run.boat as Boat).lumi = world.patch as Walker
	run._state = {"done": [], "read": []}
	run.ready_ = true
	return run


func _thing(run: Round, id: String) -> void:
	var n := Node3D.new()
	n.add_child(Node3D.new())  # what is seen of it
	run.add_child(n)
	run._things[id] = n


func test_a_leg_of_the_mail_round_finished_for_the_player_is_saved_as_if_sailed() -> void:
	var run: Round = _round()
	for k: int in run.spots_of(0):
		_thing(run, "0:%d" % k)
		if not run.is_buoy(0, k):
			run._haul("0:%d" % k, 0, k)
		else:
			run._right("0:%d" % k, 0, k)
	_thing(run, "stop:1")
	run._post("stop:1", 1)
	var sailed: String = _saved()
	var cards: int = _said.size()
	run.free()
	run = _round()
	_said = []
	_thing(run, "0:1")
	_ask({"id": "leg", "trail": "mail", "part": "leg", "leg": 0, "type": "stat", "key": run.key_of(0), "target": run.spots_of(0) + 1, "text": "Sail"})
	assert_true(PuzzleHelp.skip_current(world))
	assert_eq(_saved(), sailed)
	assert_eq(_said.size(), cards, "every postcard is shown")
	assert_eq(run.leg_now(), 1)
	assert_eq(run.brought, [1] as Array[int], "the boat lies at the end of the leg")
	assert_true(run._things.is_empty(), "what stood there is dressed again as done")
	assert_false(PuzzleHelp.skip_current(world), "the next leg is another step")
	assert_eq(_saved(), sailed)


func test_getting_the_mail_boat_going_is_left_to_the_player() -> void:
	assert_false(_round().can_skip_step({"trail": "mail", "part": "boat", "key": "tw_mail_boat"}))


# --- What is offered ------------------------------------------------------------------------------

func test_the_restart_checklist_can_be_finished_for_the_player() -> void:
	world.tutorial = autofree(Tutorial.new())
	world.tutorial.world = world
	assert_true(PuzzleHelp.offers_skip(world))
	assert_true(PuzzleHelp.skip_current(world))
	assert_true(world.tutorial.done())
	assert_eq(int(GameState.flags["tutorial_step"]), Tutorial.STEPS.size())
	assert_false(PuzzleHelp.skip_current(world), "over")


func test_nothing_is_offered_unless_settings_says_so() -> void:
	world.tutorial = autofree(Tutorial.new())
	world.tutorial.world = world
	var before: String = _saved()
	for level: int in [Access.Puzzles.NORMAL, Access.Puzzles.EASIER]:
		Settings.puzzle_help = level
		assert_false(PuzzleHelp.offers_skip(world))
		assert_false(PuzzleHelp.skip_current(world))
	assert_false(world.tutorial.done())
	assert_eq(_saved(), before)
	assert_false(PuzzleHelp.offers_skip(null))


func test_a_world_without_a_puzzle_offers_none() -> void:
	assert_true(PuzzleHelp.current(world).is_empty())
	_ask({"id": "clean", "type": "stat", "key": "hexes_cleaned", "target": 5, "text": "Clean"})
	assert_true(PuzzleHelp.current(world).is_empty())


# --- Easier ----------------------------------------------------------------------------------------

func test_normal_keeps_every_number_and_easier_widens_them() -> void:
	var at := func(deg: float) -> Vector3: return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(deg)) * 3.0
	Settings.puzzle_help = Access.Puzzles.NORMAL
	assert_eq(PuzzleHelp.wider(0.74), 0.74)
	assert_eq(Beetles.notice_s(), Beetles.num("notice_s"))
	assert_true(Beetles.in_reach(at.call(43.0), Vector3.FORWARD))
	assert_false(Beetles.in_reach(at.call(45.0), Vector3.FORWARD))
	assert_eq(WorldEvents.time_of({"id": "robot_hiccup", "duration_s": 300}), 300.0)
	Settings.puzzle_help = Access.Puzzles.EASIER
	assert_almost_eq(PuzzleHelp.wider(0.74), 1.295, 0.001)
	assert_gt(Beetles.notice_s(), Beetles.num("notice_s"))
	assert_true(Beetles.in_reach(at.call(75.0), Vector3.FORWARD))
	assert_false(Beetles.in_reach(at.call(80.0), Vector3.FORWARD))
	assert_eq(WorldEvents.time_of({"id": "robot_hiccup", "duration_s": 300}), 525.0)
	assert_eq(WorldEvents.time_of({"id": "rain_shower", "duration_s": 120}), 120.0, "a shower is only weather")
