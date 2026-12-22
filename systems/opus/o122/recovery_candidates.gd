extends RefCounted
## [O122] Read-only recovery candidates for one profile folder (prototype, docs/opus/O122.md).
##
## An orphan is a world slot whose files are on disk but that the game will not use:
##  - "unlisted": slot_N.save / .tmp / .bak present, slot N not on the profile's world list
##    (the profile file was lost or replaced, O012 root causes 1 and 3);
##  - "lone_backup": slot N is listed but only slot_N.save.bak is left, which has_save and
##    read_world treat as an erased game's leftover (O012 root cause 2).
##
## scan() reads every copy with SaveManager's own readers and ranks the orphans by campaign
## evidence. Each point of score comes with a sentence saying why. Soft facts (save time, play
## time, money) only order the display: they never decide between two slots that claim the
## same planet. Equal evidence is reported as a tie, never resolved.
##
## Strictly read-only. It only opens files for reading (FileAccess.open_compressed READ,
## DirAccess.get_files_at). It never writes, renames or deletes a file. It never touches
## CradleMode.profile, GameState, Economy or the locker, and it never imports gear, Heirlooms,
## Parts or currency. Restoring a candidate is a separate step that needs the player's
## explicit choice (Codex decision on O012 part 2: no automatic import).

const SLOT_RE := "^slot_(\\d+)\\.save(\\.tmp|\\.bak|\\.broken)?$"
const COPY_EXTS: Array[String] = ["", ".tmp", ".bak"]  # SaveManager._read_copy order

## Evidence weights. Only the "link" kinds show a slot belonged to this campaign.
const W_PROFILE_COPY := 4  # an older profile copy listed this slot (with its planet)
const W_PROFILE_RECEIPT := 3  # the profile's Parts receipt names this slot
const W_NEWEST_RECEIPT := 2  # the newest Parts receipt in the folder names this slot
const W_MISSING_PLANET := 2  # its planet is known to this profile but has no listed world
const W_SELF_CLAIM := 1  # the save names its own planet (orbit.planet_id / arrival flag)


## Every orphan of the profile folder `dir`, ranked. `live_profile`: pass CradleMode.profile
## when `dir` is the active folder so the list matches the game exactly; {} reads it from disk
## the way CradleMode.load_profile does on this base (SaveManager.read_save, then from_dict).
static func scan(dir: String, live_profile: Dictionary = {}) -> Dictionary:
	var out := {"dir": dir, "profile": {}, "listed": [], "candidates": [], "planets": [], "notes": []}
	var files: Array = Array(DirAccess.get_files_at(dir)) if DirAccess.dir_exists_absolute(dir) else []
	var copies := _profile_copies(dir)
	out["profile"] = {"copies": copies}
	var current: Dictionary = live_profile if not live_profile.is_empty() else _current_profile(dir, out["notes"])
	var listed := _listed(current)
	out["listed"] = listed.keys()
	var listed_planets := {}
	for s: int in listed:
		listed_planets[str(listed[s]["planet"])] = s
	var receipt: Dictionary = CradleMode.CampaignParts.receipt(current)
	out["profile"]["receipt"] = receipt
	var known := _known_planets(current, copies)
	# Slot numbers with any file on disk.
	var re := RegEx.create_from_string(SLOT_RE)
	var on_disk := {}
	for nm: String in files:
		var m := re.search(nm)
		if m:
			var s := int(m.get_string(1))
			if not on_disk.has(s):
				on_disk[s] = []
			(on_disk[s] as Array).append(nm)
	# The newest Parts receipt anywhere in the folder (any copy of the profile or of any slot).
	# Receipts are profile-wide copies: only the newest one says which slots the campaign had last.
	var newest := _newest_receipt(dir, on_disk, copies)
	out["profile"]["newest_receipt"] = newest
	var slots: Array = on_disk.keys()
	slots.sort()
	for s: int in slots:
		var path := _slot(dir, s)
		var main := FileAccess.file_exists(path) or FileAccess.file_exists(path + ".tmp")
		var kind := ""
		if s == CradleMode.LEGACY_CHALLENGE_SLOT:
			(out["notes"] as Array).append("slot %d is the legacy challenge slot: never a campaign world" % s)
			continue
		if not listed.has(s):
			kind = "unlisted"
		elif not main and FileAccess.file_exists(path + ".bak"):
			kind = "lone_backup"
		else:
			continue
		out["candidates"].append(_candidate(dir, s, kind, on_disk[s], listed, listed_planets, receipt, newest, copies, known))
	_rank(out)
	return out


