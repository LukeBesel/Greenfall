extends GutTest
## A game left right after the last piece of work, at two of Rime's base jobs (planet/planets/rime/jobs/pulse.gd,
## roadmen.gd). That piece is in the save at once, but the joint or the marker counts only when it has stopped
## moving, up to 0.75 s later. Loaded again, the job must be able to go on. Each "..._and_quit" has a control
## test that does the same last step without the quit. The set-up is that of tests/test_rime_job_sledges.gd.

const PULSE := "res://planet/planets/rime/jobs/pulse.gd"
const ROADMEN := "res://planet/planets/rime/jobs/roadmen.gd"


class Bare extends Node3D:
	var patch: Node3D
	var interactables: Interactables
	var field: Variant = null


class Jobs extends Node:
	var terrain: SphereTerrain
	var site: RimeHubSite
	var saved: Dictionary = {}
	var step: Dictionary

	func _state() -> Dictionary: return saved
	func _is_due() -> bool: return true
	func _is_done(k: int) -> bool: return (saved.get("done", []) as Array).any(func(v: Variant) -> bool: return int(v) == k)
	func _counted(text: String) -> String: return text % [(saved.get("done", []) as Array).size(), int(step["count"])]
	func _base() -> RimeHubSite: return site
	func _pad() -> Vector3: return site.to_global(site.anchors()["rocket_pad"][0])
	func _foot() -> Vector3: return site.to_global(site.landmark_info()["pos"])
	func count_done(k: int) -> void:
		if not _is_done(k):
			saved["done"] = (saved.get("done", []) as Array) + [k]


var _w: Bare
var _j: Jobs
var _script: String


## The job of `site_no` at its own base on the planet's bare ground, with this much of it in the save.
func _start(script_: String, site_no: int, saved: Dictionary) -> Node3D:
	_script = script_
	_w = Bare.new()
	add_child_autofree(_w)
	_w.interactables = Interactables.new()
	_w.add_child(_w.interactables)
	_w.patch = Node3D.new()
	_w.add_child(_w.patch)
	_j = Jobs.new()
	_w.add_child(_j)
	_j.terrain = SphereTerrain.new(SphereGrid.for_freq(205), 4471)
	_j.saved = saved
	for s: Dictionary in HubPlan.chain("rime", site_no):
		if s["do"] == "job":
			_j.step = s
	var entry: Dictionary = HubPlan.entry("rime", site_no)
	var holder := Node3D.new()
	_w.add_child(holder)
	var at: Vector3 = _j.terrain.ground(Vector3.UP)
	holder.global_transform = Transform3D(SphereGrid.frame(Vector3.UP), at)
	_j.site = RimeHubSite.place(str(entry["prefab"]), holder, 0, 0.0, {"hub": entry})
	return await _again()


func _again() -> Node3D:
	var game: Node3D = (load(_script) as GDScript).new()
	_w.add_child(game)
	game.set_process(false)
	game.call("setup", _j, _w, _j.step)
	if not _j.saved.has("spots"):
		_j.saved["spots"] = await game.call("plan")
	await game.call("lay_out")
	game.set_process(false)
	game.set_physics_process(false)
	return game


## Saved, closed and continued: what is not in the save is gone.
func _quit_and_continue(game: Node3D) -> Node3D:
	_j.saved = JSON.parse_string(JSON.stringify(_j.saved))
	game.free()
	return await _again()


## E with Lumi at this place. Says whether there was anything to press.
func _e(at: Vector3) -> bool:
	_w.patch.global_position = at
	return _w.interactables.try_use(at)


# --- The heat pipe ---------------------------------------------------------------------------------------

func _mended() -> int:
	return int(_j.saved.get("mended", 0))


func _at_jack(game: Node3D, k: int) -> Vector3:
	return ((game.get("_jack") as Array)[k] as Node3D).global_position


func _at_bolt(game: Node3D, k: int) -> Vector3:
	var a: float = TAU * k / 6.0
	return (game.get("_joint") as Node3D).to_global(Vector3(cos(a), 0, sin(a)) * 1.1)


func _one_notch_left() -> Dictionary:
	return {"done": [0, 1, 2, 3], "mended": 4, "reached": 5, "jacks": [4, 3]}


