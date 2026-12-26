extends RefCounted
## What stands along a race (races.gd): the start board, the flags and buoys of its gates, the boost
## mats, the cloth over the finish and the light over the next gate. Painted wood, rope and cloth, put
## up by the robots. A gate's piece looks along -Z, the way through; the board's front is +Z.

const Reg := preload("res://planet/planets/tidewell/fun_regatta_props.gd")
const MailProps := preload("res://planet/planets/tidewell/mail_props.gd")
const Rocks := preload("res://planet/planets/tidewell/outskirts_rocks.gd")
const CYAN := Color(0.42, 0.9, 1.0)
const LEFT := "pad:#e8743b"
const RIGHT := "pad:#2f8f9d"
const CHALK := "pad:#f1ead8"
const SLATE := "pad:#27424d"
const SEE_M: float = 330.0


static func _builder(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, {}, "restored")


static func _done(root: Node3D, b: KitMesh.Builder, far_m: float = SEE_M) -> Node3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = far_m
	mesh.set_meta("no_collide", true)
	root.add_child(mesh)
	return root


## Two poles with a feather flag each, `half` metres to either side: orange on the left, teal on the right.
static func flags(half: float) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6200)
	for s: float in [-1.0, 1.0]:
		_pole(b, Vector3(s * half, 0, 0), s, LEFT if s < 0.0 else RIGHT, 1.0)
	return _done(root, b)


## One flag to fetch: both its sides fly, so it is seen from everywhere.
static func flag(afloat: bool) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6215)
	var foot: float = 0.0
	if afloat:
		foot = 0.4
		b.cyl(LEFT, 0.85, 0.55, KitMesh.xf(Vector3(0, 0.05, 0)), 0.16, 16)
		b.cyl(CHALK, 0.62, 0.24, KitMesh.xf(Vector3(0, 0.41, 0)), 0.07, 14)
	for s: float in [-1.0, 1.0]:
		_pole(b, Vector3(0, foot, 0), s, LEFT, 1.25 if afloat else 1.0)
	return _done(root, b, 420.0)


static func _pole(b: KitMesh.Builder, at: Vector3, s: float, cloth: String, k: float) -> void:
	b.cyl("rubber", 0.24 * k, 0.14, KitMesh.xf(at + Vector3(0, 0.06, 0)), 0.03, 12)
	b.rod(CHALK, at - Vector3(0, 0.3, 0), at + Vector3(0, 3.1 * k, 0), 0.035 * k, 7)
	for i: int in 7:  # the flag, narrower toward its tip and a little full of wind
		var y: float = 2.95 - i * 0.27
		var wide: float = 0.62 - 0.05 * absf(i - 1.5)
		var t := Transform3D(Basis(Vector3.UP, s * 0.12 * sin(i * 0.9)), at + Vector3(s * wide * 0.5 * k, y * k, 0.05 * sin(i * 0.8)))
		b.box(CHALK if i in [2, 4] else cloth, Vector3(wide, 0.275, 0.018) * k, t, 0.004)


## Two buoys with a flag, for a gate at sea.
static func buoys(half: float) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6210)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * half, 0.05, 0)
		b.cyl(LEFT if s < 0.0 else RIGHT, 0.85, 0.55, KitMesh.xf(at), 0.16, 16)
		b.cyl(CHALK, 0.62, 0.24, KitMesh.xf(at + Vector3(0, 0.36, 0)), 0.07, 14)
		_pole(b, at + Vector3(0, 0.4, 0), s, LEFT if s < 0.0 else RIGHT, 1.25)
	return _done(root, b, 420.0)


