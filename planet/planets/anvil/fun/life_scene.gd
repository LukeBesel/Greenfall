extends Node3D
## One small scene of life at an Anvil base (life_scenes.gd builds them, life.gd places them): its
## models, the parts of it that move, the crew robots in it and what happens on E.
## +Z faces whoever walks up. Nothing runs while Lumi is far off (awake).

const Props := preload("res://planet/planets/anvil/foundry_job_props.gd")
const SEE_M: float = 150.0
const WAVE_M: float = 7.0
const WAVE_S: float = 1.8

var kind: String = ""
var opts: Dictionary = {}
## What E does here ({} for scenes that just go on by themselves), and where.
var answer: Callable = Callable()
var answer_at: Node3D
var reach_m: float = 2.6
## Seconds until E answers again: the last answer is still playing.
var busy: float = 0.0
## Extra work of the scene's own, each frame: func(delta: float).
var on_step: Callable = Callable()
var mem: Dictionary = {}
var t: float = 0.0
var robots: Array[RobotVisual] = []
var awake: bool = false

var _bits: Array[Dictionary] = []
var _steam: Array[CPUParticles3D] = []
var _seen: bool = false  # Lumi is close and has been waved at

static var _puff: StandardMaterial3D
static var _neat: ShaderMaterial


func _init() -> void:
	set_process(false)


## Runs the scene (Lumi is near) or rests it where it is.
func set_awake(on: bool) -> void:
	if on == awake:
		return
	awake = on
	set_process(on)
	for p: CPUParticles3D in _steam:
		p.emitting = on


func _process(delta: float) -> void:
	t += delta
	busy = maxf(0.0, busy - delta)
	for bit: Dictionary in _bits:
		_move(bit, delta)
	for r: RobotVisual in robots:
		_live(r, delta)
	if on_step.is_valid():
		on_step.call(delta)


func use() -> bool:
	if busy > 0.0 or not answer.is_valid():
		return false
	busy = 1.2
	answer.call()
	return true


# --- Moving parts -------------------------------------------------------------------------------

## Turns for ever about its own axis (rad/s). The bit is returned: "speed" may be changed later.
func spin(node: Node3D, speed: float, axis: Vector3 = Vector3.UP) -> Dictionary:
	return _bit({"node": node, "how": "spin", "speed": speed, "axis": axis})


## Swings to and fro: amp in radians. "kick" (added by a touch) dies down by itself.
func sway(node: Node3D, amp: float, hz: float, axis: Vector3 = Vector3.BACK, phase: float = 0.0) -> Dictionary:
	return _bit({"node": node, "how": "sway", "amp": amp, "hz": hz, "axis": axis, "phase": phase, "kick": 0.0, "rest": node.basis})


## Follows a line of points, nose first. Closed: round and round.
func run(node: Node3D, points: PackedVector3Array, speed: float, offset: float = 0.0) -> Dictionary:
	var curve := Curve3D.new()
	curve.bake_interval = 0.08
	for p: Vector3 in points:
		curve.add_point(p)
	var bit: Dictionary = _bit({"node": node, "how": "run", "speed": speed, "curve": curve, "at": offset, "long": curve.get_baked_length()})
	_move(bit, 0.0)
	return bit


func _bit(bit: Dictionary) -> Dictionary:
	_bits.append(bit)
	return bit


func _move(bit: Dictionary, delta: float) -> void:
	var node: Node3D = bit["node"]
	match bit["how"]:
		"spin":
			node.rotate_object_local(bit["axis"], float(bit["speed"]) * delta)
		"sway":
			bit["kick"] = move_toward(float(bit["kick"]), 0.0, delta * 0.12)
			var swing: float = float(bit["amp"]) + float(bit["kick"])
			node.basis = (bit["rest"] as Basis) * Basis(bit["axis"], sin(t * TAU * float(bit["hz"]) + float(bit["phase"])) * swing)
		"run":
			bit["at"] = fposmod(float(bit["at"]) + float(bit["speed"]) * delta, float(bit["long"]))
			var curve: Curve3D = bit["curve"]
			var here: Vector3 = curve.sample_baked(bit["at"])
			var next: Vector3 = curve.sample_baked(fposmod(float(bit["at"]) + 0.12, float(bit["long"])))
			node.position = here
			var ahead: Vector3 = next - here
			if ahead.length_squared() > 0.0001 and absf(ahead.normalized().y) < 0.98:
				node.basis = Basis.looking_at(ahead, Vector3.UP)


# --- Robots -------------------------------------------------------------------------------------

## The k-th crew robot of the scene; yaw 0 looks at whoever walks up. rest: it dozes.
func robot(k: int, at: Vector3, yaw_deg: float = 0.0, rest: bool = false) -> RobotVisual:
	var crew: Array = opts.get("robots", [["scoopie", "restored"], ["haulbug", "restored"]])
	var who: Array = crew[k % crew.size()]
	var stand := Node3D.new()
	stand.position = at
	stand.rotation_degrees.y = yaw_deg + 180.0  # their faces are on -Z
	add_child(stand)
	var v := RobotVisual.new()
	stand.add_child(v)
	v.build(str(who[0]), str(who[1]))
	v.mood = RobotVisual.MOOD_REST if rest else RobotVisual.MOOD_READY
	v.set_meta("wave", 0.0)
	robots.append(v)
	return v


