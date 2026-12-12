class_name CraneCourtSection
extends Node3D
## Crane Court's installed section (issue 98, V06): the first finished slice of the bare frame in
## the play view. Two structural bays of one storey (floor 1: above the site huts' container, below
## where the play camera's view ends), on the frame's scaffolded face: four curtain-wall units,
## spandrel bands, a head cap, a room behind.
##
## Asleep (broken): three units are fixed but dead (dull glass, no light behind it); the fourth, the
## right-hand one, hangs off its one fixed bracket (top right), slewed out of square, its free corner
## dropped, standing proud of the frame line. On a live wake the unit is jacked up level about that bracket (slow,
## steady, it seats with one clunk), drawn home into the frame line (a second, softer clunk), then the
## section comes on bay by bay: the ceiling strips behind the glass and the warm glass itself.
## Settled: a finished, lit storey of glass in the grey frame, what the whole building becomes
## when the base is restored (the restored skin then replaces it).
## Unlike Gantry Works' plate lift nothing is carried: the outcome is a part of the building finished
## in place.
##
## Pure pose_at(t) (0 broken .. DURATION settled), the same rules as bus_depot_bay.gd and
## art/base-restarts' gantry_lift.gd: only a live broken -> powered change plays it.
##
## Frame: origin on the ground at the section's middle (on a column line), on the frame's face line (the curtain wall's
## plane); +z out of the building (towards the scaffold and the street), x along the face.

signal settled

const DURATION: float = 9.0
const T_JACK0: float = 0.9     # the unit starts to come up level about its bracket
const T_JACK1: float = 3.4     # level: clunk
const T_HOME0: float = 3.8     # drawn in to the frame line
const T_HOME1: float = 5.0     # home: soft clunk
const T_FLOOR1: float = 5.8    # the right bay lights (behind the unit that went home)
const T_FLOOR2: float = 6.8    # then the left bay
const FAR_M: float = 160.0

const FLOOR_H: float = 3.4
const ASKEW: float = 0.16      # rad in the face's plane (free corner ~0.3 m low)
const PROUD: float = 0.15      # m the hanging unit stands out of the frame line (the scaffold is 0.25 m further out)

var bay_w: float = 3.8         # between column faces (set before setup)
var y0: float = FLOOR_H        # the storey's floor (floor 1)
var played: int = 0
var t: float = DURATION
var playing: bool = false

var _state: String = "broken"
var _calm: bool = false
var _sounded: Array = [false, false]
var _fixed: Array[MeshInstance3D] = []      # frame of the section, coping, spandrels (state paint)
var _units: Array[Node3D] = []              # 4 units: [lower L, lower R, upper L, upper R]
var _glass: Array[MeshInstance3D] = []      # glass per unit (powered per bay)
var _strips: Array[MeshInstance3D] = []     # ceiling strips: [right bay, left bay]
var _lit: Array = [null, null]


