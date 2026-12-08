extends Node3D
## [planets] Look loop for the later planets' robots (robots/kinds/), no globe: one or more types
## in a row on their planet's ground, a Scoopie at the end for scale, stills and/or turntable frames.
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     res://tools/planet_robot_lineup.tscn -- --types=frost_plow --looks=salvage,restored,modern,hover \
##     --ground=ice --out=/abs/prefix [--frames=60] [--working] [--speed=1.2] [--close]
##     [--quirk-now=S] (the idle quirk after S s parked) [--hello-at=S] (Lumi steps up at S s)
## Writes PREFIX_wide.png, PREFIX_<type>_<look>.png (close views) and, with --frames=N, PREFIX_f%03d.png
## (a slow orbit round the first robot, animate() running: wheels, drum, blade, grab). About 40 s
## for stills on software GL. --ground: ice | sand | water | rust | road (default: the first type's planet).
## --express=open,happy,focus,look,sleepy: face close-ups of every robot with the family face in
## each state (set the real way: a nod's timer, work, rest; "look" = waiting with Lumi off to the
## side), PREFIX_face_<type>_<look>_<state>.png, then quit (no wide or close shots). Add
## --express-clip for every frame of the first robot through the states (PREFIX_clip_%03d.png).

const GROUNDS: Dictionary = {
	"ice": [Color(0.78, 0.84, 0.88), 0.35, Color(0.62, 0.7, 0.78)],
	"sand": [Color(0.74, 0.58, 0.4), 0.95, Color(0.86, 0.72, 0.55)],
	"water": [Color(0.12, 0.27, 0.3), 0.08, Color(0.6, 0.72, 0.76)],
	"rust": [Color(0.36, 0.25, 0.2), 0.85, Color(0.7, 0.58, 0.5)],
	"road": [Color(0.32, 0.31, 0.3), 0.9, Color(0.75, 0.72, 0.68)],
}
const PLANET_GROUND: Dictionary = {"rime": "ice", "ochre": "sand", "tidewell": "water", "anvil": "rust"}

var _out: String
var _cam: Camera3D
var _visuals: Array[RobotVisual] = []
var _shots: Array = []
var _frames: int = 0
var _frame: int = 0
var _wait: int = 0
var _speed: float = 0.0
var _working: bool = false
var _focus := Vector3.ZERO
var _phase: String = "settle"
var _express: PackedStringArray = []
var _ex_i: int = 0
var _ex_v: int = 0
var _clock: float = 0.0
var _aim := Vector3.ZERO  # where the camera last looked (--far keeps the framing from further off)


