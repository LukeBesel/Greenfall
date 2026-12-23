class_name OchreExcavator
extends RefCounted
## [planet-ochre] A towering bucket-wheel excavator (~48 m tall, ~90 m long), built from boxes and
## merged per material. Local frame: origin on the ground under the turntable, +X along the boom,
## crawlers along Z.
##   "working": crawlers, house, mast and counterweight always; the boom slumps with its wheel
##               dug into the ground while ruined, and is raised once the base is fixed up.
##   "fallen":  the boom snapped and lies down the slope, the mast collapsed beside it.
## Futuristic: the buckets become planters, sail vanes turn the wheel into a slow wind wheel, a
## terracotta wind-catcher tower rises from the house roof, vines hang from the boom.

const WHEEL_R: float = 9.0
const BOOM_L: float = 42.0
const PIVOT := Vector3(5.0, 11.5, 0.0)


static func _truss(b: OchreProps.Batch, a: Vector3, c: Vector3, half: float, chord: Material, brace: Material, half_end: float = -1.0) -> void:
	if half_end < 0.0:
		half_end = half
	var d: Vector3 = (c - a).normalized()
	var s: Vector3 = d.cross(Vector3.UP).normalized() if absf(d.y) < 0.95 else Vector3.FORWARD
	var u: Vector3 = s.cross(d).normalized()
	var cs: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	var l: float = a.distance_to(c)
	var n: int = maxi(2, int(l / 3.6))
	for k: int in 4:
		var o0: Vector3 = (s * cs[k].x + u * cs[k].y) * half
		var o1: Vector3 = (s * cs[k].x + u * cs[k].y) * half_end
		b.beam(a + o0, c + o1, 0.42, chord)
	for i: int in n:
		var t0: float = float(i) / n
		var t1: float = float(i + 1) / n
		var p0: Vector3 = a.lerp(c, t0)
		var p1: Vector3 = a.lerp(c, t1)
		var h0: float = lerpf(half, half_end, t0)
		var h1: float = lerpf(half, half_end, t1)
		for k: int in 4:
			var ka: Vector2 = cs[k]
			var kb: Vector2 = cs[(k + 1) % 4]
			var q0: Vector3 = p0 + (s * ka.x + u * ka.y) * h0
			var q1: Vector3 = p1 + (s * kb.x + u * kb.y) * h1
			if i % 2 == 1:
				q0 = p0 + (s * kb.x + u * kb.y) * h0
				q1 = p1 + (s * ka.x + u * ka.y) * h1
			b.beam(q0, q1, 0.2, brace)


static func boom_tip(tilt_deg: float) -> Vector3:
	var a: float = deg_to_rad(tilt_deg)
	return PIVOT + Vector3(cos(a), sin(a), 0.0) * BOOM_L


