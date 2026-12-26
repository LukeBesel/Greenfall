extends GutTest
## Return to the same stop with its old ticket cursor. Exercise the actual prompt,
## proximity, action and story toast, with a small street in place of a planet.
const Seat := preload("res://planet/planets/verdance/marks/seat_garden.gd")
const DIR := "res://planet/planets/verdance/marks/"
const LATER := {
	"vg_row_tray": "vg_row_shower",
	"vg_gantry_cog": "vg_gantry_spool",
	"vg_heights_coil": "vg_heights_receiver",
}


class Yard extends Node3D:
	var orbit: SliceOrbit
	var interactables: Interactables


var _keep: Array
var _marks: CleanMarks
var _use: Interactables
var _lines: Array[String] = []


func before_each() -> void:
	_keep = [GameState.flags, CradleMode.profile, Settings.reduced_motion, HubPlan.active_planet]
	GameState.flags = {}
	CradleMode.profile = CradleMode.default_profile()
	Settings.reduced_motion = true
	HubPlan.active_planet = "verdance"
	var yard: Yard = add_child_autofree(Yard.new())
	_use = Interactables.new()
	yard.interactables = _use
	yard.add_child(_use)
	yard.orbit = autofree(SliceOrbit.new())
	var towns := OrbitSites.new()
	yard.orbit.sites = towns
	yard.orbit.add_child(towns)
	towns.sm = SiteManager.new()
	towns.add_child(towns.sm)
	for site: int in HubPlan.entries("verdance").size():
		var p := SitePrefab.new()
		p.position = Vector3(0, 2400, 30 * site)
		yard.add_child(p)
		p.content = Node3D.new()
		p.add_child(p.content)
		var town := VerdanceSite.new()
		p.content.add_child(town)
		town.furniture = StreetFurniture.new()
		town.add_child(town.furniture)
		town.furniture.benches.append(Transform3D(Basis.IDENTITY, Vector3(16, 0, 2)))
		p.is_built = true
		towns.sm.sites.append({"transform": p.global_transform})
		towns.sm.prefabs.append(p)
	_marks = CleanMarks.new()
	_marks.world = yard
	yard.add_child(_marks)
	_marks.setup("verdance", PlanetFiles.read("verdance", "marks.json"), DIR)
	_marks.set_process(false)
	_marks.note_share(1.0)
	_lines.clear()
	EventBus.toast.connect(_notice)


func after_each() -> void:
	EventBus.toast.disconnect(_notice)
	GameState.flags = _keep[0]
	CradleMode.profile = _keep[1]
	Settings.reduced_motion = _keep[2]
	HubPlan.active_planet = _keep[3]


func _notice(line: String, _kind: String) -> void:
	_lines.append(line)


func _read(at: Vector3, line: String) -> void:
	_lines.clear()
	assert_true(_use.try_use(at))
	assert_eq_deep(_lines, [line])


func _reload(first: String, later: String) -> void:
	var wire := JSON.stringify(GameState.flags)
	for id: String in [first, later]:
		_marks._take_down(id)
	await get_tree().process_frame
	assert_eq(_use.count(), 0)
	GameState.flags = JSON.parse_string(wire)
	for id: String in [first, later]:
		_marks._stand(_marks.marks[id])
	assert_eq(_use.count(), 1)


func test_charted_is_not_visited_and_old_cursors_survive(first: String = use_parameters(LATER.keys())) -> void:
	var later: String = LATER[first]
	var seat := _marks.marks[first] as Seat
	_marks._stand(seat)
	var at := seat._seat * Vector3(0, 0, 1.35)
	assert_eq(_use.prompt(seat._seat * Vector3(0, 0, 2.8)), "")
	assert_lt(absf(seat._reader.global_position.y - seat._seat.origin.y - 0.62), 0.002)
	var front := tr("%s   read the seed tickets") % "E"
	var turn := tr("%s   turn the seed ticket over") % "E"
	var home := Homeward.state()
	home["drive"] = 5
	home["pct"]["verdance"] = 1.0
	home["beats"].append(Homeward.leave_story_beat(0))
	assert_true(Homeward.charted(1, [1.0]))
	assert_eq(Homeward.world_of(1), -1)
	_read(at, seat.ticket())
	assert_eq(_use.prompt(at), front)
	_read(at, seat.ticket())
	assert_eq_deep(seat.state(), {"last": first, "newest": first})
	Homeward.make_planet_world(1, 1)
	CradleMode.profile["current"] = 1
	assert_eq(_use.prompt(at), front)
	CradleMode.profile["current"] = 0
	home["drive"] = 7
	home["done"] = true
	GameState.flags["treasures"] = []
	for d: Dictionary in Treasures.all("verdance"):
		GameState.flags["treasures"].append(d["id"])
	GameState.flags["treasure_spots"] = {"tin_rocket": {"hub": 0, "hex": 8, "pos": [21, 0, 13], "yaw": 1.2}}
	# An old save can have a new pot waiting when the first ticket was read before leaving.
	await _reload(first, later)
	var expected := GameState.flags.duplicate(true)
	assert_eq(_use.prompt(at), turn)
	assert_eq_deep(GameState.flags, expected)
	seat = _marks.marks[first] as Seat
	_read(at, tr(str(seat.def["ticket_back"]["text"])))
	expected[CleanMarks.STATE]["own"][first]["back_read"] = true
	assert_eq_deep(GameState.flags, expected)
	assert_true(Homeward.restored(0) and Homeward.done())
	await _reload(first, later)
	seat = _marks.marks[first] as Seat
	var other := _marks.marks[later] as Seat
	assert_eq(_use.prompt(at), front)
	_read(at, other.ticket())
	_read(at, seat.ticket())
	assert_eq(_use.prompt(at), front)
	_read(at, other.ticket())


func test_first_read_on_return_still_starts_with_the_newest_front(first: String = use_parameters(LATER.keys())) -> void:
	Homeward.make_planet_world(1, 1)
	var seat := _marks.marks[first] as Seat
	var other := _marks.marks[LATER[first]] as Seat
	_marks._stand(seat)
	_marks._stand(other)
	var at := seat._seat * Vector3(0, 0, 1.35)
	var front := tr("%s   read the seed tickets") % "E"
	assert_eq(_use.prompt(at), front)
	assert_false(CleanMarks.st()["own"].has(first))
	_read(at, other.ticket())
	assert_eq(_use.prompt(at), front)
	_read(at, seat.ticket())
	assert_eq(_use.prompt(at), tr("%s   turn the seed ticket over") % "E")
	_read(at, tr(str(seat.def["ticket_back"]["text"])))
	_read(at, other.ticket())


func test_only_three_existing_stops_have_a_back() -> void:
	var actual: Array[String] = []
	for seat: Seat in _marks.marks.values():
		if seat.def.has("ticket_back"):
			assert_eq(int(seat.def["slot"]), 0)
			assert_false(str(seat.def["ticket_back"]["text"]).is_empty())
			actual.append(seat.id)
	assert_eq_deep(actual, LATER.keys())
	Homeward.make_planet_world(1, 1)
	var plain := _marks.marks["vg_yard_kettle"] as Seat
	_marks._stand(plain)
	var at := plain._seat * Vector3(0, 0, 1.35)
	_read(at, plain.ticket())
	_read(at, plain.ticket())
	assert_false(plain.state().has("back_read"))
