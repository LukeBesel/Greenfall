extends Node
## Versioned, compressed saves in user://. Autosaves every 60 s, on focus loss, on pause and on quit.
## Nodes in the "persist" group get `persist_save()` called before a save so they can write
## their state into GameState.world.

const Settlement := preload("res://systems/settlement.gd")  # [x007] settlement receipts
const SaveSum := preload("res://systems/save_sum.gd")  # the checksum at the end of every save
const SaveNumbers := preload("res://core/save_numbers.gd")
const History := preload("res://systems/save_history.gd")  # [ss-damage] checksum, dated older copies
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
		restore_profiles()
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
	# [O219] A move that stopped part way (a file held by another program, a crash) is finished on a
	# later start: MIGRATION_LOG in p1 lists the files this migration already moved there.
	var log_path: String = p1.path_join(MIGRATION_LOG)
	if not FileAccess.file_exists(log_path):
		for nm: String in DirAccess.get_files_at(p1):
			if nm.ends_with(".save"):
				return 0  # p1 is in use already: leave the old files where they are
		# Before the first move: a kill between two moves left no list, the next start took p1 for a
		# profile in use, and the planets still in the root were never seen again.
		var f := FileAccess.open(log_path, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(legacy))
			f.close()
	var moved: int = 0
	for nm: String in legacy:
		if FileAccess.file_exists(p1.path_join(nm)):
			continue  # never over a file in p1 (the game may have saved it since)
		if DirAccess.rename_absolute(root.path_join(nm), p1.path_join(nm)) == OK:
			moved += 1
	var left: bool = false
	for nm: String in DirAccess.get_files_at(root):
		if (nm.ends_with(".save") or nm.ends_with(".save.tmp")) and not FileAccess.file_exists(p1.path_join(nm)):
			left = true
	if not left or moved == 0 and _save_files(p1).is_empty():
		DirAccess.remove_absolute(log_path)
	print("[save] moved %d save files into the first profile (%s)" % [moved, p1])
	return moved


## [O219] In p1 while a migrate_to_profiles move is unfinished: the names it moves.
const MIGRATION_LOG: String = "profiles_migration.log"


func read_profile_choice() -> int:
	# Not the .bak of a cut file: that one names the profile before this one.
	var cf := SafeCfg.read_whole(root_dir().path_join(PROFILES_CFG))
	var n: Variant = cf.get_value(CHOICE[0], CHOICE[1], 0) if cf else 0
	return clampi(int(n), 1, PROFILES) if _number(n) and int(n) > 0 else last_played_profile()


const CHOICE: Array = ["profiles", "current"]
var _choice_unsaved: bool = false


## Nothing says which profile was in use (the file was lost, or never could be written): the one whose
## saves were written last, so the title never opens an empty profile as if the game were gone.
func last_played_profile() -> int:
	var best: int = 1
	var newest: int = 0
	for n: int in range(1, PROFILES + 1):
		for nm: String in _save_files(profile_dir(n)):
			if nm != ERASED_FILE and FileAccess.get_modified_time(profile_dir(n).path_join(nm)) > newest:
				newest = FileAccess.get_modified_time(profile_dir(n).path_join(nm))
				best = n
	return best


func _write_choice() -> void:
	var cf := ConfigFile.new()
	cf.set_value(CHOICE[0], CHOICE[1], profile_slot)
	DirAccess.make_dir_recursive_absolute(root_dir())
	_choice_unsaved = not SafeCfg.save_cfg(cf, root_dir().path_join(PROFILES_CFG))


## [worlds2] Switch to save profile n (1..3) and remember it. The caller reloads the Cradle profile.
func set_profile(n: int) -> void:
	finish_write()  # publish the outgoing profile's checkpoint before switching folders
	profile_slot = clampi(n, 1, PROFILES)
	DirAccess.make_dir_recursive_absolute(save_dir())
	if (DevHooks.has("fresh") or DevHooks.has("nosave")) and dev_dir == "":
		return  # dev runs never change which profile the player last used
	_write_choice()


## [worlds2] Erase every save of profile n (its worlds and profile.save), locally and in the cloud.
func delete_profile(n: int) -> void:
	finish_write()
	var dir: String = profile_dir(n)
	if not DirAccess.dir_exists_absolute(dir):
		return
	var gone: Array = []
	var newest := 0.0  # [X016] see record_erased
	for nm: String in DirAccess.get_files_at(dir):
		if nm.begins_with(ERASED_FILE):
			continue  # [O121] the record of earlier deletions stays
		if nm.ends_with(".save") or nm.ends_with(BACKUP_EXT) or nm.ends_with(".tmp"):
			newest = maxf(newest, _stamp_of(dir.path_join(nm)))
		DirAccess.remove_absolute(dir.path_join(nm))
		if nm.ends_with(".save"):
			gone.append(nm)
			SteamService.on_deleted(dir.path_join(nm))
	record_erased(dir, gone, newest)
	remove_tree(dir.path_join(History.DIR))  # [ss-damage] or the erased game comes back from a dated copy
	remove_tree(dir.path_join("album"))  # [o170] the profile's album pictures (PhotoAlbum.dir) go with it
	for c: String in SteamCloud.conflicts(dir):  # and the other computer's versions of it
		remove_tree(dir.path_join(c))


## [o170] Removes a folder and everything under it (no-op when absent).
static func remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for d: String in DirAccess.get_directories_at(path):
		remove_tree(path.path_join(d))
	for f: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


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
	var gone := erased_record(dst_root.path_join("p1"))
	var made: Array[String] = []
	for nm: String in DirAccess.get_files_at(src_dir):
		var dst: String = dst_root.path_join("p1").path_join(nm)  # [worlds2] into the first profile
		if gone.has(nm) and _stamp_of(src_dir.path_join(nm)) <= float(gone[nm]):
			continue  # erased here on purpose since (Delete takes the .demo_imported mark with it)
		if nm.ends_with(".save") and not FileAccess.file_exists(dst) and not FileAccess.file_exists(dst + ".demo_imported"):
			# Copied beside, checked, then named: a kill or a full disk half-way left a cut save under the
			# real name, which was then never copied again. One bad copy undoes this start's copies.
			var part: String = dst + ".importing"
			if DirAccess.copy_absolute(src_dir.path_join(nm), part) != OK \
					or FileAccess.get_file_as_bytes(part) != FileAccess.get_file_as_bytes(src_dir.path_join(nm)) \
					or DirAccess.rename_absolute(part, dst) != OK:
				DirAccess.remove_absolute(part)
				for d: String in made:
					DirAccess.remove_absolute(d)
				push_error("[save] the demo's saves did not copy whole: trying again next start")
				return
			made.append(dst)
	for d: String in made:
		FileAccess.open(d + ".demo_imported", FileAccess.WRITE)
		print("[save] imported demo save ", d.get_file())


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
		var mine: Array[String] = []
		var whole: bool = true
		for nm: String in files:
			# [O219] A copy is checked byte for byte (a full disk cuts it and close() reports nothing).
			# One bad copy undoes this profile's copies and leaves the marker unwritten, so the next
			# start imports the profile again instead of keeping a cut world for good.
			if DirAccess.copy_absolute(src.path_join(nm), dst.path_join(nm)) == OK \
					and FileAccess.get_file_as_bytes(dst.path_join(nm)) == FileAccess.get_file_as_bytes(src.path_join(nm)):
				mine.append(nm)
			else:
				whole = false
				DirAccess.remove_absolute(dst.path_join(nm))
		if not whole:
			for nm: String in mine:
				DirAccess.remove_absolute(dst.path_join(nm))
			push_error("[save] old flat saves of p%d did not copy whole: trying again next start" % n)
			return 0
		for nm: String in mine:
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