## Builds into the groups ("always", "ruin", "up", "future": Node3D); returns
## {"paint": [MeshInstance3D], "wheels": [Node3D] (spin at the futuristic stage)}.
static func build(groups: Dictionary, xf: Transform3D, mats: Dictionary, kind: String, seed_v: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var out: Dictionary = {"paint": [], "wheels": []}
	var nodes: Dictionary = {}
	for g: String in groups:
		var n := Node3D.new()
		n.name = "Excavator%d" % seed_v
		n.transform = xf
		(groups[g] as Node3D).add_child(n)
		nodes[g] = n
	var paint: Material = mats["paint"]
	var steel: Material = mats["steel"]
	var dark: Material = mats["dark"]
	var base := OchreProps.Batch.new()
	# Crawlers, frame and turntable.
	for x: float in [-4.6, 4.6]:
		# Track frame, idlers, rollers and a belt of grousered pads.
		base.box(Vector3(x, 1.7, 0), Vector3(2.4, 2.2, 18.0), steel)
		for z: float in [-9.0, 9.0]:
			base.add(OchreProps.kcyl(1.7, 1.7, 3.7, 14), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x, 1.7, z)), dark)
		for z: int in 6:
			base.add(OchreProps.kcyl(0.55, 0.55, 3.0, 10), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x, 0.75, -6.5 + z * 2.6)), steel)
		for i: int in 26:
			var zz: float = -8.4 + i * 0.68
			base.box(Vector3(x, 0.18, zz), Vector3(3.8, 0.36, 0.6), dark)
			base.box(Vector3(x, 3.22, zz), Vector3(3.8, 0.36, 0.6), dark)
		for i: int in 8:
			var a: float = PI * 0.5 + PI * i / 7.0
			for zs: float in [-9.0, 9.0]:
				var o := Vector3(0, sin(a), cos(a) * signf(zs)) * 1.75
				base.box(Vector3(x, 1.7, zs) + o, Vector3(3.8, 0.5, 0.5), dark, Basis(Vector3.RIGHT, -a * signf(zs)))
	base.box(Vector3(0, 3.9, 0), Vector3(12.0, 1.4, 12.0), steel)
	base.add(OchreProps.kcyl(6.4, 6.8, 1.6, 20), ProcMesh.xf(Vector3(0, 5.4, 0)), steel)
	# House, roof machinery, cab, walkways.
	base.box(Vector3(-1.5, 10.6, 0), Vector3(15.0, 9.0, 10.5), paint)
	base.box(Vector3(-3.0, 16.6, 0), Vector3(8.5, 3.0, 7.5), paint)
	base.box(Vector3(6.6, 12.2, 5.8), Vector3(3.4, 3.2, 3.2), paint)
	base.box(Vector3(8.35, 12.6, 5.8), Vector3(0.1, 1.6, 2.6), mats["glass"])
	base.box(Vector3(6.6, 12.6, 7.42), Vector3(2.8, 1.5, 0.08), mats["glass"])
	base.box(Vector3(7.0, 13.95, 5.8), Vector3(4.2, 0.18, 3.8), dark)
	base.box(Vector3(-1.5, 6.3, 5.6), Vector3(16.0, 0.25, 1.4), steel)
	# Walkways with handrails round the house, a stair down to the crawlers, ducts, stacks, vents.
	for side: float in [-1.0, 1.0]:
		base.box(Vector3(-1.5, 15.2, side * 5.95), Vector3(15.6, 0.2, 1.2), steel)
		for i: int in 9:
			base.box(Vector3(-9.0 + i * 1.9, 15.8, side * 6.5), Vector3(0.08, 1.1, 0.08), steel)
		base.box(Vector3(-1.5, 16.35, side * 6.5), Vector3(15.6, 0.08, 0.08), steel)
		base.box(Vector3(-1.5, 15.85, side * 6.5), Vector3(15.6, 0.06, 0.06), steel)
	for i: int in 14:
		base.box(Vector3(-8.5 + i * 0.55, 6.1 - i * 0.42, 6.9), Vector3(0.5, 0.08, 1.0), steel)
	base.beam(Vector3(-8.7, 6.3, 7.45), Vector3(-1.2, 0.4, 7.45), 0.12, steel)
	base.beam(Vector3(-8.7, 7.3, 7.45), Vector3(-1.2, 1.4, 7.45), 0.06, steel)
	for i: int in 3:
		base.add(OchreProps.kcyl(0.45, 0.5, 4.5, 10), ProcMesh.xf(Vector3(-6.5 + i * 1.5, 20.2, -2.5)), dark)
	base.add(OchreProps.kcyl(0.4, 0.4, 13.0, 10), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-1.5, 9.0, -5.55)), steel)
	base.add(OchreProps.kcyl(0.4, 0.4, 13.0, 10), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-1.5, 11.0, -5.55)), steel)
	for i: int in 5:
		base.box(Vector3(-7.5 + i * 3.0, 12.5, 5.3), Vector3(1.6, 2.4, 0.1), dark)
		for k: int in 5:
			base.box(Vector3(-7.5 + i * 3.0, 11.6 + k * 0.45, 5.37), Vector3(1.4, 0.06, 0.06), steel)
	# Hazard chevrons on the counterweight and the crawler ends.
	for i: int in 9:
		base.box(Vector3(-35.56, 14.0, -2.8 + i * 0.7), Vector3(0.06, 2.4, 0.32), dark if i % 2 == 0 else paint, Basis(Vector3.RIGHT, 0.55))
		base.box(Vector3(-35.56, 17.6, -2.8 + i * 0.7), Vector3(0.06, 2.4, 0.32), paint if i % 2 == 0 else dark, Basis(Vector3.RIGHT, -0.55))
	for i: int in 9:
		base.box(Vector3(-9.0 + i * 1.9, 13.7, -5.3), Vector3(0.12, 4.0, 0.12) if i % 2 == 0 else Vector3(1.0, 0.5, 0.06), dark)
	# Counterweight boom and its block (behind the house).
	var cw0 := Vector3(-8.0, 12.5, 0)
	var cw1 := Vector3(-30.0, 17.0, 0)
	_truss(base, cw0, cw1, 1.4, paint, steel, 1.0)
	base.box(cw1 + Vector3(-2.0, -1.5, 0), Vector3(7.0, 6.0, 6.5), mats["concrete"])
	# Discharge conveyor boom, slung off the back to one side.
	var dc0 := Vector3(-6.0, 7.5, 5.5)
	var dc1 := Vector3(-34.0, 4.0, 19.0)
	if kind == "fallen":
		dc1 = Vector3(-30.0, 0.8, 20.0)
	_truss(base, dc0, dc1, 0.9, paint, steel)
	base.beam(dc0 + Vector3(0, 1.0, 0), dc1 + Vector3(0, 1.0, 0), 0.08, dark)
	base.box(dc1 + Vector3(0, -1.5, 0), Vector3(2.0, 3.0, 2.0), steel)
	# Mast (A-frame) over the house.
	var apex := Vector3(-4.0, 47.0, 0)
	if kind == "fallen":
		apex = Vector3(-26.0, 4.0, -16.0)
	for z: float in [-3.4, 3.4]:
		base.beam(Vector3(-1.0, 18.0, z), apex + Vector3(0, 0, z * 0.15), 1.0, paint)
		base.beam(Vector3(-6.5, 18.0, z), apex + Vector3(0, 0, z * 0.15), 0.7, paint)
	base.box(apex, Vector3(2.4, 2.4, 2.4), steel)
	if kind != "fallen":
		for z: float in [-0.6, 0.6]:
			base.beam(apex + Vector3(0, 0, z), cw1 + Vector3(0, 2.5, z), 0.16, dark)
	var lists: Array[MeshInstance3D] = base.flush(nodes["always"], true, 1600.0)
	_kit_detail(nodes["always"], kind, str(mats.get("kit_state", "repaired")), seed_v)
	for mi: MeshInstance3D in lists:
		if mi.material_override == paint:
			(out["paint"] as Array).append(mi)
	# Booms: slumped (ruined), raised (fixed up) or snapped (fallen).
	var poses: Array = [["ruin", -8.5], ["up", 9.0]] if kind != "fallen" else [["always", -33.0]]
	for pz: Array in poses:
		var g: String = pz[0]
		var tilt: float = pz[1]
		var bb := OchreProps.Batch.new()
		var tip: Vector3 = boom_tip(tilt)
		var root: Vector3 = PIVOT
		if kind == "fallen":
			# Snapped at a third of its length: the stub droops, the rest lies on the ground.
			var brk: Vector3 = PIVOT + Vector3(cos(deg_to_rad(-12.0)), sin(deg_to_rad(-12.0)), 0) * 14.0
			_truss(bb, PIVOT, brk, 1.7, paint, steel, 1.55)
			root = brk + Vector3(1.0, -1.5, 1.5)
			tip = Vector3(root.x + 16.0, 1.6, root.z + 5.0)
		_truss(bb, root, tip, 1.7, paint, steel, 1.2)
		bb.box(tip + Vector3(-1.0, 0, 1.4), Vector3(4.0, 3.0, 1.2), steel)
		if kind != "fallen":
			for z: float in [-0.6, 0.6]:
				bb.beam(apex + Vector3(0, 0, z), PIVOT.lerp(tip, 0.82) + Vector3(0, 1.6, z), 0.16, dark)
			# Conveyor belt along the boom.
			bb.beam(root + Vector3(0, -0.6, 0), tip + Vector3(-3.0, -0.6, 0), 0.06, dark)
		for mi: MeshInstance3D in bb.flush(nodes[g], true, 1600.0):
			if mi.material_override == paint:
				(out["paint"] as Array).append(mi)
		var woken: bool = str(mats.get("kit_state", "repaired")) != "broken"
		var wheel: Node3D = OchreMotion.spinner(Vector3.BACK, -0.1) if kind == "fallen" and woken else Node3D.new()
		wheel.name = "Wheel"
		wheel.position = tip + Vector3(0, 0, 3.6)
		if kind == "fallen":
			# The Fallen Wheel: the wheel did not fall flat. While the base is ruined it stands on
			# its rim where the boom dropped it, a third of it under the sand, leaning. Woken, it
			# hangs clear of the ground in a cradle of two A-frames and turns, about a minute a turn.
			var lift: float = WHEEL_R + 3.1 if woken else WHEEL_R * 0.55
			wheel.position = Vector3(tip.x + 4.5, lift, tip.z + 4.2)
			wheel.rotation = Vector3.ZERO if woken else Vector3(deg_to_rad(-13.0), deg_to_rad(6.0), deg_to_rad(8.0))
			out["wheel_at"] = xf * wheel.position
			# The buckets reach past the rim; leave room for Lumi to pass beside them.
			(groups[g] as Node3D).set_meta("guide_disc", {
				"center": xf * Vector3(wheel.position.x, 0, wheel.position.z), "radius": (WHEEL_R + 2.25) * xf.basis.x.length() + 2.0})
			if woken:
				_cradle(nodes[g], wheel.position, mats)
		(nodes[g] as Node3D).add_child(wheel)
		_wheel(wheel, mats, (kind == "fallen" and not woken) or g == "ruin", rng)
		if kind == "fallen" and woken:
			for mi: Node in wheel.get_children():
				mi.set_meta("no_collide", true)  # it turns: a still collider would not match it
			(nodes[g] as Node3D).add_child(_wheel_block(wheel.position))
		if g == "up":
			(out["wheels"] as Array).append(wheel)
			_wheel_future(wheel, mats, true)
	# Futuristic: wind-catcher tower, roof planters, vines along the raised boom.
	var fb := OchreProps.Batch.new()
	var terra: Material = mats["terra"]
	if kind != "fallen":
		fb.box(Vector3(-3.0, 24.0, 0), Vector3(5.0, 12.0, 5.0), terra)
		for i: int in 5:
			for s: int in 4:
				var a: float = s * PI * 0.5
				fb.box(Vector3(-3.0, 0, 0) + Vector3(cos(a) * 2.55, 27.0 + i * 0.6, sin(a) * 2.55), Vector3(0.12, 0.25, 3.8) if s % 2 == 0 else Vector3(3.8, 0.25, 0.12), mats["cream"])
		fb.box(Vector3(-3.0, 30.4, 0), Vector3(5.8, 0.5, 5.8), mats["cream"])
		fb.box(Vector3(-3.0, 30.7, 0), Vector3(5.9, 0.06, 5.9), mats["line"])
		var tip_up: Vector3 = boom_tip(9.0)
		for i: int in 9:
			var p: Vector3 = PIVOT.lerp(tip_up, 0.1 + i * 0.09) + Vector3(0, -1.7, rng.randf_range(-1.6, 1.6))
			var ln: float = rng.randf_range(2.0, 6.0)
			fb.beam(p, p + Vector3(rng.randf_range(-0.4, 0.4), -ln, 0), 0.22, mats["leaf"])
			fb.add(ProcMesh.sphere(0.8, 8, 4), ProcMesh.xf(p + Vector3(0, -ln, 0)), mats["leaf"])
		fb.beam(PIVOT + Vector3(0, 1.75, 1.7), tip_up + Vector3(0, 1.25, 1.25), 0.07, mats["line"])
		fb.beam(PIVOT + Vector3(0, 1.75, -1.7), tip_up + Vector3(0, 1.25, -1.25), 0.07, mats["line"])
	for x: float in [-7.5, -1.5, 4.5]:
		var y: float = 15.15
		fb.box(Vector3(x, y + 0.4, 4.4), Vector3(4.6, 0.8, 1.2), terra)
		for k: int in 3:
			fb.add(ProcMesh.sphere(0.9, 8, 4), ProcMesh.xf(Vector3(x - 1.4 + k * 1.4, y + 1.1, 4.4), Vector3.ZERO, Vector3(1.0, 0.8, 0.8)), mats["leaf"])
	fb.flush(nodes["future"], true, 1200.0)
	return out