## A boost mat: three chevrons on the ground (or on a raft), pointing along -Z. It fills Lumi's boost.
static func mat(afloat: bool) -> Node3D:
	var root := Node3D.new()
	var k: float = 1.7 if afloat else 1.0
	if afloat:
		var b := _builder(6221)
		for s: float in [-1.0, 1.0]:  # two rows of floats hold it in place
			for i: int in 4:
				b.cyl("pad:#2f8f9d" if i % 2 else CHALK, 0.2, 0.26, KitMesh.xf(Vector3(s * 2.3, 0.02, (i - 1.5) * 1.5)), 0.08, 10)
		_done(root, b, 220.0)
	var glow := MeshInstance3D.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 3:
		var z: float = (1.0 - i) * 1.15 * k
		for s: float in [-1.0, 1.0]:
			var q: Array[Vector3] = [Vector3(0, 0, z - 0.75 * k), Vector3(s * 1.25 * k, 0, z + 0.2 * k), Vector3(s * 1.25 * k, 0, z + 0.62 * k), Vector3(0, 0, z - 0.33 * k)]
			for n: int in [0, 1, 2, 0, 2, 3]:
				tool.set_color(Color(1, 1, 1, 0.55 + 0.2 * i))
				tool.add_vertex(q[n])
	glow.mesh = tool.commit()
	glow.material_override = _light(CYAN, 0.8)
	glow.position.y = 0.42 if afloat else 0.09
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.visibility_range_end = 220.0
	glow.set_meta("no_collide", true)
	root.add_child(glow)
	return root


static func _light(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(c, a)
	m.disable_receive_shadows = true
	return m


## The light over the gate to take next: two slim beams at its sides and an arrow between them.
static func beacon() -> Node3D:
	var root := Node3D.new()
	for s: float in [-1.0, 1.0]:
		var beam := MeshInstance3D.new()
		beam.name = "Left" if s < 0.0 else "Right"
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for turn: int in 2:
			var side: Vector3 = Vector3.RIGHT if turn == 0 else Vector3.BACK
			for part: Array in [[0.0, 0.55, 0.5, 0.35], [0.5, 0.35, 1.0, 0.0]]:
				var lo: Vector3 = Vector3.UP * 9.0 * float(part[0])
				var hi: Vector3 = Vector3.UP * 9.0 * float(part[2])
				for v: Array in [[lo - side * 0.13, part[1]], [lo + side * 0.13, part[1]], [hi + side * 0.13, part[3]], [lo - side * 0.13, part[1]], [hi + side * 0.13, part[3]], [hi - side * 0.13, part[3]]]:
					tool.set_color(Color(1, 1, 1, v[1]))
					tool.add_vertex(v[0])
		beam.mesh = tool.commit()
		var m := _light(Color(0.3, 1.0, 0.5), 0.9)  # the green of race_guide.gd
		m.disable_fog = true
		beam.material_override = m
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.set_meta("no_collide", true)
		root.add_child(beam)
	return root


static func spread(light: Node3D, half: float) -> void:
	(light.get_node("Left") as Node3D).position.x = -half
	(light.get_node("Right") as Node3D).position.x = half


## Two posts with a chequered cloth between them: the start and the finish.
static func line(half: float, afloat: bool) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6230)
	# The view follows up to 7 m up at sea and 5.3 m on land: the cloth hangs above it, or it stands across the picture.
	var top: float = 10.2 if afloat else 7.6
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * (half + 0.4), 0, 0)
		if afloat:
			b.cyl(SLATE, 1.1, 0.6, KitMesh.xf(at + Vector3(0, 0.05, 0)), 0.16, 16)
		else:
			b.cyl("rubber", 0.42, 0.2, KitMesh.xf(at + Vector3(0, 0.08, 0)), 0.05, 14)
		b.rod(Reg.TIMBER_DARK, at - Vector3(0, 0.4, 0), at + Vector3(0, top + 0.35, 0), 0.09, 9)
		b.cyl(LEFT if s < 0.0 else RIGHT, 0.14, 0.2, KitMesh.xf(at + Vector3(0, top + 0.4, 0)), 0.06, 10)
	b.rod(Reg.ROPE, Vector3(-half - 0.4, top + 0.12, 0), Vector3(half + 0.4, top + 0.12, 0), 0.025, 6)
	var n: int = int(round(half * 2.0 / 0.55))
	var w: float = half * 2.0 / n
	for i: int in n:
		for row: int in 2:
			var sag: float = 0.22 * sin(PI * (i + 0.5) / n)
			b.box(CHALK if (i + row) % 2 else SLATE, Vector3(w, 0.5, 0.02), KitMesh.xf(Vector3(-half + (i + 0.5) * w, top - 0.18 - row * 0.5 - sag, 0.03 * sin(i * 0.9))), 0.004)
	return _done(root, b, 420.0)


