class_name LakeLightBoat
extends Node3D
## Lake Light's wake (issue 98 V07): the rowing boat that lay swamped at the jetty is bailed out and
## comes up level at its mooring. Asleep it sits low, rolled over on one side with the lake inside
## it up to its thwarts and its line slack into the water. When the base wakes in play the water in
## it drops (bailed), the boat rises as it lightens and rights itself, the line comes up out of the
## water and takes the strain, and it rocks twice on the swell it made and lies still, afloat with a
## dry bilge. That afloat pose is what a repaired or restored base always shows.
##
## Everything is a pure function of one time t (pose_at): t = 0 swamped, t = DURATION afloat. Only a
## live broken -> powered change plays the move (lake_light.gd set_state); a load, a base streamed back
## in or a repeated update shows the end pose at once. Nothing runs once settled: no idle bobbing.
##
## Frame: the site's (lake_light.gd builds it there); y = 0 is the pad, the lake at water_y.

signal settled

const DURATION: float = 9.0
const T_BAIL0: float = 0.6     # the bailing starts (a beat after the base wakes)
const T_BAIL1: float = 6.0     # ...and the bilge is dry
const T_RIGHT0: float = 1.0    # it starts to right itself
const T_RIGHT1: float = 5.2    # ...and floats level
const T_BOB0: float = 6.0      # the rock it settles out of
const SWAMP_DROP: float = 0.26 # how much lower the swamped boat sits than afloat (m): one gunwale awash
const SWAMP_ROLL: float = deg_to_rad(20.0)
const BOB_M: float = 0.035
const BOB_ROLL: float = deg_to_rad(1.4)
const BOB_PERIOD: float = 1.7
const DRY_H: float = 0.07      # the bilge water left (hull local height): hidden below this
## Past this distance (m) from the camera the move is not played: the boat goes to its end pose.
const FAR_M: float = 160.0

var afloat := Transform3D.IDENTITY  # the boat afloat at its mooring (site frame)
var length: float = 4.2
var roll_side: float = 1.0          # which gunwale goes under while swamped (+1 / -1)
var cleat := Vector3.ZERO           # where its line is made fast on the jetty (site frame)
var water_y: float = -0.25
var played: int = 0

var t: float = DURATION
var playing: bool = false
var _hull: MeshInstance3D
var _water: MeshInstance3D          # the lake inside the hull while swamped
var _rope: Array[MeshInstance3D] = []
var _calm: bool = false


## Builds the hull (K.boat), the water in it and its two-piece mooring line.
func setup(xf: Transform3D, l: float, hull: String, side: float, p_cleat: Vector3, _out_d: Vector3, p_water_y: float, seed_: int, state: String, powered: bool) -> void:
	afloat = xf
	length = l
	roll_side = side
	cleat = p_cleat
	water_y = p_water_y
	var K = load("res://planet/sites/character/green_kit.gd")
	var hb := KitMesh.Builder.new(seed_)
	K.boat(hb, Transform3D.IDENTITY, l, hull)
	_hull = MeshInstance3D.new()
	_hull.name = "Hull"
	_hull.mesh = hb.commit()
	add_child(_hull)
	# the lake inside the hull: a flat oval, sized to the hull at the water's height each frame
	var wb := KitMesh.Builder.new(seed_ + 1)
	wb.cyl("paint:#22404c", 1.0, 0.02, Transform3D(Basis(), Vector3(0, -0.01, 0)), 0.0, 16)
	_water = MeshInstance3D.new()
	_water.name = "Bilge"
	_water.mesh = wb.commit()
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)
	var rb := KitMesh.Builder.new(seed_ + 2)
	rb.rod("paint:#b8a27a", Vector3.ZERO, Vector3.UP, 0.02, 4)
	var rope_mesh: ArrayMesh = rb.commit()
	for k: int in 2:
		var mi := MeshInstance3D.new()
		mi.name = "Line%d" % k
		mi.mesh = rope_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_rope.append(mi)
	refresh(state, powered)
	set_process(false)


## The base's paint on the boat and its line (the bilge water keeps its own colour).
func refresh(state: String, powered: bool) -> void:
	if _hull == null:
		return
	KitMat.apply(_hull, state, powered)
	for mi: MeshInstance3D in _rope:
		KitMat.apply(mi, state, powered)
	KitMat.apply(_water, "repaired", false)


# --- Playing ---------------------------------------------------------------------------------------

func show_swamped() -> void:
	_stop_at(0.0)


func show_settled() -> void:
	_stop_at(DURATION)


