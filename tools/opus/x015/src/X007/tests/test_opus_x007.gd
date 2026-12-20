extends GutTest
## X007 · One settlement-receipt rule for the rollback duplication family (O169, O114, O135, O231,
## O029 F2). Every repro here pays exactly once with the diff in docs/opus/X007.md applied, and
## saves without receipt data load as before. On base 6762a034 (diff not applied) the repro tests
## fail: that is the base column of the report's table.
##
## Real code: SaveManager.save_game/load_game (.bak fallback), CradleMode profile files,
## Homeward.buy_drive/_pay_drive, SteamCloud.sync_dir (per-file newest wins) with a fake cloud
## (O114's), RemoteProgress.add_away/landing_claim, the scrap beetle's _impact/claim on O231's
## headless globe, CampaignParts receipts. Isolated save folders under the run's XDG dir.

const Settlement := preload("res://systems/opus/x007/settlement.gd")  # the same file as systems/settlement.gd of the diff
const Beetles := preload("res://planet/sites/scrap_beetles.gd")
const Parts := preload("res://systems/campaign_parts.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const DT := 1.0 / 60.0
const CUBES0: float = 2000000.0
const PARTS0: float = 400.0
const B_GAIN: float = 500000.0
const A_GAIN: float = 10000.0


class FakeCloud:
	extends Object
	var files: Dictionary = {}
	func isCloudEnabledForAccount() -> bool: return true
	func isCloudEnabledForApp() -> bool: return true
	func fileWrite(n: String, data: PackedByteArray, _size: int = 0) -> bool:
		files[n] = data
		return true
	func fileRead(n: String, _size: int) -> Dictionary: return {"ret": files.has(n), "buf": files.get(n, PackedByteArray())}
	func fileExists(n: String) -> bool: return files.has(n)
	func getFileSize(n: String) -> int: return (files.get(n, PackedByteArray()) as PackedByteArray).size()
	func fileDelete(n: String) -> bool: return files.erase(n)
	func getFileCount() -> int: return files.size()
	func getFileNameAndSize(i: int) -> Dictionary: return {"name": files.keys()[i], "size": 0}


class Slice extends Node3D:
	var hud = null
	func any_modal_open() -> bool:
		return false


var _prev: Array
var _dirs: Array[String] = []
var _cloud: FakeCloud
var _prefix: String = SteamCloud.profile_prefix(1, true)


func before_each() -> void:
	SaveManager.finish_write()
	var st := {}
	for key: String in STATE:
		st[key] = GameState.get(key)
	_prev = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile, CradleMode.persist,
		CradleMode.path_override, Loader.active, Homeward.hud_override, st, SaveManager.enabled, Economy.planet["name"]]
	SteamService.detach()
	_cloud = FakeCloud.new()


func after_each() -> void:
	SaveManager.finish_write()
	for d: String in _dirs:
		SaveManager.dev_dir = d
		_wipe(SaveManager.root_dir())
	_dirs.clear()
	SaveManager.dev_dir = _prev[0]
	SaveManager.profile_slot = _prev[1]
	SaveManager.slot = _prev[2]
	CradleMode.profile = _prev[3]
	CradleMode.persist = _prev[4]
	CradleMode.path_override = _prev[5]
	Loader.active = _prev[6]
	Homeward.hud_override = _prev[7]
	for key: String in STATE:
		GameState.set(key, _prev[8][key])
	SaveManager.enabled = _prev[9]
	Economy.planet["name"] = _prev[10]
	Research.reload()
	_cloud.free()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## Switch the process to an isolated save tree `tag` (profile 1, slot 0).
func _use(tag: String) -> void:
	var d := "test_opus_x007_%s_%d" % [tag, OS.get_process_id()]
	if d not in _dirs:
		_dirs.append(d)
	SaveManager.dev_dir = d
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.persist = true
	CradleMode.path_override = ""
	Loader.active = false


func _fresh(tag: String) -> void:
	_use(tag)
	_wipe(SaveManager.root_dir())
	_use(tag)
	GameState._income_log = []
	GameState._crew_sales = []
	CradleMode.reload_for_profile()
	GameState.new_game()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _damage_slot() -> void:
	var f := FileAccess.open(SaveManager.slot_path(), FileAccess.WRITE)
	f.store_string("not a save")
	f = null


