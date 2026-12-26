class_name CradleMode
extends RefCounted
## [late] Cradle Mode: the post-game prestige layer (booted by the CradleBoot autoload,
## systems/cradle_boot.gd, before any save is read).
## After the Cradle finale the ark can carry Lumi to a NEW world (systems/world_gen.gd): a fresh
## planet seed with its own biome mix, towns, name and two modifiers. Every world keeps its own
## save slot, so Verdance (world 0, slot 0) stays playable from the Ark Bridge (ui/ark_bridge.gd).
##
## The profile (user://saves/profile.save, next to the world slots) is the only state shared by
## worlds: the world list (seed, name, type, modifiers, slot, banked Starseeds, archived stats),
## the current world, Starseeds (prestige currency) and Heirloom levels (data/cradle.json).
## Heirlooms and the current world's modifiers reach the game through `stat_mod` (called from
## Economy.stat), so every system that reads a stat picks them up without knowing about worlds.
##
## Pure math is static (tests use it): prestige_earned, heirloom_cost, heirloom_mult, mod_mult.
## With --fresh (and no --save-dir) the profile is kept in memory only, so tests and dev runs
## never touch a player's worlds.

const PROFILE_FILE: String = "profile.save"
const PROFILE_VERSION: int = 1
## Retired challenge runs saved separately here. Never adopt this slot as
## a world or reuse it, even when only a backup remains on disk.
const LEGACY_CHALLENGE_SLOT := 9
const LockerItems := preload("res://systems/locker_items.gd")
const CampaignParts := preload("res://systems/campaign_parts.gd")
const Settlement := preload("res://systems/settlement.gd")  # [x007] settlement receipts
const IndexRecovery := preload("res://systems/profile_index_recovery.gd")
const ProfileEcho := preload("res://systems/profile_echo.gd")
const History := preload("res://systems/save_history.gd")  # [ss-damage]

## The profile in memory (see the class doc). Static so pure helpers and tests can reach it.
static var profile: Dictionary = {}
## Write the profile to disk (false under --fresh without --save-dir, and in tests).
static var persist: bool = false
## Tests / the save round trip point this somewhere harmless.
static var path_override: String = ""


static func boot() -> void:
	if not EventBus.game_loaded.is_connected(restore_locker):
		EventBus.game_loaded.connect(restore_locker)
	persist = not (DevHooks.has("fresh") or DevHooks.has("nosave")) or SaveManager.dev_dir != ""
	if persist and not DevHooks.has("fresh"):
		load_profile()
	elif persist and DevHooks.has("fresh"):
		profile = default_profile()  # [late] a fresh staged run starts a fresh profile too
		save_profile()
	else:
		profile = default_profile()
	apply_current()
	if persist and not DevHooks.has("fresh") and not SaveManager.has_save() and current_index() > 0:
		# A first landing cut before its checkpoint leaves the profile on a world with no save.
		# Every start that skips the title's Continue (--orbit, any dev argument) must make the
		# same choice: never build that planet blank, without its kit, over the Parts wallet.
		read_continue_save()
	if DevHooks.has("heirlooms"):  # dev: --heirlooms=id:lv+id:lv
		for spec: String in DevHooks.get_s("heirlooms", "").split("+", false):
			(profile["heirlooms"] as Dictionary)[spec.get_slice(":", 0)] = int(spec.get_slice(":", 1))
	if DevHooks.has("world"):  # dev: --world=N starts on the profile's world N (a new one lands fresh, with its kit)
		var wi: int = int(DevHooks.get_f("world", 0.0))
		var made: bool = false
		while worlds().size() <= wi:
			_add_world()
			made = true
		profile["current"] = wi
		profile["unlocked"] = true
		apply_current()
		if made or DevHooks.has("fresh"):
			prepare_new_world_state({})
	if DevHooks.has("planet-start"):  # [orbC] dev: start fresh on campaign planet ID (e.g. tidewell), as a rocket arrival would
		var pk: int = Homeward.planet_index(DevHooks.get_s("planet-start", "tidewell"))
		if pk > 0:
			var carry: Dictionary = _carry_flags()
			carry["rocket_tier"] = maxi(int(GameState.flags.get("rocket_tier", 1)), 1)  # as Homeward.travel_to_planet
			Homeward.make_planet_world(pk)
			profile["current"] = worlds().size() - 1
			profile["unlocked"] = true
			apply_current()
			prepare_new_world_state(carry)
			GameState.orbit["rocket_owned"] = true  # as OrbitSites.prepare_arrival
			GameState.orbit["rocket_site"] = 0


# --- Profile ---------------------------------------------------------------------------

static func default_profile() -> Dictionary:
	var w: Dictionary = WorldGen.make(0)
	w["slot"] = 0
	w["claimed"] = 0
	w["stats"] = {}
	return {"version": PROFILE_VERSION, "current": 0, "starseeds": 0.0, "starseeds_total": 0.0,
		"heirlooms": {}, "unlocked": false, "worlds": [w]}


static func profile_path() -> String:
	if path_override != "":
		return path_override
	return SaveManager.save_dir().path_join(PROFILE_FILE)


static func load_profile() -> void:
	recovered_notice = ""  # the line belongs to the profile it is about
	for p: String in [profile_path(), profile_path() + ".tmp"]:  # both can be read here; before they are
		SaveManager.saw(p, SaveManager.md5_of(p))
	SaveManager.damage_notice = ""  # [ss-damage] another profile's
	if persist:
		History.clear_folders(profile_path())
	var d: Dictionary = read_profile_copy(profile_path())
	SaveManager.tell_later(SaveManager.damage_text(profile_path()))
	History.loaded(profile_path(), d)
	if not d.get("worlds") is Array:
		d = recover_index(d)
		if d.has("index_hold"):
			SaveManager.tell_later(TranslationServer.translate("Your profile was damaged and could not be matched to all of your planets. Their saves are kept."))
	if SaveManager._number(d.get("version")) and int(d["version"]) > PROFILE_VERSION:
		# As for a world save (SaveManager.load_game): the next write drops what this build does not know.
		var newer := "%s.v%d" % [profile_path(), int(d["version"])]
		if not FileAccess.file_exists(newer):
			DirAccess.copy_absolute(profile_path(), newer)
	profile = from_dict(d)
	_bring_back_worlds()
	# The game may have stopped after paying for a drive but before publishing
	# its tier. Only the matching world checkpoint confirms this purchase.
	# The temporary token is deliberately absent from from_dict and new games.
	var pending: Variant = d.get("pending_drive")
	if pending is String and pending.length() == 32 and CampaignParts.campaign(current_world()):
		var slot := int(current_world()["slot"])
		var paid := SaveManager.read_world(SaveManager.slot_path(slot))
		var tier := int(Homeward.next_drive().get("tier", 0))
		if tier > 0 and paid.get("flags", {}).get("drive_payment") == pending \
				and paid.get("stats", {}).get("drive_tier") == tier:
			Homeward.state()["drive"] = tier
	adopt_paid_drive()


