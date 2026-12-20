extends GutTest
## O113 · Optional platform services unavailable during initialisation, unlock and shutdown.
## Real SteamService / SteamCloud / SaveManager / Achievements calls against local fake Steam
## singletons (no network, no Steam client). Every save lives under SaveManager.dev_dir "o113_test"
## (user://saves_o113_test*) inside the isolated XDG_DATA_HOME.

const DEV: String = "o113_test"
const ACH: String = "first_scoop"


## A GodotSteam stand-in whose failures are switchable. Counts every call after init.
class Fake:
	extends Object
	var running: bool = true
	var init_status: int = 0  # steamInitEx "status": 0 ok, 1 failed generic, 2 no client, 3 version mismatch
	var dead: bool = false  # the client went away mid-session: every call fails
	var calls_fail: bool = false  # Steam up, but user-stats / cloud writes are refused
	var cloud_on: bool = false
	var read_fails: bool = false  # cloud lists the file, the download fails (offline / not synced yet)
	var achievements: Dictionary = {}
	var stats: Dictionary = {}
	var stored: int = 0
	var files: Dictionary = {}
	var calls: int = 0

	func isSteamRunning() -> bool: return running and not dead
	func steamInitEx(_app_id: int, _embed: bool) -> Dictionary:
		return {"status": init_status, "verbal": ["ok", "generic failure", "no Steam client", "version mismatch"][clampi(init_status, 0, 3)]}
	func run_callbacks() -> void: calls += 1
	func setAchievement(n: String) -> bool:
		calls += 1
		if dead or calls_fail:
			return false
		achievements[n] = true
		return true
	func getAchievement(n: String) -> Dictionary:
		calls += 1
		return {"ret": not dead, "achieved": achievements.has(n) and not dead}
	func setStatInt(n: String, v: int) -> bool:
		calls += 1
		if dead or calls_fail:
			return false
		stats[n] = v
		return true
	func setStatFloat(n: String, v: float) -> bool:
		calls += 1
		if dead or calls_fail:
			return false
		stats[n] = v
		return true
	func storeStats() -> bool:
		calls += 1
		if dead or calls_fail:
			return false
		stored += 1
		return true
	func isCloudEnabledForAccount() -> bool: return cloud_on and not dead
	func isCloudEnabledForApp() -> bool: return cloud_on and not dead
	func fileWrite(n: String, data: PackedByteArray, _size: int = 0) -> bool:
		calls += 1
		if dead or calls_fail:
			return false
		files[n] = data
		return true
	func fileRead(n: String, _size: int) -> Dictionary:
		calls += 1
		if dead or read_fails:
			return {"ret": false, "buf": PackedByteArray()}
		return {"ret": files.has(n), "buf": files.get(n, PackedByteArray())}
	func fileExists(n: String) -> bool: return files.has(n) and not dead
	func getFileSize(n: String) -> int: return (files.get(n, PackedByteArray()) as PackedByteArray).size()
	func fileDelete(n: String) -> bool:
		calls += 1
		return false if dead else files.erase(n)
	func getFileCount() -> int: return 0 if dead else files.size()
	func getFileNameAndSize(i: int) -> Dictionary: return {"name": files.keys()[i], "size": 0}
	func activateGameOverlayToStore(_app: int, _flag: int) -> void: calls += 1
	func isOverlayEnabled() -> bool: return not dead


## An old or broken extension: a singleton with no init entry point at all.
class NoInit:
	extends Object
	var calls: int = 0
	func setAchievement(_n: String) -> bool:
		calls += 1
		return true


## Proposed fix (docs/opus/O113.md), applied by subclassing the production script.
class FlushOnQuit:
	extends "res://steam/steam_service.gd"
	func _notification(what: int) -> void:
		if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
			if _store_pending:
				store_now()


var _keep: Array
var _before: Dictionary
var _fakes: Array[Object] = []


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled]
	SaveManager.dev_dir = DEV
	_wipe(SaveManager.old_flat_root())
	_wipe(SaveManager.root_dir())
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	GameState.flags = {}
	GameState.stats = {}
	SteamService.detach()


