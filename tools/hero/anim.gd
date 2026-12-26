extends Node3D
## [a1] Lumi's motion as frame bursts, without the globe: the model is driven with the same calls
## player/patch.gd makes (set_motion with real speeds and accelerations, squash on start / stop,
## hop / air / land along the hop's arc from data/patch.json, set_scooping, carrying, pet_reach,
## set_happy) on a studio floor with a 1 m grid, at a fixed frame rate, and every frame is saved.
##   godot --fixed-fps 30 ... res://tools/hero/anim.tscn -- --fresh --clip=hop --out=DIR/hop [--cam=side|play]
## Clips: idle, startstop, turn, scoop, carry, hop, react. tools/hero/anim_sheet.py makes the sheets.
## [idle] Idle life (player/lumi_idle.gd ticked as Patch ticks it): idle_long walks in, stops and
## stands 48 s with stand-ins to look at (a junk box, a critter that wanders, a worker robot) through
## the settle, the looks, the fidgets, the drowse and the sleep, then is woken and walks off;
## idle_fidgets plays all five fidgets one after another. --cam=front looks at his face (3/4 front),
## --idle-seed=N picks another stretch.
## press: one bale pressed as Patch._handle_cubing drives it, with a block for the bale. --quiet plays the
## smaller act of an ordinary press, --plain leaves the act out, --cam=closeup is near him, from the side he looks back over (--cam-yaw=0 is in front).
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
	_len = {"idle": 150, "startstop": 96, "turn": 96, "scoop": 90, "carry": 110, "hop": 66, "press": 100, "react": 110}.get(_clip, 60)
	if _clip.begins_with("idle_"):
		_idle_setup()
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
		"idle_long", "idle_fidgets":
			_idle_script(f)
		"press":
			_press_script(f)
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
	var img: Image = get_viewport().get_texture().get_image() if _f >= 1 else null
	if img:  # [idle] none headless: a dry run of a clip still plays (and prints) to the end
		img.save_png("%s_%03d.png" % [_out, _f - 1])
	if _f >= _len:
		print("[anim] %s: %d frames -> %s" % [_clip, _len, _out])
		get_tree().quit()
		return
	if _f >= 0:
		_script(_f)
	_step(delta)
	_process_bales()
	if _idle:
		_idle_tick(delta)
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
	elif _cam_mode == "face":
		# [idle] (--cam=face) from in front of him (a little to his right) at play distance, to see the face, the
		# claws and what he looks at
		var hb := Basis(Vector3.UP, _holder.rotation.y)
		_cam.position = c + hb * Vector3(0.8, 3.0, -7.4)
		_cam.look_at(c + hb * Vector3(0, 0.45, -0.9), Vector3.UP)
	elif _cam_mode == "closeup":
		_cam.position = c + _holder.global_basis * (Basis(Vector3.UP, deg_to_rad(DevHooks.get_f("cam-yaw", 64.0))) * Vector3(0.0, 1.0, -3.06))
		_cam.look_at(c + Vector3(0, 0.62, 0), Vector3.UP)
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


# --- press: Patch._handle_cubing's calls, and the bale's flight from Patch._spawn_cube -------------------
const PRESS_AT := 12
var _bale: MeshInstance3D
var _bale_v := Vector3.ZERO


func _press_script(f: int) -> void:
	var act := not DevHooks.has("plain")
	var t: float = (f - PRESS_AT) / 30.0 / Patch.CUBE_TIME
	if f == PRESS_AT:
		_m.shudder(Patch.CUBE_TIME * 0.45)
		if act:
			_m.bale_act.begin()
			if DevHooks.has("quiet"):
				_m.bale_act.begin()
	if t < 0.0:
		return
	if t <= 1.0:
		_m.press(clampf(t / 0.5, 0.0, 1.0) if t < 0.55 else clampf(1.0 - (t - 0.55) / 0.2, 0.0, 1.0))
		_m.open_hatch(clampf((t - 0.5) / 0.15, 0.0, 1.0) if t < 0.8 else clampf(1.0 - (t - 0.8) / 0.2, 0.0, 1.0))
	if act and _bale == null and t < LumiSqueeze.EJECT_AT:
		_m.bale_act.hold(t)
	if f == PRESS_AT + 16:
		_m.squash(0.45)
	if t >= LumiSqueeze.EJECT_AT and _bale == null:
		if act:
			_m.bale_act.release()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.42
		_bale = _stand_in(bm, Color(0.5, 0.42, 0.34), _holder.to_global(_m.back_hatch_point + Vector3(0, 0.05, 0.3)))
		_bale_v = _holder.global_basis.z * 1.4 + Vector3(0, 0.4, 0)
	elif _bale:
		_bale_v.y -= 9.8 / 30.0
		_bale.position += _bale_v / 30.0
		if _bale.position.y < 0.21:
			_bale.position.y = 0.21
			_bale_v = Vector3(_bale_v.x * 0.6, 0.0, _bale_v.z * 0.6)


