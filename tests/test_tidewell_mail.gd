extends GutTest
## The last mail (planet/planets/tidewell/mail_run.gd): its numbers against the card, the lane over a
## small sea, what is saved, older saves, and the lines of sea_lines.gd. The whole round is sailed by
## tools/tw_mail_preview.gd (--tw-mail).

const Run := preload("res://planet/planets/tidewell/mail_run.gd")
const Lane := preload("res://planet/planets/tidewell/mail_lane.gd")
const Words := preload("res://planet/planets/tidewell/mail_words.gd")
const Props := preload("res://planet/planets/tidewell/mail_props.gd")
const Lines := preload("res://planet/planets/tidewell/sea_lines.gd")

var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _steps() -> Array:
	var route: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planets/tidewell/route.json"))
	return (route["objectives"] as Array).filter(func(d: Dictionary) -> bool: return d.get("trail", "") == "mail" and d.get("part") in ["boat", "leg"])


## A small globe that is all sea but for a wall of land with one gap.
func _sea(wall: bool) -> Lane:
	var grid := SphereGrid.for_freq(24, GlobeSpec.HEX_M)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(5)
	if wall:
		for c: int in grid.cell_count():
			var d: Vector3 = grid.centers[c]
			if absf(d.x) < 0.09 and not (d.z > 0.75 and absf(d.y) < 0.3):
				cells.state[c] = 0
	var lane := Lane.new()
	lane.setup(grid, cells, GlobeSpec.HEX_M * 24.0)
	return lane


func test_the_card_asks_for_every_spot_and_the_letter_of_each_leg() -> void:
	var run: Node3D = autofree(Run.new())
	var steps: Array = _steps()
	assert_eq(steps.size(), run.legs() + 1, "the boat, then a step for each leg")
	assert_eq(steps[0]["key"], Run.BOAT_STEP)
	for leg: int in run.legs():
		assert_eq(steps[leg + 1]["key"], Run.key_of(leg))
		assert_eq(int(steps[leg + 1]["leg"]), leg)
		assert_eq(int(steps[leg + 1]["target"]), run.spots_of(leg) + 1, steps[leg + 1]["id"])
	assert_eq((run.cfg["stops"] as Array).size(), run.legs() + 1)
	assert_eq(Words.letters().size(), run.legs(), "a letter for each stop")


func test_nothing_in_the_water_says_the_same_twice() -> void:
	var run: Node3D = autofree(Run.new())
	var count: Dictionary = {}
	for leg: int in run.legs():
		assert_eq((run.cfg["finds"][leg] as Array).size(), run.spots_of(leg), "leg %d" % leg)
		for k: int in run.spots_of(leg):
			var kind: String = run.kind_of(leg, k)
			assert_eq(run.nth_of(leg, k), int(count.get(kind, 0)))
			count[kind] = int(count.get(kind, 0)) + 1
	assert_gt(int(count["sack"]), 4)
	assert_lte(int(count["sack"]), Words.postcards().size())
	var prompts: Dictionary = {}
	for kind: String in count:
		prompts[Words.prompt(kind)] = true
		if kind not in ["bell", "lamp", "sack"]:
			assert_eq(Words.finds(kind).size(), int(count[kind]), kind)
		if kind not in ["bell", "lamp"]:
			assert_gt((autofree(Props.find(kind)) as Node3D).get_child_count(), 0, kind)
	assert_eq(prompts.size(), count.size(), "each kind has its own words on the key")


func test_every_leg_has_something_of_its_own() -> void:
	var run: Node3D = autofree(Run.new())
	var before: Array = []
	for leg: int in run.legs():
		var kinds: Array = run.cfg["finds"][leg]
		assert_ne(kinds, before, "leg %d" % leg)
		before = kinds