func after_each() -> void:
	SteamService.detach()
	_wipe(SaveManager.old_flat_root())
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	GameState.from_dict(_before)
	for f: Object in _fakes:
		if is_instance_valid(f):
			f.free()
	_fakes.clear()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _fake() -> Fake:
	var f := Fake.new()
	_fakes.append(f)
	return f


## Earn ACH the way the game does (Achievements._award writes the save's map, then emits).
func _earn() -> void:
	Achievements.unlocked_map()[ACH] = 1234.0
	EventBus.achievement_unlocked.emit(ACH)
	GameState.stats["hexes_cleaned"] = 42.0


## Save, wipe memory, Continue: what a relaunch sees.
func _relaunch() -> bool:
	if not SaveManager.save_game(false):
		return false
	GameState.flags = {}
	GameState.stats = {}
	return SaveManager.load_game()


func test_init_failures_keep_play_local() -> void:
	var cases: Array = [["client not running", "running", false], ["generic init failure", "init_status", 1],
		["no Steam client", "init_status", 2], ["version mismatch", "init_status", 3]]
	for c: Array in cases:
		var f := _fake()
		f.set(c[1], c[2])
		assert_false(SteamService.attach(f, true), "%s: attach refuses" % c[0])
		assert_false(SteamService.active, c[0])
		assert_null(SteamService.api, c[0])
		gut.p("[o113] %s -> status '%s'" % [c[0], SteamService.status])
		_earn()
		SteamService.push_stats()
		SteamService.store_now()
		SteamService.sync_achievements()
		SteamService.on_saved(SaveManager.slot_path())
		SteamService.on_deleted(SaveManager.slot_path())
		SteamService._process(5.0)
		assert_eq(f.calls, 0, "%s: no Steam call after a failed init" % c[0])
		assert_true(_relaunch(), "%s: save + Continue" % c[0])
		assert_true(Achievements.is_unlocked(ACH), "%s: unlock survives locally" % c[0])
		assert_eq(float(GameState.stats.get("hexes_cleaned", 0.0)), 42.0, c[0])
		SteamService.detach()
		GameState.flags = {}


func test_singleton_without_init_method() -> void:
	var f := NoInit.new()
	_fakes.append(f)
	assert_false(SteamService.attach(f, true))
	assert_eq(SteamService.status, "Steam singleton has no init method")
	_earn()
	assert_eq(f.calls, 0)
	assert_true(_relaunch())
	assert_true(Achievements.is_unlocked(ACH))


func test_unlock_refused_by_steam_resyncs_on_next_launch() -> void:
	var bad := _fake()
	bad.calls_fail = true
	assert_true(SteamService.attach(bad, true))
	_earn()
	SteamService.store_now()
	assert_false(bad.achievements.has("FIRST_SCOOP"), "Steam refused the unlock")
	assert_true(_relaunch(), "local save + Continue")
	assert_true(Achievements.is_unlocked(ACH), "the unlock is in the save regardless")
	SteamService.detach()
	var good := _fake()
	assert_true(SteamService.attach(good, true), "next launch, Steam healthy")
	assert_true(good.achievements.has("FIRST_SCOOP"), "attach re-syncs offline unlocks")
	assert_true(SaveManager.load_game())  # Continue re-syncs as well (game_loaded)
	assert_eq(int(good.stats.get("HEXES_CLEANED", -1)), 42)


func test_client_dies_mid_session() -> void:
	var f := _fake()
	assert_true(SteamService.attach(f, true))
	f.dead = true
	_earn()
	SteamService.push_stats()
	SteamService._process(SteamService.STORE_DELAY + 0.1)
	assert_true(_relaunch(), "save + Continue with a dead client")
	assert_true(Achievements.is_unlocked(ACH))
	SteamService.open_store_page()  # overlay disabled -> browser fallback (no-op headless)
	assert_eq(f.stored, 0)