## The woken wheel's cradle: an A-frame each side of the wheel carrying the axle in a bearing
## block, cross-tied at the feet, on concrete pads. Painted like the machine.
static func _cradle(node: Node3D, hub: Vector3, mats: Dictionary) -> void:
	var b := OchreProps.Batch.new()
	for side: float in [-1.0, 1.0]:
		var top: Vector3 = hub + Vector3(0, 0, side * 3.0)
		for sx: float in [-1.0, 1.0]:
			var foot := Vector3(hub.x + sx * 5.2, 0.5, hub.z + side * 4.4)
			b.beam(foot, top, 0.7, mats["paint"])
			b.box(Vector3(foot.x, 0.25, foot.z), Vector3(2.2, 1.0, 2.2), mats["concrete"])
		b.beam(Vector3(hub.x - 5.2, 0.9, hub.z + side * 4.4), Vector3(hub.x + 5.2, 0.9, hub.z + side * 4.4), 0.4, mats["steel"])
		b.beam(Vector3(hub.x - 2.6, WHEEL_R * 0.5 + 0.9, hub.z + side * 3.7), Vector3(hub.x + 2.6, WHEEL_R * 0.5 + 0.9, hub.z + side * 3.7), 0.35, mats["steel"])
		b.box(top, Vector3(2.0, 2.0, 1.3), mats["steel"])
		b.add(OchreProps.kcyl(0.75, 0.75, 1.6, 12), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), top), mats["dark"])
	b.add(OchreProps.kcyl(0.5, 0.5, 6.4, 12), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hub), mats["dark"])
	b.flush(node, true, 1600.0)


