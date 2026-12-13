class_name BellfordBridge
extends Node3D
## The Wend Bridge (Bellford): a low concrete deck on two piers with a pair of steel arches over the
## water, square across the river at its nearest point to the start pad (BellfordRiver geometry).
## Local frame: origin on the ground at the west end of the span, +Y up, +X across the river (west
## to east), Z along the river. Broken: the middle of the deck and one arch lie in the river, the
## stubs end in a barrier; no collider over the water. Fixed: the whole deck with ramps onto the
## banks (WORLD layer: SphereMotor's ground ray carries Lumi) and railings (PROP layer).
## The static span shares the town's weathered metal and wet asphalt, batched by material.

const RAMP_M: float = 5.0
const RAIL_H: float = 1.05
## Keep the worn run-outs inside the controls' open strip on each bank.
const APPROACH_M: float = 18.0
## Cross-section of the two projecting flanges and recessed web in YZ.
const GIRDER := [
	Vector2(-0.25, 0.219), Vector2(-0.202, 0.219), Vector2(-0.172, 0.073),
	Vector2(0.172, 0.073), Vector2(0.202, 0.219), Vector2(0.25, 0.219),
	Vector2(0.25, -0.219), Vector2(0.202, -0.219), Vector2(0.172, -0.073),
	Vector2(-0.172, -0.073), Vector2(-0.202, -0.219), Vector2(-0.25, -0.219)
]

var width: float = 7.0
var length: float = 40.0
var deck_y: float = 0.7
var water_a: float = 8.0  # local x where the water starts / ends
var water_b: float = 32.0
var fixed: bool = false
var repair_anchor: Node3D
var control_bay := Rect2()  # paving round the controls, in bridge-local XZ
var _ground: ShaderMaterial
var _y_a: float = 0.0  # ground height at the west and east ends (local)
var _y_b: float = 0.0
var _parts: Node3D
var _bodies: Node3D
var _span: KitMesh.Builder
var _cube: Array
var _terrain: SphereTerrain


func setup(globe: OrbitPlanet, geo: Dictionary, p_fixed: bool) -> void:
	_terrain = globe.terrain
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
	# The deck covers land at both ends even before the repair. Reserve it
	# before the first field ring is laid on a new game or Continue. The
	# original amount of trash gets distributed over the rest of each hex.
	var yard := globe.yard_keep_out()
	if yard:
		var middle := Transform3D(global_basis, (pa + pb) * 0.5)
		yard.add_clear_box(middle, Vector2(length * 0.5 + 1.5, width * 0.5 + 1.0))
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
	var ctrl := repair_anchor.position
	control_bay = Rect2(Vector2(ctrl.x - 2.65, width * 0.5 - 0.7), Vector2(5.3, 4.9))
	if globe.streamer and str(globe.spec.get("id", "verdance")) == "verdance":
		_bind_approaches(globe.streamer.material)
	set_fixed(p_fixed, false)


## Pave the terrain itself. The measured bridge basis follows the actual
## banks, including old shorelines. No extra surface or walkable deck.
func _bind_approaches(ground: ShaderMaterial) -> void:
	_ground = ground
	if not _ground:
		return
	var mid := to_global(Vector3(length * 0.5, 0.0, 0.0))
	var along := global_basis.x
	var side := global_basis.z
	var bay := control_bay.get_center()
	_ground.set_shader_parameter("wend_center", Vector4(mid.x, mid.y, mid.z, length * 0.5))
	_ground.set_shader_parameter("wend_axis", Vector4(along.x, along.y, along.z, APPROACH_M))
	_ground.set_shader_parameter("wend_side", Vector4(side.x, side.y, side.z, width * 0.5))
	_ground.set_shader_parameter("wend_bay", Vector4(bay.x, bay.y, control_bay.size.x * 0.5, control_bay.size.y * 0.5))


## Whether a world point is over the deck (ramps included), for Lumi's water rule.
func on_deck(p: Vector3) -> bool:
	var l: Vector3 = global_transform.affine_inverse() * p
	return l.x > -0.5 and l.x < length + 0.5 and absf(l.z) < width * 0.5 - 0.3


