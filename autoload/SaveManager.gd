extends Node
## Versioned, compressed saves in user://. Autosaves every 60 s, on focus loss, on pause and on quit.
## Nodes in the "persist" group get `persist_save()` called before a save so they can write
## their state into GameState.world.

const SAVE_DIR: String = "user://saves"
const AUTOSAVE_INTERVAL: float = 60.0

var slot: int = 0
## Dev hooks and tests can turn saving off so runs don't touch the player's save.
var enabled: bool = true
var _timer: float = 0.0
## [beat] Dev: `--save-dir=NAME` keeps saves in user://saves_NAME and saves even with --fresh
## (staged autoplay runs chain through it without touching the player's save).
var dev_dir: String = ""
## [worlds2] Save profiles: three separate profile folders (user://saves/p1..p3), each with its own
## Cradle Mode profile (worlds, Heirlooms) and world slots. Settings stay shared. The chosen
## profile is remembered in user://saves/profiles.cfg. Saves from before profiles (slot files and
## profile.save directly in user://saves) move into p1 on first start.
const PROFILES: int = 3
const PROFILES_CFG: String = "profiles.cfg"
var profile_slot: int = 1


func _init() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--save-dir="):
			dev_dir = a.get_slice("=", 1).validate_filename()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	migrate_to_profiles(root_dir())  # [worlds2] before anything reads a save (CradleBoot, Steam Cloud)
	var ua: PackedStringArray = OS.get_cmdline_user_args()  # (DevHooks is not ready yet: it loads after this autoload)
	var unit_tests: bool = " ".join(OS.get_cmdline_args()).contains("gut_cmdln")
	if not unit_tests and (dev_dir != "" or not ("--fresh" in ua or "--nosave" in ua)):  # dev runs and tests leave the player's saves alone
		import_flat_tree(old_flat_root(), root_dir())  # [v6flat] old flat-world saves, once (before the profile choice: it may come along)
	profile_slot = read_profile_choice()
	DirAccess.make_dir_recursive_absolute(save_dir())
	import_demo_save()  # [steam]


## [steam] The demo keeps its saves apart (Demo.SAVE_DIR) so a full-game save never opens in it.
## [worlds2] The folder that holds the profile folders.
func root_dir() -> String:
	return old_flat_root() + ROUND_SUFFIX


## [orbB] The game (the round world) saves under user://saves_round (profiles, worlds, album and
## all; the demo under user://saves_demo_round), and Steam Cloud names carry SteamCloud.ROUND_PREFIX.
## The suffix dates from when the flat game had user://saves: that tree is never written now.
const ROUND_SUFFIX: String = "_round"


## [v6flat] Where the removed flat game kept its saves (user://saves, or the demo's / a dev
## folder's). Read-only: Steam Cloud still syncs old flat saves down into it.
func old_flat_root() -> String:
	if dev_dir != "":  # [beat]
		return "user://saves_" + dev_dir
	return Demo.SAVE_DIR if Demo.is_demo() else SAVE_DIR


func old_flat_profile_dir(n: int) -> String:
	return old_flat_root().path_join("p%d" % clampi(n, 1, PROFILES))


## [worlds2] The current save profile's folder: world slots and profile.save live here.
func save_dir() -> String:
	return profile_dir(profile_slot)


func profile_dir(n: int) -> String:
	return root_dir().path_join("p%d" % clampi(n, 1, PROFILES))


## [worlds2] Moves pre-profile saves (slot_N.save, profile.save in `root`) into root/p1, unless p1
## already has saves. Returns how many files moved. Static so tests can run it on a scratch folder.
static func migrate_to_profiles(root: String) -> int:
	if not DirAccess.dir_exists_absolute(root):
		return 0
	var legacy: Array[String] = []
	for nm: String in DirAccess.get_files_at(root):
		if nm.ends_with(".save") or nm.ends_with(".save.tmp"):
			legacy.append(nm)
	if legacy.is_empty():
		return 0
	var p1: String = root.path_join("p1")
	DirAccess.make_dir_recursive_absolute(p1)
	for nm: String in DirAccess.get_files_at(p1):
		if nm.ends_with(".save"):
			return 0  # p1 is in use already: leave the old files where they are
	var moved: int = 0
	for nm: String in legacy:
		if DirAccess.rename_absolute(root.path_join(nm), p1.path_join(nm)) == OK:
			moved += 1
	print("[save] moved %d save files into the first profile (%s)" % [moved, p1])
	return moved