## [ss-damage] A world this profile has played whose save file is gone, though nobody erased it, gets
## the copy saved before it back (or the newest dated one). It used to count as never played: the
## planet started again from nothing and its second save deleted that copy. A first landing that never
## reached the disk has no such copy and no sign of having been played: it is left as it is.
static func _bring_back_worlds() -> void:
	if not persist or path_override != "":
		return
	var counted: Array = CampaignParts.receipt(_p()).get("slots", [])
	for w: Dictionary in worlds():
		var s := int(w.get("slot", -1))
		if s < 0 or s == LEGACY_CHALLENGE_SLOT:
			continue
		var path := SaveManager.slot_path(s)
		History.clear_folders(path)
		if not (w.has("last_unix") or s in counted or worlds().size() == 1):
			continue
		var t := History.bring_back(path)
		if t > 0.0:
			push_warning("[save] %s was gone: the copy saved before it is back in its place" % path.get_file())
			SaveManager.tell_later(TranslationServer.translate("Your save file was missing. A copy from {age} was loaded.").format({"age": History.age(t)}))


## [O124] A profile restored from an older copy (a cloud sync, a backup or a
## copied file) can predate drives that newer world checkpoints already paid
## for. Their Parts and local money keep the debit, so the tier must survive
## too. As for Parts, only a receipt revision newer than this profile's own
## says a checkpoint is newer, never its time or a larger tier alone. A fresh
## or reset profile has no receipt and adopts nothing.
static func adopt_paid_drive() -> void:
	var own := CampaignParts.receipt(_p())
	if own.is_empty():
		return
	var tier := Homeward.drive()
	for w: Dictionary in worlds():
		if not CampaignParts.campaign(w):
			continue
		var s := int(w.get("slot", -1))
		var data := SaveManager.read_world_head(SaveManager.slot_path(s))  # every start asks all five worlds: 2 s on finished ones
		var saved := CampaignParts.receipt(data)
		if saved.is_empty() or s not in saved["slots"] or int(saved["rev"]) <= int(own["rev"]):
			continue
		var t: Variant = data.get("stats", {}).get("drive_tier")
		if SaveManager._number(t) and t == int(t) and int(t) > tier and not Homeward.drive_def(int(t)).is_empty():
			tier = int(t)
	if tier > Homeward.drive():
		push_warning("[save] the profile was older than its worlds: drive tier %d restored from a newer checkpoint" % tier)
		Homeward.state()["drive"] = tier


## The profile can already point to a new planet when a first landing is
## interrupted. Continue from the most recent checkpoint in this profile.
## Leave every world on the list and do not write anything from the title.
static func read_continue_save() -> Dictionary:
	if SaveManager.slot == LEGACY_CHALLENGE_SLOT:
		apply_current()
	var saved := SaveManager.read_world(SaveManager.slot_path())
	if not saved.is_empty():
		return saved
	var best := -1
	for i: int in worlds().size():
		if i == current_index():
			continue
		var slot := int(worlds()[i].get("slot", 0))
		var candidate := SaveManager.read_world(SaveManager.slot_path(slot))
		if candidate.is_empty():
			continue
		if best < 0 or float(candidate.get("saved_unix", 0.0)) > float(saved.get("saved_unix", 0.0)):
			saved = candidate
			best = i
	if best >= 0:
		var lost := str(current_world().get("name", ""))
		var src := History.source(SaveManager.slot_path())
		profile["current"] = best
		apply_current()
		if src["from"] == "none" and src["damaged"]:  # [ss-damage]
			SaveManager.tell_later(TranslationServer.translate("The save on {planet} is damaged and could not be opened. It is kept. You continue on {other}.").format({
				"planet": TranslationServer.translate(lost), "other": TranslationServer.translate(world_name())}))
	return saved


## What recover_index put back, in one line; SaveManager.load_game tells the player.
static var recovered_notice: String = ""


## [O123] Every copy of the profile is lost or unusable, so nothing links the world saves to
## their planets. Rebuild the index from the world saves when exactly one index fits them
## (systems/profile_index_recovery.gd). Otherwise start from the default profile with a hold:
## while a slot it names is still on disk, no new world is made for a planet that slot could be,
## so the next flight cannot make a second Ochre with a second arrival kit. Writes nothing.
static func recover_index(lost: Dictionary) -> Dictionary:
	var dir := SaveManager.save_dir()
	if not persist or path_override != "":
		return lost
	var there := IndexRecovery.slot_files(dir)
	if there.is_empty():
		return lost
	for s: int in there:  # [ss-damage] a slot with only its backup left (not one the player erased)
		if s not in IndexRecovery.NOT_WORLD_SLOTS:
			History.check_planets = false
			History.bring_back(SaveManager.slot_path(s))
	History.check_planets = false  # the list to check against is what is lost
	var r := IndexRecovery.reconstruct(dir)
	History.check_planets = true
	if r["ok"]:
		if (r["worlds"] as Array).size() > 1:
			push_warning("[save] %s could not be read: %d worlds were relinked from their saves" % [PROFILE_FILE, (r["worlds"] as Array).size()])
		# [X016] O169: a relinked record has no away_total_s, but its slot still holds
		# flags.landing_paid_upto from the lost profile's count. Start the record's count at that
		# mark, or landing_claim caps every later stay on that world at 0 until it catches up.
		var rp: Variant = (r["profile"] as Dictionary).get("worlds")
		if rp is Array:
			# The drive is paid for with the worlds' own money, and each save says which one was fitted.
			var tier := 0
			for w: Variant in rp:
				var t: Variant = SaveManager.read_world(SaveManager.slot_path(int(w.get("slot", -1)))).get("stats", {}).get("drive_tier")
				if SaveManager._number(t) and int(t) > tier and not Homeward.drive_def(int(t)).is_empty():
					tier = int(t)
			if tier > 0:
				r["profile"]["homeward"] = {"drive": tier, "whole_cells": true}
			for w: Variant in rp:
				if w is Dictionary and not (w as Dictionary).has("away_total_s"):
					var f: Variant = SaveManager.read_world(SaveManager.slot_path(int(w.get("slot", -1)))).get("flags", {})
					if f is Dictionary and SaveManager._number(f.get("landing_paid_upto")) and float(f["landing_paid_upto"]) > 0.0:
						w["away_total_s"] = float(f["landing_paid_upto"])
			recovered_notice = ProfileEcho.restore(r["profile"])
		return r["profile"]
	var hold := {}
	var could := IndexRecovery.could_hold(r, [0])
	for s: int in could:
		hold[str(s)] = str(Homeward.planet_def(int(could[s])).get("id", "")) if int(could[s]) >= 0 else ""
	# Slots the newest Parts receipt counts but no file is left of: their arrival kit is already
	# in the balance. A new world reuses such a slot first, so CampaignParts never pays it again.
	var reuse: Array = []
	for x: Dictionary in r["refusals"]:
		if x["reason"] == "receipt_missing_slot":
			reuse.append(int(x["slot"]))
	push_warning("[save] %s could not be read and the world saves do not fit one profile (%s): new planets those saves could be stay closed" % [PROFILE_FILE, r["reason"]])
	return {"index_hold": {"reason": str(r["reason"]), "slots": hold, "reuse": reuse}}


