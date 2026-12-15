class_name SteamCloud
extends RefCounted
## Steam Cloud sync for save files through ISteamRemoteStorage (GodotSteam's fileWrite/fileRead).
## Used by SteamService when greenfall/steam/cloud_mode = "remote_storage". With "auto_cloud"
## Steam itself syncs user:// (see docs/steam/README.md) and this class is not used.
##
## Conflict rule: the copy with the newest save time wins. "Save time" is the saved_unix stamp
## inside the save (GameState.to_dict), which survives copies and clock-skewed file systems; the
## Steam file timestamp / local mtime are only used when a save cannot be parsed. Ties keep local.
## A cloud copy that replaces a local save leaves the old local file as <name>.local_bak.

var api: Object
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
	return bool(api.call("fileWrite", remote, bytes, bytes.size()))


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


## Bring `dir` and the cloud in step, newest save wins per file. Returns {name: "cloud"|"local"}.
## [worlds2] `prefix` picks one save profile's cloud files ("p2_"); the result uses local names.
func sync_dir(dir: String, prefix: String = "") -> Dictionary:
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
	for nm: String in names:
		if nm != nm.get_file() or not nm.is_valid_filename():
			continue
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
		var exists := FileAccess.file_exists(path)
		var valid := exists and not SaveManager.read_dict(path).is_empty()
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
