extends GutTest
## A test file that no longer loads is left out by GUT with one yellow line, and the set still passes:
## tests/test_subtitle_hold.gd was gone for a whole release that way.


func test_every_test_file_loads() -> void:
	var n: int = 0
	for f: String in DirAccess.get_files_at("res://tests"):
		if not f.begins_with("test_") or not f.ends_with(".gd"):
			continue
		var s := load("res://tests/" + f) as GDScript
		assert_true(s != null and s.can_instantiate() and _is_test(s), f + " loads and extends GutTest")
		n += 1
	assert_gt(n, 600, "the folder was read")


static func _is_test(s: GDScript) -> bool:
	var base: Script = s
	while base != null:
		if base == GutTest:
			return true
		base = base.get_base_script()
	return false