## Saves put back from their backup at this start: load_game tells the player.
var _from_backup: PackedStringArray = []


## Before anything reads a save: the start and the title.
func restore_profiles() -> void:
	for n: int in range(1, PROFILES + 1):
		_from_backup.append_array(restore_missing(profile_dir(n)))


## A world whose own file is gone (removed by a virus scanner or by hand, or by a game cut off between
## the renames of keep_this_game) while a whole copy lies beside it: the title called that profile
## empty, and PLAY started a new game over the backup. The newest copy, the backup or a side copy, is
## copied back, unless the player erased that game (erased.save). Returns the saves put back.
static func restore_missing(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var best: Dictionary = {}  # save path -> [copy, its stamp]
	for nm: String in DirAccess.get_files_at(dir):
		var at := nm.find(".save")
		if not nm.begins_with("slot_") or at < 0:
			continue
		var main := nm.left(at + 5)
		var ext := nm.substr(at + 5)
		if ext != BACKUP_EXT and (not ext.begins_with(OTHER_EXT) or ext.ends_with(".tmp") or ext.ends_with(BACKUP_EXT)):
			continue
		var path := dir.path_join(main)
		if FileAccess.file_exists(path + ".tmp") or FileAccess.file_exists(path) or main == "slot_%d.save" % CradleMode.LEGACY_CHALLENGE_SLOT:
			continue
		var d := read_dict(dir.path_join(nm))
		if d.is_empty() or not well_formed(d):
			continue
		var stamp := float(d["saved_unix"]) if _number(d.get("saved_unix")) else 0.0
		var gone := erased_at(dir, main)
		if gone > 0.0 and stamp <= gone:
			continue
		if not best.has(path) or stamp > float(best[path][1]):
			best[path] = [dir.path_join(nm), stamp]
	for path: String in best:
		if FileAccess.file_exists(path):  # another window was between its two renames
			continue
		var copy := str(best[path][0])
		if DirAccess.copy_absolute(copy, path) == OK and md5_of(path) == md5_of(copy):
			out.append(path)
			push_warning("[save] %s was gone: %s is the save again" % [path, copy.get_file()])
		else:
			DirAccess.remove_absolute(path)
	return out


static func _save_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	if DirAccess.dir_exists_absolute(dir):
		for nm: String in DirAccess.get_files_at(dir):
			if nm.ends_with(".save"):
				out.append(nm)
	return out


## What load_game has to tell the player about a damaged file. The HUD does not exist yet while a
## save is read, so the line waits until the loading screen is gone.
var damage_notice: String = ""
var _notice_wait: float = 0.0
const NOTICE_DELAY: float = 2.0


func _tell_damage(delta: float) -> void:
	if damage_notice == "" or loading() or _on_title():
		return
	# Nor over the opening film, whose captions stand in the same place. intro_done is already set
	# while the pod still falls, so the film itself is asked too.
	if not GameState.flags.get("intro_done", false) or StoryScene.busy(get_tree().current_scene):
		return
	_notice_wait -= delta
	if _notice_wait <= 0.0:
		EventBus.toast.emit(damage_notice, "story")
		damage_notice = ""


## [ss-damage] The title has no HUD to show a toast: it says it beside Continue (ui/main_menu.gd),
## and the game says it again once it is on screen.
func _on_title() -> bool:
	var sc: Node = get_tree().current_scene
	return sc != null and sc.scene_file_path.ends_with("main_menu.tscn")


## [ss-damage] Adds a line to what the player is told once the game is on screen.
func tell_later(text: String) -> void:
	if text != "" and not text in damage_notice:
		damage_notice = text if damage_notice == "" else damage_notice + "\n" + text
	_notice_wait = NOTICE_DELAY


## [ss-damage] What the title says beside Continue, after CradleMode.read_continue_save chose the save.
func title_damage() -> String:
	var lines: Array[String] = []
	var src := History.source(slot_path())
	var none: String = ""
	if src["from"] == "none" and src["damaged"]:
		none = tr("The first save of this game was cut short. The game will start from the beginning.") if CradleMode.is_cut_landing(0) \
				else tr("Couldn’t read this save. Your files are unchanged.")
	for t: String in [damage_notice, damage_text(slot_path(), true), none]:
		if t != "":
			lines.append(t)
	return "\n".join(lines)


## [ss-damage] What happened to the save or profile at `path` when it was last read, "" when nothing
## did. `ahead`: on the title, before Continue loads it.
func damage_text(path: String, ahead: bool = false) -> String:
	var src := History.source(path)
	var when := History.age(src["stamp"])
	var prof: bool = path.get_file() == CradleMode.PROFILE_FILE
	match str(src["from"]):
		"none":
			return tr("A save file was damaged and could not be opened. It is kept, and a new game has started.") if not ahead and not prof else ""
		"loose":
			return tr("Your profile was damaged and there was no older copy. It was loaded as it is, and some of it may be wrong.") if prof \
				else tr("A save file was damaged, and there was no older copy. It was loaded as it is, so some of it may be wrong. The damaged file is kept.")
	if not src["damaged"] and str(src["from"]) != "history":
		return ""
	if not src["damaged"]:
		return (tr("Your profile file was missing. A copy from {age} was loaded.") if prof \
			else tr("Your save file was missing. A copy from {age} was loaded.")).format({"age": when})
	if prof:
		return tr("Your profile was damaged. A copy from {age} was loaded. The damaged file is kept.").format({"age": when})
	if ahead:
		return tr("Your save was damaged. Continue loads a copy from {age}. The damaged file is kept.").format({"age": when})
	if str(src["from"]) == "history":
		return tr("Your save was damaged. A copy from {age} was loaded. The damaged file is kept.").format({"age": when})
	return tr("A save file was damaged, so the save before it was loaded. The damaged file is kept.")


## [ss-damage] A world that stopped half way while it was built from a save (a script error on a
## value inside it) has only part of the game in it. It is never saved: the older copy is loaded.
var _building: String = ""  # the save the scene is building from (scenes/slice_orbit.gd)
var _building_stamp: float = 0.0
var _half_built: bool = false
var _went_back: Dictionary = {}  # paths an older copy was loaded for: once each, or it could go on for ever


func build_begins(from_save: bool) -> void:
	_building = slot_path() if from_save and has_save() else ""
	_building_stamp = GameState.saved_unix
	_half_built = false


func build_done() -> void:
	_building = ""


## scenes/slice.gd, once the build has returned, whether it reached its end or not.
func build_over() -> void:
	_half_built = _building != ""


## The first save after a load came out far smaller than what was loaded (History.shrunk): the file is
## untouched and the copy before it gets its turn.
func _go_back(path: String, first: Dictionary) -> void:
	if path != slot_path():  # the save on leaving for another planet: that file stays as it was
		return
	_building = path
	_building_stamp = first["stamp"]
	_half_built = true


func _load_older() -> void:
	if _building != slot_path():
		build_begins(false)
		return
	_went_back[_building] = true
	var path := _building
	_building = ""
	_half_built = false
	finish_write()
	History.failed(path, _building_stamp)
	var kept := set_aside(path, path)
	push_warning("[save] the world in %s could not be built: kept as %s" % [path.get_file(), kept.get_file()])
	if FileAccess.file_exists(path + ".tmp"):
		set_aside(path + ".tmp", path)
	var t := History.bring_back(path)
	if t > 0.0:
		tell_later(tr("Your save could not be opened fully. A copy from {age} was loaded instead. The save is kept.").format({"age": History.age(t)}))
		Loader.goto("res://scenes/slice.tscn")
	else:
		DirAccess.rename_absolute(kept, path)
		tell_later(tr("Your save could not be opened fully, and there was no older copy. Nothing in it was changed."))
		Loader.goto("res://scenes/main_menu.tscn")


func _process(delta: float) -> void:
	if _half_built and not loading():
		_load_older()
		return
	_tell_damage(delta)
	# Not over a paused game: a screen that ends by itself (the credits) would go on under the question,
	# which then paused the game again for good.
	if apart and not write_failed and not get_tree().paused and Time.get_ticks_msec() >= _ask_from and _can_ask():
		_ask_apart()
	_watch.tick(delta)
	if _write_task >= 0 and WorkerThreadPool.is_task_completed(_write_task):
		finish_write()
	if _late_save:
		_save_late()
	_timer += delta
	if _timer >= AUTOSAVE_INTERVAL and _write_task < 0:  # a slow disk: never stand and wait for the save before
		_timer = 0.0
		save_game(true, true)  # [v5load] the autosave writes its file on a worker thread


# [v5load] The autosave in play: gathering the state stays on the main thread, but turning it
# into JSON, compressing it and writing the file (most of a 55 ms frame once a minute, more on a
# late save) runs on a worker thread. Every other save (quit, focus loss, travel, the menu) is
# synchronous as before, and first waits for a background write still in flight.
var _watch := SaveWatch.new()
var _write_task: int = -1
var _write_box: Array = [false, false]  # written, and written to the side copy (_write_side)
var _write_path: String = ""
var _write_side: String = ""
var _write_parts: Dictionary = {}
var _write_first: Dictionary = {}  # [ss-damage] History.take
## [x004] While true (the autosave's gather), a large section may be handed to the save thread:
## persist_save puts a GardenSaveJob's shell in GameState and registers the job with
## defer_to_worker(); the worker builds the real section and splices it in before the JSON.
var gathering_for_worker: bool = false
var _gather_jobs: Array = []
var _write_jobs: Array = []


## [x004] Called from persist_save during the autosave's gather (gathering_for_worker).
func defer_to_worker(job: GardenSaveJob) -> void:
	_gather_jobs.append(job)


## Waits for a background autosave's file (if any) and announces it. Safe to call any time.
func finish_write() -> void:
	if _write_task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_write_task)
	_write_task = -1
	var parts := _write_parts
	_write_parts = {}
	for j: GardenSaveJob in _write_jobs:  # [x004] the hub dict gets this frame's real garden back
		j.land()
	_write_jobs = []
	_landed(bool(_write_box[0]), _write_path, _write_side if bool(_write_box[1]) else "", parts, _write_first)