func set_fixed(on: bool, animate: bool) -> void:
	fixed = on
	if _ground:
		_ground.set_shader_parameter("wend_fixed", fixed)
	if _parts:
		_parts.queue_free()
	if _bodies:
		_bodies.queue_free()
	_parts = Node3D.new()
	_parts.name = "Looks"
	add_child(_parts)
	_bodies = Node3D.new()
	_bodies.name = "Bodies"
	add_child(_bodies)
	_span = KitMesh.Builder.new(73, {
		"arch": Color(0.065, 0.254, 0.237), "collar": Color(0.78, 0.30, 0.07),
		"iron": Color(0.066, 0.104, 0.108), "grip": Color(0.11, 0.30, 0.292),
		"hazard": "#d59739" if fixed else "yellow"
	}, "repaired" if fixed else "broken")
	var moving := fixed and animate and not Settings.reduced_motion
	var splice := KitMesh.Builder.new(73, _span.palette) if moving else null
	_build_looks(splice)
	var visual := MeshInstance3D.new()
	visual.name = "Span"
	var mesh := _span.commit()
	_span = null
	# Each rebuild makes its own span. Bind the private steel, masonry and
	# street materials to that mesh so they live as long as its surfaces.
	for i: int in mesh.get_surface_count():
		mesh.surface_set_material(i, _mat(mesh.surface_get_name(i)))
	visual.mesh = mesh
	_parts.add_child(visual)
	_build_bodies()
	if control_bay.has_area():
		_controls(moving)
	if splice:
		_raise_deck(splice, mesh)


# --- Looks -------------------------------------------------------------------------------------------

func _mat(key: String) -> Material:
	# The town kit's weathered materials (KitMat), worn as the bridge is: broken or repaired.
	var st: String = "repaired" if fixed else "broken"
	var m: Material
	match key:
		"concrete":
			m = KitMat.concrete(st, Color(0.61, 0.61, 0.56))
		"concrete_dark":  # the piers and abutments: old brick-red stone
			var footing := KitMat.concrete(st, Color(0.56, 0.47, 0.40)).duplicate() as ShaderMaterial
			footing.set_shader_parameter("base_alb", AssetLib.tex("dirty_concrete", "diff"))
			footing.set_shader_parameter("base_arm", AssetLib.tex("dirty_concrete", "arm"))
			footing.set_shader_parameter("base_nrm", AssetLib.tex("dirty_concrete", "nor_gl"))
			footing.set_shader_parameter("tex_scale", 0.27)
			m = footing
		"asphalt":
			var street := TownRoad.material(null, 1, false, 73, _parts)
			street.set_shader_parameter("bridge_half_width", width * 0.5 - 0.7)
			street.set_shader_parameter("wend_fixed", fixed)
			street.set_shader_parameter("wetness", 0.93 if fixed else 0.69)
			m = street
		"paint":  # green steel, dark brackets, ochre joint bands and striped barriers
			# Use the smooth oxide-streaked sheet under the enamel. The general
			# kit plate has a raised diamond tread which caught sun on the arches.
			var steel := KitMat.paint_vc(st).duplicate() as ShaderMaterial
			steel.set_shader_parameter("base_alb", AssetLib.tex("rusty_metal_02", "diff"))
			steel.set_shader_parameter("base_arm", AssetLib.tex("rusty_metal_02", "arm"))
			steel.set_shader_parameter("base_nrm", AssetLib.tex("rusty_metal_02", "nor_gl"))
			steel.set_shader_parameter("base_tint", Color(0.51, 0.48, 0.43))
			steel.set_shader_parameter("paint_amount", 0.79)
			steel.set_shader_parameter("paint_roughness", 0.47)
			steel.set_shader_parameter("tex_scale", 0.43)
			if not fixed:
				steel.set_shader_parameter("rust", 0.64)
			m = steel
		"rust":
			m = KitMat.rusty("broken")
		"lamp":
			m = KitMat.trim(Color("eb821f"), fixed, 1.9) if fixed else KitMat.glass(false, "broken")
		_:
			m = KitMat.concrete(st)
	return m


