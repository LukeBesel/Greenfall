extends RefCounted
## Pipe Bend's own job (pulse.gd): its pipe, joints, levers and tools, built with the kit the base is
## built with, and the frost jacket the travelling warmth is drawn on (pulse_pipe.gdshader).

const FROST := preload("res://planet/planets/rime/jobs/pulse_pipe.gdshader")
const GROUND := preload("res://planet/planets/rime/jobs/pulse_ground.gdshader")
const LAG := "#b7c1c7"
const FLANGE := "#8c3b2e"
const HERO := "#c9772e"
const R: float = 0.42  # the new run's pipe
const BOLTS: int = 6
const BOLT_R: float = 0.62


static func M(k: String) -> String:
	return TideProps.m(null, k)


static func kit(seed_: int = 5) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, TideProps.PALETTES["rime"], "repaired")


static func put(b: KitMesh.Builder, into: Node3D, name_: String = "Kit") -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, "repaired")
	mi.name = name_
	into.add_child(mi)
	return mi


static func frost_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FROST
	return m


# --- The way of a pipe --------------------------------------------------------------------------------

## Corners rounded as KitMesh.sweep does it, so the frost lies on the pipe.
static func rounded(pts: Array, bend: float) -> PackedVector3Array:
	var out := PackedVector3Array([pts[0]])
	for i: int in range(1, pts.size() - 1):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var r: float = minf(bend, minf(a.distance_to(b), b.distance_to(c)) * 0.45)
		if (b - a).normalized().dot((c - b).normalized()) > 0.96:
			out.append(b)
			continue
		var p0: Vector3 = b + (a - b).normalized() * r
		var p1: Vector3 = b + (c - b).normalized() * r
		for k: int in 7:
			var t: float = k / 6.0
			out.append(p0.lerp(b, t).lerp(b.lerp(p1, t), t))
	out.append(pts[-1])
	return out


