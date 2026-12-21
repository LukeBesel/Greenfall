extends Node3D
## [a1] Many Lumis in one render: the six designs in a row and every Locker part choice on Aurora,
## each group shot from the front 3/4 and the back 3/4 under the turnaround's studio light.
##   res://tools/hero/lineup.tscn -- --fresh --out=DIR/line [--groups=designs,head,held,...] [--play]
## Writes <out>_<group>_f.png and _b.png. --play adds the play camera's angle (_p.png: from behind and above).
const GROUPS := {
	"designs": ["d:aurora", "d:bolt", "d:sprout", "d:pixel", "d:nova", "d:patch"],
	"head": ["head:none", "head:fin", "head:antenna", "head:sprout", "head:catears", "head:wings", "head:halo"],
	"held": ["held:none", "held:gear", "held:medkit", "held:toolbox", "held:watering_can", "held:holo"],
	"more": ["companion:butterfly", "companion:firefly", "companion:drone", "shoulders:pads", "chest:leaf", "chest:cross", "chest:heart"],
	"look": ["pattern:stripes", "pattern:moss", "wear:0.0", "wear:1.0", "paint:3a3f47", "side:ff5480", "glow:85ff5c"],
	"eyes": ["eye_shape:crescent", "eye_shape:round", "eye_shape:happy", "eye_shape:bar", "eye_shape:heart"],
}
const GAP := 1.25
var _out: String
var _todo: Array = []   # [group, suffix]
var _models: Array = []
var _cam: Camera3D
var _rig: Node3D
var _t: float = 0.0
var _state: int = 0
var _label_root: Node3D


func _ready() -> void:
	_out = DevHooks.get_s("out", "screenshots/hero/line")
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.2, 0.2, 0.21)
	sm.sky_horizon_color = Color(0.3, 0.22, 0.17)
	sm.ground_horizon_color = Color(0.24, 0.16, 0.11)
	sm.ground_bottom_color = Color(0.08, 0.055, 0.04)
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.065, 0.065)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_rig = Node3D.new()
	add_child(_rig)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.97, 0.94)
	key.light_energy = 1.15
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 14.0
	_rig.add_child(key)
	key.look_at_from_position(Vector3(1.7, 2.8, -2.4), Vector3.ZERO, Vector3.UP)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.72, 0.5)
	rim.light_energy = 0.9
	_rig.add_child(rim)
	rim.look_at_from_position(Vector3(-2.4, 1.4, 2.6), Vector3.ZERO, Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.62, 0.74, 1.0)
	fill.light_energy = 0.35
	_rig.add_child(fill)
	fill.look_at_from_position(Vector3(-2.5, 0.8, -3.0), Vector3.ZERO, Vector3.UP)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.05, 0.05, 0.055)
	gm.roughness = 0.6
	pm.material = gm
	ground.mesh = pm
	add_child(ground)
	_cam = Camera3D.new()
	_cam.fov = 20.0
	add_child(_cam)
	_cam.current = true
	var want: PackedStringArray = DevHooks.get_s("groups", "designs,head,held,more,look,eyes").split(",", false)
	for g: String in want:
		if GROUPS.has(g):
			for sfx: String in (["f", "b", "p"] if DevHooks.has("play") else ["f", "b"]):
				_todo.append([g, sfx])


func _build(group: String) -> void:
	for m: Node in _models:
		m.queue_free()
	_models.clear()
	if _label_root:
		_label_root.queue_free()
	_label_root = Node3D.new()
	add_child(_label_root)
	var items: Array = GROUPS[group]
	for k: int in items.size():
		var kv: PackedStringArray = str(items[k]).split(":")
		var m := PatchModel.new()
		if kv[0] == "d":
			m.preview_variant = kv[1]
		else:
			m.preview_variant = "aurora"
			var st: Dictionary = LumiStyle.preset("aurora")
			LumiStyle.set_value(st, kv[0], ("#" + kv[1]) if kv[0] in LumiStyle.COLOR_SLOTS else (float(kv[1]) if kv[0] == "wear" else kv[1]))
			m.set_meta("lumi_style", st)
		m.position = Vector3((k - (items.size() - 1) * 0.5) * GAP, 0, 0)
		add_child(m)
		m.set_happy(0.5)
		_models.append(m)
		var l := Label3D.new()
		l.text = kv[1] if kv[0] == "d" else "%s: %s" % [kv[0], kv[1]]
		l.font_size = 40
		l.pixel_size = 0.0022
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.position = m.position + Vector3(0, 1.72, 0)
		_label_root.add_child(l)


func _aim(sfx: String, n: int) -> void:
	var w: float = n * GAP
	var vs: Vector2 = get_viewport().get_visible_rect().size
	# the row fills the frame's width, or its height when the row is short (figure + label = 2.1 m)
	var d: float = maxf(w / (2.0 * tan(deg_to_rad(_cam.fov * 0.5)) * (vs.x / vs.y)), 2.1 / (2.0 * tan(deg_to_rad(_cam.fov * 0.5)))) * 1.04
	var tgt := Vector3(0, 0.88, 0)
	match sfx:
		"f":
			_cam.position = tgt + Vector3(0.0, 0.12, -1.0).normalized() * d
			_rig.rotation.y = 0.0
		"b":
			_cam.position = tgt + Vector3(0.0, 0.12, 1.0).normalized() * d
			_rig.rotation.y = PI
		"p":
			_cam.position = tgt + Vector3(0.0, 0.62, 1.0).normalized() * d
			_rig.rotation.y = PI
	_cam.look_at(tgt, Vector3.UP)
	# a 3/4 turn of every figure instead of the camera, so each one is seen from the same angle
	for m: Node3D in _models:
		m.rotation.y = deg_to_rad(-32.0 if sfx == "f" else 28.0)


func _process(delta: float) -> void:
	_t += delta
	if _todo.is_empty():
		get_tree().quit()
		return
	var g: String = _todo[0][0]
	var sfx: String = _todo[0][1]
	for m: PatchModel in _models:
		m._blink_timer = 100.0
		m._blink_t = -1.0
	if _state == 0:
		if sfx == "f":
			_build(g)
		_aim(sfx, (GROUPS[g] as Array).size())
		_state = 1
		_t = 0.0
	elif _state == 1 and _t > (6.0 if sfx == "f" else 1.5):
		_aim(sfx, (GROUPS[g] as Array).size())
		DevHooks.save_viewport("%s_%s_%s.png" % [_out, g, sfx])
		_todo.pop_front()
		_state = 0