func _box(size: Vector3, at: Vector3, mat: String, rot: Vector3 = Vector3.ZERO, rise: float = 0.0) -> void:
	# A plain BoxMesh has white vertices. The kit would strip its paint off
	# every face as if it were all exposed edges. Keep the original 12 triangles
	# per piece and give the kit a wear mask with contact shade at the foot.
	if _cube.is_empty():
		var a := BoxMesh.new().get_mesh_arrays()
		var tones := PackedColorArray()
		for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
			tones.append(Color(0.26, 0.76 if v.y < 0.0 else 1.0, 0.5))
		_cube = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], tones, a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_INDEX]]
	var pose := Transform3D(Basis.from_euler(rot).scaled_local(size), at)
	pose.basis.x.y += rise  # slope the top while keeping the two ends vertical
	_span.add(mat, _cube, pose)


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


## Both rails follow the same three grades as the road. Spend the old
## two-metre subdivisions on the arch bearings and light housings.
func _rails(x0: float, x1: float, z: float) -> void:
	if x1 <= x0:
		return
	var h0 := deck_h(x0)
	var h1 := deck_h(x1)
	var run := Vector2(x1 - x0, h1 - h0)
	for rh: float in [RAIL_H, RAIL_H * 0.5]:
		var mid := Vector3((x0 + x1) * 0.5, (h0 + h1) * 0.5 + rh, z)
		var handrail := rh == RAIL_H
		var size := Vector3(run.length(), 0.084, 0.144) if handrail else Vector3(run.length(), 0.046, 0.051)
		_box(size, mid, "paint:grip" if handrail else "paint:iron", Vector3(0, 0, run.angle()))


## The arch and lamps sit outboard of the concrete edge beam.
func _bearing(x: float, z: float) -> void:
	var y := deck_h(x)
	_box(Vector3(0.54, 0.28, 0.93), Vector3(x, y - 0.09, signf(z) * (width * 0.5 + 0.02)), "paint:iron")
	_box(Vector3(0.45, 0.19, 0.44), Vector3(x, y + 0.11, z), "paint:collar")


## The bridge foundations follow both ramps. Each end of the arch
## stands over a projecting cap, with its weight carried back into the bank.
func _cap_height(foot: float) -> float:
	return minf(deck_h(foot - 1.03), deck_h(foot + 1.03)) - 0.10


func _abutment(foot: float, entry: float) -> void:
	var inward := signf(foot - entry)
	var a := entry + inward * 0.14
	var b := foot + inward * 0.89
	var ha := deck_h(a) - 0.41
	var hb := _cap_height(foot) - 0.22
	var centre := Vector3((a + b) * 0.5, (ha + hb) * 0.5 - 1.6, 0.0)
	_box(Vector3(absf(b - a), 3.2, width + 0.49), centre, "concrete_dark", Vector3.ZERO, (hb - ha) * inward)
	_box(Vector3(2.06, 0.37, width + 1.39), Vector3(foot, _cap_height(foot) - 0.185, 0), "concrete")


## Steel sole plate and the ochre bearing over it. Both flanges enter
## the shoe, including the sloping cut on the end of the web.
func _springing(x: float, z: float) -> void:
	var bottom := _cap_height(x) - 0.05
	var top := deck_y + 0.044
	_box(Vector3(1.29, top - bottom, 1.04), Vector3(x, (top + bottom) * 0.5, signf(z) * (width * 0.5 + 0.113)), "paint:iron")
	var slope := 0.15 if x < length * 0.5 else -0.15
	_box(Vector3(0.81, 0.39, 0.68), Vector3(x, deck_y + 0.125, z), "paint:collar", Vector3.ZERO, slope)
	if fixed:
		var pin := PackedVector3Array([Vector3(0.115, 0, 0.45), Vector3(0, 0.035, 0.25)])
		var at := Vector3(x, deck_y + 0.142, z + signf(z) * 0.341)
		_span.add("paint:iron", KitMesh.lathe(pin, 6), KitMesh.look_y(at, Vector3.BACK * signf(z)))