## Metres along the way at each of its points.
static func lengths(pts: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for i: int in range(1, pts.size()):
		out.append(out[i - 1] + pts[i].distance_to(pts[i - 1]))
	return out


static func point_at(pts: PackedVector3Array, lens: PackedFloat32Array, s: float) -> Vector3:
	for i: int in range(1, pts.size()):
		if s <= lens[i]:
			return pts[i - 1].lerp(pts[i], clampf((s - lens[i - 1]) / maxf(lens[i] - lens[i - 1], 0.001), 0.0, 1.0))
	return pts[-1]


## How far along the way the point nearest to p lies.
static func along(pts: PackedVector3Array, lens: PackedFloat32Array, p: Vector3) -> float:
	var best: float = INF
	var s: float = 0.0
	for i: int in range(1, pts.size()):
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(p, pts[i - 1], pts[i])
		if q.distance_to(p) < best:
			best = q.distance_to(p)
			s = lens[i - 1] + q.distance_to(pts[i - 1])
	return s


# --- Frost --------------------------------------------------------------------------------------------

## The frost jacket along pts, UV.x from s0 on. radius: how fat it is at metre s of these points.
## hug: how much of that is frost and not pipe. Lumps on top, icicles under the level parts: they go with the frost they hang from.
static func jacket(pts: PackedVector3Array, s0: float, radius: Callable, sides: int, seed_: int, icicles: float, hug: Callable) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 0.55
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var lens: PackedFloat32Array = lengths(pts)
	var nx := Vector3.ZERO
	var rows: int = 0
	for i: int in pts.size() - 1:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var ln: float = p0.distance_to(p1)
		if ln < 0.001:
			continue
		var t: Vector3 = (p1 - p0) / ln
		var before: Vector3 = (p0 - pts[i - 1]).normalized() if i > 0 else t
		var after: Vector3 = (pts[i + 2] - p1).normalized() if i + 2 < pts.size() else t
		if nx == Vector3.ZERO:
			nx = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		else:
			nx = (nx - t * nx.dot(t)).normalized() if absf(nx.dot(t)) < 0.95 else before.slide(t).normalized()
		var ny: Vector3 = t.cross(nx)
		var steps: int = maxi(1, int(ln / 0.42))
		for k: int in steps + 1:
			var f: float = float(k) / steps
			var c: Vector3 = p0.lerp(p1, f)
			var s: float = lens[i] + ln * f
			var cut := Vector3.ZERO  # the slanted plane two straight pieces meet in
			if k == 0:
				cut = (before + t).normalized()
			elif k == steps:
				cut = (t + after).normalized()
			for j: int in sides + 1:
				var a: float = TAU * (j % sides) / sides
				var d: Vector3 = nx * cos(a) + ny * sin(a)
				var rad: float = float(radius.call(s)) + 0.05 * noise.get_noise_3dv((c + d) * 3.0) + 0.07 * maxf(d.y, 0.0) * (0.6 + noise.get_noise_3dv(c))
				var p: Vector3 = c + d * rad
				if cut != Vector3.ZERO and cut.dot(t) > 0.5:
					p -= t * (d.dot(cut) * rad / t.dot(cut))
				v.append(p)
				n.append((d - cut * d.dot(cut)).normalized())  # smooth round the bends
				uv.append(Vector2(s0 + s, float(j) / sides))
				uv2.append(Vector2(rad - float(radius.call(s)) + float(hug.call(s)), 0.0))
			if k > 0:
				var r0: int = v.size() - 2 * (sides + 1)
				for j: int in sides:
					var q: int = r0 + j
					idx.append_array([q, q + sides + 1, q + 1, q + 1, q + sides + 1, q + sides + 2])
			rows += 1
		if absf(t.y) < 0.3 and icicles > 0.0:
			for k: int in int(ln * 1.7 * icicles):
				var f: float = rng.randf()
				var rad: float = float(radius.call(lens[i] + ln * f))
				_icicle(v, n, uv, idx, p0.lerp(p1, f) + Vector3(0, -rad * 0.93, 0) + t.cross(Vector3.UP) * rng.randf_range(-0.12, 0.12),
					rng.randf_range(0.05, 0.1), rng.randf_range(0.16, 0.62) * minf(1.0, rad * 1.3), s0 + lens[i] + ln * f)
				while uv2.size() < v.size():
					uv2.append(Vector2(0.0, 1.0))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	uv2.resize(v.size())
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _icicle(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, p: Vector3, r: float, ln: float, s: float) -> void:
	var o: int = v.size()
	for j: int in 6:
		var a: float = TAU * j / 5.0
		var d := Vector3(cos(a), 0, sin(a))
		v.append(p + d * r)
		n.append(d)
		uv.append(Vector2(s, 0.0))
		v.append(p + Vector3(0, -ln, 0))
		n.append(d)
		uv.append(Vector2(s, 0.0))
	for j: int in 5:
		idx.append_array([o + j * 2, o + j * 2 + 1, o + j * 2 + 2])


# --- The new run ---------------------------------------------------------------------------------------

## A lagged pipe along rounded points with a bolted flange pair at each corner's ends and steel straps.
static func pipe(b: KitMesh.Builder, pts: PackedVector3Array) -> void:
	b.tube(M(LAG), pts, R, 14)
	for i: int in pts.size() - 1:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var ln: float = p0.distance_to(p1)
		if ln < 1.2:
			continue
		var d: Vector3 = (p1 - p0) / ln
		for e: Vector3 in [p0 + d * 0.12, p1 - d * 0.12]:
			b.rod(M(FLANGE), e - d * 0.09, e + d * 0.09, R + 0.1, 16)
		for k: int in range(1, int(ln / 1.7) + 1):
			var q: Vector3 = p0.lerp(p1, float(k) / (int(ln / 1.7) + 1))
			b.rod(M("steel"), q - d * 0.035, q + d * 0.035, R + 0.025, 14)


## What carries a low pipe: two short legs, a saddle. top: the pipe's middle; ground: under it.
static func low_trestle(b: KitMesh.Builder, top: Vector3, ground_y: float, dir: Vector3) -> void:
	var side: Vector3 = dir.cross(Vector3.UP).normalized()
	var y: float = top.y - R - 0.07
	for sd: float in [-1.0, 1.0]:
		var ft := Vector3(top.x, ground_y, top.z) + side * sd * 0.62
		b.rod(M("steel"), ft - Vector3(0, 0.25, 0), Vector3(top.x, y, top.z) + side * sd * 0.34, 0.07, 6)
		TideProps.box(b, ft + Vector3(0, 0.05, 0), Basis(), Vector3.ZERO, Vector3(0.45, 0.2, 0.45), M("concrete"), Vector3.ZERO, 0.03)
	b.rod(M("steel"), Vector3(top.x, y, top.z) - side * 0.5, Vector3(top.x, y, top.z) + side * 0.5, 0.075, 6)


## A lever on a post, a small lamp on its top. The arm turns: node "Arm".
static func lever() -> Node3D:
	var n := Node3D.new()
	var b: KitMesh.Builder = kit(11)
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 0.08, 0), Vector3(0.9, 0.3, 0.7), M("concrete"), Vector3.ZERO, 0.04)
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 0.62, 0), Vector3(0.34, 0.9, 0.3), M(HERO), Vector3.ZERO, 0.04)
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 1.12, 0), Vector3(0.5, 0.2, 0.42), M("#3d5a73"), Vector3.ZERO, 0.04)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(-0.32, 0.86, 0), Vector3(0.36, 0.86, 0), 0.075, M("steel"), 10)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, 1.2, 0), Vector3(0, 1.32, 0), 0.05, M("lamp_warm"), 8)
	put(b, n)
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.position = Vector3(0.32, 0.86, 0)
	n.add_child(arm)
	var c: KitMesh.Builder = kit(12)
	TideProps.pipe(c, Vector3.ZERO, Basis(), Vector3(-0.05, 0, 0), Vector3(0.08, 0, 0), 0.12, M("dark"), 12)
	c.rod(M("steel"), Vector3(0.02, 0, 0), Vector3(0.02, 0.78, 0), 0.035, 6)
	TideProps.pipe(c, Vector3.ZERO, Basis(), Vector3(0.02, 0.7, 0), Vector3(0.02, 0.98, 0), 0.065, M("red"), 10)
	put(c, arm)
	arm.rotation.x = -0.75
	return n