## What a finished write means for the game. `side`: the copy it went to instead of `path`.
## True only when the save itself was written: a purchase or a launch may count on nothing less.
func _landed(ok: bool, path: String, side: String, parts: Dictionary, first: Dictionary = {}) -> bool:
	if side == "":
		if ok:
			_saved(path, parts, first)
		elif first.has("go_back"):
			_go_back(path, first)
		else:
			_failed()
		return ok
	apart = true
	_sides[path] = side
	_side_ok[path] = ok
	if not ok:
		_failed()
		return false
	_fail_quiet_until = 0
	write_failed = false
	if not parts.is_empty() and path == slot_path():
		CradleMode.profile[CradleMode.CampaignParts.KEY] = parts
	CradleMode.save_profile()  # next to its world, in a side copy as well
	return false


# Two games on one save: the player started the game twice, or a sync tool put another computer's
# save in place while playing. There is no lock file, so a killed game can never lock anybody out.
# Instead each game remembers which file it last read or wrote. A save that is a different one by
# now holds progress this game has never seen: it is left alone, this game's own progress goes
# to a copy next to it (<name>.other-...), and the player chooses which one goes on. The other one stays
# on disk as a copy. A world slot and its profile are one set: they are kept apart together.

## The side copies: <save>.other-<date>-<time>-<process>, so two windows never pick the same name.
const OTHER_EXT: String = ".other"
## path -> md5 of the file this game last read or wrote there, "" when there was none. A path that
## is not in it has never been looked at. The autosave's thread uses it too.
static var _seen: Dictionary = {}
static var _seen_lock := Mutex.new()
## True while this game's progress goes to side copies, until the player has chosen.
var apart: bool = false
var _sides: Dictionary = {}  # save path -> its side copy
var _side_ok: Dictionary = {}  # save path -> whether the last write of its side copy reached the disk
var _apart_box: ChoiceBox
var _ask_from: int = 0  # play time (ms) before which the question does not come back by itself
const ASK_AGAIN_MS: int = 10000
var _to_title: Callable = func() -> void: Loader.goto("res://scenes/main_menu.tscn")


static func saw(path: String, md5: String) -> void:
	_seen_lock.lock()
	_seen[path] = md5
	_seen_lock.unlock()


static func md5_of(path: String) -> String:
	return FileAccess.get_md5(path) if FileAccess.file_exists(path) else ""


## No file is there, and this game is about to start one: one that turns up later is not its own.
static func saw_none(path: String) -> void:
	if not FileAccess.file_exists(path):
		saw(path, "")


static func _known(path: String) -> Variant:
	_seen_lock.lock()
	var md5: Variant = _seen.get(path)
	_seen_lock.unlock()
	return md5


## True when the file at `path` is not the one this game last read or wrote. A file that cannot be
## opened just now counts as unchanged (writing keeps it as the backup).
static func changed_outside(path: String) -> bool:
	var known: Variant = _known(path)
	if known == null:
		return false
	var now := md5_of(path)
	return now != "" and now != known


## True when another game's save is at `path`. A file damaged since the last save is not one: it is
## moved out of the way, so it does not push the good backup out.
static func taken(path: String) -> bool:
	if path == "":
		return false
	if _others_tmp(path):
		return true
	if not changed_outside(path):
		return false
	if read_dict(path).is_empty():
		push_warning("[save] %s was damaged while playing: kept as %s" % [path, set_aside(path, path).get_file()])
		return false
	return true


## True when another game's newer save lies under the temp name because its last rename was refused
## (newer_tmp). The next write here would go over it.
static func _others_tmp(path: String) -> bool:
	var tmp := path + ".tmp"
	return FileAccess.file_exists(tmp) and md5_of(tmp) != str(_known(tmp)) and not newer_tmp(path).is_empty()


## For a reader (the title): another game wrote here since this one read it.
static func touched(path: String) -> bool:
	return changed_outside(path) or _others_tmp(path)


static func _free_side(path: String) -> String:
	var when := Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "-")
	var stem := "%s%s-%s-%d" % [path, OTHER_EXT, when, OS.get_process_id()]
	var to := stem
	var n := 2
	while FileAccess.file_exists(to):
		to = "%s.%d" % [stem, n]
		n += 1
	return to


func _side_of(path: String) -> String:
	return str(_sides[path]) if _sides.has(path) else _free_side(path)