## A steel tie connects the springings along the deck edge. All hanger
## sockets overlap it. It ends with the concrete at a broken span.
func _tie(a: float, b: float, side: float) -> void:
	if b <= a:
		return
	_box(Vector3(b - a, 0.34, 0.28), Vector3((a + b) * 0.5, deck_y - 0.317, side * (width * 0.5 + 0.084)), "paint:arch")


func _arch_point(start: float, span: float, rise: float, u: float, sag: bool, gap: Vector2) -> Vector2:
	var p := Vector2(start + span * u, deck_y + rise * 4.0 * u * (1.0 - u))
	# Bend the surviving arch at shared joints so no sections hang in the air.
	if sag and p.x > gap.x and p.x < gap.y:
		p.y -= 1.2 * sin(PI * (p.x - gap.x) / (gap.y - gap.x))
	return p


## Open ends sit inside their sockets. Four smooth sides suffice for a
## hand-sized spindle and cost less than a capped rectangular post.
func _spindle(a: Vector3, b: Vector3, radius: float, key: String, sides: int = 4) -> void:
	var d := b - a
	var profile := PackedVector3Array([Vector3(radius, 0, 0.6), Vector3(radius, d.length(), 0.4)])
	_span.add(key, KitMesh.lathe(profile, sides), KitMesh.look_y(a, d))


## Sweep between shared joints to avoid gaps at the crown of the arch.
func _girder(a: Transform3D, b: Transform3D) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i: int in GIRDER.size():
		var p: Vector2 = GIRDER[i]
		var q: Vector2 = GIRDER[(i + 1) % GIRDER.size()]
		var normal := Vector3(0, p.y - q.y, q.x - p.x).normalized()
		var j := v.size()
		for frame: Transform3D in [a, b]:
			for pt: Vector2 in [p, q]:
				v.append(frame * Vector3(0, pt.x, pt.y))
				n.append(frame.basis * normal)
				var lip := absf(pt.y) > 0.1
				col.append(Color(0.75 if lip else 0.33, 1.0 if lip else 0.60, 0.5))
				uv.append(Vector2(frame.origin.x, pt.x))
		idx.append_array([j, j + 1, j + 3, j, j + 3, j + 2])
	_span.add("paint:arch", [v, n, col, uv, idx], Transform3D.IDENTITY, 0.73)


func _lamp(x: float, z: float) -> void:
	_bearing(x, z)
	var base := Vector3(x, deck_h(x), z)
	var t := Transform3D(Basis(Vector3.UP, PI / 4), base)
	var pole := PackedVector3Array([Vector3(0.16, 0.11, 1), Vector3(0.133, 0.59, 0),
		Vector3(0.085, 0.68, 1), Vector3(0.059, 3.38, 0)])
	var collar := PackedVector3Array([Vector3(0.077, 3.29, 0), Vector3(0.238, 3.415, 1), Vector3(0.238, 3.46, 1)])
	var glass := PackedVector3Array([Vector3(0.20, 3.45, 0), Vector3(0.252, 3.815, 0)])
	var hood := PackedVector3Array([Vector3(0.327, 3.795, 1), Vector3(0.327, 3.86, 1),
		Vector3(0.093, 3.959, 0), Vector3(0, 4.035, 1)])
	_span.add("paint:iron", KitMesh.lathe(pole, 6), t)
	_span.add("paint:collar", KitMesh.lathe(collar, 4), t)
	_span.add("lamp", KitMesh.lathe(glass, 4), t)
	_span.add("paint:arch", KitMesh.lathe(hood, 4), t)
	for k: int in 4:
		var frame := t * Transform3D(Basis(Vector3.UP, k * PI / 2), Vector3.ZERO)
		_spindle(frame * Vector3(0.202, 3.43, 0), frame * Vector3(0.256, 3.83, 0), 0.022, "paint:iron", 3)


