extends RefCounted
## Fittings at Corran Rig, the ferry's shadow theatre, Tern Rocks and the Far Rig.
const P := preload("res://planet/planets/tidewell/fun_favours_props.gd")
const Outer := preload("res://planet/planets/tidewell/outer_props.gd")
const Watch := preload("res://planet/planets/tidewell/wind_watch_props.gd")
const SAIL_Z: float = -2.1
const TIER_Y: Array[float] = [0.68, 1.14, 1.6]
const COLOURS: Array[String] = [P.PAINTS[0], P.PAINTS[2], P.PAINTS[1]]
const RING_M: float = 2.85
const POST_H: float = 1.38


## A wet pipe has little jets as well as a light band. The drops fall towards this island.
static func spray(strong: bool) -> CPUParticles3D:
	var jet := CPUParticles3D.new()
	jet.local_coords = true
	jet.direction = Vector3(0.14, 1, 0.35)
	jet.spread = 9.0
	jet.amount = 64 if strong else 14
	jet.lifetime = 1.25 if strong else 0.65
	jet.initial_velocity_min = 4.4 if strong else 1.6
	jet.initial_velocity_max = 5.6 if strong else 2.1
	jet.gravity = Vector3(0, -10, 0)
	var drop := SphereMesh.new()
	drop.radius = 0.036 if strong else 0.021
	drop.height = drop.radius * 2.6
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = KitMat.paint("#87cbd5")
	jet.mesh = drop
	jet.visibility_range_end = 54.0
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.emitting = true
	return jet


static func pipe_piece(wet: bool, n: int) -> Node3D:
	var b := KitMesh.Builder.new(7460 + n)
	var h: float = 0.25 + 0.04 * sin(n * 1.31)
	var pts := PackedVector3Array([Vector3(0, -0.28, -1.48), Vector3(0, h, -1.16), Vector3(0, h, 1.16), Vector3(0, -0.28, 1.48)])
	b.tube(P.SEA if wet else "rusty", pts, 0.17, 10, 0.16)
	for s: float in [-1.0, 1.0]:
		P.disc(b, "steel", Vector3(0, h, s * 0.77), 0.215, 0.11)
	if wet:
		P.disc(b, P.CREAM, Vector3(0, h, -0.08), 0.18, 0.16)
	var root: Node3D = P.mesh(b)
	if wet:
		P.attach(root, spray(false), "Drips", Vector3(0, h + 0.17, 0))
	return root


static func pipe_joint(wet: bool) -> Node3D:
	var b := KitMesh.Builder.new(7461)
	b.cyl("steel", 0.38, 0.54, KitMesh.xf(Vector3(0, -0.25, 0)))
	b.cyl(P.SEA if wet else "rusty", 0.45, 0.12, KitMesh.xf(Vector3(0, 0.27, 0)))
	for k: int in 6:
		b.cyl("dark_steel", 0.042, 0.055, KitMesh.xf(Vector3(0.33 * cos(TAU * k / 6), 0.38, 0.33 * sin(TAU * k / 6))))
	return P.mesh(b)


static func leak() -> Node3D:
	var root: Node3D = pipe_joint(true)
	P.attach(root, spray(true), "Spray", Vector3(0, 0.41, 0))
	return root


static func bird_bath() -> Node3D:
	var root: Node3D = pipe_joint(true)
	var b := KitMesh.Builder.new(7462)
	b.cyl(P.BRASS, 0.19, 0.45, KitMesh.xf(Vector3(0, 0.38, 0)))
	P.turned(b, P.CREAM, [0.21, 0.73, 0.72, 0.87, 0.79, 1.03, 0.74, 1.03, 0.68, 0.91, 0.18, 0.86])
	b.cyl(P.SEA, 0.71, 0.04, KitMesh.xf(Vector3(0, 0.93, 0)))
	root.add_child(P.mesh(b))
	var bird: Node3D = sitting_tern()
	P.attach(root, bird, "Bather", Vector3(0.54, 1.11, 0))
	pose(bird, 0.0, 0.0)
	return root


