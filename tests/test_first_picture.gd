extends GutTest
## autoload/FirstPicture.gd: the picture before the scripts, the sounds made beside them, and the
## way out once everything is saved.

const FirstPicture := preload("res://autoload/FirstPicture.gd")
const PATH := "res://autoload/FirstPicture.gd"


func test_it_is_the_first_autoload_and_names_nothing_of_the_game() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://project.godot"), OK)
	assert_eq(cfg.get_section_keys("autoload")[0], "FirstPicture", "first in the list: first in, last out")
	assert_eq(FirstPicture._autoloads().size(), cfg.get_section_keys("autoload").size() - 1)
	# One class name here would compile the game before the picture: the blank window again.
	var code := ""
	for line: String in FileAccess.get_file_as_string(PATH).split("\n"):
		code += line.get_slice("#", 0) + "\n"
	var strings := RegEx.create_from_string("\"[^\"]*\"")
	code = strings.sub(code, "", true)
	var words := {}
	for m: RegExMatch in RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*").search_all(code):
		words[m.get_string()] = true
	for c: Dictionary in ProjectSettings.get_global_class_list():
		assert_false(words.has(str(c["class"])), "names the class %s" % c["class"])
	for key: String in cfg.get_section_keys("autoload"):
		assert_false(words.has(key), "names the autoload %s" % key)


func test_only_a_players_window_stops_at_once() -> void:
	var none := PackedStringArray()
	assert_true(FirstPicture.quick_exit("windows", none, none, false))
	assert_true(FirstPicture.quick_exit("macOS", none, none, false))
	assert_false(FirstPicture.quick_exit("headless", none, none, false), "tests and walks report their exit code")
	assert_false(FirstPicture.quick_exit("headless", none, none, true), "tools/check_export.sh reads it too")
	assert_false(FirstPicture.quick_exit("windows", PackedStringArray(["-s", "x.gd"]), none, false))
	assert_false(FirstPicture.quick_exit("windows", none, PackedStringArray(["--fresh"]), false))
	assert_true(FirstPicture.quick_exit("windows", none, PackedStringArray(["--quick-exit"]), false))
	assert_true(FirstPicture.quick_exit("macOS", none, PackedStringArray(["--quit-after=9"]), true), "an exported game")


func test_the_close_button_is_heard_after_the_save() -> void:
	var game: Node = get_node("/root/FirstPicture")
	assert_true(get_tree().root.close_requested.is_connected(Callable(game, "_closed")))


func test_sounds_made_early_are_the_same_sounds() -> void:
	var script := load("res://autoload/Audio.gd") as GDScript
	script.call("make_early")
	var early: Dictionary = script.get("_early")
	var own: Node = script.new()
	(own.get("_rng") as RandomNumberGenerator).seed = 1234
	own.call("_generate_all")
	assert_eq(early["rng"], (own.get("_rng") as RandomNumberGenerator).state, "later draws go on from the same place")
	var sounds: Dictionary = own.get("_sounds")
	assert_eq((early["sounds"] as Dictionary).keys(), sounds.keys())
	for id: String in sounds:
		var a: Array = early["sounds"][id]
		var b: Array = sounds[id]
		assert_eq(a.size(), b.size(), id)
		for i: int in mini(a.size(), b.size()):
			if (a[i] as AudioStreamWAV).data != (b[i] as AudioStreamWAV).data:
				fail_test("%s take %d differs" % [id, i])
	assert_eq((early["loops"] as Dictionary).keys(), (own.get("_loops") as Dictionary).keys())
	assert_true((early["music"] as Dictionary).has("piano"))
	assert_gt((early["files"] as Array).size(), 100, "the recorded effects are read there as well")
	own.free()
	script.set("_early", {})


func test_a_language_is_read_when_it_is_chosen() -> void:
	var have := TranslationServer.get_loaded_locales()
	for e: Array in Settings.LANGUAGES:
		if e[0] != "" and e[0] != "en":
			assert_true(have.has(e[0]), "headless runs have %s" % e[0])
	assert_false(FileAccess.get_file_as_string("res://project.godot").contains("locale/translations="), "every language at every start")



func test_only_the_chips_that_can_hang_start_again_with_the_light_renderer() -> void:
	var none := PackedStringArray()
	for bad: String in ["AMD Radeon Pro 5300M", "AMD Radeon Pro 5500M", "AMD Radeon Pro 5600M", "AMD Radeon RX 5700 XT",
			"AMD Radeon RX 5600 XT", "AMD Radeon RX 5500M", "AMD Radeon Pro W5700", "AMD Radeon RX 5700 XT (RADV NAVI10)"]:
		assert_true(FirstPicture.light_needed(bad, "forward_plus", none), bad)
		assert_false(FirstPicture.light_needed(bad, "mobile", none), "already light")
		assert_false(FirstPicture.light_needed(bad, "forward_plus", PackedStringArray(["--rendering-method", "forward_plus"])), "asked for by hand")
	for fine: String in ["AMD Radeon RX 570", "AMD Radeon RX 580", "AMD Radeon RX 6700 XT", "AMD Radeon RX 7600", "AMD Radeon Pro 560X",
			"AMD Radeon Pro 555X", "AMD Radeon HD 5700", "Apple M5", "Intel(R) Graphics", "NVIDIA GeForce RTX 5070", "Radeon RX 6800 (RADV NAVI21)"]:
		assert_false(FirstPicture.light_needed(fine, "forward_plus", none), fine)
	assert_eq(FirstPicture.RENDERER_FILE, Settings.RENDERER_OVERRIDE)


func test_choosing_the_standard_renderer_is_remembered() -> void:
	var path: String = Settings.RENDERER_OVERRIDE
	var had: String = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	Settings.set_renderer_override("forward_plus")
	assert_true(FileAccess.file_exists(path), "or the next start would pick the light one again")
	assert_eq(Settings.renderer_override(), "forward_plus")
	Settings.set_renderer_override("")
	assert_false(FileAccess.file_exists(path))
	if had != "":
		FileAccess.open(path, FileAccess.WRITE).store_string(had)