func setup(palette: Dictionary, seed_: int) -> void:
	var W: float = bay_w * 2.0
	var uw: float = W / 4.0
	var uh: float = FLOOR_H - 0.45   # the spandrel bands cover the slab edges
	# Fixed: spandrel bands over the two slab edges, side closers, the interior (a back wall 2.6 m in,
	# a desk and shelving per bay, so the lit glass has a room behind it).
	var fb := KitMesh.Builder.new(seed_, palette)
	for f: int in 2:
		fb.box("paint:spandrel", Vector3(W + 0.3, 0.45, 0.16), KitMesh.xf(Vector3(0, y0 + float(f) * FLOOR_H + 0.25, 0)), 0.01)
	fb.box("steel", Vector3(W + 0.4, 0.08, 0.24), KitMesh.xf(Vector3(0, y0 + FLOOR_H + 0.5, 0.02)), 0.01)  # head cap
	for s: float in [-1.0, 1.0]:
		fb.box("steel", Vector3(0.12, FLOOR_H, 0.18), KitMesh.xf(Vector3(s * (W * 0.5 + 0.08), y0 + FLOOR_H * 0.5 + 0.25, 0)), 0.01)
	var yb: float = y0 + 0.3
	fb.box("paint:board", Vector3(W, FLOOR_H - 0.3, 0.12), KitMesh.xf(Vector3(0, yb + (FLOOR_H - 0.3) * 0.5, -2.6)), 0.01)
	for h: int in 2:
		var cx: float = (float(h) - 0.5) * bay_w
		fb.box("paint:timber", Vector3(1.5, 0.75, 0.7), KitMesh.xf(Vector3(cx - 0.3, yb + 0.375, -1.7)), 0.02)
		fb.box("paint:hut", Vector3(0.9, 1.7, 0.4), KitMesh.xf(Vector3(cx + 1.0, yb + 0.85, -2.35)), 0.02)
	_fixed.append(_mesh(fb, "SectionFixed", self))
	# Ceiling strips, one per bay: [right bay, left bay] (they light in that order).
	for h2: int in 2:
		var sb := KitMesh.Builder.new(seed_ + 10 + h2, palette)
		var cx2: float = bay_w * 0.5 if h2 == 0 else -bay_w * 0.5
		var yc: float = y0 + FLOOR_H - 0.05
		for z: float in [-0.9, -1.9]:
			sb.box("dark_steel", Vector3(bay_w - 0.8, 0.06, 0.22), KitMesh.xf(Vector3(cx2, yc, z)), 0.005)
			sb.box("trim:warm", Vector3(bay_w - 0.9, 0.025, 0.14), KitMesh.xf(Vector3(cx2, yc - 0.04, z)), 0.003)
		_strips.append(_mesh(sb, "Strip%d" % h2, self))
	# The four units side by side: a frame (mullions, transoms) and the glass; each its own node,
	# its origin at the top corner bracket it hangs from (unit 3, the right one: its top right).
	for k: int in 4:
		var u := Node3D.new()
		u.name = "Unit%d" % k
		add_child(u)
		_units.append(u)
		var ub := KitMesh.Builder.new(seed_ + 20 + k, palette)
		var sx: float = _side(k)
		for e: float in [0.0, uw]:
			ub.box("steel", Vector3(0.08, uh, 0.14), KitMesh.xf(Vector3(sx * (e + (0.04 if e == 0.0 else -0.04)), -uh * 0.5, 0)), 0.005)
		for yy: float in [0.035, uh - 0.035, uh * 0.62]:
			ub.box("steel", Vector3(uw, 0.07, 0.13), KitMesh.xf(Vector3(sx * uw * 0.5, -yy, 0)), 0.005)
		ub.box("dark_steel", Vector3(0.14, 0.14, 0.24), KitMesh.xf(Vector3(sx * 0.1, 0.02, -0.06)), 0.01)  # the bracket
		_fixed.append(_mesh(ub, "UnitFrame%d" % k, u))
		var gb := KitMesh.Builder.new(seed_ + 30 + k, palette)
		gb.box("glass", Vector3(uw - 0.1, uh - 0.1, 0.03), KitMesh.xf(Vector3(sx * uw * 0.5, -uh * 0.5, -0.01)), 0.0)
		_glass.append(_mesh(gb, "UnitGlass%d" % k, u))
	set_process(false)


## Which way unit k's body runs from its bracket (+1: to +x).
static func _side(k: int) -> float:
	return -1.0 if k == 3 else 1.0


