extends Node
## [VD31, issue #98] Three full Haul Bugs a few steps from three different scales at save time,
## then the same save loaded: the cubes balance on disk, every sale while the loading screen is up,
## and the balance on the first playable frame (the first frame after Loader.active goes false).
## Run at 1x and 4x (--time-scale). Planet 1 (Verdance) only.
##
## SIMULATED (probe only, no production change): the three Haul Bugs are spawned with
## SphereCrew.spawn beside the scale of the start hub and of the two nearest other hubs, and their
## cargo is set directly to a full load (carry = cap, the _find_haul rule). The crew's carry holds bale
## VALUES, not bale ids (a bale's id is gone once it is picked up), so each bale is tagged by its
## value: hauler k (1..3) carries bales worth 100*k + j cubes (j = 1..cap). A sale is then matched to
## its hauler by its value / Hub.trade_mult(). Loose crew bales (crew.bales: id, value) are logged
## separately; the garden stipend (HexLevels, stats.garden_stipend) separately; anything else that
## moves cubes is "other".
##
## save mode: --fresh ... --save-dir=NAME --vd31=save: sets the haulers up, saves in the same frame,
##   copies the slot to NAME/vd31_snapshot.save, then plays on (the no-reload control) and logs
##   when each load is sold.
## load mode: --orbit --no-intro --save-dir=NAME --vd31=load: copies the snapshot back over the slot
##   before the game starts, then watches from frame 0.
## Lines: [vd31] ...; exit 1 if a load is sold twice, a sale is not one of the three loads, or the
## balance does not add up (disk + sales + stipend + other == balance at the end).

const LETTERS: Array[String] = ["A", "B", "C"]
const WATCH_AFTER_S: float = 120.0  # game s to keep watching after the save / first playable frame

var mode: String = "save"
var ring: int = 2  # --vd31-ring=N: place each hauler N hex rings from its scale
var _track_t: float = 0.0
var gt: float = 0.0
var frame: int = 0
var so: Node
var crew: SphereCrew
var _cashed_last: float = -1.0
var _sig_sum: float = 0.0  # bale_cashed values since the last cubes change
var _stip_last: float = 0.0
var _cubes_last: float = -1.0
var _carry_last: Dictionary = {}  # name -> carry size
var _phase: String = "boot"
var _loader_seen: bool = false
var _playable_f: int = -1
var _playable_gt: float = -1.0
var _done_at: float = -1.0
var _set_up: bool = false
var _settle: float = 0.0
var _sales: Array = []  # {f, gt, ms, phase, value, who}
var _stipend: float = 0.0
var _other: Array = []
var _disk: Dictionary = {}  # cubes, cashed, haulers {name: sum}, bales
var _trade: float = 1.0
var _loads: Dictionary = {}  # name -> {sum, n, hub, scale_m}
var _fail: Array[String] = []
var _t0_ms: int = 0
var _first_cubes: float = -1.0  # balance once the save is in GameState


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000  # before the game's nodes: a frame's changes are seen the same frame by the next pass
	_t0_ms = Time.get_ticks_msec()


func pre() -> void:
	for a: String in OS.get_cmdline_user_args():  # DevHooks has not read the args yet at _initialize
		if a.begins_with("--vd31="):
			mode = a.get_slice("=", 1)
		if a.begins_with("--vd31-ring="):
			ring = int(a.get_slice("=", 1))
	print("[vd31] mode %s, time scale %.1f, save dir %s" % [mode, Engine.time_scale, SaveManager.save_dir()])
	if mode != "load":
		return
	var snap: String = SaveManager.save_dir().path_join("vd31_snapshot.save")
	if not FileAccess.file_exists(snap):
		_fail.append("no snapshot %s (run --vd31=save first)" % snap)
		print("[vd31] FAIL no snapshot")
		return
	DirAccess.copy_absolute(snap, SaveManager.slot_path())
	for ext: String in [".tmp", ".bak"]:
		if FileAccess.file_exists(SaveManager.slot_path() + ext):
			DirAccess.remove_absolute(SaveManager.slot_path() + ext)
	_disk = _read_disk(SaveManager.slot_path())
	print("[vd31] disk: cubes %.2f, crew cashed %.2f, haulers %s, loose crew bales %s" % [
		float(_disk["cubes"]), float(_disk["cashed"]), str(_disk["haulers"]), str(_disk["bales"])])