## A single visible slab between changes of grade. Vertical ends share the
## same section at every joint. Only the wearing surface above it is asphalt.
func _deck_run(x0: float, x1: float) -> void:
	if x1 - x0 < 0.001:
		return
	var h0 := deck_h(x0)
	var h1 := deck_h(x1)
	var a := x0 - (0.02 if x0 == 0.0 else 0.0)
	var b := x1 + (0.02 if x1 == length else 0.0)
	var d := Vector2(b - a, h1 - h0)
	var mid := Vector3((a + b) * 0.5, (h0 + h1) * 0.5, 0)
	_box(Vector3(d.x, 0.57, width), mid - Vector3.UP * 0.286, "concrete", Vector3.ZERO, d.y)
	var slope := Basis(Vector3.BACK, d.angle()) * Basis(Vector3.RIGHT, -PI * 0.5)
	_span.add("asphalt", KitMesh.quad(Vector2(d.length(), width - 1.4)), Transform3D(slope, mid + Vector3.UP * 0.01))
	for side: float in [-1.0, 1.0]:
		var edge := mid + Vector3.BACK * (side * (width * 0.5 - 0.3))
		_box(Vector3(d.x, 0.22, 0.6), edge + Vector3.UP * 0.08, "concrete", Vector3.ZERO, d.y)
		if fixed:
			# Repaint the kerbs only after the striped barricade comes down.
			var stripe := Transform3D(slope, edge + Vector3(0, 0.195, -side * 0.17))
			_span.add("hazard", KitMesh.quad(Vector2(d.length(), 0.17)), stripe)


func _build_looks(splice: KitMesh.Builder) -> void:
	var hw: float = width * 0.5
	var g: Vector2 = _gap()
	var step := 2.5
	# Keep a concrete lip under both barricades even when the regular
	# collision strip spacing would round a visual stub away from its posts.
	var break_at := Vector2(maxf(snappedf(g.x, step), g.x - 0.37), minf(snappedf(g.y, step), g.y + 0.37))
	var toe := floorf((length - RAMP_M) / step) * step
	var end := ceilf((length - RAMP_M) / step) * step
	_deck_run(0.0, RAMP_M)
	if splice:
		_deck_run(RAMP_M, break_at.x)
		_deck_run(break_at.y, toe)
		var banks := _span
		_span = splice
		_deck_run(break_at.x, length * 0.5)
		_deck_run(length * 0.5, break_at.y)
		_span = banks
	else:
		_deck_run(RAMP_M, length * 0.5 if fixed else break_at.x)
		_deck_run(length * 0.5 if fixed else break_at.y, toe)
	_deck_run(toe, end)
	_deck_run(end, length)
	# Capped abutments and a broader bearing course over each river pier.
	for px: float in [water_a, water_b]:
		var top: float = deck_h(px) - 0.55
		_box(Vector3(1.6, top + 3.0, width - 0.6), Vector3(px, (top - 3.0) * 0.5, 0.0), "concrete_dark")
		_box(Vector3(1.94, 0.24, width - 0.1), Vector3(px, top - 0.12, 0), "concrete")
	var ax0 := water_a - 1.5
	var ax1 := water_b + 1.5
	_abutment(ax0, 0.0)
	_abutment(ax1, length)
	# Railings: posts and two rails, both sides, along the deck that stands.
	var posts := maxi(2, ceili(length * 0.5))
	for s: float in [-1.0, 1.0]:
		var z: float = s * (hw - 0.15)
		for j: int in posts:
			var px2 := lerpf(0.11, length - 0.11, float(j) / (posts - 1))
			if fixed or px2 < break_at.x or px2 > break_at.y:
				var foot := Vector3(px2, deck_h(px2), z)
				_spindle(foot + Vector3.UP * 0.15, foot + Vector3.UP * RAIL_H, 0.072, "paint:arch")
				if fixed and (j == 0 or j == posts - 1 or j == (posts >> 1)):
					_spindle(foot + Vector3.UP * 0.26, foot + Vector3.UP * 0.38, 0.078, "paint:collar")
		_rails(0.0, RAMP_M, z)
		if fixed:
			_rails(RAMP_M, length - RAMP_M, z)
		else:
			_rails(RAMP_M, break_at.x, z)
			_rails(break_at.y, length - RAMP_M, z)
		_rails(length - RAMP_M, length, z)
	# Two arches over the water, with hangers down to the deck edge.
	var span := ax1 - ax0
	var rise: float = clampf(span * 0.2, 3.5, 7.0)
	var n_seg: int = 14
	for s: float in [-1.0, 1.0]:
		var z: float = s * (hw + 0.25)
		_springing(ax0, z)
		_springing(ax1, z)
		if fixed:
			_tie(ax0, ax1, s)
		else:
			_tie(ax0, break_at.x, s)
			_tie(break_at.y, ax1, s)
		var joints: Array[Transform3D] = []
		var sag := not fixed and s < 0.0
		for k: int in n_seg + 1:
			var u := float(k) / n_seg
			var p := _arch_point(ax0, span, rise, u, sag, g)
			var left := _arch_point(ax0, span, rise, maxf(0.0, u - 0.01), sag, g)
			var right := _arch_point(ax0, span, rise, minf(1.0, u + 0.01), sag, g)
			joints.append(Transform3D(Basis(Vector3.BACK, (right - left).angle()), Vector3(p.x, p.y, z)))
		for k: int in n_seg:
			var a := joints[k]
			var b := joints[k + 1]
			var xm := (a.origin.x + b.origin.x) * 0.5
			if not fixed and s > 0.0 and xm > g.x - 1.0 and xm < g.y + 1.0:
				continue
			_girder(a, b)
			var p := a.origin
			if k > 0 and k % 2 == 0 and (fixed or p.x <= break_at.x or p.x >= break_at.y):
				var low := Vector3(p.x, deck_h(p.x), z)
				if p.y - low.y > 0.5:
					_bearing(p.x, z)
					_spindle(low, p, 0.074, "paint:iron")
					_spindle(low + Vector3.UP * 0.15, low + Vector3.UP * 0.68, 0.103, "paint:arch")
					_box(Vector3(0.31, 0.585, 0.48), p, "paint:collar", a.basis.get_euler())
					# Dark pin heads on both sides of each hanger plate.
					for face: float in [-1.0, 1.0]:
						for y: float in [-0.135, 0.135]:
							var pin := Transform3D(Basis(Vector3.UP, PI if face < 0 else 0), Vector3(0, y, 0.243 * face))
							_span.add("paint:iron", KitMesh.quad(Vector2(0.08, 0.08)), a * pin)
	for lx: float in [water_a - 0.5, water_b + 0.5]:
		for s: float in [-1.0, 1.0]:
			_lamp(lx, s * (hw + 0.1))
	if not fixed:
		_build_ruin(g, break_at)