static func pull(n: Node3D) -> void:
	var arm: Node3D = n.get_node("Arm")
	var t: Tween = arm.create_tween()
	t.tween_property(arm, "rotation:x", 0.75, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(arm, "rotation:x", -0.75, 1.6).set_trans(Tween.TRANS_SINE).set_delay(0.5)


# --- The five faults -------------------------------------------------------------------------------------

## The heat lamp on its pole. Its foot stands on the ground, the hood is at 2 m.
static func heat_lamp(carried: bool) -> Node3D:
	var n := Node3D.new()
	var b: KitMesh.Builder = kit(21)
	var y: float = 0.72 if carried else 2.0
	b.rod(M("timber2"), Vector3(0, 0.0 if carried else 0.1, 0), Vector3(0, y - 0.2, 0), 0.045, 6)
	b.add(M(HERO), KitMesh.lathe(PackedVector3Array([Vector3(0.1, -0.2, 0), Vector3(0.14, -0.12, 0), Vector3(0.36, 0.1, 0), Vector3(0.33, 0.1, 0), Vector3(0.1, -0.08, 0)]), 16), Transform3D(Basis(), Vector3(0, y, 0)))
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, y - 0.02, 0), Vector3(0, y + 0.04, 0), 0.25, M("lamp_warm"), 14)
	if not carried:
		TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 0.06, 0), Vector3(0.8, 0.16, 0.8), M("timber"), Vector3.ZERO, 0.03)
	put(b, n)
	if carried:
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.62, 0.3)
		glow.omni_range = 3.2
		glow.light_energy = 2.2
		glow.position.y = y + 0.35
		n.add_child(glow)
	return n


## Clear ice for the plug: light comes through it.
static func ice_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.52, 0.71, 0.86)
	m.roughness = 0.22
	m.emission_enabled = true
	m.emission = Color(0.16, 0.34, 0.5)
	m.emission_energy_multiplier = 0.45
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.3
	return m


static func leaf_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	return m


## The leaking joint: an upright pipe's two flanges with a gap. "Top" tilts on "Joint"; its bolts B0.. sink.
static func joint() -> Node3D:
	var n := Node3D.new()
	var b: KitMesh.Builder = kit(31)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, -0.2, 0), Vector3(0, -0.04, 0), 0.8, M(FLANGE), 24)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, -0.04, 0), Vector3(0, 0.02, 0), 0.6, M("dark"), 24)
	put(b, n)
	var top := Node3D.new()
	top.name = "Top"
	n.add_child(top)
	var t: KitMesh.Builder = kit(32)
	TideProps.pipe(t, Vector3.ZERO, Basis(), Vector3(0, 0.02, 0), Vector3(0, 0.17, 0), 0.8, M(FLANGE), 24)
	TideProps.pipe(t, Vector3.ZERO, Basis(), Vector3(0, 0.15, 0), Vector3(0, 0.34, 0), R + 0.07, M("steel"), 18)
	put(t, top)
	for k: int in BOLTS:
		var bolt := Node3D.new()
		bolt.name = "B%d" % k
		top.add_child(bolt)
		bolt.position = bolt_at(k) + Vector3(0, 0.17, 0)
		var c: KitMesh.Builder = kit(33)
		TideProps.pipe(c, Vector3.ZERO, Basis(), Vector3(0, -0.2, 0), Vector3(0, 0.05, 0), 0.05, M("steel"), 8)
		c.add(M("cream"), KitMesh.bevel_cylinder(0.105, 0.11, 0.015, 6), Transform3D(Basis(), Vector3(0, 0.06, 0)))
		put(c, bolt)
	return n


