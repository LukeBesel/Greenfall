class_name CloudVersions
extends RefCounted
## The versions of one save profile that were played on two computers (SteamCloud.sync_dir). The newest
## one is in place; the other lies whole in <profile>/conflict_<unix>/ with ABOUT_FILE beside it. The
## title asks which one to play (ui/version_choice.gd), and Profiles can open the other one later.
## Switching only ever swaps the two: the version that was in place becomes the backup.

const ABOUT_FILE: String = "version.json"
## Backups the player was asked about that stay, newest first. One not asked about yet always stays.
const KEEP: int = 5


## {"from": "local" | "cloud", "asked": bool}; {} for a set that was only behind.
static func about(arch: String) -> Dictionary:
	var path := arch.path_join(ABOUT_FILE)
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return v if v is Dictionary else {}


static func _set_about(arch: String, d: Dictionary) -> bool:
	var f := FileAccess.open(arch.path_join(ABOUT_FILE), FileAccess.WRITE)
	return f != null and f.store_string(JSON.stringify(d))


## Folders of the versions in `dir` the player can open, newest first.
static func kept(dir: String) -> Array[String]:
	var out: Array[String] = []
	if DirAccess.dir_exists_absolute(dir):
		for c: String in SteamCloud.conflicts(dir):
			if not about(dir.path_join(c)).is_empty():
				out.push_front(dir.path_join(c))
	return out


## Those the player has not been asked about.
static func waiting(dir: String) -> Array[String]:
	return kept(dir).filter(func(a: String) -> bool: return not bool(about(a).get("asked", false)))


static func set_asked(arch: String) -> void:
	var d := about(arch)
	d["asked"] = true
	_set_about(arch, d)


## The archive of a sync holds only the files that differ: add the ones both sides share (they are in
## `dir`), and this computer's album pictures, which the cloud does not have.
static func keep_whole(arch: String, dir: String, names: Dictionary, from: String) -> void:
	for nm: String in names:
		if not FileAccess.file_exists(arch.path_join(nm)) and FileAccess.file_exists(dir.path_join(nm)):
			DirAccess.copy_absolute(dir.path_join(nm), arch.path_join(nm))
	if from == "local":
		_copy_tree(dir.path_join("album"), arch.path_join("album"))
	_set_about(arch, {"from": from, "asked": false})


## What the player recognises: {planet, pct (0..1, -1 unknown), time_s, saved_unix}.
static func describe(dir: String) -> Dictionary:
	var prof := CradleMode.from_dict(CradleMode.read_profile_copy(dir.path_join(CradleMode.PROFILE_FILE)))
	var w: Dictionary = prof["worlds"][clampi(int(prof.get("current", 0)), 0, (prof["worlds"] as Array).size() - 1)]
	var save := SaveManager.read_world(dir.path_join("slot_%d.save" % int(w.get("slot", 0))))
	var card := ProfileSlots.summary_from(prof, save, 1)
	return {"planet": str(card["world"]), "pct": float(RemoteProgress.snapshot_from_save(save, w).get("share", -1.0)),
		"time_s": float(card["time_s"]), "saved_unix": float(save.get("saved_unix", card["saved_unix"]))}


## Puts the version in `arch` in place in `dir` and keeps the one that was there as a backup. Every copy
## is checked before anything is replaced; false = nothing changed (a full disk).
static func open(dir: String, arch: String) -> bool:
	SaveManager.finish_write()
	var mine := _files(dir)
	var theirs := _files(arch)
	if not theirs.any(func(nm: String) -> bool: return nm.ends_with(".save")):
		return false
	var top := 0.0
	for nm: String in mine:
		top = maxf(top, SaveManager._stamp_of(dir.path_join(nm)))
	for nm: String in theirs:
		top = maxf(top, SaveManager._stamp_of(arch.path_join(nm)))
	var backup := SteamCloud._archive_dir(dir, top)
	var from := "local" if about(arch).get("from") == "cloud" else "cloud"
	var ok := true
	for nm: String in mine:
		ok = ok and _copy(dir.path_join(nm), backup.path_join(nm))
	ok = ok and _copy_tree(dir.path_join("album"), backup.path_join("album")) and _set_about(backup, {"from": from, "asked": true})
	for nm: String in theirs:
		ok = ok and _copy(arch.path_join(nm), dir.path_join(nm + ".download"))
	if not ok:
		SaveManager.remove_tree(backup)
		SteamCloud._drop_downloads(dir, {})
		return false
	for nm: String in mine:
		DirAccess.remove_absolute(dir.path_join(nm))
	for nm: String in theirs:
		if DirAccess.rename_absolute(dir.path_join(nm + ".download"), dir.path_join(nm)) != OK:
			return false  # both versions are still whole in their folders
	if DirAccess.dir_exists_absolute(arch.path_join("album")):
		SaveManager.remove_tree(dir.path_join("album"))
		_copy_tree(arch.path_join("album"), dir.path_join("album"))
	_stamp(dir, theirs, top)
	for nm: String in mine:
		if nm.ends_with(".save") and nm not in theirs:
			SteamService.on_deleted(dir.path_join(nm))
	for nm: String in theirs:
		RemoteProgress.forget(dir.path_join(nm))
		if nm.ends_with(".save"):
			SteamService.on_saved(dir.path_join(nm))
	SaveManager.remove_tree(arch)
	return true


## The chosen version is the newest from now on, or the next sync (here or on the other computer) would
## put the other one back; and a world erased in the other version is not erased in this one.
static func _stamp(dir: String, names: Array[String], top: float) -> void:
	var last := ""
	var last_t := -1.0
	for nm: String in names:
		if not nm.ends_with(".save"):
			continue
		var gone := SaveManager.erased_at(dir, nm)
		var t := SaveManager._stamp_of(dir.path_join(nm))
		if gone > 0.0 and t <= gone:
			t = gone + 1.0
			_restamp(dir.path_join(nm), t)
		top = maxf(top, t)
		if last != CradleMode.PROFILE_FILE and (nm == CradleMode.PROFILE_FILE or t > last_t):
			last = nm
			last_t = t
	_restamp(dir.path_join(last), top + 1.0)


static func _restamp(path: String, t: float) -> void:
	var d := SaveManager.read_dict(path)
	if not d.is_empty():
		d["saved_unix"] = t
		SaveManager.write_dict(path, d)


## The save files of one version (not the record of deletions, which belongs to both).
static func _files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for nm: String in DirAccess.get_files_at(dir):
		if not nm.begins_with(SaveManager.ERASED_FILE) and (nm.ends_with(".save") or nm.ends_with(".save" + SaveManager.BACKUP_EXT) or nm.ends_with(".save.tmp")):
			out.append(nm)
	return out


static func _copy(from: String, to: String) -> bool:
	return DirAccess.copy_absolute(from, to) == OK and FileAccess.get_md5(from) == FileAccess.get_md5(to)


static func _copy_tree(from: String, to: String) -> bool:
	if not DirAccess.dir_exists_absolute(from):
		return true
	var ok := DirAccess.make_dir_recursive_absolute(to) == OK
	for f: String in DirAccess.get_files_at(from):
		ok = _copy(from.path_join(f), to.path_join(f)) and ok
	for d: String in DirAccess.get_directories_at(from):
		ok = _copy_tree(from.path_join(d), to.path_join(d)) and ok
	return ok