# --- Profile ------------------------------------------------------------------------------

## Every profile copy as it reads: listed slots with planets, receipt, saved_unix.
static func _profile_copies(dir: String) -> Array:
	var out: Array = []
	var p := dir.path_join(CradleMode.PROFILE_FILE)
	for ext: String in COPY_EXTS:
		if not FileAccess.file_exists(p + ext):
			continue
		var d := SaveManager.read_dict(p + ext)
		var row := {"file": (p + ext).get_file(), "readable": not d.is_empty(), "well_formed": _profile_shape(d)}
		if row["readable"] and row["well_formed"]:
			row["worlds"] = _listed(d)
			row["receipt"] = CradleMode.CampaignParts.receipt(d)
			row["saved_unix"] = float(d.get("saved_unix", 0.0)) if SaveManager._number(d.get("saved_unix")) else 0.0
			row["pct"] = (d.get("homeward", {}) as Dictionary).get("pct", {}) if d.get("homeward") is Dictionary else {}
		out.append(row)
	return out


## The profile as CradleMode.load_profile reads it on this base: SaveManager.read_save (main,
## then .tmp; a lone .bak is ignored), then from_dict. A wrong-typed file is a script error
## there; here it is a default profile and a note (O012 part 1 fixes the game side).
static func _current_profile(dir: String, notes: Array) -> Dictionary:
	var p := dir.path_join(CradleMode.PROFILE_FILE)
	var d := SaveManager.read_save(p)
	if d.is_empty():
		notes.append("no profile the game would read: it starts from a default profile (Verdance in slot 0)")
		return {}
	if not _profile_shape(d):
		notes.append("the profile the game reads has the wrong shape (O012 root cause 1): treated as default")
		return {}
	return d


static func _profile_shape(d: Dictionary) -> bool:
	if d.is_empty():
		return false
	if d.has("worlds") and not (d["worlds"] is Array):
		return false
	for k: String in ["heirlooms", "homeward", "locker"]:
		if d.has(k) and not (d[k] is Dictionary):
			return false
	return true


## slot -> {planet, name, type, index} for the world records from_dict would keep.
## An empty or default profile lists Verdance in slot 0, as the game does.
static func _listed(p: Dictionary) -> Dictionary:
	var out := {}
	var ws: Variant = p.get("worlds", [])
	if ws is Array:
		for w: Variant in ws:
			if not (w is Dictionary):
				continue
			var s := int((w as Dictionary).get("slot", 0)) if SaveManager._number((w as Dictionary).get("slot", 0)) else -1
			if s < 0 or s == CradleMode.LEGACY_CHALLENGE_SLOT or out.has(s):
				continue
			out[s] = {"planet": _record_planet(w), "name": str(w.get("name", "")), "type": str(w.get("type", "")),
				"index": int(w.get("index", 0)) if SaveManager._number(w.get("index", 0)) else -1}
	if out.is_empty():
		out[0] = {"planet": "verdance", "name": "Verdance", "type": "verdance", "index": 0}
	return out


## The planet id a profile world record stands for ("" for a Cradle world beyond the system).
static func _record_planet(w: Dictionary) -> String:
	if w.has("planet"):
		var v: Variant = w["planet"]
		if v is String:
			return str(v) if Homeward.planet_index(str(v)) >= 0 else ""
		if SaveManager._number(v) and int(v) >= 0 and int(v) < Homeward.planets().size():
			return str(Homeward.planet_def(int(v))["id"])
		return ""
	return "verdance" if SaveManager._number(w.get("index", 0)) and int(w.get("index", 0)) == 0 else ""


## Planets this profile has evidence of: listed in any copy, or credited in Homeward.
static func _known_planets(current: Dictionary, copies: Array) -> Dictionary:
	var out := {}
	var hw: Variant = current.get("homeward", {})
	if hw is Dictionary and (hw as Dictionary).get("pct") is Dictionary:
		for k: Variant in hw["pct"]:
			out[str(k)] = "credited on the current profile"
	for c: Dictionary in copies:
		for s: int in c.get("worlds", {}):
			var pid := str(c["worlds"][s]["planet"])
			if pid != "" and not out.has(pid):
				out[pid] = "listed in %s" % c["file"]
		for k: Variant in c.get("pct", {}):
			if not out.has(str(k)):
				out[str(k)] = "credited in %s" % c["file"]
	return out


