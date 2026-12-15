extends "res://steam/steam_cloud.gd"
## F162 prototype. SteamCloud with reads that are checked before anything is overwritten.
##
## steam/steam_cloud.gd treats "the read came back empty" as "there is no cloud copy" and
## "the bytes do not parse" as "saved at time 0", so a timed-out, partial or short read of a
## NEWER cloud save ends in `push`: the local file is uploaded over a save this computer never saw.
## Here a cloud file that exists but could not be read whole is left alone on both sides
## (result "unread"), and legacy adoption asks Steam whether the profile copy exists instead of
## trusting one listing. Without faults the results and bytes are the same as the base class
## (tests/test_fable_162.gd compares them).
##
## Not wired in: SteamService.attach constructs SteamCloud itself. Integration diff in
## docs/fable/F162.md.


## True when `bytes` is a complete Godot compressed file (what SaveManager.write_dict writes):
## "GCPF", mode, block size, total length, one size per block, the blocks, "GCPF". The sizes in
## the header say how long the file must be, so a cut file is caught without trusting Steam's
## size report and without decompressing (FileAccess.open_compressed does not report a cut
## file; it hands back whatever is in its buffer).
static func whole(bytes: PackedByteArray) -> bool:
	if bytes.size() < 24 or bytes.slice(0, 4).get_string_from_ascii() != "GCPF":
		return false
	var block: int = bytes.decode_u32(8)
	var total: int = bytes.decode_u32(12)
	if block <= 0:
		return false
	var blocks: int = (total + block - 1) / block
	var need: int = 16 + 4 * blocks
	if bytes.size() < need:
		return false
	for i: int in blocks:
		need += bytes.decode_u32(16 + 4 * i)
	return bytes.size() == need + 4 and bytes.slice(need).get_string_from_ascii() == "GCPF"


## {state: "none" | "ok" | "unread", bytes}. "ok" only when Steam said the read worked and the
## bytes are a complete file by their own header.
func read_checked(name: String) -> Dictionary:
	if not cloud_exists(name):
		return {"state": "none", "bytes": PackedByteArray()}
	var size: int = int(api.call("getFileSize", name)) if api.has_method("getFileSize") else 0
	var r: Variant = api.call("fileRead", name, size)
	var ok: bool = r is Dictionary and bool((r as Dictionary).get("ret", false))
	var bytes: PackedByteArray = (r as Dictionary).get("buf", PackedByteArray()) if r is Dictionary else PackedByteArray()
	if not ok or not whole(bytes):
		return {"state": "unread", "bytes": PackedByteArray()}
	return {"state": "ok", "bytes": bytes}


func adopt_legacy(prefix: String = "p1_") -> int:
	var n: int = 0
	if not enabled():
		return n
	for nm: String in list():
		if nm.begins_with("p") and nm.contains("_") and nm.get_slice("_", 0).substr(1).is_valid_int():
			continue
		if nm.begins_with(ROUND_PREFIX):
			continue
		if cloud_exists(prefix + nm):  # asked by name: a short listing cannot hide it
			continue
		var got: Dictionary = read_checked(nm)
		if str(got["state"]) == "ok" and bool(api.call("fileWrite", prefix + nm, got["bytes"], (got["bytes"] as PackedByteArray).size())):
			n += 1
	return n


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
			names[nm] = true
	for nm: String in names:
		var path: String = dir.path_join(nm)
		var got: Dictionary = read_checked(prefix + nm)
		if str(got["state"]) == "unread":
			result[nm] = "unread"  # try again at the next start; upload nothing, download nothing
			continue
		var bytes: PackedByteArray = got["bytes"]
		var pick: String = pick_newer(FileAccess.file_exists(path), saved_unix_of_file(path), not bytes.is_empty(), saved_unix_of_bytes(bytes))
		if pick == "cloud":
			if FileAccess.file_exists(path):
				DirAccess.copy_absolute(path, path + ".local_bak")
			var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
			if f == null:
				continue
			f.store_buffer(bytes)
			f.close()
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
			DirAccess.rename_absolute(path + ".tmp", path)
		elif pick == "local":
			push(path, prefix + nm)
		result[nm] = pick
	return result


## While a cloud copy is unread, a save written during play must not replace it either
## (SteamService.on_saved calls push). `held` is the set of cloud names sync_dir left unread.
func push_unless_held(local_path: String, held: Dictionary) -> bool:
	if held.has(cloud_name(local_path)):
		return false
	return push(local_path)
