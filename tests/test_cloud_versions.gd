extends GutTest
## Two computers, one Steam Cloud, both played: the title asks which version to play, and the other one
## stays a backup that can still be opened. Two folders stand in for the computers and a third for the
## cloud (tools/folder_cloud.gd); no Steam.

const FolderCloud := preload("res://tools/folder_cloud.gd")
const ROOT: String = "user://test_cloud_versions"
const CLOUD: String = ROOT + "/cloud"
const PRE: String = "r_p1_"
var _keep: Array = []
var _api: Object


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.persist, CradleMode.profile, Settings.language]
	SaveManager.remove_tree(ROOT)
	SaveManager.dev_dir = "cloud_versions"
	SaveManager.profile_slot = 1
	CradleMode.persist = true
	_api = FolderCloud.new(CLOUD)


func after_each() -> void:
	for b: Node in get_tree().root.get_children().filter(func(c: Node) -> bool: return c is ChoiceBox):
		b.free()
	SteamService.detach()
	_api.free()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.remove_tree(ROOT)
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.persist = _keep[3]
	CradleMode.profile = _keep[4]
	Settings.language = _keep[5]
	Settings.apply_language()


func _pc(n: String) -> String:
	return ROOT.path_join(n)


## A played world in `dir`, clean cells `ok` of 100, and its profile.
func _play(dir: String, who: String, at: float, minutes: float, ok: int) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	assert_true(SaveManager.write_dict(dir.path_join("slot_0.save"), {"version": GameState.SAVE_VERSION, "saved_unix": at,
		"flags": {"m": who}, "stats": {"time_played": minutes * 60.0},
		"orbit": {"schema": 1, "planet_id": "verdance", "crew_regions": {"pct": [ok, 100], "hubs": {}}}}))
	var p := CradleMode.default_profile()
	p["name"] = "Mira"
	p["saved_unix"] = at
	assert_true(SaveManager.write_dict(dir.path_join("profile.save"), p))


func _who(dir: String) -> String:
	return str((SaveManager.read_dict(dir.path_join("slot_0.save")).get("flags", {}) as Dictionary).get("m", ""))


func _sync(dir: String) -> SteamCloud:
	var c := SteamCloud.new(_api)
	c.sync_dir(dir, PRE)
	return c


func _push(dir: String) -> void:
	var c := SteamCloud.new(_api)
	for f: String in ["slot_0.save", "profile.save"]:
		assert_true(c.push(dir.path_join(f), PRE + f))


## Both computers start from one game; then only the ones named in `played` go on.
func _shared() -> void:
	_play(_pc("a"), "start", 1000.0, 60.0, 10)
	_sync(_pc("a"))
	_sync(_pc("b"))
	assert_eq(_who(_pc("b")), "start")


func test_a_computer_that_was_only_behind_is_not_asked() -> void:
	_shared()
	_play(_pc("a"), "a", 2000.0, 90.0, 20)
	_push(_pc("a"))
	_sync(_pc("b"))
	assert_eq(_who(_pc("b")), "a")
	assert_eq(CloudVersions.waiting(_pc("b")).size(), 0)
	_play(_pc("b"), "b", 3000.0, 95.0, 21)
	_push(_pc("b"))
	_sync(_pc("a"))
	assert_eq(_who(_pc("a")), "b")
	assert_eq(CloudVersions.waiting(_pc("a")).size(), 0)
	_play(_pc("a"), "offline", 4000.0, 99.0, 22)  # not uploaded, nobody else played
	_sync(_pc("a"))
	assert_eq(CloudVersions.waiting(_pc("a")).size(), 0)
	assert_eq(_who(_pc("a")), "offline")


