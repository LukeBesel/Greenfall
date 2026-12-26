class_name RemoteProgress
extends RefCounted
## [scope] Remote progress: robots on the other worlds of the profile keep working while Lumi is
## somewhere else AND THE GAME IS RUNNING, at `remote_factor` (data/telescope.json) of their full
## rate. Owner item 110: "They work when I am in different locations and on different planets but
## not when I log off." So nothing here reads the system clock:
##   - every second of play (EventBus.sim_tick: not paused, not behind the loading screen) adds to
##     the `away_s` of every OTHER visited world's record in the Cradle profile (tick());
##   - landing on a world pays its crews for its `away_s` and sets it back to 0 (arrive()): on the
##     round planet the crews' hub regions are really cleaned (OrbitCrews.catch_up), so the same
##     junk can't pay twice;
##   - the telescope shows the same number live while you watch (pending()), and the system map
##     the planet % it will have when Lumi lands (estimate_gain(), Homeward.planet_clean): both are
##     arrive()'s maths on the numbers the planet's globe save keeps (orbit.robots, crew_regions).
## Closing the game stops the count; the clock moving (either way) changes nothing.
## Hard caps: CAP_S of away play time per stay, and the junk the crews' regions have left.
## Snapshots of other worlds are read-only: their saves are read, never written.
## Pure helpers are static and tested in tests/test_remote_progress.gd.

const CFG_PATH: String = "res://data/telescope.json"
const DEFAULT_FACTOR: float = 0.5
const DEFAULT_MIN_AWAY_S: float = 120.0
## The most away play time one stay elsewhere can pay for (a day of play).
const CAP_S: float = 24.0 * 3600.0
## Mean junk units per district hex (37 hexes of 10 m, measured on Verdance's Old Town).
const AVG_HEX_UNITS: float = 337.0

## Play seconds counted since the last tick() pass over the world records.
static var _acc: float = 0.0
## True when a world record changed and the profile wants saving (flush()).
static var _dirty: bool = false
static var _cfg: Dictionary = {}
## Dev / screenshots: a synthetic visited world (no save on disk), see sample_snapshot().
static var sample: Dictionary = {}
## [away] Snapshots read from other worlds' saves, per slot: {"mtime", "snap"}. A save is only
## written while Lumi is on that world, so one read per world and session is enough.
static var _snaps: Dictionary = {}
## [away] estimate_gain per slot: {"away", "boost", "snap", "gain"}, recomputed when the count moves.
static var _gains: Dictionary = {}
## eased_seconds per planet id: {"snap", "start", "points" (they change as the way onward opens), "sums", "paces"}, one entry per step already worked out.
static var _eased: Dictionary = {}
## Seconds of play per step of eased_seconds(). A fixed length: more time away can then never give less.
const EASE_STEP_S: float = 300.0
## Cells per picture hex of the telescope's district model for a globe save (radius 3: 36 land hexes).
const PICTURE_RADIUS: int = 3


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(CFG_PATH) if FileAccess.file_exists(CFG_PATH) else {}
	return _cfg


static func factor() -> float:
	return float(cfg().get("remote_factor", DEFAULT_FACTOR))


static func min_away_s() -> float:
	return float(cfg().get("min_away_s", DEFAULT_MIN_AWAY_S))


static func care_cfg() -> Dictionary:
	return cfg().get("care", {"cost_cubes": 400, "boost_s": 300.0, "boost_mult": 2.0})


# --- Pure maths --------------------------------------------------------------------------

## [O021] What every away sale on planet `pid` is multiplied by, from its own SiteManager.built
## (a save's site_state.built): Hub.trade_mult()'s maths (sell_growth per restored far hub, over
## pace) without reading the loaded scene, so another planet's estimate uses that planet's bases.
static func away_trade_mult(pid: String, built: Array) -> float:
	var c: Dictionary = (Hub._hub_cfg().get("far_hub", {}) as Dictionary).duplicate()
	var po: Variant = Homeward.planet_def(Homeward.planet_index(pid)).get("far_hub", {})
	if po is Dictionary:
		c.merge(po as Dictionary, true)
	var n: int = 0
	for i: int in range(1, built.size()):
		n += 1 if int(built[i]) != 0 else 0
	return pow(float(c.get("sell_growth", 1.0)), float(n)) / maxf(0.05, float(c.get("pace", 1.0)))


## Effective work seconds: elapsed plus the extra speed of a boost, never past the cap.
static func effective_seconds(elapsed_s: float, boost_s: float = 0.0, boost_mult: float = 1.0) -> float:
	var e: float = maxf(elapsed_s, 0.0)
	var b: float = clampf(boost_s, 0.0, e)
	return minf(e + b * maxf(boost_mult - 1.0, 0.0), CAP_S)


## Remote gains for a fleet that worked `elapsed_s` seconds of play unwatched, at `f` of the full
## rate (CrewRate.fleet_work), capped by the junk left. Keys: seconds, units, cubes,
## waiting_value (bales with no hauler, paid all the same), elapsed.
static func compute(robots: Array, elapsed_s: float, junk_left: float = INF, boost_s: float = 0.0, boost_mult: float = 1.0, f: float = -1.0) -> Dictionary:
	if f < 0.0:
		f = factor()
	var r: Dictionary = CrewRate.fleet_work(robots, effective_seconds(elapsed_s, boost_s, boost_mult), junk_left, f)
	r["elapsed"] = minf(maxf(elapsed_s, 0.0), CAP_S)
	return r


