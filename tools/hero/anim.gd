extends Node3D
## [a1] Lumi's motion as frame bursts, without the globe: the model is driven with the same calls
## player/patch.gd makes (set_motion with real speeds and accelerations, squash on start / stop,
## hop / air / land along the hop's arc from data/patch.json, set_scooping, carrying, pet_reach,
## set_happy) on a studio floor with a 1 m grid, at a fixed frame rate, and every frame is saved.
##   godot --fixed-fps 30 ... res://tools/hero/anim.tscn -- --fresh --clip=hop --out=DIR/hop [--cam=side|play]
## Clips: idle, startstop, turn, scoop, carry, hop, react. tools/hero/anim_sheet.py makes the sheets.
## This is the model's half of the motion (pose, springs, timing). What Patch adds in play (dust,
## camera, sound) is not here: check those in a rendered globe run (--walk-jump-shots).
const ACCEL := 16.0
const DECEL := 22.0
const TURN_RATE := 9.0
const SPEED := 4.6
var _m: PatchModel
var _holder: Node3D
var _cam: Camera3D
var _clip: String
var _out: String
var _f: int = -30          # frames; negative = settling before the clip
var _vel := Vector3.ZERO
var _prev_vel := Vector3.ZERO
var _yaw_to: float = 0.0
var _want := Vector3.ZERO
var _moving: bool = false
var _vy: float = 0.0
var _in_air: bool = false
var _jump: Dictionary = {}
var _len: int = 60
var _cam_mode: String


func _ready() -> void:
	_clip = DevHooks.get_s("clip", "hop")
	_out = DevHooks.get_s("out", "screenshots/hero/anim_" + _clip)
	_cam_mode = DevHooks.get_s("cam", "side")
	var f := FileAccess.open("res://data/patch.json", FileAccess.READ)
	_jump = (JSON.parse_string(f.get_as_text()) as Dictionary).get("jump", {})
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.21, 0.23)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.65)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.3
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 20.0
	add_child(key)
	key.look_at_from_position(Vector3(2.0, 4.0, 2.5), Vector3.ZERO, Vector3.UP)
	# Floor: mid grey with a 1 m grid, so sliding and distance per frame can be read off.
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	var gm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nvarying vec3 wp;\nvoid vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }\nvoid fragment(){ vec2 g = abs(fract(wp.xz) - 0.5); float l = step(0.48, max(g.x, g.y)); ALBEDO = mix(vec3(0.3, 0.3, 0.31), vec3(0.12), l); ROUGHNESS = 0.9; }"
	gm.shader = sh
	pm.material = gm
	ground.mesh = pm
	add_child(ground)
	_holder = Node3D.new()
	add_child(_holder)
	_m = PatchModel.new()
	_m.preview_variant = "aurora"
	_holder.add_child(_m)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	add_child(_cam)
	_cam.current = true
	_len = {"idle": 150, "startstop": 96, "turn": 96, "scoop": 90, "carry": 110, "hop": 66, "react": 110}.get(_clip, 60)
	seed(7)
	_scoop_setup()


## What the stick says at frame f of the clip: [direction (world, unit or zero), scoop, carry].
func _script(f: int) -> void:
	_want = Vector3.ZERO
	match _clip:
		"startstop":
			if f >= 6 and f < 48:
				_want = Vector3(1, 0, 0)
		"turn":
			if f < 28:
				_want = Vector3(1, 0, 0)
			elif f < 56:
				_want = Vector3(0, 0, 1)
			elif f < 80:
				_want = Vector3(-1, 0, 0)
		"scoop":
			_scoop_script(f)
		"carry":
			_m.carrying = f >= 10 and f < 100
			if f == 10 or f == 100:
				_m.squash(0.2)
			if (f >= 24 and f < 58) or (f >= 70 and f < 84):
				_want = Vector3(1, 0, 0)
		"hop":
			if f >= 4 and f < 50:
				_want = Vector3(1, 0, 0)
			if f == 20 and not _in_air:
				_in_air = true
				var h: float = float(_jump.get("height_m", 0.9))
				_vy = 2.0 * h / float(_jump.get("rise_s", 0.3))
				_m.hop(1.0)
		"react":
			if f == 10:
				_m.set_happy(1.0)
				_m.squash(0.2)
			if f == 40:
				_m.set_happy(0.5)
			if f == 50:
				_m.pet_reach(1.4)
			if f == 95:
				_m.shudder(0.25)