## Writes `d` to `path`, or to `side` when this game is apart or another game's save is at `path`.
## Returns [written, went to the side copy]. The autosave's thread uses it.
## `first`, `at`: a world's, for the dated copies (systems/save_history.gd); a side copy gets none.
static func _write_save(path: String, side: String, d: Dictionary, aside: bool, first: Dictionary = {}, at: float = 0.0) -> Array:
	if not aside and not taken(path):
		if not History.before_write(path, first, d):
			return [false, false]
		if write_dict(path, d, true):
			if at > 0.0:
				History.after_write(path, at)
			return [true, false]
		if not taken(path):  # taken by now: the other game saved while this one was writing
			return [false, false]
	return [write_dict(side, d), true]


## CradleMode.save_profile's write. False also when it went to the side copy.
func write_profile(path: String, d: Dictionary) -> bool:
	var side := _side_of(path)
	var r := _write_save(path, side, d, apart)
	if not r[1]:
		return r[0]
	apart = true
	_sides[path] = side
	_side_ok[path] = r[0]
	return false


func _can_ask() -> bool:
	return (enabled or dev_dir != "") and not loading() and not PerfBench.active \
		and not _mid_launch() and not in_flight() and CreditsRoll.playing == 0 \
		and (not is_instance_valid(_apart_box) or _apart_box.is_queued_for_deletion()) \
		and (not is_instance_valid(_quit_box) or _quit_box.is_queued_for_deletion())


func _ask_apart() -> void:
	_apart_box = ChoiceBox.ask("", tr("This game was also saved in another window. Which one do you want to keep playing? A copy of the other one stays in the save folder."),
		[tr("Keep this game"), tr("Open the other game")], true)
	_apart_box.chosen.connect(func(i: int) -> void:
		if i == 0:
			keep_this_game()
		elif use_other_game():
			Demo.close_end_screen()  # it lies over every scene
			get_tree().paused = false
			EventBus.ui_modal_changed.emit(false)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_to_title.call())


## Quit in a menu: true when the player has to choose first (the question is on the screen). Where
## nothing can be saved anyway (a launch, a flight) Quit leaves as it always did.
func ask_before_leaving() -> bool:
	if not apart or write_failed:
		return false
	if is_instance_valid(_apart_box) and not _apart_box.is_queued_for_deletion():
		return true
	if not _can_ask():
		return false
	_ask_apart()
	return true


## Both answers begin here: this game's world and profile as they are now, whole in their side copies.
## False when one of them is not on the disk: then nothing may be moved or left.
func _own_copies() -> bool:
	finish_write()
	var need: Array[String] = [slot_path()]
	if CradleMode.persist:
		need.append(CradleMode.profile_path())
	for path: String in need:
		_side_ok.erase(path)
	_fail_quiet_until = 0
	save_game()
	for path: String in need:
		if _side_ok.get(path) != true or not FileAccess.file_exists(str(_sides.get(path, ""))):
			_failed()
			return false
	return true


static func _move(from: String, to: String, done: Array) -> bool:
	if DirAccess.rename_absolute(from, to) != OK:
		return false
	done.append([from, to])
	return true


## This game is the save from here on: every file of the other one moves to a side name, then this
## game's copies take their places. All of it or nothing: one refused rename takes the others back.
func keep_this_game() -> bool:
	if not _own_copies():
		return false
	var done: Array = []  # [from, to] of every rename
	var was: Dictionary = {}  # save path -> [where its file went, what this game knew of that file]
	var ok := true
	for path: String in _sides:
		var mine := str(_sides[path])
		if not FileAccess.file_exists(mine):
			continue  # nothing to put there: the other game's file stays
		if _others_tmp(path):
			ok = _move(path + ".tmp", _free_side(path), done)
		if ok and FileAccess.file_exists(path):
			var to := _free_side(path)
			ok = _move(path, to, done)
			was[path] = [to, _known(path)]
		ok = ok and _move(mine, path, done)
		if not ok:
			break
	if not ok:
		for i: int in range(done.size() - 1, -1, -1):
			# Never over a file the other game has written there meanwhile.
			if FileAccess.file_exists(done[i][0]) or DirAccess.rename_absolute(done[i][1], done[i][0]) != OK:
				push_error("[save] %s stays as %s" % [done[i][0], done[i][1]])
		_ask_from = Time.get_ticks_msec() + ASK_AGAIN_MS
		EventBus.toast.emit(tr("Another program is using the save file. Nothing was changed. You will be asked again."), "warn")
		return false
	for path: String in _sides:
		if not FileAccess.file_exists(str(_sides[path])) and FileAccess.file_exists(path):
			saw(path, md5_of(path))
			for ext: String in [BACKUP_EXT, ".tmp"]:
				DirAccess.remove_absolute(str(_sides[path]) + ext)
			RemoteProgress.forget(path)
			SteamService.on_saved(path)
		if was.has(path):
			if md5_of(was[path][0]) == was[path][1]:  # this game's own save before: its usual backup
				DirAccess.remove_absolute(path + BACKUP_EXT)
				DirAccess.rename_absolute(was[path][0], path + BACKUP_EXT)
			else:
				print("[save] the other game's %s is kept as %s" % [path.get_file(), str(was[path][0]).get_file()])
	drop_sides()
	EventBus.game_saved.emit()
	return true


## The other game is the save. This one's last state stays in its side copy and nothing more of it is
## written: the caller goes to the title. False (and the game goes on) without that copy.
func use_other_game() -> bool:
	if not _own_copies():
		return false
	enabled = false
	rejoin()
	return true


## The side copies are settled: answered, read again from the files, or a new game. The files stay.
func drop_sides() -> void:
	apart = false
	_sides = {}
	_side_ok = {}
	_ask_from = 0


## The title: no game is running here any more, so memory follows the files again.
func rejoin() -> void:
	finish_write()
	if not apart:
		return
	# Also forgets the side copies (drop_sides).
	CradleMode.reload_for_profile()


## Play time (ms) until which a failed save is not announced again.
const FAIL_REPEAT_MS: int = 300000
var _fail_quiet_until: int = 0
## The last write to disk failed, so what happened since the save before it is not kept.
var write_failed: bool = false


## The last save is still whole, but nothing since then is kept: the player has to know, or hours
## of play go with the window. Said at once, then every few minutes while it goes on.
func _failed() -> void:
	write_failed = true
	if Time.get_ticks_msec() < _fail_quiet_until:
		return
	_fail_quiet_until = Time.get_ticks_msec() + FAIL_REPEAT_MS
	EventBus.toast.emit(tr("The game could not be saved. Check for free disk space."), "warn")
	Audio.play("buzz", 1.0, -8.0)


func _saved(path: String, parts: Dictionary, first: Dictionary = {}) -> void:
	if first.has("lost"):  # [ss-damage]
		tell_later(tr("Part of your save could not be read, and the game went on without it. The save from before is kept."))
	RemoteProgress.forget(path)  # [O180] the forecast cache's mtime key has 1 s resolution
	if not parts.is_empty() and path == slot_path():
		# Publish only a completed checkpoint. A surviving world receipt
		# can repair a missed profile write on the next load.
		CradleMode.profile[CradleMode.CampaignParts.KEY] = parts
		CradleMode.save_profile()
	elif CradleMode.unsaved:
		CradleMode.save_profile()
	# What a full disk refused earlier goes out with the next save that works.
	if _choice_unsaved:
		_write_choice()
	if Settings.unsaved:
		Settings.save_settings()
	if CradleMode.unsaved:  # the planets, the drive and the Heirlooms live in the profile, not in the world
		_failed()
	else:
		_fail_quiet_until = 0
		write_failed = false
	SteamService.on_saved(path)
	EventBus.game_saved.emit()


