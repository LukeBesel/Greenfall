extends RefCounted
## F155 | Storage fails while the checkpoint that follows a reward is being written.
## The files are real (an isolated SaveManager.dev_dir), the reward is the game's own
## (Bloom.check pays the First Meadow milestone, HubPlan.grant pays a landmark gift of Parts),
## and the save is SaveManager.save_game. This file only places the fault: a folder where the
## temporary file should go makes the write refuse, and staged() leaves the disk as it is when
## the machine stops part way through SaveManager.write_dict.

const FAULTS := [
	"world file refused",
	"world file half written, then power lost",
	"world file written under its temporary name, then power lost",
	"old world file moved to backup, new one not yet renamed, then power lost",
	"world file saved, profile refused",
	"world file saved, profile half written, then power lost",
	"world file saved, old profile moved to backup, new one not yet renamed, then power lost",
]
## Faults after which the game is still running (the write was refused, nothing died).
const STILL_RUNNING := [0, 4]


# --- Files ---------------------------------------------------------------------------------

static func snapshot(root: String) -> Dictionary:
	var out := {}
	if not DirAccess.dir_exists_absolute(root):
		return out
	for nm: String in DirAccess.get_files_at(root):
		out[nm] = FileAccess.get_file_as_bytes(root.path_join(nm))
	for dir: String in DirAccess.get_directories_at(root):
		for nm: String in DirAccess.get_files_at(root.path_join(dir)):
			out[dir.path_join(nm)] = FileAccess.get_file_as_bytes(root.path_join(dir).path_join(nm))
	return out


static func wipe(root: String) -> void:
	if not DirAccess.dir_exists_absolute(root):
		return
	for dir: String in DirAccess.get_directories_at(root):
		var sub := root.path_join(dir)
		for inner: String in DirAccess.get_directories_at(sub):
			DirAccess.remove_absolute(sub.path_join(inner))  # a blocker folder
		for nm: String in DirAccess.get_files_at(sub):
			DirAccess.remove_absolute(sub.path_join(nm))
		DirAccess.remove_absolute(sub)
	for nm: String in DirAccess.get_files_at(root):
		DirAccess.remove_absolute(root.path_join(nm))


static func restore(root: String, snap: Dictionary) -> void:
	wipe(root)
	DirAccess.make_dir_recursive_absolute(root)
	for rel: String in snap:
		DirAccess.make_dir_recursive_absolute(root.path_join(rel).get_base_dir())
		var f := FileAccess.open(root.path_join(rel), FileAccess.WRITE)
		f.store_buffer(snap[rel])
		f.close()


## SaveManager.write_dict(path, d) stopped at `stage`: 0 temporary file half written,
## 1 whole and not renamed, 2 old file already the backup and the new one not yet renamed.
static func staged(path: String, d: Dictionary, stage: int) -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_buffer(JSON.stringify(d).to_utf8_buffer())
	f.close()
	if stage == 0:
		var bytes := FileAccess.get_file_as_bytes(tmp)
		var cut := FileAccess.open(tmp, FileAccess.WRITE)
		cut.store_buffer(bytes.slice(0, bytes.size() / 2))
		cut.close()
	elif stage == 2 and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path + SaveManager.BACKUP_EXT)
		DirAccess.rename_absolute(path, path + SaveManager.BACKUP_EXT)


static func block(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path + ".tmp")


static func unblock(path: String) -> void:
	if DirAccess.dir_exists_absolute(path + ".tmp"):
		DirAccess.remove_absolute(path + ".tmp")


# --- The game ------------------------------------------------------------------------------

static func relaunch() -> void:
	SaveManager.finish_write()
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()


## Continue as the title and the game scene do. False when there was nothing to load.
static func continue_game() -> bool:
	if not CradleMode.select_world(CradleMode.current_index()):
		return false
	if GameState.reload_in_memory:
		GameState.reload_in_memory = false
		return true
	return SaveManager.has_save() and SaveManager.load_game()


## The reward: a Bloom milestone (cubes, marked done) and a landmark gift of Parts with the
## mark its caller keeps. Both are paid and marked in memory at once, as in play.
static func reward() -> void:
	Bloom.check({"thriving_hexes": 25.0})
	HubPlan.grant({"parts": 25.0})
	GameState.flags["f155_gift"] = true


## What the reward changes, as one comparable value.
static func state() -> Dictionary:
	return {"cubes": snappedf(GameState.get_currency("cubes").to_float(), 0.01), "parts": snappedf(GameState.get_currency("parts").to_float(), 0.01),
		"milestone": Bloom.is_done("first_meadow"), "gift": bool(GameState.flags.get("f155_gift", false))}


## Writes the checkpoint after the reward with fault `k`. Returns what save_game answered
## (true for the faults where power is lost: the game never learns).
static func faulty_checkpoint(k: int) -> bool:
	var world := SaveManager.slot_path()
	var profile := CradleMode.profile_path()
	match k:
		0:
			block(world)
			return SaveManager.save_game(false)
		1, 2, 3:
			var d: Dictionary = GameState.to_dict()
			CradleMode.CampaignParts.stamp(d)
			staged(world, d, k - 1)
			return true
		4:
			block(profile)
			return SaveManager.save_game(false)
		5, 6:
			# The world file lands whole; the profile write that follows it is the one cut off.
			var d2: Dictionary = GameState.to_dict()
			var parts: Dictionary = CradleMode.CampaignParts.stamp(d2)
			SaveManager.write_dict(world, d2)
			if not parts.is_empty():
				var p: Dictionary = CradleMode.to_dict().duplicate(true)
				p[CradleMode.CampaignParts.KEY] = parts
				staged(profile, p, 0 if k == 5 else 2)
			return true
	return false


static func clear_blocks() -> void:
	unblock(SaveManager.slot_path())
	unblock(CradleMode.profile_path())