## compute() with a care-package boost whose extra cubes are capped at `care.extra_cap` x its cost,
## so a package can help a crew but never turns cubes here into more cubes there.
static func compute_boosted(robots: Array, elapsed_s: float, left: float, boost_s: float, f: float = -1.0) -> Dictionary:
	var c: Dictionary = care_cfg()
	var base: Dictionary = compute(robots, elapsed_s, left, 0.0, 1.0, f)
	if boost_s <= 0.0:
		return base
	var r: Dictionary = compute(robots, elapsed_s, left, boost_s, float(c.get("boost_mult", 2.0)), f)
	var cap: float = float(c.get("cost_cubes", 400)) * float(c.get("extra_cap", 0.75))
	var extra: float = float(r["cubes"]) + float(r["waiting_value"]) - float(base["cubes"]) - float(base["waiting_value"])
	if extra > cap:
		var k: float = cap / extra
		for key: String in ["cubes", "waiting_value"]:
			r[key] = float(base[key]) + (float(r[key]) - float(base[key])) * k
		r["units"] = float(base["units"]) + (float(r["units"]) - float(base["units"])) * k
	r["boost_extra"] = minf(extra, cap)
	return r


## Junk units still on a saved district: junk hexes x the mean.
static func junk_left(snap: Dictionary) -> float:
	return maxf(0.0, float(snap.get("junk_hexes", 0)) * AVG_HEX_UNITS)


## Share of a district's land hexes that are no longer junk (0..1), from saved clean bits and levels.
static func district_share(clean: PackedByteArray, levels: PackedByteArray) -> float:
	var land: int = 0
	var done: int = 0
	for i: int in clean.size():
		var lv: int = levels[i] if i < levels.size() else 0
		if clean[i] == 0:
			land += 1
		elif lv >= 1:
			land += 1
			done += 1
	return float(done) / float(land) if land > 0 else 1.0


## Hex state for the remote view: 0 junk, 1 clean, 2 green (planted and up), -1 base / not land.
static func hex_state(clean: int, level: int) -> int:
	if clean == 0:
		return 0
	if level >= 2:
		return 2
	return 1 if level == 1 else -1


# --- World records and snapshots ------------------------------------------------------------

## Loading a profile can drop a retired save from the list. The generated
## world index stays fixed even when its position in the list changes.
static func is_current_world(w: Dictionary) -> bool:
	var slot := int(w.get("slot", -1))
	return slot >= 0 and slot == int(CradleMode.current_world().get("slot", -1))


## Profile worlds other than the current one that have a save (or the dev sample).
static func visited_worlds() -> Array:
	var out: Array = []
	for w: Dictionary in CradleMode.worlds():
		if is_current_world(w):
			continue
		if SaveManager.has_save(int(w.get("slot", 0))):
			out.append(w)
	if not sample.is_empty():
		out.append(sample["world"])
	return out


static func world_record(index: int) -> Dictionary:
	for w: Dictionary in CradleMode.worlds():
		if int(w.get("index", -1)) == index:
			return w
	if not sample.is_empty() and int((sample["world"] as Dictionary).get("index", -2)) == index:
		return sample["world"]
	return {}


## Read-only snapshot of a world's base district from its save (empty when there is none).
static func snapshot(w: Dictionary) -> Dictionary:
	if not sample.is_empty() and w == sample["world"]:
		return sample["snap"]
	var slot: int = int(w.get("slot", 0))
	var p: String = SaveManager.slot_path(slot)
	if not SaveManager.has_save(slot):
		return {}
	var mt: int = FileAccess.get_modified_time(p if FileAccess.file_exists(p) else p + ".tmp")
	var c: Variant = _snaps.get(slot)
	if c is Dictionary and c.get("path") == p and int(c["mtime"]) == mt:
		return (c as Dictionary)["snap"]
	var snap: Dictionary = snapshot_from_save(SaveManager.read_world(p), w)
	_snaps[slot] = {"path": p, "mtime": mt, "snap": snap}
	return snap


## [O180] A save was written or deleted at `path` (SaveManager._saved / delete_save, main thread):
## drop its cached snapshot. The mtime key above has whole-second resolution, so two writes in
## one second (an autosave and the launch save) or a recreated slot looked unchanged.
static func forget(path: String) -> void:
	for slot: Variant in _snaps.keys():
		var c: Variant = _snaps[slot]
		if c is Dictionary and str((c as Dictionary).get("path", "")) == path:
			_snaps.erase(slot)
			_gains.erase(slot)