## [O123] True while a world save left unlinked by a lost profile could be planet `planet_id`
## ("" asks for a beyond-the-system world) and is still on disk.
static func index_held(planet_id: String) -> bool:
	var h: Variant = _p().get("index_hold")
	if not h is Dictionary or not h.get("slots") is Dictionary:
		return false
	for s: String in h["slots"]:
		var held := str(h["slots"][s])
		if held != "" and held != planet_id:
			continue
		var path := SaveManager.slot_path(int(s))
		for ext: String in ["", ".tmp", SaveManager.BACKUP_EXT, SaveManager.BROKEN_EXT]:
			if FileAccess.file_exists(path + ext):
				return true
	return false


## [O012] What each top-level key of a profile must be when it is there.
const PROFILE_SHAPE: Dictionary = {"worlds": TYPE_ARRAY, "current": TYPE_FLOAT, "heirlooms": TYPE_DICTIONARY,
	"homeward": TYPE_DICTIONARY, "locker": TYPE_DICTIONARY, "travel_upgrades": TYPE_DICTIONARY,
	"starseeds": TYPE_FLOAT, "starseeds_total": TYPE_FLOAT}


## [ss-damage] And every value from_dict and Homeward.sanitize turn into a number or a flag can be
## one. They stopped at the first that could not, the profile came up as a new one with a single
## planet, and its next write made that the truth.
static func profile_well_formed(d: Dictionary) -> bool:
	if not _profile_shallow(d) or not _plain(d, ["saved_unix", "wren_relay", "unlocked"]):
		return false
	for w: Variant in d.get("worlds", []):
		if not w is Dictionary or not _plain(w, ["index", "seed", "slot", "claimed"]) or int(w.get("slot", 0)) < 0:
			return false
	var h: Dictionary = d.get("homeward", {})
	for part: Dictionary in [d.get("heirlooms", {}), h.get("pct", {}) if h.get("pct", {}) is Dictionary else {"": null}]:
		if not _plain(part, part.keys()):
			return false
	for k: String in ["seen", "beats", "relics", "techs"]:
		if h.has(k) and not h[k] is Array:
			return false
	return _plain(h, ["whole_cells", "drive", "rocket_tier", "picks", "flights", "answered", "launched", "done"])


## Each of `keys` that `d` has is a number or true/false.
static func _plain(d: Dictionary, keys: Array) -> bool:
	return keys.all(func(k: Variant) -> bool: return not d.has(k) or d[k] is bool or SaveManager._number(d[k]))


static func _profile_shallow(d: Dictionary) -> bool:
	for k: String in PROFILE_SHAPE:
		if d.has(k):
			var t := typeof(d[k])
			if t != int(PROFILE_SHAPE[k]) and not (int(PROFILE_SHAPE[k]) == TYPE_FLOAT and t == TYPE_INT):
				return false
	return true


## [O012] The newest profile copy that reads and has a profile's shape: the file, the
## .tmp of a write cut between its renames, then the profile before it. Unlike a world
## slot, a lone profile.save.bak is never an erased game's leftover (delete_profile
## removes the folder, reset_all rotates its fresh profile into the backup), so it is
## used when the file itself is gone. Losing the profile used to forget every later
## planet: the next flight made a second Ochre with a second arrival kit.
static func read_profile_copy(path: String) -> Dictionary:
	# [O218] A write whose last rename was refused (profile.save held open by a sync client or
	# antivirus) leaves the newer profile, already read back whole, as .tmp beside the older file.
	var newer := SaveManager.read_dict(path + ".tmp") if FileAccess.file_exists(path + ".tmp") else {}
	if not newer.is_empty() and profile_well_formed(newer) \
			and float(newer.get("saved_unix", 0.0)) > float(SaveManager.read_dict(path).get("saved_unix", 0.0)):
		History.note(path, ".tmp", false, newer)
		return newer
	var best := History.choose(path, profile_well_formed)
	var damaged: bool = not (best["damaged"] as Array).is_empty()
	if str(best["from"]) != "none":
		if str(best["from"]) != "":
			push_warning("[save] %s could not be used: the profile from %s was loaded" % [path.get_file(), str(best["file"]).get_file()])
		History.note(path, best["from"], damaged, best["data"])
		return best["data"]
	# [ss-damage] A profile whose checksum alone is wrong.
	for ext: String in ["", ".tmp", SaveManager.BACKUP_EXT]:
		var d := SaveManager.read_dict(path + ext, true) if FileAccess.file_exists(path + ext) else {}
		if not d.is_empty() and _profile_shallow(d):
			History.note(path, "loose", true, d)
			return d
	History.note(path, "none", damaged, {})
	return {}


## The disk refused the last profile write: SaveManager tries again with its next save, and says so.
static var unsaved: bool = false


## [ss-damage] The profile files that could not be read when this profile was loaded go aside before
## the first write: it used to turn the damaged file into the backup and delete the good one.
static func _set_aside_damaged(path: String) -> void:
	if not History.source(path)["damaged"]:
		return
	for ext: String in ["", SaveManager.BACKUP_EXT]:
		if FileAccess.file_exists(path + ext):
			var d := SaveManager.read_dict(path + ext)
			if d.is_empty() or not profile_well_formed(d):
				SaveManager.set_aside(path + ext, path)
	History.note(path, "", false, {})


static func save_profile() -> bool:
	if not persist:
		unsaved = false
		return false
	DirAccess.make_dir_recursive_absolute(profile_path().get_base_dir())
	# [worlds2] Steam Cloud: newest profile wins. [O110] Never behind the stamp it was loaded with.
	var was: float = float(_p().get("saved_unix", 0.0))
	if is_finite(was):  # [X016] a profile made after a deletion of this file is stamped after its record
		was = maxf(was, SaveManager.erased_at(profile_path().get_base_dir(), PROFILE_FILE) - 1.0)
	_p()["saved_unix"] = Time.get_unix_time_from_system() if not is_finite(was) else maxf(Time.get_unix_time_from_system(), was + 1.0)
	_set_aside_damaged(profile_path())
	History.before_write(profile_path(), History.take(profile_path()))
	# When another game wrote the profile this one's goes next to it, and the player is asked.
	var ok: bool = SaveManager.write_profile(profile_path(), to_dict())
	unsaved = not ok and not SaveManager.apart
	if ok:
		History.after_write(profile_path(), float(_p()["saved_unix"]), "planets%d" % worlds().size())
		SteamService.on_saved(profile_path())  # [worlds2] the profile syncs with the world slots
	return ok


static func to_dict() -> Dictionary:
	return _p().duplicate(true)


