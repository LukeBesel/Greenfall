class_name DuckProps
extends RefCounted
## The duck convoy's sights (story/duck_convoy.gd, data/ducks.json): what stands around, where each
## duck sits and what it wears. Origin on the ground, front to +Z.

const MODEL := "rubber_duck_toy"
const SIZE: float = 1.5
## Ducks close up, and in the convoy (49 of them at once on an old laptop).
const NEAR_TRIS := 4000
const FAR_TRIS := 1100
## Heavier models a sight needs, thinned on a worker before it is put down.
const MODELS: Dictionary = {"foreman": ["concrete_road_barrier"], "meeting": ["wooden_crate_02", "clipboard"]}
const HAT_AT := Vector3(0, 0.262, 0.03)  # the top of the head, for a duck of size 1


static func duck_mesh(far: bool = false) -> Mesh:
	return AssetLib.model_mesh_lite(MODEL, FAR_TRIS if far else NEAR_TRIS)


## Gets a sight's models ready without stopping the game; build() is quick after it.
static func ahead(kind: String) -> void:
	await AssetLib.lite_ahead(MODEL, NEAR_TRIS)
	for id: String in MODELS.get(kind, []):
		await AssetLib.lite_ahead(id, 4000)
	if kind == "boot":  # and the convoy comes with it
		await AssetLib.lite_ahead(MODEL, FAR_TRIS)


## Builds one sight: {"node": props without ducks, "ducks": Array[Transform3D], "wears": {duck: Node3D}}.
static func build(kind: String) -> Dictionary:
	var n := Node3D.new()
	var ducks: Array[Transform3D] = []
	var wears: Dictionary = {}
	match kind:
		"queue":
			_bus_sign(n, Vector3(-1.45, 0, 0))
			for i: int in 5:
				# All look at the stop but the fourth, who has seen Lumi.
				ducks.append(at(Vector3(-0.95 + i * 0.52, 0, 0.03 * (i % 2)), 20.0 if i == 3 else -90.0 + (i % 3) * 7.0))
		"foreman":
			n.add_child(EggProps.model("concrete_road_barrier", Vector3(0, 0, -0.25), 0.0, 1.0))
			ducks.append(at(Vector3(0.0, 0.81, -0.22), 8.0))
			wears[0] = hard_hat()
			for i: int in 4:
				var p := Vector3(-0.81 + i * 0.54, 0, 0.72 + (0.1 if i in [1, 2] else 0.0))
				ducks.append(at(p, rad_to_deg(atan2(-p.x, -0.9)), SIZE * 0.85, -14.0))
		"gnomes":
			for i: int in 4:
				var g := EggProps.gnome([0, 1, 4, 3][i])
				g.position = Vector3([-1.1, -0.56, 0.56, 1.1][i], 0, 0)
				n.add_child(g)
			ducks.append(at(Vector3(0, 0, 0.02), 0.0, 1.35))
			wears[0] = gnome_hat()
		"wall":
			var s := DecorProps.stone()
			n.add_child(EggProps.mesh(ProcMesh.rounded_box(Vector3(2.7, 0.42, 0.36), 0.03, 2), s, Vector3(0, 0.21, 0)))
			n.add_child(EggProps.mesh(ProcMesh.rounded_box(Vector3(2.82, 0.08, 0.46), 0.02, 2), DecorProps.stone(Color(0.62, 0.6, 0.57)), Vector3(0, 0.45, 0)))
			var x: float = -1.02
			for k: float in [2.3, 1.85, 1.45, 1.1, 0.8]:
				ducks.append(at(Vector3(x, 0.49, 0), 0.0, k))
				x += k * 0.215 + 0.115
		"meeting":
			var b := DecorProps.bench()
			b.position = Vector3(0, 0, -0.62)
			for c: Node in b.get_children():
				if c is StaticBody3D:
					c.free()
			n.add_child(b)
			n.add_child(EggProps.model("wooden_crate_02", Vector3(0, 0, 0.12), 90.0, 0.95))
			n.add_child(EggProps.model("clipboard", Vector3(-0.2, 0.455, 0.14), 12.0, 1.0))
			for i: int in 3:
				ducks.append(at(Vector3(-0.56 + i * 0.56, 0.46, -0.56), 14.0 - i * 14.0))
			ducks.append(at(Vector3(-0.95, 0, 0.2), 90.0))
			ducks.append(at(Vector3(0.95, 0, 0.2), -90.0))
			# The chair, on the table. It does the talking.
			ducks.append(at(Vector3(0.28, 0.41, 0.14), 205.0, 1.0))
		"boot":
			var boot := EggProps.mesh(AssetLib.lite(AssetLib.model_part("rubber_boots", "rubber_boots_l"), 4000), null, Vector3.ZERO, Vector3(0, 24, 0), Vector3(3.5, 2.1, 3.1))
			n.add_child(boot)
			# Asleep: down to the wings in the shaft, tipped onto the rim.
			ducks.append(Transform3D(Basis.from_euler(Vector3(deg_to_rad(14), deg_to_rad(24), deg_to_rad(13))).scaled(Vector3.ONE * 1.0), Vector3(-0.07, 0.655, -0.165)))
		"tub":
			_tub(n)
			ducks.append_array(tub_ducks())
			wears[0] = hard_hat()
			wears[6] = gnome_hat()
	return {"node": n, "ducks": ducks, "wears": wears}