static func valve_end(kind: String, n: int) -> Node3D:
	var b := KitMesh.Builder.new(7470 + n)
	b.cyl("steel", 0.16, 1.17, KitMesh.xf(Vector3(0, -0.27, 0)))
	b.cyl(P.SEA, 0.23, 0.14, KitMesh.xf(Vector3(0, 0.25, 0)))
	P.disc(b, P.BRASS, Vector3(0, 0.79, -0.04), 0.09, 0.45)
	match kind:
		"horn":
			P.turned(b, P.BRASS, [0.09, 0, 0.14, 0.25, 0.38, 0.46, 0.37, 0.51, 0.32, 0.51, 0.06, 0.14], KitMesh.xf(Vector3(0, 0.93, 0), Vector3(35, 0, -22)))
		"shower":
			b.tube("steel", PackedVector3Array([Vector3(0, 0.8, 0), Vector3(0, 2.2, 0), Vector3(0, 2.2, 0.75), Vector3(0, 2, 0.75)]), 0.065, 8, 0.12)
			b.cyl(P.CREAM, 0.28, 0.11, KitMesh.xf(Vector3(0, 1.93, 0.75)))
		"loose":
			b.box_on(P.PINE, Vector3(0.55, 0.13, 0.17), Vector3(0, 0.9, 0), Vector3(0, 0, 12))
	var root: Node3D = P.mesh(b)
	var w := KitMesh.Builder.new(7465)
	var rim := PackedVector3Array()
	for j: int in 21:
		var a: float = TAU * j / 20
		rim.append(Vector3(cos(a), sin(a), 0) * 0.32)
		if j % 5 == 0 and j < 20:
			w.rod(P.PAINTS[0], Vector3.ZERO, rim[j], 0.032)
	w.tube(P.PAINTS[0], rim, 0.045)
	P.disc(w, "steel", Vector3(0, 0, -0.03), 0.08, 0.08)
	P.attach(root, P.mesh(w), "Wheel", Vector3(0, 0.79, 0.42))
	return root


static func tub() -> Node3D:
	var b := KitMesh.Builder.new(7466)
	P.turned(b, P.CREAM, [0.95, -0.11, 0.95, 0.06, 0.77, 1.28, 0.69, 1.34, 0, 1.34])
	b.cyl(P.NAVY, 0.956, 0.07, KitMesh.xf(Vector3(0, 0.035, 0)))
	for s: float in [-1.0, 1.0]:
		b.box_on("steel", Vector3(0.22, 0.068, 0.38), Vector3(s * 0.99, 0.14, 0))
	return P.mesh(b)


static func theatre() -> Node3D:
	var b := KitMesh.Builder.new(7471)
	for s: float in [-1.0, 1.0]:
		b.box_on(P.OAK, Vector3(0.15, 3.99, 0.15), Vector3(s * 2.14, -0.24, SAIL_Z - 0.07))
		b.rod(P.ROPE, Vector3(s * 2.14, 3.5, SAIL_Z), Vector3(s * 2.63, -0.14, SAIL_Z + 0.69), 0.027)
	b.box_on(P.CREAM, Vector3(4.16, 3.24, 0.055), Vector3(0, 0.24, SAIL_Z - 0.03))
	b.box_on(P.OAK, Vector3(4.53, 0.12, 0.16), Vector3(0, 3.48, SAIL_Z))
	for j: int in 9:
		P.disc(b, P.BRASS, Vector3((j - 4) * 0.47, 3.39, SAIL_Z), 0.046)
	b.cyl(P.OAK, 0.34, 0.68, KitMesh.xf(Vector3(0, -0.24, 0)))
	b.cyl("steel", 0.054, 1.4, KitMesh.xf(Vector3(0, 0.41, 0)))
	b.rod("steel", Vector3(0, 0.37, 0), Vector3(0, 0.92, 0.69), 0.052)
	P.disc(b, P.NAVY, Vector3(0, 0.97, 0.56), 0.14, 0.25)
	P.disc(b, "trim:warm", Vector3(0, 0.97, 0.53), 0.113)
	return P.mesh(b)


