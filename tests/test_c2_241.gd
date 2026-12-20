extends GutTest
## [C241-C245] Streaming pressure lab (Claude 2). Production SphereStreamer under an
## instrumented probe (tools/claude2/c241) against the budgeted cancellation prototype
## (systems/claude2/c241). Nothing here touches saves, Steam or the network.
##
## Defects of the pinned base are pinned as "reproduces" so this file passes at the base. Run with
## C2_241_BASE_FIXED=1 after the proposed streamer diff (docs/claude2/C241.md) is applied: the same
## tests then demand the defect is gone. C2_241_FULL=1 runs the larger sweeps.

const Lab := preload("res://tools/claude2/c241/lab.gd")
const ProbeJob := preload("res://tools/claude2/c241/probe_job.gd")
const FRAMES := 9  # frames per wants poll: update_every 0.15 s at 60 fps
const SYM: Array[String] = ["0", "1", "2", "X", "c", "r", "f"]
const ACTS: Array[String] = ["N", "F", "S", "A", "M", "R"]

var w: Dictionary
var home: Vector3
var R: float
var fixed: bool = OS.get_environment("C2_241_BASE_FIXED") == "1"
var full: bool = OS.get_environment("C2_241_FULL") == "1"
var _made: Array = []
var _view_dir: Vector3
var _no_settle: int = 0


func before_all() -> void:
	w = Lab.world(7, 97)
	home = Lab.home_dir(w)
	R = (w["grid"] as SphereGrid).radius_m
	gut.p("C2_241 base_fixed=%s full=%s cores=%d R=%.1f chunks=%d" % [str(fixed), str(full), OS.get_processor_count(), R, (w["grid"] as SphereGrid).chunk_count()])


func after_each() -> void:
	for s: Node in _made:
		if is_instance_valid(s):
			s.free()
	_made.clear()


func _mk(script: Script, quality: int = 1, fake: bool = true, gated: bool = true, world: Dictionary = {}) -> SphereStreamer:
	var s: SphereStreamer = Lab.streamer(self, w if world.is_empty() else world, quality, script, fake, gated)
	_made.append(s)
	return s


func _t(s: SphereStreamer) -> RefCounted:
	return s.get("tally")


## Gated jobs hold a pool thread until released. Before one streamer is driven, every other
## streamer of the test lets its in-flight jobs finish, or the pool (4 threads) can deadlock.
func _use(s: SphereStreamer) -> void:
	for o: Node in _made:
		if o != s and is_instance_valid(o):
			var t: RefCounted = o.get("tally")
			if bool(t.gated):
				t.release_due(o, true)


## Pins a base defect: reproduces at the pinned base, gone once the proposed diff is in.
func _pin(defect_count: int, what: String) -> void:
	if fixed:
		assert_eq(defect_count, 0, "fixed base: " + what)
	else:
		assert_gt(defect_count, 0, "pinned base reproduces: " + what)


# --- C241 ---------------------------------------------------------------------------------

func _orbit_run(s: SphereStreamer, near: float, far: float, period: int, step_m: float, polls: int) -> void:
	_use(s)
	var t: RefCounted = _t(s)
	Lab.clear_history(s, w, home)
	Lab.view(s, w, home, near)
	t.run_until_idle(s)
	t.reset()
	for i: int in polls:
		var alt: float = near if period == 0 or (i / period) % 2 == 0 else far
		Lab.view(s, w, Lab.orbit_dir(home, float(i) * step_m / R), alt)
		t.poll(s, FRAMES)


func test_c241_orbit_alternation() -> void:
	var t0: int = Time.get_ticks_msec()
	var prod: SphereStreamer = _mk(Lab.Probe)
	var proto: SphereStreamer = _mk(Lab.Budgeted)
	var hyst: SphereStreamer = _mk(Lab.Budgeted)
	hyst.set("shell_alt_hysteresis_m", 150.0)
	var polls: int = 96 if full else 48
	var runs: Array = []  # [near, far, period, step_m]
	for alt: float in [30.0, 400.0, 1400.0]:
		runs.append([alt, alt, 0, 20.0])
	for pair: Array in [[30.0, 400.0], [30.0, 1400.0], [400.0, 1400.0], [1400.0, 1600.0], [30.0, 1600.0]]:
		for period: int in [1, 2, 4, 8]:
			runs.append([pair[0], pair[1], period, 20.0])
		runs.append([pair[0], pair[1], 1, 0.0])
	var waste: Array[float] = [0.0, 0.0]
	var stale_prod: int = 0
	var stale_proto: int = 0
	var bad_final: int = 0
	for r: Array in runs:
		var line: String = "C241 near %4.0f far %4.0f period %d step %2.0f m" % r
		var k: int = 0
		for s: SphereStreamer in [prod, proto]:
			_orbit_run(s, r[0], r[1], r[2], r[3], polls)
			var t: RefCounted = _t(s)
			gut.p("%s | %s | %s" % [line, "prod " if k == 0 else "proto", t.row()])
			waste[k] += float(t.work_ms) - float(t.useful_ms)
			if k == 0:
				stale_prod += int(t.stale())
			else:
				stale_proto += int(t.stale())
			t.run_until_idle(s)
			var err: Array[String] = Lab.final_errors(s, w)
			if not err.is_empty():
				bad_final += 1
				gut.p("  final state: %s" % str(err.slice(0, 3)))
			k += 1
		if float(r[1]) == 1600.0 and float(r[0]) == 1400.0:
			_orbit_run(hyst, r[0], r[1], r[2], r[3], polls)
			gut.p("%s | proto+shell hysteresis 150 m | %s" % [line, _t(hyst).row()])
	gut.p("C241 total modelled waste ms: prod %.0f proto %.0f; stale shows: prod %d proto %d; runs %d x %d polls; %d ms" % [waste[0], waste[1], stale_prod, stale_proto, runs.size(), polls, Time.get_ticks_msec() - t0])
	assert_eq(bad_final, 0, "every run ends in a fixed point of desired()")
	assert_eq(stale_proto, 0, "prototype never shows an obsolete result")
	assert_lte(waste[1], waste[0] + 0.5, "prototype wastes no more modelled worker time overall")
	_pin(stale_prod, "obsolete LOD results are shown during near/far alternation")