static func _read_disk(path: String) -> Dictionary:
	var d: Dictionary = SaveManager.read_save(path)
	var out: Dictionary = {"cubes": -1.0, "cashed": 0.0, "haulers": {}, "bales": [], "stipend": 0.0}
	if d.is_empty():
		return out
	out["cubes"] = BigNum.from_serialized((d.get("currencies", {}) as Dictionary).get("cubes", 0)).to_float()
	out["stipend"] = float((d.get("stats", {}) as Dictionary).get("garden_stipend", 0.0))
	var rd: Dictionary = (d.get("orbit", {}) as Dictionary).get("robots", {})
	out["cashed"] = float(rd.get("cashed", 0.0))
	for r: Dictionary in rd.get("robots", []):
		if str(r.get("name", "")).begins_with("VD31-"):
			var s: float = 0.0
			for v: Variant in r.get("carry", []):
				s += float(v)
			out["haulers"][str(r["name"])] = {"n": (r.get("carry", []) as Array).size(), "sum": s, "hub": int(r.get("hub", -1))}
	for b: Dictionary in rd.get("bales", []):
		(out["bales"] as Array).append(float(b.get("value", 0.0)))
	return out


func _find_so() -> Node:
	var sc: Node = get_tree().current_scene
	if sc != null and sc is SliceOrbit:
		return sc
	if sc != null:
		for n: Node in sc.find_children("*", "SliceOrbit", true, false):
			return n
	return null


func _process(delta: float) -> void:
	frame += 1
	gt += delta
	if so == null or not is_instance_valid(so):
		so = _find_so()
	var loader: bool = Loader.active
	if loader:
		_loader_seen = true
	var c2: SphereCrew = null
	if so != null and so.get("crews") != null:
		c2 = (so.get("crews") as Object).get("crew") as SphereCrew
	if c2 != null and c2 != crew:
		crew = c2
		_cashed_last = crew.cashed
		print("[vd31] f%d %.2f gs %d ms: crew up (loader %s), crew cashed %.2f, robots %d" % [frame, gt, _ms(), str(loader), crew.cashed, crew.units.size()])
		crew.bale_cashed.connect(_on_cash)
	var building: bool = so == null or so.get("w") == null or bool((so.get("w") as Object).get("building"))
	# Phase
	var ph: String = "loader" if loader else ("build" if building else "play")
	if ph == "play" and _playable_f < 0 and (mode == "save" or _loader_seen):
		_playable_f = frame
		_playable_gt = gt
		print("[vd31] f%d %.2f gs %d ms: FIRST PLAYABLE FRAME, cubes %.2f" % [frame, gt, _ms(), _cubes()])
	if ph != _phase:
		print("[vd31] f%d %.2f gs %d ms: phase %s -> %s, cubes %.2f" % [frame, gt, _ms(), _phase, ph, _cubes()])
		_phase = ph
	_watch_money()
	_watch_haulers()
	_track_t += delta
	if _track_t >= 2.0 and crew != null and (_playable_f < 0 or gt < _playable_gt + 40.0):
		_track_t = 0.0
		_track()
	if mode == "save":
		_save_flow(delta)
	elif _playable_f >= 0 and _done_at < 0.0:
		_done_at = gt + WATCH_AFTER_S
	if _done_at > 0.0 and gt >= _done_at:
		_finish()


func _ms() -> int:
	return Time.get_ticks_msec() - _t0_ms


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _on_cash(value: float) -> void:
	var who: String = _match(value)
	_sig_sum += value * 1.0
	_sales.append({"f": frame, "gt": gt, "ms": _ms(), "phase": _phase, "value": value, "who": who,
		"playable": _playable_f >= 0})
	print("[vd31] f%d %.2f gs %d ms: SALE %.2f cubes (%s) during %s%s" % [frame, gt, _ms(), value, who, _phase,
		" BEFORE the first playable frame" if _playable_f < 0 else ""])


## Which load a sale is: value / trade_mult against each hauler's load (whole, or a part of it).
func _match(value: float) -> String:
	var raw: float = value / maxf(Hub.trade_mult(), 1e-9)
	for nm: String in _loads:
		if absf(float(_loads[nm]["sum"]) - raw) < 0.01:
			return nm + " full load"
	for nm: String in _loads:
		if raw > 0.0 and raw < float(_loads[nm]["sum"]) and int(roundi(raw)) / 100 == int(_loads[nm]["k"]):
			return nm + " part load"
	return "unmatched (raw %.2f)" % raw