func read_profile_choice() -> int:
	var cf := ConfigFile.new()
	if cf.load(root_dir().path_join(PROFILES_CFG)) != OK:
		return 1
	return clampi(int(cf.get_value("profiles", "current", 1)), 1, PROFILES)


## [worlds2] Switch to save profile n (1..3) and remember it. The caller reloads the Cradle profile.
func set_profile(n: int) -> void:
	finish_write()  # publish the outgoing profile's checkpoint before switching folders
	profile_slot = clampi(n, 1, PROFILES)
	DirAccess.make_dir_recursive_absolute(save_dir())
	if (DevHooks.has("fresh") or DevHooks.has("nosave")) and dev_dir == "":
		return  # dev runs never change which profile the player last used
	var cf := ConfigFile.new()
	cf.set_value("profiles", "current", profile_slot)
	DirAccess.make_dir_recursive_absolute(root_dir())
	cf.save(root_dir().path_join(PROFILES_CFG))


## [worlds2] Erase every save of profile n (its worlds and profile.save), locally and in the cloud.
func delete_profile(n: int) -> void:
	finish_write()
	var dir: String = profile_dir(n)
	if not DirAccess.dir_exists_absolute(dir):
		return
	for nm: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(nm))
		if nm.ends_with(".save"):
			SteamService.on_deleted(dir.path_join(nm))


## [steam] Full game, first run after the demo: carry the demo's slots over (never overwrites).
func import_demo_save() -> void:
	if Demo.is_demo():
		return
	# [v5load] The round world is the game now, and the demo saves under saves_demo_round: its
	# progress carries over into saves_round the same way (the flat trees as before).
	import_demo_tree(Demo.SAVE_DIR, SAVE_DIR)
	import_demo_tree(Demo.SAVE_DIR + ROUND_SUFFIX, SAVE_DIR + ROUND_SUFFIX)


## Copies a demo save tree's first profile into `dst_root`/p1, each file once and never over a save.
static func import_demo_tree(src_root: String, dst_root: String) -> void:
	if not DirAccess.dir_exists_absolute(src_root):
		return
	migrate_to_profiles(src_root)  # [worlds2] the demo's saves are in its own p1 too
	var src_dir: String = src_root.path_join("p1")
	if not DirAccess.dir_exists_absolute(src_dir):
		return
	DirAccess.make_dir_recursive_absolute(dst_root.path_join("p1"))
	for nm: String in DirAccess.get_files_at(src_dir):
		var dst: String = dst_root.path_join("p1").path_join(nm)  # [worlds2] into the first profile
		if nm.ends_with(".save") and not FileAccess.file_exists(dst) and not FileAccess.file_exists(dst + ".demo_imported"):
			DirAccess.copy_absolute(src_dir.path_join(nm), dst)
			FileAccess.open(dst + ".demo_imported", FileAccess.WRITE)
			print("[save] imported demo save ", nm)


## [v6flat] One-time import of the removed flat game's saves (user://saves pN) into the round
## tree (user://saves_round pN), so an old player's Continue still works: the round game loads a
## flat save and OrbitMigrate (core/save_orbit_migrate.gd) turns it into a globe save. Copies a
## profile's .save files only when that round profile has no save yet; never overwrites, never
## deletes or changes the flat files. Saves made before profiles (directly in user://saves) count
## as p1. Once a flat tree with saves has been seen, FLAT_IMPORT_MARKER in the round tree stops
## later runs (it lists what was copied). Returns how many files were copied.
const FLAT_IMPORT_MARKER: String = "flat_import.done"