## Pure: a snapshot from a save dictionary (SaveManager format) and its profile record.
static func snapshot_from_save(d: Dictionary, w: Dictionary = {}) -> Dictionary:
	if d.is_empty():
		return {}
	var od: Variant = d.get("orbit")
	if od is Dictionary and int((od as Dictionary).get("schema", 0)) >= 1:
		return globe_snapshot(d, od, w)
	var hub: int = int(d.get("current_hub", 0))
	var dist: Dictionary = d.get("world", {})
	var ds: Dictionary = d.get("districts", {})
	if ds.has(str(hub)) and ds[str(hub)] is Dictionary:
		dist = ds[str(hub)]
	var fd: Dictionary = dist.get("field", {})
	var clean: PackedByteArray = Marshalls.base64_to_raw(str(fd.get("clean", ""))) if fd.has("clean") else PackedByteArray()
	var hl: Dictionary = dist.get("hex_levels", {})
	var levels: PackedByteArray = Marshalls.base64_to_raw(str(hl.get("levels", ""))) if hl.has("levels") else PackedByteArray()
	var radius: int = int(fd.get("radius", 3))
	var n: int = Hex.spiral(radius).size()
	if clean.size() != n:
		clean = PackedByteArray()
		clean.resize(n)
		clean.fill(0)
		clean[0] = 1
	if levels.size() != n:
		levels.resize(n)
	var robots: Array = []
	for r: Variant in dist.get("robots", []):
		if r is Dictionary:
			robots.append({"type": str(r.get("type", "scoopie")), "tier": int(r.get("tier", 0))})
	var junk: int = 0
	for i: int in n:
		if clean[i] == 0:
			junk += 1
	return {
		"name": str(w.get("name", "Verdance")), "type": str(w.get("type", "")), "index": int(w.get("index", 0)),
		"planet_id": str(w.get("planet_id", w.get("planet", ""))),
		"saved_unix": float(d.get("saved_unix", 0.0)), "hub": hub, "hub_level": int(dist.get("hub_level", 1)),
		"radius": radius, "clean": clean, "levels": levels, "robots": robots, "junk_hexes": junk,
		"share": district_share(clean, levels),
	}


## [away] A round planet's snapshot from its save (GameState.orbit): the crew as saved
## (orbit.robots: type, tier, hub), the HUD planet %'s counts and each crew hub's junk as
## OrbitCrews.region_summary wrote them (orbit.crew_regions). An older globe save without those
## numbers is read from its cells (SphereCells.to_dict): each region is guessed as big as
## SphereWork.region_rings makes it and as dirty as the whole planet ("guessed": true). Also a
## small hex picture of the planet % for the telescope's district model (clean, levels, radius,
## hex_units). Pure.
static func globe_snapshot(d: Dictionary, od: Dictionary, w: Dictionary = {}) -> Dictionary:
	var pid: String = str(od.get("planet_id", w.get("planet_id", w.get("planet", "verdance"))))
	var robots: Array = []
	var by_hub: Dictionary = {}
	var rd: Variant = od.get("robots", {})
	for r: Variant in ((rd as Dictionary).get("robots", []) if rd is Dictionary else []):
		if r is Dictionary:
			var e: Dictionary = {"type": str(r.get("type", "scoopie")), "tier": int(r.get("tier", 0)), "hub": int(r.get("hub", -1))}
			e["role"] = SphereRobotKinds.saved_role(r)
			for key: String in ["unit_rate", "efficiency"]:
				if r.has(key):
					e[key] = r[key]
			if not e.has("unit_rate") and e["role"] in CrewTending.ROLES:
				e["unit_rate"] = 0.0  # a save from before the rate was written: as the landing counts it
			robots.append(e)
			if not by_hub.has(e["hub"]):
				by_hub[e["hub"]] = []
			(by_hub[e["hub"]] as Array).append(e)
	var sums: Dictionary = od.get("crew_regions", {}) if od.get("crew_regions") is Dictionary else {}
	var pct: Array = sums.get("pct", []) if sums.get("pct") is Array else []
	var guessed: bool = pct.size() != 2 or not (sums.get("hubs") is Dictionary)
	var ok: int = 0
	var n: int = 0
	var per_hub: Dictionary = {}
	if not guessed:
		ok = int(pct[0])
		n = int(pct[1])
		per_hub = sums["hubs"]
	else:
		var g: Dictionary = _guess_regions(od, pid, by_hub.keys())
		ok = int(g["ok"])
		n = int(g["n"])
		per_hub = g["hubs"]
	var hubs: Array = []
	var dirty: float = 0.0
	var dirty_u: float = 0.0
	for h: Variant in by_hub:
		var e: Array = per_hub.get(str(h), []) if per_hub.get(str(h)) is Array else []
		var nums: Array = [0.0, 0.0, 0, 0.0, [], []]
		for i: int in mini(e.size(), nums.size()):
			nums[i] = e[i]
		hubs.append({"cell": int(h), "robots": by_hub[h], "land_units": float(nums[0]), "water_units": float(nums[1]),
			"dirty": int(nums[2]), "dirty_units": float(nums[3]), "steps": nums[4] if nums[4] is Array else [],
			"runs": nums[5] if nums[5] is Array else []})
		dirty += float(nums[2])
		dirty_u += float(nums[3])
	var share: float = float(ok) / float(n) if n > 0 else 0.0
	# The telescope's district model: 36 land hexes round the base, as clean as the planet %; one
	# picture hex stands for n / 36 counted cells, so its piles shrink as the planet % grows.
	var axial: Array[Vector2i] = Hex.spiral(PICTURE_RADIUS)
	var clean := PackedByteArray()
	var levels := PackedByteArray()
	clean.resize(axial.size())
	levels.resize(axial.size())
	clean[0] = 1
	var land: int = axial.size() - 1
	var done: int = clampi(int(floor(share * land + 0.0001)), 0, land)
	for i: int in range(1, 1 + done):
		clean[i] = 1
		levels[i] = 1
	var per_cell: float = dirty_u / dirty if dirty > 0.0 else SphereWork.UNITS_PER_CELL
	var ss: Dictionary = od.get("site_state", {}) if od.get("site_state") is Dictionary else {}
	var built: Array = ss.get("built", []) if ss.get("built") is Array else []
	var hw: Dictionary = od.get("hub_worlds", {}) if od.get("hub_worlds") is Dictionary else {}
	var h0: Dictionary = hw.get("0", {}) if hw.get("0") is Dictionary else {}
	return {
		"name": str(w.get("name", pid.capitalize())), "type": str(w.get("type", "")), "index": int(w.get("index", 0)),
		"planet_id": pid, "globe": true, "guessed": guessed, "trade_mult": away_trade_mult(pid, built), "built": built,
		"ended": VerdanceEnding.over(d.get("flags", {}) as Dictionary),
		"way_told": _way_told(d.get("flags", {}) as Dictionary, pid),
		"balance": BigNum.from_serialized((d.get("currencies", {}) as Dictionary).get("cubes", [0.0, 0])).to_float(),
		"saved_unix": float(d.get("saved_unix", 0.0)), "hub": 0, "hub_level": int(h0.get("hub_level", 1)),
		"robots": robots, "hubs": hubs, "pct_ok": ok, "pct_n": n, "share": share,
		"radius": PICTURE_RADIUS, "clean": clean, "levels": levels, "junk_hexes": land - done,
		"hex_units": maxf(1.0, per_cell * float(n) / float(land)),
	}


