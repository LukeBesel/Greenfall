extends GutTest
## [guide] docs/NEW_PLANET.md, the guide for whoever builds a planet, cannot go stale quietly: every
## file, class, function, key, switch and test between its backticks exists, its smallest planet is a
## planet the game accepts, and every list of planets in the game is named in it. The last section of
## the guide says how to write there so that this test understands it.

const GUIDE: String = "res://docs/NEW_PLANET.md"
const HOOKS: String = "res://planet/planets/%s/hooks.gd"
## Switches of the engine, not of the game.
const ENGINE: Array[String] = ["headless", "path", "import"]

static var _code: Dictionary = {}     # path without res:// -> text, every script but the addons' and the tests
static var _data: String = ""         # the shared data files and the planets' folders
static var _classes: Dictionary = {}  # class or autoload -> its script
static var _json: Dictionary = {}
static var _made: Dictionary = {}

var _guide: String


func before_all() -> void:
	_guide = _text(GUIDE)
	if not _code.is_empty():
		return
	_collect("")
	for c: Dictionary in ProjectSettings.get_global_class_list():
		_classes[str(c["class"])] = str(c["path"]).trim_prefix("res://")
	for p: Dictionary in ProjectSettings.get_property_list():
		var key: String = str(p["name"])
		if key.begins_with("autoload/"):
			_classes[key.get_slice("/", 1)] = str(ProjectSettings.get_setting(key)).trim_prefix("*").trim_prefix("res://")
	for p: String in _shared_data():
		_data += _text("res://" + p)
	for p: String in _folder_data():
		_data += _text("res://" + p)


func after_all() -> void:
	_code = {}
	_data = ""
	_json = {}
	_made = {}


func test_every_name_in_the_guide_exists() -> void:
	assert_gt(_guide.length(), 5000, "the guide is there")
	var bad: Array[String] = _faults(_guide)
	assert_eq(bad, [] as Array[String], "docs/NEW_PLANET.md names what is not there. Renamed or removed? Put the new name into that line of the guide, or take the line out (its last section says how to write there):\n%s" % "\n".join(bad))


## The check itself: each of these is wrong and has to be found, and the lines like them are right.
func test_a_wrong_name_is_found() -> void:
	for wrong: String in ["`core/no_such_file.gd`", "`data/planets/<id>/nothing.json`", "`nothing.json`", "`PlanetCfg.no_such_function()`",
			"`NoSuchClass.entry()`", "`core/planet_cfg.gd` has `no_such_function()`", "`story/world_parcels.gd` has `NO_SUCH_LIST`",
			"`planet.json` has `globe.no_such_key`", "`globe.frequency` without its file", "`--no-such-switch-at-all`",
			"`test_no_such_test`", "`docs/WEATHER.md` \"No such heading\"", "`{\"hub\": 3`", "`\"no_such_value_at_all\"`", "```\ntools/no_such_tool.sh mini\n```", "```json\n{\"a\": \n```"]:
		assert_eq(_faults(wrong).size(), 1, "found: %s" % wrong)
	for right: String in ["`core/planet_cfg.gd`", "`data/planets/<id>/planet.json`", "`route.json`", "`PlanetCfg.problems()`", "`core/planet_cfg.gd` has `problems()`",
			"`story/world_parcels.gd` has `IDS`", "`planet.json` has `globe.frequency`", "`planets.<id>` in\n`data/sound.json`", "`--orbit-planet`",
			"`test_planet_data`", "`docs/WEATHER.md` \"The file\"", "`{\"hub\": 3}`", "`\"prefab\"`", "```\ntools/planet_smoke.sh mini   # words\n```"]:
		assert_eq(_faults(right), [] as Array[String], "nothing wrong with: %s" % right)