# --- O135: world .bak older than a drive payment -------------------------------------------------

func test_o135_world_backup_after_a_drive_payment_charges_once() -> void:
	_fresh("o135")
	Homeward.hud_override = Homeward.leave_pct(0)
	var cost: Dictionary = Homeward.next_drive()["cost"]
	GameState.add_currency("cubes", BigNum.from_float(float(cost.cubes) + 100.0))
	GameState.add_currency("parts", BigNum.from_float(float(cost.parts) + 7.0))
	assert_eq(Homeward.drive_blocker(), "")
	assert_true(SaveManager.save_game(false), "an ordinary autosave before the purchase")
	assert_true(Homeward.buy_drive())
	assert_eq([_cubes(), _parts()], [100.0, 7.0], "paid")
	_damage_slot()
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.load_game(), "the backup (before the payment) loads")
	gut.p("[x007] O135: after the .bak loads: drive %d cubes %.0f parts %.0f" % [Homeward.drive(), _cubes(), _parts()])
	assert_eq(Homeward.drive(), 5, "the profile keeps the drive")
	assert_eq([_cubes(), _parts()], [100.0, 7.0], "and the older world pays its price exactly once")
	assert_eq(int(GameState.stats.get("drive_tier", 0)), 5)
	# Idempotent: the next save and load do not charge again.
	assert_true(SaveManager.save_game(false))
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_eq([_cubes(), _parts(), float(Homeward.drive())], [100.0, 7.0, 5.0], "a second load settles nothing")


# --- O114: Steam Cloud per-file newest-wins mixes two machines --------------------------------------

func _dir(m: String) -> String:
	_use("o114" + m)
	return SaveManager.save_dir()


func _restamp(path: String, t: float) -> void:
	var d: Dictionary = SaveManager.read_dict(path)
	assert_false(d.is_empty(), "restamp " + path)
	d["saved_unix"] = t
	assert_true(SaveManager.write_dict(path, d))
	DirAccess.remove_absolute(path + SaveManager.BACKUP_EXT)


func _continue(m: String) -> void:
	_use("o114" + m)
	CradleMode.load_profile()
	CradleMode.apply_current()
	assert_true(SaveManager.load_game(), "Continue on " + m)


func _snapshot() -> Dictionary:
	return {"drive": Homeward.drive(), "cubes": _cubes(), "parts": _parts(), "paid": GameState.flags.get("drive_payment") != null}


func _push_all(m: String) -> void:
	var c := SteamCloud.new(_cloud)
	for f: String in DirAccess.get_files_at(_dir(m)):
		if f.ends_with(".save"):
			assert_true(c.push(_dir(m).path_join(f), _prefix + f), "push " + f)


## O114's timeline: t=100 ancestor on both machines, A buys Mk V (t=200) and plays on (t=300),
## B offline plays on from the ancestor (slot at b_slot_t, optional rename at b_rename_t).
func _diverge(b_slot_t: float = 400.0, b_rename_t: float = -1.0) -> void:
	for m: String in ["A", "B"]:
		_wipe(_dir(m))
	_use("o114A")
	CradleMode.profile = CradleMode.from_dict({})  # a brand-new profile, as load_profile makes it
	CradleMode.apply_current()
	GameState.from_dict({})
	GameState.currencies["cubes"] = BigNum.from_float(CUBES0)
	GameState.currencies["parts"] = BigNum.from_float(PARTS0)
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	var da: String = _dir("A")
	for f: String in ["slot_0.save", "profile.save"]:
		_restamp(da.path_join(f), 100.0)
	var db: String = _dir("B")
	DirAccess.make_dir_recursive_absolute(db)
	for f: String in ["slot_0.save", "profile.save"]:
		assert_eq(DirAccess.copy_absolute(da.path_join(f), db.path_join(f)), OK)
	_push_all("A")
	_continue("A")
	var nd: Dictionary = Homeward.next_drive()
	assert_eq(int(nd.get("tier", 0)), 5)
	assert_true(Homeward._pay_drive(5, nd["cost"]), "A pays for the drive")
	Homeward.state()["drive"] = 5
	Homeward.save()
	for f: String in ["slot_0.save", "profile.save"]:
		_restamp(da.path_join(f), 200.0)
	_continue("A")
	GameState.add_currency("cubes", BigNum.from_float(A_GAIN))
	assert_true(SaveManager.save_game(false))
	_restamp(da.path_join("slot_0.save"), 300.0)
	_push_all("A")
	_continue("B")
	GameState.add_currency("cubes", BigNum.from_float(B_GAIN))
	assert_true(SaveManager.save_game(false))
	_restamp(db.path_join("slot_0.save"), b_slot_t)
	if b_rename_t > 0.0:
		_continue("B")
		assert_true(ProfileSlots.rename(1, "Offline PC"))
		_restamp(db.path_join("profile.save"), b_rename_t)