## What stops Lumi and the robots at the turning wheel (its own meshes turn, so they carry no
## collider): a still slab the wheel's size and thickness, square below the axle so there is no
## wedge to roll into under the rim, and a block over the cradle's feet and ties so nothing can
## get in between the wheel and its frames. Solid from both sides; never drawn (no render layer).
static func _wheel_block(hub: Vector3) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r: float = WHEEL_R + 2.3
	var half: float = 1.9
	var ring := PackedVector2Array([Vector2(hub.x + r, -1.5)])
	for k: int in 13:
		var a: float = PI * k / 12.0
		ring.append(Vector2(hub.x + cos(a) * r, hub.y + sin(a) * r))
	ring.append(Vector2(hub.x - r, -1.5))
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		for v: Vector3 in [a, b, c, a, c, b]:
			st.add_vertex(v)
	for k: int in ring.size():
		var p: Vector2 = ring[k]
		var q: Vector2 = ring[(k + 1) % ring.size()]
		for sz: float in [-half, half]:
			tri.call(Vector3(hub.x, hub.y, hub.z + sz), Vector3(p.x, p.y, hub.z + sz), Vector3(q.x, q.y, hub.z + sz))
		tri.call(Vector3(p.x, p.y, hub.z - half), Vector3(q.x, q.y, hub.z - half), Vector3(q.x, q.y, hub.z + half))
		tri.call(Vector3(p.x, p.y, hub.z - half), Vector3(q.x, q.y, hub.z + half), Vector3(p.x, p.y, hub.z + half))
	# The block over the cradle's feet.
	var lo := Vector3(hub.x - 6.5, -1.5, hub.z - 5.7)
	var hi := Vector3(hub.x + 6.5, 1.5, hub.z + 5.7)
	var c8: Array[Vector3] = []
	for i: int in 8:
		c8.append(Vector3(hi.x if i & 1 else lo.x, hi.y if i & 2 else lo.y, hi.z if i & 4 else lo.z))
	for f: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		tri.call(c8[f[0]], c8[f[1]], c8[f[2]])
		tri.call(c8[f[0]], c8[f[2]], c8[f[3]])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "WheelBlock"
	mi.mesh = st.commit()
	mi.layers = 0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The wheel: two rims, spokes, a hub and the buckets (a few lost while ruined).