## The start board: the race's name, who races and the best time. "Best" is written anew after a race.
static func board(title: String, lines: Array, afloat: bool) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6240)
	if afloat:  # it stands on a raft of planks and drums
		for i: int in 7:
			b.box(["wood:#8f6a47", "wood:#a27a55", "wood:#7f6350"][i % 3], Vector3(0.5, 0.09, 3.0), KitMesh.xf(Vector3((i - 3) * 0.53, 0.32, 0)), 0.02)
		for s: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				b.cyl(LEFT if s * z > 0.0 else RIGHT, 0.36, 1.1, KitMesh.xf(Vector3(s * 1.3, 0.0, z * 0.9), Vector3(0, 0, 90)), 0.05, 14)
	var foot: float = 0.35 if afloat else 0.0
	for x: float in [-1.25, 1.25]:
		b.rod(Reg.TIMBER_DARK, Vector3(x, foot - 0.4, -0.05), Vector3(x, foot + 2.6, -0.05), 0.07, 8)
	for i: int in 5:
		b.box([Reg.TIMBER, "wood:#a27a55", "wood:#7f6350"][(i * 2) % 3], Vector3(2.75 - 0.05 * (i % 3), 0.33, 0.055), KitMesh.xf(Vector3(0.01 * (i % 3), foot + 1.0 + i * 0.345, 0), Vector3(0, 0, 0.3 * ((i * 7) % 3 - 1))), 0.014)
	b.box(SLATE, Vector3(2.5, 0.5, 0.03), KitMesh.xf(Vector3(0, foot + 2.28, 0.045)), 0.008)
	b.box(CHALK, Vector3(2.5, 1.08, 0.025), KitMesh.xf(Vector3(0, foot + 1.42, 0.042)), 0.006)
	for i: int in 9:  # a chequered edge under the name
		b.box(SLATE, Vector3(0.139, 0.07, 0.006), KitMesh.xf(Vector3(-1.11 + i * 0.2775, foot + 1.92, 0.057)), 0.002)
	_done(root, b, 220.0)
	root.add_child(Reg.words(title, Vector3(0, foot + 2.28, 0.064), 0.36, 2.3, Color("#f6ead0")))
	for i: int in lines.size():
		var l: Label3D = Reg.words(str(lines[i]), Vector3(0, foot + 1.7 - i * 0.3, 0.058), 0.24, 2.3, Color("#27424d"))
		l.name = "Line%d" % i
		root.add_child(l)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.6, 1.4, 3.0) if afloat else Vector3(2.8, 2.6, 0.25)
	shape.shape = box
	shape.position.y = box.size.y * 0.5
	body.add_child(shape)
	root.add_child(body)
	return root


static func set_line(root: Node3D, i: int, text: String) -> void:
	var l := root.get_node_or_null("Line%d" % i) as Label3D
	if l != null:
		Reg.set_words(l, text, 0.24, 2.3)


## A stone arch like the ones that stand in Tidewell's sea, with its two legs solid.
static func arch() -> Node3D:
	var root := Node3D.new()
	for far: bool in [false, true]:
		var m := MeshInstance3D.new()
		m.mesh = KitMesh.cached("race_arch%s" % far, func() -> Mesh: return Rocks.stack(3, true, far))
		m.set_meta("no_collide", true)
		m.visibility_range_begin = 170.0 if far else 0.0
		m.visibility_range_end = 470.0 if far else 170.0
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(m)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	for leg: Array in [[-9.0, 3.8], [9.0, 3.5]]:
		var c := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = leg[1]
		cyl.height = 16.0
		c.shape = cyl
		c.position = Vector3(leg[0], 6.0, 0)
		body.add_child(c)
	root.add_child(body)
	return root