# --- C242 ---------------------------------------------------------------------------------

func _want_bound(s: SphereStreamer, g: SphereGrid) -> int:
	var far: int = 0
	var coll: int = 0
	var n: int = g.chunk_count()
	var stride: int = maxi(1, n / 700)
	for c: int in range(0, n, stride):
		var d: Vector3 = g.chunk_center[c]
		far = maxi(far, g.chunks_within(d, s.far_m + s.hysteresis_m).size())
		coll = maxi(coll, g.chunks_within(d, s.collide_m + s.hysteresis_m * 0.5).size())
	return far + coll


func _antipode_run(s: SphereStreamer, alt: float, period: int, crossings: int) -> void:
	_use(s)
	var t: RefCounted = _t(s)
	Lab.clear_history(s, w, home)
	Lab.view(s, w, home, alt)
	t.run_until_idle(s)
	t.reset()
	for k: int in crossings:
		Lab.view(s, w, -home if k % 2 == 0 else home, alt)
		for p: int in period:
			t.poll(s, FRAMES)


func test_c242_antipode_queue_bound() -> void:
	var t0: int = Time.get_ticks_msec()
	var crossings: int = 40 if full else 16
	var cases: Array = [[1, 30.0], [1, 400.0], [1, 1400.0], [3, 1400.0]]  # [quality, altitude]
	for cs: Array in cases:
		var prod: SphereStreamer = _mk(Lab.Probe, cs[0])
		var proto: SphereStreamer = _mk(Lab.Budgeted, cs[0])
		var bound: int = _want_bound(prod, w["grid"])
		for period: int in [1, 3, 8]:
			var k: int = 0
			for s: SphereStreamer in [prod, proto]:
				_antipode_run(s, cs[1], period, crossings)
				var t: RefCounted = _t(s)
				gut.p("C242 quality %d alt %4.0f dwell %d polls | %s | %s | job KiB peak %.0f | bound %d" % [cs[0], cs[1], period, "prod " if k == 0 else "proto", t.row(), float(t.peak_job_bytes) / 1024.0, bound])
				assert_lte(int(t.peak_jobs), s.max_jobs, "jobs in flight never exceed max_jobs")
				assert_lte(int(t.peak_pending), bound, "queue never exceeds the wanted set bound")
				assert_lte(int(t.peak_loaded), bound, "shown chunks never exceed the wanted set bound")
				assert_lte(float(t.peak_job_bytes) / 1024.0, float(s.max_jobs) * 394.0 + 1.0, "in-flight results bounded by max_jobs x largest result")
				t.run_until_idle(s)
				assert_eq(Lab.final_errors(s, w).size(), 0, "ends in a fixed point")
				k += 1
		prod.free()
		proto.free()
	gut.p("C242 crossings per run %d; %d ms" % [crossings, Time.get_ticks_msec() - t0])


func test_c242_wanted_set_bound_all_presets() -> void:
	var t0: int = Time.get_ticks_msec()
	var worlds: Array = [[7, w]]
	if full:
		worlds.append([8, Lab.world(8, 0)])
	for wl: Array in worlds:
		var ww: Dictionary = wl[1]
		var g: SphereGrid = ww["grid"]
		var stride: int = maxi(1, g.chunk_count() / (700 if full else 160))
		for q: int in 4:
			var s: SphereStreamer = _mk(Lab.Probe, q, true, true, ww)
			var peak: int = 0
			var peak_alt: float = 0.0
			var n: int = 0
			for c: int in range(0, g.chunk_count(), stride):
				for alt: float in [2.0, 30.0, 139.0, 400.0, 1000.0, 1499.0]:
					Lab.view(s, ww, g.chunk_center[c], alt)
					var sz: int = s.desired().size()
					n += 1
					if sz > peak:
						peak = sz
						peak_alt = alt
			var bound: int = _want_bound(s, g)
			gut.p("C242 level %d R %.0f quality %d far_m %.0f: largest wanted set %d chunks (alt %.0f, n %d views), bound %d of %d chunks" % [wl[0], g.radius_m, q, s.far_m, peak, peak_alt, n, bound, g.chunk_count()])
			assert_lte(peak, bound, "wanted set within the cap bound")
			s.free()
	gut.p("C242 wanted-set sweep %d ms" % (Time.get_ticks_msec() - t0))