## A script or data file that holds a list of planets leaves a new planet out without a word, so the
## guide has to name it.
func test_every_list_of_planets_is_in_the_guide() -> void:
	var missing: Array[String] = []
	var own := RegEx.create_from_string("^planet/planets/[^/]+/")
	for p: String in _code:
		if p.begins_with("tools/") or not p.ends_with(".gd") or own.search(p) != null:
			continue
		if _in_code(_code[p], "\"anvil\"") and _in_code(_code[p], "\"ochre\"") and not _guide.contains(p):
			missing.append(p)
	for p: String in _shared_data():
		if _text("res://" + p).contains("\"anvil\"") and not _guide.contains(p):
			missing.append(p)
	assert_eq(missing, [] as Array[String], "these name the planets one by one, so a new planet is left out there. Add a line for each to the tables in section 3 of docs/NEW_PLANET.md, no more:\n%s" % _lines(missing, "| `%s` | what a new planet needs there |"))
	var kinds: Array[String] = []
	for p: String in _folder_data():
		if not _guide.contains("`%s`" % p.get_file()) and not kinds.has(p.get_file()):
			kinds.append(p.get_file())
	assert_eq(kinds, [] as Array[String], "new kinds of files in the planets' folders. Add a line for each to the table in section 2, step 1 of docs/NEW_PLANET.md, no more:\n%s" % _lines(kinds, "| `%s` | what it holds | 8 |"))


## The lines somebody can copy into the guide.
static func _lines(names: Array[String], line: String) -> String:
	var out := PackedStringArray()
	for n: String in names:
		out.append(line % n)
	return "\n".join(out)


func test_the_smallest_planet_is_one() -> void:
	var small: Variant = JSON.parse_string(_guide.get_slice("```json", 1).get_slice("```", 0))
	assert_true(small is Dictionary and (small as Dictionary).size() == 1, "the first example is a block for data/planets.json")
	if not (small is Dictionary):
		return
	var id: String = str((small as Dictionary).keys()[0])
	assert_false(PlanetCfg.has(id), "%s is not a planet of the game" % id)
	var was: String = PlanetCfg.current
	var plan: String = HubPlan.active_planet
	PlanetEnvs.all()[id] = small[id]
	HubPlan.reload()
	SoundCfg._cfg = {}
	var bad: Array[String] = PlanetCfg.problems(id)
	var size: Dictionary = GlobeSpec.of(id)
	PlanetEnvs.all().erase(id)
	PlanetCfg.current = was
	HubPlan.active_planet = plan
	HubPlan.reload()
	SoundCfg._cfg = {}
	assert_eq(bad, [] as Array[String], "the first example in docs/NEW_PLANET.md can be built (if a planet needs something new, add it there too)")
	assert_eq(int(size["hub_count"]), (small[id]["hubs"] as Array).size(), "a base for every place")


## Other files send the reader to a heading of the guide.
func test_headings_others_point_to_are_there() -> void:
	var points := RegEx.create_from_string("NEW_PLANET\\.md,? \"([^\"]+)\"")
	var n: int = 0
	for p: String in _code:
		if not (_code[p] as String).contains("NEW_PLANET.md"):
			continue
		for m: RegExMatch in points.search_all(_code[p]):
			n += 1
			assert_true(_has_heading(_guide, m.get_string(1)), "%s points to \"%s\"" % [p, m.get_string(1)])
	assert_gt(n, 0, "somebody points to it")


# --- The check -----------------------------------------------------------------------------------

## What a text in the guide's way of writing names and the project does not have.
func _faults(text: String) -> Array[String]:
	var bad: Array[String] = []
	var spans := RegEx.create_from_string("`([^`]+)`")
	var pages := RegEx.create_from_string("`([\\w/.-]+\\.md)` \"([^\"]+)\"")
	var parts: Dictionary = _parts(text)
	for block: String in parts["blocks"]:
		var names: Array[String] = []
		for m: RegExMatch in spans.search_all(block):
			names.append(m.get_string(1))
		var scripts: Array[String] = []
		var files: Array[String] = []
		_gather(names, scripts, files)
		for m: RegExMatch in pages.search_all(block):
			if FileAccess.file_exists("res://" + m.get_string(1)) and not _has_heading(_text("res://" + m.get_string(1)), m.get_string(2)):
				bad.append("no heading \"%s\" in %s" % [m.get_string(2), m.get_string(1)])
		for word: String in names:
			var why: String = _fault(word, scripts, files)
			if why != "":
				bad.append("%s   (in: %s...)" % [why, block.left(70)])
	for line: String in parts["commands"]:
		for piece: String in line.get_slice(" #", 0).split(" ", false):
			var why: String = _piece_fault(piece)
			if why != "":
				bad.append("%s   (in: %s)" % [why, line])
	for example: String in parts["examples"]:
		if not _is_json(example):
			bad.append("an example that is no JSON: %s..." % example.left(70))
	return bad


