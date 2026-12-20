extends RefCounted
## [O123] Builds real multi-world profiles with production calls and damages them.
## Used by tools/opus/o123/run_node.gd (measurement) and tests/test_opus_123.gd.
## Needs the autoloads (load it at runtime from a -s script).
##
## Every world is made by the game's own flight: SaveManager.save_game (departure checkpoint),
## Homeward.travel_to_planet (bank, new world or switch_world, arrival kit, profile write),
## OrbitSites.prepare_arrival, SaveManager.save_game (arrival checkpoint).
##
## Evidence modes (what a slot file carries about its planet):
##   "headless"  as a headless run writes it: no globe, so no orbit.planet_id; the arrival flag
##               home_arrived_planet stays because no HomewardDirector plays the arrival.
##   "globe"     as the real game writes it: SliceOrbit's persist stamps orbit.planet_id on every
##               save (scenes/slice_orbit.gd:1447) and HomewardDirector erases home_arrived_planet
##               when the arrival plays (systems/homeward_director.gd:105). FIXTURE: both are
##               applied by this script before each save, not by the real scene.
##   "bare"      neither (an old save or a globe never built): later worlds name no planet.

const PLANET_IDS := ["verdance", "ochre", "tidewell", "rime", "anvil"]

## route: planets visited after Verdance, in order (the last one is where the profile ends).
## leftovers: slot numbers to occupy with a stray file just before each flight (cleared at the end)
## so production's _next_slot skips them and the worlds get slot-number gaps.
const SPECS := {
	"W2": {"route": [1, 0], "leftovers": []},  # O012's profile: Verdance -> Ochre -> Verdance
	"W2o": {"route": [1], "leftovers": []},  # ends on Ochre (current 1)
	"W3": {"route": [1, 2, 0], "leftovers": []},  # Verdance -> Ochre -> Tidewell -> Verdance
	"W3gap": {"route": [1, 2, 0], "leftovers": [1, 3]},  # same, Ochre in slot 2 and Tidewell in slot 4
}


static func dir() -> String:
	return SaveManager.save_dir()


static func wipe() -> void:
	var d := dir()
	DirAccess.make_dir_recursive_absolute(d)
	for nm: String in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(nm))


static func relaunch() -> void:
	CradleMode.profile = {}
	CradleMode.reload_for_profile()
	GameState.new_game()


static func _evidence(mode: String) -> void:
	if mode == "headless":
		return
	GameState.flags.erase("home_arrived_planet")
	if mode == "globe":
		var k := Homeward.current_planet()
		GameState.orbit["planet_id"] = PLANET_IDS[k] if k >= 0 else "?"
	else:
		GameState.orbit.erase("planet_id")


static func _save(mode: String, marker: String) -> bool:
	_evidence(mode)
	GameState.orbit["o123_marker"] = marker
	return SaveManager.save_game(false)


static func _fly(k: int, mode: String, leftover: int) -> bool:
	if leftover >= 0:
		SaveManager.write_dict(dir().path_join("slot_%d.save" % leftover), {"saved_unix": 1.0})
	if not Homeward.travel_to_planet(k, null):
		return false
	OrbitSites.prepare_arrival()
	return _save(mode, "%s-arrive" % PLANET_IDS[k])