static func at(p: Vector3, yaw_deg: float, k: float = SIZE, pitch_deg: float = 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0)).scaled(Vector3.ONE * k), p)


## Eight in the water, two on the way in and the little one last.
const AFLOAT := 8
const TUB_WATER := 0.56


static func tub_ducks() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i: int in AFLOAT:
		var row: int = i % 2
		out.append(at(Vector3(-0.65 + (i / 2) * 0.41 + row * 0.09, TUB_WATER - 0.08, -0.2 + row * 0.4), 90.0 + [8.0, -25.0, 40.0, -10.0, 15.0, -50.0, 5.0, 40.0][i], 1.12))
	out.append(at(Vector3(1.47, 0.36, 0.1), -90.0, 1.12, -40.0))
	out.append(at(Vector3(2.08, 0, 0.12), -84.0, 1.12))
	out.append(at(Vector3(2.5, 0, 0.06), -96.0, 0.8))
	return out


static func hard_hat() -> Node3D:
	var n := Node3D.new()
	var parts: Array = []
	parts.append(ProcMesh.part(ProcMesh.hemisphere(0.066, 18, 6), ProcMesh.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.95, 1.12))))
	parts.append(ProcMesh.part(ProcMesh.cyl(0.075, 0.078, 0.008, 20), ProcMesh.xf(Vector3(0, 0.002, 0.012), Vector3.ZERO, Vector3(1, 1, 1.2))))
	parts.append(ProcMesh.part(ProcMesh.rounded_box(Vector3(0.018, 0.02, 0.085), 0.006, 2), ProcMesh.xf(Vector3(0, 0.057, 0))))
	n.add_child(EggProps.mesh(ProcMesh.merge(parts), DecorProps.paint(Color(0.93, 0.93, 0.9), 0.35)))
	return n


static func gnome_hat() -> Node3D:
	var n := Node3D.new()
	n.add_child(EggProps.mesh(ProcMesh.cyl(0.0, 0.072, 0.2, 16), DecorProps.paint(Color(0.78, 0.13, 0.1), 0.7), Vector3(0, 0.085, -0.012), Vector3(-9, 0, 0)))
	n.add_child(EggProps.mesh(ProcMesh.torus(0.05, 0.078, 16, 8), DecorProps.paint(Color(0.9, 0.88, 0.83), 0.9), Vector3(0, -0.006, 0)))
	return n


## A hat on a duck that stands at `t`.
static func hat_at(t: Transform3D) -> Transform3D:
	return t * Transform3D(Basis(), HAT_AT)


