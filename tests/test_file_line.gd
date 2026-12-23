extends GutTest
## FileLine: many files asked for at once load a few at a time (all at once left no worker thread free
## to compile their shaders, and the loading screen stood still for good).

const IDS: Array[String] = ["dead_tree_trunk", "covered_car", "metal_trash_can", "street_lamp_01", "utility_box_01", "Barrel_01", "old_tyre", "concrete_road_barrier"]


func test_a_few_at_a_time_and_every_file_arrives() -> void:
	var asked := PackedStringArray()
	for id: String in IDS:
		var path: String = AssetLib.MODEL_DIR % [id, id]
		if FileLine.ask(path):
			asked.append(path)
	assert_between(FileLine._now.size(), 0 if asked.is_empty() else 1, FileLine.most())
	assert_lt(FileLine.most(), maxi(2, OS.get_processor_count()), "some workers stay free")
	for path: String in asked:
		for i: int in 1200:
			if not FileLine.busy(path):
				break
			assert_true(FileLine._now.size() <= FileLine.most())
			await get_tree().process_frame
		assert_not_null(FileLine.take(path), path)
	assert_true(FileLine._next.is_empty())
	assert_false(get_tree().process_frame.is_connected(FileLine._move), "nothing runs on after the last one")


func test_one_taken_early_or_missing_does_not_wait() -> void:
	assert_false(FileLine.ask("res://no/such/file.glb"))
	FileLine._next = PackedStringArray([AssetLib.MODEL_DIR % ["dandelion_01", "dandelion_01"]])
	assert_not_null(FileLine.take(FileLine._next[0]), "read here and now")
	assert_true(FileLine._next.is_empty())


## Nothing else may ask for a whole list by itself.
func test_the_loading_screens_use_it() -> void:
	for path: String in ["res://planet/orbit_preload.gd", "res://systems/build_budget.gd", "res://ui/title_models.gd"]:
		assert_false(FileAccess.get_file_as_string(path).contains("load_threaded_request("), path)