## The saved card had come to the step its planet's way onward belongs to (planets[k].leave.story), with every
## step of today's story before it passed: the landing would find it there too.
static func _way_told(flags: Dictionary, pid: String) -> bool:
	var step_id := str(Homeward.leave_def(Homeward.planet_index(pid)).get("story", ""))
	if step_id == "" or not flags.get("route_ids") is Array:
		return false
	var passed: Array = (flags["route_ids"] as Array).slice(0, int(flags.get("objective_step", 0)))
	if flags.get("route_done") is Array:
		passed.append_array(flags["route_done"])
	var ids := Chapters.story_ids(pid)
	return ids.slice(0, ids.find(step_id)).all(func(id: String) -> bool: return id in passed)


## An older globe save (no crew_regions): its cells (SphereCells.to_dict) give the planet's dirty
## land share and junk; every crew region and planet-% region is taken as a full hex disc of its
## rings (SphereWork.region_rings, SiteManager.REGION_RINGS) that dirty. {ok, n, hubs}.
static func _guess_regions(od: Dictionary, pid: String, hub_cells: Array) -> Dictionary:
	var cd: Dictionary = od.get("cells", {}) if od.get("cells") is Dictionary else {}
	var junk: PackedFloat32Array = Marshalls.base64_to_raw(str(cd.get("junk", ""))).to_float32_array()
	var st: PackedByteArray = Marshalls.base64_to_raw(str(cd.get("state", "")))
	var land: int = 0
	var dirty: int = 0
	var units: float = 0.0
	for i: int in mini(junk.size(), st.size()):
		if st[i] == 5:
			continue
		land += 1
		if st[i] == 0 and junk[i] > SphereCells.CLEAN_LEFT:
			dirty += 1
			units += junk[i] * SphereWork.UNITS_PER_CELL
	var share_dirty: float = float(dirty) / float(land) if land > 0 else 1.0
	var per_cell: float = units / float(dirty) if dirty > 0 else SphereWork.UNITS_PER_CELL
	var cells_n: int = int(od.get("cells_n", junk.size()))
	var crew_rings: int = SphereWork.region_rings(cells_n, SphereWork.hub_count(pid))
	var disc := func(r: int) -> int: return 3 * r * (r + 1) + 1
	var pct_cells: int = disc.call(SiteManager.REGION_RINGS)
	var counted: float = float(disc.call(mini(crew_rings, SiteManager.REGION_RINGS))) * share_dirty
	var hubs: Dictionary = {}
	for h: Variant in hub_cells:
		hubs[str(h)] = [float(disc.call(crew_rings)) * share_dirty * per_cell, 0.0, int(round(counted)), round(counted) * per_cell]
	var n: int = SphereWork.hub_count(pid) * pct_cells
	return {"ok": int(round(float(n) * (1.0 - share_dirty))), "n": n, "hubs": hubs}
static func make_sample() -> void:
	var radius: int = 3
	var axial: Array[Vector2i] = Hex.spiral(radius)
	var clean := PackedByteArray()
	var levels := PackedByteArray()
	clean.resize(axial.size())
	levels.resize(axial.size())
	for i: int in axial.size():
		var a: Vector2i = axial[i]
		var ring: int = maxi(absi(a.x), maxi(absi(a.y), absi(-a.x - a.y)))
		if ring == 0:
			clean[i] = 1
		elif ring == 1:
			clean[i] = 1
			levels[i] = 4 if i % 2 == 0 else 3
		elif ring == 2:
			clean[i] = 1 if i % 3 != 0 else 0
			levels[i] = 2 if clean[i] == 1 and i % 2 == 0 else (1 if clean[i] == 1 else 0)
	var robots: Array = [{"type": "scoopie", "tier": 2}, {"type": "scoopie", "tier": 1}, {"type": "scoopie", "tier": 2},
		{"type": "haulbug", "tier": 1}, {"type": "haulbug", "tier": 2}, {"type": "drip", "tier": 1}, {"type": "seedling", "tier": 1}]
	var w: Dictionary = {"index": 90, "name": "Tidewell", "type": "ocean_world", "slot": -1, "planet_id": "tidewell", "away_s": 0.4 * 3600.0}
	var snap: Dictionary = snapshot_from_save({"saved_unix": Time.get_unix_time_from_system() - 0.4 * 3600.0, "current_hub": 0,
		"world": {"hub_level": 4, "robots": robots, "field": {"radius": radius, "clean": Marshalls.raw_to_base64(clean)},
		"hex_levels": {"levels": Marshalls.raw_to_base64(levels)}}}, w)
	sample = {"world": w, "snap": snap}


