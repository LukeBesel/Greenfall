class_name FaunaClip
extends Node
## [wildlife] Dev, for rendered clips of the animals on the globe (golden-hour showcase GIFs): a held,
## slow camera on one animal (a glasswing pair's circle, the longback's water, a driftbell group) and
## Lumi walking up to it and away again. Positions are the hub frame's (Fauna's local metres, +Y up),
## converted at the edges, so it works anywhere on the globe (--fauna-look's camera is flat-game only).
##   --fauna-clip=SPECIES[,K]   the subject: the K-th nearest of that species to Lumi (default 0);
##       SP1+SP2+.. with --clip-survey: each in turn
##   --clip-at=S                Fauna seconds before it picks the subject (default 3; then waits up to 40 s for one)
##   --clip-cam=DIST,HEIGHT,AZ[,AIM[,FOV]]   the eye DIST m back from the subject along the ground and
##       HEIGHT m over the subject's ground (the water line at sea), looking at AIM m over that ground
##       (default: the subject's middle; a glasswing pair: their height); AZ in degrees turns the view
##       from --clip-ref's way (+ = to the left); FOV (vertical) default 40
##   --clip-cam-SPECIES=...     the same for one species of a survey's list (DIST, HEIGHT, AIM; AZ is the survey's)
##   --clip-ref=sun|lumi        AZ 0 looks toward the sun (default) / from Lumi toward the subject
##   --clip-side=M              the eye M m to the right of that line (default 0)
##   --clip-drift=DEG_S         the eye circles the subject this slowly (default 0: held)
##   --clip-lumi=GAP,AZ         Lumi GAP m from the subject (AZ like the camera's, from the subject), facing it
##   --clip-walk=T1,T2[,STOP[,SPEED]]  Lumi walks up to STOP m (default 1.5) from the subject T1 s after
##       the set-up and back to where he stood at T2 s; SPEED: share of his own (default 0.4)
##   --clip-up=S                a longback subject starts up S s after the set-up (its next surfacing)
##   --clip-survey=N[,VIEWS]    every N frames the next of VIEWS (default 8) views round the subject
##       (AZ += 360 / VIEWS), then the next species of the list
##   --clip-clean=RINGS,LEVEL   cleans round Lumi once the hub's animals are set up (after
##       --fauna-sea-shore has moved him), as --life-clean does (add --life-grown)
## At --clip-at the plan runs at once and every animal is simply there (no walk-ins, no fade), the
## Bloom Core's story beats are kept from starting, and every 2D layer (HUD, cards, toasts) is hidden.
## While a clip runs every animal updates every frame (far ones skip frames in play, which shows as
## steps at 15 fps). `[clip]` lines give the frame the camera took over (Engine process frames).

static var claimed: bool = false
static var smooth: bool = false

var fa: Fauna
var subject: Fauna.Animal
var cam: Camera3D
var _t: float = 0.0  # seconds since the set-up
var _az: float = 0.0  # degrees, from the reference way
var _ref := Vector3.FORWARD  # the reference way (local, flat)
var _input: ClipInput
var _old_input: InputSource
var _lumi_home := Vector3.INF
var _walk: Array = []  # [t1, t2, stop, speed]
var _survey_n: int = 0
var _survey_k: int = 0
var _survey_views: int = 8
var _si: int = 0  # which species of the list
var _frames: int = 0
var _cleaned: bool = false


## Lumi steered in world space (patch.gd reads world_space as the autoplay bot's does).
class ClipInput:
	extends InputSource
	var world_space: bool = true
	var move := Vector3.ZERO

	func get_world_move(_cam_yaw: float) -> Vector3:
		return move


static func attach(p_fa: Fauna) -> void:
	var c := FaunaClip.new()
	c.name = "FaunaClip"
	c.fa = p_fa
	p_fa.add_child(c)


func _process(delta: float) -> void:
	if fa == null or fa.world == null or fa.world.get("patch") == null:
		return
	if not _cleaned:
		_cleaned = true
		_clean()
	if subject == null:
		if claimed or fa.age < DevHooks.get_f("clip-at", 3.0):
			return
		if not has_meta("planned"):
			set_meta("planned", true)
			fa.replan()
			for a: Fauna.Animal in fa.animals:
				a.fade = 1.0
			print("[clip] planned at frame %d: %s" % [Engine.get_process_frames(), str(fa.census())])
		if not _pick():
			if fa.age > DevHooks.get_f("clip-at", 3.0) + 40.0 and not claimed:
				claimed = true
				print("[clip] no %s here (%s)" % [DevHooks.get_s("fauna-clip", ""), str(fa.census())])
			return
		_setup()
		return
	_t += delta
	_frames += 1
	if _survey_n > 0 and _frames % _survey_n == 0:
		_survey_k += 1
		_az += 360.0 / float(_survey_views)
		if _survey_k % _survey_views == 0 and _species().size() > 1:
			_si = (_si + 1) % _species().size()
			var was: Fauna.Animal = subject
			if not _pick():
				subject = was
			_ref = _ref_way()
		print("[clip] survey view %d: %s az %.0f at frame %d" % [_survey_k, subject.sp, fmod(_az, 360.0), Engine.get_process_frames()])
	if DevHooks.has("clip-drift"):
		_az += DevHooks.get_f("clip-drift", 0.0) * delta
	_place_cam()
	if not cam.current:
		cam.current = true
	_hide_layers()
	_step_walk()