## The highest-revision receipt among every readable copy: {rev, slots (union at that rev), files}.
## The current profile's own receipt is scored separately (W_PROFILE_RECEIPT).
static func _newest_receipt(dir: String, on_disk: Dictionary, copies: Array) -> Dictionary:
	var best := {"rev": 0, "slots": [], "files": []}
	var seen: Array = []
	for c: Dictionary in copies:
		if not (c.get("receipt", {}) as Dictionary).is_empty():
			seen.append([c["receipt"], c["file"]])
	for s: int in on_disk:
		for ext: String in COPY_EXTS:
			var p := _slot(dir, s) + ext
			if FileAccess.file_exists(p):
				var d := SaveManager.read_dict(p)
				if not d.is_empty() and SaveManager.well_formed(d):
					var r: Dictionary = CradleMode.CampaignParts.receipt(d)
					if not r.is_empty():
						seen.append([r, p.get_file()])
	for pair: Array in seen:
		var r: Dictionary = pair[0]
		if int(r["rev"]) > int(best["rev"]):
			best = {"rev": int(r["rev"]), "slots": [], "files": []}
		if int(r["rev"]) == int(best["rev"]):
			for o: int in r["slots"]:
				if o not in best["slots"]:
					(best["slots"] as Array).append(o)
			(best["files"] as Array).append(pair[1])
	return best if int(best["rev"]) > 0 else {}


# --- One orphan ---------------------------------------------------------------------------

static func _candidate(dir: String, s: int, kind: String, names: Array, listed: Dictionary, listed_planets: Dictionary,
		receipt: Dictionary, newest: Dictionary, copies: Array, known: Dictionary) -> Dictionary:
	var path := _slot(dir, s)
	var c := {"slot": s, "kind": kind, "files": names.duplicate(), "copies": [], "planet": "", "planet_from": "",
		"score": 0, "reasons": [], "status": "", "facts": {}, "game_sees_save": FileAccess.file_exists(path) or FileAccess.file_exists(path + ".tmp")}
	c["files"].sort()
	# Each copy, newest first, with SaveManager's checks (read_dict, well_formed, mend on a copy).
	var best: Dictionary = {}
	for ext: String in COPY_EXTS:
		if not FileAccess.file_exists(path + ext):
			continue
		var d := SaveManager.read_dict(path + ext)
		var ok := not d.is_empty() and SaveManager.well_formed(d)
		var row := {"file": (path + ext).get_file(), "readable": not d.is_empty(), "well_formed": ok}
		if ok:
			var m := d.duplicate(true)
			SaveManager.mend(m)
			row["facts"] = _facts(m)
			if best.is_empty():
				best = m
				c["best_copy"] = row["file"]
		(c["copies"] as Array).append(row)
	if FileAccess.file_exists(path + ".broken"):
		(c["reasons"] as Array).append("0: slot_%d.save.broken is a file load_game already set aside as unreadable" % s)
	if best.is_empty():
		c["status"] = "unreadable"
		(c["reasons"] as Array).append("no copy reads as a save: nothing to recover")
		return c
	c["facts"] = _facts(best)
	if str(c["best_copy"]).ends_with(".bak"):
		(c["reasons"] as Array).append("0: only the backup is left; the game treats a lone backup as an erased game's leftover")
	elif str(c["best_copy"]).ends_with(".tmp"):
		(c["reasons"] as Array).append("0: the newest copy is a save cut off between its two renames")
	# Planet claims: a profile copy first, then the save itself.
	var claims := {}
	if kind == "lone_backup":
		claims[str(listed[s]["planet"])] = "the current profile lists slot %d as %s" % [s, listed[s]["name"]]
	for cp: Dictionary in copies:
		if (cp.get("worlds", {}) as Dictionary).has(s) and kind == "unlisted":
			var w: Dictionary = cp["worlds"][s]
			if str(w["planet"]) != "":
				claims[str(w["planet"])] = "%s listed slot %d as %s (%s)" % [cp["file"], s, w["name"], w["type"]]
			_add(c, W_PROFILE_COPY, "%s listed slot %d as %s" % [cp["file"], s, w["name"]])
			break
	var self_claim: String = c["facts"].get("planet_claim", "")
	if self_claim != "":
		_add(c, W_SELF_CLAIM, "the save names its planet: %s (%s)" % [self_claim, c["facts"]["planet_claim_from"]])
		if not claims.has(self_claim):
			claims[self_claim] = "the save itself (%s)" % c["facts"]["planet_claim_from"]
	if claims.size() > 1:
		c["status"] = "disputed"
		(c["reasons"] as Array).append("its claims disagree: %s" % JSON.stringify(claims))
		c["planet_claims"] = claims
		return c
	if claims.size() == 1:
		c["planet"] = str(claims.keys()[0])
		c["planet_from"] = str(claims.values()[0])
	# Campaign links: the profile's receipt, or a listed world's checkpoint receipt.
	if s in receipt.get("slots", []):
		_add(c, W_PROFILE_RECEIPT, "the profile's Parts receipt (rev %d) names slot %d" % [int(receipt["rev"]), s])
	elif s in newest.get("slots", []):
		_add(c, W_NEWEST_RECEIPT, "the newest Parts receipt in the folder (rev %d, %s) names slot %d" % [int(newest["rev"]), ", ".join(newest["files"]), s])
	var own: Dictionary = CradleMode.CampaignParts.receipt(best)
	if not own.is_empty():
		var shared := false
		for o: int in own["slots"]:
			if o != s and listed.has(o):
				shared = true
		(c["reasons"] as Array).append("0: its own receipt rev %d names slots %s%s" % [int(own["rev"]), str(own["slots"]),
			" (a listed slot among them)" if shared else ""])
		if not receipt.is_empty() and int(own["rev"]) > int(receipt["rev"]):
			(c["reasons"] as Array).append("0: its receipt is newer than the profile's (rev %d > %d): Parts are never taken from it" % [int(own["rev"]), int(receipt["rev"])])
	var pid: String = c["planet"]
	if pid == "":
		c["status"] = "unknown_planet"
		(c["reasons"] as Array).append("nothing says which planet this is: the player must identify it from its preview")
		return c
	if kind == "unlisted" and listed_planets.has(pid):
		c["status"] = "conflict"
		c["conflicts_with_slot"] = int(listed_planets[pid])
		(c["reasons"] as Array).append("%s is already listed in slot %d: adding this would make a second %s" % [pid, int(listed_planets[pid]), pid])
		return c
	if kind == "unlisted" and known.has(pid):
		_add(c, W_MISSING_PLANET, "%s is known to this profile (%s) but has no listed world" % [pid, known[pid]])
	return c


