class_name BuildBudget
extends RefCounted
## [leftovers] Time-sliced building behind the loading screen.
## The Loader (ui/loading_screen.gd) opens a budget before it switches scenes; scenes/slice.gd then
## builds the district as a coroutine and the heavy builders (FieldView, LitterView, FarJunk,
## CityView, StreetDressing) check in from their loops:
##     if BuildBudget.due():
##         await BuildBudget.pause()
## With no budget open (tests, tools, the save round trip) due() is always false, nothing awaits
## and every builder runs synchronously exactly as before. Same order, same RNG draws: only the
## frames in between change, so the bar and the Lumi vignette keep moving.

## The open budget, or null (synchronous building).
static var current: BuildBudget = null

## Work allowed per frame before a builder yields (the loader's own frame comes on top). It
## grows with what a loading-screen frame itself costs (twice that, at most MAX_SLICE_US), so a
## slow renderer (software GL: ~200 ms per frame for the 3D vignette) doesn't double the load
## time; on a GPU a frame costs a few ms and the slice stays at SLICE_US.
const SLICE_US: int = 45000
const MAX_SLICE_US: int = 60000
# A shader compilation stall on Metal must not grant another long stretch of
# uninterrupted work. Leave room for the animated progress display.
const MAC_SLICE_US: int = 24000
const MAC_MAX_SLICE_US: int = 48000


static func loading_slice_us(frame_us: int, mac: bool) -> int:
	if mac:
		return clampi(frame_us * 2, MAC_SLICE_US, MAC_MAX_SLICE_US)
	return clampi(frame_us * 2, SLICE_US, MAX_SLICE_US)


var tree: SceneTree
var frames: int = 0
var _resumed_frame: int = -1
var _last_yield_us: int = 0
## Longest stretch of work between two yields, and where it ended (for the load report).
var longest_us: int = 0
var longest_at: String = ""
var _since: int = 0
var _slice_us: int = loading_slice_us(0, OS.get_name() == "macOS")
var _frame_us: int = 0  # smoothed cost of one yielded frame
var _from: float = 0.0
var _to: float = 0.0
var _sub: float = 0.0
var _share: float = 0.0
var _share_done: float = 0.0


## [v3city] A budget opened in play (a hub town building as Lumi comes near): a fixed slice of
## this many microseconds a frame instead of the loader's adaptive one. 0 = the loader's rule.
var play_slice_us: int = 0


## [v3city] Opens a budget for building in play (no loading screen): `slice_us` of work a frame.
static func begin_play(p_tree: SceneTree, slice_us: int) -> BuildBudget:
	var b: BuildBudget = begin(p_tree)
	b.play_slice_us = slice_us
	b._slice_us = slice_us
	return b


static func begin(p_tree: SceneTree) -> BuildBudget:
	current = BuildBudget.new()
	current.tree = p_tree
	current._since = Time.get_ticks_usec()
	lap_on = DevHooks.has("load-report")
	_lap_us = current._since
	if lap_on:
		_lap_cpu = cpu_us()
		_since_cpu = _lap_cpu
		longest_cpu_us = 0
	return current


static func end() -> void:
	if lap_on and not _by_label.is_empty():  # [perf] --load-report: which yields the build's frames went to
		var rows: Array = []
		for k: String in _by_label:
			rows.append([_by_label[k][1], _by_label[k][0], k])
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var parts: PackedStringArray = []
		for r: Array in rows.slice(0, 8):
			parts.append("%s %d frames %d ms" % [r[2], r[1], int(r[0] / 1000.0)])
		print("[budget] frames handed back, by yield (label: frames, time in those frames): " + "; ".join(parts))
		_by_label.clear()
		_step_seen.clear()
	MeshData.clear()
	current = null


## [perf] yield label (its text up to the first space, so "load x.glb" is one row) -> [frames, usec spent in the frames handed back].
static var _by_label: Dictionary = {}


static func active() -> bool:
	return current != null


## [O111] Wall-clock work slices in play (fauna, start-area tidy, junk laying). In a replay run
## (--deterministic) a slice is a fixed number of steps instead (budget_us / DET_US_PER_STEP, at least
## 1), so the same inputs reach the same state on the same frame on any machine. Normal play is unchanged.
static var deterministic: bool = false
const DET_US_PER_STEP: int = 25