static func _wheel(wheel: Node3D, mats: Dictionary, ruined: bool, rng: RandomNumberGenerator) -> void:
	var b := OchreProps.Batch.new()
	var segs: int = 24
	for side: float in [-1.3, 1.3]:
		for i: int in segs:
			var a0: float = TAU * i / segs
			var a1: float = TAU * (i + 1) / segs
			b.beam(Vector3(cos(a0), sin(a0), 0) * WHEEL_R + Vector3(0, 0, side), Vector3(cos(a1), sin(a1), 0) * WHEEL_R + Vector3(0, 0, side), 0.55, mats["paint"])
		for k: int in 8:
			var a: float = TAU * k / 8.0
			b.beam(Vector3(0, 0, side * 0.6), Vector3(cos(a), sin(a), 0) * (WHEEL_R - 0.3) + Vector3(0, 0, side), 0.4, mats["steel"])
	b.add(OchreProps.kcyl(1.6, 1.6, 3.6, 14), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), mats["steel"])
	for k: int in 16:
		if ruined and rng.randf() < 0.25:
			continue
		var a: float = TAU * k / 16.0
		var rad := Vector3(cos(a), sin(a), 0)
		var tan := Vector3(-sin(a), cos(a), 0)
		var bs := Basis(tan, rad, Vector3(0, 0, 1))
		b.box(rad * (WHEEL_R + 0.6), Vector3(2.6, 1.8, 3.0), mats["dark"], bs)
		b.box(rad * (WHEEL_R + 0.2) - tan * 1.2, Vector3(0.3, 2.4, 3.1), mats["paint"], bs)
		b.box(rad * (WHEEL_R + 1.5) + tan * 1.1, Vector3(0.5, 0.35, 3.2), mats["steel"], bs)
		b.beam(rad * (WHEEL_R - 0.4), rad * (WHEEL_R + 1.3) - tan * 1.3, 0.12, mats["steel"])
		for t: int in 3:
			b.add(OchreProps.kcyl(0.05, 0.22, 0.8, 4), Transform3D(bs, rad * (WHEEL_R + 1.8) + tan * 1.0 + Vector3(0, 0, -0.9 + t * 0.9)), mats["steel"])
	b.flush(wheel, true, 1600.0)


