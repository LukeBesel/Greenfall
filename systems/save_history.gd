extends RefCounted
## [ss-damage] What keeps a damaged save from being the end of a game:
##
## Dated copies. (What tells a damaged file from a good one is systems/save_sum.gd.) Next to a save is
## one .bak, about a minute older, so a bad state is in both after two minutes. <save folder>/history/
## keeps a few older whole copies of each world and of the profile: from the start of the session,
## about 10 minutes, an hour and a day back, and from before a new version of the game first wrote over
## the file. A copy is only read when the save fails, and used when it is newer than its .tmp and its
## .bak (or those fail too): while saves come fast the .bak stays (SaveManager.SPARE_S), and a dated copy
## made in between is the later game. Copies are never
## uploaded (steam/steam_cloud.gd and Auto-Cloud take *.save in the save folder itself), never counted
## as saves (EXT, and no scanner looks in DIR), and they go when the player erases the game (forget,
## SaveManager.erased_at).
##
## A world copy and a profile copy can be of different ages than what is loaded beside them. That is
## the case Parts receipts (systems/campaign_parts.gd), settlements (systems/settlement.gd) and
## Homeward.settle_paid_drive already reconcile for .bak, and nothing here steps around them.

const DIR: String = "history"
const EXT: String = ".copy"
const BUILD_FILE: String = "build.txt"
## A new copy once the newest is this old.
const EVERY_S: float = 600.0
## Kept: the newest copy in each of the last N spans of that many seconds that have one.
const KEEP: Array = [[600, 2], [3600, 2], [86400, 3]]
## Kept besides: this many of the newest copies with that tag.
const KEEP_TAG: Dictionary = {"start": 2, "update": 2, "kept": 3}
const MAX_BYTES: int = 64 * 1024 * 1024  # one profile's whole history folder
const MIN_FREE: int = 256 * 1024 * 1024  # the last free space belongs to the save itself


# --- Which file a read came from -------------------------------------------------------------------

## path -> {"from", "stamp"} for the last read of a save or profile through its copies: "" the file
## itself, ".tmp", ".bak", "history", "loose" (the only one left, checksum wrong), "none".
## "damaged": a copy before the one used was there and could not be used. Main thread only.
static var _source: Dictionary = {}


static func note(path: String, from: String, damaged: bool, d: Dictionary) -> void:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		var t: Variant = d.get("saved_unix", 0.0)
		_source[path] = {"from": from, "damaged": damaged, "stamp": float(t) if SaveManager._number(t) else 0.0}


static func source(path: String) -> Dictionary:
	return _source.get(path, {"from": "", "damaged": false, "stamp": 0.0})


## "12 minutes ago", for a saved_unix stamp.
static func age(stamp: float) -> String:
	var s := maxf(Time.get_unix_time_from_system() - stamp, 0.0)
	var m := int(s / 60.0)
	if m < 1:
		return TranslationServer.translate("less than a minute ago")
	if m < 60:
		return TranslationServer.translate_plural("%d minute ago", "%d minutes ago", m) % m
	if m < 2880:
		var h := roundi(m / 60.0)
		return TranslationServer.translate_plural("%d hour ago", "%d hours ago", h) % h
	var days := roundi(m / 1440.0)
	return TranslationServer.translate_plural("%d day ago", "%d days ago", days) % days


# --- Dated copies ----------------------------------------------------------------------------------

static func folder(path: String) -> String:
	return path.get_base_dir().path_join(DIR)