## What it watches while Lumi isn't near: the bale, the board, the kite.
static func watch(v: RobotVisual, node: Node3D) -> void:
	v.set_meta("eye_on", node)


static func wave(v: RobotVisual) -> void:
	v.set_meta("wave", WAVE_S)
	v.nod()


func wave_all() -> void:
	for v: RobotVisual in robots:
		wave(v)


func _live(v: RobotVisual, delta: float) -> void:
	var left: float = maxf(0.0, float(v.get_meta("wave")) - delta)
	v.set_meta("wave", left)
	v.salute = sin(clampf(left / WAVE_S, 0.0, 1.0) * PI)
	var him: Variant = mem.get("lumi")
	var seen: Node3D = v.get_meta("eye_on") as Node3D if v.has_meta("eye_on") else null
	if him is Vector3 and _seen and v.mood != RobotVisual.MOOD_REST and (left > 0.0 or seen == null):
		v.attend = him
	else:
		v.attend = seen.global_position if is_instance_valid(seen) else Vector3.ZERO
	v.animate(float(v.get_meta("speed", 0.0)), bool(v.get_meta("works", false)), delta)


## Where Lumi is (global, his head). The first time he comes close the robots greet him.
func meet(him: Vector3) -> bool:
	mem["lumi"] = him
	var near: bool = him.distance_to(global_position) < WAVE_M + (1.5 if _seen else 0.0)
	var fresh: bool = near and not _seen
	_seen = near
	if fresh:
		for v: RobotVisual in robots:
			if v.mood != RobotVisual.MOOD_REST:
				wave(v)
	return fresh


# --- Models -------------------------------------------------------------------------------------

static func builder(seed_v: int = 1) -> KitMesh.Builder:
	return KitMesh.Builder.new(8300 + seed_v, {}, "restored")


## One mesh of what was put in the builder. Coloured lights keep their colour (Props' glow).
func mesh(b: KitMesh.Builder, parent: Node3D = null, at: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var home: Node3D = parent if parent else self
	var mi: MeshInstance3D = AnvilHubs.node(b, home, "Part", true)
	mi.position = at
	mi.visibility_range_end = SEE_M
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i: int in mi.mesh.get_surface_count():
		var m: ShaderMaterial = mi.get_active_material(i) as ShaderMaterial
		if m and m.shader == KitMat.TRIM_SHADER:
			mi.set_surface_override_material(i, Props._glow())
		elif m and (mi.mesh as ArrayMesh).surface_get_name(i) == "paint":
			mi.set_surface_override_material(i, _small_paint(m))
	return mi


## The kit's paint with next to no chips: on a mug or a sail they are as big as the thing itself.
static func _small_paint(kit: ShaderMaterial) -> ShaderMaterial:
	if _neat == null:
		_neat = kit.duplicate()
		_neat.set_shader_parameter("edge_wear", 0.06)
		_neat.set_shader_parameter("rust", 0.0)
		_neat.set_shader_parameter("grime", 0.18)
	return _neat


func pivot(at: Vector3, parent: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.position = at
	(parent if parent else self).add_child(n)
	return n


## A thin wisp of steam.
func steam(at: Vector3, size: float = 0.22, parent: Node3D = null, amount: int = 5) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = awake
	p.amount = amount
	p.lifetime = 2.4
	p.position = at
	p.direction = Vector3.UP
	p.spread = 9.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.22
	p.initial_velocity_max = 0.36
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 0.98, 0.95, 0.0), Color(1, 0.98, 0.95, 0.42), Color(1, 0.98, 0.95, 0.0)])
	p.color = Color(1, 1, 1, 1)
	p.local_coords = true
	p.preprocess = 2.4  # else those not out yet stand at the spout as one dark dot
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(size, size) * 1.6
	q.material = _puff_mat()
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 45.0
	(parent if parent else self).add_child(p)
	_steam.append(p)
	return p


static func _puff_mat() -> StandardMaterial3D:
	if _puff == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 32
		tex.height = 32
		_puff = StandardMaterial3D.new()
		_puff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_puff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_puff.vertex_color_use_as_albedo = true
		_puff.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_puff.albedo_texture = tex
	return _puff


## Something solid to bump into; the camera goes through.
func solid(size: Vector3, at: Vector3, yaw_deg: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at + Vector3(0, size.y * 0.5, 0)
	body.rotation_degrees.y = yaw_deg
	add_child(body)


func sound(name_: String, else_: String, pitch: float = 1.0, db: float = -4.0) -> void:
	var own: String = "an_fun_" + name_
	var has_own: bool = Audio.has_sound(own)
	Audio.play_at(own if has_own else else_, global_position, 1.0 if has_own else pitch, db, 0.02, "", 6.0, 40.0)
