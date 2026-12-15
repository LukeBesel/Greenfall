extends RefCounted
## F161-F165. One computer in a save transfer replay: its own scratch save tree, its own clock
## and the real SteamCloud class talking to a shared fake cloud.
##
## The tree has the game's layout (SaveManager.root_dir / profile_dir): <root>/saves_round/pN/
## slot_K.save and profile.save, and <root>/saves/pN for the old flat game. Saves are written
## with the real SaveManager.write_dict (so .bak rotation is the game's) and read with
## SaveManager.read_dict. `sync()` is the cloud part of SteamService.attach, line for line, on
## this tree (attach itself is bound to the player's real user:// folder, which is never touched).
##
## `clock_offset` is this computer's clock error in seconds: every save it writes is stamped
## saved_unix = true time + clock_offset, as GameState.to_dict and CradleMode.save_profile stamp
## Time.get_unix_time_from_system().

const FakeSteam := preload("res://tools/fable/f161/fake_steam.gd")

var name: String
var root: String
var clock_offset: float = 0.0
var online: bool = true
var steam: FakeSteam
var cloud: SteamCloud
var log: Array = []


func _init(p_name: String, p_root: String, p_steam: FakeSteam, p_clock_offset: float = 0.0) -> void:
	name = p_name
	root = p_root
	steam = p_steam
	clock_offset = p_clock_offset
	cloud = SteamCloud.new(steam)
	DirAccess.make_dir_recursive_absolute(root)


func round_dir(n: int) -> String:
	return root.path_join("saves" + SaveManager.ROUND_SUFFIX).path_join("p%d" % n)


func flat_dir(n: int) -> String:
	return root.path_join("saves").path_join("p%d" % n)


func slot_path(n: int, slot: int) -> String:
	return round_dir(n).path_join("slot_%d.save" % slot)


func profile_path(n: int) -> String:
	return round_dir(n).path_join(CradleMode.PROFILE_FILE)


func read(path: String) -> Dictionary:
	return SaveManager.read_dict(path)


## Writes `d` as this computer would at true time `now`: stamps it, rotates the backup, and
## uploads when online (SteamService.on_saved -> SteamCloud.push, which never compares).
func write(path: String, d: Dictionary, now: float) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	d["saved_unix"] = now + clock_offset
	var ok: bool = SaveManager.write_dict(path, d)
	if ok and online:
		steam.who = name
		cloud.push(path)
	log.append({"t": now, "what": "write", "path": path.trim_prefix(root), "pushed": ok and online})
	return ok


## Start-up sync, as SteamService.attach: legacy adoption, the flat profiles, the round profiles.
func sync(now: float = 0.0) -> Dictionary:
	var out: Dictionary = {}
	if not online or not cloud.enabled():
		return out
	steam.who = name
	out["adopted"] = cloud.adopt_legacy("p1_")
	for n: int in range(1, SaveManager.PROFILES + 1):
		var res: Dictionary = cloud.sync_dir(flat_dir(n), SteamCloud.profile_prefix(n, false))
		for k: String in res:
			out["p%d_%s" % [n, k]] = res[k]
	for n: int in range(1, SaveManager.PROFILES + 1):
		var res2: Dictionary = cloud.sync_dir(round_dir(n), SteamCloud.profile_prefix(n, true))
		for k: String in res2:
			out["r_p%d_%s" % [n, k]] = res2[k]
	log.append({"t": now, "what": "sync", "result": out})
	return out


## Every file under this computer's save trees: relative path -> bytes.
func snapshot() -> Dictionary:
	var out: Dictionary = {}
	_walk(root, out)
	return out


func _walk(dir: String, out: Dictionary) -> void:
	for f: String in DirAccess.get_files_at(dir):
		out[dir.path_join(f).trim_prefix(root)] = FileAccess.get_file_as_bytes(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(d), out)


static func wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		wipe(dir.path_join(d))
	DirAccess.remove_absolute(dir)
