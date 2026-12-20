extends Node
## [O208] Frame cost of painted clean zones finishing back to back on a staffed planet, bisected
## by phase. The real crew of the loaded globe (SphereCrew) with robots added (O054's live rig),
## painted with the production brush call (set_zone_cell), cells finished with the production
## write (work_cell(c, 0.0), as a robot's last bite). The probe drives crew.tick itself to time it.
## Patches are 7-cell hexes (a cell and its ring) of dirty land with no materialized pieces (the
## near-piece cost is O054/F093's subject), disjoint and not touching.
## Schedules: same frame (all P finish together), back to back (one per frame), one per second.
## Bisect: the same events with the crew's phases called and timed one by one (prune_zones,
## _assign_zones, then tick), and a control with the same cells finished with no paint.
##   godot --headless --path . res://tools/opus/o208/zones.tscn -- --fresh --orbit --no-intro \
##       --no-steam --save-dir=o208_X [--o208-cfg=home98|spread331|home33] [--o208-p=8] [--o208-count=0]

const MIX: Array = ["scoopie", "scoopie", "scoopie", "haulbug"]

var live: SphereCrew
var lines: PackedStringArray = []
var _finished := 0
var _cleaned := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _say(t: String) -> void:
	print("[o208] " + t)
	lines.append(t)