func test_c242_native_queue_memory() -> void:
	# Native evidence: real builds on the real pool, wall-clock frames.
	var s: SphereStreamer = _mk(Lab.Probe, 1, false, false)
	var t: RefCounted = _t(s)
	Lab.view(s, w, home, 1400.0)
	var t0: int = Time.get_ticks_usec()
	s._update_wants()
	var wanted: int = s._want.size()
	while not s._pending.is_empty() or not s._jobs.is_empty():
		t.track(s)
		s._pump(s.apply_per_frame)
		OS.delay_usec(500)
	t.track(s)
	var wall: int = Time.get_ticks_usec() - t0
	gut.p("C242 native cold load alt 1400: %d chunks, wall %.0f ms, worker build %.0f ms (parallelism %.2f), apply %.0f ms, peak pending %d jobs %d in-flight result KiB %.0f" % [
		wanted, wall / 1000.0, float(t.built_us) / 1000.0, float(t.built_us) / float(wall), float(t.apply_us) / 1000.0, int(t.peak_pending), int(t.peak_jobs), float(t.peak_job_bytes) / 1024.0])
	t.reset()
	var ms: Array = []
	for k: int in 8:
		Lab.view(s, w, -home if k % 2 == 0 else home, 1400.0)
		for f: int in 18:
			var f0: int = Time.get_ticks_usec()
			if f % FRAMES == 0:
				s._update_wants()
			t.track(s)
			s._pump(s.apply_per_frame)
			t.track(s)
			var used: int = Time.get_ticks_usec() - f0
			ms.append(used / 1000.0)
			OS.delay_usec(maxi(0, 16600 - used))
	gut.p("C242 native 8 antipode crossings (0.3 s dwell): %s | main thread ms per frame: %s | in-flight result KiB peak %.0f" % [t.row(), Lab.summary(ms), float(t.peak_job_bytes) / 1024.0])
	assert_lte(int(t.peak_jobs), s.max_jobs)
	assert_lte(float(t.peak_job_bytes) / 1024.0, float(s.max_jobs) * 400.0)


# --- C243 ---------------------------------------------------------------------------------

func _reset_script(s: SphereStreamer) -> void:
	var t: RefCounted = _t(s)
	t.script_want = {}
	t.script_coll = {}
	t.fail_next = -1
	s._update_wants()
	while not s._jobs.is_empty() or not s._pending.is_empty():
		t.release_due(s, true)
		s._pump(1000)
	t.gen_of.clear()
	t.chunk_gen.clear()
	if s.get("_gen_of") != null:
		(s.get("_gen_of") as Dictionary).clear()
		(s.get("_loaded_gen") as Dictionary).clear()
		(s.get("_restarts") as Dictionary).clear()
	t.reset()


func _sym(s: SphereStreamer, c: int, sym: String) -> void:
	var t: RefCounted = _t(s)
	match sym:
		"0", "1", "2":
			t.script_want[c] = int(sym)
			t.step(s, true)
		"X":
			t.script_want.erase(c)
			t.step(s, true)
		"c":
			t.script_coll[c] = not bool(t.script_coll.get(c, false))
			t.step(s, true)
		"r":
			t.repair(s, PackedInt32Array([c]))
		"f":
			t.step(s, false)


func _start_state(s: SphereStreamer, c: int, start: String) -> void:
	_use(s)
	var t: RefCounted = _t(s)
	_reset_script(s)
	match start:
		"L1":
			t.script_want[c] = 1
			t.run_until_idle(s)
		"L0c":
			t.script_want[c] = 0
			t.script_coll[c] = true
			t.run_until_idle(s)
		"fly1":
			t.script_want[c] = 1
			t.step(s, true)
	t.reset()


