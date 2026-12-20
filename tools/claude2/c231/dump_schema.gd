extends GutTest
## C231: prints the key-path schema (path: type) of a production save file, depth-limited, and
## how JSON projects non-finite floats and non-JSON Variant types in this engine.
## Run: C231_FILE=/abs/slot_0.save C231_DEPTH=2 godot --headless --path . -s addons/gut/gut_cmdln.gd \
##   -gtest=res://tools/claude2/c231/dump_schema.gd -gexit
## (a GUT script so the autoloads are there; it asserts nothing about the game)

const TYPES := {TYPE_NIL: "null", TYPE_BOOL: "bool", TYPE_INT: "int", TYPE_FLOAT: "num", TYPE_STRING: "str", TYPE_DICTIONARY: "dict", TYPE_ARRAY: "arr"}


func test_dump() -> void:
	for probe: Variant in [NAN, INF, -INF, Vector3(1, 2, 3), PackedByteArray([1, 2]), {1: "int key"}, 3, 3.0, 9007199254740993, &"name", Color.RED]:
		var text := JSON.stringify({"v": probe})
		var back: Variant = JSON.parse_string(text)
		print("[c231-json] %s -> %s -> %s" % [str(probe), text, "UNPARSEABLE" if back == null else "%s (type %d)" % [str(back), typeof(back["v"]) if back.has("v") else -1]])
	var file := OS.get_environment("C231_FILE")
	if file == "":
		pass_test("no file")
		return
	var depth := maxi(int(OS.get_environment("C231_DEPTH")), 1)
	var d: Dictionary = SaveManager.read_dict(file)
	print("[c231-schema] file keys=%d bytes=%d well_formed=%s" % [d.size(), FileAccess.get_file_as_bytes(file).size(), str(SaveManager.well_formed(d))])
	var lines: Array[String] = []
	_walk(d, "", depth, lines)
	lines.sort()
	for l: String in lines:
		print("[c231-schema] ", l)
	assert_false(d.is_empty())


func _walk(v: Variant, path: String, depth: int, out: Array[String]) -> void:
	if v is Dictionary:
		out.append("%s: dict(%d)" % [path, (v as Dictionary).size()])
		if depth > 0:
			for k: Variant in v:
				_walk(v[k], "%s/%s" % [path, str(k)], depth - 1, out)
	elif v is Array:
		var kinds := {}
		for e: Variant in v:
			kinds[TYPES.get(typeof(e), "?")] = true
		out.append("%s: arr(%d) of %s" % [path, (v as Array).size(), ",".join(kinds.keys())])
	else:
		out.append("%s: %s" % [path, TYPES.get(typeof(v), "type%d" % typeof(v))])