## These broken spans remain attached at one edge, with the other end
## sunk through the local water surface. The opposite bank's elevation
## is a poor estimate of the riverbed, especially on a long crossing.
func _fallen(stub: float, reach: float, z: float, breadth: float, mat: String) -> void:
	var start := stub - signf(reach) * 0.24
	var end := start + reach
	var water_y := minf(_y_a, _y_b) - 0.9
	if _terrain:
		var dir := to_global(Vector3(end, 0, z)).normalized()
		water_y = to_local(_terrain.ground(dir) - dir * SphereWater.BELOW_LAND).y
	var a := deck_h(start) - 0.32
	var b := minf(water_y - 0.32, a - 0.35)
	var slope := (b - a) / reach
	var size := Vector3(Vector2(reach, b - a).length(), 0.43, breadth)
	_box(size, Vector3((start + end) * 0.5, (a + b) * 0.5, z), mat, Vector3(0, 0, atan(slope)))


## Seat the repair materials on the bank without moving the interaction.
func _salvage(size: Vector3, at: Vector3, yaw: float, mat: String) -> void:
	var up := Vector3.UP
	if _terrain:
		var dir := to_global(at).normalized()
		at.y = to_local(_terrain.ground(dir)).y - 0.045
		up = (global_basis.inverse() * _terrain.ground_normal(dir)).normalized()
	var facing := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	_box(size, at + up * (size.y * 0.5), mat, facing.get_euler())
	if mat == "rust":
		# Webbing pulled over a steel site chest with a raised lid.
		var lid := Transform3D(facing, at + up * size.y)
		_span.box("paint:arch", Vector3(size.x + 0.03, 0.075, size.z + 0.03), lid, 0.014)
		for side: float in [-1.0, 1.0]:
			var local := Transform3D(facing, at) * KitMesh.xf(Vector3(side * 0.28, size.y * 0.5, 0))
			_span.box("paint:iron", Vector3(0.068, size.y + 0.095, size.z + 0.045), local, 0.012)
			_span.box("paint:collar", Vector3(0.1, 0.04, 0.13), local * KitMesh.xf(Vector3(0, size.y * 0.5 + 0.05, 0)), 0.009)