## The short session on the computer with the later clock used to win without a word.
func test_both_played_asks_and_keeps_the_other_whole() -> void:
	_shared()
	_play(_pc("b"), "long", 5000.0, 600.0, 80)  # offline
	_play(_pc("a"), "short", 6000.0, 61.0, 11)
	_push(_pc("a"))
	_sync(_pc("b"))
	var w := CloudVersions.waiting(_pc("b"))
	assert_eq(w.size(), 1)
	assert_eq(_who(_pc("b")), "short", "the newest is in place until the player answers")
	var d := CloudVersions.describe(w[0])
	assert_almost_eq(float(d["pct"]), 0.8, 0.001)
	assert_almost_eq(float(d["time_s"]), 36000.0, 0.1)
	assert_almost_eq(float(d["saved_unix"]), 5000.0, 0.1)
	assert_eq(str(CloudVersions.about(w[0])["from"]), "local")
	_sync(_pc("b"))
	assert_eq(CloudVersions.waiting(_pc("b")).size(), 1, "still asked at the next start when the game was closed first")


func test_the_choice_holds_on_both_computers_and_can_be_taken_back() -> void:
	_shared()
	var b := SaveManager.profile_dir(1)
	_sync(b)
	_play(b, "long", 5000.0, 600.0, 80)
	DirAccess.make_dir_recursive_absolute(b.path_join("album/slot_0"))
	FileAccess.open(b.path_join("album/slot_0/h0_before.jpg"), FileAccess.WRITE).store_string("long's picture")
	_play(_pc("a"), "short", 6000.0, 61.0, 11)
	_push(_pc("a"))
	_sync(b)
	FileAccess.open(b.path_join("album/slot_0/h0_before.jpg"), FileAccess.WRITE).store_string("short's picture")
	_api_on()
	assert_true(CloudVersions.open(b, CloudVersions.waiting(b)[0]))
	assert_eq(_who(b), "long")
	assert_eq(FileAccess.get_file_as_string(b.path_join("album/slot_0/h0_before.jpg")), "long's picture")
	assert_eq(CloudVersions.waiting(b).size(), 0)
	assert_eq(CloudVersions.kept(b).size(), 1)
	assert_eq(_who(CloudVersions.kept(b)[0]), "short")
	_sync(b)
	assert_eq(_who(b), "long", "the next start keeps the choice")
	_sync(_pc("a"))
	assert_eq(_who(_pc("a")), "long", "and so does the other computer")
	assert_eq(CloudVersions.waiting(_pc("a")).size(), 0, "which is not asked again")
	assert_true(CloudVersions.open(b, CloudVersions.kept(b)[0]))
	assert_eq(_who(b), "short")
	assert_eq(FileAccess.get_file_as_string(b.path_join("album/slot_0/h0_before.jpg")), "short's picture")
	assert_eq(CloudVersions.kept(b).map(_who), ["long"])


## The sync that finds an erased world must not take the reopened backup for the erased one.
func test_a_backup_opened_after_a_start_over_stays() -> void:
	var b := SaveManager.profile_dir(1)
	_shared()
	_sync(b)
	_play(b, "long", 5000.0, 600.0, 80)
	_play(_pc("a"), "short", 6000.0, 61.0, 11)
	_push(_pc("a"))
	_sync(b)
	_api_on()
	SaveManager.record_erased(b, ["slot_0.save"], 7000.0)
	assert_true(CloudVersions.open(b, CloudVersions.kept(b)[0]))
	_sync(b)
	assert_eq(_who(b), "long")


func test_a_version_not_answered_yet_is_never_removed() -> void:
	_shared()
	_play(_pc("b"), "long", 5000.0, 600.0, 80)
	_play(_pc("a"), "short", 6000.0, 61.0, 11)
	_push(_pc("a"))
	_sync(_pc("b"))
	for i: int in 6:
		_play(_pc("a"), "a%d" % i, 7000.0 + i, 62.0 + i, 12)
		_push(_pc("a"))
		_sync(_pc("b"))
	assert_eq(CloudVersions.waiting(_pc("b")).map(_who), ["long"])