## The rods at different depths line up at half and full turns. Their projected
## silhouettes use the same geometry, including the little jet above the whale.
static func tier(k: int) -> Node3D:
	var b := KitMesh.Builder.new(7472 + k)
	var metal: String = COLOURS[k]
	match k:
		0:
			for j: int in 3:
				var p := Vector3((j - 1) * 0.47, 0.1, (j - 1) * 0.24)
				b.rod(metal, p + Vector3(-0.23, 0.025, 0.08), p + Vector3(0, -0.065, -0.06), 0.053)
				b.rod(metal, p + Vector3(0, -0.065, -0.06), p + Vector3(0.23, 0.025, 0.08), 0.053)
		1:
			b.box(metal, Vector3(0.77, 0.29, 0.09), KitMesh.xf(Vector3(-0.12, -0.056, 0.17)), 0.043)
			P.disc(b, metal, Vector3(-0.464, -0.056, 0.11), 0.15, 0.09)
			b.rod(metal, Vector3(0.14, -0.141, 0.1), Vector3(0.49, 0.087, -0.12), 0.094)
			for s: float in [-1.0, 1.0]:
				b.rod(metal, Vector3(0.49, 0.087, -0.12), Vector3(0.49 + s * 0.18, 0.213, -0.24), 0.053)
			b.rod(metal, Vector3(-0.1, -0.14, 0), Vector3(0.02, -0.271, 0.23), 0.052)
		2:
			b.rod(metal, Vector3(-0.27, -0.37, 0.04), Vector3(-0.27, -0.2, -0.12), 0.029)
			for s: float in [-1.0, 1.0]:
				b.tube(metal, PackedVector3Array([Vector3(-0.27, -0.21, -0.12), Vector3(-0.27 + s * 0.079, -0.03, 0.14),
					Vector3(-0.27 + s * 0.21, -0.04, 0.22), Vector3(-0.27 + s * 0.25, -0.13, 0.2)]), 0.033, 8, 0.046)
	var root: Node3D = P.mesh(b)
	var table := KitMesh.Builder.new(7475)
	table.cyl(metal, 0.38, 0.044, KitMesh.xf(Vector3(0, -0.23, 0)))
	root.add_child(P.mesh(table))
	return root


static func shade(t: Node3D) -> Node3D:
	var shadow := MeshInstance3D.new()
	shadow.mesh = (t as MeshInstance3D).mesh
	shadow.material_override = KitMat.steel("repaired", true)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.visibility_range_end = 95.0
	return shadow


static func set_shade(n: Node3D, tier_xf: Transform3D) -> void:
	# Keep a little thickness so that the normals still have an inverse.
	var projection := Basis.from_scale(Vector3(2.47, 2.47, 0.012))
	n.transform = Transform3D(projection * tier_xf.basis, Vector3(0, 1.91 + (tier_xf.origin.y - TIER_Y[1]) * 2.47, SAIL_Z + 0.027))


## One, two or three studs identify the handles even without the enamel colours.
static func crank(k: int) -> Node3D:
	var b := KitMesh.Builder.new(7476 + k)
	b.cyl(P.OAK, 0.13, 1.1, KitMesh.xf(Vector3(0, -0.24, 0)))
	b.box_on(COLOURS[k], Vector3(0.48, 0.32, 0.47), Vector3(0, 0.63, 0))
	for i: int in k + 1:
		P.disc(b, P.CREAM, Vector3((i - k * 0.5) * 0.112, 0.79, 0.237), 0.039)
	var root: Node3D = P.mesh(b)
	var arm := KitMesh.Builder.new(7479)
	arm.rod("steel", Vector3.ZERO, Vector3(0.238, 0.055, 0), 0.045)
	arm.cyl(P.BRASS, 0.052, 0.17, KitMesh.xf(Vector3(0.238, 0.035, 0)))
	P.attach(root, P.mesh(arm), "Arm", Vector3(0, 0.99, 0))
	return root


static func card(k: int) -> Node3D:
	var b := KitMesh.Builder.new(7480 + k)
	b.box_on(P.OAK, Vector3(0.084, 1.45, 0.09), Vector3(0, -0.27, 0))
	b.box_on(P.NAVY, Vector3(1.04, 0.68, 0.062), Vector3(0, 0.76, 0.06))
	if k == 1:
		P.disc(b, P.CREAM, Vector3(0, 1.064, 0.09), 0.21)
		b.rod(P.CREAM, Vector3(-0.14, 1.02, 0.1), Vector3(-0.34, 1.22, 0.1), 0.063)
		b.rod(P.CREAM, Vector3(-0.16, 1.26, 0.1), Vector3(0.16, 1.26, 0.1), 0.042)
		P.disc(b, P.CREAM, Vector3(0.216, 1.09, 0.09), 0.127)
		P.disc(b, P.NAVY, Vector3(0.224, 1.09, 0.12), 0.068)
	elif k == 2:
		b.box_on(P.CREAM, Vector3(0.25, 0.46, 0.03), Vector3(-0.09, 0.87, 0.102))
		b.box_on(P.CREAM, Vector3(0.56, 0.17, 0.03), Vector3(0.06, 0.87, 0.105))
	var root: Node3D = P.mesh(b)
	if k == 0:
		P.attach(root, P.print_of(0, -1), "Whale", Vector3(0, 1.1, 0.095))
	return root


## The same two meshes that the parents at the roosts use. Watch poses the
## feather rig through instance data, including when there is only one bird.
static func sitting_tern() -> Node3D:
	return Outer.tern()