func _watch_money() -> void:
	var c: float = _cubes()
	var stip: float = float(GameState.stats.get("garden_stipend", 0.0))
	if _cubes_last < 0.0:
		_cubes_last = c
		_stip_last = stip
		return
	if is_equal_approx(c, _cubes_last):
		_stip_last = stip
		return
	var d: float = c - _cubes_last
	var sold: float = _sig_sum
	_sig_sum = 0.0
	var st: float = stip - _stip_last
	_stip_last = stip
	_stipend += st
	var rest: float = d - sold - st
	if mode == "load" and _first_cubes < 0.0 and absf(c - float(_disk.get("cubes", -1.0))) < 0.01:
		_first_cubes = c
		print("[vd31] f%d %.2f gs %d ms: the save's balance is in GameState (%.2f; was %.2f), phase %s" % [frame, gt, _ms(), c, _cubes_last, _phase])
		_cubes_last = c
		_sig_sum = 0.0
		return
	if absf(rest) > 0.01:
		_other.append({"f": frame, "phase": _phase, "d": rest})
	print("[vd31] f%d %.2f gs %d ms: cubes %.2f -> %.2f (%+.2f: crew sales %+.2f, stipend %+.0f, other %+.2f) phase %s" % [
		frame, gt, _ms(), _cubes_last, c, d, sold, st, rest, _phase])
	_cubes_last = c


func _watch_haulers() -> void:
	if crew == null:
		return
	for u: Dictionary in crew.units:
		var nm: String = str(u["name"])
		if not nm.begins_with("VD31-"):
			continue
		var n: int = (u["carry"] as Array).size()
		if not _carry_last.has(nm):
			_carry_last[nm] = n
			if mode == "load" and not _loads.has(nm):
				var s: float = 0.0
				for v: Variant in u["carry"]:
					s += float(v)
				_loads[nm] = {"sum": s, "n": n, "hub": int(u["hub"]), "k": LETTERS.find(nm.substr(5)) + 1}
			print("[vd31] f%d %.2f gs: %s back in the crew, carry %d, mode %s, near %s, phase %s" % [frame, gt, nm, n, str(u["mode"]), str(u["bot"] != null), _phase])
		elif int(_carry_last[nm]) != n:
			print("[vd31] f%d %.2f gs %d ms: %s carry %d -> %d (mode %s, drop '%s') phase %s" % [frame, gt, _ms(), nm, int(_carry_last[nm]), n, str(u["mode"]), str(u.get("drop", "")), _phase])
			_carry_last[nm] = n


## Where each hauler is: metres from its scale, mode, near or far, carry.
func _track() -> void:
	var parts: Array[String] = []
	for u: Dictionary in crew.units:
		if str(u["name"]).begins_with("VD31-"):
			var here: Vector3 = crew.unit_dir(u)
			var to: Vector3 = crew.drop_dir(int(u["hub"]))
			parts.append("%s %.1f m %s %s carry %d" % [str(u["name"]).substr(5), here.angle_to(to) * crew.surface.radius, str(u["mode"]), "near" if u["bot"] != null else "far", (u["carry"] as Array).size()])
	if not parts.is_empty():
		print("[vd31] f%d %.2f gs %d ms %s: %s" % [frame, gt, _ms(), _phase, "; ".join(parts)])


# --- save mode ---------------------------------------------------------------------------------

