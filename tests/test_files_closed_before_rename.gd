extends GutTest
## Windows neither renames nor deletes a file that is still open, and a FileAccess in a local variable stays
## open until its function returns, even after `f = null`. macOS and Linux don't mind, so no other test sees it:
## one such line kept every save from landing on Windows (SaveManager.write_dict, 24 Dec 2026).
## So: who opens a file and later renames or deletes in the same function closes it by name first.

const SKIP: Array[String] = ["res://addons", "res://tests", "res://tools", "res://.godot"]


func test_every_file_is_closed_before_a_rename_or_a_delete() -> void:
	var seen: Array[int] = [0]
	var bad: Array[String] = []
	_walk("res://", seen, bad)
	assert_gt(seen[0], 3, "the places that rename or delete were found")
	assert_eq(bad, [] as Array[String])


func test_the_check_itself_finds_it() -> void:
	var opened := "func a() -> void:\n\tvar f := FileAccess.open(p, FileAccess.READ)\n%s\tDirAccess.rename_absolute(p, q)\n"
	assert_eq(_open_files(opened % "", [0]).size(), 1)
	assert_eq(_open_files(opened % "\tf = null\n", [0]).size(), 1)
	assert_eq(_open_files(opened % "\tf.close()\n", [0]).size(), 0)
	assert_eq(_open_files(opened % "func b() -> void:\n", [0]).size(), 0)


func _walk(dir: String, seen: Array[int], bad: Array[String]) -> void:
	for d: String in DirAccess.get_directories_at(dir):
		if not SKIP.has(dir.path_join(d)):
			_walk(dir.path_join(d), seen, bad)
	for nm: String in DirAccess.get_files_at(dir):
		if nm.ends_with(".gd"):
			for line: String in _open_files(FileAccess.get_file_as_string(dir.path_join(nm)), seen):
				bad.append("%s: %s" % [dir.path_join(nm), line])


## The renames and deletes of a script that a file opened before them, in the same function, is still open at.
func _open_files(source: String, seen: Array[int]) -> Array[String]:
	var out: Array[String] = []
	if not source.contains("_absolute(") or not source.contains("FileAccess.open"):
		return out
	var opens := RegEx.create_from_string("^\\s*(?:var )?(\\w+)\\s*(?::\\s*\\w+\\s*)?:?=\\s*FileAccess\\.open")
	var closes := RegEx.create_from_string("\\b(\\w+)\\.close\\(\\)")
	var held: Dictionary = {}
	for line: String in source.split("\n"):
		if line.begins_with("func ") or line.begins_with("static func "):
			held.clear()
		var o: RegExMatch = opens.search(line)
		if o != null:
			held[o.get_string(1)] = true
		for c: RegExMatch in closes.search_all(line):
			held.erase(c.get_string(1))
		if line.contains("DirAccess.rename_absolute(") or line.contains("DirAccess.remove_absolute("):
			seen[0] += 1
			if not held.is_empty():
				out.append("%s (still open: %s)" % [line.strip_edges(), held.keys()])
	return out