## From the sixth base on a trip at sea stands between two bases, and a leg never sails to a base that
## still sleeps.
func test_bases_and_trips_at_sea_take_turns() -> void:
	var steps: Array = PlanetSteps.objectives([], "tidewell")
	var awake: Array = [0]
	var sea: bool = false
	var run: Node3D = autofree(Run.new())
	for d: Dictionary in steps:
		var id: String = str(d["id"])
		if id.begins_with("hub_wake_"):
			var nth: int = int(id.trim_prefix("hub_wake_"))
			if nth > 6:
				assert_true(sea, "a trip before base %d" % nth)
			sea = false
			awake.append(nth - 1)
		if d.get("trail") == "mail":
			sea = true
			if d.get("part") == "leg" and int(run.cfg["stops"][int(d["leg"]) + 1]) >= 0:
				assert_has(awake, int(run.cfg["stops"][int(d["leg"]) + 1]), id)


## The last bases cost something that counts, and never more than the test player had by then
## (docs/PACING.md).
func test_late_bases_have_prices_that_grow_with_the_wallet() -> void:
	var before: float = 0.0
	for n: int in range(5, 11):
		var cost: float = float(Hub.far_cost(n, 2)["cubes"])
		assert_gt(cost, before * 2.0, "base %d" % (n + 2))
		before = cost
	assert_gt(float(Hub.far_cost(8, 2)["cubes"]), 5e8)
	assert_lt(before, 2e10)


func test_the_round_calls_only_at_bases_the_story_wakes() -> void:
	var run: Node3D = autofree(Run.new())
	var last: int = int((JSON.parse_string(FileAccess.get_file_as_string("res://data/planets/tidewell/planet.json")) as Dictionary)["hub_defaults"]["main_path"])
	for site: Variant in run.cfg["stops"]:
		assert_lt(int(site), last)
	assert_eq(int(run.cfg["stops"].front()), 0)
	assert_eq(int(run.cfg["stops"].back()), 0, "it ends at home")


func test_the_lane_goes_through_the_gap_and_keeps_off_the_shore() -> void:
	var lane: Lane = _sea(true)
	var a: int = lane.grid.cell_at(Vector3(0.6, -0.5, 0.3).normalized())
	var b: int = lane.grid.cell_at(Vector3(-0.6, -0.5, 0.3).normalized())
	var way: PackedInt32Array = await lane.find(a, b, get_tree())
	assert_gt(way.size(), 8)
	assert_eq(way[0], a)
	assert_eq(way[way.size() - 1], b)
	for i: int in way.size():
		assert_true(lane.open(way[i]))
		if i > 0:
			assert_true(lane.grid.neighbors(way[i - 1]).has(way[i]), "hex by hex")


func test_no_lane_where_no_water_joins_them() -> void:
	var lane: Lane = _sea(true)
	for c: int in lane.grid.cell_count():
		if absf(lane.grid.centers[c].x) < 0.09:
			lane._state[c] = 0
	var way: PackedInt32Array = await lane.find(lane.grid.cell_at(Vector3(1, 0, 0)), lane.grid.cell_at(Vector3(-1, 0, 0)), get_tree())
	assert_true(way.is_empty())


func test_the_lane_goes_round_what_stands_in_the_sea() -> void:
	var lane: Lane = _sea(false)
	var a: int = lane.grid.cell_at(Vector3(0.5, 0, 0.8).normalized())
	var b: int = lane.grid.cell_at(Vector3(-0.5, 0, 0.8).normalized())
	var rig := Vector3(0, 0, 1)
	lane.solids = func(dir: Vector3, m: float) -> Array:
		return [[rig, 14.0]] if dir.angle_to(rig) * lane.radius < m else []
	for c: int in await lane.find(a, b, get_tree()):
		assert_gt(lane.grid.centers[c].angle_to(rig) * lane.radius, 14.0)


func test_an_older_save_that_answered_the_radio_has_its_mail_out() -> void:
	var run: Node3D = autofree(Run.new())
	run._skip()
	for d: Dictionary in _steps():
		assert_gte(int(GameState.stats.get(d["key"], 0)), int(d["target"]), d["id"])


