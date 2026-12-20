extends Node
## O054 profiler. Boots the real game on a throwaway profile, then
##  1. prints the real workforce limits of this build;
##  2. "clone": the production SphereCrew (with counters, systems/opus/o054/counting_crew.gd)
##     on the live globe's grid, hubs and a copy of its cells, far records only, stepped at the
##     game's far step. For each crew size: tick time, target searches, cells tested,
##     invalidations, routes; then K robots finishing their hex on the same tick;
##  3. "live": robots added to the real crew round the start pad and the real frame loop
##     timed (crew tick and whole frame).
##
##   godot --headless --path . res://tools/opus/o054/scale.tscn -- --fresh --orbit --no-intro \
##       --no-steam --save-dir=o054_X [--o054-clone] [--o054-live] [--o054-sizes=1,8,32] \
##       [--o054-fix] [--o054-sparse] [--o054-out=FILE]
## Timings are main-thread wall time on a headless build: compare runs on one machine only.

const CountingCrew := preload("res://systems/opus/o054/counting_crew.gd")
const FastCrew := preload("res://systems/opus/o054/fast_search_crew.gd")
const MIX: Array = ["scoopie", "scoopie", "scoopie", "haulbug"]
const WARM_S := 20.0
const MEASURE_TICKS := 160  # 40 game seconds at far_every 0.25
const BURSTS: Array = [1, 8, 32, 64]

var live: SphereCrew
var lines: PackedStringArray = []
var _frame_us: Array[int] = []
var _crew_us: Array[int] = []
var _last_us := 0
var _recording := false
var _drive := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _recording and _last_us > 0:
		_frame_us.append(now - _last_us)
	_last_us = now
	if _drive and live != null:
		var t0 := Time.get_ticks_usec()
		live.tick(delta)
		if _recording:
			_crew_us.append(Time.get_ticks_usec() - t0)


func _say(text: String) -> void:
	print("[o054] " + text)
	lines.append(text)


static func stat(v: Array) -> Dictionary:
	if v.is_empty():
		return {"n": 0, "median": 0, "p99": 0, "max": 0, "sum": 0}
	var s := v.duplicate()
	s.sort()
	var total := 0
	for x: int in s:
		total += x
	return {"n": s.size(), "median": s[s.size() / 2], "p99": s[mini(s.size() - 1, int(ceil(s.size() * 0.99)) - 1)], "max": s[-1], "sum": total}


