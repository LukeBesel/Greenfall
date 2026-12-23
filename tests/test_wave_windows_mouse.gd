extends GutTest
## A load ends, or a screen closes, while the player is in another program: the game may not take the
## mouse there. On Windows the pointer jumped into the game's window and could not leave it
## (InputGuard.capture). Headless has no mouse mode and no window, so this tests the rule, and that every
## place that takes the mouse goes through it. Only a click takes it directly: it proves the window is in front.


func test_behind_another_window_the_mouse_is_only_asked_for() -> void:
	var guard: Node = autofree(InputGuard.new())
	assert_true(guard.has_method("mode_for"), "InputGuard decides by the window")
	if not guard.has_method("mode_for"):
		return
	assert_eq(guard.call("mode_for", false), Input.MOUSE_MODE_HIDDEN, "another program has the pointer: not taken")
	assert_eq(guard.call("mode_for", true), Input.MOUSE_MODE_CAPTURED, "in front: the camera's, as always")


func test_every_other_place_asks_the_guard() -> void:
	var direct: Array[String] = []
	_scan("res://", direct)
	assert_eq(direct, ["res://scenes/slice_orbit.gd"] as Array[String], "takes the mouse without asking if the window is in front")


func _scan(dir: String, direct: Array[String]) -> void:
	for d: String in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and d not in ["addons", "tests", "tools"]:
			_scan(dir.path_join(d), direct)
	for f: String in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd"):
			continue
		var path := dir.path_join(f)
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if line.contains("mouse_mode = ") and line.contains("MOUSE_MODE_CAPTURED"):
				direct.append(path)
