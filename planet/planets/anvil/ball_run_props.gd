extends RefCounted
## What the ball run at Furnace Row (ball_run.gd) is made of: bent sheet, pipe and old lamps, built with
## the art kit. Heights and lengths come from ball_run_track.gd. y = 0 is the run's ground.
## `fresh`: painted and clean, as it stays once all eight plates have rung. Before that it is rusty.

const Track := preload("res://planet/planets/anvil/ball_run_track.gd")
const Ride := preload("res://planet/planets/anvil/ball_run_ride.gd")
const GLOW: Shader = preload("res://planet/planets/anvil/job_glow.gdshader")

const IRON := "paint:#4a4744"
const IRON_DARK := "paint:#33312f"
const RED := "paint:#c8402c"
const YELLOW := "paint:#e0a52e"
const CREAM := "paint:#efe6cf"
const LAMP := "trim:#ffbe72"
const LAMP_GLOW := Color(1.0, 0.76, 0.42)
## One for each chute, from the top down.
const COLOURS: Array[String] = [
	"paint:#d9483b", "paint:#e8873a", "paint:#eec04a", "paint:#7fb04e",
	"paint:#3fa08a", "paint:#4a86c5", "paint:#7d64b0", "paint:#d0698f",
]
const DEEP_M: float = 1.0                        # everything that stands goes this far into the ground
const BEAM_M: float = 9.9                        # the magnet's beam over the ground
const SEE_M: float = 330.0
static var _glow_mat: ShaderMaterial


static func _builder(n: int, fresh: bool) -> KitMesh.Builder:
	return KitMesh.Builder.new(8300 + n * 13, {}, "restored" if fresh else "broken")


static func _node(b: KitMesh.Builder, root := Node3D.new()) -> Node3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = SEE_M
	for i: int in mesh.mesh.get_surface_count():
		var m: ShaderMaterial = mesh.get_active_material(i) as ShaderMaterial
		if m and m.shader == KitMat.TRIM_SHADER:
			mesh.set_surface_override_material(i, _glow())
	root.add_child(mesh)
	return root


static func _glow() -> ShaderMaterial:
	if _glow_mat == null:
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = GLOW
	return _glow_mat


# --- A post ------------------------------------------------------------------------------------------

## What turns: the pole, the plate on it and the chute, which points to +X.
static func post(n: int, fresh: bool) -> Node3D:
	var b: KitMesh.Builder = _builder(n, fresh)
	var h: float = Track.height(n)
	var paint: String = COLOURS[n]
	b.cyl(IRON, 0.11, h - 0.1 + DEEP_M, KitMesh.xf(Vector3(0, -DEEP_M, 0)), -1.0, 10)
	b.cyl(IRON_DARK, 0.2, 0.34, KitMesh.xf(Vector3(0, h - 0.41, 0)), -1.0, 12)
	b.cyl("steel", 0.44 + 0.012 * n, 0.06, KitMesh.xf(Vector3(0, h - 0.07, 0)), 0.02, 24)  # the lower the note, the wider the plate
	var bits: int = 8
	var rail: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for i: int in bits + 1:
		var x: float = lerpf(0.46, Track.ARM_M, float(i) / bits)
		var at := Vector3(x, h + Track.arm_y(x), 0.0)
		rail[0].append(at + Vector3(0, 0.13, -0.29))
		rail[1].append(at + Vector3(0, 0.13, 0.29))
		if i == bits:
			continue
		var x2: float = lerpf(0.46, Track.ARM_M, float(i + 1) / bits)
		var to := Vector3(x2, h + Track.arm_y(x2), 0.0)
		var tilt := Basis(Vector3.BACK, atan2(to.y - at.y, to.x - at.x))
		b.box(paint, Vector3(at.distance_to(to) + 0.03, 0.04, 0.52), Transform3D(tilt, (at + to) * 0.5 + Vector3.DOWN * 0.03), 0.01)
		if i % 2 == 1:  # the ribs that hold the rails
			for z: float in [-0.28, 0.28]:
				b.rod(IRON, at + Vector3(0, -0.04, z), at + Vector3(0, 0.13, z), 0.02)
	for line: PackedVector3Array in rail:
		b.tube(paint, line, 0.04, 6)
	b.rod(IRON, Vector3(0.05, h - 1.15, 0), Vector3(1.55, h + Track.arm_y(1.55) - 0.06, 0), 0.045)
	return _node(b)


## The lamp round the pole, right under the plate. It burns when the plate has rung.
static func lamp(n: int) -> Node3D:
	var b: KitMesh.Builder = _builder(20 + n, true)
	b.cyl(LAMP, 0.25, 0.13, KitMesh.xf(Vector3(0, Track.height(n) - 0.24, 0)), 0.04, 14)
	return _node(b)