func _save_flow(delta: float) -> void:
	if _set_up or crew == null or _phase != "play":
		return
	_settle += delta
	if _settle < 3.0:
		return
	_set_up = true
	_trade = Hub.trade_mult()
	var hubs: Array[int] = [crew.hub_cell]
	var others: Array = []
	for h: int in crew.hubs:
		if h != crew.hub_cell:
			others.append([crew.grid.distance_m(crew.hub_cell, h), h])
	others.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for o: Array in others:
		if hubs.size() >= 3:
			break
		hubs.append(int(o[1]))
	print("[vd31] hubs %s (of %d), trade_mult %.4f, cubes %.2f, crew bales %d" % [str(hubs), crew.hubs.size(), _trade, _cubes(), crew.bales.size()])
	var tier: int = int(GameState.flags.get("tier_haulbug", 0))
	var cap: int = maxi(1, int(Economy.robot_stat("haulbug", "carry", tier) * SphereRobotKinds.load_mult("haulbug", tier)))
	for k: int in hubs.size():
		var h: int = hubs[k]
		var dep: int = crew.depot_of(h)
		var land: Dictionary = crew.haul_land(h)
		var best: int = -1
		var best_d: float = -1.0
		for c: int in crew.grid.cells_around(dep, ring):
			if c == dep or crew.cells.state[c] == 5 or crew.blocked.has(c) or not land.has(crew.land_cell(c)):
				continue
			var dm: float = crew.grid.distance_m(c, dep)
			if dm > best_d:
				best_d = dm
				best = c
		if best < 0:
			best = dep
			best_d = 0.0
		var nm: String = "VD31-" + LETTERS[k]
		var u: Dictionary = crew.spawn("haulbug", tier, best, h, nm)
		var carry: Array = []
		var s: float = 0.0
		for j: int in cap:
			carry.append(float(100 * (k + 1) + j + 1))
			s += float(100 * (k + 1) + j + 1)
		u["carry"] = carry
		if u["bot"] != null:
			SphereBales.dress_cargo(u["bot"], cap)
		_loads[nm] = {"sum": s, "n": cap, "hub": h, "k": k + 1}
		print("[vd31] %s: hub %d (%s), scale cell %d, placed at cell %d, %.1f m from the scale, %.0f m from home, carry %d bales worth %.0f (sells for %.2f), near %s" % [
			nm, h, "home" if h == crew.hub_cell else "far", dep, best, best_d, crew.grid.distance_m(crew.hub_cell, h), cap, s, s * _trade, str(u["bot"] != null)])
	var ok: bool = SaveManager.save_game()
	SaveManager.finish_write()
	var snap: String = SaveManager.save_dir().path_join("vd31_snapshot.save")
	DirAccess.copy_absolute(SaveManager.slot_path(), snap)
	_disk = _read_disk(snap)
	print("[vd31] SAVED (%s) at f%d %.2f gs: live cubes %.2f, disk cubes %.2f, crew cashed %.2f, haulers on disk %s, loose crew bales %s, stipend %.0f" % [
		"ok" if ok else "FAILED", frame, gt, _cubes(), float(_disk["cubes"]), float(_disk["cashed"]), str(_disk["haulers"]), str(_disk["bales"]), float(_disk["stipend"])])
	if not ok:
		_fail.append("save failed")
	_cubes_last = _cubes()
	_done_at = gt + WATCH_AFTER_S


func _finish() -> void:
	_done_at = -1.0
	var tag: String = "control (no reload)" if mode == "save" else "load"
	var by_who: Dictionary = {}
	var before_play: float = 0.0
	var n_before: int = 0
	var total: float = 0.0
	for s: Dictionary in _sales:
		by_who[str(s["who"])] = int(by_who.get(str(s["who"]), 0)) + 1
		total += float(s["value"])
		if not bool(s["playable"]):
			before_play += float(s["value"])
			n_before += 1
		if str(s["who"]).begins_with("unmatched"):
			_fail.append("sale %.2f matches no load" % float(s["value"]))
	for w: String in by_who:
		if w.ends_with("full load") and int(by_who[w]) > 1:
			_fail.append("%s sold %d times" % [w, int(by_who[w])])
	var other: float = 0.0
	for o: Dictionary in _other:
		other += float(o["d"])
	var base: float = float(_disk.get("cubes", 0.0)) if mode == "load" else _cubes_last  # see below
	var cubes: float = _cubes()
	var expect: float = 0.0
	for nm: String in _loads:
		expect += float(_loads[nm]["sum"]) * Hub.trade_mult()
	print("[vd31] SUMMARY %s at %.1fx: disk cubes %.2f, first playable frame f%d (%.2f gs), sales %d worth %.2f (%d worth %.2f before the first playable frame), by load %s, three loads at trade_mult %.4f = %.2f, stipend %.0f, other %.2f, cubes now %.2f" % [
		tag, Engine.time_scale, float(_disk.get("cubes", -1.0)), _playable_f, _playable_gt, _sales.size(), total, n_before, before_play,
		str(by_who), Hub.trade_mult(), expect, _stipend, other, cubes])
	if mode == "load":
		var sum: float = float(_disk["cubes"]) + total + _stipend + other
		print("[vd31] balance: disk %.2f + sales %.2f + stipend %.0f + other %.2f = %.2f, live %.2f (diff %.2f)" % [float(_disk["cubes"]), total, _stipend, other, sum, cubes, cubes - sum])
		if absf(cubes - sum) > 0.5:
			_fail.append("balance off by %.2f" % (cubes - sum))
	for f: String in _fail:
		print("[vd31] FAULT %s" % f)
	print("[vd31] %s" % ("PASS" if _fail.is_empty() else "FAIL"))
	get_tree().quit(0 if _fail.is_empty() else 1)
