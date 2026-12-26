extends GutTest
## [planet-hooks] A planet's own outskirts and finish moment (core/planet_hooks.gd).

const HOOKS: String = """extends RefCounted
class Show extends Node:
	signal finished
	var holding := false
	func waits() -> bool:
		return holding
static var last: Show
static var ctx: Dictionary = {}
static func finish(world: Node, c: Dictionary) -> Node:
	ctx = c
	last = Show.new()
	world.add_child(last)
	return last
"""

var _profile: Dictionary
var _persist: bool
var _hooks: GDScript


class QuietWorld extends Node3D:
	var launching := false
	var patch: Node3D
	var orbit: SliceOrbit
	var interactables: Node


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_persist = CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags.clear()
	Homeward.make_planet_world(4)
	CradleMode.profile["current"] = 1
	_hooks = GDScript.new()
	_hooks.source_code = HOOKS
	_hooks.reload()
	PlanetHooks.scripts = {"anvil": _hooks}


func after_each() -> void:
	PlanetHooks.scripts = {}
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	GameState.flags.clear()


func _director() -> HomewardDirector:
	var world: QuietWorld = add_child_autofree(QuietWorld.new())
	var d := HomewardDirector.new()
	d.world = world
	d.set_process(false)
	world.add_child(d)
	d._queue.clear()
	return d


## The survey reads 100%; the halfway note goes first, the finish on the next quiet frame.
func _reach_100(d: HomewardDirector) -> void:
	d.record_survey(1.0)
	while not d._busy and not d._queue.is_empty():
		d._pump()


func test_the_finish_moment_plays_before_the_letter_and_only_once() -> void:
	var d := _director()
	_reach_100(d)
	var show: Node = _hooks.get("last")
	assert_not_null(show, "the planet's own moment started")
	if show == null:
		return
	var ctx: Dictionary = _hooks.get("ctx")
	assert_eq([ctx["planet"], ctx["index"]], ["anvil", 4])
	assert_false(Homeward.beat_done("anvil_restored"), "the letter waits for the moment")
	assert_true(Homeward.beat_done("anvil_restored_due"), "a quit now plays it again")
	show.emit_signal("finished")
	assert_true(Homeward.beat_done("anvil_restored"))
	assert_false(Homeward.beat_done("anvil_restored_due"))
	assert_false(d._busy)
	d._finish_over(4)
	assert_eq((Homeward.state()["beats"] as Array).count("anvil_restored"), 1, "the time limit adds nothing afterwards")


func test_the_fifth_planet_cleaned_still_gets_its_moment() -> void:
	for id: String in ["verdance", "ochre", "tidewell", "rime"]:
		(Homeward.state()["pct"] as Dictionary)[id] = 1.0
	assert_false(Homeward.ends_here(), "no closed planet follows the last one")
	var d := _director()
	_reach_100(d)
	assert_true(Homeward.all_restored())
	var show: Node = _hooks.get("last")
	assert_not_null(show)
	if show:
		assert_false(Homeward.beat_done("anvil_restored"))
		show.emit_signal("finished")
	assert_true(Homeward.beat_done("anvil_restored"))


func test_a_moment_that_never_ends_does_not_hold_the_game() -> void:
	var d := _director()
	_reach_100(d)
	assert_true(d._busy)
	d._finish_over(4)  # what the FINISH_MAX_S timer calls
	assert_true(Homeward.beat_done("anvil_restored"))
	assert_false(d._busy)


func test_the_time_limit_stands_still_while_the_game_is_paused() -> void:
	var d := _director()
	d.finish_max_s = 0.1
	_reach_100(d)
	assert_true(d._busy)
	get_tree().paused = true
	await get_tree().create_timer(0.3).timeout
	assert_true(d._busy, "the moment goes on after the pause menu")
	assert_false(Homeward.beat_done("anvil_restored"))
	get_tree().paused = false
	await get_tree().create_timer(0.3).timeout
	assert_false(d._busy)
	assert_true(Homeward.beat_done("anvil_restored"))


## Rime's film waits up to 18 s until WREN has said her lines, then runs 48 s: the limit came in its last shot,
## and the look back and the letter came up over it.
func test_the_time_limit_does_not_break_into_a_film_that_still_plays() -> void:
	var d := _director()
	d.finish_max_s = 0.1
	_reach_100(d)
	var show: Node = _hooks.get("last")
	show.add_to_group(StoryScene.FILMS)  # as a Cine is while it has the screen
	await get_tree().create_timer(0.4).timeout
	assert_true(d._busy, "the film plays on")
	assert_false(Homeward.beat_done("anvil_restored"), "the letter waits for its end")
	show.emit_signal("finished")
	assert_true(Homeward.beat_done("anvil_restored"))
	assert_false(d._busy)


## Rime's film waits as long as the map is open: the look back must not come first, and the film after it.
func test_the_time_limit_leaves_a_waiting_film_its_turn() -> void:
	var d := _director()
	d.finish_max_s = 0.1
	_reach_100(d)
	var show: Node = _hooks.get("last")
	show.set("holding", true)
	await get_tree().create_timer(0.4).timeout
	assert_true(d._busy, "it still waits for its turn")
	assert_false(Homeward.beat_done("anvil_restored"))
	show.emit_signal("finished")
	assert_true(Homeward.beat_done("anvil_restored"))
	assert_false(d._busy)


func test_a_planet_without_hooks_finishes_as_before() -> void:
	PlanetHooks.scripts = {"anvil": null}
	var d := _director()
	_reach_100(d)
	assert_true(Homeward.beat_done("anvil_restored"))
	assert_false(d._busy)


func test_the_hooks_that_exist_have_the_right_shape() -> void:
	PlanetHooks.scripts = {}
	assert_true(PlanetHooks.has("verdance", "finish"), "Verdance has its film at 100%")
	assert_false(PlanetHooks.has("verdance", "outskirts"), "and keeps the land it has")
	for id: String in PlanetCfg.ids(true):
		var s: GDScript = PlanetHooks.script_of(id)
		if s == null:
			continue
		for m: Dictionary in s.get_script_method_list():
			if m["name"] in ["outskirts", "finish", "hub"]:
				assert_eq((m["args"] as Array).size(), 2, "%s %s takes (node, ctx)" % [id, m["name"]])
				assert_true(int(m["flags"]) & METHOD_FLAG_STATIC != 0, "%s %s is static" % [id, m["name"]])


func test_an_outskirts_keep_out_blocks_only_what_is_added() -> void:
	var terrain := SphereTerrain.new(SphereGrid.for_freq(16, GlobeSpec.HEX_M), 7)
	var dir := Vector3(0.3, 0.8, 0.2).normalized()
	var at := Transform3D(SphereGrid.frame(dir), dir * terrain.R)
	var k := YardKeepOut.for_ground({"transform": at}, terrain)
	assert_false(k.blocks(dir), "nothing is blocked at first, the pad included")
	k.add_world("house", [[at, Rect2(-4, -4, 8, 8)]])
	assert_true(k.blocks(dir))
	assert_false(k.blocks((dir * terrain.R + at.basis.x * 12.0).normalized()))