## What stays put at a post's foot: a gear box with the hand wheel. y = 0 is the ground right here.
static func foot(n: int, fresh: bool) -> Node3D:
	var b: KitMesh.Builder = _builder(40 + n, fresh)
	b.cyl(IRON_DARK, 0.4, 0.1 + DEEP_M, KitMesh.xf(Vector3(0, -DEEP_M, 0)), 0.03, 14)
	b.box_on(COLOURS[n], Vector3(0.44, 0.78, 0.4), Vector3(0, 0.08, 0))
	b.box_on(IRON_DARK, Vector3(0.5, 0.06, 0.46), Vector3(0, 0.86, 0))
	b.rod(IRON, Vector3(0, 0.62, 0.18), Vector3(0, 0.62, 0.36), 0.04)
	var rim := PackedVector3Array()
	for i: int in 13:
		rim.append(Vector3(sin(TAU * i / 12.0) * 0.24, 0.62 + cos(TAU * i / 12.0) * 0.24, 0.34))
	b.tube(CREAM, rim, 0.028, 6)
	for i: int in 3:
		var a: float = TAU * i / 3.0
		b.rod(CREAM, Vector3(0, 0.62, 0.34), Vector3(sin(a) * 0.24, 0.62 + cos(a) * 0.24, 0.34), 0.018)
	b.rod(RED, Vector3(0, 0.86, 0.34), Vector3(0, 0.86, 0.48), 0.03)
	return _node(b)


# --- The bowl ------------------------------------------------------------------------------------------

## A wide dish on three legs with a spout to the front.
static func bowl(fresh: bool) -> Node3D:
	var b: KitMesh.Builder = _builder(60, fresh)
	var h: float = Track.height(Track.BOWL)
	b.add(CREAM, KitMesh.lathe(PackedVector3Array([
		Vector3(0.36, -0.1, 1), Vector3(0.7, 0.08, 0), Vector3(1.0, 0.33, 0), Vector3(1.09, 0.46, 1),
		Vector3(1.03, 0.48, 1), Vector3(0.94, 0.355, 0), Vector3(0.7, 0.196, 0), Vector3(0.36, 0.05, 1),
	]), 28), KitMesh.xf(Vector3(0, h, 0)))
	b.cyl("dark_steel", 0.37, 0.02, KitMesh.xf(Vector3(0, h - 0.06, 0)), 0.0, 16)
	for i: int in 3:
		var a: float = TAU * (i + 0.5) / 3.0
		b.rod(IRON, Vector3(sin(a) * 0.8, h + 0.14, cos(a) * 0.8), Vector3(sin(a) * 0.95, -DEEP_M, cos(a) * 0.95), 0.06)
	var from := Vector3(0, h - 0.8, 0.0)
	var to := Vector3(0, 0.03, 1.8)
	var tilt := Basis(Vector3.RIGHT, atan2(from.y - to.y, to.z - from.z))
	b.box(RED, Vector3(0.62, 0.05, from.distance_to(to)), Transform3D(tilt, (from + to) * 0.5), 0.01)
	for x: float in [-0.33, 0.33]:
		b.rod(RED, from + Vector3(x, 0.14, 0), to + Vector3(x, 0.14, 0), 0.04)
	return _node(b)


# --- The lift ------------------------------------------------------------------------------------------

## The mast with its beam, which reaches to +X, over the first plate.
static func mast(fresh: bool) -> Node3D:
	var b: KitMesh.Builder = _builder(61, fresh)
	b.box_on("concrete", Vector3(1.1, 0.35 + DEEP_M, 1.1), Vector3(0, -DEEP_M, 0))
	var w: float = 0.3
	for x: float in [-w, w]:
		for z: float in [-w, w]:
			b.rod(YELLOW, Vector3(x, 0.3, z), Vector3(x, BEAM_M, z), 0.05, 6)
	var y: float = 0.4
	var side: float = 1.0
	while y < BEAM_M - 1.0:
		for z: float in [-w, w]:
			b.rod(YELLOW, Vector3(-w * side, y, z), Vector3(w * side, y + 1.0, z), 0.025)
		for x: float in [-w, w]:
			b.rod(YELLOW, Vector3(x, y, -w * side), Vector3(x, y + 1.0, w * side), 0.025)
		side = -side
		y += 1.0
	b.box("hazard", Vector3(6.0, 0.24, 0.3), KitMesh.xf(Vector3(2.4, BEAM_M + 0.12, 0)))
	b.rod(IRON, Vector3(0, BEAM_M + 1.3, 0), Vector3(4.6, BEAM_M + 0.22, 0), 0.035)
	b.rod(IRON, Vector3(0, BEAM_M, 0), Vector3(0, BEAM_M + 1.4, 0), 0.07)
	return _node(b)


## The dish on the ground the ball rests in, y = 0 is the ground.
static func pad(fresh: bool) -> Node3D:
	var b: KitMesh.Builder = _builder(62, fresh)
	var ring := PackedVector3Array()
	for i: int in 19:
		ring.append(Vector3(sin(TAU * i / 18.0) * 0.5, 0.03, cos(TAU * i / 18.0) * 0.5))
	b.cyl(IRON_DARK, 0.5, 0.03 + DEEP_M, KitMesh.xf(Vector3(0, -DEEP_M - 0.01, 0)), 0.0, 18)
	b.tube(YELLOW, ring, 0.05, 6)
	return _node(b)


