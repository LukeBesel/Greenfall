extends GutTest
## A load ends, or a screen closes, while the player is in another program: the game may not take the
## mouse there. On Windows the pointer jumped into the game's window and could not leave it
## (InputGuard.capture). Headless has no mouse mode and no window, so this tests the rule, and that every
## place that takes the mouse goes through it. Only a click takes it directly: it proves the window is in front.

const GUARD := "res://planet/sphere/input_guard.gd"
const CLICKS: Array[String] = ["res://planet/planets/tidewell/lost_scope.gd", "res://scenes/slice_orbit.gd"]

## Sets the mouse to anything but plainly visible: caught, hidden, or whatever it was before.
var _takes := RegEx.create_from_string("(mouse_mode\\s*=(?!=)|mouse_set_mode\\(|set_mouse_mode\\()(?!\\s*(Input|DisplayServer)\\.MOUSE_MODE_VISIBLE\\s*\\)?\\s*(#|$))")


func test_behind_another_window_the_mouse_is_only_asked_for() -> void:
	var guard: Node = autofree(InputGuard.new())
	assert_true(guard.has_method("mode_for"), "InputGuard decides by the window")
	if not guard.has_method("mode_for"):
		return
	assert_eq(guard.call("mode_for", false), Input.MOUSE_MODE_HIDDEN, "another program has the pointer: not taken")
	assert_eq(guard.call("mode_for", true), Input.MOUSE_MODE_CAPTURED, "in front: the camera's, as always")


func test_the_search_sees_every_way_to_take_the_mouse() -> void:
	for line: String in ["Input.mouse_mode = Input.MOUSE_MODE_CAPTURED", "Input.mouse_mode = _was_mouse", "Input.mouse_mode=Input.MOUSE_MODE_HIDDEN",
			"Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED", "Input.mouse_mode = _snap.get(\"mouse\", Input.MOUSE_MODE_VISIBLE)",
			"DisplayServer.mouse_set_mode(DisplayServer.MOUSE_MODE_CAPTURED)", "Input.set_mouse_mode(was)"]:
		assert_not_null(_takes.search(line), line)
	for line: String in ["Input.mouse_mode = Input.MOUSE_MODE_VISIBLE", "Input.mouse_mode = Input.MOUSE_MODE_VISIBLE\r", "Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # free",
			"_was_mouse = Input.mouse_mode", "if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:", "Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)"]:
		assert_null(_takes.search(line), line)


func test_every_other_place_asks_the_guard() -> void:
	var direct: Array[String] = []
	_scan("res://", direct)
	direct.sort()
	assert_eq(direct, CLICKS, "takes the mouse without asking if the window is in front")


func _scan(dir: String, direct: Array[String]) -> void:
	for d: String in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and d not in ["addons", "tests", "tools"]:
			_scan(dir.path_join(d), direct)
	for f: String in DirAccess.get_files_at(dir):
		var path := dir.path_join(f)
		if not f.ends_with(".gd") or path == GUARD:
			continue
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if not line.strip_edges().begins_with("#") and _takes.search(line):
				direct.append(path)