## Starts the bailing from the swamped pose. Does nothing while it plays or once it has settled
## (repeated state updates never replay it). A far base settles at once.
func play() -> void:
	if playing or t >= DURATION and played > 0:
		return
	if _too_far():
		print("[base-restart] lake_light: woken out of sight, the boat is afloat at once")
		show_settled()
		return
	played += 1
	_calm = _reduced_motion()
	t = 0.0
	playing = true
	pose_at(t)
	set_process(true)
	print("[base-restart] lake_light: the swamped boat is bailed out (%s)" % ("reduced motion" if _calm else "with a rock"))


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
	t = minf(t + delta, DURATION)
	pose_at(t)
	if t >= DURATION:
		playing = false
		set_process(false)
		print("[base-restart] lake_light: the boat lies afloat at its mooring")
		settled.emit()


func _too_far() -> bool:
	if not is_inside_tree():
		return true
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return false
	return cam.global_position.distance_to(global_transform * afloat.origin) > FAR_M


static func _reduced_motion() -> bool:
	var s: Variant = Engine.get_main_loop().root.get_node_or_null("/root/Settings") if Engine.get_main_loop() is SceneTree else null
	return s != null and bool(s.get("reduced_motion"))


# --- The pose --------------------------------------------------------------------------------------

static func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))


## How far the boat has come up (0 swamped .. 1 afloat).
func rise_at(at: float) -> float:
	return _ease((at - T_BAIL0) / (T_BAIL1 - T_BAIL0))


## The rock it settles out of: [heave m, roll rad]; zero under reduced motion and by the end.
func bob_at(at: float) -> Vector2:
	if _calm or at <= T_BOB0:
		return Vector2.ZERO
	var u: float = at - T_BOB0
	var w: float = TAU / BOB_PERIOD
	var fade: float = exp(-u / 1.0) * (1.0 - smoothstep(DURATION - 0.8, DURATION, at))
	return Vector2(BOB_M * sin(w * u) * fade, BOB_ROLL * roll_side * sin(w * u + 0.9) * fade)


## The boat's roll (rad, about its length) at `at`.
func roll_at(at: float) -> float:
	return roll_side * SWAMP_ROLL * (1.0 - _ease((at - T_RIGHT0) / (T_RIGHT1 - T_RIGHT0))) + bob_at(at).y


## The boat's transform (site frame) at `at`.
func hull_at(at: float) -> Transform3D:
	var y: float = -SWAMP_DROP * (1.0 - rise_at(at)) + bob_at(at).x
	return Transform3D(afloat.basis * Basis(Vector3.BACK, roll_at(at)), afloat.origin + Vector3(0, y, 0))


## Hull half-width at a local height (the K.boat profile).
static func _half_w(h: float) -> float:
	if h <= 0.05:
		return lerpf(0.0, 0.45, clampf(h / 0.05, 0.0, 1.0))
	if h <= 0.45:
		return lerpf(0.45, 0.62, (h - 0.05) / 0.4)
	return lerpf(0.62, 0.66, clampf((h - 0.45) / 0.1, 0.0, 1.0))


## The water inside the hull, as a height in the hull's frame (the lake's while swamped, bailed down).
func bilge_at(at: float) -> float:
	var hx: Transform3D = hull_at(at)
	var lake_local: float = clampf(water_y - hx.origin.y, 0.0, 0.5)
	return lerpf(lake_local, 0.0, _ease((at - T_BAIL0 + 0.2) / (T_BAIL1 - 0.6 - T_BAIL0)))


func pose_at(at: float) -> void:
	if _hull == null:
		return
	var hx: Transform3D = hull_at(at)
	_hull.transform = hx
	var bh: float = bilge_at(at)
	_water.visible = bh > DRY_H
	if _water.visible:
		# level in the world, inside the hull: an oval a little inside the hull at that height
		var hw: float = _half_w(bh) * 0.86
		var c: Vector3 = hx * Vector3(0, bh, 0)
		_water.transform = Transform3D(Basis(Vector3.UP, afloat.basis.get_euler().y).scaled(Vector3(hw, 1.0, hw * length / 1.32 * 0.92)), c)
	# The line: cleat to the bow ring, sagging into the lake while slack, taut once afloat.
	var bow: Vector3 = hx * Vector3(0, 0.5, minf(1.8, length * 0.42))
	var slack: float = 1.0 - rise_at(at)
	var mid: Vector3 = (cleat + bow) * 0.5
	mid.y = lerpf(mid.y - 0.12, water_y - 0.25, slack)
	_rod(_rope[0], cleat, mid)
	_rod(_rope[1], mid, bow)


static func _rod(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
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


## For tests and tools.
func focus_point() -> Vector3:
	return global_transform * (afloat.origin + Vector3(0, 0.4, 0))


func hull_transform() -> Transform3D:
	return _hull.transform if _hull else Transform3D.IDENTITY


func line_ends() -> Array[Vector3]:
	return [_rope[0].transform.origin, _rope[0].transform.origin + _rope[0].transform.basis.y, _rope[1].transform.origin, _rope[1].transform.origin + _rope[1].transform.basis.y]


func bilge_shown() -> bool:
	return _water != null and _water.visible
