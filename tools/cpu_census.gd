extends Node
## [frame-cpu] Steady-state main-thread CPU per frame, by script (headless works):
##   godot --headless --path . -- --fresh --orbit --no-intro --cpu-census [--cpu-census-quit]
## After the game scene is up and the loader gone, waits --cpu-census=S game seconds (default 20),
## then:
##   1. Census: every node in the tree that processes (is_processing / is_physics_processing and the
##      engine's internal processing), grouped by script path ("<Class>" for script-less nodes,
##      "engine:<Class>" for internal processing: timers, animation players, audio, particles).
##   2. Plain window (--cpu-census-frames=N, default 300): the frame as it is. Main-thread CPU per
##      frame (/proc/thread-self/schedstat), wall time, physics ticks per frame, and the
##      TIME_PROCESS monitor that [orbit-perf] averages (the engine's slowest process step of the
##      last second, so it reads above the mean).
##   3. Wrap window (2 N frames): this node takes over every processing node's callbacks and sends
##      them NOTIFICATION_PROCESS / _PHYSICS_PROCESS / _INTERNAL_* itself, in the engine's order
##      (priority, then tree order), timing each call. A node that switches itself off is left off,
##      one that is switched back on is taken over again. Gives each group's own cost (what its
##      callbacks run, signals they emit included; not timers' timeouts, deferred calls or the
##      physics server).
##   4. Ablation (--cpu-census-ablate=K, default 6): the K costliest groups, one at a time, are
##      switched off for N/2 frames against N/2 frames on: the frame's CPU difference, side
##      effects included. Gameplay pauses for those nodes for a few seconds.
## Prints a ranked `[cpu-census]` table. Frames are capped at 60 fps while it measures
## (--cpu-census-fps=F, 0 = uncapped) so a frame has the play frame's two 120 Hz physics ticks.
## --cpu-census-quit quits when done; --cpu-census-tag=NAME labels the lines.

const NP := Node.NOTIFICATION_PROCESS
const NPP := Node.NOTIFICATION_PHYSICS_PROCESS
const NIP := Node.NOTIFICATION_INTERNAL_PROCESS
const NIPP := Node.NOTIFICATION_INTERNAL_PHYSICS_PROCESS


## Stamps the end of the frame's physics and process callbacks (runs after every other node).
class Tail extends Node:
	var census: Node

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = 1000000
		process_physics_priority = 1000000

	func _physics_process(_delta: float) -> void:
		census.mark(2)

	func _process(_delta: float) -> void:
		census.mark(4)


class Entry:
	var node: Node
	var key: String  # script group (process / physics callbacks)
	var ikey: String  # engine group (internal processing)
	var order: int
	var prio: int
	var pprio: int
	var proc: bool
	var phys: bool
	var iproc: bool
	var iphys: bool
	var us: int  # this node's measured time in the wrap window (all four kinds)


var _tag: String = ""
var _phase: String = "wait"
var _entries: Array = []  # Entry, process order
var _pentries: Array = []  # Entry, physics order
var _groups: Dictionary = {}  # key -> {"proc_us", "phys_us", "nodes", "p", "ph", "i", "ip", "max_frame_us", "frame_us"}
var _ticks: int = 0
var _frames: int = 0
var _last_cpu: int = 0
var _last_wall: int = 0
var _frame_cpu: PackedInt32Array = PackedInt32Array()
var _frame_wall: PackedInt32Array = PackedInt32Array()
var _mon: float = 0.0
var _window_ticks: int = 0
var _plain: Dictionary = {}
var _plain2: Dictionary = {}
var _wrap: Dictionary = {}
var _ablate: Array = []  # [key, off_stats, on_stats]
var _ablate_off: Array = []  # Entry list switched off now
var _n: int = 300
var _fps_before: int = 0
var _total_nodes: int = 0
var _seg_mark: int = 0
var _seg_kind: int = 0  # last stamp: 1 physics callbacks begin, 2 end, 3 process callbacks begin, 4 end
var _seg: PackedInt64Array = PackedInt64Array([0, 0, 0, 0])  # physics callbacks, physics engine, process callbacks, rest of the frame
var _mon_changes: int = 0
var _mon_last: float = -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000000
	process_physics_priority = -1000000
	_n = maxi(30, int(DevHooks.get_f("cpu-census-frames", 300.0)))
	_tag = DevHooks.get_s("cpu-census-tag", "")
	var tail := Tail.new()
	tail.census = self
	add_child(tail)
	_run.call_deferred()


