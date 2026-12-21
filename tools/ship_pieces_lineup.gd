extends Node3D
## [pieces] The ship's rocket pieces and conditions (automation/ship_model.gd set_look, built by
## art/ship_pieces/ship_pieces.gd) on their own, without a world.
##   Check every combination (headless): godot --headless --path . res://tools/ship_pieces_lineup.tscn -- --check
##     builds tiers 1..7 x the three conditions x all 32 piece sets; prints PASS / FAIL, exit 1 on a failure.
##   Stills (rendered): xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##     --resolution 960x540 res://tools/ship_pieces_lineup.tscn -- --out=/abs/prefix [--shots=wreck,patched_all,...]
##     [--views=f,r] writes <prefix>_<shot>_<view>.png (f: front 3/4, r: rear 3/4, s: side, t: top).
## A shot is a name from SHOTS or "t<tier>_<sound|wreck|patched>[_<piece>...]" (e.g. t3_patched_fuel_cell).

const SHOTS: Dictionary = {
	"sound": [1, ShipModel.COND_SOUND, []],
	"wreck": [1, ShipModel.COND_WRECK, []],
	"patched": [1, ShipModel.COND_PATCHED, []],
	"patched_thrusters": [1, ShipModel.COND_PATCHED, ["thrusters"]],
	"patched_plates": [1, ShipModel.COND_PATCHED, ["plates"]],
	"patched_cell": [1, ShipModel.COND_PATCHED, ["cell"]],
	"patched_fuel": [1, ShipModel.COND_PATCHED, ["fuel"]],
	"patched_chart": [1, ShipModel.COND_PATCHED, ["chart"]],
	"patched_all": [1, ShipModel.COND_PATCHED, ["thrusters", "plates", "cell", "fuel", "chart"]],
	"mk5_all": [5, ShipModel.COND_SOUND, ["thrusters", "plates", "cell", "fuel", "chart"]],
}
const DEFAULT_SHOTS := "wreck,patched,patched_thrusters,patched_plates,patched_cell,patched_fuel,patched_chart,patched_all,mk5_all"

var _args: Dictionary = {}
var _queue: Array = []  # [name, view]
var _wait: int = 0
var _cam: Camera3D
var _ship: ShipModel
var _out: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if _args.has("check"):
		var bad: int = _check()
		print("[pieces] %s" % ("PASS" if bad == 0 else "FAIL (%d)" % bad))
		get_tree().quit(1 if bad > 0 else 0)
		return
	_out = str(_args.get("out", "/tmp/ship_pieces"))
	_stage()
	var views: PackedStringArray = str(_args.get("views", "f,r")).split(",")
	for s: String in str(_args.get("shots", DEFAULT_SHOTS)).split(","):
		for v: String in views:
			_queue.append([s, v])


static func spec(name: String) -> Array:
	if SHOTS.has(name):
		return SHOTS[name]
	var bits: PackedStringArray = name.split("_")
	var t: int = int(bits[0].trim_prefix("t"))
	var c: int = ["sound", "wreck", "patched"].find(bits[1]) if bits.size() > 1 else 0
	var p: Array = []
	for i: int in range(2, bits.size()):
		p.append(bits[i])
	return [t, maxi(c, 0), p]


func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.42, 0.56, 0.74)
	sm.sky_horizon_color = Color(0.86, 0.78, 0.66)
	sm.ground_horizon_color = Color(0.7, 0.6, 0.5)
	sm.ground_bottom_color = Color(0.4, 0.34, 0.27)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, float(_args.get("sun-yaw", "35")), 0)
	sun.light_energy = 2.3
	sun.light_color = Color(1.0, 0.86, 0.7)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.46, 0.42, 0.35)
	gm.roughness = 0.95
	pm.material = gm
	ground.mesh = pm
	add_child(ground)
	_cam = Camera3D.new()
	_cam.fov = 32.0
	add_child(_cam)
	_cam.current = true