static func import_flat_tree(src_root: String, dst_root: String) -> int:
	if FileAccess.file_exists(dst_root.path_join(FLAT_IMPORT_MARKER)) or not DirAccess.dir_exists_absolute(src_root):
		return 0
	var seen: bool = false
	var copied: Array[String] = []
	for n: int in range(1, PROFILES + 1):
		var src: String = src_root.path_join("p%d" % n)
		var files: Array[String] = _save_files(src)
		if files.is_empty() and n == 1:  # pre-profile saves, never moved (that would change the flat tree)
			src = src_root
			files = _save_files(src)
		if files.is_empty():
			continue
		seen = true
		var dst: String = dst_root.path_join("p%d" % n)
		if not _save_files(dst).is_empty():
			continue  # this round profile is in use: leave it alone
		DirAccess.make_dir_recursive_absolute(dst)
		for nm: String in files:
			if DirAccess.copy_absolute(src.path_join(nm), dst.path_join(nm)) == OK:
				copied.append("p%d/%s" % [n, nm])
	if not seen:
		return 0  # nothing there (yet): Steam Cloud may still sync old saves down, so look again next start
	if not FileAccess.file_exists(dst_root.path_join(PROFILES_CFG)) and FileAccess.file_exists(src_root.path_join(PROFILES_CFG)):
		DirAccess.copy_absolute(src_root.path_join(PROFILES_CFG), dst_root.path_join(PROFILES_CFG))  # the profile last played
	DirAccess.make_dir_recursive_absolute(dst_root)
	var f := FileAccess.open(dst_root.path_join(FLAT_IMPORT_MARKER), FileAccess.WRITE)
	if f:
		f.store_line("from %s at %s" % [src_root, Time.get_datetime_string_from_system()])
		for c: String in copied:
			f.store_line(c)
	if not copied.is_empty():
		print("[save] imported %d old flat-world saves into %s: %s" % [copied.size(), dst_root, ", ".join(copied)])
	return copied.size()


static func _save_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	if DirAccess.dir_exists_absolute(dir):
		for nm: String in DirAccess.get_files_at(dir):
			if nm.ends_with(".save"):
				out.append(nm)
	return out


func _process(delta: float) -> void:
	if _write_task >= 0 and WorkerThreadPool.is_task_completed(_write_task):
		finish_write()
	_timer += delta
	if _timer >= AUTOSAVE_INTERVAL:
		_timer = 0.0
		save_game(true, true)  # [v5load] the autosave writes its file on a worker thread


# [v5load] The autosave in play: gathering the state stays on the main thread, but turning it
# into JSON, compressing it and writing the file (most of a 55 ms frame once a minute, more on a
# late save) runs on a worker thread. Every other save (quit, focus loss, travel, the menu) is
# synchronous as before, and first waits for a background write still in flight.
var _write_task: int = -1
var _write_box: Array = [false]
var _write_path: String = ""
var _write_parts: Dictionary = {}


## Waits for a background autosave's file (if any) and announces it. Safe to call any time.
func finish_write() -> void:
	if _write_task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_write_task)
	_write_task = -1
	var parts := _write_parts
	_write_parts = {}
	if bool(_write_box[0]):
		_saved(_write_path, parts)


func _saved(path: String, parts: Dictionary) -> void:
	if not parts.is_empty() and path == slot_path():
		# Publish only a completed checkpoint. A surviving world receipt
		# can repair a missed profile write on the next load.
		CradleMode.profile[CradleMode.CampaignParts.KEY] = parts
		CradleMode.save_profile()
	SteamService.on_saved(path)
	EventBus.game_saved.emit()


func _exit_tree() -> void:
	finish_write()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, \
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT:
			save_game()


## True while a rocket hop between hubs is in the air (planet/sites/hub_hop.gd). Lumi is 45 m up
## between two pads and the rocket still stands on the pad it left: a save then (the window closed
## mid-flight) loaded Lumi by the far hub with the rocket back at the hub he left. The last
## autosave (before the flight) is the consistent one; the next comes after the landing.
func in_flight() -> bool:
	for n: Node in get_tree().get_nodes_in_group(&"hub_hop"):
		if n.get("flying") == true:
			return true
	return false


## True behind the loading screen (ui/loading_screen.gd, from the start of a load to the end of its
## fade). Nothing is saved then: before the scene's build has loaded the save, GameState still
## holds the blank state the game starts with (or the state of the title), and a focus loss
## during a load (the player clicks on another window) wrote that over the save on disk.
func loading() -> bool:
	var l: Node = get_node_or_null("/root/Loader")
	return l != null and bool(l.get("active"))


func slot_path(s: int = -1) -> String:
	return "%s/slot_%d.save" % [save_dir(), slot if s < 0 else s]  # [steam] save_dir()


func has_save(s: int = -1) -> bool:
	return FileAccess.file_exists(slot_path(s)) or FileAccess.file_exists(slot_path(s) + ".tmp")


