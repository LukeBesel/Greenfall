class_name GantryLift
extends Node3D
## Gantry Works' restart (issue 97): the moment the base's power comes back, the gantry crane
## recovers the one hull plate the rocket's next climb needs. The winch takes up the slack in its
## ropes, lifts the weathered plate off where it lies, the trolley carries it along the bridge, and
## it is let down onto the flat wagon under the crane with a little sway and one restrained clunk.
## The hook then lifts clear and the crane stands still in its repaired pose: plate level on the
## wagon, ropes taut, hook hanging just above it.
##
## Everything is a pure function of one time t (pose_at): t = 0 is the broken pose (ropes slack,
## the plate askew where it fell), t = DURATION the settled pose. So a loaded or streamed-in base
## that is already powered simply shows pose_at(DURATION), and only a live broken -> powered change
## plays the move (gantry_works.gd set_state). Nothing runs while it is not playing.
##
## Frame: the gantry's own (origin on the ground under the middle of the bridge, x along the bridge,
## z along the rails), the frame gantry_works.gd builds the crane in.

signal settled

## The whole move (s). Phases: wait for power, take up slack, lift, travel, lower, set down, release.
const DURATION: float = 13.0
const T_POWER: float = 0.6     # the drive comes on (a beat after the base wakes)
const T_TAUT: float = 2.2      # slack gone
const T_LIFT: float = 2.6      # the load comes off
const T_TRAVEL: float = 5.4    # at travel height: the trolley moves
const T_LOWER: float = 8.6     # over the wagon: down
const T_DOWN: float = 10.6     # the plate sits on the wagon (the clunk)
const T_RELEASE: float = 11.1  # the magnets let go
const T_CLEAR: float = 12.4    # hook lifted clear
## The hook hangs this far below the trolley's rope sheaves at most; the swing's natural period
## follows from it (a long pendulum: slow, heavy sway).
const SWAY_RAD: float = 0.032  # ~1.8 degrees at the travel's start and stop
const PLATE_DROP: float = 1.14  # plate origin (its resting edges) below the hook origin (the spreader)
const PLATE_HALF_H: float = 0.05
const PLATE_R: float = 4.2     # the hull plate's curve
## Past this distance (m) from the camera the move is not played: the crane goes to its settled pose.
const FAR_M: float = 160.0

var top: float = 15.0          # under the bridge girders
var pick := Vector3.ZERO       # hook origin as it rests on the fallen plate
var pick_tilt := Vector3.ZERO  # the plate's askew rotation where it lies (x roll, y yaw, z pitch; rad)
var drop := Vector3.ZERO       # hook origin with the plate set down on the wagon
var travel_y: float = 5.0      # hook origin height while the trolley travels
var pick_note: String = ""     # where the plate lies
var slack_amount: float = 1.0  # how slack the ropes hang in the broken pose (a hung load: little)
var played: int = 0            # times the move started (once per live repair)

var t: float = DURATION        # where the pose is
var playing: bool = false
var _trolley: Node3D
var _drum: Node3D
var _hook: Node3D
var _plate: Node3D
var _ropes: Array[MeshInstance3D] = []
var _clunked: bool = false
var _gripped: bool = false
var _calm: bool = false        # reduced motion: no swing


