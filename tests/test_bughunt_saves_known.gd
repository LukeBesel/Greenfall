extends GutTest
## Bug hunt, 23 Dec: the old save reports that had no test of their own on this commit.
## O135 (damaged newest slot falls back to slot.bak: the drive is paid for again, not kept free),
## O110 (a save is never stamped behind the save it was loaded from, whatever the clock says),
## O099 (a finished research left in an old save's active slot is not finished a second time).

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]

var _state: Dictionary
var _previous: Array


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override,
		Research.now_override]
	SaveManager.dev_dir = "test_bughunt_known_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_use(1)


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	for n: int in [1, 2]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	Research.now_override = _previous[9]
	SaveManager.damage_notice = ""
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _use(profile: int) -> void:
	SaveManager.set_profile(profile)
	CradleMode.reload_for_profile()
	GameState.new_game()
	if SaveManager.has_save():
		assert_true(SaveManager.load_game())


func test_o135_a_damaged_newest_slot_pays_for_the_drive_it_keeps() -> void:
	Homeward.hud_override = Homeward.leave_pct(0)
	var cost: Dictionary = Homeward.next_drive()["cost"]
	GameState.add_currency("cubes", BigNum.from_float(float(cost.cubes) + 31.75))
	GameState.add_currency("parts", BigNum.from_float(float(cost.parts) + 9.0))
	assert_true(SaveManager.save_game(false), "the checkpoint before the payment")
	assert_true(Homeward.buy_drive())
	var tier := Homeward.drive()
	assert_gt(tier, 0)
	# The newest world file is cut short; its backup is the checkpoint from before the payment.
	var path := SaveManager.slot_path()
	var before: Dictionary = SaveManager.read_dict(path + SaveManager.BACKUP_EXT)
	assert_false(before.get("flags", {}).has("drive_payment"), "the backup is from before the payment")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("torn")
	f.close()
	_use(1)
	assert_eq(Homeward.drive(), tier, "the profile keeps the drive")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 31.75, 0.001, "and the older world pays its price")
	assert_almost_eq(GameState.get_currency("parts").to_float(), 9.0, 0.001)
	# Loading that game again never charges a second time.
	assert_true(SaveManager.save_game(false))
	_use(1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 31.75, 0.001)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 9.0, 0.001)


func test_o110_a_save_is_never_stamped_behind_the_one_it_was_loaded_from() -> void:
	var ahead := Time.get_unix_time_from_system() + 7200.0  # written by a computer whose clock is 2 h ahead
	GameState.saved_unix = ahead
	var d := GameState.to_dict()
	assert_gt(float(d["saved_unix"]), ahead, "the next save here is still the newer file")
	CradleMode.profile["saved_unix"] = ahead
	assert_true(CradleMode.save_profile())
	assert_gt(float(SaveManager.read_dict(CradleMode.profile_path())["saved_unix"]), ahead)


func test_o099_a_finished_research_left_active_is_not_finished_twice() -> void:
	var id: String = Research.ids()[0]
	Research.now_override = 1000.0
	GameState.flags["research"] = {"done": [id], "active": {"id": id, "start": 0.0, "dur": 10.0}, "queue": []}
	var n := float(GameState.stats.get("research_done", 0.0))
	Research.update(1000.0)
	assert_eq(float(GameState.stats.get("research_done", 0.0)), n, "counted once")
	assert_eq(Research.done_list().count(id), 1)
	assert_true(Research.active().is_empty())


## O169: a profile that rolled back (its .bak, an older copy) lists a stay the world already paid.
func test_o169_a_rolled_back_profile_does_not_pay_the_away_stay_again() -> void:
	var w := {}
	RemoteProgress.add_away(w, 1350.0)
	var first := RemoteProgress.landing_claim(w, 0, -1.0)
	assert_almost_eq(float(first.get("seconds", 0.0)), 1350.0, 0.01, "the landing pays the stay once")
	# The world saved that payment (landing_claim_id 1, paid up to 1350 s); the profile is the old copy.
	assert_true(RemoteProgress.landing_claim(w, 1, float(first["upto"])).is_empty(), "the same stay is not paid twice")
	w.erase("landing_claim")
	assert_true(RemoteProgress.landing_claim(w, 0, float(first["upto"])).is_empty(),
		"nor when the world's claim count is behind too: the paid-up-to mark caps it")
	RemoteProgress.add_away(w, 200.0)
	assert_almost_eq(float(RemoteProgress.landing_claim(w, 1, float(first["upto"])).get("seconds", 0.0)), 200.0, 0.01, "only the new time away is owed")