static func pose(bird: Node3D, phase: float, width: float) -> void:
	var fly: MultiMeshInstance3D = bird.get_node("Fly") as MultiMeshInstance3D
	var sit: MultiMeshInstance3D = bird.get_node("Sit") as MultiMeshInstance3D
	fly.visible = width > 0.0
	sit.visible = not fly.visible
	if fly.visible:
		Watch.pose(fly, 0, Outer.tern_at(false), phase, minf(1.0, 2.0 * width))


static func tern_post(k: int, named: bool) -> Node3D:
	var b := KitMesh.Builder.new(7483 + k)
	b.cyl(P.OAK, 0.136, POST_H + 0.31, KitMesh.xf(Vector3(0, -0.31, 0)), 0.015, 9)
	b.cyl(P.PINE, 0.272, 0.092, KitMesh.xf(Vector3(0, POST_H - 0.092, 0)))
	b.box_on(P.NAVY, Vector3(0.64, 0.28, 0.093), Vector3(0, 0.92, 0.14))
	for i: int in k + 1:
		P.disc(b, P.CREAM, Vector3((i - k * 0.5) * 0.152, 1.06, 0.19), 0.049)
	if named:
		b.cyl(P.ORANGE, 0.15, 0.095, KitMesh.xf(Vector3(0, 0.71, 0)))
	# Oval stones at the edge of the quiet spot, not a ground patch.
	for i: int in 19:
		var a: float = i * TAU / 19
		var stone_size := Vector3(0.248, 0.18, 0.165) * (1.0 + 0.14 * sin(i * 1.72))
		var where := Vector3(sin(a) * RING_M, 0.042, cos(a) * RING_M)
		b.add("paint:#9b9186" if i % 2 else "paint:#777476", KitMesh.pebble(i % 4), Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(stone_size), where))
	return P.mesh(b)


static func tin() -> Node3D:
	var b := KitMesh.Builder.new(7486)
	b.box_on("steel", Vector3(0.45, 0.13, 0.266), Vector3.ZERO, Vector3.ZERO, 0.046)
	b.box_on(P.SEA, Vector3(0.46, 0.076, 0.271), Vector3(0, 0.026, 0), Vector3.ZERO, 0.034)
	for k: int in 3:
		b.rod(P.CREAM, Vector3(-0.137, 0.126, (k - 1) * 0.069), Vector3(0.118, 0.145, (k - 1) * 0.069), 0.031)
	return P.mesh(b)


static func sardines() -> Node3D:
	var b := KitMesh.Builder.new(7487)
	b.box_on(P.PINE, Vector3(1.27, 0.91, 0.83), Vector3(0, -0.21, 0))
	for x: float in [-0.44, 0.44]:
		b.box_on(P.OAK, Vector3(0.093, 0.76, 0.86), Vector3(x, -0.05, 0))
	var root: Node3D = P.mesh(b)
	for j: int in 5:
		P.attach(root, tin(), "Tin%d" % j, Vector3((j % 2 - 0.5) * 0.525, 0.71 + (0.158 if j == 4 else 0.0), (0.5 - (j / 2) % 2) * 0.338))
	return root


static func locker_kind(k: int) -> int:
	return k % 3


static func locker_size(k: int) -> Vector3:
	return [Vector3(0.96, 1.86, 0.76), Vector3(1.36, 0.88, 0.85), Vector3(1.03, 1.09, 0.87)][locker_kind(k)]


static func locker_inside(k: int) -> Vector3:
	return Vector3(0, locker_size(k).y * 0.46, 0)


static func door_open(k: int) -> Vector3:
	return [Vector3(0, -1.94, 0), Vector3(-1.82, 0, 0), Vector3(1.64, 0, 0)][locker_kind(k)]