# --- [idle] Idle life clips ---------------------------------------------------------------------
var _idle: LumiIdle
var _idle_clock: float = 0.0
var _critter: Node3D
var _prev_fidget: String = ""
var _prev_look: String = ""


func _idle_setup() -> void:
	_len = {"idle_long": 1560, "idle_fidgets": 560}.get(_clip, 300)
	_idle = LumiIdle.new(int(DevHooks.get_f("idle-seed", 3.0)))
	_idle.kinds = _m.idle_kinds()
	_holder.rotation.y = -PI * 0.5  # facing +X, as after the walk in (the play camera's view)
	_yaw_to = _holder.rotation.y
	if _clip == "idle_fidgets":
		_idle.script_fidgets = [[4.0, "shake"], [6.6, "hopper"], [10.4, "claws"], [13.6, "fin"], [15.8, "shift"]]
		return
	_holder.position.x = -2.57  # an 0.6 s walk along +X ends about at the origin
	var box := _stand_in(BoxMesh.new(), Color(0.45, 0.35, 0.26), Vector3(0.9, 0.16, -1.8))
	(box.mesh as BoxMesh).size = Vector3(0.36, 0.32, 0.3)
	box.rotation.y = 0.5
	var bot := Node3D.new()
	add_child(bot)
	bot.position = Vector3(1.0, 0.0, 1.9)
	var body := CylinderMesh.new()
	body.top_radius = 0.22
	body.bottom_radius = 0.28
	body.height = 0.55
	_stand_in(body, Color(0.3, 0.31, 0.33), Vector3(0, 0.3, 0), bot)
	var lamp := SphereMesh.new()
	lamp.radius = 0.06
	lamp.height = 0.12
	(_stand_in(lamp, Color(1.0, 0.6, 0.15), Vector3(0, 0.62, 0), bot).material_override as StandardMaterial3D).emission_enabled = true
	_critter = Node3D.new()
	add_child(_critter)
	var cb := CapsuleMesh.new()
	cb.radius = 0.1
	cb.height = 0.42
	_stand_in(cb, Color(0.78, 0.55, 0.32), Vector3(0, 0.14, 0), _critter).rotation.x = PI * 0.5
	var ch := SphereMesh.new()
	ch.radius = 0.08
	ch.height = 0.16
	_stand_in(ch, Color(0.78, 0.55, 0.32), Vector3(0, 0.24, -0.22), _critter)
	_idle.scan = func() -> Array:
		return [{"kind": "junk", "id": "box", "pos": func() -> Variant: return box.global_position},
			{"kind": "robot", "id": "bot", "pos": func() -> Variant: return bot.global_position + Vector3(0, 0.5, 0)},
			{"kind": "animal", "id": "critter", "pos": func() -> Variant: return _critter.global_position + Vector3(0, 0.2, 0)}]


func _stand_in(mesh: Mesh, col: Color, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.8
	mat.emission = col
	mi.material_override = mat
	mi.position = pos
	(parent if parent else self as Node3D).add_child(mi)
	return mi


func _idle_script(f: int) -> void:
	if _clip == "idle_long" and ((f >= 4 and f < 22) or f >= 1500):
		_want = Vector3(1, 0, 0)


func _idle_tick(delta: float) -> void:
	var moving: bool = _want != Vector3.ZERO or _vel.length() > 0.3 or _f < 0
	_idle_clock = 0.0 if moving else _idle_clock + delta
	_idle.kinds = _m.idle_kinds()
	_idle.tick(delta, _idle_clock, moving, _m.global_transform)
	_idle.apply(_m)
	_m.sleeping = _idle_clock > LumiIdle.SLEEP_AT
	if _idle.fidget != _prev_fidget or str(_idle.target.get("id", "")) != _prev_look or _idle.woke > 0.0:
		_prev_fidget = _idle.fidget
		_prev_look = str(_idle.target.get("id", ""))
		print("[idle] f=%d clock=%.2f fidget=%s look=%s woke=%.2f" % [_f, _idle_clock, _prev_fidget, _prev_look, _idle.woke])
	if _critter:
		# Wanders in from his right, stops, then crosses in front of him to his left and sits.
		var s: float = _f / 30.0
		var a := Vector3(2.4, 0, 2.0)
		var b := Vector3(2.1, 0, 0.3)
		var c := Vector3(2.2, 0, -1.6)
		var p: Vector3 = a.lerp(b, smoothstep(5.0, 13.0, s)) if s < 20.0 else b.lerp(c, smoothstep(20.0, 30.0, s))
		var d: Vector3 = p - _critter.position
		if d.length() > 0.0005:
			_critter.rotation.y = lerp_angle(_critter.rotation.y, atan2(-d.x, -d.z), 0.2)
		_critter.position = p