## Builds profile `name` under evidence `mode` in the current save dir. Returns "" or an error.
## Also returns the pristine profile through `out` (key "profile") and the file bytes ("files").
static func build(name: String, mode: String, out: Dictionary) -> String:
	var spec: Dictionary = SPECS[name]
	wipe()
	relaunch()
	Homeward.state()["drive"] = 5  # a paid Orbital drive: profile-only state (lost with the profile)
	GameState.add_currency("cubes", BigNum.from_float(1000.0))
	GameState.add_currency("parts", BigNum.from_float(37.25))
	if not _save(mode, "verdance-1"):
		return "first save"
	var route: Array = spec["route"]
	var lefts: Array = spec["leftovers"]
	for n: int in route.size():
		var k := int(route[n])
		if not _save(mode, "%s-leave" % PLANET_IDS[Homeward.current_planet()]):
			return "departure save %d" % n
		if not _fly(k, mode, int(lefts[n]) if n < lefts.size() else -1):
			return "flight to %d" % k
		GameState.add_currency("cubes", BigNum.from_float(5.0 + n))
		GameState.spend("parts", BigNum.from_float(10.0 * (n + 1)))
		if not _save(mode, "%s-play" % PLANET_IDS[k]):
			return "play save %d" % n
	for s: Variant in lefts:
		for ext: String in ["", ".bak", ".tmp"]:
			DirAccess.remove_absolute(dir().path_join("slot_%d.save%s" % [int(s), ext]))
	out["profile"] = SaveManager.read_dict(CradleMode.profile_path())
	out["files"] = snapshot()
	out["parts"] = GameState.get_currency("parts").to_float()
	return ""


static func snapshot() -> Dictionary:
	var files := {}
	for nm: String in DirAccess.get_files_at(dir()):
		files[nm] = FileAccess.get_file_as_bytes(dir().path_join(nm))
	return files


static func restore(files: Dictionary) -> void:
	wipe()
	for nm: String in files:
		FileAccess.open(dir().path_join(nm), FileAccess.WRITE).store_buffer(files[nm])


## Writes `d` exactly at `path` (compressed like a save) without rotating a backup.
static func put(path: String, d: Dictionary) -> void:
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_buffer(JSON.stringify(d).to_utf8_buffer())
	f = null


static func put_bytes(name: String, bytes: PackedByteArray) -> void:
	FileAccess.open(dir().path_join(name), FileAccess.WRITE).store_buffer(bytes)


static func garbage(n: int, seed_v: int) -> PackedByteArray:
	var g := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i: int in maxi(n, 64):
		g.append(rng.randi() & 255)
	return g


## O012's six damage kinds for one file.
static func damage(name: String, kind: String, pristine: Dictionary, seed_v: int = 12) -> void:
	var p := dir().path_join(name)
	var src: PackedByteArray = pristine.get(name, PackedByteArray())
	match kind:
		"missing":
			DirAccess.remove_absolute(p)
		"zero":
			FileAccess.open(p, FileAccess.WRITE)
		"half":
			put_bytes(name, src.slice(0, src.size() / 2))
		"garbage":
			put_bytes(name, garbage(src.size(), seed_v))
		"shape":
			put(p, {"version": 7, "flags": "oops", "currencies": [], "worlds": 3, "current": "x"})
		"empty":
			put(p, {})


static func edit(name: String, f: Callable) -> void:
	var p := dir().path_join(name)
	var d := SaveManager.read_dict(p)
	f.call(d)
	put(p, d)


## The slot holding planet k in a pristine profile.
static func slot_of(profile: Dictionary, k: int) -> int:
	for w: Dictionary in profile.get("worlds", []):
		var pk: int = 0 if not w.has("planet") else PLANET_IDS.find(str(w["planet"]))
		if pk == k:
			return int(w["slot"])
	return -1


static func copy(from: String, to: String) -> void:
	DirAccess.copy_absolute(dir().path_join(from), dir().path_join(to))