## Each lid turns about its own hinge, including on a loaded save.
static func locker(k: int) -> Node3D:
	var kind: int = locker_kind(k)
	var s: Vector3 = locker_size(k)
	var hull: String = [P.SEA, P.PINE, P.CREAM][kind]
	var b := KitMesh.Builder.new(7490 + k)
	var door := KitMesh.Builder.new(7500 + k)
	b.box_on("dark_steel", Vector3(s.x, 0.086, s.z), Vector3.ZERO)
	b.box_on(hull, Vector3(s.x, s.y, 0.055), Vector3(0, 0, -s.z * 0.5))
	for side: float in [-1.0, 1.0]:
		b.box_on(hull, Vector3(0.064, s.y, s.z), Vector3(side * (s.x - 0.064) * 0.5, 0, 0))
	var pivot := Vector3(0, 0, s.z * 0.5)
	match kind:
		0:
			pivot.x = -s.x * 0.5
			b.box_on(hull, Vector3(s.x, 0.054, s.z), Vector3(0, s.y - 0.054, 0))
			door.box_on(hull, Vector3(s.x, s.y, 0.056), Vector3(s.x * 0.5, 0, 0))
			for i: int in 4:
				door.box_on("dark_steel", Vector3(0.47, 0.019, 0.018), Vector3(s.x * 0.5, 1.51 + i * 0.061, 0.037))
			door.box_on("steel", Vector3(0.084, 0.28, 0.104), Vector3(s.x - 0.122, 0.71, 0.068))
		1:
			pivot = Vector3(0, s.y, -s.z * 0.5)
			b.box_on(hull, Vector3(s.x, s.y, 0.054), Vector3(0, 0, s.z * 0.5))
			door.box_on(hull, Vector3(s.x, 0.13, s.z), Vector3(0, 0, s.z * 0.5))
			for x: float in [-0.48, 0.48]:
				door.box_on("steel", Vector3(0.092, 0.148, s.z + 0.018), Vector3(x, -0.009, s.z * 0.5))
				b.box_on("steel", Vector3(0.092, s.y, 0.067), Vector3(x, 0, s.z * 0.5))
			door.box_on(P.BRASS, Vector3(0.16, 0.19, 0.042), Vector3(0, -0.09, s.z + 0.03))
		2:
			b.box_on(hull, Vector3(s.x, 0.22, s.z), Vector3(0, s.y - 0.22, 0))
			for x: float in [-0.32, 0.0, 0.32]:
				P.disc(b, "dark_steel", Vector3(x, s.y - 0.11, s.z * 0.5), 0.07, 0.056)
			for x: float in [-0.24, 0.24]:
				b.cyl("dark_steel", 0.198, 0.027, KitMesh.xf(Vector3(x, s.y, 0)))
			door.box_on(hull, Vector3(s.x, s.y - 0.227, 0.074), Vector3.ZERO)
			door.box_on(P.NAVY, Vector3(0.78, 0.45, 0.036), Vector3(0, 0.13, 0.053))
			door.box_on("steel", Vector3(0.78, 0.074, 0.117), Vector3(0, 0.67, 0.08))
	var root: Node3D = P.mesh(b)
	P.attach(root, P.mesh(door), "Door", pivot)
	return root


static func phone_part(k: int) -> Node3D:
	var b := KitMesh.Builder.new(7510 + k)
	match k:
		0:
			for s: float in [-1.0, 1.0]:
				P.turned(b, P.BRASS, [0.13, -0.06, 0.102, 0.039, 0.075, 0.068, 0.0, 0.081], KitMesh.xf(Vector3(s * 0.147, 0, 0), Vector3(0, 0, -s * 14)))
		1:
			b.box(P.NAVY, Vector3(0.53, 0.52, 0.28))
			P.disc(b, P.CREAM, Vector3(0, -0.031, 0.137), 0.192, 0.041)
			for j: int in 10:
				var a: float = 0.59 * j
				P.disc(b, "dark_steel", Vector3(0.139 * cos(a), -0.031 + 0.139 * sin(a), 0.182), 0.028)
		2:
			b.rod("rubber", Vector3(-0.18, 0, 0), Vector3(0.18, 0, 0), 0.046)
			for s: float in [-1.0, 1.0]:
				b.cyl("rubber", 0.088, 0.16, KitMesh.xf(Vector3(s * 0.184, -0.125, 0)))
	return P.mesh(b)


static func phone() -> Node3D:
	var b := KitMesh.Builder.new(7513)
	b.box_on(P.OAK, Vector3(0.224, 2.21, 0.191), Vector3(0, -0.28, 0))
	b.box_on(P.SEA, Vector3(0.875, 0.07, 0.746), Vector3(0, 1.92, 0.143), Vector3(7, 0, 0))
	b.tube("rubber", PackedVector3Array([Vector3(0, 0.91, 0.17), Vector3(-0.08, 0.64, 0.22), Vector3(-0.36, 0.48, 0.21),
		Vector3(-0.393, 1.33, 0.26), Vector3(-0.18, 1.47, 0.28)]), 0.019, 8, 0.102)
	var root: Node3D = P.mesh(b)
	P.attach(root, phone_part(0), "Bells", Vector3(0, 1.72, 0.214))
	P.attach(root, phone_part(1), "Dial", Vector3(0, 1.172, 0.215))
	P.attach(root, phone_part(2), "Receiver", Vector3(0, 1.517, 0.29))
	return root