# --- The away count (play time only), live estimate and arrival ------------------------------------

## Play seconds Lumi has spent elsewhere since she left world `w` (never past CAP_S).
static func away_s(w: Dictionary) -> float:
	var v: Variant = w.get("away_s", 0.0)
	var s: float = float(v) if (v is float or v is int) else 0.0
	return 0.0 if is_nan(s) else clampf(s, 0.0, CAP_S)  # [O110] a NaN or non-number record pays nothing


## [o169] Away seconds ever credited to world `w`'s record (see add_away). [X016] Bounded like
## away_s (O110): a NaN or non-number record reads 0, so it cannot carry NaN into landing_claim.
static func away_total(w: Dictionary) -> float:
	var v: Variant = w.get("away_total_s", 0.0)
	var s: float = float(v) if (v is float or v is int) else 0.0
	return 0.0 if not is_finite(s) else maxf(s, 0.0)


## Seconds of a care package still to run on world `w`, and the seconds of it already worked.
static func boost_left(w: Dictionary) -> float:
	return maxf(0.0, float(w.get("boost_left_s", 0.0)))


static func boost_used(w: Dictionary) -> float:
	return maxf(0.0, float(w.get("boost_used_s", 0.0)))


## Ten 0.1 s ticks can fall just short of one second. Keep whole seconds
## exact even when saves split them across several batches.
static func _snap_whole_seconds(value: float) -> float:
	var whole := roundf(value)
	return whole if absf(value - whole) < 1e-9 else value


## Adds `dt` seconds of play to one world record that Lumi is not on (pure: no profile, no clock).
static func add_away(w: Dictionary, dt: float) -> void:
	if not (dt > 0.0):  # [O110] also NaN
		return
	var before: float = away_s(w)
	w["away_s"] = minf(_snap_whole_seconds(before + dt), CAP_S)
	# [o169] Every away second ever credited to this record, never reset: a landing records how far
	# it paid (flags.landing_paid_upto in the slot), so a profile rolled back to before that landing
	# cannot pay the same stay again.
	w["away_total_s"] = _snap_whole_seconds(away_total(w) + float(w["away_s"]) - before)
	var bl: float = boost_left(w)
	if bl > 0.0:
		var d: float = minf(bl, dt)
		w["boost_left_s"] = bl - d
		w["boost_used_s"] = boost_used(w) + d


## Called with every simulation step of play (automation/telescope.gd on EventBus.sim_tick, which
## stands still while the game is paused or loading). Once a second the other visited worlds'
## records get the time.
static func tick(dt: float) -> void:
	_acc = _snap_whole_seconds(_acc + dt)
	if _acc >= 1.0:
		credit_elapsed()


## Credit even a partial second before a save or change of planet. Consume
## it once while the outgoing world is still excluded from visited_worlds().
static func credit_elapsed() -> void:
	if _acc <= 0.0:
		return
	var step: float = _acc
	_acc = 0.0
	for w: Dictionary in visited_worlds():
		if not sample.is_empty() and w == sample["world"]:
			continue
		add_away(w, step)
		_dirty = true


## Writes the profile if the away counts moved (with every save of the game).
static func flush() -> void:
	credit_elapsed()
	if _dirty:
		_dirty = false
		CradleMode.save_profile()


## What the crew on a saved world has earned since Lumi left it (live, for the telescope). A round
## planet's save: estimate() (its crews' own regions, as arrive() will clean them).
static func pending(snap: Dictionary, w: Dictionary, extra_s: float = 0.0) -> Dictionary:
	# Under the minimum the stay pays nothing yet; it is kept and adds to the next one (arrive()).
	if away_s(w) + maxf(extra_s, 0.0) < min_away_s():
		w = {}
		extra_s = 0.0
	if bool(snap.get("globe", false)):
		return estimate(snap, w, extra_s)
	return compute_boosted(snap.get("robots", []), away_s(w) + extra_s, junk_left(snap), boost_used(w))


## [away] What landing on round planet `w` would pay and clean now (`extra_s` more seconds of play
## from now): arrive()'s maths (the care package's share of extra seconds, factor(), CAP_S) run by
## SphereWork.estimate on the save's per-hub numbers. Keys: seconds, units, cubes, waiting_value,
## cells (counted cells cleaned), gain (planet % added, 0..1), elapsed.
static func estimate(snap: Dictionary, w: Dictionary, extra_s: float = 0.0) -> Dictionary:
	var t: float = minf(away_s(w) + maxf(extra_s, 0.0), CAP_S)
	var fleet: Array = snap.get("robots", [])
	var r: Dictionary = SphereWork.estimate(snap.get("hubs", []), eased_seconds(snap, t) * boost_share(fleet, t, boost_used(w)), factor())
	var m: float = float(snap.get("trade_mult", 1.0))  # [O021] the planet's own trade multiplier, as arrive() pays
	r["cubes"] = float(r["cubes"]) * m
	r["waiting_value"] = float(r["waiting_value"]) * m
	var due: float = float(r["cubes"]) + float(r["waiting_value"])
	if bool(snap.get("ended", false)):
		_scale_pay(r, Currencies.eased_pay(due, float(snap["balance"]), str(snap["planet_id"])), due)
	elif snap.has("balance"):
		_scale_pay(r, away_pay(due, float(snap["balance"]), str(snap["planet_id"]), snap.get("built", [])), due)
	r["elapsed"] = t
	var n: int = int(snap.get("pct_n", 0))
	r["gain"] = clampf(float(r["cells"]) / float(n), 0.0, 1.0) if n > 0 else 0.0
	return r