## The text in paragraphs, list points, table rows and headings (one line each), and what stands
## between ``` lines: commands, and examples of JSON.
func _parts(text: String) -> Dictionary:
	var blocks: Array[String] = []
	var commands: Array[String] = []
	var examples: Array[String] = []
	var starts := RegEx.create_from_string("^\\s*(\\||- |\\d+\\. |#)")
	var fence: String = ""
	var held: String = ""
	var open: bool = false  # the next line goes on with the last block
	for line: String in text.split("\n"):
		if line.begins_with("```"):
			if fence == "":
				fence = line
				held = ""
			else:
				if fence == "```json":
					examples.append(held)
				else:
					for command: String in held.split("\n", false):
						commands.append(command)
				fence = ""
			open = false
		elif fence != "":
			held += line + "\n"
		elif line.strip_edges() == "":
			open = false
		elif open and starts.search(line) == null:
			blocks[-1] += " " + line.strip_edges()
		else:
			blocks.append(line.strip_edges())
			open = true
	return {"blocks": blocks, "commands": commands, "examples": examples}


## The scripts and data files a paragraph names: its functions and keys are looked for there.
func _gather(names: Array[String], scripts: Array[String], files: Array[String]) -> void:
	for word: String in names:
		if word.contains(" "):
			continue
		if word.ends_with(".json"):
			files.append_array(_in_folders(word) if not word.contains("/") else _there(word))
		elif word.contains("/"):
			for p: String in _there(word):
				if _code.has(p):
					scripts.append(p)
		elif _classes.has(word.get_slice(".", 0)):
			scripts.append(_classes[word.get_slice(".", 0)])


## Why a name between backticks is wrong, "" when it is there.
func _fault(word: String, scripts: Array[String], files: Array[String]) -> String:
	if word == "<id>" or (word.begins_with(".") and not word.contains("/")):
		return ""
	if word[0] in ["{", "["]:
		return "" if _is_json(word) else "no JSON: %s" % word
	if word.begins_with("\""):
		for m: RegExMatch in _re("\"([^\"]+)\"").search_all(word):
			if not _data.contains(m.get_string()) and not _said([m.get_string()]):
				return "nothing holds the value %s" % m.get_string()
		return ""
	if word.contains(" "):
		for piece: String in word.split(" ", false):
			if _piece_fault(piece) != "":
				return _piece_fault(piece)
		return ""
	if word.begins_with("--"):
		return _piece_fault(word)
	if word.contains("/"):
		return "" if not _there(word).is_empty() else "no file %s" % word
	if word.begins_with("test_"):
		return "" if FileAccess.file_exists("res://tests/%s.gd" % word) else "no test %s" % word
	if _re("^\\w+\\.(json|gd|tscn)$").search(word) != null:
		return "" if not _in_folders(word).is_empty() else "no planet has a file %s (files elsewhere need their folder)" % word
	var part := _re("^([A-Z]\\w*[a-z]\\w*)(?:\\.(\\w+)(?:\\(\\))?)?$").search(word)
	if part != null:
		var home: String = _classes.get(part.get_string(1), "")
		if home == "":
			return "no class %s" % part.get_string(1)
		return "" if part.get_string(2) == "" or _makes(home, part.get_string(2)) else "%s has no %s" % [home, part.get_string(2)]
	part = _re("^(\\w+)\\(\\)$|^([A-Z][A-Z0-9_]+)$").search(word)
	if part != null:
		var what: String = part.get_string(1) + part.get_string(2)
		var where: Array[String] = scripts.duplicate()
		if part.get_string(1) != "":
			for id: String in PlanetCfg.ids():
				where.append((HOOKS % id).trim_prefix("res://"))
		for p: String in where:
			if _makes(p, what):
				return ""
		return "%s is in none of the scripts named with it" % word
	if _re("^[a-z<][\\w<>.\\[\\]]*$").search(word) != null:
		if files.is_empty():
			return "%s: which data file has this key? Name it in the same paragraph" % word
		for way: String in _for_planets(word.replace("[]", "")):
			for f: String in files:
				if _has_key(_read(f), way.split(".")):
					return ""
		return "no key %s in %s" % [word, files]
	return "not understood: %s" % word