## Builds the moving parts. `make` returns a KitMesh.Builder for a seed (gantry_works._new);
## `add` turns one into a MeshInstance3D in the base's look (gantry_works._kit; it keeps it in the
## base's mesh list so the state's paint applies) and is moved under this node.
func setup(make: Callable, add: Callable, seed_: int) -> void:
	# The trolley on the girder rails and its hoist drum.
	_trolley = Node3D.new()
	_trolley.name = "Trolley"
	add_child(_trolley)
	var tb: KitMesh.Builder = make.call(seed_)
	tb.box("paint:main", Vector3(3.6, 1.3, 3.4), Transform3D(Basis(), Vector3(0, 2.4, 0)))
	for sx: float in [-1.35, 1.35]:  # end cheeks carrying the drum
		tb.box("paint:main", Vector3(0.3, 1.0, 0.9), Transform3D(Basis(), Vector3(sx, 3.4, 0)))
	_own(add.call(tb, Transform3D.IDENTITY), _trolley)
	_drum = Node3D.new()
	_drum.name = "Drum"
	_drum.position = Vector3(0, 3.4, 0)
	_trolley.add_child(_drum)
	var db: KitMesh.Builder = make.call(seed_ + 1)
	db.cyl("dark_steel", 0.55, 2.4, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-1.2, 0, 0)), 0.04, 14)
	for k: int in 4:  # rope wraps and a spoke so the turn reads
		db.box("steel", Vector3(0.08, 1.14, 0.08), Transform3D(Basis(Vector3.RIGHT, k * PI * 0.25), Vector3(-0.9 + k * 0.6, 0, 0)), 0.0)
	_own(add.call(db, Transform3D.IDENTITY), _drum)
	# The hook block, the spreader beam and its two magnet lifters.
	_hook = Node3D.new()
	_hook.name = "Hook"
	add_child(_hook)
	var hb: KitMesh.Builder = make.call(seed_ + 2)
	hb.box("paint:main", Vector3(1.0, 0.8, 1.4), Transform3D(Basis(), Vector3(0, 0.6, 0)))
	hb.cyl("dark_steel", 0.32, 0.5, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.75, -0.25)), 0.03, 12)  # sheave
	hb.box("paint:main", Vector3(0.5, 0.35, 6.4), Transform3D(Basis(), Vector3.ZERO))
	hb.box("hazard", Vector3(0.52, 0.2, 0.3), Transform3D(Basis(), Vector3(0, 0, 3.05)), 0.0)
	hb.box("hazard", Vector3(0.52, 0.2, 0.3), Transform3D(Basis(), Vector3(0, 0, -3.05)), 0.0)
	for mz: float in [-2.2, 2.2]:
		hb.rod("steel", Vector3(0, -0.2, mz), Vector3(0, -0.75, mz), 0.04)
		hb.cyl("dark_steel", 0.42, 0.25, Transform3D(Basis(), Vector3(0, -1.0, mz)), 0.03, 12)
	_own(add.call(hb, Transform3D.IDENTITY), _hook)
	# The weathered plate: always the worn look (it lay out in the rain), whatever the base's state.
	_plate = Node3D.new()
	_plate.name = "Plate"
	add_child(_plate)
	var pb: KitMesh.Builder = make.call(seed_ + 3)
	pb.state = "broken"
	# A formed hull plate: a shallow curve (five facets on a 4.2 m radius), crown up, resting on its
	# two long edges. Grey primer gone to rust: it reads apart from the flat red stacks around it.
	for k: int in 5:
		var th: float = deg_to_rad(-12.0 + 6.0 * k)
		var cy: float = PLATE_R * cos(th) - PLATE_R * cos(deg_to_rad(12.0))
		pb.box("paint:primer", Vector3(0.46, PLATE_HALF_H * 2.0, 6.0), Transform3D(Basis(Vector3.BACK, -th), Vector3(PLATE_R * sin(th), cy, 0)), 0.015)
	pb.box("paint:oxide", Vector3(0.7, 0.01, 1.6), Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.25, PLATE_R * (1.0 - cos(deg_to_rad(12.0))) + PLATE_HALF_H + 0.004, -1.4)), 0.0)  # rust bloom
	pb.box("paint:oxide", Vector3(0.5, 0.01, 0.9), Transform3D(Basis(Vector3.UP, -0.2), Vector3(-0.3, PLATE_R * (1.0 - cos(deg_to_rad(12.0))) + PLATE_HALF_H + 0.004, 1.9)), 0.0)
	for e: float in [-3.0, 3.0]:  # lifting lugs at the ends
		pb.box("dark_steel", Vector3(0.3, 0.16, 0.08), Transform3D(Basis(), Vector3(0, PLATE_R * (1.0 - cos(deg_to_rad(12.0))) + 0.1, e * 0.97)), 0.01)
	var pmi: MeshInstance3D = MeshInstance3D.new()
	pmi.name = "PlateMesh"
	pmi.mesh = pb.commit()
	KitMat.apply(pmi, "broken", false, pb.palette)
	_plate.add_child(pmi)
	# Four hoist ropes, each in two pieces so the slack can show as a bow.
	var rb: KitMesh.Builder = make.call(seed_ + 4)
	rb.rod("steel", Vector3.ZERO, Vector3.UP, 0.03, 6)
	var rope_mesh: ArrayMesh = rb.commit()
	var first: MeshInstance3D = add.call(rb, Transform3D.IDENTITY)  # one in the base's look, shared below
	for k: int in 8:
		var mi: MeshInstance3D
		if k == 0:
			mi = first
		else:
			mi = MeshInstance3D.new()
			mi.mesh = rope_mesh
		mi.name = "Rope%d" % k
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_own(mi, self)
		_ropes.append(mi)
	set_process(false)


