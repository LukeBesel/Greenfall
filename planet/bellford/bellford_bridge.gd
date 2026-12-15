class_name BellfordBridge
extends Node3D
## The Wend Bridge (Bellford): a low concrete deck on two piers with a pair of steel arches over the
## water, square across the river at its nearest point to the start pad (BellfordRiver geometry).
## Local frame: origin on the ground at the west end of the span, +Y up, +X across the river (west
## to east), Z along the river. Broken: the middle of the deck and one arch lie in the river, the
## stubs end in a barrier; no collider over the water. Fixed: the whole deck with ramps onto the
## banks (WORLD layer: SphereMotor's ground ray carries Lumi) and railings (PROP layer).
## Looks are plain built meshes in the town's palette; the base-looks thread may restyle them.

const RAMP_M: float = 5.0
const RAIL_H: float = 1.05

var width: float = 7.0
var length: float = 40.0
var deck_y: float = 0.7
var water_a: float = 8.0  # local x where the water starts / ends
var water_b: float = 32.0
var fixed: bool = false
var repair_anchor: Node3D
var _y_a: float = 0.0  # ground height at the west and east ends (local)
var _y_b: float = 0.0
var _parts: Node3D
var _bodies: Node3D
var _mats: Dictionary = {}


func setup(globe: OrbitPlanet, geo: Dictionary, p_fixed: bool) -> void:
	var bc: Dictionary = BellfordRiver.cfg().get("bridge", {})
	width = float(bc.get("width_m", 7.0))
	var br: Dictionary = geo.get("bridge", {})
	var N: Vector2 = geo["N"]
	var a: float = float(br.get("a", 180.0))
	var b: float = float(br.get("b", 230.0))
	var pa: Vector3 = globe.terrain.ground(BellfordRiver.to_dir(geo, N * a))
	var pb: Vector3 = globe.terrain.ground(BellfordRiver.to_dir(geo, N * b))
	var up: Vector3 = ((pa + pb) * 0.5).normalized()
	var x: Vector3 = (pb - pa)
	x = (x - up * x.dot(up)).normalized()
	var z: Vector3 = x.cross(up).normalized()
	global_transform = Transform3D(Basis(x, up, z), pa)
	length = (pb - pa).dot(x)
	_y_a = 0.0
	_y_b = (pb - pa).dot(up)
	# Water edges in local x, and the deck over the higher bank.
	water_a = clampf(float(br.get("water_a", a + 7.0)) - a, 2.0, length - 2.0)
	water_b = clampf(float(br.get("water_b", b - 7.0)) - a, water_a + 1.0, length - 2.0)
	deck_y = maxf(_y_a, _y_b) + float(bc.get("deck_lift_m", 0.7))
	repair_anchor = Node3D.new()
	repair_anchor.name = "RepairSpot"
	repair_anchor.position = Vector3(-1.5, 0.0, width * 0.5 + 2.2)
	add_child(repair_anchor)
	set_fixed(p_fixed, false)


## Whether a world point is over the deck (ramps included), for Lumi's water rule.
func on_deck(p: Vector3) -> bool:
	var l: Vector3 = global_transform.affine_inverse() * p
	return l.x > -0.5 and l.x < length + 0.5 and absf(l.z) < width * 0.5 - 0.3


func set_fixed(on: bool, animate: bool) -> void:
	fixed = on
	if _parts:
		_parts.queue_free()
	if _bodies:
		_bodies.queue_free()
	_mats.clear()
	_parts = Node3D.new()
	_parts.name = "Looks"
	add_child(_parts)
	_bodies = Node3D.new()
	_bodies.name = "Bodies"
	add_child(_bodies)
	_build_looks()
	_build_bodies()
	if animate:
		_rise_in()


# --- Looks -------------------------------------------------------------------------------------------