## The world of the round as far as the card goes.
class Card extends Node3D:
	var objectives: Objectives


func test_the_round_is_looked_for_before_the_card_asks_for_the_boat() -> void:
	var world: Card = autofree(Card.new())
	world.objectives = autofree(Objectives.new())
	var chain: Array[Dictionary] = []
	for i: int in 12:
		chain.append({"id": "s%d" % i})
	chain[9]["id"] = Run.BOAT_STEP
	world.objectives.chain = chain
	var run: Node3D = autofree(Run.new())
	run._world = world
	for at: Array in [[0, 9, false], [4, 5, false], [9, 0, true], [11, -2, true]]:
		world.objectives.step = at[0]
		assert_eq(run.steps_to(Run.BOAT_STEP), at[1])
		assert_eq(run.open(), at[2], "nothing of it is seen before its step")
	assert_gte(run.AHEAD_STEPS, 2, "the lanes are ready when the boat is asked for")


func test_what_is_done_counts_and_is_saved() -> void:
	var run: Node3D = autofree(Run.new())
	run._state = JSON.parse_string(JSON.stringify({"done": ["0:0", "0:3"], "read": [0], "lanes": []}))
	run._count(0)
	assert_eq(int(GameState.stats[Run.key_of(0)]), 3, "two spots and the letter")
	assert_eq(run.leg_now(), 0, "the leg waits for its other spots")
	assert_eq(run._next_spot(0), 1)
	assert_true(GameState.flags.has(Run.STATE))


func test_the_last_legs_start_again_from_a_base() -> void:
	var run: Node3D = autofree(Run.new())
	var stops: Array = run.cfg["stops"]
	for leg: int in run.legs():
		assert_gte(int(stops[run.recall_stop()]), 0, "leg %d: the rocket can land there" % (leg + 1))
		GameState.stats[Run.key_of(leg)] = run.spots_of(leg) + 1
	assert_eq(int(stops[run.recall_stop()]), 0, "afterwards the boat lies at home")


class Globe extends Node:
	var terrain: SphereTerrain


class Orbit extends Node:
	var globe: Globe


class Sea extends Node3D:
	var orbit: Orbit
	var patch: Patch
	var interactables: Interactables

	func try_interact(p: Patch) -> void:
		interactables.try_use(p.global_position)


class BoatRace extends Races:
	func _ready() -> void:
		pass  # Keep the ride check without setting up race boards and a HUD.


func _moored_mail() -> Run:
	var w := Sea.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	w.orbit = Orbit.new()
	w.add_child(w.orbit)
	w.orbit.globe = Globe.new()
	w.orbit.add_child(w.orbit.globe)
	w.orbit.globe.terrain = SphereTerrain.new(SphereGrid.for_freq(24, GlobeSpec.HEX_M))
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	w.patch = Patch.new()
	w.patch.sphere_motor = SphereMotor.new()
	w.patch.world = w
	w.add_child(w.patch)
	var run := Run.new()
	run._world = w
	run.lane = _sea(false)
	run._state = {"at": [0.0, 1.0, 0.0], "look": [0.0, 0.0, -1.0], "done": []}
	w.add_child(run)
	run._build_boat()
	return run