## The ropes share the first rope's material (the base's state is applied to it).
func refresh_materials() -> void:
	if _ropes.is_empty():
		return
	for k: int in range(1, _ropes.size()):
		_ropes[k].material_override = null
		for s: int in _ropes[0].get_surface_override_material_count():
			_ropes[k].set_surface_override_material(s, _ropes[0].get_surface_override_material(s))
		_ropes[k].material_override = _ropes[0].material_override


func _own(mi: MeshInstance3D, parent: Node3D) -> void:
	if mi.get_parent():
		mi.get_parent().remove_child(mi)
	mi.transform = Transform3D.IDENTITY
	parent.add_child(mi)


# --- Playing ---------------------------------------------------------------------------------------

## The broken pose (ropes slack, plate askew where it fell). Stops a move in progress.
func show_broken() -> void:
	_stop_at(0.0)


## The repaired pose, at once (a load, a base streamed back in, a far base, a repeated update).
func show_settled() -> void:
	_stop_at(DURATION)


## Starts the move from the broken pose. Does nothing while it plays or once it has settled
## (repeated state updates never replay it). A far base settles at once.
func play() -> void:
	if playing or t >= DURATION and played > 0:
		return
	if _too_far():
		print("[base-restart] gantry_works: woken out of sight, settled at once")
		show_settled()
		return
	played += 1
	_calm = _reduced_motion()
	t = 0.0
	_clunked = false
	_gripped = false
	playing = true
	pose_at(t)
	set_process(true)
	print("[base-restart] gantry_works: lift starts (%s, %s)" % [pick_note, "reduced motion" if _calm else "with sway"])


func _stop_at(at_t: float) -> void:
	var was: bool = playing
	playing = false
	t = at_t
	set_process(false)
	pose_at(t)
	if was and at_t >= DURATION:
		settled.emit()


func _process(delta: float) -> void:
	if not playing:
		set_process(false)
		return
	if _too_far():  # the rocket left mid-move: finish it without drawing it
		show_settled()
		return
	var t0: float = t
	t = minf(t + delta, DURATION)
	_sounds(t0, t)
	pose_at(t)
	if t >= DURATION:
		playing = false
		set_process(false)
		print("[base-restart] gantry_works: plate settled on the wagon")
		settled.emit()


func _sounds(t0: float, t1: float) -> void:
	if not is_inside_tree() or not has_node("/root/Audio"):
		return
	if t0 < T_LIFT - 0.2 and t1 >= T_LIFT - 0.2 and not _gripped:
		_gripped = true
		Audio.play_machine("clink", _hook, 0.55, -14.0)  # the ropes come taut on the load
	if t0 < T_DOWN and t1 >= T_DOWN and not _clunked:
		_clunked = true
		Audio.play_machine("clunk", _plate, 0.78, -6.0)  # steel on steel, once