func test_o114_cloud_mix_pays_the_drive_once() -> void:
	_diverge()
	var res: Dictionary = SteamCloud.new(_cloud).sync_dir(_dir("B"), _prefix)
	assert_eq(res.get("profile.save"), "cloud", "A's profile (t=200) beats B's ancestor copy")
	assert_eq(res.get("slot_0.save"), "local", "B's slot (t=400) beats A's (t=300)")
	_continue("B")
	var b := _snapshot()
	gut.p("[x007] O114 B after per-file sync + Continue: %s" % str(b))
	# Base: drive 5, cubes 2,500,000, parts 400, paid false (the drive was never paid in this world).
	assert_eq(int(b["drive"]), 5)
	assert_true(bool(b["paid"]), "the world that owns the drive has paid for it")
	assert_almost_eq(float(b["cubes"]), CUBES0 + B_GAIN - 1200000.0, 0.5, "B's play kept, the drive paid once")
	assert_almost_eq(float(b["parts"]), PARTS0 - 300.0, 0.5)
	assert_true(SaveManager.save_game(false))
	_push_all("B")
	SteamCloud.new(_cloud).sync_dir(_dir("A"), _prefix)
	_continue("A")
	var a := _snapshot()
	gut.p("[x007] O114 A after its next sync: %s" % str(a))
	assert_eq(a, b, "both machines agree, paid once")


func test_o114_mirror_keeps_the_paid_drive() -> void:
	_diverge(250.0, 450.0)
	var res: Dictionary = SteamCloud.new(_cloud).sync_dir(_dir("B"), _prefix)
	assert_eq(res.get("profile.save"), "local")
	assert_eq(res.get("slot_0.save"), "cloud")
	_continue("B")
	var b := _snapshot()
	gut.p("[x007] O114 mirror B: %s" % str(b))
	# Base: drive 0 with the world paid (the purchase is lost).
	assert_true(bool(b["paid"]))
	assert_eq(int(b["drive"]), 5, "the paid world's receipt gives the profile its drive back")
	assert_almost_eq(float(b["cubes"]), CUBES0 - 1200000.0 + A_GAIN, 0.5, "charged once (A's payment), never again")
	assert_true(CradleMode.save_profile())
	CradleMode.load_profile()
	assert_eq(Homeward.drive(), 5, "its next write publishes it")


# --- O231: beetle Parts in the shared wallet, beetle flag in a world that fell back to .bak --------

var bugs: Node3D
var globe: OrbitPlanet


