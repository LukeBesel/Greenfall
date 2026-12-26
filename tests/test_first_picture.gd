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


func test_the_early_files_are_what_the_first_world_loads() -> void:
	assert_eq(FirstPicture._files(), OrbitPreload.first_files(), "run tools/first_start/files.gd")


func test_the_scripts_load_on_a_plain_thread() -> void:
	# On Godot's workers two loaders could wait for each other for good: the game stayed on the picture.
	var code := ""
	for line: String in FileAccess.get_file_as_string(PATH).split("\n"):
		code += line.get_slice("#", 0) + "\n"
	assert_eq(code.count("load_threaded_request("), 1, "only the empty file goes that way")
	assert_true(code.contains("load_threaded_request(NOTHING"))
	assert_true(code.contains("thread.start(_load_all"))
	for path: String in FirstPicture.SCENE_SCRIPTS:
		assert_true(ResourceLoader.exists(path), path)
	assert_eq(ResourceLoader.get_dependencies(FirstPicture.NOTHING).size(), 0, "it names no script")


func test_a_stuck_loader_starts_the_game_again_once() -> void:
	var args := FirstPicture.again_args(PackedStringArray(["--fullscreen"]), PackedStringArray(["--orbit"]))
	assert_eq(args.slice(-4), PackedStringArray(["--fullscreen", "--", "--orbit", "--no-first-picture"]))
	assert_eq(args[0], "--path", "from source it needs its folder")
	assert_string_contains(FileAccess.get_file_as_string(PATH), "\"--no-first-picture\" in OS.get_cmdline_user_args()", "the second one goes the plain way")


func test_a_closed_window_is_noticed_with_its_message() -> void:
	assert_false(FirstPicture.window_gone(), "a headless run has no window to lose")
	var code := FileAccess.get_file_as_string(PATH).replace("\r", "")
	assert_true(code.contains("force_process_and_drop_events()\n\tif window_gone():"), "at once: the watch must not start the game again")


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


func test_a_window_too_tall_for_a_small_laptop_is_maximized() -> void:
	# 1280x720 with the frame Windows 11 draws at 100 %, and the room its taskbar leaves.
	assert_true(FirstPicture.too_big(Vector2i(1296, 759), Vector2i(1366, 720)), "a 1366x768 screen")
	assert_false(FirstPicture.too_big(Vector2i(1296, 759), Vector2i(1920, 1032)), "a 1920x1080 screen keeps the window")
	assert_false(FirstPicture.too_big(Vector2i(1296, 759), Vector2i.ZERO), "an unknown screen changes nothing")
	var code := FileAccess.get_file_as_string(PATH).replace("\r", "")
	assert_true(code.contains("\tfit_screen()\n\t_open()"), "before the first picture is drawn")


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


## A game that started itself again is still the player's: the title comes, and the quality is measured.
func test_a_restart_is_no_developers_run() -> void:
	var none := PackedStringArray()
	var again: PackedStringArray = FirstPicture.again_args(none, none)
	assert_eq(DevHooks.read(again.slice(again.find("--") + 1)), {}, "ui/main_menu.gd skips the title when any flag is left")
	assert_eq(DevHooks.read(PackedStringArray(["--stuck-loader"])), {})
	assert_eq(DevHooks.read(PackedStringArray(["--no-first-picture", "--orbit", "--quit-after=5"])), {"orbit": "1", "quit-after": "5"})
