extends RefCounted
## Two copies of the game open on one save folder (started twice, or one left open on another
## desktop). Both used to autosave over the same slot, so the older one could write hours of the
## other's play away.
##
## Rule: before a save is replaced, the file on disk must be the one this copy last read or wrote.
## If it is not, the other copy went on from there and its file is the newer game: this copy's
## progress goes to <save>.other beside it (nothing is overwritten) and the player is asked which
## one to go on with (SaveManager._ask_other). There is no lock file, so a crash can never lock
## anyone out, and nothing here reads the clock.
##
## A file nobody read or wrote in this run counts as ours, as before. Reads and writes are noted
## by path; the checks also run on the autosave's thread.

enum { FAILED, OK_WRITTEN, ASIDE }

const ASIDE_EXT: String = ".other"
## The newest copies kept per save, and how often a second window can add one.
const KEEP: int = 5

static var _lock := Mutex.new()
## path -> {"md5": "" when there was no file, "gone": when the slot was last erased on purpose}
static var _seen: Dictionary = {}
## path -> the .other file this copy writes to while it is behind
static var _aside: Dictionary = {}
## The profile folder in which another copy has saved since ("" = none).
static var behind: String = ""
## Tests: every write takes this much longer, so a switch of planet or profile can meet it part way.
static var slow_ms: int = 0


static func _print_of(path: String) -> Dictionary:
	return {"md5": FileAccess.get_md5(path) if FileAccess.file_exists(path) else "",
		"gone": SaveManager.erased_at(path.get_base_dir(), path.get_file())}


## This copy has read, written or deleted `path`: what is on disk now is what it knows.
static func note(path: String, as_read: Dictionary = {}) -> void:
	var p := as_read if not as_read.is_empty() else _print_of(path)
	_lock.lock()
	_seen[path] = p
	_lock.unlock()


## What `path` is now, for note() after a read: taken before the read, a write in between shows.
static func look(path: String) -> Dictionary:
	return _print_of(path)


## Forget a whole profile folder (it was deleted here).
static func forget_dir(dir: String) -> void:
	_lock.lock()
	for path: String in _seen.keys():
		if path.get_base_dir() == dir:
			_seen.erase(path)
	_lock.unlock()
	release(dir)


## True when another copy of the game wrote or erased `path` since this one last read or wrote it.
static func changed(path: String) -> bool:
	_lock.lock()
	var was: Dictionary = _seen.get(path, {})
	_lock.unlock()
	if was.is_empty():
		return false
	var now := _print_of(path)
	if now["md5"] == was["md5"]:
		return false
	if now["md5"] == "":
		return float(now["gone"]) > float(was["gone"])  # erased in the other window; a file lost any other way is written again
	return not SaveManager.read_dict(path).is_empty()  # damage is no newer game


## Writes a save, or puts it beside a newer one. Safe on the autosave's thread.
static func write(path: String, d: Dictionary) -> int:
	if slow_ms > 0:
		OS.delay_msec(slow_ms)
	if behind == path.get_base_dir() or changed(path):
		behind = path.get_base_dir()
		return ASIDE if _write_aside(path, d) else FAILED
	if not SaveManager.write_dict(path, d):
		return FAILED
	note(path)
	return OK_WRITTEN


static func _write_aside(path: String, d: Dictionary) -> bool:
	if not _aside.has(path):
		_aside[path] = _new_aside(path)
	if not SaveManager.write_dict(_aside[path], d):
		return false
	DirAccess.remove_absolute(str(_aside[path]) + SaveManager.BACKUP_EXT)
	return true


## A free <save>.other, .other.2, ... name. Past KEEP the oldest copy goes.
static func _new_aside(path: String) -> String:
	var have := asides(path)
	while have.size() >= KEEP:
		DirAccess.remove_absolute(have.pop_front())
	var last := 0
	for f: String in have:
		last = maxi(last, _number_of(f))
	return path + ASIDE_EXT + ("" if last == 0 else ".%d" % (last + 1))


static func _number_of(aside: String) -> int:
	var tail := aside.get_slice(ASIDE_EXT, aside.get_slice_count(ASIDE_EXT) - 1)
	return maxi(1, int(tail.trim_prefix(".")))


## The copies kept beside `path`, oldest first.
static func asides(path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := path.get_base_dir()
	if DirAccess.dir_exists_absolute(dir):
		for nm: String in DirAccess.get_files_at(dir):
			var tail := nm.trim_prefix(path.get_file() + ASIDE_EXT)
			if tail != nm and (tail == "" or tail.trim_prefix(".").is_valid_int()):
				out.append(dir.path_join(nm))
	out.sort_custom(func(a: String, b: String) -> bool: return _number_of(a) < _number_of(b))
	return out


## This copy reads the folder again (or leaves it): it is no longer behind.
static func release(dir: String) -> void:
	if behind == dir:
		behind = ""
	for path: String in _aside.keys():
		if path.get_base_dir() == dir:
			_aside.erase(path)


## "Keep playing this one": the other window's newer files are copied beside the saves and this
## copy owns the folder again. Returns the newest stamp among them (a save made now must be later),
## or -1 when a copy could not be kept (a full disk): then nothing changes.
static func take_over(dir: String) -> float:
	var newest := 0.0
	var paths: Array = []
	for path: String in _seen:
		if path.get_base_dir() == dir and changed(path):
			paths.append(path)
	for path: String in paths:
		if not FileAccess.file_exists(path):
			continue
		# This copy's own .other of the minutes since is superseded by the save that follows.
		var to: String = _new_aside(path)
		if DirAccess.copy_absolute(path, to) != OK or FileAccess.get_md5(to) != FileAccess.get_md5(path):
			DirAccess.remove_absolute(to)
			return -1.0
		newest = maxf(newest, SaveManager._stamp_of(path))
	for path: String in paths:
		note(path)
	release(dir)
	return newest