func _process(_delta: float) -> void:
	if _queue.is_empty() and _wait == 0:
		if _out != "":
			get_tree().quit()
		return
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			var job: Array = _queue.pop_front()
			var path: String = "%s_%s_%s.png" % [_out, job[0], job[1]]
			get_viewport().get_texture().get_image().save_png(path)
			print("[pieces] saved ", path)
		return
	var job2: Array = _queue[0]
	var sp: Array = spec(str(job2[0]))
	if _ship:
		_ship.free()
	_ship = ShipModel.new()
	_ship.ground_lights = false
	add_child(_ship)
	_ship.set_look(int(sp[0]), PackedStringArray(sp[2]), int(sp[1]))
	var e: Vector2 = ShipModel.extent(int(sp[0]))
	var ctr := Vector3(0, 1.3, (e.x - 6.4) * 0.5 - 0.1)
	if _args.has("focus"):
		var fb: PackedStringArray = str(_args["focus"]).split(",")
		ctr = Vector3(float(fb[0]), float(fb[1]), float(fb[2]))
	var span: float = maxf(e.x, e.y * 1.6)
	var dir: Vector3
	match str(job2[1]):
		"r": dir = Vector3(0.75, 0.42, -0.62)
		"s": dir = Vector3(1, 0.12, 0.0)
		"t": dir = Vector3(0.001, 1, 0.0)
		"b": dir = Vector3(0.2, 0.1, 1.0)
		"l": dir = Vector3(-0.78, 0.42, 0.6)
		_: dir = Vector3(0.78, 0.42, 0.6)
	dir = dir.normalized()
	var dist: float = span * 0.62 / tan(deg_to_rad(_cam.fov * 0.5)) * float(_args.get("zoom", "0.6")) * (1.25 if int(sp[0]) >= 5 and not _args.has("zoom") else 1.0)
	_cam.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.9 else Vector3.FORWARD), ctr + dir * dist)
	_wait = 8


## Builds every tier x condition x piece set; returns the number of failures.
func _check() -> int:
	var bad: int = 0
	var n: int = 0
	# A plain build(t) must stay exactly as before: no piece nodes, nothing extra.
	for t: int in range(1, ShipTiers.MAX_LOOK + 1):
		var a := ShipModel.new()
		add_child(a)
		a.build(t)
		var b := ShipModel.new()
		add_child(b)
		b.set_look(t, PackedStringArray(), ShipModel.COND_SOUND)
		if _count(a) != _count(b) or a.find_child("Pieces", false, false) != null:
			push_error("[pieces] Mk %d: set_look with nothing differs from build" % t)
			bad += 1
		a.free()
		b.free()
	for t: int in range(1, ShipTiers.MAX_LOOK + 1):
		for c: int in [ShipModel.COND_SOUND, ShipModel.COND_WRECK, ShipModel.COND_PATCHED]:
			for mask: int in 32:
				var set := PackedStringArray()
				for i: int in ShipModel.PIECES.size():
					if mask & (1 << i):
						set.append(ShipModel.PIECES[i])
				var s := ShipModel.new()
				add_child(s)
				s.set_look(t, set, c)
				n += 1
				var why: String = _verify(s, t, set, c)
				if why != "":
					push_error("[pieces] Mk %d cond %d %s: %s" % [t, c, set, why])
					bad += 1
				# Rebuilding through build() keeps the look.
				if mask == 31 and c == ShipModel.COND_PATCHED:
					s.build(t)
					why = _verify(s, t, set, c)
					if why != "":
						push_error("[pieces] rebuild Mk %d: %s" % [t, why])
						bad += 1
					for _k: int in 30:
						s._process(1.0 / 30.0)
				s.free()
	print("[pieces] built %d combinations" % n)
	return bad


func _verify(s: ShipModel, t: int, set: PackedStringArray, c: int) -> String:
	if s.tier != t or s.condition != c or s.pieces != set:
		return "state not kept"
	if s.transform != Transform3D.IDENTITY:
		return "root moved"
	for id: String in ShipModel.PIECES:
		var pn: Node3D = s.piece_node(id)
		if (id in set) != (pn != null):
			return "piece_node(%s) is %s" % [id, pn]
		if pn:
			if pn.find_children("*", "MeshInstance3D", true, false).is_empty():
				return "%s has no meshes" % id
			if not pn.scale.is_equal_approx(Vector3.ONE):
				return "%s rest scale" % id
	for nd: Node in s.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = nd
		if mi.mesh == null:
			return "%s has no mesh" % mi.name
		if mi.material_override == null:
			for i: int in mi.mesh.get_surface_count():
				if mi.get_surface_override_material(i) == null and mi.mesh.surface_get_material(i) == null:
					return "%s surface %d unmapped" % [mi.name, i]
	var smoke: int = s.find_children("*", "CPUParticles3D", true, false).size() + s.find_children("*", "GPUParticles3D", true, false).size()
	if (c == ShipModel.COND_WRECK) != (smoke > 0):
		return "smoke %d" % smoke
	if s.plume == null or s.hatch == null:
		return "plume / canopy missing"
	return ""


func _count(n: Node) -> int:
	var k: int = 1
	for c: Node in n.get_children():
		k += _count(c)
	return k