## Futuristic wheel: greenery spilling from every bucket and cream sail vanes between the spokes.
## The holder carries meta "future": the env shows it with the futuristic layer (set_level).
static func _wheel_future(wheel: Node3D, mats: Dictionary, vanes: bool) -> void:
	var holder := Node3D.new()
	holder.name = "WheelFuture"
	holder.set_meta("future", true)
	wheel.add_child(holder)
	var b := OchreProps.Batch.new()
	for k: int in 16:
		var a: float = TAU * k / 16.0 + 0.1
		var rad := Vector3(cos(a), sin(a), 0)
		b.add(ProcMesh.sphere(1.25, 8, 4), ProcMesh.xf(rad * (WHEEL_R + 1.1), Vector3.ZERO, Vector3(1.0, 0.85, 1.25)), mats["leaf"])
	b.flush(holder, true, 1200.0)
	if vanes:
		for k: int in 8:
			var a0: float = TAU * k / 8.0
			var a1: float = a0 + TAU / 16.0
			var corners: Array[Vector3] = [Vector3(0, 0, 0.2), Vector3(cos(a0), sin(a0), 0) * (WHEEL_R - 0.5) + Vector3(0, 0, 0.2), Vector3(cos(a1), sin(a1), 0) * (WHEEL_R - 0.6) + Vector3(0, 0, 0.9)]
			var mi := MeshInstance3D.new()
			mi.mesh = OchreProps.sail_mesh(corners, 0.0)
			mi.material_override = mats["vane"]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			holder.add_child(mi)