## background [v5load]: write the file on a worker thread (the autosave); the result is announced
## (Steam Cloud, EventBus.game_saved) when the file is on disk.
func save_game(gather: bool = true, background: bool = false) -> bool:
	if not (enabled or dev_dir != "") or not is_inside_tree():  # [beat] --save-dir saves even with --fresh
		return false
	if loading():
		return false
	if PerfBench.active:  # [perf] the speed test plays a route and puts the game back: nothing of it is saved
		return false
	finish_write()
	var h: int = Hitch.t()
	if gather:
		# [beat] Not mid-launch: Lumi is on the lift with the cells already spent; the last autosave
		# (or the save travel_to writes on arrival) is the consistent one.
		var sc: Node = get_tree().current_scene
		if sc and sc.get("launching") == true:
			return false
		if in_flight():
			return false
		get_tree().call_group("persist", "persist_save")
	var d: Dictionary = GameState.to_dict()
	var path: String = slot_path()
	var parts := CradleMode.CampaignParts.stamp(d)
	if background:
		var box: Array = [false]
		_write_box = box
		_write_path = path
		_write_parts = parts
		_write_task = WorkerThreadPool.add_task(func() -> void: box[0] = SaveManager.write_dict(path, d), false, "autosave")
		Hitch.mark("autosave gather", h)
		return true
	var ok: bool = write_dict(path, d)
	Hitch.mark("save", h)
	if ok:
		_saved(path, parts)
	return ok


func load_game() -> bool:
	finish_write()  # [v5load]
	if not has_save():
		return false
	var path: String = slot_path()
	# The newest copy that reads and has a save's shape: the file, then the .tmp a crash between
	# the two renames leaves ([beat]), then the save before it (BACKUP_EXT).
	var d: Dictionary = {}
	for ext: String in ["", ".tmp", BACKUP_EXT]:
		if FileAccess.file_exists(path + ext):
			d = read_dict(path + ext)
			if not d.is_empty() and well_formed(d):
				if ext != "":  # back under the save's own name: has_save() and the title look for that
					DirAccess.rename_absolute(path + ext, path)
				break
			d = {}
			if ext == "":
				# Out of the way, so the next save never rotates the unreadable file over the good backup.
				DirAccess.remove_absolute(path + BROKEN_EXT)
				DirAccess.rename_absolute(path, path + BROKEN_EXT)
				push_warning("[save] %s could not be read: kept as %s, loading the copy before it if there is one" % [path, (path + BROKEN_EXT).get_file()])
	if d.is_empty():
		return false
	if int(d.get("version", 0)) > GameState.SAVE_VERSION:
		# A save from a newer build (Steam Cloud, a second machine): this build loads what it knows
		# and its next save would drop the rest for good. The newer file stays next to the slot.
		var newer: String = "%s.v%d" % [path, int(d["version"])]
		if not FileAccess.file_exists(newer):
			DirAccess.copy_absolute(path, newer)
		push_warning("[save] %s is from a newer version (%d > %d): a copy stays as %s" % [path, int(d["version"]), GameState.SAVE_VERSION, newer.get_file()])
	GameState.from_dict(migrate(d))
	CradleMode.CampaignParts.restore(d)
	Pace.sync_flags()  # [pace]
	EventBus.game_loaded.emit()
	return true


func delete_save(s: int = -1) -> void:
	finish_write()  # [v5load]
	var path: String = slot_path(s)
	var dir: String = path.get_base_dir()
	if DirAccess.dir_exists_absolute(dir):
		for nm: String in DirAccess.get_files_at(dir):  # or the erased game comes back from an older copy
			var ext: String = nm.trim_prefix(path.get_file())
			if ext != nm and (ext in [".tmp", BACKUP_EXT, BROKEN_EXT] or (ext.begins_with(".v") and ext.substr(2).is_valid_int())):
				DirAccess.remove_absolute(dir.path_join(nm))
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
		SteamService.on_deleted(path)  # [steam]
	SaveThumb.remove_for(path)  # [menus] its picture on the Profiles page (systems/save_thumb.gd)


## The save written before the current one stays next to it as <name>.bak: what load_game and the
## title fall back to when the newest file cannot be read (a crash or a full disk mid-write, a
## damaged file). <name>.broken is an unreadable file moved out of the way by load_game.
const BACKUP_EXT: String = ".bak"
const BROKEN_EXT: String = ".broken"