## `t` seconds away as the seconds the crew needs at the pace it had when Lumi left: on planets
## 2 to 5 it follows how clean they are (SphereCrew.late_pace), and a long trip must not get round that.
## The robots' own rates already hold the pace at leaving, so only the change since then counts here.
static func eased_seconds(snap: Dictionary, t: float) -> float:
	var pid := str(snap.get("planet_id", ""))
	var n := float(snap.get("pct_n", 0))
	if n <= 0.0 or bool(snap.get("guessed", false)):
		return t
	var start := Homeward.stored_pct(Homeward.planet_index(pid))  # what late_pace() read at leaving
	var pace := SphereCrew.late_pace_at(pid, start)
	var points := SphereCrew.late_points(pid)
	var settled: float = 0.0 if points.is_empty() else float(points[-1]["at"])  # past this share it stays the same
	# The steps before `t` never change while Lumi stays away, so they are worked out once per save: a
	# map or goal card asks every second, and hours away took it 50 ms a planet each time.
	var c: Dictionary = _eased.get(pid, {})
	if c.is_empty() or not is_same(c["snap"], snap) or float(c["start"]) != start or c["points"] != points:
		c = {"snap": snap, "start": start, "points": points, "sums": PackedFloat64Array([0.0]), "paces": PackedFloat64Array([pace]), "share": start}
		_eased[pid] = c
	var sums: PackedFloat64Array = c["sums"]
	var paces: PackedFloat64Array = c["paces"]
	var k := int(t / EASE_STEP_S)
	while sums.size() <= k and float(c["share"]) < settled:
		var eased := sums[-1] + EASE_STEP_S * paces[-1] / pace
		sums.append(eased)
		c["share"] = start + float(SphereWork.estimate(snap.get("hubs", []), eased, factor())["cells"]) / n
		paces.append(SphereCrew.late_pace_at(pid, float(c["share"])))
	c["sums"] = sums  # a packed array is a copy
	c["paces"] = paces
	k = mini(k, sums.size() - 1)
	return sums[k] + (t - k * EASE_STEP_S) * paces[k] / pace


## What a trip away pays of `due` on planets 2 to 5: all of it up to a balance of a few times the
## planet's next base (data/telescope.json away_pay), then less and less. Every sale there grows with
## each base, so one three-hour trip paid 65 times what Lumi owned. Short trips still add up to a
## long one, and spending brings full pay back. The cleaning itself is not touched.
static func away_pay(due: float, balance: float, pid: String, built: Array) -> float:
	var k := Homeward.planet_index(pid)
	if k <= 0 or due <= 0.0:
		return due
	var c: Dictionary = cfg()["away_pay"]
	var next_base := float(Hub.far_cost(built.slice(1).filter(func(b: Variant) -> bool: return int(b) != 0).size(), k).get("cubes", 0.0))
	return Currencies.ease_over(due, balance, next_base * float(c["full_bases"]), maxf(1.0, next_base * float(c["ease_bases"])))


static func _scale_pay(r: Dictionary, pay: float, due: float) -> void:
	if pay < due:
		r["cubes"] = float(r["cubes"]) * pay / due
		r["waiting_value"] = float(r["waiting_value"]) * pay / due


## A care package's extra seconds as a factor on `t` (its extra is capped, compute_boosted).
static func boost_share(fleet: Array, t: float, bo: float) -> float:
	if bo <= 0.0:
		return 1.0
	var plain: Dictionary = compute(fleet, t)
	var boosted: Dictionary = compute_boosted(fleet, t, INF, bo)
	return float(boosted["units"]) / float(plain["units"]) if float(plain["units"]) > 0.0 else 1.0


## [away] Planet % (0..1) the crews on world `w` have added since Lumi left it: what landing there
## now would add to its HUD %. 0 under min_away_s (landing then pays nothing), for a world with no
## round save, or for the world Lumi is on. Cheap enough to call every frame: the snapshot is read
## once per world and the result is kept until the away count or the save moves.
static func estimate_gain(w: Dictionary) -> float:
	if w.is_empty() or is_current_world(w):
		return 0.0
	var t: float = away_s(w)
	if t < min_away_s():
		return 0.0
	var snap: Dictionary = snapshot(w)
	if not bool(snap.get("globe", false)):
		return 0.0
	var key: int = int(w.get("slot", w.get("index", -1)))
	var c: Variant = _gains.get(key)
	if c is Dictionary and float(c["away"]) == t and float(c["boost"]) == boost_used(w) and is_same(c["snap"], snap):
		return float(c["gain"])
	var g: float = float(estimate(snap, w)["gain"])
	_gains[key] = {"away": t, "boost": boost_used(w), "snap": snap, "gain": g}
	return g