static func bolt_at(k: int) -> Vector3:
	var a: float = TAU * k / BOLTS
	return Vector3(cos(a), 0, sin(a)) * BOLT_R


static func wrench() -> Node3D:
	var n := Node3D.new()
	var b: KitMesh.Builder = kit(34)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, -0.04, 0), Vector3(0, 0.08, 0), 0.16, M("#3d5a73"), 6)
	b.rod(M("#3d5a73"), Vector3(0.1, 0.04, 0), Vector3(0.95, 0.12, 0), 0.045, 6)
	b.rod(M("orange"), Vector3(0.72, 0.1, 0), Vector3(1.0, 0.125, 0), 0.06, 8)
	put(b, n)
	return n


## One half of the collar round a pipe that runs along z; it covers the side of +x.
static func half_collar() -> Node3D:
	var n := Node3D.new()
	var b: KitMesh.Builder = kit(41)
	const N := 7
	for k: int in N:
		var a: float = -PI * 0.5 + PI * (k + 0.5) / N
		var turn := Basis(Vector3.BACK, a)
		TideProps.box(b, Vector3.ZERO, turn, Vector3(R + 0.1, 0, 0), Vector3(0.14, 0.27, 0.95), M(HERO), Vector3.ZERO, 0.02)
		for z: float in [-0.36, 0.36]:
			TideProps.box(b, Vector3.ZERO, turn, Vector3(R + 0.16, 0, z), Vector3(0.1, 0.285, 0.13), M("steel"), Vector3.ZERO, 0.01)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0.09, sd * (R + 0.2), 0), Vector3(0.12, 0.26, 0.85), M(HERO), Vector3.ZERO, 0.02)
		for z: float in [-0.26, 0.26]:
			TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(-0.02, sd * (R + 0.23), z), Vector3(0.24, sd * (R + 0.23), z), 0.045, M("cream"), 6)
	put(b, n)
	return n


## A gate valve as big as a door, over a pipe along x at height y. "Plate" slides, "Wheel" turns about z.
static func gate(y: float) -> Node3D:
	var n := Node3D.new()
	var b: KitMesh.Builder = kit(51)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, y + 0.55, sd * 1.0), Vector3(0.5, 3.4, 0.3), M(FLANGE), Vector3.ZERO, 0.05)
		TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 0.05, sd * 1.0), Vector3(1.0, 0.4, 0.7), M("concrete"), Vector3.ZERO, 0.05)
		TideProps.box(b, Vector3.ZERO, Basis(), Vector3(sd * 0.27, y - 0.95, 0), Vector3(0.1, 0.35, 2.0), M(FLANGE), Vector3.ZERO, 0.03)
		b.rod(M("dark"), Vector3(sd * 0.25, y, 0), Vector3(sd * 0.36, y, 0), R + 0.16, 18)
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, y + 2.32, 0), Vector3(0.7, 0.34, 2.5), M(FLANGE), Vector3.ZERO, 0.06)
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, y + 2.52, 0), Vector3(0.74, 0.07, 2.54), "hazard", Vector3.ZERO, 0.02)
	b.rod(M("steel"), Vector3(0, y + 2.4, 0), Vector3(0, y + 3.0, 0), 0.07, 8)
	# The wheel's shaft and gear box on the side where Lumi stands.
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 1.25, 1.27), Vector3(0.62, 0.62, 0.3), M("#3d5a73"), Vector3.ZERO, 0.05)
	b.rod(M("steel"), Vector3(0, 1.25, 1.3), Vector3(0, 1.25, 1.72), 0.07, 8)
	put(b, n)
	var plate := Node3D.new()
	plate.name = "Plate"
	n.add_child(plate)
	var c: KitMesh.Builder = kit(52)
	TideProps.box(c, Vector3.ZERO, Basis(), Vector3(0, 0, 0), Vector3(0.2, 1.75, 1.72), M(HERO), Vector3.ZERO, 0.04)
	for k: int in 3:
		TideProps.box(c, Vector3.ZERO, Basis(), Vector3(0, -0.55 + k * 0.55, 0), Vector3(0.3, 0.12, 1.66), M("steel"), Vector3.ZERO, 0.02)
	put(c, plate)
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	n.add_child(wheel)
	wheel.position = Vector3(0, 1.25, 1.7)
	var w: KitMesh.Builder = kit(53)
	const N := 18
	for k: int in N:
		var a0: float = TAU * k / N
		var a1: float = TAU * (k + 1) / N
		w.rod(M("red"), Vector3(cos(a0), sin(a0), 0) * 0.78, Vector3(cos(a1), sin(a1), 0) * 0.78, 0.065, 8)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + 0.5
		w.rod(M("red"), Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.76, 0.045, 6)
	w.rod(M("steel"), Vector3(0, 0, -0.08), Vector3(0, 0, 0.1), 0.13, 12)
	w.rod(M("cream"), Vector3(0, 0.78, 0.0), Vector3(0, 0.78, 0.2), 0.06, 8)
	put(w, wheel)
	return n


