extends "res://steam/steam_cloud.gd"
## O114 prototype (not wired into the game): Steam Cloud sync that resolves a save profile as ONE
## set instead of file by file. Production SteamCloud.sync_dir picks the newest copy of each .save
## separately, so two machines that played the same profile apart can end with profile.save from
## one history and slot_N.save from the other (a mix neither machine ever had).
##
## Rule here: the side whose newest file (saved_unix) is newer wins the WHOLE profile set. Every
## local file the winner replaces or does not have is moved, never deleted, into
## <dir>/conflict_<unix>/ (its .bak too, so a damaged winner never falls back into the losing
## history). When the local set wins, the cloud copies it replaces are downloaded into that folder
## first, and a cloud-only file is moved there and removed from the cloud. A listed cloud file that cannot be read stops the set: nothing local is
## replaced and nothing is uploaded over it this session (the _unread rule of the production code).
## Keeps at most KEEP conflict folders per profile.

const KEEP: int = 3
const BAK: String = ".bak"

var last_conflict: String = ""  # folder of the last archived losing set ("" = none)


func sync_dir(dir: String, prefix: String = "") -> Dictionary:
	var result: Dictionary = {}
	last_conflict = ""
	if not enabled():
		return result
	DirAccess.make_dir_recursive_absolute(dir)
	var cloud_names: Dictionary = {}
	for nm: String in list():
		if prefix == "" or nm.begins_with(prefix):
			var local_nm: String = nm.substr(prefix.length())
			if local_nm == local_nm.get_file() and local_nm.is_valid_filename():
				cloud_names[local_nm] = true
	var local_names: Dictionary = {}
	for nm: String in DirAccess.get_files_at(dir):
		if nm.ends_with(".save"):
			local_names[nm] = true
	# Read the whole cloud set first. One unreadable listed file: keep everything local, upload nothing.
	var cloud: Dictionary = {}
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
		cloud[nm] = tmp
		cloud_stamp = maxf(cloud_stamp, float(d.get("saved_unix", 0.0)))
	var local_stamp: float = 0.0
	for nm: String in local_names:
		var p: String = dir.path_join(nm)
		var d2: Dictionary = SaveManager.read_dict(p)
		if not d2.is_empty():
			local_stamp = maxf(local_stamp, saved_unix_of_file(p))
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
		return result
	if not cloud.is_empty() and cloud_stamp > local_stamp + 0.5:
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
	for nm: String in local_names:
		_unread.erase(prefix + nm)
		if push(dir.path_join(nm), prefix + nm):
			result[nm] = "local"
	last_conflict = arch2
	_prune(dir)
	return result


func _archive_dir(dir: String, stamp: float) -> String:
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


static func _prune(dir: String) -> void:
	var all: Array = conflicts(dir)
	while all.size() > KEEP:
		var old: String = dir.path_join(str(all.pop_front()))
		for f: String in DirAccess.get_files_at(old):
			DirAccess.remove_absolute(old.path_join(f))
		DirAccess.remove_absolute(old)
