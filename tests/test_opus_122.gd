extends GutTest
## O122 (docs/opus/O122.md): read-only recovery candidates for orphaned world slots.
## Fixtures are built with the production calls (SaveManager.save_game, Homeward.travel_to_planet,
## CradleMode.reload_for_profile) in a private dev dir, then damaged on disk the way O012 found
## (lost profile, lost profile backup, lone slot backup). Every scan is wrapped in a snapshot of
## every file (SHA-256, size, mtime), the live profile, the locker, GameState, Economy, has_save
## for every slot and the title's Continue choice: all must be identical afterwards.

const RC := preload("res://systems/opus/o122/recovery_candidates.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]

var _state: Dictionary
var _previous: Array


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_122_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	for n: int in [1, 2, 3]:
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
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


# --- Fixture helpers (production calls) ---------------------------------------------------------

func _relaunch() -> void:
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()


## Verdance -> Ochre -> Verdance with saves on both (as tests/test_opus_012.gd): two worlds,
## slot_0 and slot_1 each with a main file and a distinct backup, profile.save and its backup.
func _two_planets() -> void:
	GameState.add_currency("parts", BigNum.from_float(37.25))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	assert_true(SaveManager.save_game(false))
	GameState.add_currency("cubes", BigNum.from_float(12.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(0, null))
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))


func _dir() -> String:
	return SaveManager.save_dir()


func _rm(nm: String) -> void:
	assert_true(FileAccess.file_exists(_dir().path_join(nm)), "fixture has " + nm)
	DirAccess.remove_absolute(_dir().path_join(nm))


func _cp(a: String, b: String) -> void:
	assert_eq(DirAccess.copy_absolute(_dir().path_join(a), _dir().path_join(b)), OK)


func _mv(a: String, b: String) -> void:
	assert_eq(DirAccess.rename_absolute(_dir().path_join(a), _dir().path_join(b)), OK)


func _garble(nm: String) -> void:
	var f := FileAccess.open(_dir().path_join(nm), FileAccess.WRITE)
	f.store_buffer("not a save at all".to_utf8_buffer())


# --- Read-only proof ----------------------------------------------------------------------------

## Everything a scan must leave alone.
func _snapshot() -> Dictionary:
	var files := {}
	var root := SaveManager.root_dir()
	var dirs: Array = [root]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for sub: String in DirAccess.get_directories_at(d):
			dirs.append(d.path_join(sub))
		for f: String in DirAccess.get_files_at(d):
			var p := d.path_join(f)
			files[p] = [FileAccess.get_sha256(p), FileAccess.get_file_as_bytes(p).size(), FileAccess.get_modified_time(p)]
	var gs := {}
	for key: String in STATE:
		gs[key] = var_to_str(GameState.get(key))
	var has := []
	for s: int in 12:
		has.append(SaveManager.has_save(s))
	return {"files": files, "profile": var_to_str(CradleMode.profile), "locker": var_to_str(CradleMode.profile.get("locker")),
		"game": gs, "economy": var_to_str([Economy.planet, Economy.parts, Economy.upgrade_defs.size()]),
		"has_save": has, "slot": SaveManager.slot, "profile_slot": SaveManager.profile_slot,
		"world_preview": var_to_str(SaveManager.read_world(SaveManager.slot_path())),
		"summary": var_to_str(ProfileSlots.summary(1))}


## Scans twice (with the live profile, and from disk as a title would) and proves nothing moved.
func _scan() -> Dictionary:
	var before := _snapshot()
	var live := RC.scan(_dir(), CradleMode.profile)
	var cold := RC.scan(_dir())
	var after := _snapshot()
	for k: String in before:
		assert_eq(var_to_str(after[k]), var_to_str(before[k]), "scan left %s unchanged" % k)
	assert_eq(var_to_str(live["candidates"]), var_to_str(cold["candidates"]), "the live and cold scans agree")
	gut.p(RC.describe(live))
	return live


func _cand(r: Dictionary, slot: int) -> Dictionary:
	for c: Dictionary in r["candidates"]:
		if int(c["slot"]) == slot:
			return c
	return {}


func _group(r: Dictionary, pid: String) -> Dictionary:
	for g: Dictionary in r["planets"]:
		if g["planet"] == pid:
			return g
	return {}


func _offered(r: Dictionary) -> Array:
	return (r["candidates"] as Array).filter(func(c: Dictionary) -> bool: return c["status"] == "offer").map(
		func(c: Dictionary) -> int: return int(c["slot"]))


# --- Cases --------------------------------------------------------------------------------------

