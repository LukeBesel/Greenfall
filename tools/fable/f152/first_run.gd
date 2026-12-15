extends RefCounted
## F152 | Interrupted writes between "Choose your name" and the first checkpoint after the intro.
##
## The real code does the writing (SaveManager.write_dict / delete_save, CradleMode._fresh_profile).
## What this file adds is the place where the game stops: staged_reset() is CradleMode.reset_all
## with every file operation numbered, and it halts at the numbered point, leaving the disk as a
## kill or a power cut at that instant would. tests/test_fable_152.gd checks that a full staged
## run leaves the same files as the real reset_all, and that the four functions transcribed here
## still have the text they had when this was written.

const PROFILE := "profile.save"

## Text hashes of the functions this file follows step by step (see source_drift()).
const FOLLOWED := {
	"res://systems/cradle_mode.gd": ["_fresh_profile", "reset_all"],
	"res://autoload/SaveManager.gd": ["write_dict", "delete_save"],
}


# --- Files ---------------------------------------------------------------------------------

## Every file under `root` (one level of profile folders): {relative path: bytes}.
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
		for nm: String in DirAccess.get_files_at(root.path_join(dir)):
			DirAccess.remove_absolute(root.path_join(dir).path_join(nm))
		DirAccess.remove_absolute(root.path_join(dir))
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


## The entries of `snap` under a folder prefix ("p1/").
static func under(snap: Dictionary, prefix: String) -> Dictionary:
	var out := {}
	for rel: String in snap:
		if rel.begins_with(prefix):
			out[rel] = snap[rel]
	return out


## Paths whose bytes differ between two snapshots, or exist in only one.
static func changed(a: Dictionary, b: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for rel: String in a:
		if not b.has(rel) or b[rel] != a[rel]:
			out.append(rel)
	for rel: String in b:
		if not a.has(rel):
			out.append(rel)
	out.sort()
	return out


# --- One write, stopped part way -----------------------------------------------------------

## SaveManager.write_dict(path, d) stopped at `stage`:
## 0 the temporary file is half written; 1 it is whole and nothing was renamed;
## 2 the old file has become the backup and the new one still has its temporary name.
static func staged_write(path: String, d: Dictionary, stage: int) -> void:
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


## SaveManager.delete_save(slot) stopped after the side files (.tmp, .bak, .broken, .vN) are gone
## and before the save itself is removed.
static func staged_delete(slot: int) -> void:
	var path := SaveManager.slot_path(slot)
	var keep := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	var had := FileAccess.file_exists(path)
	SaveManager.delete_save(slot)
	if had:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(keep)
		f.close()


# --- The reset, stopped at a numbered point -------------------------------------------------

class Steps:
	var n := 0
	var stop := -1
	var names: Array[String] = []

	## True when the run halts here.
	func at(name: String) -> bool:
		names.append(name)
		n += 1
		return n - 1 == stop


static func _write(st: Steps, what: String, path: String, d: Dictionary) -> bool:
	for stage: int in 3:
		if st.at("%s, write stage %d" % [what, stage]):
			staged_write(path, d, stage)
			return true
	return false


## CradleMode.reset_all(pilot_name) halted at point `stop` (-1 runs to the end).
## Returns {halted, points, names}. The order of operations is reset_all's own.
static func staged_reset(pilot_name: String, stop: int) -> Dictionary:
	var st := Steps.new()
	st.stop = stop
	SaveManager.finish_write()
	var fresh: Dictionary = CradleMode._fresh_profile()
	var clean := ProfileSlots.clean_name(pilot_name)
	if clean != "":
		fresh["name"] = clean
	var path := CradleMode.profile_path()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	fresh["saved_unix"] = Time.get_unix_time_from_system()
	if st.at("before anything is written"):
		return _out(st, true)
	if _write(st, "first profile checkpoint", path, fresh):
		return _out(st, true)
	SaveManager.write_dict(path, fresh)
	for w: Dictionary in CradleMode.worlds():
		var slot := int(w.get("slot", 0))
		if slot != CradleMode.LEGACY_CHALLENGE_SLOT:
			if st.at("erasing world slot %d, side files gone" % slot):
				staged_delete(slot)
				return _out(st, true)
			SaveManager.delete_save(slot)
			if st.at("world slot %d erased" % slot):
				return _out(st, true)
	var start: Dictionary = fresh["worlds"][0]
	var reserved := int(start["slot"])
	if reserved != 0 and not SaveManager.has_save(0):
		start["slot"] = 0
		if _write(st, "profile moved back to slot 0", path, fresh):
			return _out(st, true)
		if not SaveManager.write_dict(path, fresh):
			start["slot"] = reserved
	if _write(st, "last profile checkpoint", path, fresh):
		return _out(st, true)
	SaveManager.write_dict(path, fresh)
	CradleMode.profile = fresh
	CradleMode.apply_current()
	return _out(st, false)


static func _out(st: Steps, halted: bool) -> Dictionary:
	return {"halted": halted, "points": st.n, "names": st.names}


# --- The player's side ---------------------------------------------------------------------

## The game closed and was opened again: nothing in memory survives.
static func relaunch() -> void:
	SaveManager.finish_write()
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()


## The profile picker's "Play" on profile n with a typed name (ui/profile_picker.gd _ask_name).
static func play_new(n: int, pilot_name: String) -> bool:
	if n != SaveManager.profile_slot:
		SaveManager.set_profile(n)
		CradleMode.reload_for_profile()
	return ProfilePicker.start_new_game(pilot_name)


## Continue on the current profile, as the title and the game scene do: pick the profile's
## current world, load its save if there is one. Returns the owner tag of what was loaded
## ("" for a new game with nothing loaded, "?" when the pick was refused).
static func continue_game() -> String:
	if not CradleMode.select_world(CradleMode.current_index()):
		return "?"
	if GameState.reload_in_memory:
		GameState.reload_in_memory = false
		return ""
	if SaveManager.has_save() and SaveManager.load_game():
		return str(GameState.flags.get("f152_owner", "untagged"))
	GameState.new_game()
	return ""


## Who a save file belongs to: the tag written with it, "" when there is no file, "unreadable".
static func owner_at(path: String) -> String:
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".tmp"):
		return ""
	var d := SaveManager.read_world(path)
	return "unreadable" if d.is_empty() else str((d.get("flags", {}) as Dictionary).get("f152_owner", "untagged"))


## The first checkpoint of a game owned by `owner`. Returns the owner of the file that was at
## that path just before ("" when it was free).
static func checkpoint(owner: String) -> String:
	var before := owner_at(SaveManager.slot_path())
	GameState.flags["f152_owner"] = owner
	SaveManager.save_game(false)
	return before


# --- Source drift --------------------------------------------------------------------------

static func func_text(file: String, fn: String) -> String:
	var src := FileAccess.get_file_as_string(file)
	var from := src.find("func %s(" % fn)
	if from < 0:
		return ""
	var to := src.find("\nfunc ", from + 1)
	var to2 := src.find("\nstatic func ", from + 1)
	if to < 0 or (to2 >= 0 and to2 < to):
		to = to2
	return src.substr(from, (to - from) if to >= 0 else -1).strip_edges()


static func source_hashes() -> Dictionary:
	var out := {}
	for file: String in FOLLOWED:
		for fn: String in FOLLOWED[file]:
			out[fn] = func_text(file, fn).md5_text()
	return out