## A word of a command: a switch of the game or the path of a file.
func _piece_fault(piece: String) -> String:
	if piece.begins_with("--"):
		var word: String = piece.substr(2).get_slice("=", 0)
		if word in ENGINE or word == "" or _said(["(\"%s\"" % word, "\"--" + word]):
			return ""
		return "nothing reads the switch --%s" % word
	var path: String = piece.get_slice("=", 1) if piece.begins_with("-") and piece.contains("=") else piece
	if path.contains("/") and _re("^[\\w/<>.:-]+$").search(path) != null and _there(path).is_empty():
		return "no file %s" % path
	return ""


## The files or folders a path stands for, without res://. <id> is every planet.
func _there(path: String) -> Array[String]:
	var out: Array[String] = []
	for p: String in _for_planets(path.trim_prefix("res://")):
		if FileAccess.file_exists("res://" + p) or (p.ends_with("/") and DirAccess.dir_exists_absolute("res://" + p)):
			out.append(p)
	return out


## A file named alone: in the planets' folders, and the shared one of the same name.
func _in_folders(file: String) -> Array[String]:
	var out: Array[String] = _there("data/planets/<id>/" + file)
	if not out.is_empty():
		out.append_array(_there("data/" + file))
	return out


func _for_planets(text: String) -> Array[String]:
	var out: Array[String] = []
	if not text.contains("<id>"):
		out.append(text)
		return out
	for id: String in PlanetCfg.ids():
		out.append(text.replace("<id>", id))
	return out


## Whether a script makes a function, constant, variable or signal of this name itself.
func _makes(path: String, word: String) -> bool:
	if not _code.has(path):
		return false
	var key: String = path + ":" + word
	if not _made.has(key):
		_made[key] = _re("(?m)^(@\\w+(\\([^)]*\\))? )*(static )?(func|const|var|signal|enum|class) %s\\b|^%s\\s*(:[^=\\n]*)?=|^def %s\\b" % [word, word, word]).search(_code[path]) != null
	return _made[key]


## Whether the keys follow each other somewhere in the data. Lists count as their entries.
func _has_key(at: Variant, way: PackedStringArray) -> bool:
	if _leads(at, way, 0):
		return true
	for v: Variant in (at as Dictionary).values() if at is Dictionary else (at as Array if at is Array else []):
		if (v is Dictionary or v is Array) and _has_key(v, way):
			return true
	return false


func _leads(at: Variant, way: PackedStringArray, i: int) -> bool:
	if i == way.size():
		return true
	if at is Array:
		return (at as Array).any(func(v: Variant) -> bool: return _leads(v, way, i))
	return at is Dictionary and (at as Dictionary).has(way[i]) and _leads(at[way[i]], way, i + 1)


func _has_heading(page: String, words: String) -> bool:
	for line: String in page.split("\n"):
		if line.begins_with("#") and line.contains(words):
			return true
	return false


# --- Reading the project ----------------------------------------------------------------------------

func _collect(dir: String) -> void:
	for d: String in DirAccess.get_directories_at("res://" + dir):
		if not d.begins_with(".") and not (dir + d) in ["addons", "tests"]:
			_collect(dir + d + "/")
	for f: String in DirAccess.get_files_at("res://" + dir):
		if f.get_extension() in ["gd", "py", "sh"]:
			_code[dir + f] = _text("res://" + dir + f)


func _shared_data() -> Array[String]:
	return _json_in("data/")


func _folder_data() -> Array[String]:
	var out: Array[String] = []
	for id: String in DirAccess.get_directories_at("res://data/planets"):
		out.append_array(_json_in("data/planets/%s/" % id))
	return out


func _json_in(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at("res://" + dir):
		if f.ends_with(".json"):
			out.append(dir + f)
	return out


func _read(path: String) -> Variant:
	if not _json.has(path):
		_json[path] = JSON.parse_string(_text("res://" + path))
	return _json[path]


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path).replace("\r", "")


## Whether any script holds one of these.
func _said(ways: Array[String]) -> bool:
	for text: String in _code.values():
		for way: String in ways:
			if text.contains(way):
				return true
	return false


func _is_json(text: String) -> bool:
	return JSON.new().parse(text) == OK


## Whether a script names it outside its comments.
func _in_code(text: String, what: String) -> bool:
	if not text.contains(what):
		return false
	for line: String in text.split("\n"):
		if line.get_slice("#", 0).contains(what):
			return true
	return false


func _re(pattern: String) -> RegEx:
	return RegEx.create_from_string(pattern)
