class_name SteamCloud
extends RefCounted
## Steam Cloud sync for save files through ISteamRemoteStorage (GodotSteam's fileWrite/fileRead).
## Used by SteamService when greenfall/steam/cloud_mode = "remote_storage". With "auto_cloud"
## Steam itself syncs user:// (see docs/steam/README.md) and this class is not used.
##
## Conflict rule: the copy with the newest save time wins. "Save time" is the saved_unix stamp
## inside the save (GameState.to_dict), which survives copies and clock-skewed file systems; the
## Steam file timestamp / local mtime are only used when a save cannot be parsed. Ties keep local.
## The losing side is kept in conflict_<unix>/. When both sides were played since they last agreed,
## the title asks which one to play (steam/cloud_versions.gd, ui/version_choice.gd).

var api: Object
## [O121] A local save that was erased on another computer is renamed to this, not deleted.
const ERASED_ASIDE: String = ".erased"
# After a failed download an autosave must not bypass the failed sync.
var _unread: Dictionary = {}


func _init(p_api: Object) -> void:
	api = p_api


## Pure decision: "cloud", "local" or "none" (nothing to do: both missing).
static func pick_newer(local_exists: bool, local_saved: float, cloud_exists_: bool, cloud_saved: float) -> String:
	if not local_exists and not cloud_exists_:
		return "none"
	if not cloud_exists_:
		return "local"
	if not local_exists:
		return "cloud"
	return "cloud" if cloud_saved > local_saved + 0.5 else "local"


## saved_unix inside a compressed save file's bytes (0 when unreadable).
static func saved_unix_of_bytes(bytes: PackedByteArray) -> float:
	if bytes.is_empty():
		return 0.0
	var tmp: String = "user://.steam_cloud_probe.tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return 0.0
	f.store_buffer(bytes)
	f.close()
	var d: Dictionary = SaveManager.read_dict(tmp)
	DirAccess.remove_absolute(tmp)
	return float(d.get("saved_unix", 0.0))


static func saved_unix_of_file(path: String) -> float:
	if not FileAccess.file_exists(path):
		return 0.0
	var t: float = float(SaveManager.read_dict(path).get("saved_unix", 0.0))
	return t if t > 0.0 else float(FileAccess.get_modified_time(path))


func enabled() -> bool:
	if api == null:
		return false
	for m: String in ["isCloudEnabledForAccount", "isCloudEnabledForApp"]:
		if api.has_method(m) and not bool(api.call(m)):
			return false
	return api.has_method("fileWrite") and api.has_method("fileRead")


func cloud_exists(name: String) -> bool:
	return api != null and api.has_method("fileExists") and bool(api.call("fileExists", name))


func read(name: String) -> PackedByteArray:
	if not cloud_exists(name):
		return PackedByteArray()
	var size: int = int(api.call("getFileSize", name)) if api.has_method("getFileSize") else 0
	var r: Variant = api.call("fileRead", name, size)
	if r is Dictionary:
		if not bool(r.get("ret", false)):
			return PackedByteArray()
		r = r.get("buf")
	if not r is PackedByteArray or (api.has_method("getFileSize") and r.size() != size):
		return PackedByteArray()
	return r if complete_save(r) else PackedByteArray()


## [worlds2] The cloud name of a local save: save profiles (user://saves/p2/slot_0.save) share one flat
## cloud namespace, so their files carry the profile as a prefix ("p2_slot_0.save"). Pure.
## [v5load] The round world's saves (user://saves_round/p2/slot_0.save, SaveManager.ROUND_SUFFIX)
## carry ROUND_PREFIX in front ("r_p2_slot_0.save"), so they never collide with a flat-game save
## of the same profile and slot that an older build uploaded.
const ROUND_PREFIX: String = "r_"


static func cloud_name(local_path: String) -> String:
	var parent: String = local_path.get_base_dir().get_file()
	if parent.length() >= 2 and parent.begins_with("p") and parent.substr(1).is_valid_int():
		var root: String = local_path.get_base_dir().get_base_dir().get_file()
		return (ROUND_PREFIX if root.ends_with(SaveManager.ROUND_SUFFIX) else "") + parent + "_" + local_path.get_file()
	return local_path.get_file()


## [v5load] The cloud prefix of save profile n in the flat or the round save tree.
static func profile_prefix(n: int, round_world: bool) -> String:
	return (ROUND_PREFIX if round_world else "") + "p%d_" % n


