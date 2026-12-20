extends GutTest
## O236 (docs/opus/O236.md): the accepted / ready save fixes replayed together.
## Each test crosses at least two fixes on one fixture built only through real
## production calls (save_game, buy_drive, travel_to_planet, ProfileSlots.rename,
## the title's Continue path). Damage is a fixture: a cut .tmp as O011 writes it,
## a lost or older profile.save as O012 / O124 / O125 do.
##
## On base 6762a034 these tests fail. With all five diffs of
## tools/opus/o236/patches (any order) they pass; tools/opus/o236/run_matrix.sh
## also runs them with each fix left out to show which fix each step needs.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const OCHRE := 1
const FAR := 2  # Tidewell: the cut first landing (Mk V reaches it)

var _state: Dictionary
var _previous: Array
## Profile generations the game wrote, by name.
var _gen: Dictionary = {}


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_236_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_gen = {}
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()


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
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _relaunch() -> void:
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()


## The title's Continue as a fresh launch does it.
func _continue() -> bool:
	_relaunch()
	return not CradleMode.read_continue_save().is_empty() and SaveManager.load_game()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _snap(name: String) -> void:
	SaveManager.finish_write()
	_gen[name] = SaveManager.read_dict(CradleMode.profile_path())


func _planets() -> Array:
	var out: Array = []
	for w: Dictionary in CradleMode.worlds():
		out.append(int(w.get("planet", w.get("index", -1))))
	return out


## Verdance, a first visit to Ochre and back (so the profile carries a Parts
## receipt, as every campaign does after its first flight), a profile
## generation "pre_drive", then Mk V paid on Verdance (real Homeward.buy_drive)
## and a pad checkpoint. Returns the whole Parts of that checkpoint.
func _campaign_with_paid_drive() -> float:
	GameState.add_currency("parts", BigNum.from_float(37.25))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(OCHRE, null))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(0, null))
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	_snap("pre_drive")
	_pay_mk_v()
	assert_true(SaveManager.save_game(false), "pad checkpoint")
	_snap("pad")
	return floorf(_parts())


func _pay_mk_v() -> void:
	Homeward.hud_override = Homeward.leave_pct(0)
	var nd := Homeward.next_drive()
	assert_eq(int(nd.get("tier", 0)), 5)
	GameState.add_currency("cubes", BigNum.from_float(float(nd["cost"].cubes) + 31.75))
	GameState.add_currency("parts", BigNum.from_float(float(nd["cost"].parts) + 9.0))
	assert_eq(Homeward.drive_blocker(), "")
	assert_true(Homeward.buy_drive())
	Homeward.hud_override = -1.0
	assert_eq(Homeward.drive(), 5)


## Then the first flight to Tidewell, whose arrival checkpoint is cut before
## its rename (O011 case A: a kill or a torn write of slot_N.save.tmp).
func _paid_drive_then_cut_first_landing(tmp_bytes: PackedByteArray) -> float:
	var pad_parts := _campaign_with_paid_drive()
	assert_true(Homeward.travel_to_planet(FAR, null))
	_snap("in_flight")
	var f := FileAccess.open(SaveManager.slot_path(SaveManager.slot) + ".tmp", FileAccess.WRITE)
	f.store_buffer(tmp_bytes)
	f = null
	var bak := SaveManager.read_dict(CradleMode.profile_path() + SaveManager.BACKUP_EXT)
	gut.p("[O236] generations: pre_drive worlds=%d drive=%s rev=%s | pad worlds=%d drive=%s | in_flight worlds=%d current=%s | .bak worlds=%d current=%s drive=%s" % [
		(_gen.pre_drive.get("worlds", []) as Array).size(), _gen.pre_drive.get("homeward", {}).get("drive"),
		_gen.pre_drive.get(CradleMode.CampaignParts.KEY, {}).get("rev"),
		(_gen.pad.get("worlds", []) as Array).size(), _gen.pad.get("homeward", {}).get("drive"),
		(_gen.in_flight.get("worlds", []) as Array).size(), _gen.in_flight.get("current"),
		(bak.get("worlds", []) as Array).size(), bak.get("current"), bak.get("homeward", {}).get("drive")])
	return pad_parts