static func arg(key: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.split("=", true, 1)[1]
	return fallback


static func flag(key: String) -> bool:
	return OS.get_cmdline_user_args().has("--" + key)


func _find_crew() -> bool:
	for n: Node in get_tree().root.find_children("*", "SphereCrew", true, false):
		if n.get_script() == CountingCrew or n.get_script() == FastCrew:
			continue
		live = n as SphereCrew
		return live.cells != null and live.grid != null and live.hub_cell >= 0
	return false


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while not _find_crew() or Loader.active:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 240000:
			_say("FAIL no crew after 240 s")
			get_tree().quit(2)
			return
	for i: int in 120:
		await get_tree().process_frame
	_say("boot %.1f s, sha %s" % [(Time.get_ticks_msec() - t0) / 1000.0, arg("o054-sha", "?")])
	_facts()
	if flag("o054-clone"):
		await _clone_sweep()
	if flag("o054-live"):
		await _live_sweep()
	var out := arg("o054-out", "")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	_say("DONE")
	get_tree().quit(0)


func _cap() -> int:
	return BotFabricator.cap_for_cells(live.grid.cell_count())


func _facts() -> void:
	var g := live.grid
	var levels := []
	for lv: int in range(1, 6):
		levels.append(Fleet.crew_cap_at(lv))
	var land := 0
	for i: int in live.cells.n:
		if live.cells.state[i] != 5:
			land += 1
	_say("facts cells=%d land=%d hubs=%d hub_cell=%d rings=%d region_m=%.1f max_near=%d far_every=%.2f fabricator_cap=%d bay_cap_per_role_by_level=%s planet=%s" % [
		g.cell_count(), land, live.hubs.size(), live.hub_cell, live.rings, live.region_m(), live.max_near, live.far_every, _cap(), str(levels), live.planet_id])
	var region := 0
	for c: int in g.cells_around(live.hub_cell, live.rings):
		region += 1
	_say("facts home region cells=%d dirty_in_region=%d crossing=%s" % [region, _dirty_near(live.cells, live.hub_cell, live.rings), str(live.crossing != null)])


func _dirty_near(cells: SphereCells, hub: int, rings: int) -> int:
	var k := 0
	for c: int in live.grid.cells_around(hub, rings):
		if cells.is_dirty(c):
			k += 1
	return k


# --- Clone: production crew on the real globe, counted -------------------------------------

func _copy_cells() -> SphereCells:
	var src := live.cells
	var c := SphereCells.new(src.n)
	c.junk = src.junk.duplicate()
	c.state = src.state.duplicate()
	c.biome = src.biome.duplicate()
	c.flags = src.flags.duplicate()
	c.level = src.level.duplicate()
	return c


func _make_clone(n: int, density: float, fix: bool) -> SphereCrew:
	var crew: SphereCrew = FastCrew.new() if fix else CountingCrew.new()
	crew.visuals = false
	add_child(crew)
	crew.set_process(false)
	var cells := _copy_cells()
	crew.setup(live.grid, cells, null, live.surface, null, null, live.planet_id)
	crew.hub_cell = live.hub_cell
	crew.depot_cell = live.depot_cell
	crew.hubs = live.hubs.duplicate()
	crew.rings = live.rings
	crew.crossing = live.crossing
	crew.blocked = live.blocked.duplicate()
	if density < 1.0:
		_make_sparse(crew, density)
	seed(54054 + n)
	for i: int in n:
		var hub: int = crew.hubs[i % crew.hubs.size()]
		var around := live.grid.cells_around(hub, 1)
		crew.spawn(MIX[(i / crew.hubs.size()) % MIX.size()], 0, around[(i + 1) % around.size()], hub, "O54-%03d" % i)
	return crew


## Late game: each hub region clean except a `density` share of its dirty cells.
func _make_sparse(crew: SphereCrew, density: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5454
	# Everything a search can reach: the region disc and the survey rings past it.
	var reach := maxf(crew.region_m(), (SiteManager.REGION_RINGS + 0.5) * 17.35) + 20.0
	for hub: int in crew.hubs:
		for c: int in live.grid.cells_around(hub, maxi(crew.rings, SiteManager.REGION_RINGS) + 2):
			if crew.cells.state[c] == 0 and live.grid.distance_m(c, hub) < reach and rng.randf() > density:
				crew.cells.junk[c] = 0.0
				crew.cells.state[c] = 1


func _ticks(crew: SphereCrew, k: int) -> Dictionary:
	var cc = crew
	var tick_us: Array[int] = []
	var per_tick: Dictionary = {"searches": [], "wants": [], "invalidations": [], "routes": [], "search_us": [], "cleaned": []}
	var tot := {}
	for i: int in k:
		cc.reset_counts()
		var t0 := Time.get_ticks_usec()
		crew.tick(crew.far_every)
		tick_us.append(Time.get_ticks_usec() - t0)
		var c: Dictionary = cc.counts()
		for key: String in per_tick:
			(per_tick[key] as Array).append(int(c[key]))
		for key: String in c:
			tot[key] = int(tot.get(key, 0)) + int(c[key])
	var out := {"tick": stat(tick_us), "tot": tot}
	for key: String in per_tick:
		out[key] = stat(per_tick[key])
	return out


func _line(tag: String, n: int, r: Dictionary) -> String:
	var t: Dictionary = r.tick
	return "%s n=%d ticks=%d tick_us med=%d p99=%d max=%d | searches/tick med=%d max=%d | wants/tick med=%d max=%d | search_us/tick max=%d | inval tot=%d | routes tot=%d | cleaned tot=%d | totals %s" % [
		tag, n, t.n, t.median, t.p99, t.max, r.searches.median, r.searches.max, r.wants.median, r.wants.max, r.search_us.max,
		int(r.tot.get("invalidations", 0)), int(r.tot.get("routes", 0)), int(r.tot.get("cleaned", 0)), str(r.tot)]


func _clone_sweep() -> void:
	live.set_process(false)
	var sizes: Array = []
	for s: String in arg("o054-sizes", "1,4,8,16,32,48,96,192,%d" % _cap()).split(","):
		sizes.append(int(s))
	var scenarios: Array = []
	for s: String in arg("o054-density", "1").split(","):
		scenarios.append(float(s))
	var impls: Array = [false, true] if flag("o054-fix") else [false]
	for density: float in scenarios:
		for n: int in sizes:
			var hashes := []
			var order := impls.duplicate()
			if n % 2 == 1:
				order.reverse()  # alternate which build runs first
			for fix: bool in order:
				var crew := _make_clone(n, density, fix)
				var tag := "d%s-%s" % [str(density), "fix" if fix else "base"]
				for i: int in int(WARM_S / crew.far_every):
					crew.tick(crew.far_every)
				var r := _ticks(crew, MEASURE_TICKS)
				var h1: int = (crew as Object).call("state_hash")
				_say(_line("clone-" + tag, n, r) + " hash=%d" % h1)
				_say("modes %s %s" % [tag, str(_modes(crew))])
				await _bursts(crew, n, tag)
				var h2: int = (crew as Object).call("state_hash")
				_say("hash %s n=%d after_steady=%d after_bursts=%d" % [tag, n, h1, h2])
				hashes.append([h1, h2])
				crew.queue_free()
				await get_tree().process_frame
			if hashes.size() == 2:
				_say("SAME n=%d density=%s %s" % [n, str(density), str(hashes[0] == hashes[1])])
	live.set_process(true)


## K workers finish their hexes on the same far step. Measure that step and the next two.
func _bursts(crew: SphereCrew, n: int, tag: String) -> void:
	for want: int in BURSTS:
		if want > n:
			break
		var k := want
		var workers: Array[Dictionary] = []
		for u: Dictionary in crew.units:
			if u.mode == "work" and int(u.job) >= 0 and u.role == "clean":
				workers.append(u)
		if workers.size() < k:
			_say("%s burst n=%d k=%d: only %d working, using all" % [tag, n, want, workers.size()])
			k = workers.size()
			if k == 0:
				break
		for i: int in k:
			var c: int = int(workers[i].job)
			crew.cells.set_junk(c, 0.051)
			crew._left.erase(c)
		var r := _ticks(crew, 3)
		_say("burst-%s n=%d k=%d tick_us max=%d sum3=%d searches sum3=%d search_us=%d wants sum3=%d routes=%d route_us=%d cleaned=%d inval=%d" % [
			tag, n, k, r.tick.max, r.tick.sum, int(r.tot.searches), int(r.tot.search_us), int(r.tot.wants), int(r.tot.routes), int(r.tot.route_us), int(r.tot.cleaned), int(r.tot.invalidations)])
		for i: int in 8:
			crew.tick(crew.far_every)


func _modes(crew: SphereCrew) -> Dictionary:
	var out := {}
	for u: Dictionary in crew.units:
		var key := "%s/%s/%s" % [u.role, u.mode, str(u.get("idle", ""))]
		out[key] = int(out.get(key, 0)) + 1
	return out


# --- Live: the real crew in the real frame loop ---------------------------------------------

func _live_sweep() -> void:
	live.set_process(false)
	_drive = true
	var sizes: Array = []
	for s: String in arg("o054-live-sizes", "1,26,48,96,192,%d" % _cap()).split(","):
		sizes.append(int(s))
	var g := live.grid
	var start := live.hub_cell
	var around := g.cells_around(start, 2)
	var have := live.units.size()
	_say("live start robots=%d" % have)
	var k := 0
	for n: int in sizes:
		while live.units.size() < n:
			live.spawn(MIX[k % MIX.size()], 0, around[(k + 1) % around.size()], start, "O54L-%03d" % k)
			k += 1
		for i: int in 240:
			await get_tree().process_frame
		_frame_us.clear()
		_crew_us.clear()
		_recording = true
		for i: int in 600:
			await get_tree().process_frame
		_recording = false
		var f := stat(_frame_us)
		var c := stat(_crew_us)
		var busy := 0
		for u: Dictionary in live.units:
			if u.mode != "idle":
				busy += 1
		_say("live n=%d near=%d busy=%d frame_us med=%d p99=%d max=%d | crew_us med=%d p99=%d max=%d" % [
			live.units.size(), live.near_count(), busy, f.median, f.p99, f.max, c.median, c.p99, c.max])
	_drive = false
	live.set_process(true)
	await _fanout()
	if flag("o054-near"):
		await _near_bursts()


## What one far robot bite and one far completion cost in listeners (live cells signal).
func _fanout() -> void:
	var names := []
	for conn: Dictionary in live.cells.cell_changed.get_connections():
		var cb: Callable = conn["callable"]
		var o: Object = cb.get_object()
		names.append("%s.%s" % [(o.get_script().resource_path.get_file() if o != null and o.get_script() != null else str(o)), cb.get_method()])
	_say("cell_changed listeners=%d %s" % [names.size(), str(names)])
	var hcl := []
	for conn: Dictionary in live.cell_cleaned.get_connections():
		hcl.append((conn["callable"] as Callable).get_method())
	_say("crew cell_cleaned listeners=%d cell_worked listeners=%d EventBus.hex_cleaned listeners=%d" % [hcl.size(), live.cell_worked.get_connections().size(), EventBus.hex_cleaned.get_connections().size()])
	# Far dirty cells nobody claims: one bite each, then a finish each.
	var far: Array[int] = []
	for c: int in live.grid.cells_around(live.hub_cell, live.rings):
		if far.size() >= 64:
			break
		if live.cells.is_dirty(c) and not live.is_claimed(c) and (live.field == null or live.field.materialized[c] == 0) and live.cells.junk[c] > 0.5:
			far.append(c)
	var bite: Array[int] = []
	var finish: Array[int] = []
	for c: int in far:
		var t0 := Time.get_ticks_usec()
		live.work_cell(c, live.cells.junk[c] - 0.01)
		bite.append(Time.get_ticks_usec() - t0)
	for c: int in far:
		var t0 := Time.get_ticks_usec()
		live.work_cell(c, 0.0)
		finish.append(Time.get_ticks_usec() - t0)
	var b := stat(bite)
	var f := stat(finish)
	_say("far work_cell n=%d bite_us med=%d p99=%d max=%d | finish_us med=%d p99=%d max=%d" % [far.size(), b.median, b.p99, b.max, f.median, f.p99, f.max])
	for i: int in 30:
		await get_tree().process_frame


## K tiles with real pieces round Lumi finish in the same frame (F093's case on this base).
## "deferred" emulates F093's candidate for a tile going fully clean: the leftover rule is not
## asked inside reduce_to's loop (it answers "findable" there, which is what the deferred loop
## amounts to when the tile ends clean). Rule calls are counted through a wrapper.
var _rule_calls := 0


func _near_bursts() -> void:
	if live.field == null:
		_say("near: no field")
		return
	var real_rule: Callable = live.field.leftover_check
	var counted := func(p: int) -> bool:
		_rule_calls += 1
		return bool(real_rule.call(p)) if real_rule.is_valid() else true
	var deferred := func(_p: int) -> bool:
		_rule_calls += 1
		return true
	var used := {}
	for k: int in [1, 4, 8, 1, 4, 8]:
		for mode: String in (["shipped", "deferred"] if used.size() % 2 == 0 else ["deferred", "shipped"]):
			var picked: Array[int] = []
			for c: int in live.grid.cells_around(live.hub_cell, 14):
				if picked.size() >= k:
					break
				if not used.has(c) and live.field.materialized[c] == 1 and live.field.hex_clean[c] == 0 and live.cells.is_dirty(c) and not live.is_claimed(c):
					picked.append(c)
			if picked.size() < k:
				_say("near k=%d %s: only %d tiles with pieces left" % [k, mode, picked.size()])
				continue
			for c: int in picked:
				used[c] = true
			live.field.leftover_check = counted if mode == "shipped" else deferred
			_rule_calls = 0
			_frame_us.clear()
			_recording = true
			var t0 := Time.get_ticks_usec()
			for c: int in picked:
				live.work_cell(c, 0.0)
			var us := Time.get_ticks_usec() - t0
			live.field.leftover_check = real_rule
			var calls := _rule_calls
			for i: int in 30:
				await get_tree().process_frame
			_recording = false
			var fr := stat(_frame_us)
			_say("near burst %s k=%d write_us=%d per_tile=%d rule_calls=%d | next 30 frames med=%d max=%d" % [mode, k, us, us / k, calls, fr.median, fr.max])