## Upload a local file. Returns true when Steam accepted it.
func push(local_path: String, name: String = "") -> bool:
	var remote := name if name != "" else cloud_name(local_path)
	if _unread.has(remote) or not enabled() or not FileAccess.file_exists(local_path):
		return false
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(local_path)
	if not complete_save(bytes):
		return false
	if not bool(api.call("fileWrite", remote, bytes, bytes.size())):
		return false
	var base := base_of(local_path.get_base_dir())
	base[local_path.get_file()] = FileAccess.get_md5(local_path)
	_write_base(local_path.get_base_dir(), base)
	return true


## What this computer and the cloud last had in common, per folder: {save file: md5}. A side that still
## matches it has not been played since, so the other side simply goes on from there. When neither
## matches, the game was played on two computers and the player is asked (CloudVersions).
const BASE_FILE: String = "cloud_base.json"


static func base_of(dir: String) -> Dictionary:
	var path := dir.path_join(BASE_FILE)
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return v if v is Dictionary else {}


static func _write_base(dir: String, base: Dictionary) -> void:
	var f := FileAccess.open(dir.path_join(BASE_FILE), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(base))


static func forget_base(path: String) -> void:
	var base := base_of(path.get_base_dir())
	if base.erase(path.get_file()):
		_write_base(path.get_base_dir(), base)


## Pure: both sides hold worlds, and neither is the other one played on. `cloud` and `local` are
## {save file: md5} of the readable saves. Only worlds count: a profile file is also written by the title.
static func both_played(base: Dictionary, cloud: Dictionary, local: Dictionary, cloud_newer: bool) -> bool:
	var sets: Array[Dictionary] = []
	for d: Dictionary in [base, cloud, local]:
		var worlds := {}
		for nm: String in d:
			if nm.begins_with("slot_"):
				worlds[nm] = d[nm]
		sets.append(worlds)
	if sets[1].is_empty() or sets[2].is_empty() or sets[1] == sets[2]:
		return false
	# A side that goes on from the common one is always stamped later (CradleMode.save_profile, O110).
	return not (sets[2] == sets[0] if cloud_newer else sets[1] == sets[0])


## [worlds2] Saves uploaded before save profiles existed (no prefix) become profile 1's, so an old
## PC's cloud saves still reach a new install. Never overwrites a prefixed copy. Returns the count.
func adopt_legacy(prefix: String = "p1_") -> int:
	var n: int = 0
	if not enabled():
		return n
	var have: PackedStringArray = list()
	for nm: String in have:
		if nm.begins_with("p") and nm.contains("_") and nm.get_slice("_", 0).substr(1).is_valid_int():
			continue  # already a profile file
		if nm.begins_with(ROUND_PREFIX):
			continue  # [v5load] a round-world save: never a pre-profile flat save
		if (prefix + nm) in have or cloud_exists(prefix + nm):
			continue
		var bytes: PackedByteArray = read(nm)
		if not bytes.is_empty() and bool(api.call("fileWrite", prefix + nm, bytes, bytes.size())):
			n += 1
	return n


func delete(name: String) -> void:
	if cloud_exists(name) and api.has_method("fileDelete"):
		api.call("fileDelete", name)


## File names (no folder) of every cloud file ending with `suffix`.
func list(suffix: String = ".save") -> PackedStringArray:
	var out := PackedStringArray()
	if api == null or not api.has_method("getFileCount"):
		return out
	for i: int in int(api.call("getFileCount")):
		var r: Variant = api.call("getFileNameAndSize", i)
		var nm: String = str((r as Dictionary).get("name", "")) if r is Dictionary else str(r)
		if nm.ends_with(suffix):
			out.append(nm)
	return out


