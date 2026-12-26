extends Node3D
## The crew brings a little working model of closing time. It clamps to the
## two existing bunting posts above the flags. It needs no more floor space,
## light nodes, physics, independent timer or entry in a save.
##
## Coordinates below are relative to the rail. +Z faces the table. The model
## uses the same merged mesh and lamp material as the paper lanterns below it.

const P := preload("res://story/town_evening_props.gd")
const IRON := Color("#343e40")
const BRASS := Color("#c49052")
const RED := Color("#9f4838")
const SEA := Color("#2f6b75")
const GREEN := Color("#528351")
const BONE := Color("#ead9b8")
const LIT := Color("#ffbe69")
const BLUE := Color("#5ac7df")

var _kind := ""
var _fine := false
var _parts: Array = []
var _warm: Array = []
var _blue: Array = []
var _moving: Array[Node3D] = []
var _played := false
var _last := -1.0


func build(kind: String) -> void:
	name = "ClosingTime"
	position = Vector3(0, P.POST_H + 0.22, P.BACK_Z + 0.055)
	_kind = kind
	_fine = Settings.quality != Settings.Quality.LOW
	_rail()
	match _kind:
		"frames": _nursery()
		"shutters": _mill()
		"gauge": _pump()
		"ferry": _lake()
	var fixed := P._merged(_parts, 0.71)
	fixed.name = "Rail"
	add_child(fixed)
	_glass(self, _warm, LIT)
	_glass(self, _blue, BLUE)
	_parts.clear()
	_warm.clear()
	_blue.clear()
	show_at(-1.0, Settings.reduced_motion)


func _box(out: Array, pos: Vector3, size: Vector3, color: Color, roll := 0.0) -> void:
	P._p(out, ProcMesh.box(size), pos, color, Vector3(0, 0, roll))


func _disc(out: Array, pos: Vector3, radius: float, depth: float, color: Color) -> void:
	var sides := (32 if _fine else 18) if radius > 0.2 else (12 if _fine else 8)
	P._p(out, ProcMesh.cyl(radius, radius, depth, sides), pos, color, Vector3(90, 0, 0))


func _glass(parent: Node3D, parts: Array, color: Color) -> void:
	if parts.is_empty():
		return
	var glass := EggProps.mesh(ProcMesh.merge(parts), Mats.lamp(color, 1.15))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(glass)


func _piece(label: String, at: Vector3, parts: Array) -> Node3D:
	var piece := P._merged(parts, 0.61)
	piece.position = at
	piece.name = label
	_moving.append(piece)
	add_child(piece)
	return piece


func _rail() -> void:
	_box(_parts, Vector3.ZERO, Vector3(6.73, 0.13, 0.28), IRON)
	_box(_parts, Vector3(0, 0.073, 0), Vector3(6.79, 0.035, 0.37), P.WOOD)
	for side: float in [-1.0, 1.0]:
		var clamp_at := Vector3(side * P.HALF_W, -0.18, 0)
		_box(_parts, clamp_at, Vector3(0.15, 0.42, 0.24), P.STEEL)
		P._rod(_parts, clamp_at - Vector3(0, 0.15, 0), Vector3(side * 2.67, -0.049, 0), 0.034, IRON)
		for y: float in [-0.3, -0.1]:
			_disc(_parts, Vector3(clamp_at.x, y, 0.127), 0.039, 0.024, BRASS)
		if _fine:
			for i: int in 6:
				_disc(_parts, Vector3(side * (0.23 + i * 0.55), 0, 0.143), 0.02, 0.012, P.STEEL)