static func write_dict(path: String, d: Dictionary) -> bool:
	var tmp: String = path + ".tmp"
	var bytes: PackedByteArray = JSON.stringify(d).to_utf8_buffer()
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		push_error("Could not open save for writing: %s" % tmp)
		return false
	f.store_buffer(bytes)
	f.close()
	# The compressed file reaches the disk at close(), which reports nothing: read it back. A write
	# that did not land whole (disk full) must never replace the save that is there.
	var back := FileAccess.open_compressed(tmp, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if back == null or back.get_length() != bytes.size() or back.get_buffer(bytes.size()) != bytes:
		push_error("Save did not reach the disk whole, the last save is kept: %s" % tmp)
		back = null
		DirAccess.remove_absolute(tmp)
		return false
	back = null
	# Write-then-rename so a crash mid-save never corrupts the previous save, which stays as .bak.
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path + BACKUP_EXT)
		if DirAccess.rename_absolute(path, path + BACKUP_EXT) != OK:
			DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path) == OK


## A save file's dictionary, or the newest readable copy next to it when the file itself cannot be
## read: the .tmp of a save cut off between its two renames, then the save before it (.bak).
## {} when there is no save at `path` at all (a .bak alone is an erased game's leftover, not a save).
static func read_save(path: String) -> Dictionary:
	return _read_copy(path, false)


## Preview a world using load_game's fallback order and type checks. A preview
## must never move a file, rewrite an old schema or switch the active profile.
static func read_world(path: String) -> Dictionary:
	return _read_copy(path, true)


static func _read_copy(path: String, world: bool) -> Dictionary:
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".tmp"):
		return {}
	for ext: String in ["", ".tmp", BACKUP_EXT]:
		if not FileAccess.file_exists(path + ext):
			continue
		var d := read_dict(path + ext)
		if d.is_empty() or (world and not well_formed(d)):
			continue
		if world:
			mend(d)
		return d
	return {}


static func read_dict(path: String) -> Dictionary:
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


## What each top-level key of a save must be (JSON numbers come back as floats). A file that
## parses but has, say, text where the flags should be is not a save the game can load.
const SAVE_SHAPE: Dictionary = {"currencies": TYPE_DICTIONARY, "upgrades": TYPE_DICTIONARY, "stats": TYPE_DICTIONARY,
	"flags": TYPE_DICTIONARY, "world": TYPE_DICTIONARY, "districts": TYPE_DICTIONARY, "planet_state": TYPE_DICTIONARY,
	"orbit": TYPE_DICTIONARY, "parts": TYPE_ARRAY, "version": TYPE_FLOAT, "created_unix": TYPE_FLOAT, "saved_unix": TYPE_FLOAT,
	"current_hub": TYPE_FLOAT}


## True when every top-level key that is there has its type (missing keys are fine: old saves).
## load_game treats a file that fails this like an unreadable one and falls back to the copy before.
static func well_formed(d: Dictionary) -> bool:
	for k: String in SAVE_SHAPE:
		if not d.has(k):
			continue
		var t: int = typeof(d[k])
		if t != int(SAVE_SHAPE[k]) and not (int(SAVE_SHAPE[k]) == TYPE_FLOAT and t == TYPE_INT):
			return false
	if d.get("districts") is Dictionary:
		for v: Variant in (d["districts"] as Dictionary).values():
			if not (v is Dictionary):
				return false
	return true


static func _number(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))


## Drops single values no reader can use, in place: a currency that is not a number or a
## [mantissa, exponent] pair of numbers or is below zero, an upgrade level that is not a number, a stat saved as
## null (JSON writes NaN as null). The currency or level then starts from zero instead of stopping
## the load half-way with an empty world in memory.
static func mend(d: Dictionary) -> void:
	if d.get("currencies") is Dictionary:
		var cur: Dictionary = d["currencies"]
		for k: Variant in cur.keys():
			var c: Variant = cur[k]
			if not (_number(c) or (c is Array and (c as Array).size() == 2 and _number(c[0]) and _number(c[1]))) \
					or float(c[0] if c is Array else c) < 0.0:  # no balance is ever below zero
				cur.erase(k)
	if d.get("upgrades") is Dictionary:
		var ups: Dictionary = d["upgrades"]
		for k: Variant in ups.keys():
			if not _number(ups[k]):
				ups.erase(k)
	if d.get("stats") is Dictionary:
		var st: Dictionary = d["stats"]
		for k: Variant in st.keys():
			if st[k] == null:
				st.erase(k)