## The named damage cases on top of "both profile copies lost". Each returns its expected verdict:
## "" = unique recovery equal to the original, else the refusal reason that must appear.
## Cases that do not apply to a profile return "skip".
static func apply_case(c: String, profile: Dictionary, mode: String) -> String:
	var d := dir()
	DirAccess.remove_absolute(d.path_join("profile.save"))
	DirAccess.remove_absolute(d.path_join("profile.save.bak"))
	var later := slot_of(profile, 1)  # Ochre
	var s1 := "slot_%d.save" % later
	var expect_lost := "planet_unknown" if mode == "bare" else ""
	match c:
		"lost":
			return expect_lost
		"home_missing":
			DirAccess.remove_absolute(d.path_join("slot_0.save"))
			DirAccess.remove_absolute(d.path_join("slot_0.save.bak"))
			return "home_missing"
		"home_lone_bak":
			DirAccess.remove_absolute(d.path_join("slot_0.save"))
			return "orphan_copy"
		"dup_planet":  # a sync or a manual copy put Ochre into a second slot
			for ext: String in ["", ".bak"]:
				copy(s1 + ext, "slot_6.save" + ext)
			return "same_planet" if mode != "bare" else "planet_unknown"
		"copies_disagree":  # Ochre's backup is really Verdance's
			copy("slot_0.save", s1 + ".bak")
			return "copies_disagree"
		"inner_disagree":  # the main copy says world 2 in its stats, world 1 in its flags
			edit(s1, func(x: Dictionary) -> void: x["stats"]["world_index"] = 2.0)
			return "copies_disagree"
		"planet_unknown":
			for ext: String in ["", ".bak"]:
				edit(s1 + ext, func(x: Dictionary) -> void:
					x["orbit"].erase("planet_id")
					x["flags"].erase("home_arrived_planet"))
			return "planet_unknown"
		"unreadable":
			put_bytes(s1, garbage(4000, 5))
			put_bytes(s1 + ".bak", garbage(4000, 6))
			return "unreadable_slot"
		"world_lost":  # every copy of Ochre is gone
			DirAccess.remove_absolute(d.path_join(s1))
			DirAccess.remove_absolute(d.path_join(s1 + ".bak"))
			# Ochre is current and Verdance was last saved before Ochre existed: no surviving file
			# records that Ochre was ever made. Nothing to refuse on (see the report's blind spots).
			if int(profile.get("current", 0)) == 1 and profile.get("worlds", []).size() == 2:
				return "undetectable"
			return "receipt_missing_slot"
		"current_tie":
			var top := 0
			for nm: String in DirAccess.get_files_at(d):
				if nm.ends_with(".save"):
					top = maxi(top, int(SaveManager.read_dict(d.path_join(nm)).get(CradleMode.CampaignParts.KEY, {}).get("rev", 0)))
			var cur := "slot_%d.save" % int(profile["worlds"][int(profile.get("current", 0))]["slot"])
			var other := "slot_0.save" if cur != "slot_0.save" else s1
			var r: Dictionary = SaveManager.read_dict(d.path_join(cur))[CradleMode.CampaignParts.KEY]
			edit(other, func(x: Dictionary) -> void: x[CradleMode.CampaignParts.KEY] = r.duplicate(true))
			return "current_ambiguous" if mode != "bare" else "planet_unknown"
		"orphan_other":  # a lone backup of a slot no world uses
			copy(s1, "slot_6.save.bak")
			return "orphan_copy"
		"legacy_nine":  # the retired challenge slot is never a world
			copy(s1, "slot_9.save")
			return expect_lost
		"tmp_only":  # Ochre's write cut between its two renames
			DirAccess.rename_absolute(d.path_join(s1), d.path_join(s1 + ".tmp"))
			return expect_lost
		"main_garbage":  # Ochre's main file is garbage, its backup good
			put_bytes(s1, garbage(4000, 7))
			return expect_lost
		"leftover_kept":  # a stray Verdance-like file in an unused slot (reset leftover)
			SaveManager.write_dict(d.path_join("slot_5.save"), {"saved_unix": 1.0})
			return "same_planet" if mode != "bare" else "planet_unknown"
	return "skip"


const CASES := ["lost", "home_missing", "home_lone_bak", "dup_planet", "copies_disagree", "inner_disagree",
	"planet_unknown", "unreadable", "world_lost", "current_tie", "orphan_other", "legacy_nine", "tmp_only",
	"main_garbage", "leftover_kept"]