## [o114] Bring `dir` and the cloud in step as ONE set: the side with the newest save wins every file of
## the profile; the losing side's files are kept in <dir>/conflict_<unix>/. Returns {name: "cloud"|"local"|"archived"}.
## (Was: newest save wins per file, which mixed two machines' histories.)
## [worlds2] `prefix` picks one save profile's cloud files ("p2_"); the result uses local names.
func sync_dir_per_file(dir: String, prefix: String = "") -> Dictionary:  # [o114] the old rule, unused
	var result: Dictionary = {}
	if not enabled():
		return result
	DirAccess.make_dir_recursive_absolute(dir)
	var names: Dictionary = {}
	for nm: String in list():
		if prefix == "":
			names[nm] = true
		elif nm.begins_with(prefix):
			names[nm.substr(prefix.length())] = true
	for nm: String in DirAccess.get_files_at(dir):
		if nm.ends_with(".save"):
			names.get_or_add(nm, false)
	# [O121] Deletions recorded here or on another computer: an erased file's older copy is
	# neither uploaded nor downloaded again. The sync deletes and imports nothing.
	var erased := SaveManager.erased_record(dir)
	var cloud_erased := read(prefix + SaveManager.ERASED_FILE)
	if not cloud_erased.is_empty() and _stage(dir.path_join(SaveManager.ERASED_FILE + ".download"), cloud_erased):
		var e: Variant = SaveManager.read_dict(dir.path_join(SaveManager.ERASED_FILE + ".download")).get("erased")
		DirAccess.remove_absolute(dir.path_join(SaveManager.ERASED_FILE + ".download"))
		if e is Dictionary:
			for k: Variant in e:
				if k is String and SaveManager._number(e[k]):
					erased[k] = maxf(float(erased.get(k, 0.0)), float(e[k]))
	for nm: String in names:
		if nm != nm.get_file() or not nm.is_valid_filename():
			continue
		var gone_at := float(erased.get(nm, 0.0))
		var path := dir.path_join(nm)
		var remote := prefix + nm
		var listed := bool(names[nm]) or cloud_exists(remote)
		var bytes := read(remote)
		# Never interpret a failed read as permission to upload over another
		# computer's save. Validate the on-disk payload before any replacement.
		var tmp := path + ".download"
		var stamp := 0.0
		if listed or not bytes.is_empty() or _unread.has(remote):
			_unread[remote] = true
			if bytes.is_empty() or not _stage(tmp, bytes):
				continue
			var incoming := SaveManager.read_dict(tmp)
			if incoming.is_empty():
				DirAccess.remove_absolute(tmp)
				continue
			stamp = float(incoming.get("saved_unix", 0))
			if stamp <= gone_at:  # [O121] the cloud copy was erased on purpose
				DirAccess.remove_absolute(tmp)
				_unread.erase(remote)
				bytes = PackedByteArray()
		var exists := FileAccess.file_exists(path)
		var valid := exists and not SaveManager.read_dict(path).is_empty()
		if valid and gone_at > 0.0 and saved_unix_of_file(path) <= gone_at:
			# [O121] Erased on another computer: kept aside, inactive like a lone backup, never uploaded.
			DirAccess.remove_absolute(path + ERASED_ASIDE)
			if DirAccess.rename_absolute(path, path + ERASED_ASIDE) != OK:
				continue
			exists = false
			valid = false
		var pick := pick_newer(valid, saved_unix_of_file(path) if valid else 0.0, not bytes.is_empty(), stamp)
		if pick == "cloud":
			if exists and not _stage(path + ".local_bak", FileAccess.get_file_as_bytes(path)):
				DirAccess.remove_absolute(tmp)
				continue
			if DirAccess.rename_absolute(tmp, path) != OK:
				continue
		else:
			if not bytes.is_empty():
				DirAccess.remove_absolute(tmp)
			_unread.erase(remote)
			if pick != "local" or not push(path, remote):
				continue
		_unread.erase(remote)
		result[nm] = pick
	return result


static func _stage(path: String, bytes: PackedByteArray) -> bool:
	if bytes.is_empty():
		return false
	var f := FileAccess.open(path, FileAccess.WRITE)
	if not f:
		return false
	f.store_buffer(bytes)
	f.close()
	if FileAccess.get_file_as_bytes(path) == bytes:
		return true
	DirAccess.remove_absolute(path)
	return false


## F162. Steam may report a truncated length matching the partial download.
## Validate the block table and footer before Godot opens the compressed save.
static func complete_save(data: PackedByteArray) -> bool:
	if data.size() < 24 or data.slice(0, 4).get_string_from_ascii() != "GCPF" or data.slice(-4).get_string_from_ascii() != "GCPF":
		return false
	var block := data.decode_u32(8)
	var total := data.decode_u32(12)
	if block <= 0 or total <= 0:
		return false
	# Godot writes a terminal block even at exact block boundaries.
	var blocks := floori(float(total) / block) + 1
	var size := 20 + 4 * blocks
	if size > data.size():
		return false
	for i in blocks:
		size += data.decode_u32(16 + i * 4)
	return size == data.size()


const KEEP: int = 3
const BAK: String = ".bak"

var last_conflict: String = ""  # folder of the last archived losing set ("" = none)


