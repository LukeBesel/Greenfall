class_name SignalDome
extends Node3D
## Signal Heights' star-chart house wakes (issue 98, V01). Asleep, the observatory's dome is parked
## with its slit turned away from the yard, the shutter shut over it and the telescope stood upright
## in its fork: a closed copper bowl with holes in it. When the base wakes in play the dome's drive
## takes up (a small hesitation on the bogies), the dome turns slowly round on its rail until the slit
## faces out over the yard, the shutter rolls up and over the crown onto the back of the dome, and the
## telescope comes down out of its park to a working elevation in the slit: the dome then stands
## still, open, the tube's mouth showing against the warm lamp inside. That is the settled pose a
## repaired or restored base always shows.
##
## Everything is a pure function of one time t (pose_at): t = 0 parked, t = DURATION settled. A
## loaded or streamed-in base that is already powered shows pose_at(DURATION); only a live broken ->
## powered change plays the move (signal_heights.gd set_state). Nothing runs once it has settled:
## no idle motion, no per-frame work.
##
## Frame: the observatory's own (origin on the ground at the drum's centre, +z towards the yard
## through the portico), the frame signal_heights.gd builds the drum in. The dome turns about the
## drum's axis; the slit is centred on the dome's own +z.

signal settled

const DURATION: float = 18.0
const T_POWER: float = 0.8    # the drive comes on (a beat after the base wakes)
const T_TURN0: float = 1.5    # the dome starts round
const T_TURN1: float = 11.5   # ...and stops with the slit over the yard
const T_OPEN0: float = 11.9   # the shutter starts up
const T_OPEN1: float = 14.9   # ...and lies on the back of the dome
const T_TILT0: float = 14.6   # the telescope leaves its park
const T_TILT1: float = 17.6   # ...and stops at its working elevation
## The slit, as angles from the dome's +z horizon up over the crown (rad): the shutter covers it.
const SLIT_LO: float = deg_to_rad(6.0)
const SLIT_HI: float = deg_to_rad(96.0)
## The shutter rolls this far back over the crown (rad): from [LO, HI] to [LO + OPEN, HI + OPEN].
const SHUTTER_OPEN: float = deg_to_rad(84.0)
const SLIT_HALF_W: float = 0.75     # m (a 1.5 m slit)
const SQUASH: float = 0.92          # the dome is a touch flatter than a half sphere
const PIVOT_Y: float = 1.5          # the telescope's elevation axis above the dome's base ring
const PIER_Z: float = 1.0           # ...and towards the slit (the pier stands forward on the turning floor)
const PARK_EL: float = PI * 0.5     # parked straight up
## Past this distance (m) from the camera the move is not played: the dome goes to its settled pose.
const FAR_M: float = 160.0

var radius: float = 5.4
var base_y: float = 6.15            # the dome's base ring above the ground (top of the drum's cornice)
var park_az: float = deg_to_rad(165.0)  # slit turned away from the yard
var work_az: float = deg_to_rad(14.0)   # slit out over the yard, a little to one side
var work_el: float = deg_to_rad(30.0)   # the telescope's working elevation: low, its mouth fills the slit
var played: int = 0                 # times the move started (once per live repair)

var t: float = DURATION
var playing: bool = false
var _dome: Node3D      # turns (azimuth)
var _shell: Node3D     # the copper shell, squashed
var _shutter: Node3D   # rolls about the dome's x axis (inside the shell's squash)
var _tube: Node3D      # tilts about the fork's x axis (outside the squash: keeps its shape)
var _holes: Array[MeshInstance3D] = []
var _shut_clunk: bool = false
var _calm: bool = false  # reduced motion: no hesitation, no settle