## The copies of one save, newest first: [{file, stamp, tag}].
static func copies(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir := folder(path)
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var head := path.get_file().get_basename() + "-"
	for nm: String in DirAccess.get_files_at(dir):
		if not nm.begins_with(head) or not nm.ends_with(EXT):
			continue
		var bits := nm.trim_prefix(head).trim_suffix(EXT).split("-")
		if bits.size() == 2 and bits[0].is_valid_int():
			out.append({"file": dir.path_join(nm), "stamp": float(bits[0]), "tag": bits[1]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["stamp"] > b["stamp"])
	return out


## The newest copy that reads whole and was not erased since: {data, file, stamp}, or {}.
## `after`: only one later than that, for a caller that has a whole file from then. A date still to come
## is from a clock that was wrong, and says nothing about which of the two is later.
static func newest(path: String, after: float = -1.0) -> Dictionary:
	var gone := SaveManager.erased_at(path.get_base_dir(), path.get_file())
	for c: Dictionary in copies(path):
		if after >= 0.0 and c["stamp"] > Time.get_unix_time_from_system() + 60.0:
			continue
		if c["stamp"] <= after:
			break
		if c["stamp"] <= gone or _failed.has("%s@%d" % [path, int(c["stamp"])]):
			continue
		var d := SaveManager.read_dict(c["file"])
		if not d.is_empty() and shaped(path, d):
			return {"data": d, "file": c["file"], "stamp": c["stamp"]}
	return {}


## A save's file, or the copy to use when it is damaged or gone: {data, from, file, damaged}, from as in
## note() ("none" and no data when nothing reads whole). The file itself comes first, whatever its age,
## and without a damaged one a whole .tmp, the save cut off between its renames. After a damaged one it
## is the newest of the .tmp, the .bak and the dated copies. `fits`: whether what was read is such a save.
static func choose(path: String, fits: Callable) -> Dictionary:
	var best := {"data": {}, "from": "none", "file": "", "damaged": [] as Array[String]}
	var at := -1.0
	for ext: String in ["", ".tmp", SaveManager.BACKUP_EXT]:
		if not FileAccess.file_exists(path + ext):
			continue
		var d := SaveManager.read_dict(path + ext)
		if d.is_empty() or not fits.call(d):
			(best["damaged"] as Array[String]).append(ext)
			continue
		var t := stamp_in(d)
		if t > at:
			at = t
			best.merge({"data": d, "from": ext, "file": path + ext}, true)
		if (best["damaged"] as Array[String]).is_empty():
			return best
	var old := newest(path, at)
	if not old.is_empty():
		best.merge({"data": old["data"], "from": "history", "file": old["file"]}, true)
	return best


static func stamp_in(d: Dictionary) -> float:
	var t: Variant = d.get("saved_unix", 0.0)
	return maxf(float(t), 0.0) if SaveManager._number(t) else 0.0


static func shaped(path: String, d: Dictionary) -> bool:
	return CradleMode.profile_well_formed(d) if path.get_file() == CradleMode.PROFILE_FILE \
		else SaveManager.well_formed(d) and not stray(path, d)


## True when the file at `path` holds another planet's globe than the profile lists for that slot (two
## slots swapped by hand or by a sync tool). The scene throws such a globe away and builds the listed
## planet fresh (scenes/slice_orbit.gd), and the next save would then write that over the other world.
static var check_planets: bool = true
static func stray(path: String, d: Dictionary) -> bool:
	var orbit: Variant = d.get("orbit")
	if not check_planets or CradleMode.profile.is_empty() or path.get_base_dir() != SaveManager.save_dir() \
			or not orbit is Dictionary or not (orbit as Dictionary).get("planet_id") is String:
		return false
	for w: Dictionary in CradleMode.worlds():
		if "slot_%d.save" % int(w.get("slot", -1)) == path.get_file() and CradleMode.CampaignParts.campaign(w):
			return str(orbit["planet_id"]) != str(Homeward.planet_def(maxi(Homeward._planet_of(w), 0)).get("id", ""))
	return false


## A file read whole for play: its first rewrite keeps it. path -> {stamp, tag}. Main thread only.
static var _loaded: Dictionary = {}


static func loaded(path: String, d: Dictionary) -> void:
	var t: Variant = d.get("saved_unix", 0.0)
	if not SaveManager._number(t) or float(t) <= 0.0:
		t = float(FileAccess.get_modified_time(path)) if FileAccess.file_exists(path) else 0.0
	if d.is_empty() or float(t) <= 0.0:
		return
	_loaded[path] = {"stamp": float(t), "tag": "start" if last_build(path) == build() else "update"}


## Copies that read well but whose world could not be built (SaveManager._load_older): not tried again.
static var _failed: Dictionary = {}
## Held while copies are taken away: the profile is saved on the game's own thread, a world on another,
## and both tidy the same folder.
static var _tidying := Mutex.new()


static func failed(path: String, stamp: float) -> void:
	_failed["%s@%d" % [path, int(stamp)]] = true


# --- Did the load lose anything? -------------------------------------------------------------------

## A save can be whole and still hold a value no script expects (a bug's null where a list was). The
## reader stops there, the world comes up without its robots or its cleaned hexes, and the next save
## makes that the truth. No check knows every value, so the sizes are compared instead: what was
## loaded, and what the first save after it is about to write.
const WEIGHT_MIN: int = 40
## Only what no play makes smaller. Lumi's bag empties in a minute, and an older save's hex levels and
## base worlds are written shorter by this build: both looked like a loss, and a healthy game was
## swapped for an older one. The robots without the bales beside them in the file, and without what they
## carry: a hauler sold 39 of 40 bales before the first save, and that looked like a loss too.
const WEIGHT_KEYS: Array[String] = ["/orbit/robots/robots", "/orbit/hexes_paid", "/orbit/hub_plan", "/orbit/sites", "/upgrades"]


static func weights(d: Dictionary) -> Dictionary:
	var out := {}
	for k: String in WEIGHT_KEYS:
		var v: Variant = d
		for part: String in k.substr(1).split("/"):
			v = (v as Dictionary).get(part) if v is Dictionary else null
		if k == "/orbit/robots/robots" and v is Array:
			v = (v as Array).map(_unloaded)
		if v != null:
			out[k] = _weight(v)
	return out


## A robot as saved, without its load. "manual_*": what Lumi's own bales among it are worth and hold.
static func _unloaded(robot: Variant) -> Variant:
	if not robot is Dictionary:
		return robot
	var bare: Dictionary = (robot as Dictionary).duplicate()
	for load_key: String in ["carry", "manual_raw", "manual_info"]:
		bare.erase(load_key)
	return bare


static func _weight(v: Variant) -> int:
	if v is String:
		return 1 + (v as String).length() / 8
	var n := 1
	if v is Dictionary:
		for k: Variant in v:
			n += 1 + _weight(v[k])
	elif v is Array:
		for x: Variant in v:
			n += _weight(x)
	return n


## The parts of a save that came out at less than half of what was loaded.
static func shrunk(was: Dictionary, now: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k: String in was:
		if int(was[k]) >= WEIGHT_MIN and int(now.get(k, 0)) * 2 < int(was[k]):
			out.append(k)
	return out


static func weigh_loaded(path: String, d: Dictionary) -> void:
	if _loaded.has(path):
		_loaded[path]["weights"] = weights(d)


## What before_write needs, handed over once (a write can run on another thread).
static func take(path: String) -> Dictionary:
	var first: Dictionary = _loaded.get(path, {})
	_loaded.erase(path)
	return first


## `d`: what is about to be written, compared with what was loaded (first.weights). A file that lost
## something is kept longer, and first.lost says so.
## False when nothing should be written: the file is fine, the load was not, and an older copy that
## can be tried is there (SaveManager._load_older).
static func before_write(path: String, first: Dictionary, d: Dictionary = {}) -> bool:
	if first.is_empty():
		return true
	var lost: Array[String] = shrunk(first["weights"], weights(d)) if first.has("weights") else ([] as Array[String])
	if not lost.is_empty():
		push_warning("[save] %s: smaller than what was loaded: %s. The loaded file is kept" % [path.get_file(), ", ".join(lost)])
		first["lost"] = lost
		if first["tag"] == "start":  # after an update a changed layout is possible: only kept and said
			if first.get("may_go_back", false) and older_ok(path):
				first["go_back"] = true
				return false
			first["tag"] = "kept"
		var bak := path + SaveManager.BACKUP_EXT  # this write deletes it, and it may be the last whole one
		if FileAccess.file_exists(bak):
			keep(path, SaveManager._stamp_of(bak), "kept", bak)
	if keep(path, first["stamp"], first["tag"]):
		_write_build(path)
	return true


static func older_ok(path: String) -> bool:
	var bak := path + SaveManager.BACKUP_EXT
	if FileAccess.file_exists(bak):
		var d := SaveManager.read_dict(bak)
		if not d.is_empty() and shaped(path, d) and not _failed.has("%s@%d" % [path, int(SaveManager._stamp_of(bak))]):
			return true
	return not newest(path).is_empty()


## After a write that reached the disk. `tag` forces a copy when the newest one has another tag
## (the profile: its number of planets).
static func after_write(path: String, stamp: float, tag: String = "") -> void:
	var have := copies(path)
	if not have.is_empty() and stamp - float(have[0]["stamp"]) < EVERY_S:
		if tag == "" or have.any(func(c: Dictionary) -> bool: return c["tag"] == tag):
			return
	keep(path, stamp, tag if tag != "" else "play")


## Copies the file as it is, checked byte for byte. False when there is no copy.
static func keep(path: String, stamp: float, tag: String, from: String = "") -> bool:
	if from == "":
		from = path
	if stamp < 1.0 or stamp > SaveManager.STAMP_MAX:
		stamp = Time.get_unix_time_from_system()
	for c: Dictionary in copies(path):
		if int(c["stamp"]) == int(stamp):
			if tag in ["update", "kept"] and c["tag"] != tag:  # this one must outlive the usual thinning
				DirAccess.rename_absolute(c["file"], _name(path, stamp, tag))
			return true
	var bytes := FileAccess.get_file_as_bytes(from) if FileAccess.file_exists(from) else PackedByteArray()
	if not SteamCloud.complete_save(bytes):
		return false
	var dir := folder(path)
	DirAccess.make_dir_recursive_absolute(dir)
	var da := DirAccess.open(dir)
	if da == null or (da.get_space_left() > 0 and da.get_space_left() < MIN_FREE):
		return false
	var part := dir.path_join(path.get_file() + ".part")
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	if FileAccess.get_file_as_bytes(part) != bytes or DirAccess.rename_absolute(part, _name(path, stamp, tag)) != OK:
		DirAccess.remove_absolute(part)
		return false
	thin(path)
	return true


static func _name(path: String, stamp: float, tag: String) -> String:
	return folder(path).path_join("%s-%d-%s%s" % [path.get_file().get_basename(), int(stamp), tag, EXT])


static func thin(path: String) -> void:
	_tidying.lock()
	var have := copies(path)
	var stay := keepers(have)
	for c: Dictionary in have:
		if not stay.has(c["file"]):
			DirAccess.remove_absolute(c["file"])
	_cap(folder(path))
	_tidying.unlock()


## Which of `have` (newest first) stay: {file: true}. The newest always does.
static func keepers(have: Array[Dictionary]) -> Dictionary:
	var stay := {}
	for rule: Array in KEEP:
		var spans := {}
		for c: Dictionary in have:
			var span := int(float(c["stamp"]) / float(rule[0]))
			if spans.has(span):
				continue
			if spans.size() >= int(rule[1]):
				break
			spans[span] = true
			stay[c["file"]] = true
	for tag: String in KEEP_TAG:
		var n := 0
		for c: Dictionary in have:
			if c["tag"] == tag and n < int(KEEP_TAG[tag]):
				n += 1
				stay[c["file"]] = true
	return stay


## Over the size limit the oldest copies go first, never the newest one of a save.
static func _cap(dir: String) -> void:
	var all: Array = []
	var newest_of := {}
	var total := 0
	for nm: String in DirAccess.get_files_at(dir):
		if not nm.ends_with(EXT):
			continue
		var bits := nm.split("-")
		var size := FileAccess.get_size(dir.path_join(nm))
		total += size
		var t := int(bits[1]) if bits.size() == 3 else 0
		all.append([t, nm, size])
		newest_of[bits[0]] = maxi(t, int(newest_of.get(bits[0], 0)))
	all.sort()
	for a: Array in all:
		if total <= MAX_BYTES:
			return
		if int(a[0]) < int(newest_of[(a[1] as String).get_slice("-", 0)]):
			DirAccess.remove_absolute(dir.path_join(a[1]))
			total -= int(a[2])


## The player erased this save: its copies go too. Returns the newest stamp among them.
static func forget(path: String) -> float:
	_loaded.erase(path)
	var t := 0.0
	for c: Dictionary in copies(path):
		t = maxf(t, c["stamp"])
	var dir := folder(path)
	if DirAccess.dir_exists_absolute(dir):
		var stem := path.get_file().get_basename()
		for nm: String in DirAccess.get_files_at(dir):
			if nm.begins_with(stem + "-") or nm.begins_with(stem + "."):
				DirAccess.remove_absolute(dir.path_join(nm))
	return t


# --- Files that are gone ---------------------------------------------------------------------------

## A listed, played world whose file is gone (not erased: see SaveManager.erased_at) gets the copy
## saved before it back under its own name, or a dated one that is newer. Writes only where nothing is.
## Returns the stamp of the copy, 0 when there was nothing to do.
static func bring_back(path: String) -> float:
	if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".tmp"):
		return 0.0
	var bak := path + SaveManager.BACKUP_EXT
	var at := -1.0
	if FileAccess.file_exists(bak):
		var d := SaveManager.read_dict(bak)
		var t: Variant = d.get("saved_unix", 0.0)
		if not d.is_empty() and shaped(path, d) and SaveManager._number(t) and not _failed.has("%s@%d" % [path, int(t)]) \
				and float(t) > SaveManager.erased_at(path.get_base_dir(), path.get_file()):
			at = float(t)
	var old := newest(path, at)
	if not old.is_empty() and put(old["file"], path):
		return float(old["stamp"])
	return at if at > 0.0 and put(bak, path) else 0.0


## Copies `from` to the free name `path`, never half: through another name, checked.
static func put(from: String, path: String) -> bool:
	var part := path + ".part"
	if DirAccess.copy_absolute(from, part) == OK and FileAccess.get_file_as_bytes(part) == FileAccess.get_file_as_bytes(from) \
			and DirAccess.rename_absolute(part, path) == OK:
		return true
	DirAccess.remove_absolute(part)
	return false


## A folder under a save's name (a broken sync or unpack tool) stops every later write: moved aside.
static func clear_folders(path: String) -> void:
	for ext: String in ["", ".tmp", SaveManager.BACKUP_EXT]:
		if DirAccess.dir_exists_absolute(path + ext) and DirAccess.remove_absolute(path + ext) != OK:
			SaveManager.set_aside(path + ext, path)


# --- The game's version ----------------------------------------------------------------------------

static func build() -> String:
	return "%s/%d" % [ProjectSettings.get_setting("application/config/version", ""), GameState.SAVE_VERSION]


static func last_build(path: String) -> String:
	var p := folder(path).path_join(path.get_file().get_basename() + "." + BUILD_FILE)
	return FileAccess.get_file_as_string(p).strip_edges() if FileAccess.file_exists(p) else ""


static func _write_build(path: String) -> void:
	if last_build(path) == build():
		return
	var f := FileAccess.open(folder(path).path_join(path.get_file().get_basename() + "." + BUILD_FILE), FileAccess.WRITE)
	if f:
		f.store_string(build())