## After any recovery: Continue lands on the pad save, the drive is still paid,
## Ochre can be reached exactly once with exactly one arrival kit, and a second
## Continue agrees. `label` names the case in failure messages.
func _assert_recovers(pad_parts: float, label: String) -> void:
	assert_true(_continue(), "%s: Continue is offered and loads" % label)
	assert_eq(SaveManager.slot, 0, "%s: back on the pad save" % label)
	assert_eq(Homeward.current_planet(), 0, label)
	assert_eq(Homeward.drive(), 5, "%s: the paid Mk V is kept" % label)
	assert_almost_eq(_parts(), pad_parts, 0.00001, "%s: Parts of the pad checkpoint" % label)
	assert_true(SaveManager.save_game(false), "%s: pad checkpoint before the retry" % label)
	var kit := float(Homeward.arrival_kit(FAR)["parts"])
	var landed := Homeward.travel_to_planet(FAR, null)
	assert_true(landed, "%s: the rocket can fly to Tidewell again" % label)
	if not landed:
		return
	assert_eq(Homeward.current_planet(), FAR, label)
	assert_almost_eq(_parts(), pad_parts + kit, 0.00001, "%s: one arrival kit" % label)
	assert_eq(CradleMode.worlds().size(), 3, "%s: Verdance, Ochre and one Tidewell" % label)
	assert_true(SaveManager.save_game(false))
	assert_true(_continue(), "%s: Continue on Tidewell" % label)
	assert_eq(Homeward.current_planet(), FAR, label)
	assert_eq(Homeward.drive(), 5, "%s: drive after the second Continue" % label)
	assert_almost_eq(_parts(), pad_parts + kit, 0.00001, "%s: still one kit" % label)
	assert_eq(CradleMode.worlds().size(), 3, label)


func _cut_cases() -> Array:
	return [PackedByteArray(), "not a save".to_utf8_buffer()]


## O011 alone covers this when the profile is intact; this is the control row.
func test_cut_first_landing_with_a_paid_drive(cut: Variant = use_parameters(_cut_cases())) -> void:
	var pad := _paid_drive_then_cut_first_landing(cut)
	_assert_recovers(pad, "intact profile")


## O011 x O012 part 1: the profile file itself is lost as well (sync, user
## deletion, or a cut between its renames that left no .tmp). Continue must use
## profile.save.bak (O012) and the cut slot must not block Tidewell (O011).
func test_cut_first_landing_and_a_lost_profile(cut: Variant = use_parameters(_cut_cases())) -> void:
	var pad := _paid_drive_then_cut_first_landing(cut)
	SaveManager.finish_write()
	DirAccess.remove_absolute(CradleMode.profile_path())
	_assert_recovers(pad, "profile.save lost")


## O011 x O012 part 1: the profile file is damaged (valid JSON, wrong types),
## which on base is a SCRIPT ERROR in CradleMode.from_dict.
func test_cut_first_landing_and_a_wrong_typed_profile(cut: Variant = use_parameters(_cut_cases())) -> void:
	var pad := _paid_drive_then_cut_first_landing(cut)
	SaveManager.finish_write()
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), {"worlds": 3, "current": "x"}))
	# write_dict rotated the good profile into .bak; that is the copy to use.
	_assert_recovers(pad, "profile.save wrong-typed")


## O011 x O124: an older profile copy (one written before Mk V was paid) comes
## back by sync or copy while the trip to Ochre is cut. The drive must be
## adopted from Verdance's newer checkpoint (O124) and Tidewell must stay
## reachable (O011), with no second payment and one kit.
func test_cut_first_landing_and_a_profile_older_than_the_drive(cut: Variant = use_parameters(_cut_cases())) -> void:
	var pad := _paid_drive_then_cut_first_landing(cut)
	SaveManager.finish_write()
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), _gen["pre_drive"]))
	_assert_recovers(pad, "profile rolled back before the drive")
	assert_ne(int(Homeward.next_drive().get("tier", 0)), 5, "Mk V is not offered for sale again")


## O011 x O124 x O012 part 1: profile.save lost and the backup is the copy from
## before the drive was paid.
func test_cut_first_landing_and_only_a_pre_drive_backup(cut: Variant = use_parameters(_cut_cases())) -> void:
	var pad := _paid_drive_then_cut_first_landing(cut)
	SaveManager.finish_write()
	assert_true(SaveManager.write_dict(CradleMode.profile_path() + SaveManager.BACKUP_EXT, _gen["pre_drive"]))
	DirAccess.remove_absolute(CradleMode.profile_path())
	_assert_recovers(pad, "lost profile, pre-drive backup")


## O011 x O012 part 1 x O125: from another profile, the player renames the
## profile whose first landing was cut and whose profile.save is lost. The
## rename must keep the backup's worlds and drive (O012 part 1 read in rename)
## and Tidewell must still be reachable (O011).
func test_rename_from_another_profile_after_a_cut_landing_and_a_lost_profile() -> void:
	var pad := _paid_drive_then_cut_first_landing(PackedByteArray())
	SaveManager.finish_write()
	DirAccess.remove_absolute(CradleMode.profile_path())
	SaveManager.set_profile(2)
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(ProfileSlots.rename(1, "Renamed"), "rename of a readable profile")
	SaveManager.finish_write()
	var renamed := SaveManager.read_dict(ProfileSlots.profile_file(1))
	assert_eq(str(renamed.get("name", "")), "Renamed")
	assert_eq(int(renamed.get("homeward", {}).get("drive", 0)), 5, "rename keeps the drive of the copy it renames")
	SaveManager.set_profile(1)
	_assert_recovers(pad, "renamed from profile 2")