## [away] The HUD planet % world `w` had when its save was written (0..1), or -1 when the save has
## no round planet's numbers (none, flat, or an older globe save whose regions are only guessed).
static func saved_pct(w: Dictionary) -> float:
	var snap: Dictionary = snapshot(w)
	if not bool(snap.get("globe", false)) or bool(snap.get("guessed", false)) or int(snap.get("pct_n", 0)) <= 0:
		return -1.0
	return float(snap["share"])


## The profile can save in the loading screen, but the destination slot
## cannot. Keep the last eligible interval in the profile until the slot
## itself has recorded the same claim alongside the crew, cash and cells.
## [o169] paid_upto: the slot's flags.landing_paid_upto (-1 for a slot written before it existed).
## Seconds the record credited up to that mark were paid by that slot's landing: a profile that
## rolled back (its .bak, an older cloud copy) still lists them in away_s and must not pay them again.
static func landing_claim(w: Dictionary, saved_id: int, paid_upto: float = -1.0) -> Dictionary:
	var last: Dictionary = w.get("landing_claim", {})
	var paid := int(last.get("id", 0)) <= saved_id
	var secs := away_s(w)
	var boost := boost_used(w)
	if not paid:
		secs = minf(CAP_S, secs + float(last.get("seconds", 0.0)))
		boost += float(last.get("boost", 0.0))
	if paid_upto >= 0.0 and w.has("away_total_s"):
		secs = minf(secs, maxf(0.0, away_total(w) - paid_upto))
	if secs < min_away_s():
		return {}
	return {"id": saved_id + 1, "seconds": secs, "boost": minf(boost, secs), "upto": away_total(w)}


## [o169] A record that counts fewer away seconds than this slot's last landing paid for is from
## an older profile (a cloud copy, a restored backup). Everything it still lists was paid by that
## landing: drop it and start the count at the mark. landing_claim already refused to pay it
## again, but the stale seconds stayed in the record and the mark stayed ahead, so the next stay
## was paid short by the gap (900 s away paid as 300 s).
static func _drop_paid_seconds(w: Dictionary, saved_id: int, paid_upto: float) -> void:
	if not w.has("away_total_s") or not is_finite(paid_upto) or paid_upto <= away_total(w):
		return
	var last: Variant = w.get("landing_claim", {})
	if last is Dictionary and int((last as Dictionary).get("id", 0)) > saved_id:
		return  # a landing this slot has not saved yet is still owed
	w["away_total_s"] = paid_upto
	for k: String in ["away_s", "boost_used_s"]:
		w.erase(k)
	_dirty = true


## Called once when a world is up after its saved crews have been restored.
static func arrive(crews: OrbitCrews) -> Dictionary:
	var w: Dictionary = CradleMode.current_world()
	_drop_paid_seconds(w, int(GameState.flags.get("landing_claim_id", 0)), float(GameState.flags.get("landing_paid_upto", -1.0)))
	var claim := landing_claim(w, int(GameState.flags.get("landing_claim_id", 0)), float(GameState.flags.get("landing_paid_upto", -1.0)))
	var t: float = float(claim.get("seconds", 0.0))
	var bo: float = float(claim.get("boost", 0.0))
	# What the other planets showed for this one (the loaded save's numbers), for the [away] line.
	# With the money in it: a fuller wallet is paid less, on the map as here.
	var loaded: Dictionary = {"flags": GameState.flags, "currencies": {"cubes": GameState.get_currency("cubes").serialize()}}
	var left_as: Dictionary = globe_snapshot(loaded, GameState.orbit, w) if GameState.orbit.has("crew_regions") and t > 0.0 else {}
	var est: Dictionary = estimate(left_as, w) if not left_as.is_empty() else {}
	var had: bool = w.has("away_s") or w.has("boost_left_s") or w.has("boost_used_s") or w.has("landing_claim")
	w.erase("landing_claim")
	var eligible := not claim.is_empty() and crews != null and crews.crew != null and not crews.crew.robots().is_empty()
	if eligible:
		w["landing_claim"] = claim
	# [O021] Lucas, 15 Dec: short stays add up. A stay under min_away_s stays in the record and
	# joins the next one (Lumi is on this world now, so tick() adds nothing to it meanwhile). A
	# world without robots drops it: robots hired later never earn for time before they existed.
	var short_kept: bool = claim.is_empty() and crews != null and crews.crew != null and not crews.crew.robots().is_empty()
	if not short_kept:
		for k: String in ["away_s", "boost_left_s", "boost_used_s"]:
			w.erase(k)
	if had and not CradleMode.save_profile() and CradleMode.persist:
		_dirty = true  # retry the claim alongside the next save
	# [O209] Keep the other worlds' snapshots: each is keyed by its save's path and mtime, and a
	# world's save is only written while Lumi is on it, so only the world just left (saved on
	# departure, new mtime) is read again. Clearing them all re-read every other save on the first
	# map or telescope view after each landing (Anvil's alone is 11 M characters of JSON).
	_gains.clear()
	if not eligible:
		return {}
	# The slot only becomes saveable after the whole synchronous payout.
	GameState.flags["landing_claim_id"] = claim["id"]
	GameState.flags["landing_paid_upto"] = claim["upto"]
	# A care package's extra is capped (compute_boosted): take the same share of extra seconds.
	var fleet: Array = []
	for u: Dictionary in crews.crew.robots():
		fleet.append(crews.crew.away_robot(u))
	# [away] The HUD's planet % before and after: what the arrival line says the robots cleaned.
	var sm: SiteManager = crews.globe.site_manager if crews.globe != null else null
	var before: float = sm.planet_fraction() if sm != null else 0.0
	var res: Dictionary = crews.catch_up(eased_seconds(left_as, minf(t, CAP_S)) * boost_share(fleet, minf(t, CAP_S), bo), factor())
	res["elapsed"] = minf(t, CAP_S)
	res["pct_gain"] = maxf(0.0, sm.planet_fraction() - before) if sm != null else 0.0
	# [O021] Lucas, 15 Dec: away pay gets the trade multiplier, like every crew sale at play:
	# Hub.trade_mult()'s maths on this planet's own SiteManager (loaded just before arrive(), so
	# Hub's once-a-frame count of the scene's sites could still be stale here).
	var mult: float = away_trade_mult(sm.planet_id, Array(sm.built)) if sm != null else Hub.trade_mult()
	res["cubes"] = float(res["cubes"]) * mult
	res["waiting_value"] = float(res["waiting_value"]) * mult
	res["trade_mult"] = mult
	var due: float = float(res["cubes"]) + float(res["waiting_value"])
	var pay: float = Currencies.crew_pay(due, sm.planet_id if sm != null else "")
	if sm != null:
		pay = minf(pay, away_pay(due, GameState.get_currency("cubes").to_float(), sm.planet_id, Array(sm.built)))
	_scale_pay(res, pay, due)
	if pay > 0.0:
		GameState.add_away_cubes(pay)
		GameState.inc_stat("remote_cubes", pay)
	print("[away] landed on %s after %.0f s of play elsewhere: %d cells cleaned, planet %% +%.3f (estimated +%.3f), %.0f cubes (estimated %.0f)" % [
		str(w.get("name", "?")), t, int(res.get("cells", 0)), float(res["pct_gain"]) * 100.0, float(est.get("gain", 0.0)) * 100.0, pay,
		float(est.get("cubes", 0.0)) + float(est.get("waiting_value", 0.0))])
	return res


