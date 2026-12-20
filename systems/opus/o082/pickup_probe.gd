extends RefCounted
## O082. Drives the REAL Patch (player/patch.gd), SphereMotor, HoverSled
## (player/vehicle.gd), Pace.MagnetArm, SphereField scoop zone, Compartment,
## thermal control and SceneTree pause on a round test planet, and records
## every take, magnet move, arrival and motor state per physics frame.
##
## Stubs (no game rules in them): the slice "world" (field / view / collect),
## a view that records piece_transform (the moment of a take) and move_piece
## (each magnet pull) and a scripted input with an `enabled` switch like
## PlayerInput's. Everything else is production code.

const R := 1840.0
const DT := 1.0 / 120.0


## The input: FeelInput's fields plus PlayerInput's enabled gate.
class ProbeInput:
	extends InputSource
	var enabled: bool = true
	var stick := Vector3.ZERO
	var boost: bool = false
	var scoop: bool = false

	func get_world_move(_cam_yaw: float) -> Vector3:
		return stick if enabled else Vector3.ZERO

	func scoop_held() -> bool:
		return enabled and scoop

	func boost_held() -> bool:
		return enabled and boost


class View:
	extends Node3D
	var frame := Basis()
	var look_yaw: float = 0.0


## The junk view's two halves Patch and MagnetArm call, recording each call.
class Recorder:
	extends RefCounted
	var field: SphereField
	var lumi: Patch
	var frame := 0
	var phase := ""
	var takes: Array = []  # {frame, pid, pos, origin, fwd, up, phase}
	var moves: Array = []  # {frame, pid, from, to, origin, phase}
	var _mesh := BoxMesh.new()

	## Called for the aim ring every frame as well as for a take: not a take signal.
	func piece_transform(pid: int) -> Transform3D:
		return Transform3D(Basis(), field.piece_pos[pid])

	## A take (World.collect_piece forwards it, before the piece is removed).
	func take(pid: int) -> void:
		takes.append({"frame": frame, "pid": pid, "pos": field.piece_pos[pid], "origin": lumi.scoop_origin(),
			"fwd": lumi.forward(), "phase": phase})

	func set_focus_hex(_h: int) -> void:
		pass

	func piece_mesh(_pid: int) -> Mesh:
		return _mesh

	func piece_bitten(_pid: int) -> void:
		pass

	func move_piece(pid: int, pos: Vector3) -> void:
		moves.append({"frame": frame, "pid": pid, "from": field.piece_pos[pid], "to": pos,
			"origin": lumi.scoop_origin(), "phase": phase})
		field.piece_pos[pid] = pos
		var xf: Transform3D = field.piece_xf[pid]
		xf.origin = pos
		field.piece_xf[pid] = xf


## The slice scene's surface Patch touches while scooping.
class World:
	extends Node3D
	var field: SphereField
	var view: Recorder
	var objectives = null
	var events = null
	var litter = null
	var depot = null
	var collected := 0

	func collect_piece(pid: int) -> void:
		collected += 1
		view.take(pid)
		field.remove_piece(pid)

	func salvage_materials(_k: String, _v: float) -> void:
		pass

	func add_cube(c: Node) -> void:
		add_child(c)


## A junk type with no Part drop, so a take never touches the wallet.
static func plain_type() -> int:
	var drop: Dictionary = Economy.robot_cfg.get("part_drop", {})
	for i: int in Economy.junk_ids.size():
		if float(drop.get(Economy.junk_ids[i], 0.0)) <= 0.0:
			return i
	return 0


## A real SphereField (huge freq-2 cells, so no hex borders near the test
## corridor) with small loose pieces laid on the R sphere: a lattice
## x in [-half_w, half_w], z in [z0, z1] (metres in the start tangent plane,
## Lumi faces -Z), spacing `step`.
static func build_field(half_w: float, z0: float, z1: float, step: float, vol: float = 0.05) -> SphereField:
	var grid := SphereGrid.for_freq(2)
	grid.radius_m = R
	var f := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	var ti := plain_type()
	var x := -half_w
	while x <= half_w + 0.0001:
		var z := z0
		while z <= z1 + 0.0001:
			var d := Vector3(x, R, z).normalized()
			var cell := f.hex_at(d * R)
			var pid: int = f._add_piece(cell, d, Basis(), 0.0, ti, "", 0, vol, 1.0, 0.0)
			f.piece_pos[pid] = d * R
			f.piece_xf[pid] = Transform3D(Basis(), d * R)
			var list: PackedInt32Array = f.hex_pieces[cell]
			list.append(pid)
			f.hex_pieces[cell] = list
			f.materialized[cell] = 1
			f.hex_total[cell] += vol  # the cell's ledger, so a take does not read as the cell's last 5%
			f.hex_left[cell] += vol
			z += step
		x += step
	for c: int in f.hex_cluster.size():
		f.hex_cluster[c] = 0
	return f


## Independent re-statement of the scoop zone (SphereField.find_scoop_target_sized)
## for checking: true when `pos` lies in the zone of (origin, fwd, reach, width).
static func in_zone(pos: Vector3, origin: Vector3, fwd_in: Vector3, reach: float, width: float, eps: float = 1e-3) -> bool:
	var u := origin.normalized()
	var fwd := (fwd_in - u * fwd_in.dot(u)).normalized()
	var right := fwd.cross(u)
	var d := pos - origin
	var z := d.dot(fwd)
	if z < -0.3 - eps or z > reach + eps:
		return false
	if absf(d.dot(u)) > 2.5 + eps:
		return false
	return absf(d.dot(right)) <= width * 0.5 + maxf(z, 0.0) * 0.25 + eps


## Steady values a run is checked against, read from Economy with the run's levels.
static func steady() -> Dictionary:
	return {
		"reach": Economy.stat("scoop_reach"), "width": Economy.stat("scoop_width"),
		"mag": Economy.stat("magnet_radius"), "rate": Economy.stat("scoop_rate"),
		"locks": maxi(1, roundi(Economy.stat("pickup_count"))), "walk": Economy.stat("move_speed"),
	}


static func motor_params(m: SphereMotor) -> Dictionary:
	return {"speed_mult": m.speed_mult, "boost_mult": m.boost_mult, "accel": m.accel, "decel": m.decel,
		"turn": m.turn_rate, "ride": m.ride_height, "boost_ramp": m.boost_ramp, "boost_lift": m.boost_lift}