## Builds the moving parts. `make` returns a KitMesh.Builder for a seed; `add(builder, lo, hi)`
## turns one into a MeshInstance3D in the base's look, registered for the level groups lo..hi
## (town_look.gd _parts, so the state's materials and visibility apply). It is moved under this node.
func setup(make: Callable, add: Callable, seed_: int) -> void:
	var R: float = radius
	_dome = Node3D.new()
	_dome.name = "Dome"
	_dome.position = Vector3(0, base_y, 0)
	add_child(_dome)
	_shell = Node3D.new()
	_shell.name = "Shell"
	_shell.scale = Vector3(1.0, SQUASH, 1.0)
	_dome.add_child(_shell)
	# The shell: two caps either side of the slit, the strip behind the crown and the lip under it.
	var sb: KitMesh.Builder = make.call(seed_)
	for side: float in [1.0, -1.0]:
		sb.add("paint:dome", KitMesh.lathe(_cap_profile(R, SLIT_HALF_W, false), 24, 180.0), _about_x(side, 0.0))
		sb.add("dark_steel", KitMesh.lathe(_cap_profile(R - 0.12, SLIT_HALF_W, true), 16, 180.0), _about_x(side, 0.0))
	for span: Vector2 in [Vector2(SLIT_HI, PI), Vector2(0.0, SLIT_LO)]:
		var arc: float = rad_to_deg(span.y - span.x)
		sb.add("paint:dome", KitMesh.lathe(_band_profile(R, SLIT_HALF_W, false), maxi(2, int(arc / 8.0)), arc), _about_x(1.0, span.x))
		sb.add("dark_steel", KitMesh.lathe(_band_profile(R - 0.12, SLIT_HALF_W, true), maxi(2, int(arc / 8.0)), arc), _about_x(1.0, span.x))
	# The slit's jambs (the shell's thickness) and the shutter's two rails, crown to back horizon.
	for side2: float in [1.0, -1.0]:
		var ro: float = sqrt(R * R - SLIT_HALF_W * SLIT_HALF_W) + 0.01
		var ri: float = ro - 0.13
		var jp := PackedVector3Array([Vector3(ri, side2 * SLIT_HALF_W, 0), Vector3(ro, side2 * SLIT_HALF_W, 0)])
		if side2 < 0.0:
			jp.reverse()  # each jamb faces into the slit
		sb.add("dark_steel", KitMesh.lathe(jp, 12, rad_to_deg(SLIT_HI - SLIT_LO)), _about_x(1.0, SLIT_LO))
		var rail := PackedVector3Array()
		var h0: float = side2 * (SLIT_HALF_W + 0.24)
		var h1: float = side2 * (SLIT_HALF_W + 0.36)
		for h: float in ([h1, h0] if side2 < 0.0 else [h0, h1]):  # rising h: faces out
			rail.append(Vector3(sqrt((R + 0.07) * (R + 0.07) - h * h), h, 0))
		sb.add("paint:iron", KitMesh.lathe(rail, 22, 180.0), _about_x(1.0, 0.0))
	# Work lamps down the inside of the slit's jambs: dark while the base sleeps, warm once powered,
	# so the open slit reads from the yard as a lit seam.
	for side3: float in [1.0, -1.0]:
		for k: int in 6:
			var p3: float = SLIT_LO + (SLIT_HI - SLIT_LO) * (float(k) + 0.5) / 6.0 * 0.8
			var rr: float = sqrt(R * R - SLIT_HALF_W * SLIT_HALF_W) - 0.2
			sb.box("trim:warm", Vector3(0.06, 0.1, 0.42), Transform3D(Basis(Vector3.RIGHT, -p3), Vector3(side3 * (SLIT_HALF_W + 0.02), sin(p3) * rr, cos(p3) * rr)), 0.01)
	# The base ring the dome turns on (it rides the drum's eight bogies).
	var ring := PackedVector3Array([Vector3(R + 0.16, -0.02, 0), Vector3(R + 0.16, 0.3, 0), Vector3(R - 0.05, 0.3, 0)])
	var ringb: KitMesh.Builder = make.call(seed_ + 1)
	ringb.add("dark_steel", KitMesh.lathe(ring, 32), Transform3D.IDENTITY)
	for k: int in 12:  # bolted segments so the turn reads on the ring
		var a: float = TAU * k / 12.0
		ringb.box("paint:iron", Vector3(0.14, 0.26, 0.1), Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * (R + 0.2), 0.14, cos(a) * (R + 0.2))), 0.01)
	_own(add.call(sb, 1, 5), _shell)
	_own(add.call(ringb, 1, 5), _dome)
	# The shutter: a curved band over the slit with transverse ribs and a handle bar at its lip.
	_shutter = Node3D.new()
	_shutter.name = "Shutter"
	_shell.add_child(_shutter)
	var hb: KitMesh.Builder = make.call(seed_ + 2)
	var sw: float = SLIT_HALF_W + 0.3  # over the rails it runs on
	var arc2: float = rad_to_deg(SLIT_HI - SLIT_LO) + 3.0
	hb.add("paint:dome", KitMesh.lathe(_band_profile(R + 0.11, sw, false), 14, arc2), _about_x(1.0, SLIT_LO - deg_to_rad(1.5)))
	hb.add("dark_steel", KitMesh.lathe(_band_profile(R + 0.085, sw, true), 10, arc2), _about_x(1.0, SLIT_LO - deg_to_rad(1.5)))
	for k: int in 7:
		var p: float = SLIT_LO + (SLIT_HI - SLIT_LO) * (float(k) + 0.5) / 7.0
		hb.box("paint:iron", Vector3(sw * 2.0 + 0.06, 0.12, 0.1), Transform3D(Basis(Vector3.RIGHT, -p), Vector3(0, sin(p) * (R + 0.16), cos(p) * (R + 0.16))), 0.01)
	hb.box("dark_steel", Vector3(sw * 2.0 + 0.2, 0.16, 0.16), Transform3D(Basis(Vector3.RIGHT, -SLIT_LO), Vector3(0, sin(SLIT_LO) * (R + 0.16), cos(SLIT_LO) * (R + 0.16))), 0.02)
	_own(add.call(hb, 1, 5), _shutter)
	# Weather holes in the copper (broken only): on the back of the dome, the side the parked dome
	# turns to the yard; they ride with the shell.
	var holes: KitMesh.Builder = make.call(seed_ + 3)
	for k: int in 5:
		var a2: float = PI + deg_to_rad(-55.0 + k * 27.0)
		var e: float = deg_to_rad(18.0 + float((k * 7) % 5) * 9.0)
		var q := Vector3(sin(a2) * cos(e), sin(e), cos(a2) * cos(e)) * (R + 0.03)
		holes.box("dark_steel", Vector3(1.1 - k * 0.08, 0.8 + (k % 2) * 0.25, 0.08), Transform3D(Basis.looking_at(q.normalized(), Vector3.UP), q), 0.01)
	var hmi: MeshInstance3D = add.call(holes, 1, 1)
	_own(hmi, _shell)
	_holes.append(hmi)
	# The telescope: a fork on the turning floor (it turns with the dome), the tube on its axis.
	var fb: KitMesh.Builder = make.call(seed_ + 4)
	fb.cyl("paint:iron", 0.7, 0.6, Transform3D(Basis(), Vector3(0, 0.0, PIER_Z)), 0.05, 14)
	for s: float in [-1.0, 1.0]:
		fb.box("paint:iron", Vector3(0.22, PIVOT_Y - 0.4, 0.5), Transform3D(Basis(), Vector3(s * 0.85, 0.6 + (PIVOT_Y - 0.6) * 0.5, PIER_Z)), 0.04)
		fb.cyl("dark_steel", 0.2, 0.2, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(s * 0.9, PIVOT_Y, PIER_Z)), 0.02, 10)
	fb.box("trim:warm", Vector3(0.36, 0.22, 0.12), Transform3D(Basis(), Vector3(0, 0.45, PIER_Z - 0.72)), 0.02)  # the night lamp
	_own(add.call(fb, 1, 5), _dome)
	_tube = Node3D.new()
	_tube.name = "Tube"
	_tube.position = Vector3(0, PIVOT_Y, PIER_Z)
	_dome.add_child(_tube)
	var tb: KitMesh.Builder = make.call(seed_ + 5)
	tb.cyl("paint:awn_cream", 0.5, 4.5, Transform3D(Basis(), Vector3(0, -1.5, 0)), 0.06, 14)
	tb.cyl("dark_steel", 0.56, 0.36, Transform3D(Basis(), Vector3(0, 2.7, 0)), 0.04, 14)    # dew cap
	tb.cyl("paint:iron", 0.55, 0.3, Transform3D(Basis(), Vector3(0, -0.2, 0)), 0.03, 14)    # cradle band
	tb.cyl("dark_steel", 0.62, 0.3, Transform3D(Basis(), Vector3(0, -1.6, 0)), 0.04, 14)    # the back end
	tb.cyl("paint:iron", 0.12, 0.9, Transform3D(Basis(), Vector3(0.62, 0.6, 0)), 0.02, 8)  # finder scope
	tb.box("paint:iron", Vector3(0.12, 0.1, 0.4), Transform3D(Basis(), Vector3(0.52, 0.9, 0)), 0.01)
	tb.box("dark_steel", Vector3(1.6, 0.18, 0.18), Transform3D(Basis(), Vector3(0, 0, 0)), 0.02)  # trunnion axle
	_own(add.call(tb, 1, 5), _tube)
	set_process(false)


