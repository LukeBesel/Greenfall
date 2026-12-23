extends GutTest
## A script that the game names by its class is compiled at every start, with all it names in turn.
## The developer tools (tools/) are a tenth of the code: the game reads one only when a flag asks for
## it, through DevHooks.tool("name").

const SKIP: PackedStringArray = ["tools", "tests", "addons"]


func _scripts(dir: String, out: PackedStringArray) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and not (dir == "res://" and SKIP.has(d)):
			_scripts(dir.path_join(d), out)


func test_the_game_never_names_a_developer_tool() -> void:
	var names: PackedStringArray = []
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if str(c["path"]).begins_with("res://tools/"):
			names.append(str(c["class"]))
	assert_gt(names.size(), 20, "the tools have class names")
	var strings := RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"")
	var tool_name := RegEx.create_from_string("\\b(%s)\\b" % "|".join(names))
	var preloaded := RegEx.create_from_string("(preload\\(|^extends )\"res://tools/")
	var files: PackedStringArray = []
	_scripts("res://", files)
	assert_gt(files.size(), 400)
	var bad: PackedStringArray = []
	for path: String in files:
		var n: int = 0
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			n += 1
			var code: String = strings.sub(line, "", true).get_slice("#", 0)
			if tool_name.search(code) or preloaded.search(line):
				bad.append("%s:%d %s" % [path, n, line.strip_edges()])
	assert_eq(bad, PackedStringArray(), "use DevHooks.tool(\"name\") instead")


func test_a_tool_is_read_when_it_is_asked_for() -> void:
	assert_eq(DevHooks.tool("clock_check").resource_path, "res://tools/clock_check.gd")