func _exit_tree() -> void:
	finish_write()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			save_game()
			# The engine quits right after this notification, unless it is told not to.
			get_tree().auto_accept_quit = not _hold_quit()
		NOTIFICATION_APPLICATION_PAUSED:
			save_game()
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_save_unfocused()
		NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_IN:
			_late_save = false  # he plays on, and the autosave goes on


## Every alt-tab sends both focus notices, and each wrote the whole save on the main thread: on a
## finished planet the game stood still for two seconds, and both copies on disk (the save and its
## .bak) were of the same moment. The game runs on without the focus, so this save is written on the
## save thread like the autosave, and once is enough: not while a save is being written, and not
## within FOCUS_GAP_MS of the state the last good one holds. Quitting always saves everything.
const FOCUS_GAP_MS: int = 10000
var _gathered_ms: int = -FOCUS_GAP_MS  # when the state of the last save was taken
var _gathered_path: String = ""


## Windows never tells the game that it shuts down (Godot passes no WM_QUERYENDSESSION on), and ends it.
## The loss of the focus, as the Start menu opens, is all that comes before. So what was played since a
## save that is too young, or still being written, is saved a moment later while the focus stays away.
const LATE_SAVE_MS: int = 2000
var _late_save: bool = false


func _save_unfocused() -> void:
	var age: int = Time.get_ticks_msec() - _gathered_ms
	if _write_task >= 0 or (not write_failed and _gathered_path == slot_path() and age < FOCUS_GAP_MS):
		_late_save = _late_save or age > 500  # the second notice of one alt-tab has nothing new
		return
	_late_save = false
	save_game(true, true)


func _save_late() -> void:
	if _write_task >= 0 or Time.get_ticks_msec() - _gathered_ms < LATE_SAVE_MS:
		return
	_late_save = false
	save_game(true, true)


var _quit_box: ChoiceBox


## The window's close button and Cmd+Q, with a game that could not be written: say so once and stay,
## as Quit in the pause menu does (ui/pause_menu.gd). A second close request always leaves. The same
## for a game that was also saved in another window: the player chooses first.
func _hold_quit() -> bool:
	if apart and not write_failed and _can_ask():
		_ask_apart()
		return true
	if not write_failed or loading() or _on_title() or not (enabled or dev_dir != ""):  # the title has nothing to save
		return false
	if is_instance_valid(_quit_box) and not _quit_box.is_queued_for_deletion():
		return false
	_quit_box = ChoiceBox.ask("", tr("The game could not be saved. Check for free disk space."),
		[tr("Keep playing"), tr("Quit without saving")], true)
	_quit_box.chosen.connect(func(i: int) -> void:
		if i == 1:
			FirstPicture.quit_game())
	return true


## True while a rocket hop between hubs is in the air (planet/sites/hub_hop.gd). Lumi is 45 m up
## between two pads and the rocket still stands on the pad it left: a save then (the window closed
## mid-flight) loaded Lumi by the far hub with the rocket back at the hub he left. The last
## autosave (before the flight) is the consistent one; the next comes after the landing.
func in_flight() -> bool:
	for n: Node in get_tree().get_nodes_in_group(&"hub_hop"):
		if n.get("flying") == true:
			return true
	return false


func _mid_launch() -> bool:
	var sc: Node = get_tree().current_scene
	return sc != null and sc.get("launching") == true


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
	if loading() or _on_title():  # --save-dir saves without `enabled`: the title's blank game went over the save
		return false
	if _half_built:  # [ss-damage] never over the file the world could not be built from
		return false
	if PerfBench.active:  # [perf] the speed test plays a route and puts the game back: nothing of it is saved
		return false
	finish_write()
	var h: int = Hitch.t()
	if gather:
		# [beat] Not mid-launch: Lumi is on the lift with the cells already spent; the last autosave
		# (or the save travel_to writes on arrival) is the consistent one.
		if _mid_launch() or in_flight():
			return false
		_gather_jobs = []
		gathering_for_worker = background  # [x004] only the autosave hands the garden to its thread
		get_tree().call_group("persist", "persist_save")
		gathering_for_worker = false
	# [X016] A new game in an erased slot is stamped after the deletion record (to_dict adds 1 s).
	var gone := erased_at(slot_path().get_base_dir(), slot_path().get_file())
	if gone > 0.0 and is_finite(GameState.saved_unix) and GameState.saved_unix < gone:
		GameState.saved_unix = gone
	var d: Dictionary = GameState.to_dict()
	var path: String = slot_path()
	var prof: String = CradleMode.profile_path() if CradleMode.persist else ""
	var side := _side_of(path)  # used only when another game's save is at `path`
	_gathered_ms = Time.get_ticks_msec()
	_gathered_path = path
	var parts := CradleMode.CampaignParts.stamp(d)
	CradleMode.ProfileEcho.stamp(d)
	var first := History.take(path)  # [ss-damage] the file this session loaded: its first rewrite keeps a copy
	if not first.is_empty():
		first["may_go_back"] = not _went_back.has(path)
	var at: float = GameState.saved_unix
	if background:
		# The profile is looked at here: the main thread may write it while the save thread runs.
		var box: Array = [false, apart or taken(prof)]
		var jobs: Array = _gather_jobs
		_gather_jobs = []
		_write_box = box
		_write_path = path
		_write_side = side
		_write_parts = parts
		_write_first = first
		_write_jobs = jobs
		# [x004] The garden is built here, off the main thread, from copies taken in this frame;
		# the dictionary is emptied here too, so its 80 MB are not freed on the main thread.
		_write_task = WorkerThreadPool.add_task(func() -> void:
			GardenSaveJob.finish(d, jobs)
			var r := SaveManager._write_save(path, side, d, box[1], first, at)
			box[0] = r[0]
			box[1] = r[1]
			d.clear(), true, "autosave")  # high: a low one waits behind every shader still compiling
		Hitch.mark("autosave gather", h)
		return true
	var r := _write_save(path, side, d, apart or taken(prof), first, at)
	Hitch.mark("save", h)
	return _landed(r[0], path, side if r[1] else "", parts, first)