func _p(s: String) -> void:
	print("[cpu-census]%s %s" % [(" " + _tag) if _tag != "" else "", s])


func _run() -> void:
	while Loader.busy() or get_tree().current_scene == null or not get_tree().current_scene.scene_file_path.ends_with("slice.tscn"):
		await get_tree().process_frame
	var settle: float = DevHooks.get_f("cpu-census", 20.0)
	await get_tree().create_timer(settle if settle > 1.5 else 20.0, false).timeout
	_fps_before = Engine.max_fps
	Engine.max_fps = int(DevHooks.get_f("cpu-census-fps", 60.0))
	await _frames_wait(30)
	_scan()
	_census_print()
	var t0: int = Time.get_ticks_usec()
	for i: int in 200:
		_cpu()
	_p("cpu clock read costs %.1f us (6 reads a frame in plain windows)" % ((Time.get_ticks_usec() - t0) / 200.0))
	_plain = await _window("plain", _n)
	_wrap_begin()
	_wrap = await _window("wrap", 2 * _n)
	_wrap_end()
	_print_table()
	var top: Array = _ranked().slice(0, int(DevHooks.get_f("cpu-census-ablate", 6.0)))
	for key: String in top:
		var on1: Dictionary = await _window("on", _n / 2)
		_ablate_begin(key)
		var off: Dictionary = await _window("off", _n / 2)
		_ablate_end()
		await _frames_wait(10)
		var on2: Dictionary = await _window("on", _n / 2)
		_ablate.append([key, off, on1, on2])
	_plain2 = await _window("plain", _n)
	_print_ablation()
	Engine.max_fps = _fps_before
	_p("done")
	if DevHooks.has("cpu-census-quit"):
		get_tree().quit()


