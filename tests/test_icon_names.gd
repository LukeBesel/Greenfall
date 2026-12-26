extends GutTest
## The same name can be valid in one set and a placeholder in another. Read the actual match
## arms, as in test_planet_achievements.gd, so this check also runs with the headless renderer.

const DATA_SETS := {
	"achievements.json": "research", "codex.json": "research", "cradle.json": "research",
	"research.json": "research", "upgrades.json": "ui", "glim.json": "ui",
	"currencies.json": "hud", "machine_art.json": "sign",
}

var _sets: Dictionary


func before_all() -> void:
	_sets = {
		"ui": _drawn("res://ui/icon.gd"), "research": _drawn("res://ui/research_icons.gd"),
		"hud": _drawn("res://ui/hud_icons.gd"), "sign": _drawn("res://systems/camp/machine_art.gd"),
	}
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


func test_code_requests_the_right_icon_set() -> void:
	# Workbench rows without an icon_set use the HUD. The sled registers an upgrade instead.
	var row := RegEx.create_from_string(r'"icon"\s*:\s*"(\w+)"(?:\s*,\s*"icon_set"\s*:\s*"(\w+)")?')
	var calls := {
		"ui": RegEx.create_from_string(r'UIIcon\.new\(\s*"(\w+)"'),
		"research": RegEx.create_from_string(r'(?:ResearchIcons\.IconView\.new\(|ResearchIcons\.draw\([^,]+,|missing_icon\()\s*"(\w+)"'),
		"hud": RegEx.create_from_string(r'(?:BenchKit\.Glyph\.new\(|HudIcons\.draw\([^,]+,)\s*"(\w+)"'),
		"step": RegEx.create_from_string(r'(?:StepIcons\.Picture\.new\(|StepIcons\.draw\([^,]+,)\s*"(\w+)"'),
	}
	var found := 0
	for path: String in _files("res://", ".gd"):
		var src := FileAccess.get_file_as_string(path)
		if not ("Icon" in src or '"icon"' in src or "Glyph" in src):
			continue
		for hit: RegExMatch in row.search_all(src):
			if path == "res://player/patch_model.gd":
				break  # the picture on Lumi's chest, from his model: another family
			var family := hit.get_string(2)
			if family.is_empty():
				family = "ui" if path == "res://player/vehicle.gd" else "hud"
			assert_has(_sets.get(family, []), hit.get_string(1), path)
			found += 1
		for family: String in calls:
			for hit: RegExMatch in calls[family].search_all(src):
				assert_has(_sets[family], hit.get_string(1), path)
				found += 1
	assert_gt(found, 0, "scanned icon requests in the game scripts")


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
