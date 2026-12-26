extends GutTest
## The same name can be valid in one set and a placeholder in another. Read the actual match
## arms, as in test_planet_achievements.gd, so this check also runs with the headless renderer.

const DATA_SETS := {
	"achievements.json": "research", "codex.json": "research", "cradle.json": "research",
	"research.json": "research", "upgrades.json": "ui", "glim.json": "ui",
	"currencies.json": "money", "machine_art.json": "sign",
}

var _sets: Dictionary


func before_all() -> void:
	_sets = {
		"ui": _drawn("res://ui/icon.gd"), "research": _drawn("res://ui/research_icons.gd"),
		"hud": _drawn("res://ui/hud_icons.gd"), "sign": _drawn("res://systems/camp/machine_art.gd"),
	}
	var emblems: Array[String] = []
	for item: Dictionary in LumiStyle.options("chest"):
		emblems.append(str(item["id"]))
	_sets["chest"] = emblems
	_sets["money"] = CurrencyIcon.ART.keys()  # each planet's money has a picture of its own
	_sets["step"] = StepIcons.OWN + StepIcons.RESEARCH + _sets["hud"]


func _drawn(path: String) -> Array[String]:
	var names: Array[String] = []
	var arms := RegEx.create_from_string(r'(?m)^\s*("\w+"(?:,\s*"\w+")*)\s*:')
	for arm: RegExMatch in arms.search_all(FileAccess.get_file_as_string(path)):
		for label: String in arm.get_string(1).split(","):
			names.append(label.get_slice('"', 1))
	return names


func _files(dir: String, suffix: String) -> Array[String]:
	var paths: Array[String] = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(suffix):
			paths.append(dir.path_join(f))
	for sub: String in DirAccess.get_directories_at(dir):
		if not sub.begins_with(".") and sub not in ["tests", "addons", "tools"]:
			paths.append_array(_files(dir.path_join(sub), suffix))
	return paths


func test_every_icon_field_in_the_data_has_a_picture() -> void:
	var field := RegEx.create_from_string(r'"icon"\s*:\s*"([^"]*)"')
	var seen: Dictionary = {}
	for path: String in _files("res://data", ".json"):
		for hit: RegExMatch in field.search_all(FileAccess.get_file_as_string(path)):
			var file := path.get_file()
			seen[file] = true
			assert_has(_sets.get(DATA_SETS.get(file, ""), []), hit.get_string(1), path)
	for file: String in DATA_SETS:
		assert_has(seen, file, "icon data was checked")


func _row_family(src: String, hit: RegExMatch, path: String) -> String:
	# These are meshes on Lumi's chest. They have their own catalog, separate from the menus.
	if path == "res://player/patch_model.gd":
		return "chest"
	if path == "res://player/vehicle.gd":
		return "ui"
	# icon_set may precede or follow icon. Limit the search to this row.
	var first := src.rfind("{", hit.get_start())
	var last := src.find("}", hit.get_end())
	if first >= 0 and last > first:
		var tag := RegEx.create_from_string(r'"icon_set"\s*:\s*"(\w+)"').search(src, first, last)
		if tag != null:
			return tag.get_string(1)
	return "hud"


func test_code_requests_the_right_icon_set() -> void:
	var choice := r'"(\w+)"(?:\s+if\s+[^,\n]+?\s+else\s+"(\w+)")?'
	var row := RegEx.create_from_string(r'"icon"\s*:\s*' + choice)
	var calls := {
		"ui": RegEx.create_from_string(r'UIIcon\.new\(\s*' + choice),
		"research": RegEx.create_from_string(r'(?:ResearchIcons\.IconView\.new\(|ResearchIcons\.draw\([^,]+,|missing_icon\()\s*' + choice),
		"hud": RegEx.create_from_string(r'(?:BenchKit\.Glyph\.new\(|HudIcons\.draw\([^,]+,)\s*' + choice),
		"step": RegEx.create_from_string(r'(?:StepIcons\.Picture\.new\(|StepIcons\.draw\([^,]+,)\s*' + choice),
	}
	var found := 0
	for path: String in _files("res://", ".gd"):
		var src := FileAccess.get_file_as_string(path)
		if not ("Icon" in src or '"icon"' in src or "Glyph" in src):
			continue
		for hit: RegExMatch in row.search_all(src):
			var family := _row_family(src, hit, path)
			assert_has(_sets.get(family, []), hit.get_string(1), path)
			if not hit.get_string(2).is_empty():
				# The untiered hub build falls back to UIIcon when no step or picture is set.
				var fallback := "ui" if path == "res://ui/bench_lists.gd" else family
				assert_has(_sets.get(fallback, []), hit.get_string(2), path)
			found += 1
		for family: String in calls:
			for hit: RegExMatch in calls[family].search_all(src):
				assert_has(_sets[family], hit.get_string(1), path)
				if not hit.get_string(2).is_empty():
					assert_has(_sets[family], hit.get_string(2), path)
				found += 1
	assert_gt(found, 0, "scanned icon requests in the game scripts")


func test_indirect_icons() -> void:
	# Fleet upgrades set the icon after copying the robot's upgrade definition.
	var fleet := FileAccess.get_file_as_string("res://autoload/Economy.gd")
	var assignment := RegEx.create_from_string(r'\["icon"\]\s*=\s*"(\w+)"')
	var icons := assignment.search_all(fleet)
	assert_false(icons.is_empty())
	for hit: RegExMatch in icons:
		assert_has(_sets["ui"], hit.get_string(1), "fleet upgrade")
	# Extras passes its glyphs through rows instead of literal IconView arguments.
	var patterns := {
		"extras_panel.gd": r'\["(\w+)",\s*tr\(',
		"extras_cd_list.gd": r'"(\w+)",\s*(?:UITheme\.ICE|Color\(UITheme\.MUTED, [^)]+\)),\s*func\(',
	}
	for file: String in patterns:
		var src := FileAccess.get_file_as_string("res://ui/" + file)
		var names := RegEx.create_from_string(patterns[file]).search_all(src)
		assert_false(names.is_empty(), file)
		for hit: RegExMatch in names:
			assert_has(_sets["research"], hit.get_string(1), file)


func test_forwarded_names_and_lookup_tables() -> void:
	var own := _drawn("res://ui/step_icons.gd")
	for key: String in StepIcons.OWN:
		assert_has(own, key)
	for key: String in StepIcons.RESEARCH:
		assert_has(_sets["research"], key)
	assert_has(_sets["research"], "beam")
	for key: String in ["scoop", "seed"] + BenchBots.ROLE_ICON.values() + RobotCard.ROLE_ICON.values():
		assert_has(_sets["hud"], key)
	for table: Dictionary in [BenchLists.STEP_ICON, BenchLists.GLIM_ICON, Tutorial.TARGET_PICS, Tutorial.STEP_PICS,
			ObjectiveCard.STEP_PICS, ObjectiveCard.KEY_PICS, ObjectiveCard.ROBOT_PICS, ObjectiveCard.UPGRADE_PICS]:
		for key: String in table.values():
			assert_has(_sets["step"], key)
	for pair: Array in NotifyStack.ICON_WORDS:
		assert_has(_sets["step"], pair[1])
