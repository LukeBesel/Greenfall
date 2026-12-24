extends GutTest
## A script's static variables are filled while the script itself is still being loaded. One that calls load() there
## can wait for a script that waits for it. On the start's loader thread that ended, about once in eight starts on a
## Windows laptop, with the first picture standing still for good (story/treasure_props.gd, 24 December 2026).
## Load on first use instead, as TreasureProps.things() does, or preload.

const LEFT_OUT: Array[String] = ["addons", "tests", "tools", "docs", "builds"]


func _scripts(dir: String, out: PackedStringArray) -> void:
	for d: String in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and not (dir == "res://" and d in LEFT_OUT):
			_scripts(dir.path_join(d), out)
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))


func test_no_script_loads_another_while_it_is_loading_itself() -> void:
	var all := PackedStringArray()
	_scripts("res://", all)
	assert_gt(all.size(), 500, "set-up: the game's scripts are found")
	var loads := RegEx.create_from_string(r"(?m)^(?:@\w+ )*static var [^#\n]*(?<![\w.])(?:ResourceLoader\.)?load\(")
	var bad: Array[String] = []
	for path: String in all:
		var hit: RegExMatch = loads.search(FileAccess.get_file_as_string(path))
		if hit:
			bad.append("%s: %s" % [path, hit.get_string()])
	assert_eq(bad, [] as Array[String], "these load a file in a static variable's first value")


func test_every_treasure_file_is_there_when_asked_for() -> void:
	var things: Array = TreasureProps.things()
	assert_eq(things.size(), 7)
	for t: Variant in things:
		assert_true(t is GDScript, "a script")
	assert_true(is_same(things, TreasureProps.things()), "loaded once")
	assert_gt(TreasureProps.height("oil_can"), 0.0, "a model from story/things")