static func _bus_sign(n: Node3D, p: Vector3) -> void:
	var steel := DecorProps.paint(Color(0.32, 0.34, 0.35), 0.45, 0.7)
	var white := DecorProps.paint(Color(0.9, 0.9, 0.87), 0.5)
	var blue := DecorProps.paint(Color(0.1, 0.27, 0.5), 0.45)
	n.add_child(EggProps.mesh(ProcMesh.cyl(0.17, 0.2, 0.07, 16), DecorProps.stone(), p + Vector3(0, 0.035, 0)))
	n.add_child(EggProps.mesh(ProcMesh.cyl(0.026, 0.026, 1.75, 10), steel, p + Vector3(0, 0.87, 0)))
	n.add_child(EggProps.mesh(ProcMesh.rounded_box(Vector3(0.44, 0.44, 0.03), 0.014, 2), white, p + Vector3(0, 1.62, 0.04)))
	n.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.4, 0.4, 0.01)), blue, p + Vector3(0, 1.62, 0.055)))
	var bus: Array = [ProcMesh.part(ProcMesh.box(Vector3(0.27, 0.15, 0.008)), ProcMesh.xf(Vector3(0, 0.01, 0)))]
	for x: float in [-0.075, 0.075]:
		bus.append(ProcMesh.part(ProcMesh.cyl(0.032, 0.032, 0.008, 14), ProcMesh.xf(Vector3(x, -0.075, 0), Vector3(90, 0, 0))))
	n.add_child(EggProps.mesh(ProcMesh.merge(bus), white, p + Vector3(0, 1.63, 0.063)))
	for x: float in [-0.085, 0.0, 0.085]:
		n.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.065, 0.055, 0.006)), blue, p + Vector3(x, 1.655, 0.068)))
	# The timetable: ruled lines, all of them late.
	n.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.22, 0.3, 0.015)), white, p + Vector3(0, 1.1, 0.034)))
	for i: int in 6:
		n.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.16 - (i % 3) * 0.03, 0.012, 0.004)), steel, p + Vector3(-0.012 * (i % 3), 1.2 - i * 0.04, 0.043)))


## A long tin bath on feet, full of clean water, with a plank up to the rim.
static func _tub(n: Node3D) -> void:
	var zinc := DecorProps.paint(Color(0.55, 0.59, 0.6), 0.4, 0.75)
	var inside := DecorProps.paint(Color(0.83, 0.85, 0.83), 0.35)
	var long := Vector3(1.75, 1.0, 1.0)
	n.add_child(EggProps.mesh(_shell(0.62, 0.5, 0.08, 0.64), zinc, Vector3.ZERO, Vector3.ZERO, long))
	n.add_child(EggProps.mesh(_shell(0.6, 0.49, 0.1, 0.64, true), inside, Vector3.ZERO, Vector3.ZERO, long))
	n.add_child(EggProps.mesh(ProcMesh.torus(0.59, 0.65, 36, 8), zinc, Vector3(0, 0.64, 0), Vector3.ZERO, long))
	n.add_child(EggProps.mesh(ProcMesh.cyl(0.52, 0.52, 0.03, 32), zinc, Vector3(0, 0.09, 0), Vector3.ZERO, long))
	n.add_child(EggProps.mesh(ProcMesh.cyl(0.585, 0.585, 0.01, 32), DecorProps.water(), Vector3(0, TUB_WATER, 0), Vector3.ZERO, long))
	for x: float in [-0.6, 0.6]:
		n.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.1, 0.1, 0.7)), DecorProps.wood(Color(0.4, 0.29, 0.19)), Vector3(x, 0.05, 0)))
	n.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.98, 0.03, 0.26)), DecorProps.wood(), Vector3(1.46, 0.335, 0.1), Vector3(0, 0, -42)))


## The wall of the bath: an open ring from y0 to y1, `flip` for its inner side.
static func _shell(r_top: float, r_bot: float, y0: float, y1: float, flip: bool = false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 36
	for i: int in segs:
		var a := TAU * i / segs
		var b := TAU * (i + 1) / segs
		var q: Array[Vector3] = [Vector3(cos(a) * r_bot, y0, sin(a) * r_bot), Vector3(cos(b) * r_bot, y0, sin(b) * r_bot),
			Vector3(cos(b) * r_top, y1, sin(b) * r_top), Vector3(cos(a) * r_top, y1, sin(a) * r_top)]
		for k: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
			st.set_normal(Vector3(q[k].x, 0, q[k].z).normalized() * (-1.0 if flip else 1.0))
			st.set_uv(Vector2.ZERO)
			st.add_vertex(q[k])
	return st.commit()