func test_an_intact_two_planet_profile_has_no_orphans() -> void:
	_two_planets()
	_relaunch()
	var r := _scan()
	assert_eq(r["listed"], [0, 1])
	assert_eq((r["candidates"] as Array).size(), 0)


## O012 root cause 1 on this base: profile.save gone, its backup good. The game lists Verdance only.
func test_a_lost_profile_file_offers_ochre_once_with_its_reasons() -> void:
	_two_planets()
	_rm("profile.save")
	_relaunch()
	assert_eq(CradleMode.worlds().size(), 1, "base forgets Ochre (O012)")
	var r := _scan()
	var c := _cand(r, 1)
	assert_eq(c.get("kind"), "unlisted")
	assert_eq(c.get("planet"), "ochre")
	assert_eq(c.get("status"), "offer")
	assert_eq(c.get("best_copy"), "slot_1.save")
	assert_eq(int(c["score"]), RC.W_PROFILE_COPY + RC.W_NEWEST_RECEIPT + RC.W_SELF_CLAIM + RC.W_MISSING_PLANET)
	assert_true(c["game_sees_save"], "slot_1.save itself is there; only the profile lost it")
	assert_eq(_offered(r), [1])
	assert_eq(_group(r, "ochre").get("decision"), "offer slot 1")


## O012 root cause 3: both profile copies gone. Only the Verdance checkpoint's receipt and
## the save's own arrival flag tie slot 1 to the campaign.
func test_both_profile_copies_lost_still_finds_ochre_through_the_verdance_receipt() -> void:
	_two_planets()
	_rm("profile.save")
	_rm("profile.save.bak")
	_relaunch()
	var r := _scan()
	var c := _cand(r, 1)
	assert_eq(c.get("status"), "offer")
	assert_eq(c.get("planet"), "ochre")
	assert_eq(int(c["score"]), RC.W_NEWEST_RECEIPT + RC.W_SELF_CLAIM)
	assert_eq(r["profile"]["copies"], [])


## O012 root cause 2: the profile lists slot 1, only slot_1.save.bak is left. has_save is false
## and must stay false: the scan only reports it.
func test_a_lone_backup_on_a_listed_slot_is_reported_without_changing_has_save() -> void:
	_two_planets()
	_rm("slot_1.save")
	_relaunch()
	assert_false(SaveManager.has_save(1))
	var r := _scan()
	var c := _cand(r, 1)
	assert_eq(c.get("kind"), "lone_backup")
	assert_eq(c.get("best_copy"), "slot_1.save.bak")
	assert_false(c["game_sees_save"])
	assert_eq(c.get("status"), "offer")
	assert_false(SaveManager.has_save(1), "still no save for the game")


## Two orphans claim Ochre with the same evidence. One of them is newer and longer played;
## the ranking must still report a tie and offer neither.
func test_two_orphans_claiming_ochre_with_equal_evidence_are_a_tie() -> void:
	_two_planets()
	_rm("profile.save")
	_rm("profile.save.bak")
	for ext: String in ["", ".bak"]:
		_mv("slot_1.save" + ext, "slot_5.save" + ext)
		_cp("slot_5.save" + ext, "slot_6.save" + ext)
	# slot 6: a newer checkpoint with more play time and more Cubes (fixture edit via write_dict).
	var d := SaveManager.read_dict(_dir().path_join("slot_6.save"))
	d["saved_unix"] = float(d["saved_unix"]) + 3600.0
	(d["stats"] as Dictionary)["time_played"] = 7200.0
	(d["currencies"] as Dictionary)["cubes"] = [9.0, 4.0]
	DirAccess.remove_absolute(_dir().path_join("slot_6.save.bak"))
	assert_true(SaveManager.write_dict(_dir().path_join("slot_6.save"), d))
	_relaunch()
	var r := _scan()
	assert_eq(_cand(r, 5).get("status"), "tie")
	assert_eq(_cand(r, 6).get("status"), "tie")
	assert_eq(_offered(r), [], "nothing is offered on a tie")
	var g := _group(r, "ochre")
	assert_eq(g.get("decision"), "tie")
	assert_eq(g.get("tied"), [5, 6])
	assert_eq(int(_cand(r, 6)["slot"]), int(r["candidates"][0]["slot"]), "the newer one is listed first, nothing more")


## Two orphans claim Ochre, but one is named by the Verdance checkpoint's receipt: it is offered,
## the copy is outranked (shown, never offered).
func test_a_receipt_link_outranks_a_bare_copy() -> void:
	_two_planets()
	_rm("profile.save")
	_rm("profile.save.bak")
	_cp("slot_1.save", "slot_5.save")
	_relaunch()
	var r := _scan()
	assert_eq(_cand(r, 1).get("status"), "offer")
	assert_eq(_cand(r, 5).get("status"), "outranked")
	assert_eq(_offered(r), [1])