func _step(delta: float) -> void:
	var target: Vector3 = _want * SPEED
	var rate: float = ACCEL if target.length() > _vel.length() else DECEL
	_vel = _vel.move_toward(target, rate * delta)
	if _want != Vector3.ZERO:
		_yaw_to = atan2(-_want.x, -_want.z)
		_holder.rotation.y = lerp_angle(_holder.rotation.y, _yaw_to, clampf(TURN_RATE * delta, 0.0, 1.0))
	_holder.position += _vel * delta
	if _in_air:
		var h: float = float(_jump.get("height_m", 0.9))
		var g_up: float = 2.0 * h / pow(float(_jump.get("rise_s", 0.3)), 2.0)
		var g_dn: float = 2.0 * h / pow(float(_jump.get("fall_s", 0.26)), 2.0)
		_vy -= (g_up if _vy > 0.0 else g_dn) * delta
		_holder.position.y += _vy * delta
		if _holder.position.y <= 0.0 and _vy < 0.0:
			var impact: float = -_vy
			_holder.position.y = 0.0
			_in_air = false
			_vy = 0.0
			if impact > 2.0:
				_m.land(clampf(impact / 8.0, 0.25, 1.0))
			else:
				_m.air = false
	var hspeed: float = _vel.length()
	var acc: Vector3 = (_vel - _prev_vel) / maxf(delta, 0.0001)
	_prev_vel = _vel
	var la: Vector3 = _holder.global_transform.basis.inverse() * acc
	_m.set_motion(hspeed, hspeed / SPEED, Vector2(la.x, -la.z), delta)
	var now: bool = hspeed > 0.6
	if now != _moving:
		_moving = now
		_m.squash(0.25 if now else -0.3)


func _process(delta: float) -> void:
	# The viewport still holds the frame drawn after the last step: save it under that step's number.
	if _f >= 1:
		get_viewport().get_texture().get_image().save_png("%s_%03d.png" % [_out, _f - 1])
	if _f >= _len:
		print("[anim] %s: %d frames -> %s" % [_clip, _len, _out])
		get_tree().quit()
		return
	if _f >= 0:
		_script(_f)
	_step(delta)
	_process_bales()
	var c: Vector3 = Vector3(_holder.position.x, 0.0, _holder.position.z)
	if _cam_mode == "game":
		# [scoop] The real follow camera (planet/sphere/sphere_cam.gd): 6.2 m behind the way he faces,
		# 18 degrees down, looking at 1.1 m over him, 70 degree lens.
		var back: Vector3 = _holder.global_basis.z
		back.y = 0.0
		back = back.normalized()
		var focus: Vector3 = c + Vector3(0, 1.1, 0)
		_cam.fov = 70.0
		_cam.position = focus + back * 6.2 * cos(0.32) + Vector3(0, 6.2 * sin(0.32), 0)
		_cam.look_at(focus, Vector3.UP)
	elif _cam_mode == "near":
		# [scoop] Close, from his front right (in the scoop clip he faces +X): the scooping arm and the chest.
		_cam.position = c + Vector3(2.0, 1.25, 3.4)
		_cam.look_at(c + Vector3(0.5, 0.62, 0), Vector3.UP)
	elif _cam_mode == "front":
		# [scoop] From his front left, a little above: the claw sweeping in across the chest hopper.
		_cam.position = c + Vector3(2.7, 1.55, -2.3)
		_cam.look_at(c + Vector3(0.25, 0.55, 0.1), Vector3.UP)
	elif _cam_mode == "play":
		# from behind and above, as the game camera sits when he runs toward +X
		_cam.position = c + Vector3(-4.2, 3.4, 1.2)
		_cam.look_at(c + Vector3(0, 0.7, 0), Vector3.UP)
	else:
		_cam.position = c + Vector3(0.6, 1.25, 6.2)
		_cam.look_at(c + Vector3(0, 0.95, 0), Vector3.UP)
	_f += 1