## Loads a profile dict, filling in anything missing (older or empty files).
static func from_dict(d: Dictionary) -> Dictionary:
	var p: Dictionary = default_profile()
	if d.is_empty():
		p[Settlement.KEY] = Settlement.new_book()  # [x007] a brand-new profile: its campaign id
		return p
	for k: String in ["starseeds", "starseeds_total"]:
		p[k] = float(d.get(k, 0.0))
	p["unlocked"] = bool(d.get("unlocked", false))
	p["saved_unix"] = float(d.get("saved_unix", 0.0))  # [worlds2]
	if d.get("name") is String:  # [worlds2] the save profile's name (systems/profile_slots.gd)
		p["name"] = d["name"]
	if d.get("locker") is Dictionary:
		p["locker"] = d["locker"].duplicate(true)
	for k: String in [Pace.HAND_PRESS, Pace.MANUAL_COLLECT]:
		if d.get(k) is bool:
			p[k] = d[k]
	if d.get("travel_upgrades") is Dictionary:
		p["travel_upgrades"] = d["travel_upgrades"].duplicate(true)
	if SaveManager._number(d.get(LumiLevel.BEST)):
		p[LumiLevel.BEST] = clampi(int(d[LumiLevel.BEST]), 1, 999)
	if d.get(Homeward.PAID_DRIVE) is Dictionary:
		p[Homeward.PAID_DRIVE] = d[Homeward.PAID_DRIVE].duplicate(true)
	var wallet := CampaignParts.receipt(d)
	if not wallet.is_empty():
		p[CampaignParts.KEY] = wallet
	if d.has(Settlement.KEY):  # [x007]
		p[Settlement.KEY] = Settlement.sanitize(d[Settlement.KEY])
	if d.get("index_hold") is Dictionary:  # [O123] see recover_index
		p["index_hold"] = d["index_hold"].duplicate(true)
	if d.has("wren_relay"):
		p["wren_relay"] = clampi(int(d["wren_relay"]), 0, SignalTower.max_tier())
	var hl: Dictionary = {}
	for k: Variant in (d.get("heirlooms", {}) as Dictionary):
		hl[str(k)] = int(d["heirlooms"][k])
	p["heirlooms"] = hl
	var ws: Array = []
	var records: Array = d["worlds"] if d.get("worlds") is Array else []  # [O012] never a script error
	var selected := clampi(int(d.get("current", 0)), 0, maxi(0, records.size() - 1))
	for i in records.size():
		var w: Variant = records[i]
		if not (w is Dictionary) or int(w.get("slot", 0)) == LEGACY_CHALLENGE_SLOT:
			continue
		# Keep the same selected world when an earlier entry was skipped.
		# A selection that was itself skipped defaults to the first world.
		if i == selected:
			p["current"] = ws.size()
		var wd: Dictionary = (w as Dictionary).duplicate(true)
		for k: String in ["index", "seed", "slot", "claimed"]:
			wd[k] = int(wd.get(k, 0))
		wd.erase("scope_boost")  # item 110: an old care package timed by the system clock
		ws.append(wd)
	if ws.is_empty():
		ws = p["worlds"]
	p["worlds"] = ws
	p["homeward"] = Homeward.sanitize(d.get("homeward", {}))  # [home] the system campaign (systems/homeward.gd)
	return p


static func _p() -> Dictionary:
	if profile.is_empty():
		profile = default_profile()
	return profile


static func worlds() -> Array:
	return _p()["worlds"]


static func current_index() -> int:
	return int(_p().get("current", 0))


static func current_world() -> Dictionary:
	return worlds()[clampi(current_index(), 0, worlds().size() - 1)]


## The world record with its generated mix (towns etc. are recomputed, not stored).
static func current_full() -> Dictionary:
	var w: Dictionary = current_world()
	return WorldGen.make(int(w.get("index", 0)), int(w.get("seed", WorldGen.VERDANCE_SEED)), str(w.get("type", "")) if w.has("planet") else "")  # [home] fixed planets keep their type


static func world_seed() -> int:
	return int(current_world().get("seed", WorldGen.VERDANCE_SEED))


static func world_name() -> String:
	return str(current_world().get("name", "Verdance"))


static func planet_mix() -> Dictionary:
	return current_full().get("mix", {})


static func modifiers() -> Array:
	return current_world().get("modifiers", [])


static func has_modifier(id: String) -> bool:
	return id in modifiers()


## Points SaveManager at the current world's slot and names the planet (HUD, hologram).
static func apply_current() -> void:
	SaveManager.slot = int(current_world().get("slot", 0))
	SaveManager.saw_none(SaveManager.slot_path())
	Economy.planet["name"] = world_name()



## A new world's ground look on the district's FieldView (data/cradle.json world_types
## ground_layers / fx, the same knobs the frontiers use). Call before FieldView.setup.
static func dress_view(view: FieldView) -> void:
	var t: Dictionary = WorldGen.world_type(str(current_world().get("type", "")))
	view.layer_swap = t.get("ground_layers", {})
	var fx: Array = t.get("fx", [0, 0, 0, 0])
	view.ground_fx = Vector4(float(fx[0]), float(fx[1]), float(fx[2]), float(fx[3]))


## Cradle Mode is open once any world's finale has played.
static func unlocked() -> bool:
	return bool(_p().get("unlocked", false)) or bool(GameState.flags.get("bloom_finale_seen", false))


## Whether the Ark Bridge offers a new world (data/homeward.json later.new_worlds; dev: --new-worlds).
## Worlds seeded before stay on its list.
static func seeding_open() -> bool:
	return bool(Homeward.later_cfg().get("new_worlds", true)) or DevHooks.has("new-worlds")


static func starseeds() -> float:
	return float(_p().get("starseeds", 0.0))


# --- Prestige (pure) -------------------------------------------------------------------

## Starseeds a world has earned in all, from its summary (see data/cradle.json).
static func prestige_earned(s: Dictionary) -> int:
	var c: Dictionary = WorldGen.cfg().get("prestige", {})
	var v: float = float(c.get("per_ark_wave", 4)) * float(s.get("ark_waves", 0)) \
		+ float(c.get("per_bloom_milestone", 6)) * float(s.get("bloom_milestones", 0)) \
		+ float(c.get("per_sqrt_thriving", 1.5)) * sqrt(maxf(float(s.get("thriving", 0)), 0.0)) \
		+ float(c.get("cradle_bonus", 20)) * (1.0 if bool(s.get("cradle", false)) else 0.0) \
		+ float(c.get("per_base_l5", 3)) * float(s.get("bases_l5", 0))
	return int(floor(v + 0.000001))


## What banking now would add: earned minus what this world already paid out.
static func claimable(s: Dictionary, claimed: int) -> int:
	return maxi(0, prestige_earned(s) - claimed)


## This world's summary from GameState (all its districts).
static func world_summary() -> Dictionary:
	var thriving: int = 0
	var l5: int = 0
	for k: Variant in GameState.districts:
		var d: Variant = GameState.world if int(k) == GameState.current_hub else GameState.districts[k]
		if d is Dictionary:
			thriving += Bloom.district_summary(d).x
			if int((d as Dictionary).get("hub_level", 1)) >= 5:
				l5 += 1
	return {"ark_waves": int(GameState.stats.get("ark_waves", 0)), "bloom_milestones": Bloom.done_list().size(),
		"hubs_woken": int(GameState.stats.get("hubs_woken", 0)),
		"thriving": thriving, "cradle": bool(GameState.flags.get("cradle_returned", false)), "bases_l5": l5,
		"time_played": float(GameState.stats.get("time_played", 0.0)), "hexes_cleaned": int(GameState.stats.get("hexes_cleaned", 0)),
		"blooms": int(GameState.stats.get("plants_bloomed", 0)), "eggs": (GameState.flags.get("eggs_found", []) as Array).size(),
		"districts": GameState.districts.size(), "decor": int(GameState.stats.get("decor_placed", 0))}