## Runs one trace (space separated symbols; "a:"/"b:" prefix picks the chunk) and settles.
## Returns [stale lod, collision missing, stale generation shown, lost repair, other final
## errors, starts, modelled work ms].
func _trace(s: SphereStreamer, chunks: Array, start: String, seq: Array) -> Array:
	var t: RefCounted = _t(s)
	_start_state(s, chunks[0], start)
	for e: Variant in seq:
		var sym: String = str(e)
		var c: int = chunks[0]
		if sym.length() > 1:
			c = chunks[1] if sym[0] == "b" else chunks[0]
			sym = sym[2]
		_sym(s, c, sym)
	if t.run_until_idle(s, FRAMES, 2000) < 0:
		_no_settle += 1
		if _no_settle <= 3:
			gut.p("C243 NO SETTLE in 2000 frames: %s %s: %s | %s" % [s.get_script().resource_path.get_file(), start, " ".join(PackedStringArray(seq)), t.row()])
		_reset_script(s)
	var lost: int = 0
	var other: int = 0
	for line: String in Lab.final_errors(s, w):
		if line.contains("repair generation"):
			lost += 1
		else:
			other += 1
	return [int(t.n_stale_lod), int(t.n_coll_missing), int(t.n_stale_gen), lost, other, int(t.starts()), float(t.work_ms)]


func _script_pair() -> Array:
	var out: Array = []
	for script: Script in [Lab.Probe, Lab.Budgeted]:
		var s: SphereStreamer = _mk(script)
		var t: RefCounted = _t(s)
		t.use_script = true
		(t.latency as Array).assign([2, 2, 2])
		out.append(s)
	(out[1] as SphereStreamer).set("restart_budget", 1000000)
	return out


func test_c243_differential_invalidation() -> void:
	var t0: int = Time.get_ticks_msec()
	var pair: Array = _script_pair()
	var g: SphereGrid = w["grid"]
	var near: PackedInt32Array = g.chunks_within(home, 300.0)
	var chunks: Array = [near[0], near[1]]
	var classes: Array[String] = ["stale LOD shown", "shown without wanted collision", "pre-repair result shown", "repair lost for good", "other final error"]
	var count: Array = [[0, 0, 0, 0, 0], [0, 0, 0, 0, 0]]
	var first: Array[String] = ["", "", "", "", ""]
	var starts: Array[int] = [0, 0]
	var work: Array[float] = [0.0, 0.0]
	var more: Array[int] = [0, 0]  # traces where prod / proto started more builds
	var maps_differ: int = 0
	var n: int = 0
	var depth: int = 4 if full else 3
	var traces: Array = []  # [start, seq]
	for start: String in ["empty", "L1", "L0c", "fly1"]:
		for ln: int in range(1, depth + 1):
			var total: int = int(pow(SYM.size(), ln))
			for idx: int in total:
				var seq: Array = []
				var x: int = idx
				for i: int in ln:
					seq.append(SYM[x % SYM.size()])
					x /= SYM.size()
				traces.append([start, seq])
	var exhaustive: int = traces.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = Lab.SEED
	for i: int in (3000 if full else 600):
		var seq: Array = []
		for j: int in rng.randi_range(5, 10):
			seq.append(("a:" if rng.randf() < 0.6 else "b:") + SYM[rng.randi_range(0, SYM.size() - 1)])
		traces.append([["empty", "L1", "L0c", "fly1"][rng.randi_range(0, 3)], seq])
	for tr: Array in traces:
		n += 1
		if n % 250 == 0:
			print("C243 progress %d of %d traces, %d ms" % [n, traces.size(), Time.get_ticks_msec() - t0])
		var res: Array = []
		var maps: Array = []
		for k: int in 2:
			var r: Array = _trace(pair[k], chunks, tr[0], tr[1])
			res.append(r)
			maps.append(Lab.loaded_map(pair[k]))
			for j: int in 5:
				if int(r[j]) > 0:
					count[k][j] += 1
					if k == 0 and first[j] == "":
						first[j] = "%s: %s" % [tr[0], " ".join(PackedStringArray(tr[1]))]
			starts[k] += int(r[5])
			work[k] += float(r[6])
		if maps[0] != maps[1]:
			maps_differ += 1
		if int(res[0][5]) > int(res[1][5]):
			more[0] += 1
		elif int(res[1][5]) > int(res[0][5]):
			more[1] += 1
	gut.p("C243 traces %d (exhaustive %d: 4 start states x all sequences of <= %d of %d symbols on one chunk; random %d of 5-10 symbols on two chunks, seed %d); %d ms" % [n, exhaustive, depth, SYM.size(), n - exhaustive, Lab.SEED, Time.get_ticks_msec() - t0])
	for j: int in 5:
		gut.p("C243 %-32s prod %5d traces, proto %5d | shortest prod trace: %s" % [classes[j], count[0][j], count[1][j], first[j]])
	gut.p("C243 builds started: prod %d proto %d (prod more in %d traces, proto more in %d); modelled work ms prod %.0f proto %.0f; final shown maps differ in %d traces" % [starts[0], starts[1], more[0], more[1], work[0], work[1], maps_differ])
	for j: int in 5:
		assert_eq(int(count[1][j]), 0, "prototype: " + classes[j])
	assert_eq(maps_differ, 0, "both end showing the same chunks")
	assert_eq(int(count[0][4]), 0, "production: no other final error")
	_pin(int(count[0][0]), classes[0])
	_pin(int(count[0][1]), classes[1])
	_pin(int(count[0][3]), classes[3])