func _mesh(b: KitMesh.Builder, nm: String, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = b.commit()
	parent.add_child(mi)
	return mi


## The bracket of unit k (local): where its frame hangs from.
func bracket(k: int) -> Vector3:
	var W: float = bay_w * 2.0
	var x: float = W * 0.5 if k == 3 else -W * 0.5 + float(k) * W / 4.0
	return Vector3(x, y0 + FLOOR_H + 0.025, 0.0)


# --- State and playing ---------------------------------------------------------------------------

func set_look(state: String, palette: Dictionary) -> void:
	_state = state
	var powered: bool = state != "broken"
	for mi: MeshInstance3D in _fixed:
		if is_instance_valid(mi):
			KitMat.apply(mi, state, powered, palette)
	_pal = palette
	_lit = [null, null]
	_apply_lamps(t)


var _pal: Dictionary = {}


func show_broken() -> void:
	_stop_at(0.0)


func show_settled() -> void:
	_stop_at(DURATION)


func play() -> void:
	if playing or t >= DURATION and played > 0:
		return
	if _too_far():
		print("[base-restart] crane_court: woken out of sight, settled at once")
		show_settled()
		return
	played += 1
	_calm = _reduced_motion()
	t = 0.0
	_sounded = [false, false]
	playing = true
	pose_at(t)
	set_process(true)
	print("[base-restart] crane_court: the hanging unit is jacked home (%s)" % ("reduced motion" if _calm else "normal"))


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
	if _too_far():
		show_settled()
		return
	var t0: float = t
	t = minf(t + delta, DURATION)
	_sounds(t0, t)
	pose_at(t)
	if t >= DURATION:
		playing = false
		set_process(false)
		print("[base-restart] crane_court: section installed and lit")
		settled.emit()


func _sounds(t0: float, t1: float) -> void:
	if not is_inside_tree() or not has_node("/root/Audio"):
		return
	if t0 < T_JACK1 and t1 >= T_JACK1 and not _sounded[0]:
		_sounded[0] = true
		Audio.play_machine("clunk", _units[3], 1.05, -9.0)  # the unit's second bracket takes it
	if t0 < T_HOME1 and t1 >= T_HOME1 and not _sounded[1]:
		_sounded[1] = true
		Audio.play_machine("clink", _units[3], 0.9, -12.0)  # home in the frame line


func _too_far() -> bool:
	if not is_inside_tree():
		return true
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return false
	return cam.global_position.distance_to(global_position) > FAR_M


static func _reduced_motion() -> bool:
	var s: Variant = Engine.get_main_loop().root.get_node_or_null("/root/Settings") if Engine.get_main_loop() is SceneTree else null
	return s != null and bool(s.get("reduced_motion"))


# --- The pose ------------------------------------------------------------------------------------

static func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))


## The hanging unit's [slew (rad, in the face's plane), proud (m out of the frame line)] at `at`.
func hang_at(at: float) -> Vector2:
	var k: float = clampf((at - T_JACK0) / (T_JACK1 - T_JACK0), 0.0, 1.0)
	# a screw jack: steady, slowing to a crawl as it seats (no overshoot); reduced motion: linear
	var lift: float = k if _calm else 1.0 - pow(1.0 - k, 1.8)
	var home: float = _ease((at - T_HOME0) / (T_HOME1 - T_HOME0))
	return Vector2(ASKEW * (1.0 - lift), PROUD * (1.0 - home))


## Lamp states: [right bay (the hung unit's), left bay] (dark while the base sleeps).
func lamps_at(at: float) -> Array:
	if _state == "broken":
		return [false, false]
	return [at >= T_FLOOR1, at >= T_FLOOR2]


func pose_at(at: float) -> void:
	if _units.is_empty():
		return
	for k: int in 4:
		var u: Node3D = _units[k]
		var br: Vector3 = bracket(k)
		if k == 3:
			var h: Vector2 = hang_at(at)
			# the right unit hangs from its top right bracket: its free (left) corner drops
			u.transform = Transform3D(Basis(Vector3.BACK, h.x), br + Vector3(0, 0, h.y))
		else:
			u.transform = Transform3D(Basis(), br)
	_apply_lamps(at)


func _apply_lamps(at: float) -> void:
	var l: Array = lamps_at(at)
	for f: int in 2:
		if l[f] == _lit[f]:
			continue
		if f < _strips.size() and is_instance_valid(_strips[f]):
			KitMat.apply(_strips[f], _state, bool(l[f]), _pal)
		for k: int in ([2, 3] if f == 0 else [0, 1]):
			if k < _glass.size() and is_instance_valid(_glass[k]):
				KitMat.apply(_glass[k], _state, bool(l[f]), _pal)
	_lit = l


# --- For tests and tools ---------------------------------------------------------------------------

func focus_point() -> Vector3:
	return global_transform * Vector3(0, y0 + FLOOR_H * 0.5, 0)


## The hanging unit's four corners (local), and the free corner's drop below level (m).
func unit_corners(k: int) -> Array:
	var u: Transform3D = _units[k].transform
	var uw: float = bay_w * 0.5
	var uh: float = FLOOR_H - 0.45
	var sx: float = _side(k)
	return [u * Vector3(0, 0, 0), u * Vector3(sx * uw, 0, 0), u * Vector3(sx * uw, -uh, 0), u * Vector3(0, -uh, 0)]


func lamp_flags() -> Array:
	return _lit.duplicate()