func _beetle_world() -> int:
	bugs = Beetles.new()
	add_child_autofree(bugs)
	bugs.set_physics_process(false)
	bugs.lumi = Patch.new()
	add_child_autofree(bugs.lumi)
	bugs.lumi.set_physics_process(false)
	bugs.sites = autofree(OrbitSites.new())
	bugs.sites.sm = autofree(SiteManager.new())
	var so: SliceOrbit = autofree(SliceOrbit.new())
	bugs.sites.so = so
	so.w = Slice.new()
	add_child_autofree(so.w)
	so.cam = SphereCam.new()
	add_child_autofree(so.cam)
	so.cam.set_process(false)
	so.cam.set_physics_process(false)
	so.cam.view = "follow"
	globe = autofree(OrbitPlanet.new())
	so.globe = globe
	globe.grid = SphereGrid.for_freq(16)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.terrain = SphereTerrain.new(globe.grid)
	var yard := globe.terrain.ground(globe.grid.centers[0])
	bugs.sites.sm.sites.append({"transform": Transform3D(Basis.IDENTITY, yard)})
	for i: int in range(0, globe.grid.cell_count(), 31):
		bugs.lumi.global_position = globe.terrain.ground(globe.grid.centers[i])
		bugs._find()
		if bugs.cell >= 0:
			bugs.lumi.global_position = bugs.global_position + bugs.global_basis.z * 8.0
			return bugs.cell
	return -1


## Would the production `_find` show a beetle on exactly `c` (O231's helper)?
func _respawn_at(c: int) -> int:
	bugs._clear()
	bugs.lumi.global_position = globe.terrain.ground(globe.grid.centers[c])
	var hidden: Array[String] = []
	for i: int in 12:
		bugs._find()
		if bugs.cell < 0 or bugs.cell == c:
			break
		var k := "scrap_beetle_%d" % bugs.cell
		hidden.append(k)
		GameState.flags[k] = true
		bugs._clear()
	for k: String in hidden:
		GameState.flags.erase(k)
	var found: int = bugs.cell
	bugs._clear()
	return c if found == c else -1


func _kill() -> void:
	for hit: int in 2:
		bugs._from = bugs.lumi.global_position
		bugs._flight = 0.0
		bugs._tin.show()
		for i: int in 120:
			if bugs._flight < 0.0:
				break
			bugs._physics_process(DT)