# --- [scoop] scoop and carry clips ------------------------------------------------------------------
# --cam=game is the play camera (6.2 m behind him, 18 degrees down, 70 degree lens).
# scoop (5.7 s): the scoop pressed at frame 10 and held; four heavy bites of a heap 2.3 m ahead at the
# game's base rhythm (3 a second, a bite of 1.22 like SphereField.bite), a second with nothing in
# reach (the searching sweep), a whole big piece, two light scraps, then let go at frame 140.
# carry: two bales ride over him (CarryPoint), he sets off, stops, sets off again and stops.
var _fx: PickupFx
var _heap: MeshInstance3D
var _loose: Dictionary = {}   # frame -> the piece lying there until that take
var _arrive: Dictionary = {}  # frame -> chest fill when the piece lands (Patch._piece_arrived)
var _fill: float = 0.0
var _bales: Array[MeshInstance3D] = []
const SCOOP_TAKES := {10: [0.81, 2.3, 0.05], 20: [0.81, 2.3, -0.1], 30: [0.81, 2.25, 0.12], 40: [0.81, 2.3, 0.0], 92: [1.0, 1.9, -0.35], 112: [0.15, 1.6, 0.25], 122: [0.15, 1.7, -0.05]}


func _scoop_setup() -> void:
	if _clip == "scoop":
		_len = 172
		_holder.rotation.y = -PI * 0.5  # faces +X, so --cam=play is behind him and --cam=side is his right
		_yaw_to = _holder.rotation.y
		_fx = PickupFx.new()
		_fx.model = _m
		_holder.add_child(_fx)
		var dirt := StandardMaterial3D.new()
		dirt.albedo_color = Color(0.42, 0.36, 0.3)
		dirt.roughness = 0.95
		_heap = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.55
		sm.height = 0.6
		_heap.mesh = sm
		_heap.material_override = dirt
		_heap.position = Vector3(2.75, 0.05, 0.0)
		add_child(_heap)
		for f: int in SCOOP_TAKES:
			var spec: Array = SCOOP_TAKES[f]
			if float(spec[0]) > 0.9 or float(spec[0]) < 0.3:
				var mi := MeshInstance3D.new()
				mi.mesh = _piece_mesh(float(spec[0]))
				mi.position = Vector3(float(spec[1]) + 0.45, (mi.mesh as BoxMesh).size.y * 0.5, float(spec[2]))
				mi.rotation.y = f * 0.7
				add_child(mi)
				_loose[f] = mi
	elif _clip == "carry":
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.5, 0.42)
		mat.roughness = 0.9
		for i: int in 2:
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE * 0.5
			b.mesh = bm
			b.material_override = mat
			b.visible = false
			_holder.add_child(b)
			_bales.append(b)


func _piece_mesh(w: float) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 0.7, 0.85) * lerpf(0.16, 0.4, w * w)
	return bm


func _scoop_script(f: int) -> void:
	if f >= 10 and f < 140:
		_m.set_scooping(true)
	if f == 10:
		_m.shudder(0.15)
	if SCOOP_TAKES.has(f):
		var spec: Array = SCOOP_TAKES[f]
		var w: float = float(spec[0])
		var big: bool = w > 0.9
		var dur: float = 0.52 if big else 0.4
		var fwd: Vector3 = -_holder.global_basis.z
		var right: Vector3 = _holder.global_basis.x
		var mesh: BoxMesh = _piece_mesh(w)
		var at: Vector3 = _holder.global_position + fwd * (float(spec[1]) + 0.25) - right * float(spec[2]) + Vector3(0, mesh.size.y * 0.5 + (0.2 if w > 0.5 and not big else 0.0), 0)
		if _loose.has(f):
			at = (_loose[f] as Node3D).global_position
			(_loose[f] as Node3D).visible = false
		_m.scoop_take(w, dur)  # what Patch._take_piece does
		_fx.launch(mesh, Transform3D(Basis(Vector3.UP, f * 0.7), at), dur, big, Color(0.6, 0.55, 0.45))
		_fill += w * 1.5 / 12.0
		_arrive[f + int(round(dur * 30.0))] = _fill
	if _arrive.has(f):
		_m.set_fill(_arrive[f], [0.9, 1.0])


func _process_bales() -> void:
	if _bales.is_empty():
		return
	var top: Vector3 = CarryPoint.of(_m, _holder)
	var fr: Transform3D = CarryPoint.frame(_m, _holder)
	for i: int in _bales.size():
		_bales[i].visible = _m.carrying
		_bales[i].transform = fr * Transform3D(Basis.IDENTITY, top + Vector3(0, 0.25 + i * 0.52, 0))