## A spherical cap's profile (lathe about its own y, later laid along the dome's x): from the slit
## edge (height w) to the pole. Inside: reversed, so it faces in.
static func _cap_profile(R: float, w: float, inside: bool) -> PackedVector3Array:
	var p := PackedVector3Array()
	for k: int in 9:
		var h: float = lerpf(w, R, float(k) / 8.0)
		p.append(Vector3(sqrt(maxf(R * R - h * h, 0.0)), h, 0))
	if inside:
		p.reverse()
	return p


## A band of the sphere |x| < w (lathe about its own y, later laid along the dome's x).
static func _band_profile(R: float, w: float, inside: bool) -> PackedVector3Array:
	var p := PackedVector3Array()
	for k: int in 5:
		var h: float = lerpf(-w, w, float(k) / 4.0)
		p.append(Vector3(sqrt(R * R - h * h), h, 0))
	if inside:
		p.reverse()
	return p


## Lays a lathe (made about its own y) along the dome's x axis (side +1: towards +x, -1: -x), its
## sweep starting at the +z horizon plus `from` (rad) and running up over the crown towards -z.
static func _about_x(side: float, from: float) -> Transform3D:
	var m: Basis
	if side > 0.0:
		m = Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))     # lathe x -> +z, y -> +x, z -> +y
	else:
		m = Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0))   # lathe x -> -z, y -> -x, z -> +y
	if side > 0.0:
		return Transform3D(m * Basis(Vector3.UP, -from), Vector3.ZERO)
	return Transform3D(m, Vector3.ZERO)