## Upgrades older save dictionaries to the current version, one step at a time.
static func migrate(d: Dictionary) -> Dictionary:
	mend(d)
	var v: int = int(d.get("version", 0))
	if v < 1:
		# v0 (pre-release prototype) stored currency as a plain float.
		var cur: Dictionary = d.get("currencies", {})
		for k: String in cur:
			if not (cur[k] is Array):
				cur[k] = BigNum.from_float(float(cur[k])).serialize()
		d["currencies"] = cur
		v = 1
	if v < 2:
		d = migrate_v2(d)  # [money]
		v = 2
	if v < 3:
		d = Pace.migrate_save(d)  # [pace] grant the slow-start unlocks to older saves
		v = 3
	if v < 4:
		d = migrate_v4(d)  # [ui2]
		v = 4
	if v < 5:
		d = drop_ledger(d)  # owner item 105: the Ledger is gone
		v = 5
	if v < 6:
		d = drop_offline(d)  # owner item 110: nothing happens while the game is closed
		v = 6
	if v < 7:
		d = drop_planting(d)  # [v13goals] owner 26 Nov (item 117): the player only cleans
		v = 7
	d["version"] = v
	return d


## [money] v1 -> v2: fold the old currencies (bolts, sheet metal, plastic, glass, Data, compost,
## tokens, trinkets) into cubes / parts / seeds at data/currencies.json's rates; compost goes
## into the compost press hopper and Settler Fragments become Parts, so nothing earned is lost.
static func migrate_v2(d: Dictionary) -> Dictionary:
	var res: Dictionary = Currencies.migrate_serialized(d.get("currencies", {}))
	var cur: Dictionary = res["currencies"]
	var flags: Dictionary = d.get("flags", {})
	var into: Dictionary = res["into"]
	if into.has("press_hopper"):
		flags["press_hopper"] = float(flags.get("press_hopper", 0.0)) + float(into["press_hopper"])
	var rb: Variant = flags.get("builder")
	if rb is Dictionary and int((rb as Dictionary).get("fragments", 0)) > 0:
		var fr: int = int(rb["fragments"])
		rb["fragments"] = 0
		var p: BigNum = BigNum.from_serialized(cur["parts"]) if cur.has("parts") else BigNum.zero()
		cur["parts"] = p.add(BigNum.from_float(fr * Currencies.rate("fragments", true))).serialize()
	for id: String in Currencies.IDS:
		if not cur.has(id):
			cur[id] = BigNum.zero().serialize()
	d["currencies"] = cur
	# Contracts are Requests now: the "Handle world events" contract is gone (events count directly).
	var cs: Variant = flags.get("contracts")
	if cs is Dictionary and (cs as Dictionary).get("slots") is Array:
		var slots: Array = cs["slots"]
		for i: int in slots.size():
			if slots[i] is Dictionary and str((slots[i] as Dictionary).get("tpl", "")) == "events":
				slots[i] = {"state": "wait", "wait": 30.0}
	flags["money_migrated"] = true
	d["flags"] = flags
	return d


## v4 -> v5, owner item 105: the Ledger is gone from the game. An older save's Ledger state is
## dropped here (it only removes or renames keys, so running it again changes nothing): its act
## and coupons, drone counts, the audit event and its trinkets, the two Codex pages. The memo shard
## and the system page keep their place under their new ids. Signal Jammers that were built are
## paid back (900 cubes and 42 parts, x2.2 for each one after the first: what they cost).
const OFFLINE_STATS: Array[String] = ["welcome_backs", "offline_best_s"]
const OFFLINE_WORLD_KEYS: Array[String] = ["offline_units", "junk_left"]