func test_o231_beetle_after_world_backup_pays_once() -> void:
	_fresh("o231")
	GameState.add_currency("parts", BigNum.from_float(20.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	CradleMode.reload_for_profile()
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	assert_true(Parts._active(), "fixture: shared campaign Parts are active on Verdance")
	var cell := _beetle_world()
	assert_gte(cell, 0, "fixture: a real beetle cell")
	assert_true(SaveManager.save_game(false))  # checkpoint A (no kill)
	var p0 := _parts()
	_kill()
	assert_eq(_parts() - p0, float(Beetles.REWARD), "one kill, one reward")
	assert_true(SaveManager.save_game(false))  # checkpoint B: world flag + profile receipt
	_damage_slot()
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.load_game(), "the world falls back to checkpoint A")
	gut.p("[x007] O231: after .bak: flag=%s parts=%.0f (A %.0f, B %.0f)" % [GameState.flags.has("scrap_beetle_%d" % cell), _parts(), p0, p0 + 5.0])
	assert_eq(_parts(), p0 + Beetles.REWARD, "the newer wallet (with the reward) is restored")
	assert_true(GameState.flags.has("scrap_beetle_%d" % cell), "and the beetle it paid for stays cleared")
	assert_eq(_respawn_at(cell), -1, "the paid beetle never respawns")  # base: it respawns and pays 5 again


func test_o231_one_shot_not_in_the_published_wallet_is_not_marked() -> void:
	# The kill happened after the last published receipt and the newest world file is lost too:
	# neither file has the Parts, so the beetle must come back (paid once, by the next kill).
	_fresh("o231b")
	GameState.add_currency("parts", BigNum.from_float(20.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	CradleMode.reload_for_profile()
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	var cell := _beetle_world()
	assert_true(SaveManager.save_game(false))
	var p0 := _parts()
	_kill()
	assert_true(CradleMode.save_profile(), "a profile event writes the receipt book, not the wallet")
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_eq(_parts(), p0, "no published wallet holds the reward")
	assert_false(GameState.flags.has("scrap_beetle_%d" % cell), "so the beetle is not marked as paid")
	assert_eq(_respawn_at(cell), cell)


## landing_claim with the world's paid-up-to mark when the build has it (the diff), else base's call.
func _claim(w: Dictionary, saved_id: int) -> Dictionary:
	var s: Script = load("res://systems/remote_progress.gd")
	for m: Dictionary in s.get_script_method_list():
		if m["name"] == "landing_claim" and (m["args"] as Array).size() >= 3:
			return s.call("landing_claim", w, saved_id, Settlement.land_paid_upto())
	return s.call("landing_claim", w, saved_id)


# --- O169: away seconds, profile rolled back under a world that already paid -----------------------

func test_o169_rolled_back_profile_record_pays_nothing_twice() -> void:
	GameState.flags = {}
	var w := {"slot": 1}
	RemoteProgress.add_away(w, 300.0)
	var departure := w.duplicate(true)  # the profile copy written on departure (its .bak / a cloud copy)
	var claim := _claim(w, 0)
	assert_eq(float(claim.get("seconds", 0.0)), 300.0)
	Settlement.land_record(float(claim.get("upto", 0.0)))
	GameState.flags["landing_claim_id"] = claim["id"]
	# The world saved the payout; the profile comes back as its departure copy.
	var again := _claim(departure, int(GameState.flags["landing_claim_id"]))
	assert_true(again.is_empty(), "base pays the 300 s stay again (claim id 2, 300 s)")
	# New play after the rollback is still paid.
	RemoteProgress.add_away(departure, 200.0)
	var next := _claim(departure, 1)
	assert_eq(float(next.get("seconds", 0.0)), 200.0, "seconds played after the paid mark")


# --- Legacy: no receipt data anywhere ----------------------------------------------------------------

func test_legacy_saves_load_unchanged() -> void:
	_fresh("legacy")
	CradleMode.profile.erase(Settlement.KEY)  # as base 6762a034 writes a profile: no receipt book
	# A world and a profile written by base 6762a034: drive bought (token in the world, tier in the
	# profile), a stay owed on a record without away_total_s, no "settled" book anywhere.
	GameState.currencies["cubes"] = BigNum.from_float(1234.0)
	GameState.currencies["parts"] = BigNum.from_float(56.0)
	GameState.flags["drive_payment"] = "0123456789abcdef0123456789abcdef"
	GameState.flags["landing_claim_id"] = 3
	GameState.stats["drive_tier"] = 5.0
	var world := GameState.to_dict()
	assert_false(world["flags"].has(Settlement.KEY))
	DirAccess.make_dir_recursive_absolute(SaveManager.slot_path().get_base_dir())
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), world))
	Homeward.state()["drive"] = 5
	(CradleMode.worlds()[0] as Dictionary)["away_s"] = 400.0
	assert_true(CradleMode.save_profile())
	var raw_profile := SaveManager.read_save(CradleMode.profile_path())
	assert_false(raw_profile.has(Settlement.KEY))
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_eq(Settlement.reconcile(world), [], "nothing to settle without receipts")
	assert_false(CradleMode.profile.has(Settlement.KEY), "a legacy profile gets no book from loading")
	assert_false(GameState.flags.has(Settlement.KEY), "nor the world")
	assert_eq([_cubes(), _parts(), float(Homeward.drive())], [1234.0, 56.0, 5.0])
	var expect := GameState.to_dict()
	# Base load_game's body without the reconcile step, on the same file.
	GameState.new_game()
	var disk := SaveManager.read_dict(SaveManager.slot_path())
	GameState.from_dict(SaveManager.migrate(disk))
	CradleMode.CampaignParts.restore(disk)
	Pace.sync_flags()
	var plain := GameState.to_dict()
	for k: String in ["currencies", "flags", "stats", "upgrades"]:
		assert_eq(expect[k], plain[k], "load_game == plain from_dict for " + k)
	# The legacy stay is paid exactly as base computes it: the record has no away_total_s.
	var rec: Dictionary = CradleMode.current_world()
	assert_eq(_claim(rec, 3), {"id": 4, "seconds": 400.0, "boost": 0.0})
	# A legacy world fallback under a legacy profile keeps base behaviour (no receipt, no charge).
	GameState.currencies["cubes"] = BigNum.from_float(9.0)
	GameState.flags.erase("drive_payment")
	GameState.stats.erase("drive_tier")
	assert_eq(Settlement.reconcile({}), [], "legacy: no receipt, nothing settled")
	assert_eq(_cubes(), 9.0)
