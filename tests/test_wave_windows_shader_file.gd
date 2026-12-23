extends GutTest
## A laptop with two graphics chips (or a game that ran with both renderers) has a shader file for each.
## The game looked at the first one in the folder: the other counted as written when it was not, and the
## next start on that chip compiled everything again.

const DIR := "user://vulkan"
const FIRST := DIR + "/pipelines.forward_plus.aaa_test_chip(tm)_1.cache"
const SECOND := DIR + "/pipelines.forward_plus.aaa_test_chip(tm)_2.cache"

var _made_dir := false


func before_each() -> void:
	_made_dir = not DirAccess.dir_exists_absolute(DIR)
	DirAccess.make_dir_recursive_absolute(DIR)
	FileAccess.open(FIRST, FileAccess.WRITE).store_8(1)


func after_each() -> void:
	for f: String in [FIRST, SECOND]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	if _made_dir:
		DirAccess.remove_absolute(DIR)


func test_each_chip_and_renderer_has_its_own_file() -> void:
	var script := load("res://systems/pipeline_file.gd") as GDScript
	var args: int = 0
	for m: Dictionary in script.get_script_method_list():
		if m["name"] == "file":
			args = (m["args"] as Array).size()
	assert_eq(args, 2, "asked for a renderer and a chip")
	if args != 2:
		return
	assert_eq(script.call("file", "forward_plus", "AAA Test Chip(TM) 1"), FIRST)
	assert_eq(script.call("file", "forward_plus", "AAA Test Chip(TM) 2"), "", "the first chip's file is not the second's")
	assert_eq(script.call("file", "mobile", "AAA Test Chip(TM) 1"), "", "nor the other renderer's")
	FileAccess.open(SECOND, FileAccess.WRITE).store_8(1)
	assert_eq(script.call("file", "forward_plus", "AAA Test Chip(TM) 2"), SECOND)