static func slice_over(t0_us: int, budget_us: int, steps: int) -> bool:
	if budget_us <= 0:
		return false
	if deterministic:
		return steps >= maxi(1, budget_us / DET_US_PER_STEP)
	return Time.get_ticks_usec() - t0_us > budget_us


## True when the current frame's work slice is used up (never without a budget).
static func due() -> bool:
	return current != null and Time.get_ticks_usec() - current._since >= current._slice_us


## Hand the frame back (draws the loading screen), then carry on. No-op without a budget.
static func pause(at: String = "") -> void:
	if current != null:
		await _pause(at, current.tree.process_frame)


static func _pause(at: String, next: Signal) -> void:
	var b: BuildBudget = current
	if b == null:
		return
	b._note(at)
	last_at = at
	# Estimate renderer cost from the final yield. An earlier waiter can
	# also spend hundreds of milliseconds waiting for other builders.
	b._last_yield_us = Time.get_ticks_usec()
	await next
	# Several builders can resume from the same signal. Only the first one
	# starts the clock. Later continuations spend what remains of this slice.
	var frame := Engine.get_process_frames()
	if current != b or b._resumed_frame == frame:
		return
	b._resumed_frame = frame
	b.frames += 1
	b._since = Time.get_ticks_usec()
	_lap_us = b._since
	if lap_on:
		_since_cpu = cpu_us()
		_lap_cpu = _since_cpu
	var f: int = b._since - b._last_yield_us
	if lap_on:
		var key: String = at.get_slice(" ", 0)
		var row: Array = _by_label.get(key, [0, 0])
		row[0] += 1
		row[1] += f
		_by_label[key] = row
	if f > 500000 and DevHooks.has("load-report"):
		print("[budget] a %.0f ms frame after %s" % [f / 1000.0, at])
	b._frame_us = f if b._frame_us == 0 else int(lerpf(b._frame_us, f, 0.3))
	b._slice_us = loading_slice_us(b._frame_us, OS.get_name() == "macOS")
	if b.play_slice_us > 0:
		b._slice_us = b.play_slice_us  # [v3city] in play: a fixed few ms a frame


## Waits, drawing frames, while `busy` says so: for a file on a loader thread or a worker's task.
## Between two pictures it serves the renderer. A thread that makes a mesh, a material or a picture
## stands still until the main thread takes its order, and with one turn a frame the 115 files of a
## start took 11 s; on one thread they are read in 1.2 s.
const SERVE_US: int = 12000  # a frame, of all who wait together
static var _served_frame: int = -1
static var _served_us: int = 0


static func wait_while(busy_now: Callable, at: String) -> void:
	while current != null and busy_now.call():
		var frame: int = Engine.get_process_frames()
		if frame != _served_frame:
			_served_frame = frame
			_served_us = 0
		var t0: int = Time.get_ticks_usec()
		while busy_now.call() and _served_us + Time.get_ticks_usec() - t0 < SERVE_US:
			RenderingServer.force_sync()
			FileLine.move()
			OS.delay_usec(100)
		_served_us += Time.get_ticks_usec() - t0
		if busy_now.call():
			await pause(at)


## The same as pause(), for a builder that can stop halfway: false when the game is closing, and then it
## returns at once. A static builder (OchreSites) left waiting for a frame that never comes was torn down
## with its half-made meshes at the engine's exit: "corrupted size vs. prev_size in fastbins", exit 134
## (repro: --base-return=6 --base-return-quit=2).
static func breath(at: String) -> bool:
	if current == null or closing:
		return not closing
	if _bell == null:
		_bell = Bell.new()
	if not current.tree.process_frame.is_connected(_bell.ring):
		current.tree.process_frame.connect(_bell.ring)
	await _pause(at, _bell.rang)
	return not closing


## breath() while a task from add_task() is at work.
static func done(task_id: int, at: String) -> bool:
	while running(task_id):
		if not await breath(at):
			return false
	await join(task_id)
	return not closing


class Bell:
	signal rang

	func ring() -> void:
		rang.emit()


static var _bell: Bell
static var closing: bool = false  # the game is quitting: finish_pending()


## Yield only if this frame's slice is used up.
static func check(at: String = "") -> void:
	if due():
		await pause(at)


