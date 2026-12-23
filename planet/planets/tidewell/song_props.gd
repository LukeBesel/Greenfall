extends RefCounted
## What floats on the sea in "The song under the water": the corks of Corran's nets, the buoy that
## listens for the whale, the ring where it sings. y = 0 is the sea's surface.

const FOAM := "res://planet/planets/tidewell/whale_foam.gdshader"
const LAMPS: int = 5


static func _done(root: Node3D, b: KitMesh.Builder, far_m: float = 300.0) -> Node3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = far_m
	root.add_child(mesh)
	return root


## A line of corks with a flag that marks a net under the water. torn: cut, the line lies loose.
static func net_float(torn: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5510, {}, "repaired")
	var line := PackedVector3Array()
	for k: int in 15:
		var t: float = k / 14.0
		line.append(Vector3((t - 0.5) * (4.2 if not torn else 2.4), 0.05, sin(t * (4.0 if not torn else 11.0)) * (0.25 if not torn else 0.6)))
	b.tube("paint:#a08a60", line, 0.035, 6, 0.0)
	for k: int in 8:
		var p: Vector3 = line[k * 2]
		var ahead: Vector3 = (line[mini(k * 2 + 1, 14)] - line[maxi(k * 2 - 1, 0)]).normalized()
		b.cyl("paint:#e06a2c" if k % 3 else "paint:#f1e8d2", 0.17, 0.34, KitMesh.look_y(p - ahead * 0.17 + Vector3.UP * 0.03, ahead), 0.07, 12)
	if not torn:
		b.cyl("paint:#c8402f", 0.3, 0.42, KitMesh.xf(Vector3(0, -0.16, 0)), 0.1, 14)
		b.rod("steel", Vector3(0, 0.2, 0), Vector3(0, 1.9, 0), 0.025, 6)
		b.box("paint:#f2b233", Vector3(0.62, 0.4, 0.02), KitMesh.xf(Vector3(0.32, 1.66, 0), Vector3(0, 0, -4)), 0.004)
	return _done(root, b)