## What a player would recognise, from one copy (mended). Display only.
static func _facts(d: Dictionary) -> Dictionary:
	var f := {"saved_unix": 0.0, "created_unix": 0.0, "time_played": 0.0, "cubes": 0.0, "version": 0, "planet_claim": "", "planet_claim_from": ""}
	for k: String in ["saved_unix", "created_unix"]:
		if SaveManager._number(d.get(k)):
			f[k] = float(d[k])
	if SaveManager._number(d.get("version")):
		f["version"] = int(d["version"])
	var st: Variant = d.get("stats", {})
	if st is Dictionary and SaveManager._number((st as Dictionary).get("time_played")):
		f["time_played"] = float(st["time_played"])
	var cur: Variant = d.get("currencies", {})
	if cur is Dictionary and (cur as Dictionary).has("cubes"):
		f["cubes"] = BigNum.from_serialized(cur["cubes"]).to_float()
	var orbit: Variant = d.get("orbit", {})
	var flags: Variant = d.get("flags", {})
	if orbit is Dictionary and (orbit as Dictionary).get("planet_id") is String and Homeward.planet_index(str(orbit["planet_id"])) >= 0:
		f["planet_claim"] = str(orbit["planet_id"])
		f["planet_claim_from"] = "orbit.planet_id"
	elif flags is Dictionary and SaveManager._number((flags as Dictionary).get("home_arrived_planet")):
		var k := int(flags["home_arrived_planet"])
		if k >= 0 and k < Homeward.planets().size():
			f["planet_claim"] = str(Homeward.planet_def(k)["id"])
			f["planet_claim_from"] = "flags.home_arrived_planet"
	if f["planet_claim"] != "":
		f["planet_type"] = str(Homeward.planet_def(Homeward.planet_index(f["planet_claim"])).get("type", ""))
	return f


static func _add(c: Dictionary, pts: int, why: String) -> void:
	c["score"] = int(c["score"]) + pts
	(c["reasons"] as Array).append("+%d: %s" % [pts, why])


static func _slot(dir: String, s: int) -> String:
	return dir.path_join("slot_%d.save" % s)