func _own(mi: MeshInstance3D, parent: Node3D) -> void:
	if mi.get_parent():
		mi.get_parent().remove_child(mi)
	mi.transform = Transform3D.IDENTITY
	parent.add_child(mi)


# --- Playing ---------------------------------------------------------------------------------------

## The parked pose (slit away, shutter shut, tube upright). Stops a move in progress.
func show_parked() -> void:
	_stop_at(0.0)


## The working pose, at once (a load, a base streamed back in, a far base, a repeated update).
func show_settled() -> void:
	_stop_at(DURATION)


## Starts the move from the parked pose. Does nothing while it plays or once it has settled
## (repeated state updates never replay it). A far base settles at once.
func play() -> void:
	if playing or t >= DURATION and played > 0:
		return
	if _too_far():
		print("[base-restart] signal_heights: woken out of sight, settled at once")
		show_settled()
		return
	played += 1
	_calm = _reduced_motion()
	t = 0.0
	_shut_clunk = false
	playing = true
	pose_at(t)
	set_process(true)
	print("[base-restart] signal_heights: the dome turns (%.0f -> %.0f deg, %s)" % [rad_to_deg(park_az), rad_to_deg(work_az), "reduced motion" if _calm else "with a hesitation"])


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
		print("[base-restart] signal_heights: dome open, telescope on its sightline")
		settled.emit()


func _sounds(t0: float, t1: float) -> void:
	if not is_inside_tree() or not has_node("/root/Audio"):
		return
	if t0 < T_OPEN1 and t1 >= T_OPEN1 and not _shut_clunk:
		_shut_clunk = true
		Audio.play_machine("clunk", _shutter, 0.7, -9.0)  # the shutter comes home on its stops, once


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


## The dome's azimuth (rad) at time `at`. A heavy ring on old bogies: the drive takes up, the dome
## creeps a degree and stops, then goes; it slows into its stop. No overshoot.
func az_at(at: float) -> float:
	var k: float = _ease((at - T_TURN0) / (T_TURN1 - T_TURN0))
	var a: float = lerpf(park_az, work_az, k)
	if not _calm and at > T_POWER and at < T_TURN0 + 0.6:
		# the hesitation: a creep of about a degree towards the move, held, as the drive takes the load
		var c: float = smoothstep(T_POWER, T_POWER + 0.35, at) * (1.0 - smoothstep(T_POWER + 0.45, T_TURN0, at))
		a += signf(work_az - park_az) * deg_to_rad(1.1) * c
	return a


## How far the shutter has rolled back (0 shut .. 1 open).
func open_at(at: float) -> float:
	return _ease((at - T_OPEN0) / (T_OPEN1 - T_OPEN0))


## The telescope's elevation (rad) at time `at`: from upright in its park to the working elevation.
func el_at(at: float) -> float:
	return lerpf(PARK_EL, work_el, _ease((at - T_TILT0) / (T_TILT1 - T_TILT0)))


## Puts every moving part where it is at time `at` (0 parked .. DURATION settled).
func pose_at(at: float) -> void:
	if _dome == null:
		return
	_dome.basis = Basis(Vector3.UP, az_at(at))
	_shutter.basis = Basis(Vector3.RIGHT, -SHUTTER_OPEN * open_at(at))
	_tube.basis = Basis(Vector3.RIGHT, PI * 0.5 - el_at(at))


## The open slit's middle (world): where a camera should look.
func focus_point() -> Vector3:
	return global_transform * (Vector3(0, base_y, 0) + Basis(Vector3.UP, work_az) * Vector3(0, radius * 0.55, radius * 0.5))


## For tests and tools: the telescope's pointing in the observatory frame and its mouth.
func tube_dir() -> Vector3:
	return (_dome.basis * _tube.basis * Vector3.UP).normalized() if _tube else Vector3.UP


func tube_mouth() -> Vector3:
	return _dome.transform * _tube.transform * Vector3(0, 3.06, 0) if _tube else Vector3.ZERO


func dome_az() -> float:
	return az_at(t)


func shutter_open() -> float:
	return open_at(t)