## Progress: the build step now running covers [from, to] of the build; sub(f) moves inside it.
static func span(from: float, to: float) -> void:
	if current:
		current._from = from
		current._to = to
		current._sub = 0.0


static func sub(f: float) -> void:
	if current:
		current._sub = clampf(f, current._sub, 1.0)


## Build progress 0..1.
func progress() -> float:
	return _share * _share_done + (1.0 - _share) * lerpf(_from, _to, _sub)


## A step before the build proper (ShaderPreheat on a first launch) takes the first `share` of the
## bar; the build's own spans fill the rest. reserved() moves inside it.
func reserve(share: float) -> void:
	_share = clampf(share, 0.0, 0.9)
	_share_done = 0.0


func reserved(f: float) -> void:
	_share_done = clampf(f, _share_done, 1.0)


## [v5load] Builders that carry on across frames after their caller returned (a setup() that a
## synchronous caller can't await): they count themselves in and out here, and the build waits
## with idle() before it reads what they make. Always 0 without a budget.
static var busy: int = 0
static var last_at: String = ""  # the latest yield's label (the loader's --load-report)


static func idle() -> void:
	while current != null and busy > 0:
		await pause("background")


## Build tasks not yet waited on. WorkerThreadPool keeps a task (and the script its callable
## holds) until someone waits on it; one left over at quit crashes the exit (see StorySfx).
static var _tasks: Array[int] = []
static var _groups: Array[int] = []
## [v6qa] What each task's callable runs on, held until the task is waited on. A Callable does not
## keep its RefCounted target alive: a hub town freed mid-build (Lumi walked off, a check hopped on)
## dropped its CityLayout while the layout bake's group task still ran on it (a use-after-free that
## showed up as "corrupted size vs. prev_size" at quit, exit 134).
static var _task_refs: Dictionary = {}
static var _group_refs: Dictionary = {}


static func add_task(c: Callable, label: String) -> int:
	_prune()
	var id: int = WorkerThreadPool.add_task(c, true, label)
	_tasks.append(id)
	_task_refs[id] = c.get_object()
	return id


static func add_group_task(c: Callable, n: int, label: String, workers: int = -1) -> int:
	_prune()
	var id: int = WorkerThreadPool.add_group_task(c, n, workers, true, label)
	_groups.append(id)
	_group_refs[id] = c.get_object()
	return id


## [v6qa] Waits out tasks that finished but whose joiner is gone (its coroutine died with a freed node).
static func _prune() -> void:
	for id: int in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_tasks.erase(id)
			_task_refs.erase(id)
	for id: int in _groups.duplicate():
		if WorkerThreadPool.is_group_task_completed(id):
			WorkerThreadPool.wait_for_group_task_completion(id)
			_groups.erase(id)
			_group_refs.erase(id)


## Is this task of add_task() still at work? For play, where there is no budget to join() with: wait frame by
## frame while it says yes.
static func running(task_id: int) -> bool:
	return _tasks.has(task_id) and not WorkerThreadPool.is_task_completed(task_id)


## Waits for a task from add_task(), yielding frames meanwhile (blocks when synchronous).
static func join(task_id: int) -> void:
	if task_id < 0:
		return
	await wait_while(running.bind(task_id), "join")  # [v6qa] _prune may have waited it already
	if not _tasks.has(task_id):  # [v6qa] waited already (_prune)
		return
	while not WorkerThreadPool.is_task_completed(task_id):  # [v10quit] blocking (no budget): see finish_pending
		_flush_for_workers()
	WorkerThreadPool.wait_for_task_completion(task_id)
	_tasks.erase(task_id)
	_task_refs.erase(task_id)


## A measured group can fill the rest of the current span. Only the main
## thread reads the completion count and updates the loader.
static func join_group(group_id: int, elements: int = 0) -> void:
	if group_id < 0:
		return
	var start := current._sub if current else 0.0
	await wait_while(func() -> bool:
		if not _groups.has(group_id) or WorkerThreadPool.is_group_task_completed(group_id):  # [v6qa]
			return false
		if elements > 0:
			sub(lerpf(start, 1.0, float(WorkerThreadPool.get_group_processed_element_count(group_id)) / elements))
		return true, "join")
	if not _groups.has(group_id):  # [v6qa]
		return
	while not WorkerThreadPool.is_group_task_completed(group_id):  # [v10quit] see finish_pending
		_flush_for_workers()
	WorkerThreadPool.wait_for_group_task_completion(group_id)
	_groups.erase(group_id)
	_group_refs.erase(group_id)
	if elements > 0:
		sub(1.0)