# --- Ranking --------------------------------------------------------------------------------

## Groups the rankable candidates by planet. In each group the highest evidence score is offered
## only when it is alone at the top and has at least one campaign link; equal top scores are a
## tie. Soft facts (newest save, play time, Cubes) order the display and never break a tie.
static func _rank(out: Dictionary) -> void:
	var groups := {}
	for c: Dictionary in out["candidates"]:
		if c["status"] != "":
			continue
		if not groups.has(c["planet"]):
			groups[c["planet"]] = []
		(groups[c["planet"]] as Array).append(c)
	var pids: Array = groups.keys()
	pids.sort()
	for pid: String in pids:
		var g: Array = groups[pid]
		g.sort_custom(_before)
		var top := int(g[0]["score"])
		var at_top: Array = []
		for c: Dictionary in g:
			if int(c["score"]) == top:
				at_top.append(int(c["slot"]))
		at_top.sort()
		var linked := _linked(g[0])
		var decision := ""
		for c: Dictionary in g:
			if int(c["score"]) < top:
				c["status"] = "outranked"
				(c["reasons"] as Array).append("another slot claiming %s has stronger evidence (%d > %d)" % [pid, top, int(c["score"])])
			elif at_top.size() > 1:
				c["status"] = "tie"
				(c["reasons"] as Array).append("slots %s claim %s with equal evidence (%d): the player must choose; save time and play time cannot prove which one was wanted" % [str(at_top), pid, top])
			elif not linked:
				c["status"] = "weak"
				(c["reasons"] as Array).append("no profile copy or Parts receipt links this slot to the campaign: it may be another game's leftover")
			else:
				c["status"] = "offer"
		if at_top.size() > 1:
			decision = "tie"
		elif linked:
			decision = "offer slot %d" % int(g[0]["slot"])
		else:
			decision = "weak"
		(out["planets"] as Array).append({"planet": pid, "slots": g.map(func(c: Dictionary) -> int: return int(c["slot"])),
			"top_score": top, "tied": at_top if at_top.size() > 1 else [], "decision": decision})
	# Display order: offered first, then ties, then the rest; within a status by score and soft facts.
	(out["candidates"] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra := _status_rank(a["status"])
		var rb := _status_rank(b["status"])
		if ra != rb:
			return ra < rb
		return _before(a, b))


static func _linked(c: Dictionary) -> bool:
	for r: String in c["reasons"]:
		if r.begins_with("+%d:" % W_PROFILE_COPY) or r.begins_with("+%d:" % W_PROFILE_RECEIPT) or r.begins_with("+%d:" % W_NEWEST_RECEIPT):
			return true
	return c["kind"] == "lone_backup"  # the current profile lists it


const STATUS_ORDER: Array[String] = ["offer", "tie", "weak", "outranked", "unknown_planet", "disputed", "conflict", "unreadable"]


static func _status_rank(s: String) -> int:
	var i := STATUS_ORDER.find(s)
	return i if i >= 0 else STATUS_ORDER.size()


## Score first, then the newest save, the longer play, the bigger purse, the lower slot.
static func _before(a: Dictionary, b: Dictionary) -> bool:
	if int(a["score"]) != int(b["score"]):
		return int(a["score"]) > int(b["score"])
	var fa: Dictionary = a.get("facts", {})
	var fb: Dictionary = b.get("facts", {})
	for k: String in ["saved_unix", "time_played", "cubes"]:
		if float(fa.get(k, 0.0)) != float(fb.get(k, 0.0)):
			return float(fa.get(k, 0.0)) > float(fb.get(k, 0.0))
	return int(a["slot"]) < int(b["slot"])


## One line per candidate, for logs and the report.
static func describe(r: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("listed slots %s; profile copies %s" % [str(r["listed"]), str((r["profile"]["copies"] as Array).map(
		func(c: Dictionary) -> String: return "%s%s" % [c["file"], "" if c["readable"] and c["well_formed"] else " (unusable)"]))])
	for c: Dictionary in r["candidates"]:
		lines.append("slot %d %s %s planet=%s score=%d: %s" % [int(c["slot"]), c["kind"], c["status"], c["planet"], int(c["score"]), "; ".join(c["reasons"])])
	for g: Dictionary in r["planets"]:
		lines.append("planet %s: %s %s" % [g["planet"], g["decision"], str(g["slots"])])
	for n: String in r["notes"]:
		lines.append("note: " + n)
	return "\n".join(lines)
