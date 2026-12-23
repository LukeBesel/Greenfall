extends GutTest
## Files the build asks for ahead of time (BuildBudget.ahead).


func test_the_junk_files_are_there() -> void:
	var files := JunkLooks.files()
	assert_gt(files.size(), 10)
	for path: String in files:
		assert_true(ResourceLoader.exists(path), path)


func test_the_town_and_yard_files_are_there() -> void:
	for id: String in [CityView.APT, CityView.FAC, "modular_fire_escape"]:
		assert_true(ResourceLoader.exists(AssetLib.MODEL_DIR % [id, id]), id)
	for m: String in ["diff", "nor_gl", "arm"]:
		assert_true(ResourceLoader.exists(AssetLib.TEX_DIR % ["dirt", "dirt", m]), m)


## Two steps of a build may want the same model's surfaces: neither may wait for ever.
func test_two_callers_for_one_model_both_get_through() -> void:
	BuildBudget.begin(get_tree())
	OrbitPreload.done()
	var id: String = "modular_fire_escape"
	var path: String = AssetLib.MODEL_DIR % [id, id]
	OrbitPreload._paths.append(path)
	ResourceLoader.load_threaded_request(path)
	var through: Array[int] = [0]
	for i: int in 2:
		_ask(id, through)
	for i: int in 600:
		if through[0] == 2:
			break
		await get_tree().process_frame
	assert_eq(through[0], 2)
	assert_eq(OrbitPreload._waiting.size(), 0)
	ResourceLoader.load_threaded_get(path)
	OrbitPreload._paths.clear()
	OrbitPreload.done()
	BuildBudget.end()


func _ask(id: String, through: Array[int]) -> void:
	await OrbitPreload.snapshot(id)
	through[0] += 1


## The main thread builds only when no file is being read any more (a plain load() could then wait for ever).
func test_files_in_waits_for_every_file() -> void:
	BuildBudget.begin(get_tree())
	OrbitPreload.done()
	OrbitPreload._paths.clear()
	var path: String = AssetLib.MODEL_DIR % ["dead_tree_trunk", "dead_tree_trunk"]
	OrbitPreload._paths.append(path)
	assert_eq(ResourceLoader.load_threaded_request(path), OK)
	ShaderPreheat._hold = true
	await OrbitPreload.files_in()
	assert_ne(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_IN_PROGRESS)
	assert_false(ShaderPreheat._hold, "the shader check may go on")
	ResourceLoader.load_threaded_get(path)
	OrbitPreload._paths.clear()
	BuildBudget.end()


func test_a_missing_shader_folder_is_quiet() -> void:
	if not DirAccess.dir_exists_absolute(ShaderPreheat.PACKED):
		await ShaderPreheat._unpack()
	assert_engine_error_count(0)