## The big red horseshoe. y = 0 is its two tips.
static func magnet() -> Node3D:
	var b: KitMesh.Builder = _builder(63, true)
	var bow := PackedVector3Array([Vector3(-0.27, 0.12, 0)])
	for i: int in 9:
		var a: float = PI * i / 8.0
		bow.append(Vector3(-cos(a) * 0.27, 0.42 + sin(a) * 0.27, 0))
	bow.append(Vector3(0.27, 0.12, 0))
	b.tube(RED, bow, 0.11, 10)
	for x: float in [-0.27, 0.27]:
		b.cyl("steel", 0.115, 0.14, KitMesh.xf(Vector3(x, 0.0, 0)), 0.015, 12)
	b.cyl(IRON, 0.07, 0.16, KitMesh.xf(Vector3(0, 0.76, 0)), 0.02, 10)
	return _node(b)


## One metre of the magnet's rope, hanging down from y = 0. Stretched as long as it has to be.
static func rope() -> Node3D:
	var b: KitMesh.Builder = _builder(64, true)
	b.rod("dark_steel", Vector3(0, -1, 0), Vector3.ZERO, 0.022)
	return _node(b)


## A whirligig of coloured sheet at the end of the beam. It turns round Z.
static func whirl(fresh: bool) -> Node3D:
	var b: KitMesh.Builder = _builder(65, fresh)
	for i: int in 6:
		var spoke := Basis(Vector3.BACK, TAU * i / 6.0)
		b.rod(IRON, Vector3.ZERO, spoke * Vector3(0, 0.95, 0), 0.025)
		b.box(COLOURS[i], Vector3(0.36, 0.55, 0.03), Transform3D(spoke * Basis(Vector3.UP, 0.5), spoke * Vector3(0.06, 0.66, 0)), 0.01)
	b.cyl(CREAM, 0.12, 0.12, KitMesh.xf(Vector3(0, 0, -0.06), Vector3(90, 0, 0)), 0.03, 12)
	return _node(b)


# --- The lost ball ----------------------------------------------------------------------------------------

## The steel ball with its red belt, so that it is seen to roll. Its middle is the origin.
static func ball() -> Node3D:
	var root := Node3D.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.74, 0.76, 0.79)
	steel.metallic = 0.75
	steel.roughness = 0.28
	var round_mesh := SphereMesh.new()
	round_mesh.radius = Ride.R
	round_mesh.height = Ride.R * 2.0
	round_mesh.radial_segments = 32
	round_mesh.rings = 16
	round_mesh.material = steel
	var skin := MeshInstance3D.new()
	skin.mesh = round_mesh
	skin.visibility_range_end = SEE_M
	root.add_child(skin)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color.html("#c8402c")
	red.roughness = 0.5
	var band := CylinderMesh.new()
	band.top_radius = Ride.R + 0.004
	band.bottom_radius = Ride.R + 0.004
	band.height = 0.09
	band.cap_top = false
	band.cap_bottom = false
	band.radial_segments = 32
	band.rings = 1
	band.material = red
	var belt := MeshInstance3D.new()
	belt.mesh = band
	belt.visibility_range_end = SEE_M
	root.add_child(belt)
	return root


## The arrow cut from sheet metal on the mast. It points to +X, to where the ball lies.
static func arrow() -> Node3D:
	var b: KitMesh.Builder = _builder(66, true)
	b.box(YELLOW, Vector3(1.1, 0.2, 0.04), KitMesh.xf(Vector3(0.75, 0, 0)), 0.01)
	for s: float in [-1.0, 1.0]:
		b.box(YELLOW, Vector3(0.62, 0.17, 0.04), Transform3D(Basis(Vector3.BACK, -s * 0.72), Vector3(1.3, 0.17 * s, 0)), 0.01)
		b.cyl(RED, 0.17, 0.03, KitMesh.xf(Vector3(0.62, 0, 0.0), Vector3(90.0 * s, 0, 0)), 0.005, 16)
	return _node(b)


## The children's flag beside the ball: high enough to be seen over the trash.
static func flag() -> Node3D:
	var b: KitMesh.Builder = _builder(67, true)
	b.rod(CREAM, Vector3(0, -DEEP_M, 0), Vector3(0, 3.3, 0), 0.035)
	b.box(RED, Vector3(0.8, 0.5, 0.025), KitMesh.xf(Vector3(0.42, 3.0, 0)), 0.005)
	for s: float in [-1.0, 1.0]:
		b.cyl("steel", 0.16, 0.02, KitMesh.xf(Vector3(0.42, 3.0, 0.0), Vector3(90.0 * s, 0, 0)), 0.004, 16)
	b.cyl(YELLOW, 0.06, 0.1, KitMesh.xf(Vector3(0, 3.28, 0)), 0.02, 8)
	return _node(b)


static func light() -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = LAMP_GLOW
	l.light_energy = 1.4
	l.omni_range = 11.0
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 80.0
	l.distance_fade_length = 25.0
	return l