func _build_ruin(g: Vector2, stubs: Vector2) -> void:
	var hw: float = width * 0.5
	_fallen(stubs.x, 4.38, -0.4, width * 0.8, "concrete")
	_fallen(stubs.y, -3.89, 0.7, width * 0.7, "concrete")
	_fallen(stubs.y, -5.4, hw + 0.02, 0.34, "rust")
	for gx: float in [g.x - 0.6, g.y + 0.6]:
		var top: float = deck_h(gx)
		for k: int in 4:  # a striped barrier across the stub's end
			var z: float = -hw + 0.9 + k * (width - 1.8) / 3.0
			_box(Vector3(0.25, 0.9, 0.25), Vector3(gx, top + 0.45, z), "hazard")
		_box(Vector3(0.18, 0.28, width - 1.2), Vector3(gx, top + 0.75, 0.0), "hazard")
	# Leave room between the blocks and lay the spare steel along the
	# shoulder behind them, clear of the approach to the repair point.
	var rp: Vector3 = repair_anchor.position
	_salvage(Vector3(1.1, 0.8, 1.1), rp + Vector3(-1.4, 0, 0.6), 0.3, "concrete_dark")
	_salvage(Vector3(0.9, 0.6, 0.9), rp + Vector3(-0.1, 0, 1.34), -0.2, "rust")
	_salvage(Vector3(3.6, 0.3, 0.3), rp + Vector3(0.91, 0, -0.88), -0.105, "paint:arch")