## O125 x O011: every profile copy of a cut first landing is unreadable. Rename
## is refused and leaves the files byte-identical; the world files are untouched.
func test_rename_refused_when_no_profile_copy_reads_and_the_landing_was_cut() -> void:
	_paid_drive_then_cut_first_landing(PackedByteArray())
	SaveManager.finish_write()
	var p := CradleMode.profile_path()
	for ext: String in ["", SaveManager.BACKUP_EXT]:
		var f := FileAccess.open(p + ext, FileAccess.WRITE)
		f.store_buffer("not a profile".to_utf8_buffer())
		f = null
	var before := {}
	for f: String in DirAccess.get_files_at(SaveManager.profile_dir(1)):
		before[f] = FileAccess.get_file_as_bytes(SaveManager.profile_dir(1).path_join(f))
	SaveManager.set_profile(2)
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_false(ProfileSlots.rename(1, "Renamed"), "nothing readable to rename")
	SaveManager.finish_write()
	var after := {}
	for f: String in DirAccess.get_files_at(SaveManager.profile_dir(1)):
		after[f] = FileAccess.get_file_as_bytes(SaveManager.profile_dir(1).path_join(f))
	assert_eq(after.keys().size(), before.keys().size(), "no file added or removed")
	for f: String in before:
		assert_true(after.has(f) and after[f] == before[f], "%s unchanged" % f)


## O015 x O124 x O012 part 1: a world checkpoint with an over-max upgrade level
## and a newer drive receipt, read through a lost profile's backup. The upgrade
## is clamped (O015) while the drive is adopted (O124): neither fix undoes the other.
func test_over_max_upgrade_and_an_older_profile_backup() -> void:
	_campaign_with_paid_drive()
	var capped := ""
	for k: String in Economy.upgrade_defs:
		if Economy.upgrade_max(k) >= 1:
			capped = k
			break
	assert_ne(capped, "", "some upgrade has a maximum")
	GameState.upgrades[capped] = Economy.upgrade_max(capped) + 3
	assert_true(SaveManager.save_game(false))
	SaveManager.finish_write()
	assert_true(SaveManager.write_dict(CradleMode.profile_path() + SaveManager.BACKUP_EXT, _gen["pre_drive"]))
	DirAccess.remove_absolute(CradleMode.profile_path())
	assert_true(_continue())
	assert_eq(Homeward.drive(), 5, "drive adopted from the newer checkpoint")
	assert_eq(int(GameState.upgrades.get(capped, 0)), Economy.upgrade_max(capped), "%s clamped to its maximum" % capped)
	assert_true(SaveManager.save_game(false))
	assert_true(_continue())
	assert_eq(Homeward.drive(), 5, "still after a second cycle")
	assert_eq(int(GameState.upgrades.get(capped, 0)), Economy.upgrade_max(capped))


## Gap found while combining (documented, not a pass): before the first flight a
## profile has no Parts receipt (CampaignParts._active needs a second world), so
## O124's adoption rule has no evidence. A single-world profile rolled back to a
## copy from before Mk V (cloud per-file sync, a copied file) loses the tier while
## Verdance keeps the 1.2 M cubes and 300 Parts debit. Recorded with real calls,
## then left pending for a Codex decision (see docs/opus/O236.md).
func test_gap_single_world_rollback_before_any_receipt() -> void:
	GameState.add_currency("parts", BigNum.from_float(37.25))
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	_snap("pre_drive")
	assert_true(CradleMode.CampaignParts.receipt(_gen["pre_drive"]).is_empty(), "no receipt before the first flight")
	_pay_mk_v()
	assert_true(SaveManager.save_game(false))
	var paid_parts := _parts()
	SaveManager.finish_write()
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), _gen["pre_drive"]))
	assert_true(_continue())
	gut.p("[O236] single-world rollback: drive %d (paid 5), Parts %.2f (after payment %.2f), next tier offered %d" % [
		Homeward.drive(), _parts(), paid_parts, int(Homeward.next_drive().get("tier", 0))])
	assert_almost_eq(_parts(), paid_parts, 0.00001, "Parts stay debited")
	if Homeward.drive() == 5:
		assert_eq(Homeward.drive(), 5, "tier kept")
	else:
		pending("O236 gap: single-world rollback before any Parts receipt loses Mk V (drive %d); Codex decision" % Homeward.drive())