## v5 -> v6 (owner item 110, "not when i log off"): the away / offline earnings are gone. Their
## stats and per-base counters are dropped, and the two timers that ran on the system clock are
## moved onto the play clock (stats.time_played) with what they had left when the game was saved:
## the research in progress and the rocket's cells. After this nothing in a save is compared with
## the system clock, so it loads the same today, in a year, or with the clock set back.
static func drop_offline(d: Dictionary) -> Dictionary:
	var stats: Dictionary = d.get("stats", {}) if d.get("stats") is Dictionary else {}
	for k: String in OFFLINE_STATS:
		stats.erase(k)
	var played: float = float(stats.get("time_played", 0.0))
	var saved: float = float(d.get("saved_unix", 0.0))
	_erase_keys(d.get("world"), OFFLINE_WORLD_KEYS)
	_erase_keys(d.get("districts"), OFFLINE_WORLD_KEYS)
	_erase_keys(d.get("orbit"), OFFLINE_WORLD_KEYS)
	var flags: Dictionary = d.get("flags", {}) if d.get("flags") is Dictionary else {}
	var rs: Variant = flags.get("research")
	if rs is Dictionary and (rs as Dictionary).get("active") is Dictionary and not ((rs as Dictionary)["active"] as Dictionary).is_empty():
		var a: Dictionary = (rs as Dictionary)["active"]
		var dur: float = maxf(float(a.get("dur", 0.0)), 0.0)
		var done_s: float = clampf(saved - float(a.get("start", saved)), 0.0, dur) if saved > 0.0 else 0.0
		a["start"] = played - done_s
	if flags.has("rocket_ready_unix"):
		var left: float = float(flags["rocket_ready_unix"]) - saved if saved > 0.0 else 0.0
		flags.erase("rocket_ready_unix")
		if left > 0.0:
			flags["rocket_ready_at"] = played + left  # RocketTiers caps it at one full recharge
	return d


## Erases `keys` from every dictionary inside `v` (a base's dict sits at different depths in the
## flat `world`, the `districts` and the globe's `orbit` sites).
static func _erase_keys(v: Variant, keys: Array[String]) -> void:
	if v is Dictionary:
		for k: String in keys:
			(v as Dictionary).erase(k)
		for x: Variant in (v as Dictionary).values():
			_erase_keys(x, keys)
	elif v is Array:
		for x: Variant in (v as Array):
			_erase_keys(x, keys)


const LEDGER_FLAGS: Array[String] = ["ledger_act", "ledger_resolved", "ledger_relay_hub", "ledger_coupons"]
const LEDGER_STATS: Array[String] = ["ledger_drops", "ledger_jammed", "ledger_seed_drops"]
const LEDGER_ONCE: Array[String] = ["toast_ledger_note", "wren_ledger_drop", "toast_ledger_drone"]
const LEDGER_RENAMED: Dictionary = {"shards:ledger_memo": "shards:pause_memo", "homeward:ledger_system": "homeward:buried_worlds"}


## v6 -> v7 [v13goals], owner 26 Nov (item 117): "forget about the whole planting thing and only clean up
## planet". Seeds are no currency any more: what a save held becomes cubes (data/currencies.json
## legacy save rate, 25 each). The compost press's hopper is dropped. Seedling and Drip robots
## (every robot record anywhere in the save: crews, far hubs, kits) become Scoopies of the same tier,
## and a Multibot set to plant or water cleans. The garden's plants stay: they grow by themselves now.
## Objective steps are remapped by id in Objectives (flag objectives_v5). Running it twice changes
## nothing more.
const PLANTING_ROBOTS: Array[String] = ["seedling", "drip"]
static func drop_planting(d: Dictionary) -> Dictionary:
	if d.get("currencies") is Dictionary and (d["currencies"] as Dictionary).has("seeds"):
		var cur: Dictionary = d["currencies"]
		var res: Dictionary = Currencies.migrate_serialized(cur)
		var out: Dictionary = res["currencies"]
		for id: String in Currencies.IDS:
			if not out.has(id):
				out[id] = BigNum.zero().serialize()
		d["currencies"] = out
	var flags: Dictionary = d.get("flags", {}) if d.get("flags") is Dictionary else {}
	flags.erase("press_hopper")
	var cs: Variant = flags.get("contracts")  # Requests to plant, bloom or sustain are gone: their slots wait for a new offer
	if cs is Dictionary and (cs as Dictionary).get("slots") is Array:
		var slots: Array = cs["slots"]
		for i: int in slots.size():
			if slots[i] is Dictionary and str((slots[i] as Dictionary).get("tpl", "")) in ["plant", "bloom", "sustain"]:
				slots[i] = {"state": "wait", "wait": 30.0}
	flags["planting_dropped"] = true
	d["flags"] = flags
	_retype_robots(d)
	return d