## Banks the current world's new Starseeds into the profile and archives its stats. Returns the gain.
static func bank() -> int:
	if SaveManager.slot == LEGACY_CHALLENGE_SLOT:
		return 0
	SaveManager.finish_write()  # keep the departure snapshot with its own world
	RemoteProgress.credit_elapsed()  # ascent continues after the pad save
	Designs.remember_progress()
	LumiStyle.remember_earned()
	if LockerCabinet.owned() and GameState.flags.has("glim"):
		Glim.remember_designs()
	LockerItems.archive(_p(), GameState.flags)
	_archive_gear(GameState.flags, GameState.upgrades)
	var w: Dictionary = current_world()
	var s: Dictionary = world_summary()
	var gain: int = claimable(s, int(w.get("claimed", 0)))
	w["claimed"] = int(w.get("claimed", 0)) + gain
	w["stats"] = s
	w["last_unix"] = Time.get_unix_time_from_system()
	if bool(GameState.flags.get("bloom_finale_seen", false)):
		w["finale"] = true
		_p()["unlocked"] = true
	# [home] During the system campaign Heirlooms come from planet picks; the score track runs only
	# after Homecoming or beyond the system (post-game), so the two never double up.
	if Homeward.current_planet() < 0 or Homeward.done():
		_p()["starseeds_total"] = float(_p().get("starseeds_total", 0.0)) + gain
	# [money] No Starseed currency: the banked score unlocks Heirloom levels (systems/heirloom_track.gd).
	for id: String in HeirloomTrack.apply(_p(), heirloom_defs()):
		EventBus.toast.emit(TranslationServer.translate("Heirloom unlocked: %s, level %d. It travels with Lumi to every world.") % [TranslationServer.translate(str(heirloom_def(id).get("name", id))), heirloom_level(id)], "story")
	mirror_stats()
	save_profile()
	return gain


## Profile numbers copied into this world's stats so goals and achievements can count them.
static func mirror_stats() -> void:
	# A visit to an existing planet earns the campaign landing badge.
	# Only worlds generated from the Cradle vault count as seed missions.
	var records := worlds()
	var seeded := 0
	for i: int in range(1, records.size()):
		if not records[i].has("planet"):
			seeded += 1
	GameState.stats["worlds_seeded"] = float(seeded)
	GameState.stats["heirloom_levels"] = float(heirloom_total())
	GameState.stats["starseeds_earned"] = float(_p().get("starseeds_total", 0.0))
	if current_index() > 0:
		GameState.stats["world_index"] = float(current_index())


# --- Heirlooms ------------------------------------------------------------------------

static func heirloom_defs() -> Array:
	return WorldGen.cfg().get("heirlooms", [])


static func heirloom_def(id: String) -> Dictionary:
	for h: Dictionary in heirloom_defs():
		if str(h["id"]) == id:
			return h
	return {}


static func heirloom_level(id: String) -> int:
	return int((_p().get("heirlooms", {}) as Dictionary).get(id, 0))


static func heirloom_total() -> int:
	var n: int = 0
	for k: Variant in (_p().get("heirlooms", {}) as Dictionary):
		n += int(_p()["heirlooms"][k])
	return n


## Cost of buying level `level` + 1 (pure).
static func heirloom_cost(def: Dictionary, level: int) -> int:
	return int(round(float(def.get("cost", 10)) * pow(float(def.get("cost_growth", 1.5)), level)))


static func buy_block_reason(id: String) -> String:
	var d: Dictionary = heirloom_def(id)
	if d.is_empty():
		return "unknown"
	var lv: int = heirloom_level(id)
	if lv >= int(d.get("max", 5)):
		return TranslationServer.translate("Fully grown")
	if Homeward.picks() > 0:  # [home] a restored planet's Heirloom pick (the campaign's way to grow them)
		return ""
	# [money] Beyond the system (post-game), Heirlooms also unlock along the restoration-score track.
	var nxt: Dictionary = HeirloomTrack.next_step(float(_p().get("starseeds_total", 0.0)), heirloom_defs())
	if nxt.is_empty():
		return TranslationServer.translate("Fully grown")
	return TranslationServer.translate("Restore a planet to choose one. Next to unlock by itself: %s, at %d restoration") % [TranslationServer.translate(str(heirloom_def(str(nxt["id"])).get("name", ""))), int(nxt["at"])]


static func buy(id: String) -> bool:
	# [home] Taking an Heirloom level spends a planet pick (no currency; HeirloomTrack adds the rest).
	if buy_block_reason(id) != "" or not Homeward.use_pick():
		return false
	var d: Dictionary = heirloom_def(id)
	var lv: int = heirloom_level(id)
	(_p()["heirlooms"] as Dictionary)[id] = lv + 1
	GameState.inc_stat("heirlooms_bought")
	mirror_stats()
	save_profile()
	EventBus.toast.emit(TranslationServer.translate("Heirloom: %s, level %d. It travels with Lumi to every world.") % [TranslationServer.translate(str(d.get("name", id))), lv + 1], "story")
	return true


## Stat multiplier from Heirlooms (pure given levels).
static func heirloom_mult(stat_id: String, levels: Dictionary) -> float:
	var m: float = 1.0
	for h: Dictionary in heirloom_defs():
		if str(h.get("stat", "")) == stat_id:
			m *= 1.0 + float(h.get("per_level", 0.0)) * int(levels.get(str(h["id"]), 0))
	return m


## Stat multiplier from a world's modifiers (pure).
static func mod_mult(stat_id: String, mods: Array) -> float:
	var m: float = 1.0
	for id: Variant in mods:
		m *= float((WorldGen.modifier(str(id)).get("stats", {}) as Dictionary).get(stat_id, 1.0))
	return m


## Economy.stat hook: Heirlooms x this world's modifiers x this district's decor charm.
static func stat_mod(stat_id: String, value: float) -> float:
	if profile.is_empty():
		return value * Decor.stat_mult(stat_id) * Nursery.stat_mult(stat_id)  # [extras] nursery caretakers
	if stat_id == "cube_value_mult":
		value *= Hub.own_bale()
	return value * heirloom_mult(stat_id, _p().get("heirlooms", {})) * mod_mult(stat_id, modifiers()) * Decor.stat_mult(stat_id) * Nursery.stat_mult(stat_id)  # [extras]


## World event weight multiplier (systems/events.gd).
static func event_weight(id: String) -> float:
	var m: float = 1.0
	for mid: Variant in modifiers():
		m *= float((WorldGen.modifier(str(mid)).get("event_weight", {}) as Dictionary).get(id, 1.0))
	return m


## How fast the clock runs at this time of day (planet/sky_director.gd): Long Nights halves nights.
static func day_speed(time_of_day: float) -> float:
	var night: bool = time_of_day < 0.22 or time_of_day > 0.78
	if not night:
		return 1.0
	var m: float = 1.0
	for mid: Variant in modifiers():
		m *= float(WorldGen.modifier(str(mid)).get("night_speed", 1.0))
	return m