func sync_dir(dir: String, prefix: String = "") -> Dictionary:  # [o114] one profile = one set
	var result: Dictionary = {}
	last_conflict = ""
	if not enabled():
		return result
	DirAccess.make_dir_recursive_absolute(dir)
	var cloud_names: Dictionary = {}
	for nm: String in list():
		if prefix == "" or nm.begins_with(prefix):
			var local_nm: String = nm.substr(prefix.length())
			if local_nm == local_nm.get_file() and local_nm.is_valid_filename() and local_nm != SaveManager.ERASED_FILE:
				cloud_names[local_nm] = true
	# [O121 ported into the set rule, X015] The deletion record is not part of either history: it
	# is merged (both computers' deletions, newest time per file), kept here and uploaded. A file
	# erased on purpose is then left out of both sets before they are compared, so neither side's
	# old copy of it can win the set and bring the erased game back.
	var erased := _merge_erased(dir, prefix)
	var local_names: Dictionary = {}
	for nm: String in DirAccess.get_files_at(dir):
		if nm.ends_with(".save") and nm != SaveManager.ERASED_FILE:
			var gone_at := float(erased.get(nm, 0.0))
			var lp := dir.path_join(nm)
			if gone_at > 0.0 and not SaveManager.read_dict(lp).is_empty() and saved_unix_of_file(lp) <= gone_at:
				# Erased on another computer: kept aside, inactive like a lone backup, never uploaded.
				DirAccess.remove_absolute(lp + ERASED_ASIDE)
				if DirAccess.rename_absolute(lp, lp + ERASED_ASIDE) == OK:
					continue
			local_names[nm] = true
	# Read the whole cloud set first. One unreadable listed file: keep everything local, upload nothing.
	var cloud: Dictionary = {}
	var cloud_sums: Dictionary = {}
	var cloud_stamp: float = 0.0
	for nm: String in cloud_names:
		var bytes: PackedByteArray = read(prefix + nm)
		var tmp: String = dir.path_join(nm + ".download")
		if bytes.is_empty() or not _stage(tmp, bytes):
			for n2: String in cloud_names:
				_unread[prefix + n2] = true
			for n3: String in local_names:
				_unread[prefix + n3] = true
			_drop_downloads(dir, cloud)
			return {}
		var d: Dictionary = SaveManager.read_dict(tmp)
		if d.is_empty():
			DirAccess.remove_absolute(tmp)
			continue  # a cloud file that is not a save is ignored, as before
		if float(d.get("saved_unix", 0.0)) <= float(erased.get(nm, 0.0)):
			DirAccess.remove_absolute(tmp)  # [O121] the cloud copy was erased on purpose: never imported
			_unread.erase(prefix + nm)
			continue
		cloud[nm] = tmp
		cloud_sums[nm] = FileAccess.get_md5(tmp)
		cloud_stamp = maxf(cloud_stamp, float(d.get("saved_unix", 0.0)))
	var local_sums: Dictionary = {}
	var local_stamp: float = 0.0
	for nm: String in local_names:
		var p: String = dir.path_join(nm)
		var d2: Dictionary = SaveManager.read_dict(p)
		if not d2.is_empty():
			local_stamp = maxf(local_stamp, saved_unix_of_file(p))
			local_sums[nm] = FileAccess.get_md5(p)
	var same: bool = cloud.size() == local_names.size()
	if same:
		for nm: String in cloud:
			if not local_names.has(nm) or FileAccess.get_file_as_bytes(cloud[nm]) != FileAccess.get_file_as_bytes(dir.path_join(nm)):
				same = false
				break
	if same:
		_drop_downloads(dir, cloud)
		for nm: String in local_names:
			_unread.erase(prefix + nm)
		_write_base(dir, cloud_sums)
		return result
	var base := base_of(dir)
	for nm: String in erased:
		if not local_names.has(nm):
			base.erase(nm)  # erased on purpose is not "played since"
	var cloud_newer: bool = not cloud.is_empty() and cloud_stamp > local_stamp + 0.5
	var ask: bool = both_played(base, cloud_sums, local_sums, cloud_newer)
	if cloud_newer:
		# Cloud history wins: archive the local set, then take every cloud file.
		var arch: String = _archive_dir(dir, local_stamp)
		for nm: String in local_names:
			if not cloud.has(nm) or FileAccess.get_file_as_bytes(cloud[nm]) != FileAccess.get_file_as_bytes(dir.path_join(nm)):
				if not _move(dir.path_join(nm), arch.path_join(nm)):
					_drop_downloads(dir, cloud)
					return {}  # could not keep the loser: change nothing
				if FileAccess.file_exists(dir.path_join(nm) + BAK):
					_move(dir.path_join(nm) + BAK, arch.path_join(nm) + BAK)
		for nm: String in cloud:
			if DirAccess.rename_absolute(cloud[nm], dir.path_join(nm)) == OK:
				result[nm] = "cloud"
				_unread.erase(prefix + nm)
		for nm: String in local_names:
			if not cloud.has(nm):
				result[nm] = "archived"
		last_conflict = arch if DirAccess.get_files_at(arch).size() > 0 else ""
		if last_conflict == "":
			DirAccess.remove_absolute(arch)
		elif ask:
			CloudVersions.keep_whole(arch, dir, local_names, "local")
		_write_base(dir, cloud_sums)
		_prune(dir)
		return result
	# Local history wins: keep the losing cloud set aside (every copy that differs, so the other
	# machine's game survives here even if that machine never syncs again), then upload the local set.
	var arch2: String = ""
	for nm: String in cloud:
		var differs: bool = not local_names.has(nm) or FileAccess.get_file_as_bytes(cloud[nm]) != FileAccess.get_file_as_bytes(dir.path_join(nm))
		if differs:
			if arch2 == "":
				arch2 = _archive_dir(dir, cloud_stamp)
			DirAccess.rename_absolute(cloud[nm], arch2.path_join(nm))
			if not local_names.has(nm):
				delete(prefix + nm)
				result[nm] = "archived"
		else:
			DirAccess.remove_absolute(cloud[nm])
	if ask and arch2 != "":
		CloudVersions.keep_whole(arch2, dir, cloud, "cloud")
	_write_base(dir, cloud_sums)
	for nm: String in local_names:
		_unread.erase(prefix + nm)
		if push(dir.path_join(nm), prefix + nm):
			result[nm] = "local"
	last_conflict = arch2
	_prune(dir)
	return result