func load_game() -> bool:
	finish_write()  # [v5load]
	var path: String = slot_path()
	saw_none(path)
	_gathered_path = ""  # another game may be loaded: the next focus loss saves
	if not has_save():
		return false
	# The newest copy that reads and has a save's shape: the file, then the .tmp a crash between
	# the two renames leaves ([beat]), then the save before it (BACKUP_EXT).
	var old_md5 := md5_of(path)  # before they are read: a save landing in between is then a change
	var tmp_md5 := md5_of(path + ".tmp")
	saw(path + ".tmp", tmp_md5)
	var d: Dictionary = newer_tmp(path)
	var damaged := false
	var loose := {}  # reads, but its checksum is wrong: only when no copy is whole
	if not d.is_empty():
		# The save under its temp name is the newest whole one (see newer_tmp): finish its two
		# renames now, as write_dict would have. A file still held open keeps its name for this run.
		DirAccess.remove_absolute(path + BACKUP_EXT)
		if DirAccess.rename_absolute(path, path + BACKUP_EXT) == OK:
			DirAccess.rename_absolute(path + ".tmp", path)
		var renamed := not FileAccess.file_exists(path + ".tmp")
		saw(path, tmp_md5 if renamed else old_md5)
		saw(path + ".tmp", "" if renamed else tmp_md5)
	var from := ""
	if d.is_empty():
		# [ss-damage] The file, or the newest whole copy of it: its .tmp, its backup or a dated one.
		var best := History.choose(path, func(it: Dictionary) -> bool: return well_formed(it) and not History.stray(path, it))
		d = best["data"]
		from = best["from"]
		damaged = not (best["damaged"] as Array).is_empty()
		for ext: String in best["damaged"]:
			if loose.is_empty() and d.is_empty():
				loose = _loose(path + ext)
			# Out of the way, so no later save rotates over the good backup, or deletes an unreadable
			# backup that may be partly recoverable. A half-written .tmp is left where it is.
			if ext != ".tmp":
				var kept := set_aside(path + ext, path)  # [O126] never over an older .broken
				push_warning("[save] %s could not be read: kept as %s, loading the copy before it if there is one" % [path + ext, kept.get_file()])
		if from == "":
			saw(path, old_md5)
		elif from == "history":  # back in place as the save
			if History.put(best["file"], path):
				saw(path, md5_of(path))
			else:
				write_dict(path, d)
			push_warning("[save] %s: loaded the dated copy %s" % [path.get_file(), str(best["file"]).get_file()])
		elif from != "none":  # back under the save's own name: has_save() and the title look for that
			var md5 := tmp_md5 if from == ".tmp" else md5_of(path + from)
			DirAccess.rename_absolute(path + from, path)
			saw(path, md5)
		elif not loose.is_empty():
			d = loose
			from = "loose"
			write_dict(path, d)  # the damaged file itself is kept as .broken
	History.note(path, from if not d.is_empty() else "none", damaged, d)
	if damaged:
		tell_later(damage_text(path))
	if d.is_empty():
		saw_none(path)
		return false
	if _from_backup.has(path):
		_from_backup.remove_at(_from_backup.find(path))
		tell_later(tr("A save file was missing. The copy saved before it was loaded."))
	History.loaded(path, d)
	if int(d.get("version", 0)) > GameState.SAVE_VERSION:
		# A save from a newer build (Steam Cloud, a second machine): this build loads what it knows
		# and its next save would drop the rest for good. The newer file stays next to the slot.
		var newer: String = "%s.v%d" % [path, int(d["version"])]
		if not FileAccess.file_exists(newer):
			DirAccess.copy_absolute(path, newer)
		push_warning("[save] %s is from a newer version (%d > %d): a copy stays as %s" % [path, int(d["version"]), GameState.SAVE_VERSION, newer.get_file()])
		if damage_notice == "":
			damage_notice = tr("This save is from a newer version of the game, so some of it may be missing here. A copy of it is kept.")
			_notice_wait = NOTICE_DELAY
	if CradleMode.recovered_notice != "":
		if damage_notice == "":
			damage_notice = CradleMode.recovered_notice
			_notice_wait = NOTICE_DELAY
		CradleMode.recovered_notice = ""
	d = migrate(d)
	History.weigh_loaded(path, d)  # [ss-damage] the first save compares itself with this
	GameState.from_dict(d)
	# [x007] A world file and its profile can be of different ages (.bak fallback, cloud copy):
	# apply the other half of every settlement only one of them recorded. Before the shared Parts
	# wallet is restored, which then replaces the world's Parts with the newer receipt.
	# [X015] After O135's settle_paid_drive, which charges an older world for the same drive token
	# first; reconcile's drive half then sees the token and skips (no double charge).
	Homeward.settle_paid_drive()
	Settlement.reconcile(d)
	CradleMode.CampaignParts.restore(d)
	Pace.sync_flags()  # [pace]
	EventBus.game_loaded.emit()
	return true


func delete_save(s: int = -1) -> void:
	finish_write()  # [v5load]
	var path: String = slot_path(s)
	RemoteProgress.forget(path)  # [O180] a slot reused by a new campaign is read again
	var dir: String = path.get_base_dir()
	var removed := false
	var newest := 0.0  # [X016] the erased copies' own newest stamp (see record_erased)
	if DirAccess.dir_exists_absolute(dir):
		for nm: String in DirAccess.get_files_at(dir):  # or the erased game comes back from an older copy
			var ext: String = nm.to_lower().trim_prefix(path.get_file())  # [O217] a folding disk's other spelling is the same file
			if ext != nm.to_lower() and (ext in [".tmp", BACKUP_EXT] or ext.begins_with(BROKEN_EXT) or ext.begins_with(OTHER_EXT) or (ext.begins_with(".v") and ext.substr(2).is_valid_int())):  # [O126] .broken, .broken.2, ...
				newest = maxf(newest, _stamp_of(dir.path_join(nm)))
				removed = DirAccess.remove_absolute(dir.path_join(nm)) == OK or removed
	var older := History.forget(path)  # [ss-damage] the dated copies
	newest = maxf(newest, older)
	removed = removed or older > 0.0
	if FileAccess.file_exists(path):
		newest = maxf(newest, _stamp_of(path))
		DirAccess.remove_absolute(path)
		SteamService.on_deleted(path)  # [steam]
		removed = true
	if removed:
		record_erased(dir, [path.get_file()], newest)
	# [o170] The erased world's album pictures: the next world in this slot draws the same seed and
	# would otherwise find them at the same paths.
	remove_tree(dir.path_join("album").path_join("slot_%d" % (slot if s < 0 else s)))


## [O121] What the player erased on purpose, kept next to the saves (and synced like one):
## {"saved_unix", "erased": {file name: unix time}}. Without it a deletion leaves exactly the
## files a sync or outside loss leaves, and another computer's cloud sync uploads the erased
## files again. It only says what is gone on purpose: it never restores or imports anything.
const ERASED_FILE: String = "erased.save"


## [X016] A file's saved_unix (0 when unreadable).
static func _stamp_of(path: String) -> float:
	var v: Variant = read_dict(path).get("saved_unix", 0.0)
	return float(v) if _number(v) else 0.0


static func erased_record(dir: String) -> Dictionary:
	var e: Variant = read_dict(dir.path_join(ERASED_FILE)).get("erased")
	var out := {}
	if e is Dictionary:
		for nm: Variant in e:
			if nm is String and _number(e[nm]):
				out[nm] = float(e[nm])
	return out


## When `name` in `dir` was last erased on purpose, 0 if never. A copy saved after that is live.
static func erased_at(dir: String, name: String) -> float:
	return float(erased_record(dir).get(name, 0.0))


## [X016] `newest`: the highest saved_unix among the erased copies. O110 lets a stamp run ahead of
## this computer's clock (a save loaded from a computer whose clock is ahead, or several saves in
## one second), and SteamCloud treats a copy stamped after the record as live: the record is
## never older than what it erases.
static func record_erased(dir: String, names: Array, newest: float = 0.0) -> void:
	if names.is_empty():
		return
	var e := erased_record(dir)
	var t := maxf(Time.get_unix_time_from_system(), newest if is_finite(newest) else 0.0)
	for nm: String in names:
		e[nm] = t
	var path := dir.path_join(ERASED_FILE)
	if write_dict(path, {"version": 1, "saved_unix": t, "erased": e}):
		SteamService.on_saved(path)


## The save written before the current one stays next to it as <name>.bak: what load_game and the
## title fall back to when the newest file cannot be read (a crash or a full disk mid-write, a
## damaged file). <name>.broken is an unreadable file moved out of the way by load_game.
const BACKUP_EXT: String = ".bak"
const BROKEN_EXT: String = ".broken"


## [O126] Moves an unreadable file out of the way as <save>.broken, or <save>.broken.2, .3, ...
## when an older one is already there: a second damaged write must never delete the first
## (it may be the only evidence, or the only partly recoverable copy, of an earlier loss).
## Returns the path used.
static func set_aside(from: String, save_path: String) -> String:
	var to := save_path + BROKEN_EXT
	var n := 2
	while FileAccess.file_exists(to) or DirAccess.dir_exists_absolute(to):
		to = "%s%s.%d" % [save_path, BROKEN_EXT, n]
		n += 1
	DirAccess.rename_absolute(from, to)
	return to