func _ready() -> void:
	_out = DevHooks.get_s("out", "screenshots/planet_robots")
	DirAccess.make_dir_recursive_absolute(_out.get_base_dir() if _out.is_absolute_path() else ProjectSettings.globalize_path("res://" + _out.get_base_dir()))
	var types: PackedStringArray = DevHooks.get_s("types", "frost_plow").split(",", false)
	var looks: PackedStringArray = DevHooks.get_s("looks", "salvage,restored,modern,hover").split(",", false)
	_frames = int(DevHooks.get_f("frames", 0.0))
	_working = DevHooks.has("working")
	_speed = DevHooks.get_f("speed", 0.0)
	_express = DevHooks.get_s("express", "").split(",", false)
	if not _express.is_empty():
		_phase = "express"
	var gkey: String = DevHooks.get_s("ground", PLANET_GROUND.get(PlanetRobots.planet_of(types[0]) if Economy.robots.has(types[0]) else "", "road"))
	var g: Array = GROUNDS.get(gkey, GROUNDS["road"])
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = g[2]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (g[2] as Color).lerp(Color(0.6, 0.62, 0.66), 0.5)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_light_color = g[2]
	env.fog_density = 0.012
	if DevHooks.has("far"):  # --far[=D]: thin fog, so the far view's colours can be judged
		env.fog_density = 0.002
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -140, 0)
	sun.light_energy = 1.7
	sun.light_color = Color(1.0, 0.93, 0.84)
	if DevHooks.has("warm"):  # golden hour: low warm key from the side, cooler fill
		sun.rotation_degrees = Vector3(-20, -115, 0)
		sun.light_energy = 2.0
		sun.light_color = Color(1.0, 0.74, 0.48)
		env.background_color = Color(0.86, 0.64, 0.46)
		env.fog_light_color = Color(0.86, 0.64, 0.46)
		env.ambient_light_color = Color(0.5, 0.52, 0.6)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60) if not DevHooks.has("far") else Vector2(400, 400)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = g[0]
	gm.roughness = float(g[1])
	if gkey == "water":
		gm.metallic_specular = 0.8
	pm.material = gm
	ground.mesh = pm
	add_child(ground)
	var x: float = 0.0
	var first := true
	for t: String in types:
		for lk: String in looks:
			var holder := Node3D.new()
			holder.position = Vector3(x, 0.0, 0)
			holder.rotation_degrees.y = -25.0
			add_child(holder)
			var v := RobotVisual.new()
			holder.add_child(v)
			v.build(t, lk)
			v.set_meta("look", lk)
			v.set_meta("type", t)
			if DevHooks.has("quirk-now"):  # the body's idle quirk after S s parked, not 10-20 s
				v.set_meta("qk_next", maxf(DevHooks.get_f("quirk-now", 3.0), 0.5))
			_visuals.append(v)
			if first:
				_focus = holder.position
				first = false
			_shots.append(["%s_%s" % [t, lk], holder.position, v])
			x -= DevHooks.get_f("spacing", 2.4)
	# A Scoopie for scale (--no-scale leaves it out, for clips of one robot).
	var sc_holder := Node3D.new()
	sc_holder.visible = not DevHooks.has("no-scale")
	sc_holder.position = Vector3(2.2, 0, 0)
	sc_holder.rotation_degrees.y = -25.0
	add_child(sc_holder)
	var sc := RobotVisual.new()
	sc_holder.add_child(sc)
	sc.build("scoopie", "restored")
	_cam = Camera3D.new()
	_cam.fov = 40.0
	add_child(_cam)
	_cam.current = true
	var mid: float = (x + DevHooks.get_f("spacing", 2.4) + 2.2) * 0.5
	_look(Vector3(mid + 0.4, 3.2, -absf(x) * 0.55 - 6.0), Vector3(mid, 0.4, 0))
	if DevHooks.has("group"):  # a low, close group shot (the crew side by side)
		_cam.fov = 34.0
		_look(Vector3(mid, 1.35, -(absf(x) + 2.2) * 0.86), Vector3(mid, 0.62, 0))


func _look(from: Vector3, at: Vector3) -> void:
	_aim = at
	_cam.global_position = from
	_cam.look_at(at, Vector3.UP)