## [O121, X015] The deletion record of this folder merged with the cloud's copy (newest time per
## file). Written here when the cloud knew more, uploaded when this computer knew more.
## A cloud record that cannot be read is ignored (the local one stays as it is).
func _merge_erased(dir: String, prefix: String) -> Dictionary:
	var erased := SaveManager.erased_record(dir)
	var mine := erased.duplicate()
	var theirs: Dictionary = {}
	var bytes := read(prefix + SaveManager.ERASED_FILE)
	var tmp := dir.path_join(SaveManager.ERASED_FILE + ".download")
	if not bytes.is_empty() and _stage(tmp, bytes):
		var e: Variant = SaveManager.read_dict(tmp).get("erased")
		DirAccess.remove_absolute(tmp)
		if e is Dictionary:
			for k: Variant in e:
				if k is String and SaveManager._number(e[k]):
					theirs[k] = float(e[k])
					erased[k] = maxf(float(erased.get(k, 0.0)), float(e[k]))
	var path := dir.path_join(SaveManager.ERASED_FILE)
	if erased != mine:
		var t := 0.0
		for k: String in erased:
			t = maxf(t, float(erased[k]))
		if not SaveManager.write_dict(path, {"version": 1, "saved_unix": t, "erased": erased}):
			return erased  # still used for this sync; the next one tries the write again
	if erased != theirs and FileAccess.file_exists(path):
		push(path, prefix + SaveManager.ERASED_FILE)
	return erased


static func _archive_dir(dir: String, stamp: float) -> String:
	var a: String = dir.path_join("conflict_%d" % int(stamp))
	var n: int = 1
	while DirAccess.dir_exists_absolute(a):
		a = dir.path_join("conflict_%d_%d" % [int(stamp), n])
		n += 1
	DirAccess.make_dir_recursive_absolute(a)
	return a


static func _move(from: String, to: String) -> bool:
	if DirAccess.rename_absolute(from, to) == OK:
		return true
	return DirAccess.copy_absolute(from, to) == OK and DirAccess.remove_absolute(from) == OK


static func _drop_downloads(dir: String, cloud: Dictionary) -> void:
	for nm: String in cloud:
		DirAccess.remove_absolute(cloud[nm])
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".download"):
			DirAccess.remove_absolute(dir.path_join(f))


static func conflicts(dir: String) -> Array:
	var out: Array = []
	for d: String in DirAccess.get_directories_at(dir):
		if d.begins_with("conflict_"):
			out.append(d)
	out.sort()
	return out


## Sets that were only behind the other computer: the newest KEEP stay. Versions the player was asked
## about have their own, longer list, and one still waiting for an answer is never removed.
static func _prune(dir: String) -> void:
	var behind: Array = []
	var asked: Array = []
	for c: String in conflicts(dir):
		var about := CloudVersions.about(dir.path_join(c))
		if about.is_empty():
			behind.append(c)
		elif bool(about.get("asked", false)):
			asked.append(c)
	for list: Array in [behind, asked]:
		while list.size() > (KEEP if list == behind else CloudVersions.KEEP):
			SaveManager.remove_tree(dir.path_join(str(list.pop_front())))