func _too_far() -> bool:
	if not is_inside_tree():
		return true
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return false  # headless tests without a camera: play it
	return cam.global_position.distance_to(global_position) > FAR_M


static func _reduced_motion() -> bool:
	var s: Variant = Engine.get_main_loop().root.get_node_or_null("/root/Settings") if Engine.get_main_loop() is SceneTree else null
	return s != null and bool(s.get("reduced_motion"))


# --- The pose --------------------------------------------------------------------------------------

static func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))


## Where the hook origin is at time `at` (ignoring sway): [x, y].
func hook_path(at: float) -> Vector2:
	var strain: float = 0.03 * smoothstep(T_TAUT, T_LIFT, at)
	if at < T_LIFT:
		return Vector2(pick.x, pick.y + strain)
	if at < T_TRAVEL:
		return Vector2(pick.x, lerpf(pick.y + strain, travel_y, _ease((at - T_LIFT) / (T_TRAVEL - T_LIFT))))
	if at < T_LOWER:
		return Vector2(lerpf(pick.x, drop.x, _ease((at - T_TRAVEL) / (T_LOWER - T_TRAVEL))), travel_y)
	if at < T_DOWN:
		# down, slowing to a crawl at the end (the operator feels for the wagon)
		var k: float = clampf((at - T_LOWER) / (T_DOWN - T_LOWER), 0.0, 1.0)
		return Vector2(drop.x, lerpf(travel_y, drop.y, 1.0 - pow(1.0 - k, 2.4)))
	if at < T_RELEASE:
		return Vector2(drop.x, drop.y)
	return Vector2(drop.x, drop.y + 0.9 * _ease((at - T_RELEASE) / (T_CLEAR - T_RELEASE)))


## The swing (rad, about the bridge's z): kicks where the trolley starts and stops, a small one as
## the load comes off and as the empty hook lifts clear; damped out before the set-down and by the end.
func sway_at(at: float) -> float:
	if _calm:
		return 0.0
	var w: float = sqrt(9.8 / maxf(top + 1.8 - travel_y, 2.0))  # a pendulum as long as the ropes
	var dirx: float = signf(drop.x - pick.x) if absf(drop.x - pick.x) > 0.01 else 1.0
	var s: float = 0.0
	var kicks: Array = [[T_LIFT + 0.3, 0.35], [T_TRAVEL + 0.4, -1.0 * dirx], [T_LOWER - 0.2, 0.9 * dirx]]
	for kk: Array in kicks:
		var t0: float = kk[0]
		if at > t0:
			s += SWAY_RAD * float(kk[1]) * sin(w * (at - t0)) * exp(-(at - t0) / 3.2)
	s *= 1.0 - smoothstep(T_LOWER + 0.6, T_DOWN - 0.25, at)  # steadied by hand before it touches
	if at > T_RELEASE + 0.2:
		s += SWAY_RAD * 0.45 * sin(w * 1.4 * (at - T_RELEASE - 0.2)) * exp(-(at - T_RELEASE - 0.2) / 1.6)  # the empty hook
	return s * (1.0 - smoothstep(DURATION - 0.9, DURATION, at))


## How much the ropes hang slack (0 taut .. 1 as found).
func slack_at(at: float) -> float:
	var s: float = slack_amount * (1.0 - smoothstep(T_POWER, T_TAUT, at))
	if at > T_DOWN and at < T_CLEAR:  # a touch of slack as the weight comes off
		s += 0.12 * smoothstep(T_DOWN, T_RELEASE, at) * (1.0 - smoothstep(T_RELEASE, T_RELEASE + 0.6, at))
	return s