## Every 2D layer off (HUD, hub cards, toasts, subtitles, letterbox): a clean picture.
func _hide_layers() -> void:
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false


func _clean() -> void:
	if not DevHooks.has("clip-clean"):
		return
	var so: Node = fa.world.get("orbit")
	if so == null or so.get("globe") == null:
		return
	var cp: PackedStringArray = DevHooks.get_s("clip-clean", "6,5").split(",")
	var globe: OrbitPlanet = so.get("globe")
	var centre: int = globe.cell_at((fa.world.patch as Node3D).global_position)
	var n: int = LifeDev.clean_cells(so, globe.grid.cells_around(centre, int(cp[0])), clampi(int(cp[1]) if cp.size() > 1 else 5, 1, 5))
	print("[clip] cleaned %d cells round Lumi at frame %d" % [n, Engine.get_process_frames()])


func _species() -> PackedStringArray:
	return DevHooks.get_s("fauna-clip", "").split(",")[0].split("+")


func _pick() -> bool:
	var parts: PackedStringArray = DevHooks.get_s("fauna-clip", "").split(",")
	var sid: String = _species()[_si]
	var k: int = int(parts[1]) if parts.size() > 1 else 0
	var list: Array = []
	for a: Fauna.Animal in fa.animals:
		if a.sp == sid and a.state != Fauna.St.LEAVE:
			list.append(a)
	if list.size() <= k:
		return false
	list.sort_custom(func(x: Fauna.Animal, y: Fauna.Animal) -> bool: return fa._dist_xz(_anchor(x)) < fa._dist_xz(_anchor(y)))
	subject = list[k]
	return true


func _setup() -> void:
	claimed = true
	smooth = true
	_hide_layers()
	var a: Fauna.Animal = subject
	if DevHooks.has("clip-lumi"):
		var lp: PackedStringArray = DevHooks.get_s("clip-lumi", "6,90").split(",")
		var gap: float = float(lp[0])
		var laz: float = deg_to_rad(float(lp[1]) if lp.size() > 1 else 90.0)
		_ref = _ref_way()
		var p: Vector3 = _anchor(a) - _ref.rotated(Vector3.UP, laz) * gap
		_put_lumi(p, _anchor(a) - p)
	_ref = _ref_way()
	var cp: PackedStringArray = DevHooks.get_s("clip-cam", "8,2,60").split(",")
	_az = float(cp[2]) if cp.size() > 2 else 60.0
	var sv: PackedStringArray = DevHooks.get_s("clip-survey", "0").split(",")
	_survey_n = int(sv[0])
	_survey_views = maxi(1, int(sv[1])) if sv.size() > 1 else 8
	if DevHooks.has("clip-walk"):
		var wp: PackedStringArray = DevHooks.get_s("clip-walk", "2,10").split(",")
		_walk = [float(wp[0]), float(wp[1]) if wp.size() > 1 else 999.0, float(wp[2]) if wp.size() > 2 else 1.5, float(wp[3]) if wp.size() > 3 else 0.4]
		var patch: Node = fa.world.patch
		_old_input = patch.get("input") as InputSource
		_input = ClipInput.new()
		patch.set("input", _input)
		_lumi_home = fa._lumi_pos
	if a.kind == "surfacer" and DevHooks.has("clip-up") and a.state != Fauna.St.SWIM:
		a.t = DevHooks.get_f("clip-up", 2.0)
	var rc: Camera3D = get_viewport().get_camera_3d()
	cam = Camera3D.new()
	cam.name = "ClipCam"
	cam.top_level = true
	if rc:
		cam.attributes = rc.attributes
		cam.environment = rc.environment
		cam.far = rc.far
	cam.near = 0.1
	cam.fov = float(cp[4]) if cp.size() > 4 else 40.0
	add_child(cam)
	_place_cam()
	cam.current = true
	# Shots: no one-off particle bursts left on the first frames.
	for c: Node in Vfx.get_children():
		if c is CPUParticles3D:
			(c as CPUParticles3D).emitting = false
	var sun: Vector3 = _sun_way()
	print("[clip] %s (%s, state %s) at %s, %.1f m from Lumi; camera from frame %d; sun %.0f deg up, the view %.0f deg from it" % [a.sp, a.kind,
		Fauna.St.keys()[a.state], str(_anchor(a)), fa._dist_xz(_anchor(a)), Engine.get_process_frames(), rad_to_deg(asin(clampf(sun.y, -1.0, 1.0))),
		rad_to_deg(Vector2(_look_way().x, _look_way().z).angle_to(Vector2(sun.x, sun.z)))])