## A screw jack beside a pipe along z: base plate, frame, "Screw" with the crank. x > 0 is away from the pipe.
static func jack() -> Node3D:
	var n := Node3D.new()
	var b: KitMesh.Builder = kit(61)
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 0.04, 0), Vector3(1.0, 0.2, 1.1), M("timber"), Vector3.ZERO, 0.03)
	for sd: float in [-1.0, 1.0]:
		b.rod(M("#f5b324"), Vector3(0, 0.1, sd * 0.42), Vector3(0, 1.5, sd * 0.13), 0.065, 6)
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 1.5, 0), Vector3(0.34, 0.24, 0.44), M("#f5b324"), Vector3.ZERO, 0.04)
	b.rod(M("steel"), Vector3(0, 0.12, 0), Vector3(0, 1.75, 0), 0.07, 8)
	put(b, n)
	var crank := Node3D.new()
	crank.name = "Crank"
	n.add_child(crank)
	crank.position = Vector3(0, 1.72, 0)
	var c: KitMesh.Builder = kit(62)
	c.rod(M("steel"), Vector3(0, 0.05, 0), Vector3(0.55, 0.05, 0), 0.04, 6)
	c.rod(M("red"), Vector3(0.55, 0.0, 0), Vector3(0.55, 0.32, 0), 0.06, 8)
	put(c, crank)
	return n


# --- On the snow ------------------------------------------------------------------------------------------

static func ground_mat(track: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GROUND
	m.set_shader_parameter("track", track)
	if not track:
		m.set_shader_parameter("moss_tex", AssetLib.tex("leafy_grass", "diff"))
	return m


static func _sheet(v: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, up: Vector3) -> ArrayMesh:
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(up)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## A round piece of ground. on(p) lays a point of the frame on the snow.
static func disc(c: Vector3, radius: float, on: Callable) -> ArrayMesh:
	const RINGS := 7
	const N := 22
	var v := PackedVector3Array([on.call(c)])
	var uv := PackedVector2Array([Vector2.ZERO])
	var idx := PackedInt32Array()
	for r: int in range(1, RINGS + 1):
		for k: int in N + 1:
			var a: float = TAU * (k % N) / N
			v.append(on.call(c + Vector3(cos(a), 0, sin(a)) * radius * r / RINGS))
			uv.append(Vector2(float(r) / RINGS, float(k) / N))
	for k: int in N:
		idx.append_array([0, 1 + k, 2 + k])
		for r: int in RINGS - 1:
			var q: int = 1 + r * (N + 1) + k
			idx.append_array([q, q + N + 1, q + 1, q + 1, q + N + 1, q + N + 2])
	return _sheet(v, uv, idx, Vector3.UP)


## A furrow through the snow along pts.
static func furrow(pts: PackedVector3Array, half: float, on: Callable) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var s: float = 0.0
	for i: int in pts.size():
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side: Vector3 = Vector3.UP.cross(d).normalized()
		s += pts[i].distance_to(pts[maxi(i - 1, 0)])
		for k: int in 3:
			v.append(on.call(pts[i] + side * half * (k - 1)))
			uv.append(Vector2(absf(k - 1.0), s))
		if i > 0:
			for k: int in 2:
				var q: int = (i - 1) * 3 + k
				idx.append_array([q, q + 1, q + 3, q + 1, q + 4, q + 3])
	return _sheet(v, uv, idx, Vector3.UP)