## Puts every moving part where it is at time `at` (0 broken .. DURATION settled).
func pose_at(at: float) -> void:
	if _hook == null:
		return
	var hp: Vector2 = hook_path(at)
	var th: float = sway_at(at)
	var pivot_y: float = top + 1.8
	var arm: float = maxf(pivot_y - hp.y, 0.5)
	var trolley_x: float = hp.x
	var hook_o := Vector3(trolley_x + arm * sin(th), pivot_y - arm * cos(th), 0.0)
	# Lying on the fallen plate the block leans over with it; lifted, both hang level (and swing).
	var ask: float = 1.0 - smoothstep(T_LIFT, T_LIFT + 1.6, at)
	var hook_b: Basis = Basis(Vector3.BACK, th) * Basis.from_euler(pick_tilt * 0.6 * ask)
	_trolley.position = Vector3(trolley_x, top, 0)
	_hook.transform = Transform3D(hook_b, hook_o)
	# The plate hangs under the magnets until they let go, then lies on the wagon.
	if at < T_RELEASE:
		_plate.transform = _hook.transform * Transform3D(Basis.from_euler(pick_tilt * 0.4 * ask), Vector3(0, -PLATE_DROP, 0))
	else:
		_plate.transform = Transform3D(Basis(), Vector3(drop.x, drop.y - PLATE_DROP, drop.z))
	# The drum turns with the rope it winds in.
	var rope_in: float = (pick.y - hp.y) + 1.2 * (1.0 - slack_at(at))
	_drum.basis = Basis(Vector3.RIGHT, -rope_in / 0.55)
	# Ropes: sheave on the trolley to the hook block, bowed while slack.
	var sl: float = slack_at(at)
	var k: int = 0
	for rx: float in [-0.35, 0.35]:
		for rz: float in [-0.9, 0.9]:
			var a := Vector3(trolley_x + rx, pivot_y, rz * 0.7)
			var e: Vector3 = _hook.transform * Vector3(rx, 0.95, rz * 0.55)
			var mid: Vector3 = (a + e) * 0.5 + Vector3(rx * 1.4 * sl, -0.3 * sl, signf(rz) * 0.8 * sl) + Vector3(sin(rz * 3.0 + rx) * 0.35 * sl, 0, 0)
			_rope(_ropes[k], a, mid)
			_rope(_ropes[k + 1], mid, e)
			k += 2


static func _rope(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d: Vector3 = b - a
	var l: float = d.length()
	if l < 0.001:
		mi.visible = false
		return
	mi.visible = true
	var y: Vector3 = d / l
	var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x: Vector3 = y.cross(ref).normalized()
	var z: Vector3 = x.cross(y)
	mi.transform = Transform3D(Basis(x, y * l, z), a)


## The middle of the move (world): where a camera should look.
func focus_point() -> Vector3:
	return global_transform * Vector3((pick.x + drop.x) * 0.5, 3.0, 0.0)


## For tests and tools: the hook's and the plate's positions in the gantry's frame.
func hook_position() -> Vector3:
	return _hook.position if _hook else Vector3.ZERO


func plate_transform() -> Transform3D:
	return _plate.transform if _plate else Transform3D.IDENTITY


## Every rope runs from the trolley's sheave line to the hook block, its two pieces joined: hook,
## ropes and load stay connected in every pose.
func rope_ends_connected(tol: float = 0.02) -> bool:
	if _ropes.size() != 8:
		return false
	var k: int = 0
	for rx: float in [-0.35, 0.35]:
		for rz: float in [-0.9, 0.9]:
			var a: Transform3D = _ropes[k].transform
			var b: Transform3D = _ropes[k + 1].transform
			var want_a := Vector3(_trolley.position.x + rx, top + 1.8, rz * 0.7)
			var want_e: Vector3 = _hook.transform * Vector3(rx, 0.95, rz * 0.55)
			if a.origin.distance_to(want_a) > tol or (a.origin + a.basis.y).distance_to(b.origin) > tol \
					or (b.origin + b.basis.y).distance_to(want_e) > tol:
				return false
			k += 2
	return true


## True while the plate hangs on the magnets (it moves with the hook).
func plate_on_hook(tol: float = 0.02) -> bool:
	return (_hook.transform.affine_inverse() * _plate.transform.origin).distance_to(Vector3(0, -PLATE_DROP, 0)) < tol
