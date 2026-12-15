extends RefCounted
## [F221] Where the running game writes a counter, flag or list that an unlock reads.
##
## Reads the project's own .gd files (not tests/, tools/, addons/ or systems/fable/) and sorts each
## key into: "written" (a line that writes state names the key), "pattern" (a write line builds a
## key with this prefix, e.g. "egg_" + id), "mentioned" (the key appears, but on no write line) or
## "absent". Static evidence only: a writer in a scene nobody opens still counts as written.

const SKIP := ["res://tests", "res://tools", "res://addons", "res://systems/fable", "res://.godot", "res://docs", "res://screenshots"]
const WRITE_TOKENS := ["inc_stat(", "add_stat(", ".append(", "set_flag(", "_note(", "remember(", "mark(", "add_part(", "unlock("]

var lines: Array[Dictionary] = []  # {file, n, text, write, strings}
var _quote := RegEx.create_from_string("\"([^\"\\\\]*)\"")
var _assign := RegEx.create_from_string("(stats|flags)\\[[^\\]]+\\]\\s*(\\+|-)?=[^=]")


func scan(root: String = "res://") -> void:
	lines.clear()
	_dir(root)


func _dir(path: String) -> void:
	for skip: String in SKIP:
		if path.trim_suffix("/") == skip:
			return
	var d := DirAccess.open(path)
	if d == null:
		return
	for sub: String in d.get_directories():
		if not sub.begins_with("."):
			_dir(path.path_join(sub))
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			_file(path.path_join(f))


func _file(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	var n := 0
	for raw: String in text.split("\n"):
		n += 1
		var line := raw.strip_edges()
		if line.begins_with("#") or not line.contains("\""):
			continue
		var strings := PackedStringArray()
		for m: RegExMatch in _quote.search_all(line):
			strings.append(m.get_string(1))
		var write := _assign.search(line) != null
		for token: String in WRITE_TOKENS:
			write = write or line.contains(token)
		lines.append({"file": path, "n": n, "text": line, "write": write, "strings": strings})


## A live line that contains `text` (e.g. "RobotBuilder.new("), or "".
func line_with(text: String) -> String:
	for l: Dictionary in lines:
		if (l.text as String).contains(text):
			return "%s:%d" % [(l.file as String).trim_prefix("res://"), l.n]
	return ""


## {state: written|pattern|mentioned|absent, where: ["file:line", ...]} (at most 4 places)
func find(key: String) -> Dictionary:
	var written: Array[String] = []
	var pattern: Array[String] = []
	var mentioned: Array[String] = []
	for l: Dictionary in lines:
		var at := "%s:%d" % [(l.file as String).trim_prefix("res://"), l.n]
		for s: String in l.strings:
			if s == key:
				(written if l.write else mentioned).append(at)
			elif l.write and _is_prefix_of(s, key):
				pattern.append(at)
	if not written.is_empty():
		return {"state": "written", "where": written.slice(0, 4)}
	if not pattern.is_empty():
		return {"state": "pattern", "where": pattern.slice(0, 4)}
	if not mentioned.is_empty():
		return {"state": "mentioned", "where": mentioned.slice(0, 4)}
	return {"state": "absent", "where": []}


static func _is_prefix_of(s: String, key: String) -> bool:
	var cut := s.find("%")
	var head := s.substr(0, cut) if cut >= 0 else s
	if head.length() < 3 or head == key:
		return false
	return (cut >= 0 or head.ends_with("_")) and key.begins_with(head)
