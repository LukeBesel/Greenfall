extends Node
## Dev tool: what every script costs in each picture (--script-cost[=seconds to wait first]).
##
## For PICTURES pictures it calls the _process() and _physics_process() of all nodes itself, with the
## real times between pictures, and measures each call. So a script that only works now and then counts
## with what it really costs. Prints the totals per script, for the HUD as a whole, and how often
## each part of the HUD was drawn. Signals, tweens and the engine's own work are not in it.

const PICTURES: int = 240
const ROWS: int = 28

var _run: bool = false
var _nodes: Array[Node] = []
var _ticking: Array[Node] = []
var _us: Dictionary = {}      # script: microseconds in _process
var _tick_us: Dictionary = {} # script: microseconds in _physics_process
var _count: Dictionary = {}
var _worst: Dictionary = {}
var _drawn: Dictionary = {}
var _hud_us: int = 0
var _pictures: int = 0
var _ticks: int = 0
var _began: int = 0


func _ready() -> void:
	process_priority = -1000
	process_physics_priority = -1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().create_timer(maxf(DevHooks.get_f("script-cost", 10.0), 1.0)).timeout
	_take_over(get_tree().root)
	_nodes.sort_custom(func(a: Node, b: Node) -> bool: return a.process_priority < b.process_priority)
	_began = Time.get_ticks_usec()
	_run = true


func _take_over(n: Node) -> void:
	if n != self:
		var kind: String = _kind(n)
		if n.has_method("_process") and n.is_processing():
			_nodes.append(n)
			n.set_process(false)
		if n.has_method("_physics_process") and n.is_physics_processing():
			_ticking.append(n)
			n.set_physics_process(false)
		if n is CanvasItem:
			if n.get_script() == null:
				kind = str(n.get_path()).trim_prefix("/root/")
			(n as CanvasItem).draw.connect(func() -> void: _drawn[kind] = int(_drawn.get(kind, 0)) + 1)
	for c: Node in n.get_children():
		_take_over(c)


static func _kind(n: Node) -> String:
	var s := n.get_script() as Script
	return s.resource_path.trim_prefix("res://") if s and s.resource_path != "" else n.get_class()


func _process(delta: float) -> void:
	if not _run:
		return
	for n: Variant in _nodes:
		if not is_instance_valid(n) or not (n as Node).is_inside_tree() or not (n as Node).can_process() or (n as Node).is_processing():
			continue
		var kind: String = _kind(n)
		var in_hud: bool = (n as Node).get_canvas_layer_node() is HUD if n is CanvasItem else n is HUD
		var t: int = Time.get_ticks_usec()
		(n as Node).call("_process", delta)
		t = Time.get_ticks_usec() - t
		_us[kind] = int(_us.get(kind, 0)) + t
		_worst[kind] = maxi(int(_worst.get(kind, 0)), t)
		_count[kind] = int(_count.get(kind, 0)) + 1
		_hud_us += t if in_hud else 0
	_pictures += 1
	if _pictures >= PICTURES:
		_report()


func _physics_process(delta: float) -> void:
	if not _run:
		return
	_ticks += 1
	for n: Variant in _ticking:
		if not is_instance_valid(n) or not (n as Node).is_inside_tree() or not (n as Node).can_process() or (n as Node).is_physics_processing():
			continue
		var kind: String = _kind(n)
		var t: int = Time.get_ticks_usec()
		(n as Node).call("_physics_process", delta)
		t = Time.get_ticks_usec() - t
		_tick_us[kind] = int(_tick_us.get(kind, 0)) + t


func _report() -> void:
	_run = false
	var seconds: float = (Time.get_ticks_usec() - _began) / 1e6
	for n: Variant in _nodes:
		if is_instance_valid(n):
			(n as Node).set_process(true)
	for n: Variant in _ticking:
		if is_instance_valid(n):
			(n as Node).set_physics_process(true)
	var all: int = 0
	for k: String in _us:
		all += _us[k]
	var all_ticks: int = 0
	for k: String in _tick_us:
		all_ticks += _tick_us[k]
	print("[script-cost] %d pictures in %.1f s: _process %d us a picture (HUD %d), _physics_process %d us a tick, %d ticks" % [
		_pictures, seconds, all / _pictures, _hud_us / _pictures, all_ticks / maxi(_ticks, 1), _ticks])
	_rank("picture", _us, _pictures)
	_rank("tick", _tick_us, _ticks)
	for k: String in _drawn:
		if _drawn[k] < 3:
			continue
		print("[script-cost] drawn %3d times in %d pictures  %s" % [_drawn[k], _pictures, k])


func _rank(what: String, table: Dictionary, times: int) -> void:
	var keys: Array = table.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return table[a] > table[b])
	for k: String in keys.slice(0, ROWS):
		var note: String = ""
		if what == "picture":
			note = "  (%.1f nodes, longest call %d us)" % [float(_count[k]) / times, _worst[k]]
		print("[script-cost] %6d us a %s  %s%s" % [table[k] / maxi(times, 1), what, k, note])