func _api_on() -> void:
	SteamService.api = _api
	SteamService.active = true
	SteamService.cloud = SteamCloud.new(_api)


func _ask_on_title() -> ChoiceBox:
	var b := SaveManager.profile_dir(1)
	_play(b, "long", 5000.0, 600.0, 80)
	_play(_pc("a"), "short", 6000.0, 61.0, 11)
	_push(_pc("a"))
	_sync(b)
	CradleMode.load_profile()
	_result = []
	_run_ask()
	await wait_process_frames(2)
	for c: Node in get_tree().root.get_children():
		if c is ChoiceBox:
			return c
	return null


var _result: Array = []


func _run_ask() -> void:
	_result.append(await VersionChoice.ask(1, CloudVersions.waiting(SaveManager.profile_dir(1)), true))


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await wait_process_frames(2)


func test_a_controller_picks_the_other_version() -> void:
	var box := await _ask_on_title()
	assert_not_null(box)
	assert_eq(box.buttons.size(), 2)
	assert_string_contains(box.buttons[0].text, "11.00%")
	assert_string_contains(box.buttons[1].text, "80.00%")
	assert_string_contains(box.buttons[1].text, ProfileSlots.hours(36000.0))
	assert_string_contains(box.buttons[1].text, ProfileSlots.date_text(5000.0))
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	assert_eq(_result, [true])
	assert_eq(_who(SaveManager.profile_dir(1)), "long")


func test_b_keeps_what_is_there_and_asks_no_more() -> void:
	await _ask_on_title()
	await _pad(JOY_BUTTON_B)
	assert_eq(_result, [false])
	assert_eq(_who(SaveManager.profile_dir(1)), "short")
	assert_eq(CloudVersions.waiting(SaveManager.profile_dir(1)).size(), 0)
	var picker := ProfilePicker.new()
	add_child_autofree(picker)
	assert_true(picker.find_children("*", "Button", true, false).any(func(x: Button) -> bool: return x.text == tr("Other version")), "Profiles can open the other one")


func test_the_title_asks_by_itself() -> void:
	var b := SaveManager.profile_dir(1)
	_play(b, "long", 5000.0, 600.0, 80)
	_play(_pc("a"), "short", 6000.0, 61.0, 11)
	_push(_pc("a"))
	_sync(b)
	var src := FileAccess.get_file_as_string("res://ui/main_menu.gd")
	assert_string_contains(src, "await _ask_version()")
	var title: Node = (load("res://ui/main_menu.gd") as GDScript).new()
	add_child(title)  # with no --menu flag in a test run the title only leaves; the question is called here
	title.set("_leaving", false)
	title.call("_ask_version")
	await wait_process_frames(3)
	assert_true(get_tree().root.get_children().any(func(c: Node) -> bool: return c is ChoiceBox))
	for c: Node in get_tree().root.get_children():
		if c is ChoiceBox:
			(c as ChoiceBox).answer(0)
	title.free()


func test_the_question_fits_and_is_translated_everywhere() -> void:
	var en := ["Two versions of %s", "This computer", "Other version", "Keep this version", "Open the backup",
		"This profile was played on two computers. Which version do you want to play? The other one stays as a backup under Profiles.",
		"Nothing is lost: the version you don't play stays as a backup here."]
	for l: String in ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		Settings.language = l
		Settings.apply_language()
		for s: String in en:
			assert_ne(TranslationServer.translate(s), StringName(s), "%s: %s" % [l, s])
		var line := VersionChoice.line({"planet": "Verdance", "pct": 0.9999, "time_s": 360000.0, "saved_unix": 1798033702.0}, tr("Steam Cloud"))
		var box := ChoiceBox.ask("t", "x", [line, line] as Array[String], false)
		await wait_process_frames(2)
		assert_lt(box.buttons[0].size.x, 900.0, l)
		assert_gt(box.buttons[0].size.y, 46.0, "two lines")
		box.free()