func test_c243_reduced_traces() -> void:
	var pair: Array = _script_pair()
	var c: Array = [(w["grid"] as SphereGrid).chunks_within(home, 100.0)[0]]
	# T1: a LOD 0 upgrade lands after the view moved back out: shown anyway, then rebuilt.
	var a: Array = _trace(pair[0], c, "L1", ["0", "1", "f", "f"])
	var b: Array = _trace(pair[1], c, "L1", ["0", "1", "f", "f"])
	gut.p("C243 T1 stale LOD: prod %s proto %s" % [str(a), str(b)])
	_pin(int(a[0]), "T1 obsolete LOD 0 result shown while LOD 1 is wanted")
	assert_eq(int(b[0]), 0)
	assert_lt(float(b[6]), float(a[6]), "T1 prototype spends less worker time")
	# T2: a queue entry for a LOD that is no longer wanted survives and replaces the wanted job.
	a = _trace(pair[0], c, "L1", ["0", "2", "0", "f", "f", "f"])
	b = _trace(pair[1], c, "L1", ["0", "2", "0", "f", "f", "f"])
	gut.p("C243 T2 stale queue entry: prod %s proto %s" % [str(a), str(b)])
	_pin(int(a[0]), "T2 LOD 2 result shown while LOD 0 is wanted")
	assert_eq(int(b[0]), 0)
	# T3: a repair of a chunk that is on its first build is lost for good.
	a = _trace(pair[0], c, "fly1", ["r", "f", "f"])
	b = _trace(pair[1], c, "fly1", ["r", "f", "f"])
	gut.p("C243 T3 lost repair: prod %s proto %s" % [str(a), str(b)])
	_pin(int(a[3]), "T3 chunk keeps pre-repair geometry after settling")
	assert_eq(int(b[3]) + int(b[2]), 0)
	# T4: collision wanted while the first build (without it) is in flight.
	a = _trace(pair[0], c, "empty", ["0", "c", "f", "f"])
	b = _trace(pair[1], c, "empty", ["0", "c", "f", "f"])
	gut.p("C243 T4 first-load collision: prod %s proto %s" % [str(a), str(b)])
	_pin(int(a[1]), "T4 chunk shown without the collision it wants")
	assert_eq(int(b[1]), 0)


func test_c243_unfinished_build_is_shown() -> void:
	# Forced state: the worker's build never sets `done` (what a script error leaves behind).
	var pair: Array = _script_pair()
	var c: int = (w["grid"] as SphereGrid).chunks_within(home, 100.0)[0]
	var shown_undone: Array[int] = [0, 0]
	for k: int in 2:
		var s: SphereStreamer = pair[k]
		var t: RefCounted = _t(s)
		_start_state(s, c, "empty")
		t.fail_next = 0
		_sym(s, c, "1")
		t.run_until_idle(s)
		shown_undone[k] = int(t.n_undone)
		gut.p("C243 T5 unfinished build: %s shows it %d times, builds started %d, shown %s" % ["prod" if k == 0 else "proto", shown_undone[k], int(t.starts()), str(s.loaded_lod(c))])
		assert_eq(s.loaded_lod(c), 1, "chunk ends shown")
	assert_eq(shown_undone[0], 1, "pinned base (not covered by the proposed diff): an unfinished build is shown as final")
	assert_eq(shown_undone[1], 0, "prototype retries instead")


func test_c243_repair_starvation() -> void:
	# A repair every frame for 90 frames on a shown chunk (build latency 2 frames).
	var pair: Array = _script_pair()
	(pair[1] as SphereStreamer).set("restart_budget", 2)
	var c: int = (w["grid"] as SphereGrid).chunks_within(home, 100.0)[0]
	var shown: Array[int] = [0, 0]
	for k: int in 2:
		var s: SphereStreamer = pair[k]
		var t: RefCounted = _t(s)
		_start_state(s, c, "L1")
		for f: int in 90:
			t.repair(s, PackedInt32Array([c]))
			t.step(s, f % FRAMES == 0)
		shown[k] = int(t.applies())
		gut.p("C243 T6 repair every frame x90: %s | %s" % ["prod " if k == 0 else "proto", t.row()])
		t.run_until_idle(s)
		assert_eq(Lab.final_errors(s, w).size(), 0, "settles once repairs stop")
	assert_eq(shown[0], 0, "pinned base (not covered by the proposed diff): repeated repairs starve the chunk")
	assert_gt(shown[1], 10, "prototype restart budget keeps the chunk updating")


# --- C244 ---------------------------------------------------------------------------------

func _act(s: SphereStreamer, a: String) -> void:
	var t: RefCounted = _t(s)
	match a:
		"N":
			_view_dir = home
			Lab.view(s, w, home, 30.0)
		"F":
			_view_dir = home
			Lab.view(s, w, home, 1400.0)
		"S":
			_view_dir = home
			Lab.view(s, w, home, 1600.0)
		"A":
			_view_dir = -home
			Lab.view(s, w, -home, 30.0)
		"M":
			_view_dir = Lab.orbit_dir(home, 600.0 / R)
			Lab.view(s, w, _view_dir, 30.0)
		"R":
			t.repair(s, (w["grid"] as SphereGrid).chunks_within(_view_dir, 400.0))