## Quitting mid-build (Audio._exit_tree): wait for whatever is still running.
## [v10quit] Never a bare blocking wait here: a worker that reads a mesh back from the rendering
## server (AssetLib.surf_arrays' fallback, e.g. the globe's "junk meshes" warm task) waits for the
## main thread's next rendering-server flush, and a main thread blocked in
## wait_for_task_completion never flushes again: the game hung forever at quit (quit 4 s into a
## rocket hop: tools/check_exit.sh quit_on_hop). So the main thread keeps flushing while it waits.
static func finish_pending() -> void:
	for id: int in _tasks:
		while not WorkerThreadPool.is_task_completed(id):
			_flush_for_workers()
		WorkerThreadPool.wait_for_task_completion(id)
	for id: int in _groups:
		while not WorkerThreadPool.is_group_task_completed(id):
			_flush_for_workers()
		WorkerThreadPool.wait_for_group_task_completion(id)
	_tasks.clear()
	_groups.clear()
	_task_refs.clear()
	_group_refs.clear()
	_fetching.clear()
	FileLine.drop()
	if _bell != null:  # those who wait in breath() go home
		closing = true
		_bell.ring()
		_bell = null


## [v10quit] Main thread, while it blocks on a worker: runs the rendering server's queued calls
## (a worker's read-back waits on them) and gives the worker a moment.
static func _flush_for_workers() -> void:
	RenderingServer.force_sync()
	OS.delay_msec(1)


## [v12load] May a loader thread or worker task make rendering resources (meshes, multimeshes,
## materials, shaders, textures) while another thread makes its own? Not on the headless dummy
## renderer (--headless: the tests and tools). In Godot 4.7 its resource owners are not
## thread-safe (servers/rendering/dummy/storage: RID_Owner<T> without THREAD_SAFE; the GL and
## RD renderers' owners are), and a resource's RID is allocated on the thread that creates it, so
## two threads making meshes at once could be handed the same slot and one mesh's RID then
## pointed at nothing: "Attempting to use an uninitialized RID", 'Parameter "m" is null', a town
## kit piece with no surfaces (SCRIPT ERROR in AssetLib.lite, now and then in the save round
## trip). There, files load and meshes are made on the main thread instead: the same results,
## only longer frames behind the loader. A player's renderer is never the dummy one.
static func threads_ok() -> bool:
	if _threads_ok < 0:
		_threads_ok = 0 if DisplayServer.get_name() == "headless" else 1  # (the rendering method still reads the project's there)
		if DevHooks.has("rid-threads"):  # tools/rid_race_stress.gd: the old threaded paths, to show the fault
			_threads_ok = 1
	return _threads_ok == 1


static var _threads_ok: int = -1


## [v12load] A worker task that makes meshes: on a worker thread, yielding frames meanwhile
## (join), or right here on the main thread where threads_ok() says no.
static func run_mesh_task(c: Callable, label: String) -> void:
	if not threads_ok():
		c.call()
		return
	await join(add_task(c, label))


## Loads a resource file on a loader thread while the loading screen keeps drawing, and returns
## it (hold it until it is used: then load(path) is a cache hit). Without a budget, or when it is
## cached already, it returns null at once and the caller's own load() does the work.
static func fetch(path: String) -> Resource:
	if current == null or not threads_ok():  # [v12load]
		return null
	if not _fetching.has(path) and not _request(path):
		return null
	var t0: int = Time.get_ticks_msec()
	await wait_while(FileLine.busy.bind(path), "load " + path.get_file())
	if lap_on and Time.get_ticks_msec() - t0 > 60:
		print("[file] waited %d ms for %s" % [Time.get_ticks_msec() - t0, path])
	if not _fetching.erase(path):  # another fetch() took it
		return load(path)
	return FileLine.take(path)


## Asks for files a build is going to fetch(), all at once: one after another, each cost at least a
## drawn frame of waiting.
static func ahead(paths: PackedStringArray) -> void:
	if current == null or not threads_ok():
		return
	for path: String in paths:
		if not _fetching.has(path):
			_request(path)


