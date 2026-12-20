extends GutTest
## C306 (Claude 2): one phase of the cross-folder copy driven by tools/claude2/c306/matrix.sh.
## Uses the game's own save tree (user://saves_round) inside an isolated XDG_DATA_HOME; the shell
## copies that whole user folder with cp -a between phases. Without C306_PHASE it does nothing.

const Kit := preload("res://systems/claude2/c306/port_kit.gd")
const EXPECT: String = "user://c306_expect.txt"


func test_phase() -> void:
	var phase: String = OS.get_environment("C306_PHASE")
	if phase == "":
		pass_test("no phase: run through tools/claude2/c306/matrix.sh")
		return
	var keep: Array = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = ""  # the real tree: user://saves_round
	CradleMode.persist = true
	CradleMode.path_override = ""
	SaveManager.slot = 0
	gut.p("[c306x] phase %s in %s" % [phase, ProjectSettings.globalize_path(SaveManager.root_dir())])
	if phase == "write":
		SaveManager.set_profile(2)
		CradleMode.profile = CradleMode.default_profile()
		CradleMode.profile["name"] = "Zo\u00eb \U01F331"
		GameState.from_dict({})
		GameState.currencies["cubes"] = BigNum.new(3.25, 45)
		GameState.flags["c306_tag"] = "written"
		GameState.stats["time_played"] = 777.5
		assert_true(CradleMode.save_profile())
		assert_true(SaveManager.save_game(false))
		assert_true(SaveManager.save_game(false))
		_store(_canon())
	else:
		SaveManager.profile_slot = SaveManager.read_profile_choice()
		assert_eq(SaveManager.profile_slot, 2, "profiles.cfg came along")
		var want: String = FileAccess.get_file_as_string(EXPECT)
		assert_ne(want, "", "expectation file came along")
		assert_eq(_canon(), want, "state identical after cp -a into this folder")
		assert_eq(str(CradleMode.profile.get("name")), "Zo\u00eb \U01F331", "pilot name")
		assert_eq(str(ProfileSlots.summary(2).get("name")), "Zo\u00eb \U01F331", "title card")
		if phase == "verify_and_play":
			GameState.flags["played_in"] = OS.get_environment("C306_TAG")
			assert_true(SaveManager.save_game(false))
			_store(_canon())
		else:
			assert_eq(str(GameState.flags.get("played_in")), OS.get_environment("C306_TAG"), "progress made in the copy came back")
	gut.p("[c306x] %s ok" % phase)
	SaveManager.dev_dir = keep[0]
	SaveManager.profile_slot = keep[1]
	SaveManager.slot = keep[2]
	CradleMode.persist = keep[3]
	CradleMode.path_override = keep[4]


func _canon() -> String:
	GameState.from_dict({})
	CradleMode.profile = {}
	assert_true(SaveManager.load_game(), "load_game")
	CradleMode.load_profile()
	return Kit.canon(GameState.to_dict())


func _store(s: String) -> void:
	var f := FileAccess.open(EXPECT, FileAccess.WRITE)
	f.store_string(s)
