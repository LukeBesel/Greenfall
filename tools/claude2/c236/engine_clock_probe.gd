extends SceneTree
## C236 native probe: what the engine hands to _process and _physics_process for a real frame of
## a given length, at a given Engine.time_scale, with the tree paused or not.
## Run: godot --headless --path . -s tools/claude2/c236/engine_clock_probe.gd
## No autoload is named here (a -s script cannot). Prints [c236-engine] lines.

class Probe extends Node:
	var pd := 0.0
	var pn := 0
	var pmax := 0.0
	var fd := 0.0
	var fn := 0
	var fmax := 0.0
	func _process(d: float) -> void:
		pd += d
		pn += 1
		pmax = maxf(pmax, d)
	func _physics_process(d: float) -> void:
		fd += d
		fn += 1
		fmax = maxf(fmax, d)
	func zero() -> void:
		pd = 0.0; pn = 0; pmax = 0.0; fd = 0.0; fn = 0; fmax = 0.0

var _pausable: Probe
var _always: Probe
var _case := -1
var _frames_left := 0
var _t0 := 0
var _cases: Array = [
	# [label, time_scale, per-frame delay ms, frames, paused]
	["warm", 1.0, 4, 30, false],
	["60fps", 1.0, 16, 60, false],
	["30fps", 1.0, 33, 40, false],
	["15fps", 1.0, 66, 30, false],
	["12fps", 1.0, 83, 24, false],
	["10fps", 1.0, 100, 20, false],
	["5fps", 1.0, 200, 10, false],
	["hitch2s", 1.0, 2000, 2, false],
	["scale0.5@60", 0.5, 16, 60, false],
	["scale4@60", 4.0, 16, 60, false],
	["scale4@10", 4.0, 100, 20, false],
	["scale8@60", 8.0, 16, 60, false],
	["scale0@60", 0.0, 16, 30, false],
	["paused@60", 1.0, 16, 30, true],
	["paused-scale4@10", 4.0, 100, 10, true],
]

func _initialize() -> void:
	_pausable = Probe.new()
	_always = Probe.new()
	_always.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(_pausable)
	root.add_child(_always)
	print("[c236-engine] physics_hz=%d max_steps=%d jitter_fix=%.2f" % [Engine.physics_ticks_per_second, Engine.max_physics_steps_per_frame, Engine.physics_jitter_fix])

func _next() -> bool:
	if _case >= 0:
		var c: Array = _cases[_case]
		var real := (Time.get_ticks_usec() - _t0) / 1.0e6
		print("[c236-engine] %-18s scale=%.1f paused=%s real=%.3f | always: process %.4f (n=%d max %.4f) physics %.4f (n=%d step %.5f) | pausable: process %.4f physics %.4f | process/real=%.3f physics/real=%.3f" % [
			c[0], c[1], str(c[4]), real, _always.pd, _always.pn, _always.pmax, _always.fd, _always.fn, _always.fmax,
			_pausable.pd, _pausable.fd, _always.pd / real, _always.fd / real])
	_case += 1
	if _case >= _cases.size():
		return false
	var n: Array = _cases[_case]
	Engine.time_scale = n[1]
	paused = n[4]
	_frames_left = n[3]
	_pausable.zero()
	_always.zero()
	_t0 = Time.get_ticks_usec()
	return true

func _process(_d: float) -> bool:
	if _frames_left <= 0:
		if not _next():
			Engine.time_scale = 1.0
			return true
	_frames_left -= 1
	OS.delay_msec(int(_cases[_case][2]))
	return false
