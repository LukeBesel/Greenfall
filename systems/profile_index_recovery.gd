extends RefCounted
## [O123] Rebuild a profile's worlds index from its world slot files alone, for the case where
## profile.save and every copy of it are lost. Read-only: nothing is written, moved or mended
## on disk, and CradleMode.profile is left as it was.
##
## The result is used only when it is the single possible index. It is REFUSED (ok = false,
## no guess) when:
##   - two slots could be the same planet, or claim the same place in the world order;
##   - a slot's planet cannot be determined (a later world with neither orbit.planet_id nor
##     flags.home_arrived_planet, a beyond-the-system Cradle world, an unknown planet id);
##   - the copies of one slot (file, .tmp, .bak) or the evidence inside one copy disagree;
##   - a slot has files but no copy production can read, or only a lone .bak;
##   - Verdance's home slot (world order 0) is missing or is not Verdance;
##   - the world order has a gap (a world in between is gone);
##   - the newest Parts receipt names a slot that is not recovered, or a recovered later
##     world is missing from it;
##   - the current world cannot be told (two newest checkpoints tie).
##
## Evidence a slot file holds about its world (all written by production):
##   flags.world_index   CradleMode.prepare_new_world_state: the profile index of a world that
##                       started after the first one (absent on the first world). Never erased.
##   stats.world_index   CradleMode.mirror_stats: the same index while that world is current.
##   orbit.planet_id     SliceOrbit persist (scenes/slice_orbit.gd): the globe's planet id.
##   flags.home_arrived_planet  Homeward.queue_rocket_arrival: planet k of a rocket arrival,
##                       erased by HomewardDirector once the arrival plays (headless runs keep it).
##   campaign_parts      CampaignParts.stamp: Parts receipt {rev, amount, carry, slots}.
## World records are rebuilt by the production constructors (WorldGen.make for the first world,
## Homeward.make_planet_world for planets), so seed, name, type and modifiers match exactly.
## Archival fields of the lost profile (claimed, stats, started/last_unix, archived rocket and
## tools) and the profile-only state (Homeward drive/beats/pct, Heirlooms, locker, Starseeds)
## are not in any slot file and are not recovered here.

## Slots production never hands to a world (CradleMode._next_slot skips them).
const NOT_WORLD_SLOTS: Array[int] = [7, 8, 9]


## Every slot number that has any file next to the profile in `dir`, with the files it has.
static func slot_files(dir: String) -> Dictionary:
	var out := {}
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var re := RegEx.create_from_string("^slot_(\\d+)\\.save(\\.tmp|\\.bak|\\.broken|\\.v\\d+)?$")
	for nm: String in DirAccess.get_files_at(dir):
		var m := re.search(nm)
		if m == null:
			continue
		var s := int(m.get_string(1))
		if not out.has(s):
			out[s] = []
		(out[s] as Array).append(m.get_string(2))
	return out


## What one copy says about its world: order index and planet k (-1 undetermined), or a conflict.
static func evidence(d: Dictionary) -> Dictionary:
	var flags: Dictionary = d.get("flags", {}) if d.get("flags") is Dictionary else {}
	var stats: Dictionary = d.get("stats", {}) if d.get("stats") is Dictionary else {}
	var orbit: Dictionary = d.get("orbit", {}) if d.get("orbit") is Dictionary else {}
	var idx := 0
	if flags.has("world_index"):
		if not SaveManager._number(flags["world_index"]) or int(flags["world_index"]) < 0:
			return {"conflict": "world_index is not an index"}
		idx = int(flags["world_index"])
	if stats.has("world_index") and SaveManager._number(stats["world_index"]) and int(stats["world_index"]) != idx:
		return {"conflict": "flags.world_index %d but stats.world_index %d" % [idx, int(stats["world_index"])]}
	var named: Array = []
	if orbit.has("planet_id"):
		var k := Homeward.planet_index(str(orbit["planet_id"]))
		if k < 0:
			return {"conflict": "unknown planet id %s" % str(orbit["planet_id"])}
		named.append(k)
	if flags.has("home_arrived_planet") and SaveManager._number(flags["home_arrived_planet"]):
		var k2 := int(flags["home_arrived_planet"])
		if k2 < 0 or k2 >= Homeward.planets().size():
			return {"conflict": "arrival names planet %d" % k2}
		if k2 not in named:
			named.append(k2)
	if named.size() > 1:
		return {"conflict": "planet id and arrival disagree %s" % str(named)}
	var planet := -1
	if idx == 0:
		# The first world of every profile is Verdance (CradleMode.default_profile).
		if not named.is_empty() and int(named[0]) != 0:
			return {"conflict": "first world names planet %d" % int(named[0])}
		planet = 0
	elif not named.is_empty():
		planet = int(named[0])
		if planet == 0:
			return {"conflict": "a later world names Verdance"}
	return {"index": idx, "planet": planet, "receipt": CradleMode.CampaignParts.receipt(d),
		"saved_unix": float(d.get("saved_unix", 0.0)) if SaveManager._number(d.get("saved_unix")) else 0.0}