func _seq_start(s: SphereStreamer) -> void:
	_use(s)
	var t: RefCounted = _t(s)
	Lab.clear_history(s, w, home)
	_view_dir = home
	Lab.view(s, w, home, 30.0)
	t.run_until_idle(s)
	t.gen_of.clear()
	t.chunk_gen.clear()
	t.reset()


## Modelled cost of an action sequence (one action per wants poll) from the settled near view.
## Returns [waste ms, work ms, applies + unloads, stale shows].
func _cost(s: SphereStreamer, seq: Array) -> Array:
	var t: RefCounted = _t(s)
	_seq_start(s)
	for a: String in seq:
		_act(s, a)
		t.poll(s, FRAMES)
	return [float(t.work_ms) - float(t.useful_ms), float(t.work_ms), int(t.applies()) + int(t.n_unload), int(t.stale())]


func _all_seqs(max_len: int) -> Array:
	var out: Array = []
	for ln: int in range(1, max_len + 1):
		for idx: int in int(pow(ACTS.size(), ln)):
			var seq: Array = []
			var x: int = idx
			for i: int in ln:
				seq.append(ACTS[x % ACTS.size()])
				x /= ACTS.size()
			out.append(seq)
	return out


func test_c244_costliest_sequences() -> void:
	var t0: int = Time.get_ticks_msec()
	var prod: SphereStreamer = _mk(Lab.Probe)
	var proto: SphereStreamer = _mk(Lab.Budgeted)
	# Search 1: every sequence of exactly `depth` actions.
	var depth: int = 4 if full else 3
	var rows: Array = []
	for seq: Array in _all_seqs(depth):
		if seq.size() < depth:
			continue
		var c: Array = _cost(prod, seq)
		rows.append([c[0], c[1], c[2], c[3], "".join(PackedStringArray(seq))])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[4] < b[4]))
	gut.p("C244 search 1: %d sequences of %d actions (alphabet %s), modelled; %d ms" % [rows.size(), depth, "".join(PackedStringArray(ACTS)), Time.get_ticks_msec() - t0])
	for i: int in mini(8, rows.size()):
		gut.p("C244   waste rank %d: %s waste %.0f ms work %.0f ms main-thread ops %d stale shows %d" % [i + 1, rows[i][4], rows[i][0], rows[i][1], rows[i][2], rows[i][3]])
	var by_main: Array = rows.duplicate()
	by_main.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2] or (a[2] == b[2] and a[4] < b[4]))
	for i: int in mini(4, by_main.size()):
		gut.p("C244   main-thread rank %d: %s ops %d waste %.0f ms" % [i + 1, by_main[i][4], by_main[i][2], by_main[i][0]])
	# Search 2: every repeating pattern of up to `plen` actions, held for `polls` polls.
	var plen: int = 3 if full else 2
	var polls: int = 24
	var t1: int = Time.get_ticks_msec()
	var pat: Array = []
	for p: Array in _all_seqs(plen):
		var seq: Array = []
		for i: int in polls:
			seq.append(p[i % p.size()])
		var c: Array = _cost(prod, seq)
		pat.append([c[0], c[1], c[2], c[3], "".join(PackedStringArray(p))])
	pat.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[4] < b[4]))
	gut.p("C244 search 2: %d repeating patterns of <= %d actions over %d polls (%.1f s of play), modelled; %d ms" % [pat.size(), plen, polls, polls * 0.15, Time.get_ticks_msec() - t1])
	var top: Array = []
	for i: int in mini(8, pat.size()):
		gut.p("C244   waste rank %d: (%s)* waste %.0f ms (%.1f ms per poll) work %.0f ms main-thread ops %d stale shows %d" % [i + 1, pat[i][4], pat[i][0], float(pat[i][0]) / polls, pat[i][1], pat[i][2], pat[i][3]])
		if i < 4:
			top.append(pat[i][4])
	var pm: Array = pat.duplicate()
	pm.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2] or (a[2] == b[2] and a[4] < b[4]))
	for i: int in mini(4, pm.size()):
		gut.p("C244   main-thread rank %d: (%s)* ops %d (%.1f per poll) waste %.0f ms" % [i + 1, pm[i][4], pm[i][2], float(pm[i][2]) / polls, pm[i][0]])
		if not top.has(pm[i][4]) and i < 2:
			top.append(pm[i][4])
	# C245: the same worst patterns on the prototype.
	var gain: float = 0.0
	for p: String in top:
		var seq: Array = []
		for i: int in polls:
			seq.append(p[i % p.length()])
		var a: Array = _cost(prod, seq)
		var b: Array = _cost(proto, seq)
		gain += float(a[0]) - float(b[0])
		gut.p("C245 worst pattern (%s)*: prod waste %.0f work %.0f ops %d stale %d | proto waste %.0f work %.0f ops %d stale %d" % [p, a[0], a[1], a[2], a[3], b[0], b[1], b[2], b[3]])
		_t(proto).run_until_idle(proto)
		assert_eq(Lab.final_errors(proto, w).size(), 0, "prototype settles after (%s)*" % p)
	assert_gt(float(pat[0][0]), 0.0, "the search finds wasted work")
	assert_gt(gain, 0.0, "prototype wastes less on the worst patterns")
	# Native replay of the worst pattern: real builds, real pool, 16.6 ms frames.
	var worst: String = pat[0][4]
	for script: Script in [Lab.Probe, Lab.Budgeted]:
		var s: SphereStreamer = _mk(script, 1, false, false)
		var t: RefCounted = _t(s)
		_view_dir = home
		Lab.view(s, w, home, 30.0)
		s.settle(60000)
		t.track(s)
		t.reset()
		var ms: Array = []
		var wall0: int = Time.get_ticks_usec()
		for i: int in polls:
			_act(s, worst[i % worst.length()])
			for f: int in FRAMES:
				var f0: int = Time.get_ticks_usec()
				if f == 0:
					s._update_wants()
				t.track(s)
				s._pump(s.apply_per_frame)
				t.track(s)
				var used: int = Time.get_ticks_usec() - f0
				ms.append(used / 1000.0)
				OS.delay_usec(maxi(0, 16600 - used))
		var wall: int = Time.get_ticks_usec() - wall0
		s.settle(60000)
		t.track(s)
		gut.p("C244 native (%s)* x%d polls on %s: wall %.0f ms, worker build %.0f ms, of it shown %.0f ms, apply %.0f ms, starts %d applies %d unloads %d stale %d, main thread ms per frame: %s" % [
			worst, polls, "prod" if script == Lab.Probe else "proto", wall / 1000.0, float(t.built_us) / 1000.0, float(t.shown_us) / 1000.0, float(t.apply_us) / 1000.0,
			int(t.starts()), int(t.applies()), int(t.n_unload), int(t.stale()), Lab.summary(ms)])
		s.free()