## Kit detail layer (art/kit): bolt rows on the house panels, decals (Ledger label, number,
## warnings, chevrons), cab and walkway trim lights and a mast beacon (lit only when not broken),
## grab rails by the stair. One extra MeshInstance3D.
static func _kit_detail(node: Node3D, kind: String, state: String, seed_v: int) -> void:
	var b := KitMesh.Builder.new(9000 + seed_v, OchreSites.KIT_PALETTE, state)
	var broken: bool = state == "broken"
	for side: float in [-1.0, 1.0]:
		var z: float = side * 5.28
		var rot := Vector3(0, 0 if side > 0 else 180, 0)
		for row: int in 3:
			for i: int in 14:
				b.add("dark_steel", KitMesh.bolt(0.05, 0.05), KitMesh.xf(Vector3(-8.5 + i * 1.08, 7.0 + row * 3.6, z), Vector3(90 * side, 0, 0)))
		b.decal("logo", Vector2(2.6, 2.6), KitMesh.xf(Vector3(-5.0, 11.5, z + side * 0.02), rot))
		b.decal("num_0%d" % (1 + seed_v % 6), Vector2(1.8, 1.8), KitMesh.xf(Vector3(2.5, 11.5, z + side * 0.02), rot))
		b.decal("warn", Vector2(1.1, 1.0), KitMesh.xf(Vector3(5.8, 8.0, z + side * 0.02), rot))
		b.decal("chevrons", Vector2(4.0, 0.9), KitMesh.xf(Vector3(-1.5, 6.6, z + side * 0.02), rot))
	b.decal("label_scrap", Vector2(4.2, 1.05), KitMesh.xf(Vector3(-1.5, 14.0, 5.3)))
	if kind != "fallen":
		b.box("trim:warm", Vector3(3.2, 0.08, 0.08), KitMesh.xf(Vector3(6.6, 13.9, 7.45)))
		b.box("trim:cool", Vector3(15.4, 0.06, 0.06), KitMesh.xf(Vector3(-1.5, 15.32, 6.5)))
		b.box("trim:cool", Vector3(15.4, 0.06, 0.06), KitMesh.xf(Vector3(-1.5, 15.32, -6.5)))
		b.add("trim:red", KitMesh.bevel_cylinder(0.35, 0.4, 0.05, 10), KitMesh.xf(Vector3(-4.0, 48.2, 0)))
		for z: float in [-1.1, 1.1]:
			b.add("trim:white", KitMesh.bevel_cylinder(0.3, 0.2, 0.04, 10), KitMesh.xf(Vector3(8.4, 12.0, 4.6 + z), Vector3(0, 0, -90)))
	KitProps.railing(b, Transform3D.IDENTITY, Vector3(-8.7, 6.4, 7.6), Vector3(-1.2, 0.5, 7.6), 1.0, "paint:rail", state)
	if broken:
		KitProps.debris(b, KitMesh.xf(Vector3(0, 0, 0)), 14.0, 22)
	var mi: MeshInstance3D = KitMesh.instance(b, state, not broken)
	mi.name = "KitDetail"
	node.add_child(mi)


## The same layer for a haul truck: bolts on the bed ribs, decals on the doors and bed, cab
## marker lights and headlamps (dark when broken). xf is the truck's transform in `node`.
static func truck_detail(node: Node3D, xf: Transform3D, state: String, seed_v: int) -> void:
	var b := KitMesh.Builder.new(9500 + seed_v, OchreSites.KIT_PALETTE, state)
	var broken: bool = state == "broken"
	for z: float in [-2.66, 2.66]:
		var rot := Vector3(0, 0 if z > 0 else 180, 0)
		for i: int in 6:
			for k: int in 3:
				b.add("dark_steel", KitMesh.bolt(0.04, 0.04), xf * KitMesh.xf(Vector3(-4.8 + i * 1.45, 3.5 + k * 0.7, z), Vector3(90 * signf(z), 0, 0)))
		b.decal("logo", Vector2(1.4, 1.4), xf * KitMesh.xf(Vector3(-1.2, 4.3, z + signf(z) * 0.03), rot))
		b.decal("num_0%d" % (1 + seed_v % 6), Vector2(0.9, 0.9), xf * KitMesh.xf(Vector3(4.2, 3.9, z * 0.84 + signf(z) * 0.03), rot))
	b.decal("chevrons", Vector2(4.2, 0.6), xf * KitMesh.xf(Vector3(5.74, 2.0, 0), Vector3(0, 90, 0)))
	for z: float in [-1.8, 1.8]:
		b.add("trim:white", KitMesh.bevel_cylinder(0.22, 0.12, 0.03, 10), xf * KitMesh.xf(Vector3(5.72, 2.6, z), Vector3(0, 0, -90)))
	for z: float in [0.4, 1.2, 2.0]:
		b.add("trim:warm", KitMesh.bevel_cylinder(0.07, 0.08, 0.02, 8), xf * KitMesh.xf(Vector3(4.2, 4.72, z)))
	var mi: MeshInstance3D = KitMesh.instance(b, state, not broken)
	mi.name = "TruckKitDetail"
	node.add_child(mi)