## The starting kit for a new world, from Heirloom levels (pure): {cubes, data, seeds, seeds_unlocked, robots, research_tier}.
static func start_kit(levels: Dictionary) -> Dictionary:
	var kit: Dictionary = {"cubes": 0.0, "data": 0.0, "seeds": 0.0, "seeds_unlocked": false, "robots": [], "research_tier": 0}
	for h: Dictionary in heirloom_defs():
		var lv: int = int(levels.get(str(h["id"]), 0))
		if lv <= 0 or not h.has("start"):
			continue
		var st: Dictionary = h["start"]
		for k: String in ["cubes", "data", "seeds"]:
			kit[k] = float(kit[k]) + float(st.get(k, 0.0)) * lv
		if st.has("seeds_unlocked"):
			kit["seeds_unlocked"] = true
		if st.has("robots"):
			kit["robots"] = (st["robots"] as Array).slice(0, lv)
		if st.has("research_tier"):
			kit["research_tier"] = maxi(int(kit["research_tier"]), lv)
	return kit


# --- Worlds ---------------------------------------------------------------------------

static func _next_slot() -> int:
	var used: Array = []
	for w: Dictionary in worlds():
		used.append(int(w.get("slot", 0)))
	var h: Variant = _p().get("index_hold")  # [O123] see recover_index
	if h is Dictionary and h.get("reuse") is Array:
		for r: Variant in h["reuse"]:
			if SaveManager._number(r) and int(r) not in used and int(r) not in [7, 8, LEGACY_CHALLENGE_SLOT] \
					and not SaveManager.has_save(int(r)) and not FileAccess.file_exists(SaveManager.slot_path(int(r)) + SaveManager.BACKUP_EXT):
				return int(r)
	var s: int = 0
	# A reset interrupted before cleanup may have left an unlisted world
	# on disk. Never attach that slot to a new planet.
	while s in used or s == 7 or s == 8 or s == LEGACY_CHALLENGE_SLOT or (persist and SaveManager.has_save(s)):
		s += 1
	return s


static func _add_world(slot: int = -1) -> Dictionary:
	var idx: int = worlds().size()
	var w: Dictionary = WorldGen.make(idx, WorldGen.seed_for(idx, int(_p().get("starseeds_total", 0.0))))
	w.erase("mix")
	w["slot"] = slot if slot >= 0 and slot != LEGACY_CHALLENGE_SLOT else _next_slot()
	w["claimed"] = 0
	w["stats"] = {}
	w["started_unix"] = Time.get_unix_time_from_system()
	worlds().append(w)
	return w


## Fresh GameState for a new world: the Heirloom starting kit, carried-over meta flags and a
## pod landing instead of the intro film (Lumi already knows how all this works).
static func prepare_new_world_state(carry: Dictionary) -> void:
	GameState.new_game()
	for k: String in carry:
		GameState.flags[k] = carry[k]
	GameState.flags["intro_done"] = true
	GameState.flags["world_index"] = current_index()
	GameState.flags["late_new_world"] = true  # the arrival card + kit robots (systems/late_hooks.gd)
	var kit: Dictionary = start_kit(_p().get("heirlooms", {}))
	if float(kit["cubes"]) > 0.0:
		GameState.add_currency("cubes", BigNum.from_float(float(kit["cubes"])))
	if float(kit["data"]) > 0.0:
		GameState.add_currency("cubes", BigNum.from_float(float(kit["data"]) * Research.note_cubes()))  # [money] old Data kit, paid in cubes
	if bool(kit["seeds_unlocked"]):
		GameState.flags["seeds_unlocked"] = true
	if float(kit["seeds"]) > 0.0:
		GameState.add_currency("seeds", BigNum.from_float(float(kit["seeds"])))
	if not (kit["robots"] as Array).is_empty():
		GameState.flags["late_start_robots"] = (kit["robots"] as Array).duplicate()
	var tier: int = int(kit["research_tier"])
	if tier > 0:
		for rid: String in Research.ids():
			if int(Research.def(rid).get("tier", 0)) < tier:
				Research.grant(rid)
	restore_locker()
	if Homeward.current_planet() > 0:
		GameState.flags[CampaignParts.OWN] = true
	Homeward.apply_arrival(Homeward.current_planet())  # [orbC] what is known from the planets before this one
	CampaignParts.restore()
	if Homeward.current_planet() > 0:
		# [planets] Lumi lands on a later planet knowing the job: Verdance's crash briefing (WREN's
		# crackly first lines) and its first-minutes checklist do not play again; the card shows at
		# once with the planet's own steps. Nothing stands at the landing yard: Lumi builds the bin
		# and the workbench there, both free (systems/camp/camp.gd).
		GameState.flags["onboard_brief"] = true
		GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
		# No mast stands here yet, and WREN is silent until Lumi builds one. Without the flag
		# SignalTower.migrate took the finished checklist for an old save and gave the tower away.
		GameState.flags["signal_tower"] = 0
		GameState.flags["wren_briefed"] = true  # WREN's "who I am, make Verdance green" lines
		YardBuilds.state()["bin"] = false
		YardBuilds.state()["bench"] = false
	mirror_stats()


## Bring only Lumi's portable gear. Loading an older slot cannot lower a
## purchased level or count it as another purchase toward this world's goals.
static func _keep_travel_upgrades(source: Dictionary, target: Dictionary) -> bool:
	var changed := false
	for id: String in source:
		if not Economy.upgrade_defs.get(id, {}).get("travels", false):
			continue
		var level: int = mini(int(source[id]), Economy.upgrade_max(id))
		if level > int(target.get(id, 0)):
			target[id] = level
			changed = true
	return changed


## The title picker can leave a planet without flying. Read the outgoing
## world's own equipment there, even if another profile was last on screen.
static func _archive_gear(flags: Dictionary, upgrades: Dictionary) -> void:
	archive_rocket(current_world(), flags)
	# Only the best relay travels. Each yard still owns its own mast.
	var relay := clampi(int(flags.get("signal_tower", 0)), 0, SignalTower.max_tier())
	if Homeward.current_planet() >= 0 and relay > int(_p().get("wren_relay", 0)):
		_p()["wren_relay"] = relay
	archive_tools(current_world(), upgrades)


static func archive_tools(w: Dictionary, upgrades: Dictionary) -> void:
	w["tools_checked"] = true
	var tools: Dictionary = _p().get("travel_upgrades", {})
	_keep_travel_upgrades(upgrades, tools)
	if not tools.is_empty():
		_p()["travel_upgrades"] = tools


## Mk I–IV is a single hull shared by the campaign. The planetary drive
## and a world's purchase stats stay separate. Only a fitted tier counts.
static func archive_rocket(w: Dictionary, flags: Dictionary) -> void:
	if not CampaignParts.campaign(w):
		return
	w["rocket_checked"] = true
	var tier: Variant = flags.get("rocket_tier", 1)
	if not SaveManager._number(tier) or tier < 1 or tier > RocketTiers.max_tier() or tier != int(tier):
		return
	if int(tier) > int(_p().get("homeward", {}).get("rocket_tier", 1)):
		Homeward.state()["rocket_tier"] = int(tier)


