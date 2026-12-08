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
			if f == 10:
				_m.set_scooping(true)
				_m.shudder(0.15)
			if f > 10 and f < 60:
				_m.set_scooping(true)
				_m.beam_at(_holder.global_position + Vector3(1.1, 0.15, 0.2))
			if f == 60:
				_m.beam_at(null)
			if f in [24, 36, 48]:
				_m.eye_flash(0.35)
				_m.hopper_pulse(0.6)
				_m.squash(0.08)
		"carry":
			_m.carrying = f >= 10 and f < 90
			if f == 10 or f == 90:
				_m.squash(0.2)
			if f >= 30 and f < 70:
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
	var c: Vector3 = Vector3(_holder.position.x, 0.0, _holder.position.z)
	if _cam_mode == "play":
		# from behind and above, as the game camera sits when he runs toward +X
		_cam.position = c + Vector3(-4.2, 3.4, 1.2)
		_cam.look_at(c + Vector3(0, 0.7, 0), Vector3.UP)
	else:
		_cam.position = c + Vector3(0.6, 1.25, 6.2)
		_cam.look_at(c + Vector3(0, 0.95, 0), Vector3.UP)
	_f += 1