## A buoy that listens: a horn under the water and one above, a dial, and five lamps up its mast.
## set_loud() turns the dial's "Needle" and lights "Lamp0" to "Lamp4".
static func song_buoy() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5520, {}, "repaired")
	b.add("paint:#f2b233", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.7, 0), Vector3(0.55, -0.62, 0), Vector3(1.0, -0.15, 0), Vector3(1.05, 0.12, 0), Vector3(0.92, 0.3, 0), Vector3(0.45, 0.42, 0), Vector3(0, 0.44, 0)]), 24))
	b.cyl("paint:#2f5f86", 1.08, 0.16, KitMesh.xf(Vector3(0, -0.02, 0)), 0.04, 24)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + PI / 6.0
		b.rod("steel", Vector3(cos(a) * 0.7, 0.3, sin(a) * 0.7), Vector3(cos(a) * 0.2, 2.5, sin(a) * 0.2), 0.045, 8)
	b.cyl("steel", 0.3, 0.08, KitMesh.xf(Vector3(0, 2.48, 0)), 0.02, 16)
	# The horn, turned up and forward.
	var t: Transform3D = KitMesh.xf(Vector3(0, 2.55, 0), Vector3(58, 0, 0))
	b.add("paint:#c4933a", KitMesh.lathe(PackedVector3Array([Vector3(0.06, 0, 0), Vector3(0.09, 0.35, 0), Vector3(0.16, 0.7, 0), Vector3(0.3, 0.95, 0), Vector3(0.56, 1.12, 0), Vector3(0.58, 1.14, 0), Vector3(0.53, 1.12, 0), Vector3(0.27, 0.93, 0), Vector3(0.12, 0.7, 0), Vector3(0.0, 0.4, 0)]), 22), t)
	# The dial on the front legs.
	var face: Transform3D = KitMesh.xf(Vector3(0, 1.35, 0.52), Vector3(74, 0, 0))
	b.cyl("dark_steel", 0.42, 0.14, face * KitMesh.xf(Vector3(0, -0.1, 0)), 0.03, 24)
	b.cyl("paint:#f1e8d2", 0.36, 0.02, face * KitMesh.xf(Vector3(0, 0.035, 0)), 0.004, 24)
	for k: int in 7:
		var a: float = lerpf(-1.1, 1.1, k / 6.0)
		b.box("paint:#c8402f" if k > 4 else "paint:#23404a", Vector3(0.022, 0.012, 0.07), face * KitMesh.xf(Vector3(sin(a) * 0.29, 0.058, -cos(a) * 0.29), Vector3(0, -rad_to_deg(a), 0)), 0.002)
	_done(root, b)
	var hub := Node3D.new()
	hub.transform = face * KitMesh.xf(Vector3(0, 0.07, 0))
	root.add_child(hub)
	var needle := Node3D.new()
	needle.name = "Needle"
	hub.add_child(needle)
	var n := KitMesh.Builder.new(5521, {}, "restored")
	n.box("paint:#c8402f", Vector3(0.03, 0.014, 0.27), KitMesh.xf(Vector3(0, 0, -0.1)), 0.003)
	n.cyl("dark_steel", 0.04, 0.03, KitMesh.xf(Vector3(0, -0.01, 0)), 0.006, 10)
	_done(needle, n)
	var ball := SphereMesh.new()
	ball.radius = 0.1
	ball.height = 0.2
	ball.radial_segments = 12
	ball.rings = 6
	for k: int in LAMPS:
		var lamp := MeshInstance3D.new()
		lamp.name = "Lamp%d" % k
		lamp.mesh = ball
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.26, 0.28)
		m.roughness = 0.3
		m.emission = Color(0.35, 0.95, 1.0)
		lamp.material_override = m
		var a: float = lerpf(0.12, 0.9, k / float(LAMPS - 1))
		lamp.position = Vector3(cos(PI / 6.0) * lerpf(0.7, 0.2, a), lerpf(0.3, 2.5, a), sin(PI / 6.0) * lerpf(0.7, 0.2, a)) + Vector3(0.09, 0, 0.06)
		lamp.visibility_range_end = 300.0
		root.add_child(lamp)
	set_loud(root, 0.0)
	return root


## loud 0 to 1.
static func set_loud(buoy: Node3D, loud: float) -> void:
	var needle: Node3D = buoy.find_child("Needle", true, false) as Node3D
	if needle != null:
		needle.rotation.y = lerpf(1.1, -1.1, clampf(loud, 0.0, 1.0))
	for k: int in LAMPS:
		var lamp: MeshInstance3D = buoy.get_node_or_null("Lamp%d" % k) as MeshInstance3D
		if lamp != null:
			var m: StandardMaterial3D = lamp.material_override
			m.emission_enabled = loud * LAMPS > k + 0.5
			m.emission_energy_multiplier = 1.8


## A ring that spreads on the water once and is gone.
static func ring(size_m: float = 26.0, time_s: float = 3.2) -> Node3D:
	var root := Node3D.new()
	var sheet := QuadMesh.new()
	sheet.orientation = PlaneMesh.FACE_Y
	sheet.size = Vector2.ONE * size_m
	var m := ShaderMaterial.new()
	m.shader = load(FOAM)
	m.set_shader_parameter("mode", 1)
	m.set_shader_parameter("grown", 0.0)
	var n := MeshInstance3D.new()
	n.name = "Sheet"
	n.mesh = sheet
	n.material_override = m
	n.position.y = 0.14
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)
	root.tree_entered.connect(func() -> void:
		var go: Tween = root.create_tween()
		go.tween_property(m, "shader_parameter/grown", 1.0, time_s).from(0.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		go.tween_callback(root.queue_free), CONNECT_ONE_SHOT)
	return root