static func arg(key: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.split("=", true, 1)[1]
	return fallback


static func stat(v: Array) -> Dictionary:
	if v.is_empty():
		return {"n": 0, "median": 0, "p99": 0, "max": 0, "sum": 0}
	var s := v.duplicate()
	s.sort()
	var tot := 0
	for x: int in s:
		tot += x
	return {"n": s.size(), "median": s[s.size() / 2], "p99": s[mini(s.size() - 1, int(ceil(s.size() * 0.99)) - 1)], "max": s[-1], "sum": tot}


func _find_crew() -> bool:
	for n: Node in get_tree().root.find_children("*", "SphereCrew", true, false):
		live = n as SphereCrew
		return live.cells != null and live.grid != null and live.hub_cell >= 0
	return false


func _tick(delta: float = 1.0 / 60.0) -> int:
	await get_tree().process_frame
	var t := Time.get_ticks_usec()
	live.tick(delta)
	return Time.get_ticks_usec() - t


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while not _find_crew() or Loader.active:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 240000:
			_say("FAIL no crew")
			get_tree().quit(2)
			return
	for i: int in 120:
		await get_tree().process_frame
	live.set_process(false)
	live.area_finished.connect(func(_n: int) -> void: _finished += 1)
	live.cell_cleaned.connect(func(_c: int) -> void: _cleaned += 1)
	seed(int(arg("o208-seed", "208")))
	var cfg := arg("o208-cfg", "home98")
	_staff(cfg)
	for i: int in 240:
		await _tick()
	var p := int(arg("o208-p", "8"))
	var count := int(arg("o208-count", "0"))
	if count > 0:
		live.set_zone_count("clean", count)
	var patches := _pick_patches(p * 6)  # three schedules x (paint + control) use disjoint patches
	_say("boot %.1f s cfg=%s units=%d near=%d hubs=%d region_m=%.0f zone_count=%d patches found %d (need %d)" % [(Time.get_ticks_msec() - t0) / 1000.0, cfg, live.units.size(), live.near_count(), live.hubs.size(), live.region_m(), count, patches.size(), p * 6])
	if patches.size() < p * 6:
		p = patches.size() / 6
	var reps := int(arg("o208-reps", "1"))
	for r: int in reps:
		var k := 0
		if r > 0:
			patches = _pick_patches(p * 6)
			if patches.size() < p * 6:
				_say("rep %d: only %d patches left, stopping" % [r, patches.size()])
				break
		for sched: String in ["same_frame", "back_to_back", "per_second"]:
			var set_a: Array = patches.slice(k, k + p)
			var set_b: Array = patches.slice(k + p, k + 2 * p)
			k += 2 * p
			await _scenario(sched, set_a, true, false)
			await _scenario(sched + "/control", set_b, false, false)
		# Bisect on fresh patches for the same-frame burst (the worst case) and back-to-back.
		var more := _pick_patches(p * 2)
		if more.size() >= 2 * p:
			await _scenario("same_frame/bisect", more.slice(0, p), true, true)
			await _scenario("back_to_back/bisect", more.slice(p, 2 * p), true, true)
	var out := arg("o208-out", "")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	_say("DONE")
	get_tree().quit(0)


func _staff(cfg: String) -> void:
	var hubs: Array = [live.hub_cell]
	var per_hub: Array = []
	match cfg:
		"home33":
			per_hub = [33]
		"home98":
			per_hub = [98]
		"spread331":
			hubs = []
			for h: Variant in live.hubs:
				hubs.append(int(h))
			if not hubs.has(live.hub_cell):
				hubs.push_front(live.hub_cell)
			per_hub = []
			for i: int in hubs.size():
				per_hub.append(331 / hubs.size() + (1 if i < 331 % hubs.size() else 0))
	var n := 0
	for i: int in mini(hubs.size(), per_hub.size()):
		var h := int(hubs[i])
		var around := live.grid.cells_around(h, 2)
		for j: int in int(per_hub[i]):
			live.spawn(MIX[n % MIX.size()], 0, around[(j + 1) % around.size()], h, "O208-%03d" % n)
			n += 1


## Disjoint 7-cell patches round the home hub, at 100 m .. region - 40 m, all dirty land with no
## materialized pieces, unclaimed and unpainted; patches do not touch each other.
func _pick_patches(n: int) -> Array:
	var g := live.grid
	var cs := live.cells
	var out: Array = []
	var used: Dictionary = {}
	var cands: Array = []
	for c: int in g.cells_around(live.hub_cell, 40):
		var d := g.distance_m(c, live.hub_cell)
		if d > 100.0 and d < live.region_m() - 40.0:
			cands.append(c)
	cands.shuffle()
	for c: int in cands:
		if out.size() >= n:
			break
		var patch: Array = [c]
		patch.append_array(Array(g.neighbors(c)))
		var ok := true
		for x: int in patch:
			if used.has(x) or cs.state[x] != 0 or not cs.is_dirty(x) or live.is_claimed(x) \
					or (live.field != null and live.field.materialized[x] != 0) or (live.zones.get("clean", {}) as Dictionary).has(x):
				ok = false
				break
		if not ok:
			continue
		out.append(patch)
		for x: int in patch:
			used[x] = true
			for y: int in g.neighbors(x):
				used[y] = true
	return out


func _scenario(tag: String, patches: Array, paint: bool, bisect: bool) -> void:
	if patches.is_empty():
		return
	if paint:
		for pa: Array in patches:
			for c: int in pa:
				live.set_zone_cell("clean", c, true)
	for i: int in 120:
		await _tick()
	var f0 := _finished
	var c0 := _cleaned
	var ticks: Array = []
	var prune: Array = []
	var assign: Array = []
	var rest: Array = []
	var finish_us: Array = []
	var sweep_max := 0
	var events: Array = []  # frame index of each finish
	var gap := 1
	match tag.get_slice("/", 0):
		"same_frame":
			for i: int in patches.size():
				events.append(0)
		"back_to_back":
			for i: int in patches.size():
				events.append(i)
		"per_second":
			for i: int in patches.size():
				events.append(i * 60)
	var frames: int = int(events[-1]) + 180
	var prof0 := _prof()
	var spike_prof: Dictionary = {}
	var spike_us := -1
	for f: int in frames:
		var tf := Time.get_ticks_usec()
		for i: int in patches.size():
			if int(events[i]) == f:
				for c: int in patches[i]:
					if live.cells.is_dirty(c):
						live.work_cell(c, 0.0)
		var wf := Time.get_ticks_usec() - tf
		if wf > 0 and events.has(f):
			finish_us.append(wf)
		await get_tree().process_frame
		if bisect and events.has(f):
			var t := Time.get_ticks_usec()
			live.prune_zones()
			prune.append(Time.get_ticks_usec() - t)
			t = Time.get_ticks_usec()
			live._assign_zones()
			assign.append(Time.get_ticks_usec() - t)
			t = Time.get_ticks_usec()
			live.tick(1.0 / 60.0)
			rest.append(Time.get_ticks_usec() - t)
			ticks.append(prune[-1] + assign[-1] + rest[-1])
		else:
			var pf := _prof()
			var t2 := Time.get_ticks_usec()
			live.tick(1.0 / 60.0)
			ticks.append(Time.get_ticks_usec() - t2)
			if ticks[-1] > spike_us:
				spike_us = ticks[-1]
				spike_prof = _prof_delta(pf, _prof())
		var sw := 0
		for u: Dictionary in live.units:
			if u.has("sweep_near"):
				sw += 1
		sweep_max = maxi(sweep_max, sw)
	var s := stat(ticks)
	var big := 0
	for x: int in ticks:
		if x > 8000:
			big += 1
	_say("%-22s P=%d paint=%s | crew tick us med %d p99 %d max %d sum %d over %d frames, >8ms %d | finish writes us %s | area_finished %d cell_cleaned %d sweep_near max %d | zone cells left %d" % [
		tag, patches.size(), str(paint), s.median, s.p99, s.max, s.sum, s.n, big, str(stat(finish_us)), _finished - f0, _cleaned - c0, sweep_max,
		(live.zones.get("clean", {}) as Dictionary).size()])
	if not spike_prof.is_empty():
		_say("%-22s worst frame %d us, inside it (calls, inclusive us): %s" % [tag, spike_us, str(spike_prof)])
		_say("%-22s whole window (calls, inclusive us): %s" % [tag, str(_prof_delta(prof0, _prof()))])
	if bisect:
		_say("%-22s bisect per finish event: prune_zones %s | _assign_zones %s | rest of tick %s" % [tag, str(stat(prune)), str(stat(assign)), str(stat(rest))])
	live.clear_zone("clean")
	for u: Dictionary in live.units:
		live._leave_patch(u)  # the next scenario starts with no robot sweeping beside a patch
	for i: int in 60:
		await _tick()


## Counters of an instrumented disposable copy of sphere_crew.gd (tools in /tmp, never committed);
## empty on the production script.
func _prof() -> Dictionary:
	var d: Variant = (SphereCrew as Script).get("o208_prof")
	return (d as Dictionary).duplicate(true) if d is Dictionary else {}


func _prof_delta(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: String in b:
		var e0: Array = a.get(k, [0, 0])
		var e1: Array = b[k]
		if int(e1[0]) - int(e0[0]) > 0:
			out[k] = [int(e1[0]) - int(e0[0]), int(e1[1]) - int(e0[1])]
	return out