# --- C245 ---------------------------------------------------------------------------------

func test_c245_cancel_cost_native() -> void:
	var g: SphereGrid = w["grid"]
	var s: SphereStreamer = _mk(Lab.Probe, 1, false, false)
	var chunks: PackedInt32Array = g.chunks_within(home, 600.0).slice(0, 16)
	for lod: int in 3:
		var full_ms: Array = []
		var cancel_ms: Array = []
		for c: int in chunks:
			for cancelled: bool in [false, true]:
				var job: SphereChunkJob = ProbeJob.new()
				job.chunk = c
				job.lod = lod
				job.grid = g
				job.terrain = w["terrain"]
				job.state = (w["cells"] as SphereCells).state
				job.warp = s._warp
				job.set("cancelled", cancelled)
				job.run()
				(cancel_ms if cancelled else full_ms).append(job.build_us / 1000.0)
		gut.p("C245 native LOD %d build ms: full %s | cancelled before start %s" % [lod, Lab.summary(full_ms), Lab.summary(cancel_ms)])
	pass_test("measured")


func _fork(src: Dictionary) -> Dictionary:
	var cells := SphereCells.new((src["grid"] as SphereGrid).cell_count())
	cells.state = (src["cells"] as SphereCells).state.duplicate()
	return {"grid": src["grid"], "terrain": src["terrain"], "cells": cells}


func _flood(ww: Dictionary, chunks: PackedInt32Array) -> void:
	var g: SphereGrid = ww["grid"]
	var cells: SphereCells = ww["cells"]
	for c: int in chunks:
		var cc: PackedInt32Array = g.cells_in_chunk(c)
		for i: int in range(0, cc.size(), 9):
			cells.state[cc[i]] = 5


## A route with near/far alternation, an antipode hop, a shell crossing and two region repairs
## that change water (one on shown chunks, one on a chunk that is on its first build).
func _route(s: SphereStreamer, ww: Dictionary) -> void:
	_use(s)
	var t: RefCounted = _t(s)
	var g: SphereGrid = ww["grid"]
	Lab.view(s, ww, home, 30.0)
	t.run_until_idle(s)
	for i: int in 10:
		Lab.view(s, ww, Lab.orbit_dir(home, float(i) * 150.0 / R), 30.0 if i % 2 == 0 else 400.0)
		t.poll(s, FRAMES)
	Lab.view(s, ww, -home, 30.0)
	t.poll(s, FRAMES)
	t.poll(s, FRAMES)
	Lab.view(s, ww, home, 1600.0)
	t.poll(s, FRAMES)
	var d1: Vector3 = Lab.orbit_dir(home, 0.4)
	Lab.view(s, ww, d1, 30.0)
	t.poll(s, FRAMES)
	t.poll(s, FRAMES)
	var region: PackedInt32Array = g.chunks_within(d1, 150.0)
	_flood(ww, region)
	t.repair(s, region)
	t.poll(s, FRAMES)
	var park: Vector3 = _park()
	Lab.view(s, ww, park, 30.0)
	t.step(s, true)
	var first: PackedInt32Array = g.chunks_within(park, 20.0)
	_flood(ww, first)
	t.repair(s, first)
	t.run_until_idle(s)