static func _refuse(out: Dictionary, reason: String, detail: String) -> void:
	(out["refusals"] as Array).append({"reason": reason, "detail": detail})


## Rebuilds the index from the slot files in `dir`. Result keys:
##   ok (bool), reason (first refusal or ""), refusals [{reason, detail}], slots {slot: evidence},
##   worlds (production world records), current (int), campaign_parts (receipt or {}),
##   profile (a dict CradleMode.from_dict accepts; only when ok).
static func reconstruct(dir: String) -> Dictionary:
	var out := {"ok": false, "reason": "", "refusals": [], "slots": {}, "worlds": [], "current": 0, "campaign_parts": {}}
	var files := slot_files(dir)
	var found := {}  # slot -> evidence of its loadable copy
	for s: int in files:
		if s in NOT_WORLD_SLOTS:
			continue
		var path := dir.path_join("slot_%d.save" % s)
		var exts: Array = files[s]
		if not ("" in exts or ".tmp" in exts):
			_refuse(out, "orphan_copy", "slot %d has only %s (production ignores it as an erased game's leftover)" % [s, str(exts)])
			(out["slots"] as Dictionary)[s] = {"conflict": "orphan copy", "planet": -1}
			continue
		# Every readable copy must tell the same story.
		var seen: Array = []
		for ext: String in ["", ".tmp", SaveManager.BACKUP_EXT]:
			if ext not in exts:
				continue
			var d := SaveManager.read_dict(path + ext)
			if d.is_empty() or not SaveManager.well_formed(d):
				continue
			var e := evidence(d)
			e["copy"] = ext
			seen.append(e)
		var main := SaveManager.read_world(path)  # what load_game and Continue would use
		if main.is_empty() or seen.is_empty():
			_refuse(out, "unreadable_slot", "slot %d has files %s but no loadable copy" % [s, str(exts)])
			(out["slots"] as Dictionary)[s] = {"conflict": "unreadable", "planet": -1}
			continue
		var ev := evidence(main)
		(out["slots"] as Dictionary)[s] = ev
		if ev.has("conflict"):
			_refuse(out, "copies_disagree", "slot %d: %s" % [s, ev["conflict"]])
			continue
		var bad := false
		for e: Dictionary in seen:
			if e.has("conflict") or int(e["index"]) != int(ev["index"]) or int(e["planet"]) != int(ev["planet"]):
				_refuse(out, "copies_disagree", "slot %d%s says %s, its loadable copy %s" % [s, e["copy"], str(e.get("conflict", [e.get("index"), e.get("planet")])), str([ev["index"], ev["planet"]])])
				bad = true
				break
		if bad:
			continue
		if int(ev["planet"]) < 0:
			_refuse(out, "planet_unknown", "slot %d (world %d) names no planet" % [s, int(ev["index"])])
			continue
		found[s] = ev
	# One slot per planet and per place in the order.
	var by_index := {}
	var by_planet := {}
	for s: int in found:
		var i := int(found[s]["index"])
		var k := int(found[s]["planet"])
		if by_planet.has(k):
			_refuse(out, "same_planet", "slots %d and %d are both %s" % [int(by_planet[k]), s, Homeward.planet_def(k).get("id", "?")])
		by_planet[k] = s
		if by_index.has(i):
			_refuse(out, "same_order", "slots %d and %d both claim world %d" % [int(by_index[i]), s, i])
		by_index[i] = s
	if not by_index.has(0):
		_refuse(out, "home_missing", "no loadable Verdance home slot (world 0)")
	var order: Array = by_index.keys()
	order.sort()
	for n: int in order.size():
		if int(order[n]) != n:
			_refuse(out, "order_gap", "world %d is missing (found %s)" % [n, str(order)])
			break
	# The newest Parts receipt (CampaignParts.recover's rule: a copy's own slot must be on it).
	var best := {}
	var top := -1
	var top_slots: Array = []
	for s: int in found:
		var r: Dictionary = found[s]["receipt"]
		if not r.is_empty() and s in (r["slots"] as Array) and int(r["rev"]) > int(best.get("rev", 0)):
			best = r
	for s: int in found:
		var r: Dictionary = found[s]["receipt"]
		var rev := int(r.get("rev", 0))
		if rev > top:
			top = rev
			top_slots = [s]
		elif rev == top:
			top_slots.append(s)
	if found.size() > 1 or not best.is_empty():
		if best.is_empty():
			_refuse(out, "no_receipt", "several worlds but no Parts receipt to link them")
		else:
			for s: int in best["slots"]:
				if not found.has(s):
					_refuse(out, "receipt_missing_slot", "the newest receipt (rev %d) names slot %d, which is not recovered" % [int(best["rev"]), s])
					(out["refusals"] as Array)[-1]["slot"] = s
			for s: int in found:
				if s not in (best["slots"] as Array):
					_refuse(out, "slot_outside_receipt", "slot %d is not on the newest receipt %s" % [s, str(best["slots"])])
	# The current world: the newest stamped checkpoint; unstamped worlds by save time.
	var cur_slot := -1
	if top > 0:
		if top_slots.size() > 1:
			_refuse(out, "current_ambiguous", "slots %s share receipt rev %d" % [str(top_slots), top])
		else:
			cur_slot = int(top_slots[0])
	elif not found.is_empty():
		var newest := -1.0
		var tie := false
		for s: int in found:
			var t := float(found[s]["saved_unix"])
			if t > newest:
				newest = t
				cur_slot = s
				tie = false
			elif t == newest:
				tie = true
		if tie and found.size() > 1:
			_refuse(out, "current_ambiguous", "no receipts and equal save times")
	if not (out["refusals"] as Array).is_empty():
		out["reason"] = str(out["refusals"][0]["reason"])
		return out
	out["worlds"] = _records(found, order)
	out["current"] = int(found[cur_slot]["index"]) if cur_slot >= 0 else 0
	out["campaign_parts"] = best
	var p := {"version": CradleMode.PROFILE_VERSION, "current": out["current"], "worlds": (out["worlds"] as Array).duplicate(true)}
	if not best.is_empty():
		p[CradleMode.CampaignParts.KEY] = best.duplicate(true)
	out["profile"] = p
	out["ok"] = true
	return out