func test_a_slow_boat_ignores_interact_until_the_race_ends() -> void:
	GameState.stats[Run.BOAT_STEP] = 1
	var mail := _moored_mail()
	var w := mail._world as Sea
	var race := BoatRace.new()
	race.name = "Races"
	race.world = w
	race.planet = "tidewell"
	w.add_child(race)
	var controls := FeelProbe.FeelInput.new()
	var p := w.patch
	p.input = controls
	p.global_position = mail.boat.global_position
	controls.interact = true
	p._handle_interact()
	assert_true(race._aboard(), "E takes the wheel")

	var start := p.global_position
	var way := Races.Way.new(PackedVector3Array([start.normalized(), Vector3.RIGHT]), w.orbit.globe.terrain.R)
	race.run = {"ride": "boat", "m": 0.0, "lost": 0.0}
	p.sphere_motor.hv = Vector3.RIGHT * 2.9
	assert_eq(w.interactables.prompt(start), "")
	controls.interact = true
	p._handle_interact()
	assert_true(race._aboard() and not race._still_on(way, p.global_position, 0.016, 1.0), "E cannot end the race")
	assert_true(Races.running(w))
	assert_eq(p.global_position, start)

	race.run.clear()
	p.sphere_motor.hv = Vector3.RIGHT * 3.0
	assert_eq(w.interactables.prompt(start), "")
	controls.interact = true
	p._handle_interact()
	assert_true(race._aboard(), "still too fast")
	p.sphere_motor.hv = Vector3.RIGHT * 2.9
	assert_ne(w.interactables.prompt(start), "")
	controls.interact = true
	p._handle_interact()
	assert_false(race._aboard(), "E steps off after the race")
	assert_false(p.has_meta("aboard"))


## He rode the sled up to the boat and got off: the next E put him on the sled again.
func test_ridden_up_to_the_boat_the_sled_leaves_e_to_the_wheel() -> void:
	HoverSled.register_upgrade()
	var upgrades: Dictionary = GameState.upgrades
	GameState.upgrades = {HoverSled.UPGRADE_ID: 1}
	var run := _moored_mail()
	var w := run._world as Sea
	var e: Dictionary = w.interactables._items[0]
	e["enabled"] = Callable()  # no rocket in this small world
	var sled := HoverSled.new()
	sled.lumi = w.patch
	w.add_child(sled)
	w.patch.global_position = run.boat.global_position + Vector3(2, 0, 0)
	sled.mount()
	sled.dismount()
	assert_lt(sled.global_position.distance_to(w.patch.global_position), HoverSled.REACH, "the sled is right beside him")
	assert_eq(w.interactables.nearest(w.patch.global_position), e, "and so is the boat")
	assert_false(sled.takes_e(), "he came for the boat: E is the wheel's")
	w.patch.global_position = run.boat.global_position + Vector3(9, 0, 0)
	sled._process(0.1)
	w.patch.global_position = sled.global_position + Vector3(1, 0, 0)
	assert_true(sled.takes_e(), "back at the sled, he rides again")
	GameState.upgrades = upgrades


func test_each_story_line_comes_at_its_moment() -> void:
	var beats: Array = (Homeward.state()["beats"] as Array)
	var had: Array = beats.duplicate()
	beats.clear()  # a computer that has played the game has a profile with moments in it
	assert_eq(Lines.due(false, 0.2, false), [] as Array[String])
	assert_eq(Lines.due(true, 0.8, false), ["letter", "three_quarters"] as Array[String])
	assert_eq(Lines.due(false, 1.0, true), ["finish"] as Array[String])
	Homeward.mark_beat(Lines.SAID + "letter")
	assert_eq(Lines.due(true, 0.2, false), [] as Array[String], "only once")
	beats.assign(had)


class Boat extends Node3D:
	var aboard: bool = false


func test_he_is_only_put_ashore_when_he_is_at_the_wheel() -> void:
	var run: Node3D = autofree(Run.new())
	run.boat = autofree(Boat.new())
	run.go_ashore()
	assert_false(run._ashore, "the hat hung up on foot: the next ride is his own")
	run.boat.aboard = true
	run.go_ashore()
	assert_true(run._ashore)


func test_he_does_not_hop_with_the_boat_under_him() -> void:
	var lumi: Patch = autofree(Patch.new())
	lumi.sphere_motor = SphereMotor.new()
	lumi.set_meta("aboard", true)
	assert_false(lumi.can_hop())