## `guard`: not over a save another game put at `path` while this one was being built (_write_save).
static func write_dict(path: String, d: Dictionary, guard: bool = false) -> bool:
	var tmp: String = path + ".tmp"
	if GardenSaveJob.holds_shell(d):  # [x004] a garden left unbuilt: never write that file
		push_error("Save still holds a garden placeholder, the last save is kept: %s" % path)
		return false
	SaveNumbers.clean(d)
	var bytes: PackedByteArray = SaveSum.seal(json_bytes(d))
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		push_error("Could not open save for writing: %s" % tmp)
		return false
	f.store_buffer(bytes)
	f.close()
	# The compressed file reaches the disk at close(), which reports nothing: read it back. A write
	# that did not land whole (disk full) must never replace the save that is there.
	# The file's own length and end first: reading a cut file back can hand out the very bytes just
	# written, still lying in freed memory (one cut write in four passed the comparison below).
	var complete: bool = SteamCloud.complete_save(FileAccess.get_file_as_bytes(tmp))
	var back := FileAccess.open_compressed(tmp, FileAccess.READ, FileAccess.COMPRESSION_ZSTD) if complete else null
	if back == null or back.get_length() != bytes.size() or back.get_buffer(bytes.size()) != bytes:
		push_error("Save did not reach the disk whole, the last save is kept: %s" % tmp)
		if back != null:
			back.close()  # Windows does not delete a file that is still open either
		back = null
		DirAccess.remove_absolute(tmp)
		return false
	back.close()  # Windows does not rename a file that is still open, and `back = null` alone left it open
	back = null
	if guard and changed_outside(path):
		DirAccess.remove_absolute(tmp)
		return false
	# Write-then-rename so a crash mid-save never corrupts the previous save, which stays as .bak.
	if FileAccess.file_exists(path) and not (whole_file(path + BACKUP_EXT) and spare_kept(path)):
		DirAccess.remove_absolute(path + BACKUP_EXT)
		if DirAccess.rename_absolute(path, path + BACKUP_EXT) != OK:
			# [O218] The rename was refused: keep the previous checkpoint as the backup by copying it
			# (a file held open for reading still copies) before it is replaced below.
			DirAccess.copy_absolute(path, path + BACKUP_EXT)
			DirAccess.remove_absolute(path)
	var md5 := md5_of(tmp)
	if DirAccess.rename_absolute(tmp, path) != OK:
		saw(tmp, md5)  # it stays as the newest save (newer_tmp), and it is this game's own
		return false
	saw(path, md5)  # this game's own file (see changed_outside)
	return true


## Godot never asks the disk to finish a write (no fsync; there is no call for it), so a power cut can
## bring back a file written in the last half minute as empty or zeros, although its rename is there. Two
## saves within seconds (focus loss, pause, quit; a planet trip writes the profile five times) made both
## the save and its .bak that young, and the whole game was gone. So a file younger than SPARE_S is
## replaced in place and the older .bak stays, for SPARE_MAX_MS at most while saves keep coming that fast.
const SPARE_S: int = 45  # over Linux's 30 s write-back, under the autosave's 60
const SPARE_MAX_MS: int = 600000
static var _spare_since: Dictionary = {}
static var _spare_lock := Mutex.new()  # the autosave writes on its own thread


## True when the .bak beside `path` must stay because `path` itself was written only seconds ago.
static func spare_kept(path: String) -> bool:
	if not FileAccess.file_exists(path + BACKUP_EXT):
		return false
	var age: float = Time.get_unix_time_from_system() - FileAccess.get_modified_time(path)
	var now: int = Time.get_ticks_msec()
	_spare_lock.lock()
	var keep: bool = age > -2.0 and age < SPARE_S and now - int(_spare_since.get_or_add(path, now)) < SPARE_MAX_MS
	if not keep:
		_spare_since.erase(path)
	_spare_lock.unlock()
	return keep


## [O207] The UTF-8 bytes of JSON.stringify(d), the same bytes, built one value at a time two levels
## down (the save's keys, then each key of a dictionary under them, such as orbit's cells and
## planet), so the whole save never exists as one String: Godot strings hold 4 bytes a character, and
## that String was the largest allocation of a save (Anvil: 11.4 M characters, 45+ MB, more than the
## rest of the write together; the autosave's worker thread peaked at +83 MB).
static func json_bytes(d: Variant, depth: int = 2) -> PackedByteArray:
	if depth <= 0 or not (d is Dictionary) or (d as Dictionary).is_empty():
		return JSON.stringify(d).to_utf8_buffer()
	var keys: Array = (d as Dictionary).keys()
	for k: Variant in keys:
		if not (k is String):  # mixed key types sort differently here than inside JSON.stringify
			return JSON.stringify(d).to_utf8_buffer()
	keys.sort()  # JSON.stringify's sort_keys order
	var out := PackedByteArray([0x7B])  # {
	for i: int in keys.size():
		if i > 0:
			out.append(0x2C)  # ,
		out.append_array(JSON.stringify(keys[i]).to_utf8_buffer())
		out.append(0x3A)  # :
		out.append_array(json_bytes((d as Dictionary)[keys[i]], depth - 1))
	out.append(0x7D)  # }
	return out


## A save file's dictionary, or the newest readable copy next to it when the file itself cannot be
## read (History.choose): the .tmp of a save cut off between its two renames, the save before it (.bak)
## or a dated copy.
## {} when there is no save at `path` at all (a .bak alone is an erased game's leftover, not a save).
static func read_save(path: String) -> Dictionary:
	return _read_copy(path, false)


## Preview a world using load_game's fallback order and type checks. A preview
## must never move a file, rewrite an old schema or switch the active profile.
static func read_world(path: String) -> Dictionary:
	return _read_copy(path, true)


## read_world() without the globe ("orbit" is missing): flags, stats, money and receipts, for a caller
## that asks only for those. A finished planet is 15 to 25 MB of JSON and takes up to a second to
## read, all of it but 50 KB the globe. The keys are sorted, so the globe lies between a short head and
## a short tail, and a compressed file is unpacked in blocks: only the two ends are. Anything out of
## the ordinary (a .tmp beside it, an old layout, a damaged file) is read whole, as before.
const END_BYTES: int = 1 << 20


static func read_world_head(path: String) -> Dictionary:
	if FileAccess.file_exists(path + ".tmp") or not whole_file(path):
		return read_world(path)
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or f.get_length() <= 2 * END_BYTES:
		return read_world(path)
	var head := f.get_buffer(END_BYTES)
	f.seek(f.get_length() - END_BYTES)
	var tail := f.get_buffer(END_BYTES)
	while not head.is_empty() and head[-1] >= 0x80:  # never half a letter
		head.resize(head.size() - 1)
	var from := 0
	while from < tail.size() and tail[from] >= 0x80:
		from += 1
	var a := head.get_string_from_utf8()
	var b := tail.slice(from).get_string_from_utf8()
	var i := a.find(',"orbit":{')
	var j := b.rfind('},"parts":[')
	var json := JSON.new()
	if i < 0 or j < 0 or json.parse(a.left(i) + b.substr(j + 1)) != OK or not json.data is Dictionary:
		return read_world(path)
	var d: Dictionary = json.data
	if not (d.get("stats") is Dictionary and d.get("flags") is Dictionary and _number(d.get("version"))) or not well_formed(d):
		return read_world(path)
	d.erase(SaveSum.KEY)
	mend(d)
	return d