## A physical breaker facing the west approach. The interaction point stays
## in front of the cabinet, clear of the shoulder and the travel lanes.
func _controls(animate: bool) -> void:
	var at := repair_anchor.position + Vector3(1.45, 0.0, 0.25)
	if _terrain:
		at.y = to_local(_terrain.ground(to_global(at).normalized())).y
	var kit := KitMesh.Builder.new(73, {
		"enamel": "#228d8b", "brass": "#ed972f", "rim": "#ffedc0", "iron": "#26343b"
	})
	var lit := "trim:#00b651" if fixed else "trim:#ff3900"
	kit.box_on("paint:iron", Vector3(1.48, 0.39, 0.68), Vector3(0, -0.23, 0))
	for side: float in [-1.0, 1.0]:
		kit.box_on("paint:enamel", Vector3(0.21, 0.68, 0.41), Vector3(0.55 * side, 0.13, 0))
		kit.box_on("paint:brass", Vector3(0.24, 0.09, 0.44), Vector3(0.55 * side, 0.22, 0))
		for i: int in 3:
			kit.box_on("paint:iron", Vector3(0.025, 0.04, 0.31), Vector3(side * 0.733, 0.92 + i * 0.1, 0))
		kit.tube("rubber", PackedVector3Array([
			Vector3(0.31 * side, 0.8, 0.18), Vector3(0.31 * side, 0.37, 0.3),
			Vector3(0.1 * side, 0.37, 0.3), Vector3(0.1 * side, 0.81, 0.07)
		]), 0.035, 8, 0.09)
	kit.box_on("paint:enamel", Vector3(1.48, 0.87, 0.56), Vector3(0, 0.7, 0))
	kit.box_on("hazard", Vector3(1.38, 0.09, 0.56), Vector3(0, 0.72, 0.018))
	kit.box_on("paint:brass", Vector3(1.55, 0.085, 0.71), Vector3(0, 1.54, 0.045))
	kit.box_on("paint:rim", Vector3(0.98, 0.59, 0.08), Vector3(-0.17, 0.87, 0.29))
	kit.box_on("rubber", Vector3(0.93, 0.54, 0.06), Vector3(-0.17, 0.895, 0.31))
	# The broken halves light up as one continuous span after the repair.
	for side: float in [-1.0, 1.0]:
		var x := -0.17 + side * 0.29
		kit.rod(lit, Vector3(x, 0.99, 0.38), Vector3(x, 1.18, 0.38), 0.019)
		kit.rod(lit, Vector3(-0.17 + side * 0.4, 1.08, 0.38),
			Vector3(-0.17 + side * (0.0 if fixed else 0.08), 1.08, 0.38), 0.02)
		for i: int in range(0 if fixed else 1, 5):
			var a := 0.2 * i
			var b := a + 0.2
			kit.rod(lit, Vector3(-0.17 + side * a * 0.37, 1.33 - a * a * 0.23, 0.38),
				Vector3(-0.17 + side * b * 0.37, 1.33 - b * b * 0.23, 0.38), 0.018)
	kit.box_on("paint:iron", Vector3(0.25, 0.58, 0.09), Vector3(0.5, 0.87, 0.28))
	kit.cyl("paint:rim", 0.1, 0.08, KitMesh.xf(Vector3(0.5, 1.15, 0.34), Vector3(90, 0, 0)))
	kit.cyl("paint:iron", 0.13, 0.09, KitMesh.xf(Vector3(-0.52, 1.61, 0)))
	kit.cyl(lit, 0.09, 0.16, KitMesh.xf(Vector3(-0.52, 1.69, 0)))
	kit.cyl("paint:iron", 0.096, 0.022, KitMesh.xf(Vector3(-0.52, 1.85, 0)))
	for side: float in [-1.0, 1.0]:
		for height: float in [0.93, 1.39]:
			kit.cyl("paint:rim", 0.018, 0.014, KitMesh.xf(Vector3(-0.17 + side * 0.42, height, 0.37), Vector3(90, 0, 0)), 0, 6)
		kit.rod("paint:iron", Vector3(-0.52 + side * 0.095, 1.69, 0.01), Vector3(-0.52 + side * 0.095, 1.86, 0.01), 0.01)
	var panel := KitMesh.instance(kit)
	panel.name = "Controls"
	panel.position = at
	panel.rotation.y = -PI * 0.5
	_parts.add_child(panel)
	_body(PhysLayers.PROP, Vector3(0.76, 1.64, 1.49), at + Vector3.UP * 0.8)
	var handle := KitMesh.Builder.new(74, kit.palette)
	handle.rod("paint:iron", Vector3.ZERO, Vector3(0, 0, 0.29), 0.037)
	handle.rod("paint:brass", Vector3(-0.13, 0, 0.29), Vector3(0.13, 0, 0.29), 0.062, 12)
	var lever := KitMesh.instance(handle)
	lever.name = "Breaker"
	lever.position = Vector3(0.5, 1.15, 0.41)
	lever.rotation.x = 0.97 if fixed and not animate else -0.97
	panel.add_child(lever)
	if animate:
		lever.create_tween().tween_property(lever, "rotation:x", 0.97, 0.4).set_trans(Tween.TRANS_SINE)


## Lift only the missing road into place. The piers, banks and breaker
## stay put, and a save reload goes directly to the finished span.
func _raise_deck(splice: KitMesh.Builder, span: ArrayMesh) -> void:
	var mesh := splice.commit()
	for i: int in mesh.get_surface_count():
		mesh.surface_set_material(i, span.surface_get_material(span.surface_find_by_name(mesh.surface_get_name(i))))
	var deck := MeshInstance3D.new()
	deck.name = "Splice"
	deck.mesh = mesh
	deck.position.y = -1.45
	_parts.add_child(deck)
	var lamp_id := span.surface_find_by_name("lamp")
	var light := span.surface_get_material(lamp_id).duplicate() as StandardMaterial3D
	span.surface_set_material(lamp_id, light)
	var brightness := light.emission_energy_multiplier
	light.emission_energy_multiplier = 0.0
	var tw := _parts.create_tween()
	tw.tween_property(deck, "position:y", 0.0, 1.35).set_delay(0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(light, "emission_energy_multiplier", brightness, 0.25)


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