func _park() -> Vector3:
	return Lab.orbit_dir(home, -0.3)


func test_c245_final_geometry_counts() -> void:
	var t0: int = Time.get_ticks_msec()
	var maps: Array = []
	var bad: Array[int] = [0, 0]
	var k: int = 0
	for script: Script in [Lab.Probe, Lab.Budgeted]:
		var ww: Dictionary = _fork(w)
		var s: SphereStreamer = _mk(script, 1, false, true, ww)
		var t: RefCounted = _t(s)
		_route(s, ww)
		var err: Array[String] = Lab.final_errors(s, ww, true)
		bad[k] = err.size()
		gut.p("C245 route on %s: %s | shown %d chunks | final errors %d %s" % ["prod" if k == 0 else "proto", t.row(), s._chunks.size(), err.size(), str(err.slice(0, 4))])
		gut.p("C245   totals before history reset [lod0, lod1, lod2, collision, triangles, vertices] %s" % str(Lab.totals(Lab.loaded_map(s))))
		Lab.clear_history(s, ww, _park())
		assert_eq(s._chunks.size(), 0, "everything unloads above the shell limit")
		Lab.view(s, ww, _park(), 30.0)
		t.run_until_idle(s)
		assert_eq(Lab.final_errors(s, ww, true).size(), 0, "after a reload every chunk equals a fresh build")
		maps.append(Lab.loaded_map(s))
		k += 1
	# Cold reference: plain production settle on a world with the same final cell state.
	var wc: Dictionary = _fork(w)
	_flood(wc, (wc["grid"] as SphereGrid).chunks_within(Lab.orbit_dir(home, 0.4), 150.0))
	_flood(wc, (wc["grid"] as SphereGrid).chunks_within(_park(), 20.0))
	var cold: SphereStreamer = _mk(Lab.Probe, 1, false, false, wc)
	Lab.view(cold, wc, _park(), 30.0)
	cold.settle(60000)
	var cm: Dictionary = Lab.loaded_map(cold)
	gut.p("C245 totals [lod0, lod1, lod2, collision, triangles, vertices]: prod %s proto %s cold %s; %d ms" % [str(Lab.totals(maps[0])), str(Lab.totals(maps[1])), str(Lab.totals(cm)), Time.get_ticks_msec() - t0])
	assert_eq(maps[1], cm, "prototype final geometry counts equal a cold production settle, chunk by chunk")
	assert_eq(maps[0], cm, "production final geometry counts equal a cold production settle, chunk by chunk")
	assert_eq(bad[1], 0, "prototype: every shown chunk equals a fresh build right after the route")
	_pin(bad[0], "a region repair during a first build leaves stale ground geometry")


func test_c245_random_routes_final_counts() -> void:
	var t0: int = Time.get_ticks_msec()
	var prod: SphereStreamer = _mk(Lab.Probe)
	var proto: SphereStreamer = _mk(Lab.Budgeted)
	var rng := RandomNumberGenerator.new()
	rng.seed = Lab.SEED
	var routes: int = 40 if full else 12
	var lost: Array[int] = [0, 0]
	var stale: Array[int] = [0, 0]
	var waste: Array[float] = [0.0, 0.0]
	var differ: int = 0
	for r: int in routes:
		var seq: Array = []
		for i: int in 30:
			seq.append(ACTS[rng.randi_range(0, ACTS.size() - 1)])
		var maps: Array = []
		var k: int = 0
		for s: SphereStreamer in [prod, proto]:
			var t: RefCounted = _t(s)
			var c: Array = _cost(s, seq)
			waste[k] += float(c[0])
			stale[k] += int(c[3])
			Lab.view(s, w, home, 30.0)
			t.run_until_idle(s)
			lost[k] += Lab.final_errors(s, w).size()
			Lab.clear_history(s, w, home)
			Lab.view(s, w, home, 30.0)
			t.run_until_idle(s)
			maps.append(Lab.loaded_map(s))
			k += 1
		if maps[0] != maps[1]:
			differ += 1
	gut.p("C245 %d random routes x 30 polls (seed %d): final errors prod %d proto %d; stale shows prod %d proto %d; modelled waste ms prod %.0f proto %.0f; reloaded maps differ in %d routes; %d ms" % [
		routes, Lab.SEED, lost[0], lost[1], stale[0], stale[1], waste[0], waste[1], differ, Time.get_ticks_msec() - t0])
	assert_eq(lost[1], 0, "prototype: every route settles to a fixed point with current repairs")
	assert_eq(differ, 0, "after a reload both show the same chunks at the same LOD and collision")
	assert_lt(waste[1], waste[0], "prototype wastes less modelled worker time")
