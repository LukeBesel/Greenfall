extends GutTest
## Three profiles used in turn: create, play, fly, rename, start over, delete (also the one in use)
## and Continue, in a long random order. After every step the files of the other two profiles must be
## byte for byte what they were, and Continue must give back exactly what was played there.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const NAMES: Array[String] = ["Ana", "../../p2/profile", "C:\\save?*|<>.save", "  spaces  ", "línea\nnueva\ttab", "名前がとても長いプロフィールの名前です、本当に長い",
	"👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦", "\u202Eabc", "%s %d {0}", "\"quotes\" 'n' \\", "null", "0", "[b]bold[/b]", "ABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFGHIJKLMNOPQRSTUVWXYZ"]

var _state: Dictionary
var _keep: Array
var _model: Dictionary = {}  # n -> {name, current, worlds: [who per world], parts, hand}
var _n: int = 0


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile, CradleMode.persist,
		CradleMode.path_override, Economy.planet["name"], Loader.active, SaveManager.enabled]
	SaveManager.dev_dir = "test_three_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	SaveManager.enabled = true
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()


func after_each() -> void:
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.profile = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.path_override = _keep[5]
	Economy.planet["name"] = _keep[6]
	Loader.active = _keep[7]
	SaveManager.enabled = _keep[8]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _files(dir: String) -> Dictionary:
	var out := {}
	if DirAccess.dir_exists_absolute(dir):
		for f: String in DirAccess.get_files_at(dir):
			out[dir.path_join(f)] = FileAccess.get_md5(dir.path_join(f))
		for d: String in DirAccess.get_directories_at(dir):
			out.merge(_files(dir.path_join(d)))
	return out


## As the profile page does (ui/profile_picker.gd _use).
func _use(n: int) -> void:
	if n != SaveManager.profile_slot:
		SaveManager.set_profile(n)
		CradleMode.reload_for_profile()
	else:
		CradleMode.refresh_from_disk()


func _play(n: int) -> void:
	_n += 1
	var m: Dictionary = _model[n]
	var who := "p%d w%d step %d" % [n, m["current"], _n]
	GameState.flags["who"] = who
	GameState.currencies["parts"] = BigNum.from_float(1000.0 * n + _n)
	m["parts"] = 1000.0 * n + _n
	m["worlds"][m["current"]] = who
	var album := SaveManager.save_dir().path_join("album").path_join("slot_%d" % SaveManager.slot)
	DirAccess.make_dir_recursive_absolute(album)
	FileAccess.open(album.path_join("pic.jpg"), FileAccess.WRITE).store_string(who)
	assert_true(SaveManager.save_game(false, _n % 3 == 0))
	if _n % 2 == 0:
		SaveManager.finish_write()


func _new_game(n: int, nm: String) -> void:
	_use(n)
	assert_true(ProfilePicker.start_new_game(nm))
	var typed := ProfileSlots.clean_name(nm)
	_model[n] = {"name": typed if typed != "" else (_model[n] as Dictionary).get("name", ""), "current": 0, "worlds": [""], "parts": 0.0}
	assert_eq(str(GameState.flags.get("who", "")), "", "a new game starts blank")
	assert_eq(CradleMode.worlds().size(), 1)
	_play(n)


func _continue(n: int, world: int) -> void:
	_use(n)
	var m: Dictionary = _model[n]
	assert_true(CradleMode.select_world(world))
	m["current"] = world
	assert_true(SaveManager.load_game())
	assert_eq(str(GameState.flags.get("who", "")), m["worlds"][world])
	assert_almost_eq(GameState.get_currency("parts").to_float(), float(m["parts"]), 0.001, "one Parts wallet for the profile's planets")
	assert_eq(ProfileSlots.display_name(CradleMode.profile, n), m["name"] if m["name"] != "" else "Profile %d" % n)
	assert_eq(CradleMode.worlds().size(), (m["worlds"] as Array).size())
	assert_eq(int(CradleMode.current_world()["slot"]), SaveManager.slot)
	var pic := SaveManager.save_dir().path_join("album/slot_%d/pic.jpg" % SaveManager.slot)
	assert_eq(FileAccess.get_file_as_string(pic), m["worlds"][world], "its own pictures")
	_play(n)


func test_three_profiles_in_turn_never_touch_each_other() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for n: int in [1, 2, 3]:
		_model[n] = {}
	var did := {}
	for step: int in 160:
		var n := rng.randi_range(1, 3)
		SaveManager.finish_write()
		var others := {}
		for o: int in [1, 2, 3]:
			if o != n:
				others.merge(_files(SaveManager.profile_dir(o)))
		var what: String = ["continue", "continue", "fly", "rename", "new", "delete"][rng.randi_range(0, 5)]
		if (_model[n] as Dictionary).is_empty():
			what = "new"
		did[what] = int(did.get(what, 0)) + 1
		var m: Dictionary = _model[n]
		match what:
			"new":
				assert_eq(ProfileSlots.is_free(n), m.is_empty(), "only an unused profile starts without asking")
				_new_game(n, NAMES[rng.randi_range(0, NAMES.size() - 1)] if rng.randf() < 0.7 else "")
			"continue":
				_continue(n, rng.randi_range(0, (m["worlds"] as Array).size() - 1))
			"fly":
				_continue(n, m["current"])
				var k: int = (m["worlds"] as Array).size()
				if k < 4:
					Homeward.make_planet_world(k)
					(m["worlds"] as Array).append("")
				else:
					k = (int(m["current"]) + 1) % k
				assert_true(CradleMode.switch_world(k))
				m["current"] = k
				assert_eq(str(GameState.flags.get("who", "")), m["worlds"][k], "a new planet starts blank, an old one as it was left")
				if m["worlds"][k] != "":
					assert_almost_eq(GameState.get_currency("parts").to_float(), float(m["parts"]), 0.001)
				_play(n)
			"rename":
				var nm: String = NAMES[rng.randi_range(0, NAMES.size() - 1)]
				assert_true(ProfileSlots.rename(n, nm))
				m["name"] = ProfileSlots.clean_name(nm)
				assert_eq(ProfileSlots.summary(n)["name"], m["name"])
			"delete":
				SaveManager.delete_profile(n)
				if n == SaveManager.profile_slot:
					CradleMode.reload_for_profile()
				_model[n] = {}
				for f: String in _files(SaveManager.profile_dir(n)):
					assert_true(f.get_file().begins_with("erased"), "%s stayed behind" % f)
				assert_false(ProfileSlots.played(n))
		SaveManager.finish_write()
		for f: String in others:
			if FileAccess.get_md5(f) != others[f]:
				fail_test("step %d (%s in profile %d) changed %s" % [step, what, n, f])
		for o: int in [1, 2, 3]:
			assert_eq(ProfileSlots.played(o), not (_model[o] as Dictionary).is_empty())
		assert_eq(SaveManager.Guard.behind, "")
	gut.p("steps: %s" % str(did))
	assert_eq(did.size(), 5)