## Where the subject keeps to: a glasswing pair's circle, a longback's water, else where it is.
func _anchor(a: Fauna.Animal) -> Vector3:
	if a.kind in ["soarer", "surfacer"]:
		return Vector3(a.home.x, 0.0, a.home.z)
	return Vector3(a.pos.x, 0.0, a.pos.z)


## The subject's ground (the water line at sea).
func _base_y(a: Fauna.Animal) -> float:
	if a.kind in ["surfacer", "drift", "school", "swim"]:
		return fa._water_y(_anchor(a))
	return fa._ground_y(_anchor(a))


func _aim(a: Fauna.Animal) -> float:
	match a.kind:
		"soarer": return a.alt
		"surfacer": return 0.0
		"drift": return -0.1
	return 0.3 * a.size


func _ref_way() -> Vector3:
	if DevHooks.get_s("clip-ref", "sun") == "lumi":
		var d: Vector3 = _anchor(subject) - Vector3(fa._lumi_pos.x, 0.0, fa._lumi_pos.z)
		if d.length() > 0.1:
			return d.normalized()
	var s: Vector3 = _sun_way()
	s.y = 0.0
	return s.normalized() if s.length() > 0.01 else Vector3.FORWARD


## Toward the sun, in the hub frame (the brightest directional light; it shines along its -Z).
func _sun_way() -> Vector3:
	var best: DirectionalLight3D = null
	for n: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var l := n as DirectionalLight3D
		if l.visible and (best == null or l.light_energy > best.light_energy):
			best = l
	if best == null:
		return Vector3.FORWARD
	return (fa.global_basis.inverse() * best.global_basis.z).normalized()


func _look_way() -> Vector3:
	return _ref.rotated(Vector3.UP, deg_to_rad(_az))


func _place_cam() -> void:
	if cam == null or subject == null:
		return
	var a: Fauna.Animal = subject
	var cp: PackedStringArray = DevHooks.get_s("clip-cam-" + a.sp, DevHooks.get_s("clip-cam", "8,2,60")).split(",")
	var dist: float = float(cp[0])
	var h: float = float(cp[1]) if cp.size() > 1 else 2.0
	var aim: float = float(cp[3]) if cp.size() > 3 and cp[3] != "" else _aim(a)
	var g: Vector3 = _anchor(a)
	g.y = _base_y(a)
	var fwd: Vector3 = _look_way()
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	var eye: Vector3 = g - fwd * dist + right * DevHooks.get_f("clip-side", 0.0) + Vector3.UP * h
	eye.y = maxf(eye.y, fa._ground_y(eye) + 0.6)
	var tgt: Vector3 = g + Vector3.UP * aim
	var up: Vector3 = fa.global_basis.y.normalized()
	cam.global_transform = Transform3D(Basis.looking_at(fa._w(tgt) - fa._w(eye), up), fa._w(eye))


func _put_lumi(p: Vector3, face: Vector3) -> void:
	var patch: Node3D = fa.world.patch
	if not patch.has_method("place_on_sphere"):
		return
	var sf: SphereField = fa.world.field as SphereField
	var wp: Vector3 = sf.terrain.ground(fa._w(p).normalized()) if sf else fa._w(p)
	var f: Vector3 = fa.global_basis * Vector3(face.x, 0.0, face.z).normalized()
	patch.call("place_on_sphere", wp, f)
	fa._lumi_pos = fa._l(patch.global_position)


func _step_walk() -> void:
	if _input == null or _walk.is_empty():
		return
	var t1: float = _walk[0]
	var t2: float = _walk[1]
	var stop: float = _walk[2]
	var spd: float = _walk[3]
	var goal := Vector3.INF
	var halt: float = 0.15
	if _t >= t2:
		goal = _lumi_home
	elif _t >= t1:
		goal = subject.pos
		halt = stop
	if goal == Vector3.INF:
		_input.move = Vector3.ZERO
		return
	var d: Vector3 = goal - fa._lumi_pos
	d.y = 0.0
	if d.length() <= halt:
		_input.move = Vector3.ZERO
		return
	var k: float = spd * clampf((d.length() - halt) / 0.8, 0.25, 1.0)  # eases in to the stop
	_input.move = fa.global_basis * (d.normalized() * k)


func _exit_tree() -> void:
	if _input and fa and fa.world and fa.world.get("patch") and _old_input:
		fa.world.patch.set("input", _old_input)