## A copy of a listed planet is a conflict: adding it would make a second Ochre.
func test_a_second_copy_of_a_listed_planet_is_a_conflict() -> void:
	_two_planets()
	_cp("slot_1.save", "slot_4.save")
	_relaunch()
	var r := _scan()
	var c := _cand(r, 4)
	assert_eq(c.get("status"), "conflict")
	assert_eq(int(c.get("conflicts_with_slot", -1)), 1)
	assert_eq(_offered(r), [])


## The production duplication of O012: both profile copies lost, Continue, fly to Ochre. The game
## makes a second Ochre (slot 2) with a new arrival kit. The old Ochre (slot 1) is a conflict, not
## an offer. After losing the profile again, both Ochres are linked by the newest receipt: a tie.
func test_the_real_second_ochre_makes_the_old_one_a_conflict_then_never_a_silent_pick() -> void:
	_two_planets()
	_rm("profile.save")
	_rm("profile.save.bak")
	_relaunch()
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_true(SaveManager.load_game())
	assert_true(Homeward.travel_to_planet(1, null))
	assert_true(SaveManager.save_game(false))
	assert_eq(SaveManager.slot, 2, "base makes a second Ochre (O012)")
	_relaunch()
	var r := _scan()
	assert_eq(_cand(r, 1).get("status"), "conflict")
	assert_eq(_offered(r), [])
	# Lose the profile again: slots 1 and 2 both claim Ochre.
	_rm("profile.save")
	if FileAccess.file_exists(_dir().path_join("profile.save.bak")):
		_rm("profile.save.bak")
	_relaunch()
	r = _scan()
	var g := _group(r, "ochre")
	assert_eq(g.get("slots", []).size(), 2, "both Ochre slots are candidates")
	# The newest receipt (rev 6, written by the second Ochre) names slots 0, 1 and 2: it links
	# both Ochres equally. The stale Verdance checkpoint (rev 5, slots 0 and 1) must not decide.
	assert_eq(g.get("decision"), "tie")
	assert_eq(g.get("tied"), [1, 2])
	assert_eq(_offered(r), [])


func test_an_orphan_with_no_readable_copy_is_never_offered() -> void:
	_two_planets()
	_rm("profile.save")
	_rm("profile.save.bak")
	_garble("slot_1.save")
	_garble("slot_1.save.bak")
	_relaunch()
	var r := _scan()
	assert_eq(_cand(r, 1).get("status"), "unreadable")
	assert_eq(_offered(r), [])


## A wrong-typed profile (O012 root cause 1, second form) must not make the scanner fail, and the
## older profile copy still names slot 1.
func test_a_wrong_typed_profile_is_scanned_without_a_script_error() -> void:
	_two_planets()
	var f := FileAccess.open_compressed(_dir().path_join("profile.save"), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_string(JSON.stringify({"version": 1, "worlds": 3, "current": "x"}))
	f = null
	CradleMode.profile = CradleMode.default_profile()  # what the base ends with after its script error
	var before := _snapshot()
	var r := RC.scan(_dir())
	assert_eq(var_to_str(_snapshot()), var_to_str(before))
	assert_eq(_cand(r, 1).get("status"), "offer")
	assert_eq(_cand(r, 1).get("planet"), "ochre")
	assert_false((r["profile"]["copies"][0] as Dictionary)["well_formed"])


## Gear never moves: after scanning every case above, the locker, Heirlooms and Parts are the
## fixture's. (Each case already compares the whole state; this checks the values by name.)
func test_scanning_never_imports_parts_heirlooms_or_locker() -> void:
	_two_planets()
	_rm("profile.save")
	_relaunch()
	var parts := GameState.get_currency("parts").to_float()
	var locker := var_to_str(CradleMode.profile.get("locker"))
	var heir := var_to_str(CradleMode.profile.get("heirlooms"))
	var receipt := var_to_str(CradleMode.profile.get(CradleMode.CampaignParts.KEY))
	for i: int in 3:
		RC.scan(_dir(), CradleMode.profile)
	assert_eq(GameState.get_currency("parts").to_float(), parts)
	assert_eq(var_to_str(CradleMode.profile.get("locker")), locker)
	assert_eq(var_to_str(CradleMode.profile.get("heirlooms")), heir)
	assert_eq(var_to_str(CradleMode.profile.get(CradleMode.CampaignParts.KEY)), receipt)
	assert_eq(CradleMode.worlds().size(), 1, "the world list is not repaired by a scan")