## Three cedar cold frames with hinged lids. Each sash pivots at the
## back edge of its own bed. The green tips stay below the closing lids.
func _nursery() -> void:
	for i: int in 3:
		var x := (i - 1) * 1.64
		_box(_parts, Vector3(x, 0.21, 0), Vector3(1.54, 0.24, 0.54), P.WOOD)
		_box(_parts, Vector3(x, 0.34, 0), Vector3(1.48, 0.03, 0.5), P.DARK)
		_box(_parts, Vector3(x, 0.54, -0.215), Vector3(1.46, 0.42, 0.06), GREEN)
		_box(_warm, Vector3(x, 0.54, -0.176), Vector3(1.39, 0.31, 0.024), Color.WHITE)
		for side: float in [-1.0, 1.0]:
			var sx := x + side * 0.725
			_box(_parts, Vector3(sx, 0.39, 0.25), Vector3(0.065, 0.49, 0.068), BRASS)
			_box(_parts, Vector3(sx, 0.44, -0.225), Vector3(0.069, 0.64, 0.069), IRON)
		for j: int in 4:
			var stem := Vector3(x + (j - 1.5) * 0.345, 0.36, 0.07)
			var h := 0.112 + 0.03 * ((i + j) % 3)
			P._rod(_parts, stem, stem + Vector3.UP * h, 0.017, GREEN)
			for side: float in [-1.0, 1.0]:
				var tip := stem + Vector3(0.068 * side, h - 0.039, 0)
				P._p(_parts, ProcMesh.sphere(0.072, 8 if _fine else 6, 4), tip,
						GREEN.lightened(0.13 if side > 0 else 0.02), Vector3(0, 0, side * 37), Vector3(1.37, 0.46, 0.74))
		var lid: Array = []
		for j: int in 4:
			var pane := Vector3((j - 1.5) * 0.372, 0, 0.25)
			_box(lid, pane, Vector3(0.339, 0.014, 0.47), Color("#739e9e"))
			if _fine:
				P._rod(lid, pane + Vector3(-0.105, 0.008, 0.127), pane + Vector3(0.104, 0.008, -0.13), 0.008, Color("#bfdbd4"))
		for z: float in [0.0, 0.51]:
			_box(lid, Vector3(0, 0, z), Vector3(1.53, 0.052, 0.056), SEA)
		for j: int in 5:
			_box(lid, Vector3((j - 2) * 0.372, 0, 0.25), Vector3(0.039, 0.043, 0.51), BONE)
		_box(lid, Vector3(0, 0.028, 0.518), Vector3(0.18, 0.044, 0.042), BRASS)
		_piece("Sash%d" % i, Vector3(x, 0.765, -0.225), lid)


## Three brick kiln mouths. Two shutters reach the sill. The third stops
## one slat short, with the fire banked for the people on first shift.
func _mill() -> void:
	_box(_parts, Vector3(0, 0.49, -0.066), Vector3(4.92, 0.8, 0.24), RED)
	_box(_parts, Vector3(0, 0.912, -0.02), Vector3(5.03, 0.1, 0.41), IRON)
	for i: int in 3:
		var x := (i - 1) * 1.54
		var stack := Vector3(x - 0.52, 1.176, -0.084)
		P._p(_parts, ProcMesh.cyl(0.101, 0.142, 0.45, 10), stack, RED)
		P._p(_parts, ProcMesh.cyl(0.13, 0.13, 0.08, 10), stack + Vector3.UP * 0.205, IRON)
		_box(_warm, Vector3(x, 0.47, 0.076), Vector3(1.09, 0.54, 0.027), Color.WHITE)
		for side: float in [-1.0, 1.0]:
			_box(_parts, Vector3(x + side * 0.589, 0.494, 0.127), Vector3(0.079, 0.699, 0.094), IRON)
		_box(_parts, Vector3(x, 0.171, 0.146), Vector3(1.26, 0.066, 0.18), BONE)
		for j: int in 4:
			_box(_parts, Vector3(x + (j - 1.5) * 0.235, 0.46, 0.097), Vector3(0.037, 0.548, 0.028), IRON)
		# Each shutter retracts into a tall steel hood, behind the fascia.
		var door: Array = []
		_box(door, Vector3(0, 0.291, 0), Vector3(1.097, 0.582, 0.044), SEA)
		for j: int in (6 if _fine else 3):
			_box(door, Vector3(0, 0.064 + j * (0.088 if _fine else 0.176), 0.029), Vector3(1.075, 0.019, 0.025), IRON)
		_box(door, Vector3(0, 0.053, 0.044), Vector3(0.26, 0.044, 0.035), BRASS)
		_piece("Shutter%d" % i, Vector3(x, 0.748, 0.155), door)
		_box(_parts, Vector3(x, 1.047, 0.27), Vector3(1.31, 0.624, 0.089), IRON)
		_box(_parts, Vector3(x, 1.054, 0.321), Vector3(1.19, 0.506, 0.034), P.STEEL)
		for j: int in 3:
			_box(_parts, Vector3(x + (j - 1) * 0.247, 1.057, 0.347), Vector3(0.103, 0.21, 0.045), IRON, -22)