## Waits, drawing frames, until no file asked for is still being read. A plain load() on the main
## thread that needs one of them sleeps without serving the renderer, and a loader thread may be
## waiting for just that: neither would ever go on.
static func files_in(more: PackedStringArray = []) -> void:
	FileLine.nothing_else = true
	for path: String in PackedStringArray(_fetching.keys()) + more:
		await wait_while(FileLine.busy.bind(path), "files")
	FileLine.nothing_else = false


static func _request(path: String) -> bool:
	if not FileLine.ask(path):
		return false
	_fetching[path] = true  # [v6qa]
	return true


## [v6qa] Threaded loads whose fetch() has not collected them yet. Quitting while a hub town built
## left one in flight (its coroutine dies with the town) and the engine's exit freed it twice:
## "corrupted size vs. prev_size in fastbins", exit 134 (repro: --orbit-walk-in=1,380
## --quit-mid-build=30). finish_pending() collects them first.
static var _fetching: Dictionary = {}


## [v5load] Profiling aid for --load-report: prints the main-thread time since the last lap (or
## yield) when it is over 40 ms, so a long stretch between two yields can be pinned to a step.
static var _lap_us: int = 0
static var lap_on: bool = false


static func lap(label: String) -> void:
	if not lap_on:
		return
	var now: int = Time.get_ticks_usec()
	var cpu: int = cpu_us()
	if _lap_us > 0 and now - _lap_us > 40000:
		print("[lap] %.0f ms (cpu %.0f): %s" % [(now - _lap_us) / 1000.0, (cpu - _lap_cpu) / 1000.0, label])
	_lap_us = now
	_lap_cpu = cpu


## --load-report: one line for each big step of a load, "[step] ms since the last one, ms since the engine
## started: name". Together they are the whole way from the start to play.
static var _step_ms: int = 0
static var _step_seen: Dictionary = {}  # yield label -> usec counted already


static func step(label: String) -> void:
	if not DevHooks.has("load-report"):
		return
	var now: int = Time.get_ticks_msec()
	var waited: Dictionary = {}  # what the frames handed back since the last step waited for
	var sum: float = 0.0
	for k: String in _by_label:
		var ms: float = (_by_label[k][1] - _step_seen.get(k, 0)) / 1000.0
		if ms > 0.0:
			waited[k] = ms
			sum += ms
		_step_seen[k] = _by_label[k][1]
	var names: Array = waited.keys()
	names.sort_custom(func(x: String, y: String) -> bool: return waited[x] > waited[y])
	var most: String = ", ".join(names.slice(0, 4).map(func(k: String) -> String: return "%s %d" % [k, waited[k]]))
	print("[step] %6d ms, at %6d: %s (work %d, frames between %d: %s)" % [now - _step_ms, now, label, now - _step_ms - sum, sum, most])
	_step_ms = now


## [v5load] This thread's CPU time (Linux: /proc/thread-self/schedstat), or 0. Wall-clock slices on
## a busy box (other helpers' builds) read 2-3x long; the CPU time is what an idle machine sees.
static var _lap_cpu: int = 0
static var _since_cpu: int = 0
static var longest_cpu_us: int = 0
static var longest_cpu_at: String = ""


static func cpu_us() -> int:
	var f := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	if f == null:
		return 0
	@warning_ignore("integer_division")
	return int(f.get_line().get_slice(" ", 0)) / 1000


static var _report_us: int = -1  # [v6qa] --budget-report-ms=N (default 80), read on first use


func _note(at: String) -> void:
	var d: int = Time.get_ticks_usec() - _since
	if lap_on:
		var c: int = cpu_us() - _since_cpu
		if c > longest_cpu_us:
			longest_cpu_us = c
			longest_cpu_at = at
		if _report_us < 0:
			_report_us = int(DevHooks.get_f("budget-report-ms", 80.0) * 1000.0)
		if d > _report_us:  # [v6qa] --budget-report-ms=N (default 80)
			print("[budget] %.0f ms (cpu %.0f) of work before the yield at %s" % [d / 1000.0, c / 1000.0, at])
	if d > longest_us:
		longest_us = d
		longest_at = at