func _one_bolt_left() -> Dictionary:
	return {"done": [0], "mended": 1, "reached": 2, "bolts": [0, 3, 1, 4, 2]}


func test_control_the_last_notch_mends_the_pipe() -> void:
	var game: Node3D = await _start(PULSE, 15, _one_notch_left())
	assert_true(_e(_at_jack(game, 1)), "the second jack can be wound")
	await wait_seconds(1.2)
	assert_eq(_mended(), 5, "the last joint is mended")


func test_the_last_notch_and_quit() -> void:
	var game: Node3D = await _start(PULSE, 15, _one_notch_left())
	assert_true(_e(_at_jack(game, 1)), "the second jack can be wound")
	game = await _quit_and_continue(game)
	var pressed: int = 0
	for turn: int in 3:
		for k: int in 2:
			if _mended() < 5 and _e(_at_jack(game, k)):
				pressed += 1
				await wait_seconds(0.8)
	gut.p("jacks %s, mended %d, reached %s, E worked %d times" % [_j.saved["jacks"], _mended(), _j.saved["reached"], pressed])
	assert_eq(_mended(), 5, "after Continue the last joint is mended or can still be mended")


func test_control_the_last_bolt_mends_the_joint() -> void:
	var game: Node3D = await _start(PULSE, 15, _one_bolt_left())
	assert_true(_e(_at_bolt(game, 5)), "the sixth bolt can be tightened")
	await wait_seconds(1.2)
	assert_eq(_mended(), 2, "the second joint is mended")


func test_the_last_bolt_and_quit() -> void:
	var game: Node3D = await _start(PULSE, 15, _one_bolt_left())
	assert_true(_e(_at_bolt(game, 5)), "the sixth bolt can be tightened")
	game = await _quit_and_continue(game)
	var pressed: int = 0
	for k: int in 6:
		if _mended() < 2 and _e(_at_bolt(game, k)):
			pressed += 1
			await wait_seconds(0.8)
	gut.p("bolts %s, mended %d, reached %s, E worked %d times" % [_j.saved["bolts"], _mended(), _j.saved["reached"], pressed])
	assert_eq(_mended(), 2, "after Continue the second joint is mended or can still be mended")


# --- The snow markers ------------------------------------------------------------------------------------

func _only_the_lamp_left() -> Dictionary:
	return {"done": [], "st": {"0": {"up": [0.6, 0.46, 0.33], "on": 1, "b": []}}}


func _first_stand(game: Node3D) -> RefCounted:
	return (game.get("_stands") as Array)[0] as RefCounted


func _at_find(game: Node3D, f: int) -> Vector3:
	return ((_first_stand(game).get("finds") as Array)[f] as Node3D).global_position


func _at_ring(game: Node3D) -> Vector3:
	return (_first_stand(game).get("root") as Node3D).to_global(Vector3(1.2, 0, 0))


func test_control_the_lamp_finishes_the_marker() -> void:
	var game: Node3D = await _start(ROADMEN, 11, _only_the_lamp_left())
	assert_true(_e(_at_find(game, 1)), "the lamp can be taken")
	assert_true(_e(_at_ring(game)), "and put on")
	await wait_seconds(1.3)
	assert_true(_j._is_done(0), "the first marker counts")


func test_the_lamp_and_quit() -> void:
	var game: Node3D = await _start(ROADMEN, 11, _only_the_lamp_left())
	assert_true(_e(_at_find(game, 1)), "the lamp can be taken")
	assert_true(_e(_at_ring(game)), "and put on")
	game = await _quit_and_continue(game)
	var pressed: int = 0
	if not _j._is_done(0):
		var heap: Vector2 = (load("res://planet/planets/rime/jobs/roadmen_props.gd") as GDScript).get_script_constant_map()["HEAP"]
		var root: Node3D = _first_stand(game).get("root")
		for turn: int in 2:
			for at: Vector3 in [_at_find(game, 0), _at_find(game, 1), _at_ring(game), root.to_global(Vector3(heap.x, 0, heap.y))]:
				if not _j._is_done(0) and _e(at):
					pressed += 1
					await wait_seconds(1.0)
	gut.p("stand %s, done %s, E worked %d times" % [_j.saved["st"]["0"], _j.saved["done"], pressed])
	assert_true(_j._is_done(0), "after Continue the first marker counts or can still be finished")