## Two riveted header tanks share the delivery pipe. A little float in a
## sight tube rises as the brass hand reaches the painted blue notch.
func _pump() -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * 1.68
		var tank := Vector3(x, 0.704, -0.008)
		# Shallow oval drums read in profile without coming through the flags.
		P._p(_parts, ProcMesh.cyl(0.47, 0.47, 0.937, 18 if _fine else 10), tank,
				SEA, Vector3.ZERO, Vector3(1, 1, 0.48))
		for offset: float in [-0.432, 0.0, 0.432]:
			P._p(_parts, ProcMesh.cyl(0.501, 0.501, 0.054, 18 if _fine else 10),
					tank + Vector3.UP * offset, P.STEEL, Vector3.ZERO, Vector3(1, 1, 0.48))
			if _fine:
				for i: int in 5:
					var a := float(i - 2) * 0.53
					_disc(_parts, tank + Vector3(0.5 * sin(a), offset, 0.24 * cos(a)), 0.015, 0.02, BRASS)
		for dx: float in [-0.28, 0.28]:
			_box(_parts, Vector3(x + dx, 0.19, 0), Vector3(0.098, 0.2, 0.25), IRON)
		P._rod(_parts, Vector3(x, 0.46, 0), Vector3(side * 0.43, 0.46, 0), 0.071, BRASS)
		P._rod(_parts, Vector3(x, 0.8, 0), Vector3(x, 1.28, 0), 0.045, IRON)
		_box(_parts, Vector3(x, 1.29, 0), Vector3(0.37, 0.048, 0.14), BRASS)
		_box(_blue, Vector3(x, 0.69, 0.255), Vector3(0.112, 0.704, 0.036), Color.WHITE)
		for dx: float in [-0.08, 0.08]:
			_box(_parts, Vector3(x + dx, 0.69, 0.266), Vector3(0.039, 0.8, 0.041), IRON)
	var c := Vector3(0, 0.733, 0.092)
	_box(_parts, Vector3(0, 0.201, 0), Vector3(0.82, 0.22, 0.29), IRON)
	_disc(_parts, c, 0.626, 0.18, IRON)
	_disc(_parts, c + Vector3.BACK * 0.101, 0.573, 0.057, BRASS)
	_disc(_parts, c + Vector3.BACK * 0.136, 0.524, 0.032, BONE)
	for j: int in 13:
		var angle := float(6 - j) * 12.0
		var mark := c + Vector3(0, 0.442, 0.174).rotated(Vector3.BACK, deg_to_rad(angle))
		if j == 11:
			_box(_blue, mark, Vector3(0.094, 0.138, 0.039), Color.WHITE, angle)
		else:
			_box(_parts, mark, Vector3(0.037, 0.106 if j % 3 == 0 else 0.06, 0.02), IRON, angle)
	var hand: Array = []
	_box(hand, Vector3(0, 0.158, 0), Vector3(0.058, 0.52, 0.026), RED)
	_disc(hand, Vector3(0, 0, 0.023), 0.083, 0.047, IRON)
	_piece("Needle", c + Vector3.BACK * 0.216, hand)
	var floats: Array = []
	for side: float in [-1.0, 1.0]:
		_box(floats, Vector3(side * 1.68, 0, 0), Vector3(0.204, 0.084, 0.058), RED)
	_piece("Floats", Vector3(0, 0.41, 0.32), floats)


