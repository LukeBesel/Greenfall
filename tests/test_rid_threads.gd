extends GutTest
## [v12load] Headless (the dummy renderer) no game path makes rendering resources on another thread
## while the main thread makes its own: in Godot 4.7 that renderer's mesh, material and texture
## owners are not thread-safe, and meshes made on two threads at once could share a slot (one dead
## RID: the save round trip failed now and then in the town build, SCRIPT ERROR in AssetLib.lite).
## BuildBudget.threads_ok() says so; tools/rid_race_stress.tscn shows the fault itself.


func after_each() -> void:
	BuildBudget.end()


func test_headless_says_no_threads() -> void:
	assert_eq(DisplayServer.get_name(), "headless")
	assert_false(BuildBudget.threads_ok(), "the dummy renderer's resource owners are not thread-safe")


func test_globe_preload_requests_nothing_on_threads() -> void:
	assert_eq(OrbitPreload.start(), 0, "no model file on a loader thread")
	for id: String in OrbitPreload.model_ids():
		var path: String = AssetLib.MODEL_DIR % [id, id]
		assert_ne(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_IN_PROGRESS, path)
	await OrbitPreload.finish()


func test_fetch_leaves_the_load_to_the_main_thread() -> void:
	BuildBudget.begin(get_tree())
	var path: String = AssetLib.MODEL_DIR % [CityView.APT, CityView.APT]
	var r: Resource = await BuildBudget.fetch(path)
	assert_null(r, "the caller's own load() does it")
	assert_eq(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "never requested")


func test_mesh_task_runs_on_the_main_thread() -> void:
	BuildBudget.begin(get_tree())
	var box: Array = [-1]
	var work := func() -> void:
		box[0] = OS.get_thread_caller_id()
	await BuildBudget.run_mesh_task(work, "test")
	assert_eq(box[0], OS.get_main_thread_id())


## [perf] A list of mesh jobs headless: every item, in order, on the main thread, and a frame
## handed back between items once the slice is used up (it was one frame for the whole list: the
## loading screen froze 4.9 s at "preload meshes").
func test_mesh_items_run_on_the_main_thread_one_slice_at_a_time() -> void:
	var b: BuildBudget = BuildBudget.begin(get_tree())
	var seen: Array = []
	var work := func(it: Variant) -> void:
		seen.append([it, OS.get_thread_caller_id()])
		OS.delay_usec(BuildBudget.SLICE_US + 5000)  # each item uses up a slice
	await BuildBudget.run_mesh_items(["a", "b", "c", "d"], work, "test")
	assert_eq(seen.map(func(e: Array) -> Variant: return e[0]), ["a", "b", "c", "d"], "every item, in order")
	for e: Array in seen:
		assert_eq(e[1], OS.get_main_thread_id())
	assert_gte(b.frames, 3, "a frame between items")


## [perf] Where threads are fine (a player's renderer), the same list runs as one worker task.
## Pure data here: the test must not make rendering resources on a thread headless.
func test_mesh_items_run_on_one_worker_where_threads_are_ok() -> void:
	BuildBudget.begin(get_tree())
	var was: int = BuildBudget._threads_ok
	BuildBudget._threads_ok = 1
	var seen: Array = []
	var work := func(it: Variant) -> void:
		seen.append([it, OS.get_thread_caller_id()])
	await BuildBudget.run_mesh_items([1, 2, 3], work, "test")
	BuildBudget._threads_ok = was
	assert_eq(seen.map(func(e: Array) -> Variant: return e[0]), [1, 2, 3], "every item, in order")
	assert_ne(seen[0][1], OS.get_main_thread_id(), "on a worker")
	assert_eq(seen[0][1], seen[2][1], "one task")


func test_mesh_items_without_a_budget_run_at_once() -> void:
	var seen: Array = []
	var work := func(it: Variant) -> void:
		seen.append(it)
	var f0: int = Engine.get_process_frames()
	await BuildBudget.run_mesh_items(["x", "y"], work, "test")
	assert_eq(seen, ["x", "y"])
	assert_eq(Engine.get_process_frames(), f0, "no frame handed back without a budget")
