extends GutTest
## The Borehole's lamp (planet/planets/rime/jobs/shaft_rules.gd): the way down can be done with the keys, the
## ice holds until it is warmed, help comes when it is due, and a save brings everything back.

const Job := preload("res://planet/planets/rime/jobs/shaft.gd")
const Rules := preload("res://planet/planets/rime/jobs/shaft_rules.gd")
const D: float = 1.0 / 60.0

var step: Dictionary


func before_all() -> void:
	for s: Dictionary in HubPlan.chain("rime", 5):
		if s["do"] == "job":
			step = s


func _rest(r: Rules, seconds: float, keys: Vector2 = Vector2.ZERO, read_: Array = []) -> PackedStringArray:
	var out: PackedStringArray = []
	for k: int in int(seconds / D):
		out.append_array(r.tick(D, keys, read_))
	return out


func test_every_text_is_there() -> void:
	assert_eq((step["marks"] as Array).size(), int(step["count"]))
	for m: Dictionary in step["marks"]:
		for key: String in ["prompt", "hint", "header", "title", "body", "text"]:
			assert_gt(str(m.get(key, "")).length(), 4, key)
		assert_lt(str(m["text"]).length(), 90)
		assert_lt(absf(float(m["angle"])), float(step["reach_deg"]))
		assert_lte(float(m["at"]), float(step["bottom"]))
	for f: Dictionary in step["finds"]:
		assert_lt(str(f["text"]).length(), 90)
	for g: String in ["lever", "keys", "ice"]:
		assert_true(step["guide"][g].has("text"))


func test_the_careful_player_reads_all_five() -> void:
	var r: Rules = Rules.new(step)
	var read_: Array = []
	var t: float = 0.0
	while read_.size() < 5 and t < 240.0:
		r.tick(D, r.steer(read_), read_)
		t += D
		if r.mark >= 0 and r.caught >= 1.0 and r.mark not in read_:
			read_.append(r.mark)
	assert_eq(read_, [0, 1, 2, 3, 4])
	assert_lt(t, 120.0)
	gut.p("without a stop or a wrong turn: %.0f s" % t)


func test_the_ice_holds_until_every_lump_is_warm() -> void:
	var r: Rules = Rules.new(step)
	_rest(r, 40.0, Vector2(0, 1))
	assert_almost_eq(r.y, float(step["ice"]["at"]), 0.01)
	assert_eq(r.ice[1], 1.0, "the lump under the lamp melts by itself")
	assert_false(r.open())
	r.turn = -44.0
	assert_true("ice" in _rest(r, 3.0))
	r.turn = 44.0
	assert_true("open" in _rest(r, 3.0))
	_rest(r, 20.0, Vector2(0, 1))
	assert_almost_eq(r.y, float(step["bottom"]), 0.01)


func test_a_mark_wants_the_light_on_it_and_a_still_lamp() -> void:
	var r: Rules = Rules.new(step)
	r.y = 30.6
	r.turn = 0.0
	_rest(r, 3.0)
	assert_eq(r.mark, -1, "beside it nothing is found")
	r.turn = 36.0
	_rest(r, 2.0)
	assert_eq(r.mark, 1)
	assert_eq(r.caught, 1.0)
	assert_almost_eq(r.turn, 40.0, 1.0, "the light settles on it")
	r = Rules.new(step)
	assert_false("caught" in _rest(r, 4.0, Vector2(0, 1)), "going past the first at full speed reads nothing")


func test_help_comes_when_it_is_due() -> void:
	var r: Rules = Rules.new(step)
	assert_eq(r.help([]), "keys")
	_rest(r, 1.5, Vector2(1, 1))
	assert_eq(r.help([]), "")
	_rest(r, float(step["hint_s"]))
	assert_eq(r.help([]), "hint")
	r.y = 57.0
	assert_eq(r.help([0, 1, 2]), "ice")


func test_a_save_comes_back() -> void:
	var r: Rules = Rules.new(step)
	r.y = 57.4
	r.turn = -20.0
	r.ice.assign([1.0, 0.4, 0.0])
	r.seen.assign([0, 1])
	var saved: Dictionary = {}
	r.write_state(saved)
	saved = JSON.parse_string(JSON.stringify(saved))
	var b: Rules = Rules.new(step)
	b.read_state(saved, false)
	assert_eq([b.y, b.turn, b.ice, b.seen], [57.4, -20.0, r.ice, r.seen])
	b.read_state({}, true)
	assert_true(b.open(), "an old save whose base is awake has no ice in the way")


class Jobs extends Node:
	var saved: Dictionary = {"done": []}
	func _state() -> Dictionary:
		return saved
	func _is_due() -> bool:
		return true
	func _is_done(k: int) -> bool:
		return k in (saved["done"] as Array)
	func _base() -> RimeHubSite:
		return null


class World extends Node3D:
	var field: RefCounted = RefCounted.new()
	var patch := Node3D.new()
	var launching: bool = false
	var own := Camera3D.new()  # the one that follows Lumi
	func _init() -> void:
		add_child(patch)
		add_child(own)


## Lumi at the lever with the lamp half way down, the shaft's own camera on the screen. Its clock is the test's.
func _at_the_lever(world: World, jobs: Jobs) -> Job:
	add_child_autofree(world)
	world.add_child(jobs)
	world.own.make_current()
	var job := Job.new()
	job.setup(jobs, world, step)
	world.add_child(job)
	job.set_process(false)
	job.rules = Rules.new(step)
	for part: String in ["_o", "_stand", "_lever", "_wheel"]:
		var n := Node3D.new()
		job.add_child(n)
		job.set(part, n)
	job._build_hole()
	job._set = Job.ShaftSet.new()
	job._o.add_child(job._set)
	job._take()
	job._set.cam = Camera3D.new()
	job._set.add_child(job._set.cam)
	job._set.cam.make_current()
	job.mode = Job.DOWN
	return job


func test_the_map_over_the_shaft_gives_the_screen_back_to_lumi() -> void:
	var world := World.new()
	var job: Job = _at_the_lever(world, Jobs.new())
	var map := GlobeView.new()
	map.world_root = world
	world.add_child(map)
	map.is_open = true
	map._set_handheld(true)
	assert_ne(get_viewport().get_camera_3d(), job._set.cam, "the map has a camera of its own")
	job._process(D)
	assert_eq(job.mode, Job.AWAY, "he lets go under the map")
	map.close_view()
	job._process(D)
	assert_eq(get_viewport().get_camera_3d(), world.own, "the map closes, and there is Lumi again")


func test_a_last_ride_cut_short_still_warms_the_hole() -> void:
	var jobs := Jobs.new()
	var job: Job = _at_the_lever(World.new(), jobs)
	jobs.saved["done"] = [0, 1, 2, 3, 4]
	job._go(Job.END)
	(job.world as World).own.make_current()  # a film or the map took the screen
	job._process(D)
	assert_eq(job.mode, Job.AWAY)
	assert_eq(job._hole.get_shader_parameter("warm"), 1.0, "all five are read: the shaft is warm from now on")