## The old ferry travels along its cable between two plank landings.
func _lake() -> void:
	_box(_parts, Vector3(0, 0.17, 0), Vector3(5.79, 0.16, 0.3), SEA)
	for i: int in (20 if _fine else 9):
		var x := -2.46 + i * (0.254 if _fine else 0.575)
		_box(_blue, Vector3(x, 0.17 + 0.026 * (i % 2), 0.157), Vector3(0.155, 0.021, 0.024), Color.WHITE)
	for side: float in [-1.0, 1.0]:
		var x := 2.79 * side
		for k: int in 2:
			var foot := Vector3(x + side * (k - 0.5) * 0.38, 0.253, 0.088)
			P._p(_parts, ProcMesh.cyl(0.073, 0.075, 0.35, 8), foot, P.WOOD)
		_box(_parts, Vector3(x, 0.45, 0.069), Vector3(0.734, 0.112, 0.36), P.WOOD)
		P._rod(_parts, Vector3(x, 0.49, 0), Vector3(x, 1.01, 0), 0.045, IRON)
		_box(_warm, Vector3(x, 1.076, 0), Vector3(0.204, 0.231, 0.184), Color.WHITE)
		P._p(_parts, ProcMesh.cyl(0.06, 0.198, 0.124, 8), Vector3(x, 1.241, 0), IRON)
		_box(_parts, Vector3(x, 0.95, 0), Vector3(0.277, 0.041, 0.243), IRON)
	P._rod(_parts, Vector3(-2.79, 0.747, -0.098), Vector3(2.79, 0.747, -0.098), 0.014, P.DARK)
	var hull: Array = []
	_box(hull, Vector3.ZERO, Vector3(1.13, 0.178, 0.318), RED)
	for side: float in [-1.0, 1.0]:
		_box(hull, Vector3(side * 0.567, 0.046, 0), Vector3(0.201, 0.14, 0.305), RED, side * 29)
	_box(hull, Vector3(0, 0.119, 0), Vector3(1.367, 0.049, 0.36), BONE)
	_box(hull, Vector3(-0.05, 0.285, 0), Vector3(0.702, 0.31, 0.258), BONE)
	_box(hull, Vector3(-0.05, 0.459, 0), Vector3(0.826, 0.046, 0.315), IRON)
	_box(hull, Vector3(-0.212, 0.586, 0), Vector3(0.104, 0.22, 0.126), IRON, 6)
	var windows: Array = []
	for i: int in 3:
		_box(windows, Vector3(-0.05 + (i - 1) * 0.21, 0.29, 0.139), Vector3(0.147, 0.158, 0.031), Color.WHITE)
		_disc(hull, Vector3(-0.05 + (i - 1) * 0.33, -0.01, 0.168), 0.074, 0.048, IRON)
	var boat := _piece("Ferry", Vector3(-1.71, 0.339, 0.123), hull)
	_glass(boat, windows, LIT)


## The shared dance supplies time, including pause and the storm rules.
## Settle before the photo. A late frame or a replay of the last tick must
## reach the same pose. Reduced motion uses the final pose from the start.
func show_at(t: float, still: bool) -> void:
	if t >= 0.0:
		_played = true
	var now := 7.0 if still or (t < 0.0 and _played) else clampf(t, 0.0, 7.0)
	if _last == now:
		return
	_last = now
	match _kind:
		"frames":
			for i: int in _moving.size():
				var f := smoothstep(0.5 + i * 1.5, 2.7 + i * 1.5, now)
				_moving[i].rotation.x = deg_to_rad(lerpf(-33.0, 13.0, f))
		"shutters":
			for i: int in _moving.size():
				var f := smoothstep(0.4 + i * 1.9, 2.21 + i * 1.9, now)
				_moving[i].position.y = lerpf(0.748, 0.339 if i == 2 else 0.194, f)
		"gauge":
			var full := smoothstep(0.32, 6.28, now)
			_moving[0].rotation.z = deg_to_rad(lerpf(60.0, -60.0, full))
			_moving[1].position.y = lerpf(0.408, 0.973, full)
		"ferry":
			_moving[0].position.x = lerpf(-1.71, 1.71, smoothstep(0.2, 6.8, now))