## [away] One receipt for a paid landing. Juno's Goals page is also on the controller,
## where the separate Goals key has no default binding. WREN may add a detail later.
static func arrival_text(res: Dictionary, planet: String = "") -> String:
	var pay: float = float(res.get("cubes", 0.0)) + float(res.get("waiting_value", 0.0))
	if not is_finite(pay) or pay < 1.0:
		return ""  # Same threshold as the landing toast in SliceOrbit.
	if planet == "":
		planet = TranslationServer.translate(str(Economy.planet.get("name", "Verdance")))
	# The post-trade, eased payment, including bales with no hauler. Keep the HUD's rounding.
	var money := Currencies.local_amount(Currencies.display_balance(pay))
	var pct := float(res.get("pct_gain", 0.0)) * 100.0
	if not is_finite(pct) or pct < 0.05:
		return TranslationServer.translate("Your robots on %s earned %s. Open Juno and choose Goals.") % [planet, money]
	# The change in the HUD's land count. Never round part of the planet up to 100%.
	var pct_s := str(floorf(pct * 100.0 + 1e-8) / 100.0).trim_suffix(".0")
	return TranslationServer.translate("Your robots on %s earned %s. They cleaned %s%% of the planet. Open Juno and choose Goals.") % [planet, money, pct_s]


# --- Care package ------------------------------------------------------------------------------

static func care_cost() -> float:
	return float(care_cfg().get("cost_cubes", 400))


## A second package shares the first one's cap for this stay. Compare
## cleanup at the first payable tick, before an unboosted crew might also
## finish the last pile. Even a fraction of a block can be worth sending.
static func _care_adds_work(snap: Dictionary, w: Dictionary) -> bool:
	var step := maxf(1.0 / GameState.SIM_HZ, min_away_s() - away_s(w))
	var trial := w.duplicate()
	trial["boost_left_s"] = float(care_cfg().get("boost_s", 300.0))
	add_away(trial, step)
	return float(pending(snap, trial).units) > float(pending(snap, w, step).units) + 1e-6


## "" when a care package can go to world w now, else why not.
static func care_block_reason(w: Dictionary, snap: Dictionary = {}) -> String:
	if w.is_empty():
		return TranslationServer.translate("No world in view.")
	if boost_left(w) > 0.0:
		return TranslationServer.translate("A care package is already on its way.")
	if snap.is_empty() and w.has("slot"):
		snap = snapshot(w)
		if snap.is_empty():
			return TranslationServer.translate("No world in view.")
	if away_s(w) >= CAP_S or (not snap.is_empty() and not _care_adds_work(snap, w)):
		return TranslationServer.translate("A care package won’t help this crew clean any faster.")
	if not GameState.can_afford("cubes", BigNum.from_float(care_cost())):
		return TranslationServer.translate("Needs %s.") % Currencies.local_amount(care_cost())  # [planets-money] the planet's money
	return ""


## Sends a care package: the crew on world `w` works at boost_mult for the next boost_s seconds
## of play (counted by add_away, so it waits while the game is closed or paused).
static func send_care(w: Dictionary, snap: Dictionary = {}) -> bool:
	credit_elapsed()  # Include any final fraction of a second before checking the limit.
	if care_block_reason(w, snap) != "":
		return false
	GameState.spend("cubes", BigNum.from_float(care_cost()))
	w["boost_left_s"] = float(care_cfg().get("boost_s", 300.0))
	GameState.inc_stat("care_packages")
	CradleMode.save_profile()
	return true