func _process(_delta: float) -> void:
	var dt: float = 1.0 / 15.0
	_clock += dt
	var ex: String = _express[_ex_i] if _phase == "express" and _ex_i < _express.size() else ""
	for v: RobotVisual in _visuals:
		if DevHooks.has("hello-at") and _clock >= DevHooks.get_f("hello-at", 3.0) and v.attend == Vector3.ZERO:
			# Lumi steps up in front of it (the body's hello).
			v.attend = v.global_position + v.global_basis * Vector3(0.6, 0.9, -2.2)
		_ex_state(v, ex)
		v.animate(_speed, _working or ex == "focus", dt)
	_wait += 1
	match _phase:
		"express":  # --express: face close-ups per state, then quit
			if _ex_i >= _express.size() or _visuals.is_empty():
				get_tree().quit()
				return
			var fv: RobotVisual = _visuals[_ex_v]
			# In front of the face (the head's own heading; for "look", the body's, to show the turn).
			var w: float = float(fv.get_meta("face_w", 0.5))
			var hp: Vector3 = fv._head.global_position if fv._head != null else fv.global_position + Vector3(0, 0.8, 0)
			var clip: bool = DevHooks.has("express-clip")  # every frame, states played the real way
			var bz: Vector3 = fv._head.global_basis.z if fv._head != null and ex != "look" and not clip else fv.global_basis.z
			bz = Vector3(bz.x, 0.0, bz.z).normalized()
			var bx: Vector3 = Vector3.UP.cross(bz).normalized()
			_look(hp - bz * w * 3.1 - bx * w * 0.9 + Vector3(0, w * 0.3, 0), hp - Vector3(0, w * 0.08, 0))
			if clip:
				_save("clip_%03d" % _frame)
				_frame += 1
				if _wait > 28:
					_wait = 0
					_ex_i += 1
				return
			var blinking: bool = fmod(fv._t + fv._blink_phase, 4.2) < 0.5
			if _wait > (16 if _ex_v == 0 else 3) and not blinking:
				_save("face_%s_%s_%s" % [fv.get_meta("type"), fv.get_meta("look"), ex])
				_wait = 0
				_ex_v += 1
				if _ex_v >= _visuals.size():
					_ex_v = 0
					_ex_i += 1
		"settle":
			if _wait > 20:
				_save("wide")
				_phase = "far" if DevHooks.has("far") else "close"
				_wait = 0
		"far":  # --far[=D]: the wide shot again from D m (default 50), same framing (long lens), then at a plain lens
			if _wait == 1:
				var d0: float = _cam.global_position.distance_to(_aim)
				var d: float = DevHooks.get_f("far", 50.0) if DevHooks.get_f("far", 0.0) > 5.0 else 50.0
				var dir: Vector3 = (_cam.global_position - _aim).normalized()
				_cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_cam.fov) * 0.5) * d0 / d))
				_look(_aim + dir * d, _aim)
				print("[lineup] far view from %.1f m (fov %.2f)" % [d, _cam.fov])
			elif _wait == 8:
				_save("far_tele")
				_cam.fov = 50.0
			elif _wait > 14:
				_save("far_real")
				get_tree().quit()
		"close":
			if _wait == 1:
				if _shots.is_empty():
					_phase = "frames"
					_wait = 0
					return
				var s: Array = _shots[0]
				var at: Vector3 = s[1]
				var h: float = _height(s[2])
				var k: float = clampf(h / 1.0, 1.0, 1.9)
				_look(at + Vector3(1.9, 0.75 + h * 0.5, -2.6) * Vector3(k, 1.0, k), at + Vector3(0, h * 0.48, 0))
			elif _wait > 6:
				var s2: Array = _shots.pop_front()
				_save(str(s2[0]))
				_wait = 0
		"frames":
			if _frame >= _frames:
				get_tree().quit()
				return
			var a: float = -0.9 + TAU * 0.55 * float(_frame) / maxf(1.0, float(_frames))
			var h0: float = _height(_visuals[0]) if not _visuals.is_empty() else 0.9
			var r: float = (3.0 if DevHooks.has("close") else 4.2) * clampf(h0 / 1.0, 1.0, 1.35)
			_look(_focus + Vector3(sin(a) * r, 0.9 + h0 * 0.6, -cos(a) * r), _focus + Vector3(0, h0 * 0.48, 0))
			if _wait > 2:
				_save("f%03d" % _frame)
				_frame += 1


## Puts v in the state behind expression `ex` (--express): "" leaves it alone.
func _ex_state(v: RobotVisual, ex: String) -> void:
	if ex == "":
		return
	v.mood = RobotVisual.MOOD_REST if ex == "sleepy" else (RobotVisual.MOOD_WAIT if ex == "look" else RobotVisual.MOOD_READY)
	v.attend = (v.global_position + v.global_basis.x * -5.0 + v.global_basis.z * -6.0 + Vector3(0, 1.0, 0)) if ex == "look" else Vector3.ZERO
	if DevHooks.has("express-clip"):  # the real triggers: a nod, rest settling in over time
		if ex == "happy" and _wait == 0:
			v.nod()
		return
	v._happy_t = PlanetRobots.HAPPY_S if ex == "happy" else 0.0
	if ex == "sleepy":
		v._rest = 1.0


## Height of a robot's meshes above its feet (for framing).
func _height(v: Node3D) -> float:
	var top: float = 0.5
	for n: Node in v.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if not mi.visible or mi.mesh == null:
			continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		top = maxf(top, bb.end.y - v.global_position.y)
	return minf(top, 3.0)


func _save(tag: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = "%s_%s.png" % [_out, tag]
	img.save_png(path)
	print("[lineup] ", path)