func _frames_wait(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## Records n frames: main-thread CPU and wall time per frame, ticks, the TIME_PROCESS monitor.
func _window(phase: String, n: int) -> Dictionary:
	_phase = phase
	_frame_cpu = PackedInt32Array()
	_frame_wall = PackedInt32Array()
	_mon = 0.0
	_window_ticks = 0
	_frames = 0
	_last_cpu = _cpu()
	_last_wall = Time.get_ticks_usec()
	_seg = PackedInt64Array([0, 0, 0, 0])
	_seg_kind = 0
	_mon_changes = 0
	for g: Dictionary in _groups.values():
		g["frame_us"] = 0
	while _frames < n:
		await get_tree().process_frame
	var cpu: PackedInt32Array = _frame_cpu.duplicate()
	var wall: PackedInt32Array = _frame_wall.duplicate()
	var out: Dictionary = {"frames": _frames, "ticks": _window_ticks, "cpu": cpu, "wall": wall, "mon_ms": _mon / maxi(1, _frames),
		"seg": _seg.duplicate(), "mon_changes": _mon_changes}
	_phase = "idle"
	return out


## Main-thread CPU time in us (/proc/thread-self/schedstat; procfs must be opened again for a
## fresh value), wall time off Linux.
func _cpu() -> int:
	var f := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	if f == null:
		return Time.get_ticks_usec()
	@warning_ignore("integer_division")
	return int(f.get_line().get_slice(" ", 0)) / 1000


## Frame segments by main-thread CPU (plain windows only): kind 1/2 = physics callbacks begin/end,
## 3/4 = process callbacks begin/end. Between 2 and the next 1 or 3: the physics engine's step (and
## its body/area signals, physics timers); between 4 and the next 1 or 3: the rest of the frame
## (timers, tweens, deferred calls, deletes, rendering sync, audio/navigation servers).
func mark(kind: int, now: int = -1) -> void:
	if _phase != "plain":
		return
	if now < 0:
		now = _cpu()
	if kind == 1 or kind == 3:
		if _seg_kind == 2:
			_seg[1] += now - _seg_mark
		elif _seg_kind == 4:
			_seg[3] += now - _seg_mark
	elif kind == 2 and _seg_kind == 1:
		_seg[0] += now - _seg_mark
	elif kind == 4 and _seg_kind == 3:
		_seg[2] += now - _seg_mark
	_seg_kind = kind
	_seg_mark = now


static func _stats(a: PackedInt32Array) -> Dictionary:
	if a.is_empty():
		return {"avg": 0.0, "p50": 0.0, "p95": 0.0, "max": 0.0}
	var s: Array = Array(a)
	s.sort()
	var sum: int = 0
	for v: int in a:
		sum += v
	return {"avg": sum / 1000.0 / a.size(), "p50": int(s[s.size() / 2]) / 1000.0, "p95": int(s[mini(s.size() - 1, int(s.size() * 0.95))]) / 1000.0, "max": int(s.back()) / 1000.0}


# --- census ---------------------------------------------------------------------------------

func _group_key(n: Node) -> String:
	var sc: Script = n.get_script() as Script
	if sc != null:
		return sc.resource_path if sc.resource_path != "" else "<built-in %s>" % n.get_class()
	return "<%s>" % n.get_class()


func _group(key: String) -> Dictionary:
	if not _groups.has(key):
		_groups[key] = {"proc_us": 0, "phys_us": 0, "nodes": 0, "p": 0, "ph": 0, "i": 0, "ip": 0, "max_frame_us": 0, "frame_us": 0}
	return _groups[key]


func _scan() -> void:
	_entries.clear()
	_pentries.clear()
	_groups.clear()
	var order: int = 0
	var total: int = 0
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		total += 1
		var kids: Array[Node] = n.get_children(true)
		for k: int in range(kids.size() - 1, -1, -1):
			stack.append(kids[k])
		if n == self:
			continue
		var p: bool = n.is_processing()
		var ph: bool = n.is_physics_processing()
		var ip: bool = n.is_processing_internal()
		var iph: bool = n.is_physics_processing_internal()
		if not (p or ph or ip or iph):
			continue
		var e := Entry.new()
		e.node = n
		e.order = order
		order += 1
		e.prio = n.process_priority
		e.pprio = n.process_physics_priority
		e.key = _group_key(n)
		e.ikey = "engine:%s" % n.get_class()
		e.proc = p
		e.phys = ph
		e.iproc = ip
		e.iphys = iph
		if p or ph:
			var g: Dictionary = _group(e.key)
			g["nodes"] = int(g["nodes"]) + 1
			g["p"] = int(g["p"]) + (1 if p else 0)
			g["ph"] = int(g["ph"]) + (1 if ph else 0)
		if ip or iph:
			var gi: Dictionary = _group(e.ikey)
			gi["nodes"] = int(gi["nodes"]) + 1
			gi["i"] = int(gi["i"]) + (1 if ip else 0)
			gi["ip"] = int(gi["ip"]) + (1 if iph else 0)
		if p or ip:
			_entries.append(e)
		if ph or iph:
			_pentries.append(e)
	_entries.sort_custom(func(a: Entry, b: Entry) -> bool: return a.prio < b.prio or (a.prio == b.prio and a.order < b.order))
	_pentries.sort_custom(func(a: Entry, b: Entry) -> bool: return a.pprio < b.pprio or (a.pprio == b.pprio and a.order < b.order))
	_total_nodes = total


func _census_print() -> void:
	var total: int = _total_nodes
	var p: int = 0
	var ph: int = 0
	var i: int = 0
	var ip: int = 0
	var script_groups: int = 0
	for k: String in _groups.keys():
		var g: Dictionary = _groups[k]
		p += int(g["p"])
		ph += int(g["ph"])
		i += int(g["i"])
		ip += int(g["ip"])
		if not k.begins_with("engine:"):
			script_groups += 1
	var timers: int = 0
	var timers_on: int = 0
	var anim: int = 0
	for e: Entry in _entries:
		if e.node is Timer:
			timers += 1
			timers_on += 0 if (e.node as Timer).is_stopped() else 1
		if e.node is AnimationMixer:
			anim += 1
	_p("args %s" % " ".join(OS.get_cmdline_user_args()))
	_p("nodes in tree %d; processing: _process %d, _physics_process %d (in %d script groups); engine internal: process %d, physics %d; running timers %d, animation players/trees %d" % [
		total, p, ph, script_groups, i, ip, timers_on, anim])


# --- wrap window ----------------------------------------------------------------------------

func _wrap_begin() -> void:
	for e: Entry in _entries:
		if is_instance_valid(e.node):
			e.us = 0
			if e.proc:
				e.node.set_process(false)
			if e.iproc:
				e.node.set_process_internal(false)
	for e: Entry in _pentries:
		if is_instance_valid(e.node):
			if e.phys:
				e.node.set_physics_process(false)
			if e.iphys:
				e.node.set_physics_process_internal(false)


func _wrap_end() -> void:
	for e: Entry in _entries:
		if is_instance_valid(e.node):
			if e.proc:
				e.node.set_process(true)
			if e.iproc:
				e.node.set_process_internal(true)
	for e: Entry in _pentries:
		if is_instance_valid(e.node):
			if e.phys:
				e.node.set_physics_process(true)
			if e.iphys:
				e.node.set_physics_process_internal(true)


## One node's callbacks of one kind, as SceneTree._process_group sends them. A node switched on
## again by someone since the last frame is taken over again; one that switches itself off in
## its callback stays off.
func _call_proc(e: Entry) -> int:
	var n: Node = e.node
	var us: int = 0
	if n.is_processing_internal():
		e.iproc = true
		n.set_process_internal(false)
	if n.is_processing():
		e.proc = true
		n.set_process(false)
	if not n.can_process():
		return 0
	if e.iproc:
		n.set_process_internal(true)
		var t0: int = Time.get_ticks_usec()
		n.notification(NIP)
		var d: int = Time.get_ticks_usec() - t0
		_add(e.ikey, d, false)
		us += d
		if not is_instance_valid(n):
			return us
		e.iproc = n.is_processing_internal()
		n.set_process_internal(false)
	if e.proc:
		n.set_process(true)
		var t0: int = Time.get_ticks_usec()
		n.notification(NP)
		var d: int = Time.get_ticks_usec() - t0
		_add(e.key, d, false)
		us += d
		if not is_instance_valid(n):
			return us
		e.proc = n.is_processing()
		n.set_process(false)
	return us


func _call_phys(e: Entry) -> int:
	var n: Node = e.node
	var us: int = 0
	if n.is_physics_processing_internal():
		e.iphys = true
		n.set_physics_process_internal(false)
	if n.is_physics_processing():
		e.phys = true
		n.set_physics_process(false)
	if not n.can_process():
		return 0
	if e.iphys:
		n.set_physics_process_internal(true)
		var t0: int = Time.get_ticks_usec()
		n.notification(NIPP)
		var d: int = Time.get_ticks_usec() - t0
		_add(e.ikey, d, true)
		us += d
		if not is_instance_valid(n):
			return us
		e.iphys = n.is_physics_processing_internal()
		n.set_physics_process_internal(false)
	if e.phys:
		n.set_physics_process(true)
		var t0: int = Time.get_ticks_usec()
		n.notification(NPP)
		var d: int = Time.get_ticks_usec() - t0
		_add(e.key, d, true)
		us += d
		if not is_instance_valid(n):
			return us
		e.phys = n.is_physics_processing()
		n.set_physics_process(false)
	return us


func _add(key: String, d: int, phys: bool) -> void:
	var g: Dictionary = _group(key)
	if phys:
		g["phys_us"] = int(g["phys_us"]) + d
	else:
		g["proc_us"] = int(g["proc_us"]) + d
	g["frame_us"] = int(g["frame_us"]) + d


func _physics_process(_delta: float) -> void:
	if _phase == "wait" or _phase == "idle":
		return
	_ticks += 1
	_window_ticks += 1
	mark(1)
	if _phase == "wrap":
		for e: Entry in _pentries:
			if is_instance_valid(e.node) and e.node.is_inside_tree():
				e.us += _call_phys(e)
	elif _phase == "off":
		_keep_off()


func _process(_delta: float) -> void:
	if _phase == "wait" or _phase == "idle":
		return
	var cpu: int = _cpu()
	var now: int = Time.get_ticks_usec()
	mark(3, cpu)
	_frame_cpu.append(cpu - _last_cpu)
	_frame_wall.append(now - _last_wall)
	_last_cpu = cpu
	_last_wall = now
	var mon: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_mon += mon
	if mon != _mon_last:
		_mon_changes += 1
		_mon_last = mon
	_frames += 1
	if _phase == "wrap":
		for g: Dictionary in _groups.values():
			g["max_frame_us"] = maxi(int(g["max_frame_us"]), int(g["frame_us"]))
			g["frame_us"] = 0
		for e: Entry in _entries:
			if is_instance_valid(e.node) and e.node.is_inside_tree():
				e.us += _call_proc(e)
	elif _phase == "off":
		_keep_off()


# --- ablation -------------------------------------------------------------------------------

func _ablate_begin(key: String) -> void:
	_ablate_off.clear()
	_ablating = key
	for e: Entry in _entries + _pentries:
		if not is_instance_valid(e.node) or _ablate_off.has(e):
			continue
		if e.key == key or e.ikey == key:
			var n: Node = e.node
			e.proc = n.is_processing()
			e.phys = n.is_physics_processing()
			e.iproc = n.is_processing_internal()
			e.iphys = n.is_physics_processing_internal()
			_ablate_off.append(e)
	_keep_off()


## Keeps the ablated group's callbacks off (a node may switch itself on again); remembers that
## it wanted them so they come back on after.
func _keep_off() -> void:
	for e: Entry in _ablate_off:
		var n: Node = e.node
		if not is_instance_valid(n):
			continue
		if e.key == _ablate_key():
			if n.is_processing():
				e.proc = true
				n.set_process(false)
			if n.is_physics_processing():
				e.phys = true
				n.set_physics_process(false)
		else:
			if n.is_processing_internal():
				e.iproc = true
				n.set_process_internal(false)
			if n.is_physics_processing_internal():
				e.iphys = true
				n.set_physics_process_internal(false)


var _ablating: String = ""


func _ablate_key() -> String:
	return _ablating


func _ablate_end() -> void:
	for e: Entry in _ablate_off:
		var n: Node = e.node
		if not is_instance_valid(n):
			continue
		if e.key == _ablating:
			n.set_process(e.proc)
			n.set_physics_process(e.phys)
		else:
			n.set_process_internal(e.iproc)
			n.set_physics_process_internal(e.iphys)
	_ablate_off.clear()
	_ablating = ""


# --- report ---------------------------------------------------------------------------------

func _ranked() -> Array:
	var keys: Array = []
	for k: String in _groups.keys():
		keys.append(k)
	keys.sort_custom(func(a: String, b: String) -> bool:
		return int(_groups[a]["proc_us"]) + int(_groups[a]["phys_us"]) > int(_groups[b]["proc_us"]) + int(_groups[b]["phys_us"]))
	return keys


func _short(path: String) -> String:
	return path.trim_prefix("res://")


func _print_table() -> void:
	var fr: int = maxi(1, int(_wrap["frames"]))
	var ti: int = maxi(1, int(_wrap["ticks"]))
	var pc: Dictionary = _stats(_plain["cpu"])
	var pw: Dictionary = _stats(_plain["wall"])
	_p("plain %d frames (fps cap %d): main-thread cpu ms/frame avg %.2f p50 %.2f p95 %.2f max %.2f; wall avg %.2f; physics ticks/frame %.2f; TIME_PROCESS avg %.2f ms ([orbit-perf] process_ms)" % [
		int(_plain["frames"]), Engine.max_fps, pc["avg"], pc["p50"], pc["p95"], pc["max"], pw["avg"], float(_plain["ticks"]) / maxi(1, int(_plain["frames"])), float(_plain["mon_ms"])])
	_p(_seg_line(_plain))
	var tick_per_frame: float = float(ti) / fr
	var sum_us: int = 0
	var keys: Array = _ranked()
	for k: String in keys:
		sum_us += int(_groups[k]["proc_us"]) + int(_groups[k]["phys_us"])
	_p("wrap %d frames, %d ticks (%.2f/frame): attributed %.2f ms/frame of %.2f (rest: engine physics step, timers, tweens, deferred calls, rendering sync)" % [
		fr, ti, tick_per_frame, sum_us / 1000.0 / fr, pc["avg"]])
	_p("rank  ms/frame  share  proc_ms/frame  phys_ms/tick  max_frame_ms  nodes(p/ph/i/ip)  group")
	var rank: int = 0
	var shown_us: int = 0
	for k: String in keys:
		var g: Dictionary = _groups[k]
		var us: int = int(g["proc_us"]) + int(g["phys_us"])
		rank += 1
		if rank > 40 and us * 1.0 / fr < 20.0:
			continue
		shown_us += us
		_p("%3d  %8.3f  %4.1f%%  %8.3f  %8.3f  %8.2f  %d(%d/%d/%d/%d)  %s" % [rank, us / 1000.0 / fr, 100.0 * us / maxi(1, sum_us), int(g["proc_us"]) / 1000.0 / fr,
			int(g["phys_us"]) / 1000.0 / ti, int(g["max_frame_us"]) / 1000.0, int(g["nodes"]), int(g["p"]), int(g["ph"]), int(g["i"]), int(g["ip"]), _short(k)])
	_p("groups not listed: %d (%.3f ms/frame together)" % [maxi(0, keys.size() - 40), (sum_us - shown_us) / 1000.0 / fr])
	# The costliest single nodes.
	var all: Array = []
	var seen: Dictionary = {}
	for e: Entry in _entries + _pentries:
		if seen.has(e):
			continue
		seen[e] = true
		all.append(e)
	all.sort_custom(func(a: Entry, b: Entry) -> bool: return a.us > b.us)
	for j: int in mini(15, all.size()):
		var e: Entry = all[j]
		_p("node %2d  %7.3f ms/frame  %s  (%s)" % [j + 1, e.us / 1000.0 / fr, str(e.node.get_path()) if is_instance_valid(e.node) else "(freed)", _short(e.key)])


func _seg_line(w: Dictionary) -> String:
	var fr: float = maxf(1.0, float(w["frames"]))
	var sg: PackedInt64Array = w["seg"]
	return "frame split (cpu ms/frame): physics callbacks %.2f, physics engine step %.2f, process callbacks %.2f, rest of frame %.2f (TIME_PROCESS changed %d times in %d frames)" % [
		sg[0] / 1000.0 / fr, sg[1] / 1000.0 / fr, sg[2] / 1000.0 / fr, sg[3] / 1000.0 / fr, int(w["mon_changes"]), int(w["frames"])]


func _print_ablation() -> void:
	_p("ablation: frame cpu ms with the group off vs on (avg of the on windows before and after)")
	for a: Array in _ablate:
		var off: Dictionary = _stats(a[1]["cpu"])
		var on1: Dictionary = _stats(a[2]["cpu"])
		var on2: Dictionary = _stats(a[3]["cpu"])
		var on_avg: float = (on1["avg"] + on2["avg"]) * 0.5
		_p("ablate  off %.2f  on %.2f (%.2f / %.2f)  saves %.2f ms/frame  %s" % [off["avg"], on_avg, on1["avg"], on2["avg"], on_avg - off["avg"], _short(a[0])])
	var p2: Dictionary = _stats(_plain2["cpu"])
	_p("plain again: main-thread cpu ms/frame avg %.2f p50 %.2f p95 %.2f; TIME_PROCESS avg %.2f" % [p2["avg"], p2["p50"], p2["p95"], float(_plain2["mon_ms"])])
	_p(_seg_line(_plain2))