func test_offline_cloud_never_replaces_or_uploads_over_unknown_copy() -> void:
	# A local game, a cloud copy the client lists but cannot download (offline launch).
	GameState.flags = {"m": "local"}
	assert_true(SaveManager.save_game(false))
	var local_bytes: PackedByteArray = FileAccess.get_file_as_bytes(SaveManager.slot_path())
	var f := _fake()
	f.cloud_on = true
	f.read_fails = true
	var remote: String = SteamCloud.cloud_name(SaveManager.slot_path())
	f.files[remote] = PackedByteArray([9, 9, 9])  # whatever is up there; unreadable now
	assert_true(SteamService.attach(f, true))
	assert_eq(FileAccess.get_file_as_bytes(SaveManager.slot_path()), local_bytes, "local save untouched")
	GameState.flags = {"m": "played offline"}
	assert_true(SaveManager.save_game(false), "local save still written")
	assert_eq(f.files[remote], PackedByteArray([9, 9, 9]), "no upload over a cloud copy that was never read")
	GameState.flags = {}
	assert_true(SaveManager.load_game())
	assert_eq(str(GameState.flags.get("m", "")), "played offline", "offline progress survives locally")
	gut.p("[o113] offline cloud: files %s, unread %s" % [str(f.files.keys()), str(SteamService.cloud._unread.keys())])


func test_cloud_write_refused_keeps_local_save() -> void:
	var f := _fake()
	f.cloud_on = true
	assert_true(SteamService.attach(f, true))
	f.calls_fail = true  # quota / offline write
	GameState.flags = {"m": "kept"}
	assert_true(SaveManager.save_game(false))
	assert_true(f.files.is_empty(), "nothing reached the cloud")
	GameState.flags = {}
	assert_true(SaveManager.load_game())
	assert_eq(str(GameState.flags.get("m", "")), "kept")


func test_cloud_disabled_for_account_at_init() -> void:
	var f := _fake()
	f.cloud_on = false
	GameState.flags = {"m": "mine"}
	assert_true(SaveManager.save_game(false))
	assert_true(SteamService.attach(f, true))
	assert_eq(f.files.size(), 0)
	GameState.flags = {}
	assert_true(SaveManager.load_game())
	assert_eq(str(GameState.flags.get("m", "")), "mine")


## Shutdown: SaveManager saves on the close request, game_saved -> push_stats marks a store for
## STORE_DELAY (2 s) later, and the process exits first. Nothing on base ever calls storeStats
## on the way out, so the last stats (and an unlock in the last 2 s) only reach Steam on a later
## launch's re-sync. BASE behaviour, recorded; flip this test when the fix below is applied.
func test_quit_leaves_store_pending_on_base() -> void:
	var f := _fake()
	assert_true(SteamService.attach(f, true))
	f.stored = 0
	_earn()
	SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)  # the real close-request save
	SteamService.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_true(f.achievements.has("FIRST_SCOOP"), "set in Steam's memory")
	assert_eq(int(f.stats.get("HEXES_CLEANED", -1)), 42)
	assert_true(SteamService._store_pending, "a store is still waiting when the window closes")
	assert_eq(f.stored, 0, "BASE: storeStats never called before exit (O113 finding)")
	SteamService._store_pending = false


func test_quit_flushes_with_fix() -> void:
	var svc: Node = FlushOnQuit.new()
	add_child_autofree(svc)
	var f := _fake()
	assert_true(svc.attach(f, true))
	f.stored = 0
	_earn()
	svc.push_stats()
	svc.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(f.stored, 1, "fix: the pending store goes out with the close request")
	svc.push_stats()
	remove_child(svc)  # exit tree: the backstop for a quit() without a close request
	assert_eq(f.stored, 2)
	svc.detach()


## The same close request as the OS sends it: down the whole tree (SaveManager is an earlier
## autoload than SteamService, so it saves first, then SteamService sees the request). BASE: 0
## stores; with the proposed _notification in steam_service.gd: 1 (validated, see O113.md).
func test_close_request_through_tree_base() -> void:
	var f := _fake()
	assert_true(SteamService.attach(f, true))
	f.stored = 0
	_earn()
	SteamService._store_pending = false
	get_tree().root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_true(FileAccess.file_exists(SaveManager.slot_path()), "the close request saved the game")
	gut.p("[o113] tree close request: stored=%d pending=%s" % [f.stored, SteamService._store_pending])
	assert_eq(f.stored, 0, "BASE: nothing stored on close")
	SteamService._store_pending = false
