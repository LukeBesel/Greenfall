extends GutTest
## ui/loading_screen.gd, story/film_rehearsal.gd: a load that ended while the window was minimized went
## on to the shader warm-up, the film's run-through and the opening film with nothing drawn: the player
## came back to a film half over, and to every stutter the warm-up is there to prevent.


## A loading screen whose window is minimized for as long as `down` says (tests have no window).
class Minimized extends LoadingScreen:
	var down: bool = true

	func unseen() -> bool:
		return down


var _old: Node


func before_each() -> void:
	_old = get_tree().current_scene


func after_each() -> void:
	get_tree().current_scene = _old


func _loader() -> Minimized:
	var vp := SubViewport.new()
	add_child_autofree(vp)
	var layer := Minimized.new()
	vp.add_child(layer)
	layer.set_process(false)
	layer.active = true
	layer._alpha = 1.0
	return layer


func test_the_warm_up_waits_for_the_window() -> void:
	var scene := Node.new()
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var layer := _loader()
	layer._stage = 6  # the new scene stands
	layer._scene_changed = true
	for i: int in 5:
		layer._process(1.0 / 30.0)
	assert_eq(layer._stage, 6, "minimized: nothing is warmed up yet")
	layer.down = false
	layer._process(1.0 / 30.0)
	assert_eq(layer._stage, 3, "the window is back: the warm-up starts")
	get_tree().current_scene = _old
	scene.free()


func test_the_cover_stays_until_the_player_is_back() -> void:
	var layer := _loader()
	layer._stage = 3  # warmed up, nobody holds the cover
	for i: int in 5:
		layer._process(1.0 / 30.0)
	assert_eq(layer._stage, 3, "minimized: the film does not start")
	assert_true(layer.active)
	layer.down = false
	layer._process(1.0 / 30.0)
	assert_eq(layer._stage, 4, "the window is back: the cover fades")


func test_a_warm_up_cut_short_runs_again() -> void:
	var scene := Node.new()
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var layer := _loader()
	layer.down = false
	layer._stage = 6
	layer._scene_changed = true
	layer._process(1.0 / 30.0)
	var first: ShaderWarmup = layer._warm
	assert_eq(layer._stage, 3)
	assert_false(first.finished(), "the warm-up is under way")
	var town := BuildBudget.begin_play(get_tree(), 1000)  # a far town that builds meanwhile
	layer.down = true
	for i: int in 5:
		layer._process(1.0 / 30.0)
	assert_null(layer._warm, "minimized: the rest would pass without a picture")
	layer.down = false
	layer._process(1.0 / 30.0)
	assert_eq(layer._stage, 3, "the window is back")
	assert_true(layer._warm != null and layer._warm != first, "and all of it runs again")
	assert_eq(BuildBudget.current, town, "the town keeps its budget")
	BuildBudget.end()
	get_tree().current_scene = _old
	scene.free()


func test_the_wait_is_not_loading_time() -> void:
	var layer := _loader()
	layer._stage = 3
	layer._shown_ms = Time.get_ticks_msec()
	layer._build_t0 = layer._shown_ms
	layer._warm_t0 = layer._shown_ms
	layer._process(1.0 / 30.0)
	OS.delay_msec(600)
	layer.down = false
	layer._process(1.0 / 30.0)
	assert_eq(layer._stage, 4)
	for key: String in ["ready_ms", "build_ms", "warmup_ms"]:
		assert_between(int(layer.last_load.get(key, -1)), 0, 400, key)


func test_the_films_run_through_waits_too() -> void:
	var layer := _loader()
	var r := FilmRehearsal.new()
	r._loader = layer
	add_child(r)
	for i: int in 5:
		await get_tree().process_frame
	assert_true(is_instance_valid(r) and r._next == 0, "minimized: no shot is spent")
	layer.down = false
	for i: int in 200:
		if not is_instance_valid(r):
			break
		await get_tree().process_frame
	assert_false(is_instance_valid(r), "it ends by itself")
	assert_true(layer._holders.is_empty(), "and lets go of the cover")


func test_a_run_without_a_window_never_waits() -> void:
	assert_true(Loader.has_method("unseen"), "the loading screen looks at the window")
	if Loader.has_method("unseen"):
		assert_false(bool(Loader.call("unseen")))