func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	# The town kit's weathered materials (KitMat), worn as the bridge is: broken or repaired.
	var st: String = "repaired" if fixed else "broken"
	var m: Material
	match key:
		"concrete":
			m = KitMat.concrete(st, Color(0.66, 0.62, 0.56))
		"concrete_dark":  # the piers and abutments: old brick-red stone
			m = KitMat.concrete(st, Color(0.52, 0.33, 0.25))
		"asphalt":
			m = KitMat.concrete(st, Color(0.22, 0.22, 0.23))
		"steel":  # a faded municipal green, as old river bridges are painted
			m = KitMat.paint(Color(0.26, 0.42, 0.38), st)
		"rust":
			m = KitMat.rusty("broken")
		"stripe":
			m = KitMat.hazard(st)
		"lamp":
			m = KitMat.trim("warm", fixed, 2.4) if fixed else KitMat.glass(false, "broken")
		_:
			m = KitMat.concrete(st)
	_mats[key] = m
	return m


func _box(size: Vector3, at: Vector3, mat: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(mat)
	mi.position = at
	mi.rotation = rot
	_parts.add_child(mi)
	return mi


## [flow] How far above the ground point `g` (world) the deck's top stands there; 0 off the deck.
## Robots on their way over the fixed bridge ride on it (SphereBot), not along the river bed.
func deck_above(g: Vector3) -> float:
	if not fixed or g.distance_squared_to(global_position) > (length + 10.0) * (length + 10.0):
		return 0.0
	var l: Vector3 = global_transform.affine_inverse() * g
	if l.x < 0.0 or l.x > length or absf(l.z) > width * 0.5:
		return 0.0
	var top: Vector3 = global_transform * Vector3(l.x, deck_h(l.x), l.z)
	return maxf(0.0, (top - g).dot(g.normalized()))


## Deck height at local x (ramps at the ends).
func deck_h(x: float) -> float:
	if x < RAMP_M:
		return lerpf(_y_a + 0.05, deck_y, clampf(x / RAMP_M, 0.0, 1.0))
	if x > length - RAMP_M:
		return lerpf(deck_y, _y_b + 0.05, clampf((x - (length - RAMP_M)) / RAMP_M, 0.0, 1.0))
	return deck_y


## The broken span: [from, to] in local x where the deck is missing.
func _gap() -> Vector2:
	var mid: float = (water_a + water_b) * 0.5
	var half: float = maxf(3.0, (water_b - water_a) * 0.32)
	return Vector2(mid - half, mid + half)


func _present(x: float) -> bool:
	if fixed:
		return true
	var g: Vector2 = _gap()
	return x < g.x or x > g.y


func _build_looks() -> void:
	var hw: float = width * 0.5
	var g: Vector2 = _gap()
	# Deck: one slab per metre-ish run so the ramps bend; asphalt on top, concrete edge beams.
	var step: float = 2.5
	var x: float = 0.0
	while x < length - 0.01:
		var x1: float = minf(length, x + step)
		var xm: float = (x + x1) * 0.5
		if _present(xm):
			var h0: float = deck_h(x)
			var h1: float = deck_h(x1)
			var tilt: float = atan2(h1 - h0, x1 - x)
			var run: float = Vector2(x1 - x, h1 - h0).length() + 0.04
			var hc: float = (h0 + h1) * 0.5
			_box(Vector3(run, 0.55, width), Vector3(xm, hc - 0.3, 0.0), "concrete", Vector3(0, 0, tilt))
			_box(Vector3(run, 0.04, width - 1.4), Vector3(xm, hc - 0.01, 0.0), "asphalt", Vector3(0, 0, tilt))
			for s: float in [-1.0, 1.0]:  # kerbs
				_box(Vector3(run, 0.22, 0.6), Vector3(xm, hc + 0.08, s * (hw - 0.3)), "concrete", Vector3(0, 0, tilt))
		x = x1
	# Piers at the water's edges and abutments on the banks.
	for px: float in [water_a, water_b]:
		var top: float = deck_h(px) - 0.55
		_box(Vector3(1.6, top + 3.0, width - 0.6), Vector3(px, (top - 3.0) * 0.5, 0.0), "concrete_dark")
	_box(Vector3(1.2, deck_y + 0.6, width + 0.6), Vector3(RAMP_M - 0.6, (deck_y - 0.6) * 0.5, 0.0), "concrete_dark")
	_box(Vector3(1.2, deck_y + 0.6, width + 0.6), Vector3(length - RAMP_M + 0.6, (deck_y - 0.6) * 0.5, 0.0), "concrete_dark")
	# Railings: posts and two rails, both sides, along the deck that stands.
	for s: float in [-1.0, 1.0]:
		var z: float = s * (hw - 0.15)
		var px2: float = 0.6
		while px2 < length - 0.5:
			if _present(px2):
				_box(Vector3(0.12, RAIL_H, 0.12), Vector3(px2, deck_h(px2) + RAIL_H * 0.5, z), "steel")
			px2 += 2.0
		var seg: float = 0.0
		while seg < length - 0.01:
			var s1: float = minf(length, seg + 2.0)
			var sm: float = (seg + s1) * 0.5
			if _present(sm):
				var h0: float = deck_h(seg)
				var h1: float = deck_h(s1)
				var tilt: float = atan2(h1 - h0, s1 - seg)
				var run: float = Vector2(s1 - seg, h1 - h0).length()
				for rh: float in [RAIL_H, RAIL_H * 0.5]:
					_box(Vector3(run, 0.07, 0.07), Vector3(sm, (h0 + h1) * 0.5 + rh, z), "steel", Vector3(0, 0, tilt))
			seg = s1
	# Two arches over the water, with hangers down to the deck edge.
	var span: float = water_b - water_a + 3.0
	var ax0: float = water_a - 1.5
	var rise: float = clampf(span * 0.2, 3.5, 7.0)
	var n_seg: int = 14
	for s: float in [-1.0, 1.0]:
		var z: float = s * (hw + 0.25)
		for k: int in n_seg:
			var u0: float = float(k) / n_seg
			var u1: float = float(k + 1) / n_seg
			var p0 := Vector2(ax0 + span * u0, deck_y + rise * 4.0 * u0 * (1.0 - u0))
			var p1 := Vector2(ax0 + span * u1, deck_y + rise * 4.0 * u1 * (1.0 - u1))
			var pm: Vector2 = (p0 + p1) * 0.5
			var broken_here: bool = not fixed and s > 0.0 and pm.x > g.x - 1.0 and pm.x < g.y + 1.0
			if not fixed and s < 0.0 and pm.x > g.x and pm.x < g.y:
				# The west-side arch hangs on, bent: it sags into the gap.
				pm.y -= 1.2 * sin(PI * (pm.x - g.x) / maxf(0.1, g.y - g.x))
			if broken_here:
				continue
			var d: Vector2 = p1 - p0
			_box(Vector3(d.length() + 0.05, 0.42, 0.36), Vector3(pm.x, pm.y, z), "steel", Vector3(0, 0, atan2(d.y, d.x)))
			if k > 0 and k < n_seg and k % 2 == 0 and _present(p0.x):
				var hh: float = p0.y - deck_y
				if hh > 0.5:
					_box(Vector3(0.08, hh, 0.08), Vector3(p0.x, deck_y + hh * 0.5, z), "steel")
	# Lamps at the four corners of the water span.
	for px3: float in [water_a - 0.5, water_b + 0.5]:
		for s: float in [-1.0, 1.0]:
			var z: float = s * (hw + 0.1)
			var base: float = deck_h(px3)
			_box(Vector3(0.14, 3.6, 0.14), Vector3(px3, base + 1.8, z), "steel")
			_box(Vector3(0.36, 0.28, 0.36), Vector3(px3, base + 3.7, z), "lamp")
	if not fixed:
		_build_ruin(g)


## What lies about while the bridge is broken: deck slabs in the water, a sign and a barrier at
## each stub, and a heap of salvage at the repair spot.
func _build_ruin(g: Vector2) -> void:
	var hw: float = width * 0.5
	var water_y: float = minf(_y_a, _y_b) - 0.9
	_box(Vector3(4.2, 0.5, width * 0.8), Vector3(g.x + 2.4, water_y + 0.3, -0.6), "concrete", Vector3(0.18, 0.3, -0.42))
	_box(Vector3(3.6, 0.5, width * 0.7), Vector3(g.y - 2.0, water_y + 0.1, 1.0), "concrete", Vector3(-0.12, -0.5, 0.33))
	_box(Vector3(5.0, 0.4, 0.36), Vector3((g.x + g.y) * 0.5, water_y + 0.4, hw), "rust", Vector3(0.4, 0.2, 0.2))
	for gx: float in [g.x - 0.6, g.y + 0.6]:
		var top: float = deck_h(gx)
		for k: int in 4:  # a striped barrier across the stub's end
			var z: float = -hw + 0.9 + k * (width - 1.8) / 3.0
			_box(Vector3(0.25, 0.9, 0.25), Vector3(gx, top + 0.45, z), "stripe")
		_box(Vector3(0.18, 0.28, width - 1.2), Vector3(gx, top + 0.75, 0.0), "stripe")
	# Salvage at the repair spot: crates and a beam or two, where the repair will come from.
	var rp: Vector3 = repair_anchor.position
	_box(Vector3(1.1, 0.8, 1.1), rp + Vector3(-1.4, 0.4, 0.6), "concrete_dark", Vector3(0, 0.3, 0))
	_box(Vector3(0.9, 0.6, 0.9), rp + Vector3(-0.4, 0.3, 1.5), "rust", Vector3(0, -0.2, 0))
	_box(Vector3(3.6, 0.3, 0.3), rp + Vector3(0.6, 0.15, 0.4), "steel", Vector3(0, 0.5, 0))


func _rise_in() -> void:
	# A calm settle: the looks rise the last metre into place over two seconds.
	_parts.position = Vector3(0, -1.0, 0)
	var tw := create_tween()
	tw.tween_property(_parts, "position", Vector3.ZERO, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# --- Bodies ------------------------------------------------------------------------------------------

func _body(layer: int, size: Vector3, at: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = layer
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = at
	sb.rotation = rot
	_bodies.add_child(sb)


func _build_bodies() -> void:
	var hw: float = width * 0.5
	var step: float = 2.5
	var x: float = 0.0
	# Ground: the deck that stands (over land only when broken: the water rule stops Lumi at the edge).
	while x < length - 0.01:
		var x1: float = minf(length, x + step)
		var xm: float = (x + x1) * 0.5
		var ok: bool = fixed or xm < water_a - 0.5 or xm > water_b + 0.5
		if ok:
			var h0: float = deck_h(x)
			var h1: float = deck_h(x1)
			var run: float = Vector2(x1 - x, h1 - h0).length() + 0.04
			_body(PhysLayers.WORLD, Vector3(run, 0.5, width), Vector3(xm, (h0 + h1) * 0.5 - 0.25, 0.0), Vector3(0, 0, atan2(h1 - h0, x1 - x)))
		x = x1
	# Railings (solid for Lumi, not for the camera arm).
	if fixed:
		for s: float in [-1.0, 1.0]:
			_body(PhysLayers.PROP, Vector3(length - RAMP_M * 2.0 + 1.0, 1.4, 0.3), Vector3(length * 0.5, deck_y + 0.7, s * (hw - 0.15)))
	else:
		var g: Vector2 = _gap()
		for gx: float in [g.x - 0.6, g.y + 0.6]:
			_body(PhysLayers.PROP, Vector3(0.4, 1.4, width), Vector3(gx, deck_h(gx) + 0.7, 0.0))