static func _retype_robots(v: Variant) -> void:
	if v is Dictionary:
		var dd: Dictionary = v
		if dd.has("type") and (dd.has("tier") or dd.has("role") or dd.has("name")):
			if str(dd["type"]) in PLANTING_ROBOTS:
				dd["type"] = "scoopie"
			if str(dd.get("role", "")) in ["plant", "water"]:
				dd["role"] = "clean"
		for k: Variant in dd:
			if dd[k] is Dictionary or dd[k] is Array:
				_retype_robots(dd[k])
	elif v is Array:
		for e: Variant in v:
			if e is Dictionary or e is Array:
				_retype_robots(e)


static func drop_ledger(d: Dictionary) -> Dictionary:
	var flags: Dictionary = d.get("flags", {}) if d.get("flags") is Dictionary else {}
	for k: String in LEDGER_FLAGS:
		flags.erase(k)
	for k: Variant in flags.keys():  # Once / BeepGate marks ({key: ...} dictionaries in the flags)
		if flags[k] is Dictionary:
			for ok: String in LEDGER_ONCE:
				(flags[k] as Dictionary).erase(ok)
	if d.get("stats") is Dictionary:
		for k: String in LEDGER_STATS:
			(d["stats"] as Dictionary).erase(k)
	if flags.get("codex") is Array:
		var cx: Array = flags["codex"]
		cx.erase("sightings:ledger_wreck")
		for i: int in cx.size():
			cx[i] = LEDGER_RENAMED.get(str(cx[i]), cx[i])
	if flags.get("shards_found") is Array:
		var sf: Array = flags["shards_found"]
		for i: int in sf.size():
			if str(sf[i]) == "ledger_memo":
				sf[i] = "pause_memo"
	if flags.get("trinkets") is Array:
		(flags["trinkets"] as Array).erase("audit_stamp")
		(flags["trinkets"] as Array).erase("drone_propeller")
	if flags.get("events") is Dictionary:
		var ev: Dictionary = flags["events"]
		if ev.get("recent") is Array:
			while (ev["recent"] as Array).has("ledger_audit"):
				(ev["recent"] as Array).erase("ledger_audit")
		if ev.get("done") is Dictionary:
			(ev["done"] as Dictionary).erase("ledger_audit")
	var mult: float = 0.0  # each district priced its own jammers: 1, 2.2, 4.84 times the cost
	var worlds: Array = [d.get("world")]
	if d.get("districts") is Dictionary:
		worlds.append_array((d["districts"] as Dictionary).values())
	for w: Variant in worlds:
		if w is Dictionary and (w as Dictionary).has("ledger_jammers"):
			for i: int in int((w as Dictionary)["ledger_jammers"]):
				mult += pow(2.2, i)
			(w as Dictionary).erase("ledger_jammers")
	if mult > 0.0 and d.get("currencies") is Dictionary:
		var cur: Dictionary = d["currencies"]
		for pair: Array in [["cubes", 900.0], ["parts", 42.0]]:
			var b: BigNum = BigNum.from_serialized(cur[pair[0]]) if cur.has(pair[0]) else BigNum.zero()
			cur[pair[0]] = b.add(BigNum.from_float(float(pair[1]) * mult)).serialize()
	return d


## [ui2] v3 -> v4: robot part items (the rarity-graded parts the old recipes, Mk tiers and the
## Builder used) become Parts at their rarity's value (data/parts.json rarities[].parts), so
## a Vintage core is 150 parts. Builder parts are cosmetics now: nothing to convert there.
static func migrate_v4(d: Dictionary) -> Dictionary:
	var items: Array = d.get("parts", []) if d.get("parts") is Array else []
	var add: float = RobotParts.items_value(items)
	var cur: Dictionary = d.get("currencies", {})
	var p: BigNum = BigNum.from_serialized(cur["parts"]) if cur.has("parts") else BigNum.zero()
	cur["parts"] = p.add(BigNum.from_float(add)).serialize()
	d["currencies"] = cur
	d["parts"] = []
	var flags: Dictionary = d.get("flags", {})
	flags["parts_migrated"] = add
	d["flags"] = flags
	return d