static func restore_rocket() -> void:
	if profile.is_empty():
		return
	var w := current_world()
	if SaveManager.slot != int(w.get("slot", -1)) or not CampaignParts.campaign(w):
		return
	archive_rocket(w, GameState.flags)
	var best := int(profile.get("homeward", {}).get("rocket_tier", 1))
	if best > int(GameState.flags.get("rocket_tier", 1)) and best <= RocketTiers.max_tier():
		GameState.flags["rocket_tier"] = best
		GameState.flags.erase("rocket_ready_at")  # a new hull comes with full cells


## SaveManager emits game_loaded before building the player. New destinations
## have no disk load, so prepare_new_world_state calls this same hook.
static func restore_locker() -> void:
	if SaveManager.slot == LEGACY_CHALLENGE_SLOT:
		return
	restore_rocket()
	LockerItems.restore(profile, GameState.flags, GameState.stats)
	if _keep_travel_upgrades(profile.get("travel_upgrades", {}), GameState.upgrades):
		Pace.sync_flags()  # a parked save's flags predate the fitted Baler or lift


static func _carry_flags() -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in WorldGen.cfg().get("carry_flags", []):
		if GameState.flags.has(str(k)):
			out[str(k)] = (GameState.flags[str(k)] as Variant)
			if out[str(k)] is Array or out[str(k)] is Dictionary:
				out[str(k)] = out[str(k)].duplicate(true)
	return out


## Seeds a new world and starts it. Saves the world being left first. Returns the new record.
static func launch_new_world(tree: SceneTree = null, slot: int = -1) -> Dictionary:
	if index_held(""):  # [O123]
		return {}
	bank()
	if tree:
		SaveManager.save_game()
	var carry: Dictionary = _carry_flags()
	var w: Dictionary = _add_world(slot)
	_p()["current"] = worlds().size() - 1
	_p()["unlocked"] = true
	apply_current()
	prepare_new_world_state(carry)
	save_profile()
	print("[cradle] new world %d: %s seed=%d type=%s mods=%s slot=%d" % [int(w["index"]), w["name"], int(w["seed"]), w["type"], str(w["modifiers"]), int(w["slot"])])
	_change_scene(tree)
	return w


## Travels to an existing world (its save is loaded; a world with no save starts fresh).
static func switch_world(i: int, tree: SceneTree = null) -> bool:
	if i < 0 or i >= worlds().size() or int(worlds()[i].get("slot", 0)) == LEGACY_CHALLENGE_SLOT:
		return false
	bank()
	if tree:
		SaveManager.save_game()
	CampaignParts.leave_in_memory()
	var carry: Dictionary = _carry_flags()
	var origin := current_index()
	set_aside_cut_landing(i)  # [O011]
	_p()["current"] = i
	apply_current()
	if SaveManager.has_save():
		if not SaveManager.load_game():
			# The old scene is still live. Resume its slot before another
			# autosave can write that scene over the intended destination.
			_p()["current"] = origin
			apply_current()
			return false
		Banter.keep(carry)
		GameState.reload_in_memory = true  # the slice uses what we just loaded (even under --fresh)
	else:
		prepare_new_world_state(carry)
	save_profile()
	mirror_stats()
	_change_scene(tree)
	return true


## [O011] A later world whose first arrival checkpoint was cut off mid-write
## keeps only an unreadable .tmp: the world was never left (no last_unix), no
## Parts receipt names its slot, and it has no save or backup. has_save() still
## counted that .tmp, so the rocket and the world list refused the planet for
## good. Move it aside as .broken so the landing is prepared again, exactly
## like a landing that never wrote anything. Every other unreadable slot keeps
## refusing (tests/test_profiles.gd test_unreadable_destination_...).
## The same for a profile's only world: that is the very first save of a new game, and Continue
## refused the profile for good. The player is told. Not beside other worlds (their file was
## whole when Lumi left), and not in a profile whose index was lost (index_hold).
static func set_aside_cut_landing(i: int) -> bool:
	if not is_cut_landing(i):
		return false
	var path := SaveManager.slot_path(int(worlds()[i]["slot"]))
	if FileAccess.file_exists(path):  # cut under its own name (is_cut_landing)
		SaveManager.set_aside(path, path)
		if not FileAccess.file_exists(path + ".tmp"):
			return true
	var kept := SaveManager.set_aside(path + ".tmp", path)  # [O126] keeps an older .broken
	push_warning("[save] %s: a first landing cut off mid-write, kept as %s; the landing starts again" % [path.get_file(), kept.get_file()])
	if i == 0:
		SaveManager.damage_notice = SaveManager.tr("A save file was damaged and could not be opened. It is kept, and a new game has started.")
		SaveManager._notice_wait = SaveManager.NOTICE_DELAY
	return true


## Whether set_aside_cut_landing(i) would start that landing again. It moves nothing: the title asks, to
## say so before CONTINUE is pressed.
static func is_cut_landing(i: int) -> bool:
	return cut_landing_in(_p(), i, SaveManager.save_dir())


## The same for the profile `prof` with its saves in `dir`: the Profiles page asks for each card.
static func cut_landing_in(prof: Dictionary, i: int, dir: String) -> bool:
	var ws: Array = prof.get("worlds", [])
	if i < 0 or i >= ws.size() or (i == 0 and (ws.size() > 1 or prof.has("index_hold"))):
		return false
	var w: Dictionary = ws[i]
	var slot := int(w.get("slot", -1))
	if slot < 0 or slot == LEGACY_CHALLENGE_SLOT or w.has("last_unix"):
		return false
	var path := dir.path_join("slot_%d.save" % slot)
	# A power cut just after the landing leaves the file under its own name, but empty or without its end
	# (SaveManager.SPARE_S). The Parts receipt can name the slot by then: the same slot is used again, so
	# the arrival kit's Parts are not paid twice.
	var cut: bool = FileAccess.file_exists(path) and not SaveManager.whole_file(path)
	if cut and i == 0:
		return false  # it was written once: that may be a long game, and is no first save for sure
	if not cut and (FileAccess.file_exists(path) or slot in CampaignParts.receipt(prof).get("slots", [])):
		return false
	return not FileAccess.file_exists(path + SaveManager.BACKUP_EXT) and (cut or FileAccess.file_exists(path + ".tmp")) \
			and SaveManager.read_world(path).is_empty()


## Leaves the district: its nodes stop processing first (no stray physics frames on old state).
static func _change_scene(tree: SceneTree) -> void:
	if tree == null:
		return
	tree.paused = false
	if tree.current_scene:
		tree.current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	# Deferred: callers can be deep inside the old scene's physics step (the autoplay bot is),
	# and the old scene leaves the tree as soon as the change runs.
	(tree.root.get_node("/root/Loader") as LoadingScreen).goto.call_deferred("res://scenes/slice.tscn")  # [intro2] loading screen