## World records in order, built by the production constructors on a scratch profile.
static func _records(found: Dictionary, order: Array) -> Array:
	var keep_profile := CradleMode.profile
	var keep_persist := CradleMode.persist
	CradleMode.persist = false  # _next_slot must not look at the disk; the slot is set below
	CradleMode.profile = CradleMode.default_profile()
	var slot_of := {}
	for s: int in found:
		slot_of[int(found[s]["index"])] = s
	(CradleMode.worlds()[0] as Dictionary)["slot"] = int(slot_of[0])
	for n: int in range(1, order.size()):
		var s := int(slot_of[n])
		var w := Homeward.make_planet_world(int(found[s]["planet"]))
		w["slot"] = s
		w.erase("started_unix")  # not known: the original start time is not in the slot
	var ws: Array = CradleMode.worlds().duplicate(true)
	CradleMode.profile = keep_profile
	CradleMode.persist = keep_persist
	return ws


## The fields of a world record that identify it (what the recovery must get exactly right).
const IDENTITY: Array[String] = ["index", "seed", "slot", "name", "type", "modifiers", "planet"]


static func identity(worlds: Array) -> Array:
	var out: Array = []
	for w: Variant in worlds:
		var row := {}
		for k: String in IDENTITY:
			var v: Variant = (w as Dictionary).get(k)
			row[k] = int(v) if v is float else v
		out.append(row)
	return out


## Unlisted slot files that could hold planet k (k = -1: any planet). Used by the proposed
## flight guard: a new world for k must not be made while one of these is on disk.
static func could_hold(r: Dictionary, listed_slots: Array) -> Dictionary:
	var out := {}
	for s: Variant in r.get("slots", {}):
		if int(s) in listed_slots:
			continue
		var e: Dictionary = r["slots"][s]
		out[int(s)] = int(e.get("planet", -1)) if not e.has("conflict") else -1
	return out