static func _read_copy(path: String, world: bool) -> Dictionary:
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".tmp"):
		return {}
	var newer := newer_tmp(path)
	if not newer.is_empty():
		if world:
			mend(newer)
		History.note(path, ".tmp", false, newer)
		return newer
	# [ss-damage] As load_game: the newest whole copy, then a file whose checksum alone is wrong.
	var best := History.choose(path, func(d: Dictionary) -> bool: return not world or (well_formed(d) and not History.stray(path, d)))
	var damaged: bool = not (best["damaged"] as Array).is_empty()
	var from: String = best["from"]
	var last: Dictionary = best["data"]
	if last.is_empty():
		from = "loose"
		for ext: String in ["", ".tmp", BACKUP_EXT]:
			if last.is_empty():
				last = _loose(path + ext)
	if last.is_empty():
		from = "none"
	elif world:
		mend(last)
	History.note(path, from, damaged, last)
	return last


## [ss-damage] A save that reads and has a save's shape, whatever its checksum says.
static func _loose(path: String) -> Dictionary:
	var d := read_dict(path, true) if FileAccess.file_exists(path) else {}
	return d if well_formed(d) and not History.stray(path.trim_suffix(BACKUP_EXT).trim_suffix(".tmp"), d) else {}


## A save whose last rename was refused (the slot file held open by a virus scanner or a sync
## client, or the game killed just before the rename) stays whole and checked under its temp name
## beside the older save. That temp file is the newest game: without this, Continue loaded the
## older file and the next save wrote over the newer one. {} unless both files read as saves and
## the temp file's stamp is the later one (a half-written temp file never reads: whole_file).
static func newer_tmp(path: String) -> Dictionary:
	if not FileAccess.file_exists(path) or not FileAccess.file_exists(path + ".tmp"):
		return {}
	var t := read_dict(path + ".tmp")
	if t.is_empty() or not well_formed(t) or not _number(t.get("saved_unix")):
		return {}
	var d := read_dict(path)
	if d.is_empty() or not well_formed(d) or not _number(d.get("saved_unix")):
		return {}  # the usual order handles a damaged file
	return t if float(t["saved_unix"]) > float(d["saved_unix"]) else {}


## A compressed file ends with its magic word again. A half-written one does not, and reading it can
## hand back stale memory that still parses, so it is refused before it is opened.
static func whole_file(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8:
		return false
	f.seek(f.get_length() - 4)
	return f.get_buffer(4).get_string_from_ascii() == "GCPF"


## {} when the file is cut, does not parse or does not fit its checksum (`any`: whatever the checksum says).
static func read_dict(path: String, any: bool = false) -> Dictionary:
	if not whole_file(path):
		return {}
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var n := f.get_length()
	var raw := f.get_buffer(n)
	if raw.size() != n or (not any and SaveSum.broken(raw)):
		return {}
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not parsed is Dictionary:
		return {}
	(parsed as Dictionary).erase(SaveSum.KEY)
	return parsed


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


const STAMP_MAX: float = 4.0e9  # [ss-damage] the year 2096: a save time after it is damage


static func _number(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))


## Drops single values no reader can use, in place: a currency that is not a number or a
## [mantissa, exponent] pair of numbers or is below zero, an upgrade level that is not a number, a stat saved as
## null (JSON writes NaN as null). The currency or level then starts from zero instead of stopping
## the load half-way with an empty world in memory.
static func mend(d: Dictionary) -> void:
	if d.has("saved_unix") and _number(d["saved_unix"]) and (float(d["saved_unix"]) < 0.0 or float(d["saved_unix"]) > STAMP_MAX):
		d["saved_unix"] = 0.0  # [ss-damage] every later save would be stamped after it, for good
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
	if v < 6 or (v == 6 and on_system_clock(d)):
		d = drop_offline(d)  # owner item 110: nothing happens while the game is closed
		v = 6
	if v < 7:
		d = drop_planting(d)  # [v13goals] owner 26 Nov (item 117): the player only cleans
		v = 7
	d["version"] = v
	unique_finds(d)  # [O190] every load, after the renames above
	rename_jobs(d)
	return d


## [oldsaves] A base's own job whose id changed while the job stayed the same (data/planets/*/planet.json
## hubs[].chain): what was already found and carried counts on under the new id. old id -> new id.
const RENAMED_JOBS: Dictionary = {"ledgers": "logbooks"}  # Anvil's Tallstack, 23 December
static func rename_jobs(d: Dictionary) -> void:
	var plan: Variant = (d["orbit"] as Dictionary).get("hub_plan") if d.get("orbit") is Dictionary else null
	if not (plan is Dictionary):
		return
	for site: Variant in (plan as Dictionary).values():
		var jobs: Variant = (site as Dictionary).get("jobs") if site is Dictionary else null
		if not (jobs is Dictionary):
			continue
		for old: String in RENAMED_JOBS:
			if jobs.has(old) and not jobs.has(RENAMED_JOBS[old]):
				jobs[RENAMED_JOBS[old]] = jobs[old]
				jobs.erase(old)


## [O190] Owned-find lists hold each id once. A legacy save can repeat one (a v4 save with both the
## Ledger memo and the pause memo it was renamed to, two worlds' lists joined): the counters, the
## Museum plinths and the eggs_wild achievement read list sizes, so a repeat filled them early.
## Order and every distinct id are kept. CD copies (songs.scratched) repeat on purpose and are left.
const UNIQUE_FLAGS: Array[String] = ["trinkets", "treasures", "shards_found", "eggs_found", "eggs_wild", "museum_eggs",
	"codex", "skins_unlocked", "pet_friends"]
const UNIQUE_NESTED: Dictionary = {"songs": "found", "glim": "owned"}
static func unique_finds(d: Dictionary) -> void:
	var flags: Variant = d.get("flags")
	if not (flags is Dictionary):
		return
	var lists: Array = []
	for k: String in UNIQUE_FLAGS:
		if (flags as Dictionary).get(k) is Array:
			lists.append(flags[k])
	for k: String in UNIQUE_NESTED:
		var b: Variant = (flags as Dictionary).get(k)
		if b is Dictionary and (b as Dictionary).get(UNIQUE_NESTED[k]) is Array:
			lists.append(b[UNIQUE_NESTED[k]])
	for list: Array in lists:
		var seen: Dictionary = {}
		var out: Array = []
		for v: Variant in list:
			if not seen.has(str(v)):
				seen[str(v)] = true
				out.append(v)
		if out.size() != list.size():
			list.assign(out)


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


## [oldsaves] For two weeks (26 November to 9 December) a second line of builds also wrote version 6, but for
## the step without planting: its research and rocket cells still ran on the system clock. Read as
## play time, a project it had started would never have finished.
const PLAY_CLOCK_MAX: float = 1.0e9  # seconds: no play clock gets near it, every system clock is past it
static func on_system_clock(d: Dictionary) -> bool:
	var flags: Variant = d.get("flags")
	if not (flags is Dictionary):
		return false
	if (flags as Dictionary).has("rocket_ready_unix"):
		return true
	var rs: Variant = (flags as Dictionary).get("research")
	var a: Variant = (rs as Dictionary).get("active") if rs is Dictionary else null
	return a is Dictionary and _number((a as Dictionary).get("start")) and float(a["start"]) > PLAY_CLOCK_MAX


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