## [worlds2] Title screen world picker: make world `i` the current one without changing scenes, so
## Continue loads it. A world with no save yet is prepared fresh (with the carried-over meta flags
## read from the save of the world that was current). Returns false for a bad index.
static func select_world(i: int) -> bool:
	if i < 0 or i >= worlds().size():
		return false
	SaveManager.finish_write()
	# Reject an unreadable selection before archiving gear or changing the
	# profile pointer. An unsaved first landing can still be prepared below.
	var slot := int(worlds()[i].get("slot", 0))
	if slot == LEGACY_CHALLENGE_SLOT:
		return false
	# [O011][O236] Also when the cut landing is the profile's current world: a fresh launch
	# points the slot at it, and the check below then refused it as unreadable.
	set_aside_cut_landing(i)
	if slot != SaveManager.slot and SaveManager.has_save(slot) and SaveManager.read_world(SaveManager.slot_path(slot)).is_empty():
		return false
	if SaveManager.slot != LEGACY_CHALLENGE_SLOT and not SaveManager.has_save():
		# A first landing cut before its checkpoint leaves the profile on a world with no
		# save. Start from the newest checkpoint, as Continue does, so its receipt, gear and
		# carried flags are read below (a lost profile write can leave them only there).
		read_continue_save()
	var carry: Dictionary = {}
	if SaveManager.slot != LEGACY_CHALLENGE_SLOT and SaveManager.has_save():
		# The slot can be newer than the profile if the app closed between
		# writes. Recover its receipt before the title changes the pointer.
		var source := SaveManager.read_world(SaveManager.slot_path())
		if slot == SaveManager.slot and source.is_empty():
			return false
		CampaignParts.recover(source)
		var fl: Dictionary = source.get("flags", {})
		if not source.is_empty():
			_archive_gear(fl, source.get("upgrades", {}))
			if not fl.is_empty():
				LockerItems.archive(_p(), fl)
		for k: Variant in WorldGen.cfg().get("carry_flags", []):
			if fl.has(str(k)):
				carry[str(k)] = fl[str(k)]
	_p()["current"] = i
	apply_current()
	save_profile()
	if not SaveManager.has_save() and i > 0:
		prepare_new_world_state(carry)
		# Picking the interrupted destination directly must also land the rocket.
		var planet := Homeward.current_planet()
		if planet > 0:
			Homeward.queue_rocket_arrival(planet)
		GameState.reload_in_memory = true  # the slice starts from this prepared state
	elif not SaveManager.has_save() and worlds().size() == 1:
		GameState.new_game()  # the first game starts again: nothing of a profile played before it
	return true


## [O122] Recovery candidates for the title's "Recover a planet" list (read-only scan).
const RecoveryCandidates := preload("res://systems/recovery_candidates.gd")


## [O122] Lists one orphaned world again, only after the player confirmed that exact slot on
## the title. Re-scans first and refuses unless the slot is still offered, or the player picked
## it out of a tie. An unlisted slot gets a bare planet record (no arrival kit, carry, Parts,
## tools or locker gear: its own save keeps its own Cubes). A listed slot with only its backup
## left gets the backup copied to the main file (the backup stays). The current world, its
## Parts receipt and Continue's choice do not change.
static func restore_orphan(slot: int, picked_from_tie: bool = false) -> bool:
	if not persist:
		return false
	SaveManager.finish_write()
	var c: Dictionary = {}
	for x: Dictionary in RecoveryCandidates.scan(SaveManager.save_dir(), _p())["candidates"]:
		if int(x["slot"]) == slot:
			c = x
	if c.is_empty() or not (c["status"] == "offer" or (picked_from_tie and c["status"] == "tie")):
		return false
	var path := SaveManager.slot_path(slot)
	if str(c.get("best_copy", "")).ends_with(SaveManager.BACKUP_EXT) and not SaveManager.has_save(slot):
		var b := SaveManager.read_dict(path + SaveManager.BACKUP_EXT)
		if b.is_empty() or not SaveManager.well_formed(b) or not SaveManager.write_dict(path, b):
			return false
	if c["kind"] == "lone_backup":
		return SaveManager.has_save(slot)
	var k := Homeward.planet_index(str(c["planet"]))
	if k < 0 or Homeward.world_of(k) >= 0 or SaveManager.read_world(path).is_empty():
		return false
	var w := Homeward.make_planet_world(k, slot)
	w["recovered_unix"] = Time.get_unix_time_from_system()
	return save_profile()


## [worlds2] After SaveManager.set_profile: read that save profile's Cradle profile and point the
## save slot at its current world.
static func reload_for_profile() -> void:
	SaveManager.drop_sides()  # memory follows the files again
	if persist:
		load_profile()
	else:
		profile = default_profile()
	apply_current()


## The title, before it continues or changes a profile: another window may have played on since this
## one read it, and its older copy must not come back. True when it was read again.
static func refresh_profile() -> bool:
	if not persist or not SaveManager.touched(profile_path()):
		return false
	reload_for_profile()
	return true


## The first reset checkpoint must never point at an old world, even if
## the process stops before cleanup. Keep the profile name.
static func _fresh_profile() -> Dictionary:
	var fresh := default_profile()
	var keep_name: Variant = _p().get("name")
	if keep_name != null:
		fresh["name"] = keep_name
	if persist and SaveManager.has_save(0):
		fresh["worlds"][0]["slot"] = _next_slot()
	return fresh


## Title screen New Game: every world is erased and the profile starts over.
static func reset_all(pilot_name: String = "") -> bool:
	SaveManager.finish_write()
	SaveManager.drop_sides()
	var fresh := _fresh_profile()
	fresh[Settlement.KEY] = Settlement.new_book()  # [x007] a new campaign id: no old world's receipt applies
	var clean := ProfileSlots.clean_name(pilot_name)
	if clean != "":
		fresh["name"] = clean
	if persist:
		var path := profile_path()
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		# [X016] after the profile it replaces (O110: that stamp can be ahead of this clock), or a
		# sync keeps the old profile as the newer one and the New Game is undone on the next start
		var was: float = float(_p().get("saved_unix", 0.0))
		fresh["saved_unix"] = maxf(Time.get_unix_time_from_system(), was + 1.0 if is_finite(was) else 0.0)
		if not SaveManager.write_dict(path, fresh):
			# Refused at the last rename the fresh profile stays whole as .tmp, and the next start
			# would take it for the newer one: the old game gone after a New Game that said no.
			if FileAccess.file_exists(path + ".tmp"):
				DirAccess.remove_absolute(path + ".tmp")
			return false
		for w: Dictionary in worlds():
			var slot := int(w.get("slot", 0))
			if slot != LEGACY_CHALLENGE_SLOT:
				SaveManager.delete_save(slot)
		History.forget(path)  # [ss-damage] nor from a dated copy of the old profile
		# Reuse the usual starting slot once it is empty. If the extra
		# write fails the verified empty slot remains safe to use.
		var start: Dictionary = fresh["worlds"][0]
		var reserved := int(start["slot"])
		if reserved != 0 and not SaveManager.has_save(0):
			start["slot"] = 0
			if not SaveManager.write_dict(path, fresh):
				start["slot"] = reserved
		# Rotate the verified empty state into the backup too. A damaged
		# first save must never revive a previous campaign's wallet.
		DirAccess.remove_absolute(path + SaveManager.BACKUP_EXT)  # or it is kept as the older good copy
		SaveManager.write_dict(path, fresh)
		SteamService.on_saved(path)
	profile = fresh
	apply_current()
	return true
