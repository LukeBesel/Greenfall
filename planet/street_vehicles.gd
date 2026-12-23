extends RefCounted
## Parked vehicles share three bodies and one set of wheels across the whole
## town. The street owns the footprints. Repairs only change the visual pose.

const BODY := "paint:#ffffff"
const GLASS := "paint:#0000ff"
const RUBBER := "paint:#18222a"
const STEEL := "paint:#9da5a4"
## Saloon, hatchback and delivery van. Keep the cabin, axles and street's
## collision box in metres so the lamps and tyres retain their shape.
const LENGTH := [3.90, 3.45, 4.25]
const WIDTH := [1.78, 1.78, 1.95]
const HEIGHT := [1.47, 1.47, 2.2]
const AXLE_FRACTION := 0.32
const ARCH_R := 0.385   # the opening over a wheel
const WELL := 0.24      # and how deep it goes
const TYRE := 3
const STRIPPED := 4
const SALOON_WRECK := 5
const STRIPPED_DROP := 0.09
## On Low a vehicle farther than this is drawn from a lighter model, and casts no shadow (the
## sun's shadows on Low end at 35 m). 1 cm of it is under a fifth of a pixel there.
const FAR_M := 42.0
## The same on Medium and High, where it keeps its shadow. Ultra draws every car in full.
const FAR_HIGH_M := 80.0
const FAR_BACK_M := 5.0   # it comes back to the full model this much nearer
const FAR_KIND := 10      # the lighter model of kind k is kind k + FAR_KIND
const FAR_LEAST_M := 0.25 # a trim part shorter than this is left off the lighter model
const FAR_THIN_M := 0.06  # or thinner than this
const FAR_NAMES := ["SaloonsFar", "HatchesFar", "VansFar", "WheelsFar", "BrakesFar"]

var cars: Array[Dictionary] = []
var _batches: Dictionary = {}
var _views: Dictionary = {}     # MultiMesh -> the node that draws it
var _far: Dictionary = {}       # kind -> MultiMesh of the lighter model (Low only)
var _far: Dictionary = {}       # kind -> MultiMesh of the lighter model
var _far_views: Array[MultiMeshInstance3D] = []  # the lighter bodies: their shadows follow the preset
var _is_far := PackedByteArray()  # car -> 1 while it is drawn from the lighter model
var _life: TownLife = null
var _watch: Node = null
var _eye := Vector3(INF, INF, INF)
static var _lite: bool = false  # while a lighter model is being put together
static var _models: Dictionary = {}
# One sky update covers town streets, driveways and outlying fields.
static var _mat: ShaderMaterial


func build(parent: Node3D, radius: float) -> void:
	if cars.is_empty():
		return
	var counts := [0, 0, 0, 4 * cars.size(), 0]
	for car in cars:
		counts[car.kind] += 1
		if car.stripped and car.wreck.basis.y.y > 0.0:
			counts[STRIPPED] += 4
	for i in counts.size():
		if not counts[i]:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _model(i)
		mm.instance_count = counts[i]
		_batches[i] = mm
		var view := MultiMeshInstance3D.new()
		_views[mm] = view
		view.name = ["Saloons", "Hatches", "Vans", "Wheels", "Brakes"][i]
		view.multimesh = mm
		if i == TYRE or i == STRIPPED:
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var r := radius + 4.0
		view.custom_aabb = AABB(Vector3(-r, -1, -r), Vector3(2*r, 4, 2*r))
		view.visibility_range_end = 330.0
		view.visibility_range_end_margin = 20.0
		view.set_meta("no_collide", true)
		parent.add_child(view)
	if far_wanted():
		_build_far(parent)
	show_repairs(null)


static func far_wanted() -> bool:
	return Settings.quality != Settings.Quality.ULTRA


static func far_m() -> float:
	return FAR_M if Settings.quality == Settings.Quality.LOW else FAR_HIGH_M


static func _far_shadow() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Settings.quality == Settings.Quality.LOW else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## The same batches again from the lighter models, empty until a car is far enough off.
func _build_far(parent: Node3D) -> void:
	for i: int in _batches:
		var near: MultiMeshInstance3D = parent.get_node(["Saloons", "Hatches", "Vans", "Wheels", "Brakes"][i])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _model(i + FAR_KIND)
		mm.instance_count = (_batches[i] as MultiMesh).instance_count
		mm.visible_instance_count = 0
		_far[i] = mm
		var view := MultiMeshInstance3D.new()
		_views[mm] = view
		view.name = FAR_NAMES[i]
		view.multimesh = mm
		view.cast_shadow = _far_shadow() if i < TYRE else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i < TYRE:
			_far_views.append(view)
		view.custom_aabb = near.custom_aabb
		view.visibility_range_end = near.visibility_range_end
		view.visibility_range_end_margin = near.visibility_range_end_margin
		view.set_meta("no_collide", true)
		parent.add_child(view)
	_is_far.resize(cars.size())
	_watch = FarWatch.new()
	_watch.name = "VehicleDistance"
	(_watch as FarWatch).parked = weakref(self)
	parent.add_child(_watch)


## Which cars are far from `eye` (in the town's own metres). True when one changed sides.
func sort_far(eye: Vector3, on: bool = true) -> bool:
	var changed: bool = false
	var edge: float = far_m()
	for i: int in mini(cars.size(), _is_far.size()):
		var d: float = eye.distance_to((cars[i].upright as Transform3D).origin)
		var far: int = 1 if on and d > (edge - FAR_BACK_M if _is_far[i] == 1 else edge) else 0
		if far != _is_far[i]:
			_is_far[i] = far
			changed = true
	if changed:
		show_repairs(_life)
	return changed


## The camera moved: sort the cars again (Ultra draws every car in full).
func watch(eye: Vector3) -> void:
	var on: bool = far_wanted()
	if on and eye.distance_squared_to(_eye) < 1.0:
		return
	for view: MultiMeshInstance3D in _far_views:
		if is_instance_valid(view):
			view.cast_shadow = _far_shadow()
	_eye = eye if on else Vector3(INF, INF, INF)
	sort_far(eye, on)


## Tells the cars where the camera is, a few times a second.
class FarWatch extends Node:
	var parked: WeakRef
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t -= delta
		if _t > 0.0:
			return
		_t = 0.3
		var cam: Camera3D = get_viewport().get_camera_3d()
		var p: Object = parked.get_ref()
		var town := get_parent() as Node3D
		if cam and p and town:
			p.call("watch", town.global_transform.affine_inverse() * cam.global_position)


func show_repairs(life: TownLife) -> void:
	_life = life
	if _batches.is_empty():
		return
	var counts := [0, 0, 0, 0, 0]
	var far_counts := [0, 0, 0, 0, 0]
	for n: int in cars.size():
		var car: Dictionary = cars[n]
		var k: int = car.kind
		if n < _is_far.size() and _is_far[n] == 1:
			_show_far(car, life, far_counts)
			continue
		var body: MultiMesh = _batches[k]
		var done := life != null and life.repair_mix(car.key) >= 0.5
		var pose: Transform3D = car.upright if done else car.wreck
		var tint := Color(car.paint, 1.0 if done else 0.0)
		body.set_instance_transform(counts[k], pose)
		body.set_instance_custom_data(counts[k], tint)
		counts[k] += 1
		var stripped: bool = not done and car.stripped
		if stripped and pose.basis.y.y < 0.0:
			continue  # no blocks under an overturned car
		var part := STRIPPED if stripped else TYRE
		var batch: MultiMesh = _batches[part]
		for i in 4:
			batch.set_instance_transform(counts[part], pose * _wheel_pose(k, i))
			batch.set_instance_custom_data(counts[part], tint)
			counts[part] += 1
	for i: int in _batches:
		_show_count(_batches[i], counts[i])
	for i: int in _far:
		_show_count(_far[i], far_counts[i])


## A batch with no cars in it still costs its draws, so it is hidden.
func _show_count(mm: MultiMesh, n: int) -> void:
	mm.visible_instance_count = n
	(_views[mm] as MultiMeshInstance3D).visible = n > 0


## One car in the lighter batches: the same pose, paint and wheels.
func _show_far(car: Dictionary, life: TownLife, counts: Array) -> void:
	var k: int = car.kind
	var done := life != null and life.repair_mix(car.key) >= 0.5
	var pose: Transform3D = car.upright if done else car.wreck
	var tint := Color(car.paint, 1.0 if done else 0.0)
	(_far[k] as MultiMesh).set_instance_transform(counts[k], pose)
	(_far[k] as MultiMesh).set_instance_custom_data(counts[k], tint)
	counts[k] += 1
	var stripped: bool = not done and car.stripped
	if stripped and pose.basis.y.y < 0.0:
		return
	var part := STRIPPED if stripped else TYRE
	for i in 4:
		(_far[part] as MultiMesh).set_instance_transform(counts[part], pose * _wheel_pose(k, i))
		(_far[part] as MultiMesh).set_instance_custom_data(counts[part], tint)
		counts[part] += 1


static func _wheel_pose(k: int, i: int) -> Transform3D:
	var side := -1.0 if i < 2 else 1.0
	var axle := -AXLE_FRACTION if i % 2 == 0 else AXLE_FRACTION
	var pos := Vector3(side * (WIDTH[k] * 0.5 - 0.05), 0.33, axle * LENGTH[k])
	return Transform3D(Basis(Vector3.UP, PI if side < 0 else 0.0), pos)


static func _tyre(b: KitMesh.Builder, pose := Transform3D.IDENTITY) -> void:
	# Only the tread and outboard face are visible under a parked car.
	var axis := pose * KitMesh.xf(Vector3.ZERO, Vector3(0, 0, -90))
	if _lite:  # the tread, the wall and the hub, eight sides round
		b.add(RUBBER, KitMesh.lathe(PackedVector3Array([
			Vector3(0.33, -0.11, 0), Vector3(0.33, 0.047, 0),
			Vector3(0.295, 0.09, 0), Vector3(0.209, 0.09, 0)]), 8), axis)
		b.add(STEEL, KitMesh.lathe(PackedVector3Array([
			Vector3(0.209, 0.09, 0), Vector3(0.17, 0.103, 0), Vector3(0, 0.117, 0)]), 8), axis)
		return
	b.add(RUBBER, KitMesh.lathe(PackedVector3Array([
		Vector3(0, -0.11, 0), Vector3(0.33, -0.11, 0), Vector3(0.33, 0.047, 0),
		Vector3(0.295, 0.09, 0), Vector3(0.209, 0.09, 0)]), 16), axis)
	b.add(STEEL, KitMesh.lathe(PackedVector3Array([
		Vector3(0.209, 0.09, 0), Vector3(0.17, 0.103, 0), Vector3(0.148, 0.088, 0)]), 16), axis)
	b.add(RUBBER, KitMesh.lathe(PackedVector3Array([
		Vector3(0.148, 0.088, 0), Vector3(0.078, 0.088, 0)]), 16), axis)
	b.add(STEEL, KitMesh.lathe(PackedVector3Array([
		Vector3(0.078, 0.088, 0), Vector3(0, 0.117, 0)]), 16), axis)
	# Five tapered faces between the centre and rim. Batch them with the
	# wheel, including when it is baked into a countryside wreck.
	for i in 5:
		var spoke := Basis(Vector3.RIGHT, TAU * i / 5.0)
		var root := pose * (spoke * Vector3(0.104, 0.06, 0.0))
		var edge := pose * (spoke * Vector3(0.102, 0.159, 0.0))
		var inner := pose.basis * spoke.z * 0.029
		var outer := pose.basis * spoke.z * 0.017
		_panel(b, STEEL, root-inner, edge-outer, edge+outer, root+inner)


## Same axle and outward +X as a tyre. The disc clears the arch mask and
## its raised centre stays inside the normal wheel's outboard face.
static func _stripped(b: KitMesh.Builder) -> void:
	var axis := KitMesh.xf(Vector3.ZERO, Vector3(0, 0, -90))
	var sides: int = 6 if _lite else 12
	b.add(STEEL, KitMesh.lathe(PackedVector3Array([
		Vector3(0, 0.012, 0), Vector3(0.167, 0.012, 0), Vector3(0.167, 0.081, 0),
		Vector3(0.094, 0.081, 0)]), sides), axis)
	b.add("paint:#594339", KitMesh.lathe(PackedVector3Array([
		Vector3(0.094, 0.081, 0), Vector3(0.075, 0.097, 0), Vector3(0.042, 0.097, 0)]), sides), axis)
	b.add(STEEL, KitMesh.lathe(PackedVector3Array([
		Vector3(0.042, 0.097, 0), Vector3(0, 0.115, 0)]), sides), axis)
	# Low hollow concrete block tucked under the sill beside the hub.
	var foot := Vector3(-0.14, STRIPPED_DROP - 0.33, 0.36)
	_trim(b, "paint:#958879", Vector3(0.29, 0.30 - STRIPPED_DROP, 0.34), foot)
	for z: float in [-0.076, 0.076]:
		_trim(b, RUBBER, Vector3(0.01, 0.10, 0.106), foot + Vector3(0.145, 0.055, z))


static func _model(kind: int) -> ArrayMesh:
	if _models.has(kind):
		return _models[kind]
	if kind >= FAR_KIND:
		_lite = true
		var far := _build_model(kind - FAR_KIND)
		_lite = false
		_models[kind] = far
		return far
	var mesh := _build_model(kind)
	_models[kind] = mesh
	return mesh


static func _build_model(kind: int) -> ArrayMesh:
	var b := KitMesh.Builder.new(85 + kind, {}, "restored")
	if kind == TYRE:
		_tyre(b)
	elif kind == STRIPPED:
		_stripped(b)
	elif kind == SALOON_WRECK:
		# Field and driveway wrecks never change pose. Batch the four
		# wheels with their saloon so each car needs just one instance.
		_body(b, 0)
		for i in 4:
			_tyre(b, _wheel_pose(0, i))
	else:
		_body(b, kind)
	var mesh := b.commit()
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://art/shaders/parked_vehicles.gdshader")
		_mat.set_shader_parameter("wear_map", AssetLib.tex("rusty_metal_02", "diff"))
	mesh.surface_set_material(0, _mat)
	return mesh


## Shared vertices at the belt line and roof keep the front and side glass
## seated in their frames even on the steep roof of the delivery van.
static func _panel(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, d: Vector3, e: Vector3) -> void:
	var n := (c - a).cross(e - a).normalized()
	var mask := Color(0, 1, 0.5)
	b.add(key, [PackedVector3Array([a, c, d, e]), PackedVector3Array([n, n, n, n]),
		PackedColorArray([mask, mask, mask, mask]), PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]),
		PackedInt32Array([0, 2, 1, 0, 3, 2])])


## Unlike the rounded shell, even a hundred cars' worth of trim needs
## just twelve triangles per part. Reuse the same primitive across styles.
static var _unit: Array = []


static func _trim(b: KitMesh.Builder, key: String, size: Vector3, pos: Vector3, basis := Basis.IDENTITY) -> void:
	if _lite and too_small(size):
		b.rng.randf()  # the parts after it keep the wear they have on the full model
		return
	_plain(b, key, size, pos, basis)


## A bumper or a mirror: rounded on the full model, a plain box on the lighter one (the rounding is
## 3 to 4 cm).
static func _block(b: KitMesh.Builder, key: String, size: Vector3, pos: Vector3, bevel: float) -> void:
	if _lite:
		_plain(b, key, size, pos)
	else:
		b.box_on(key, size, pos, Vector3.ZERO, bevel)


static func _plain(b: KitMesh.Builder, key: String, size: Vector3, pos: Vector3, basis := Basis.IDENTITY) -> void:
	if _unit.is_empty():
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		var arrays := box.get_mesh_arrays()
		var masks := PackedColorArray()
		masks.resize(arrays[Mesh.ARRAY_VERTEX].size())
		masks.fill(Color(0, 1, 0.5))
		# The lamp shader uses the full face, independent of BoxMesh atlas layout.
		var face := PackedVector2Array()
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			face.append(Vector2(v.x + 0.5, v.y + 0.5))
		_unit = [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], masks, face, arrays[Mesh.ARRAY_INDEX]]
	b.add(key, _unit, Transform3D(basis * Basis.from_scale(size), pos + basis.y * (size.y * 0.5)))


## A trim part the lighter model leaves off: under a pixel wide, or a few pixels long, from FAR_M.
static func too_small(size: Vector3) -> bool:
	var longest: float = maxf(size.x, maxf(size.y, size.z))
	var middle: float = size.x + size.y + size.z - longest - minf(size.x, minf(size.y, size.z))
	return longest < FAR_LEAST_M or middle < FAR_THIN_M


static func _strip(b: KitMesh.Builder, key: String, a: Vector3, end: Vector3, width: float) -> void:
	_trim(b, key, Vector3(width, a.distance_to(end), width), a, KitMesh.look_y(a, end - a).basis)


## Stamped steel in place of the cargo windows. The shallow return catches
## light along the opening without drawing dark lines across the paint.
static func _pressing(b: KitMesh.Builder, a: Vector3, c: Vector3, d: Vector3, e: Vector3) -> void:
	if _lite:  # the flat panel: the 3 cm step of the pressing does not show from afar
		_panel(b, BODY, a, c, d, e)
		for i in 8:
			b.rng.randf()
		return
	var across := (c - a).normalized()
	var up := (d + e - a - c).normalized()
	var inward := up.cross(across)
	var rim := [a, c, d, e]
	for depth: float in [0.0, 0.032]:
		var x := across * (0.09 if depth == 0.0 else 0.045)
		var y := up * (0.12 if depth == 0.0 else 0.045)
		var offset := inward * depth
		var inset := [rim[0]+x+y+offset, rim[1]-x+y+offset, rim[2]-x-y+offset, rim[3]+x-y+offset]
		for i in 4:
			var j := (i + 1) % 4
			_panel(b, BODY, rim[i], rim[j], inset[j], inset[i])
		rim = inset
	_panel(b, BODY, rim[0], rim[1], rim[2], rim[3])


## A rolled wreck exposes the pressed floor and the suspension rails.
## Keep the entire assembly inside the sills, including on the short hatch.
static func _underbody(b: KitMesh.Builder, w: float, l: float, axle: float) -> void:
	const SHIELD := "paint:#424a4e"
	const RAIL := "paint:#30383c"
	_trim(b, RAIL, Vector3(2*w-0.30, 0.05, 2*l-0.38), Vector3(0, 0.264, 0))
	_trim(b, SHIELD, Vector3(1.02, 0.052, 2*axle-0.32), Vector3(0, 0.218, 0))
	for side: float in [-1.0, 1.0]:
		_trim(b, RUBBER, Vector3(0.105, 0.07, 2*axle+0.30), Vector3(side*(w-0.26), 0.20, 0))
		_trim(b, RUBBER, Vector3(2*w-0.12, 0.09, 0.17), Vector3(0, 0.174, side*axle))
		_trim(b, SHIELD, Vector3(0.46, 0.055, 0.33), Vector3(0, 0.16, side*axle))
		for rib: int in 2:
			_trim(b, RAIL, Vector3(0.81, 0.021, 0.046), Vector3(0, 0.202, side*axle*(0.25+0.32*rib)))


## Turns a lathed part's faces and normals to look along `to`, or inwards to its own axis (ZERO).
static func _facing(prim: Array, to: Vector3) -> Array:
	var v: PackedVector3Array = prim[0]
	var n := PackedVector3Array()
	for p: Vector3 in v:
		n.append(to if to != Vector3.ZERO else -Vector3(p.x, 0, p.z).normalized())
	var idx := PackedInt32Array()
	var src: PackedInt32Array = prim[4]
	for t: int in range(0, src.size(), 3):
		KitMesh._emit_tri(idx, src[t], src[t+1], src[t+2], v[src[t]], v[src[t+1]], v[src[t+2]], n[src[t]])
	return [v, n, prim[2], prim[3], idx]


## A flat plate a little proud of the pane or panel behind it, facing `out`.
static func _plate(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, d: Vector3, e: Vector3, out: Vector3, proud: float) -> void:
	var n: Vector3 = (c - a).cross(e - a).normalized()
	var lift: Vector3 = n * proud * (1.0 if n.dot(out) > 0.0 else -1.0)
	if n.dot(out) > 0.0:
		_panel(b, key, a + lift, c + lift, d + lift, e + lift)
	else:
		_panel(b, key, c + lift, a + lift, e + lift, d + lift)


## A corner pillar of the cabin from belt to roof: one face over the side glass, one over the front
## or rear glass, wider at the belt. `along` runs into the side pane, `inward` into the end pane.
static func _pillar(b: KitMesh.Builder, foot: Vector3, head: Vector3, along: Vector3, inward: Vector3, side_w: float, end_w: float) -> void:
	var over := Vector3(0, 0, 0.008) * -signf(along.z)
	var out := Vector3(0.008, 0, 0) * -signf(inward.x)
	var lo: Vector3 = foot + over + out
	var hi: Vector3 = head + over + out
	_plate(b, BODY, lo, lo + along * side_w * 1.5, hi + along * side_w, hi, -inward, 0.002)
	_plate(b, BODY, lo, lo + inward * end_w * 1.2, hi + inward * end_w, hi, -along, 0.002)


## The bonnet's height at z: level at the windscreen, falling faster towards the nose.
static func _bonnet(h: float, dip: float, front: float, l: float, z: float) -> float:
	return h - dip * pow(clampf((z - front) / (l - front), 0.0, 1.0), 1.6)


## The roof skin: crowned across and along, rolled down at the edges, with a gutter down each side.
static func _roof(b: KitMesh.Builder, half: float, z0: float, z1: float, low: float, high: float) -> void:
	var fs: Array[float] = [-1.0, -0.72, 0.0, 0.72, 1.0]
	if not _lite:
		fs = [-1.0, -0.975, -0.9, -0.6, 0.0, 0.6, 0.9, 0.975, 1.0]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var mid: float = (z0 + z1) * 0.5
	var span: float = (z1 - z0) * 0.5
	var y := func(fx: float, fz: float) -> float:
		var x4: float = fx * fx * 0.022 + pow(absf(fx), 24.0) * 0.036
		var z4: float = fz * fz * 0.016 + pow(absf(fz), 24.0) * 0.036
		return maxf(high - x4 - z4, low)
	for fz: float in fs:
		for fx: float in fs:
			v.append(Vector3(fx * half, y.call(fx, fz), mid + fz * span))
			var slope := Vector3(signf(fx) * (absf(fx) * 0.05 + pow(absf(fx), 20.0) * 1.1), 1.0,
				signf(fz) * (absf(fz) * 0.03 + pow(absf(fz), 20.0) * 1.1))
			n.append(slope.normalized())
			c.append(Color(clampf(maxf(absf(fx), absf(fz)) * 4.0 - 3.0, 0.0, 1.0), 1, 0.5))
			uv.append(Vector2.ZERO)
	var w: int = fs.size()
	for i: int in w - 1:
		for j: int in w - 1:
			var q: int = i * w + j
			KitMesh._emit_tri(idx, q, q + 1, q + w + 1, v[q], v[q + 1], v[q + w + 1], Vector3.UP)
			KitMesh._emit_tri(idx, q, q + w + 1, q + w, v[q], v[q + w + 1], v[q + w], Vector3.UP)
	b.add(BODY, [v, n, c, uv, idx])
	# The edge below the skin, down into the frames.
	for sx: float in [-1.0, 1.0]:
		_trim(b, BODY, Vector3(0.03, high - low - 0.056, z1 - z0 - 0.02), Vector3(sx * (half - 0.018), low - 0.012, mid))
		_trim(b, RUBBER, Vector3(0.012, 0.014, z1 - z0 - 0.06), Vector3(sx * (half + 0.001), low + 0.004, mid))
	for z: float in [z0 + 0.018, z1 - 0.018]:
		_trim(b, BODY, Vector3(2.0 * half - 0.02, high - low - 0.056, 0.03), Vector3(0, low - 0.012, z))


## The pressed lower body as one skin: a bonnet that falls to the nose, a boot lid, sides that curve
## in at the sill and the shoulder, corners that turn in plan, and real openings over the wheels.
static func _shell(b: KitMesh.Builder, k: int, w: float, l: float, h: float, front: float, back: float, axle: float) -> void:
	var dip: float = [0.15, 0.13, 0.20][k]
	var sag: float = [0.045, 0.01, 0.0][k]
	var zs: Array[float] = []
	var near: Array = [0.0, 0.03, 0.11, 0.26] if not _lite else [0.0, 0.11]
	for e: float in near:
		zs.append_array([l - e, -l + e])
	var steps: Array = [0.0, 0.13, 0.24, 0.32, 0.37, ARCH_R] if not _lite else [0.0, 0.24, ARCH_R]
	for a: float in [-axle, axle]:
		for e: float in steps:
			for q: float in ([e] if e == 0.0 else [e, -e]):
				if absf(a + q) < l - 0.02:
					zs.append(a + q)
	zs.append_array([front, 0.0])
	if k == 0:
		zs.append(back)
	zs.sort()
	var rows: int = 7
	var pts: Array[PackedVector3Array] = []
	for z: float in zs:
		var ahead: float = clampf((z - front) / (l - front), 0.0, 1.0)
		var behind: float = clampf((back - z) / maxf(back + l, 0.01), 0.0, 1.0)
		var top: float = _bonnet(h, dip, front, l, z) - sag * behind * behind
		var turn: float = clampf((z - (l - 0.34)) / 0.34, 0.0, 1.0)
		var tuck: float = clampf((-l + 0.14 - z) / 0.14, 0.0, 1.0)
		var half: float = w - 0.085 * turn * turn - 0.03 * tuck * tuck
		var edge: float = 1.0 if absf(absf(z) - l) < 0.001 else 0.0
		top -= 0.035 * edge
		half -= 0.02 * edge
		var low: float = 0.30
		var d: float = minf(absf(z - axle), absf(z + axle))
		if d < ARCH_R:
			low = maxf(low, 0.33 + sqrt(ARCH_R * ARCH_R - d * d))
		var open: bool = low > 0.301
		var line := PackedVector3Array()
		line.append(Vector3(half - (0.0 if open else 0.035), low, z))
		line.append(Vector3(half, maxf(low + 0.004, 0.42), z))
		line.append(Vector3(half + 0.006, maxf(low + 0.012, h - 0.30), z))
		line.append(Vector3(half - 0.004, maxf(low + 0.03, top - 0.13), z))
		line.append(Vector3(half - 0.022, top - 0.042, z))
		line.append(Vector3(half - 0.062, top - 0.004, z))
		line.append(Vector3(half * 0.5, top + 0.012 * ahead, z))
		pts.append(line)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var count: int = rows * 2
	var at := func(i: int, j: int) -> Vector3:
		var p: Vector3 = pts[i][j if j < rows else count - 1 - j]
		return p if j < rows else Vector3(-p.x, p.y, p.z)
	for i: int in zs.size():
		for j: int in count:
			var along: Vector3 = at.call(mini(i + 1, zs.size() - 1), j) - at.call(maxi(i - 1, 0), j)
			# The openings bend the side's lowest rows: take the run along the body from its axis there.
			if j < 3 or j > count - 4:
				along = Vector3(along.x, 0.0, along.z)
			var over: Vector3 = at.call(i, mini(j + 1, count - 1)) - at.call(i, maxi(j - 1, 0))
			v.append(at.call(i, j))
			n.append(along.cross(over).normalized() * -1.0)
			var r: int = mini(j, count - 1 - j)
			c.append(Color(1.0 if r == 4 or r == 5 else 0.0, 1.0, 0.5))
			uv.append(Vector2.ZERO)
	for i: int in v.size():  # out of the body, whichever way the rows ran
		var from := Vector3(0.0, h * 0.5, v[i].z)
		if n[i].dot(v[i] - from) < 0.0:
			n[i] = -n[i]
	for i: int in zs.size() - 1:
		for j: int in count - 1:
			var q: int = i * count + j
			var nn: Vector3 = n[q] + n[q + count + 1]
			KitMesh._emit_tri(idx, q, q + 1, q + count + 1, v[q], v[q + 1], v[q + count + 1], nn)
			KitMesh._emit_tri(idx, q, q + count + 1, q + count, v[q], v[q + count + 1], v[q + count], nn)
	# The nose and tail panels between the two sides.
	for i: int in [0, zs.size() - 1]:
		var face := Vector3(0, 0, signf(zs[i]))
		var base: int = v.size()
		for j: int in count:
			v.append(at.call(i, j))
			n.append(face)
			c.append(Color(0, 1, 0.5))
			uv.append(Vector2.ZERO)
		for j: int in rows - 1:
			var a: int = base + j
			var o: int = base + count - 1 - j
			KitMesh._emit_tri(idx, a, a + 1, o - 1, v[a], v[a + 1], v[o - 1], face)
			KitMesh._emit_tri(idx, a, o - 1, o, v[a], v[o - 1], v[o], face)
	b.add(BODY, [v, n, c, uv, idx])


static func _body(b: KitMesh.Builder, k: int) -> void:
	var van := k == 2
	var w: float = WIDTH[k] * 0.5
	var l: float = LENGTH[k] * 0.5
	var h := 1.20 if van else 0.92
	var top: float = HEIGHT[k] - 0.06
	# Leave a boot on the saloon and a short deck below the hatch.
	# The van's cargo doors and roof end at the same upright rear edge.
	var front: float = l - [0.76, 0.64, 0.52][k]
	var back: float = -l + [0.60, 0.17, 0.10][k]
	var nose: float = front - [0.66, 0.61, 0.41][k]
	var tail: float = back + [0.51, 0.31, 0.0][k]
	var belt := w - 0.068
	var roof := w - (0.10 if van else 0.17)
	var axle: float = LENGTH[k] * AXLE_FRACTION
	# The wheel well behind the opening: its barrel (facing the tyre) and back plate, then the
	# rolled lip round the opening.
	var arch_n: int = 6 if _lite else 12
	var well := KitMesh.lathe(PackedVector3Array([
		Vector3(0, -WELL, 0), Vector3(ARCH_R + 0.01, -WELL, 0)]), arch_n, 180.0)
	well = _facing(well, Vector3.UP)
	var barrel := _facing(KitMesh.lathe(PackedVector3Array([
		Vector3(ARCH_R + 0.01, -WELL, 0), Vector3(ARCH_R + 0.01, -0.01, 0)]), arch_n, 180.0), Vector3.ZERO)
	var lip := KitMesh.lathe(PackedVector3Array([
		Vector3(ARCH_R + 0.045, -0.012, 0), Vector3(ARCH_R + 0.034, 0.014, 0),
		Vector3(ARCH_R + 0.006, 0.016, 0), Vector3(ARCH_R - 0.004, -0.02, 0)]), arch_n, 180.0)
	_underbody(b, w, l, axle)
	# A tighter shoulder seats the van's upright cargo panels on the lower shell.
	var dip: float = [0.15, 0.13, 0.20][k]
	_shell(b, k, w, l, h, front, back, axle)
	_roof(b, roof + 0.0475, tail - 0.0475, nose + 0.0475, top - 0.036, HEIGHT[k])
	_panel(b, GLASS, Vector3(-belt,h,front), Vector3(belt,h,front), Vector3(roof,top,nose), Vector3(-roof,top,nose))
	if van:
		# The rear door split follows the step at the waist down to the bumper.
		_pressing(b, Vector3(belt,h,back), Vector3(0,h,back), Vector3(0,top,tail), Vector3(roof,top,tail))
		_pressing(b, Vector3(0,h,back), Vector3(-belt,h,back), Vector3(-roof,top,tail), Vector3(0,top,tail))
		_trim(b, RUBBER, Vector3(0.022, top-h-0.04, 0.024), Vector3(0, h, back))
		_trim(b, RUBBER, Vector3(0.022, h-0.54, 0.13), Vector3(0, 0.55, -l+0.05))
		_trim(b, RUBBER, Vector3(0.23, 0.077, 0.042), Vector3(0.18, h-0.25, -l))
		_trim(b, STEEL, Vector3(0.16, 0.032, 0.036), Vector3(0.18, h-0.22, -l-0.02))
	else:
		_panel(b, GLASS, Vector3(belt,h,back), Vector3(-belt,h,back), Vector3(-roof,top,tail), Vector3(roof,top,tail))
		if k == 0:
			# Recessed grip and bright lip between the saloon's tail lights.
			_trim(b, RUBBER, Vector3(0.28, 0.052, 0.022), Vector3(0, h-0.19, -l))
			_trim(b, STEEL, Vector3(0.79, 0.028, 0.04), Vector3(0, h-0.14, -l))
	for sign_x: float in [-1.0, 1.0]:
		var a := Vector3(sign_x*belt, h, front)
		var c := Vector3(sign_x*belt, h, back)
		var d := Vector3(sign_x*roof, top, tail)
		var e := Vector3(sign_x*roof, top, nose)
		var pillar := 0.29 if van else -0.16
		var lo := Vector3(a.x, h, pillar)
		var hi := Vector3(e.x, top, pillar)
		if sign_x > 0:
			_panel(b, GLASS, a, lo, hi, e)
			if van:
				_pressing(b, lo, c, d, hi)
			else:
				_panel(b, GLASS, lo, c, d, hi)
		else:
			_panel(b, GLASS, lo, a, e, hi)
			if van:
				_pressing(b, c, lo, hi, d)
			else:
				_panel(b, GLASS, c, lo, hi, d)
		_pillar(b, a, e, Vector3(0, 0, -1), Vector3(-sign_x, 0, 0), 0.062, 0.05)
		_pillar(b, c, d, Vector3(0, 0, 1), Vector3(-sign_x, 0, 0), 0.075 if van else 0.12, 0.05)
		_plate(b, BODY if van else RUBBER, lo + Vector3(0, 0, 0.034), lo - Vector3(0, 0, 0.034),
			hi - Vector3(0, 0, 0.034), hi + Vector3(0, 0, 0.034), Vector3(sign_x, 0, 0), 0.009)
		_strip(b, STEEL, a, lo if van else c, 0.044)
		var x := sign_x * w
		_trim(b, RUBBER, Vector3(0.018, h-0.52, 0.019), Vector3(x, 0.43, pillar))
		_trim(b, STEEL, Vector3(0.045, 0.04, 0.19), Vector3(x, h-0.18, pillar+0.19))
		if k == 0:
			# The longer saloon has a second pair of doors ahead of the axle.
			_trim(b, STEEL, Vector3(0.045, 0.04, 0.19), Vector3(x, h-0.18, -axle+0.32))
			_trim(b, RUBBER, Vector3(0.018, h-0.68, 0.018), Vector3(x, 0.68, -axle+0.15))
			_strip(b, RUBBER, Vector3(x*0.77,h,back), Vector3(x*0.77,h,-l+0.125), 0.017)
		_block(b, RUBBER, Vector3(0.145, 0.095, 0.17), Vector3(x-0.03*sign_x, h, front-0.18), 0.032)
		# Break the sill at the wheel wells. Even a stripped wreck keeps
		# the two openings in the side panel when the tyres are gone.
		var side := Basis(Vector3.BACK * sign_x, Vector3.RIGHT * sign_x, Vector3.UP)
		for z: float in [-axle, axle]:
			var hub := Transform3D(side, Vector3(x, 0.33, z))
			b.add(RUBBER, well, hub)
			b.add(RUBBER, barrel, hub)
			b.add(BODY, lip, hub)
		_trim(b, STEEL, Vector3(0.026, 0.043, 2*axle-0.72), Vector3(x, 0.42, 0))
		if van:
			var hinge_x := sign_x * (belt - 0.115)
			_trim(b, STEEL, Vector3(0.112, 0.088, 0.05), Vector3(hinge_x, h+0.60, back))
			_trim(b, STEEL, Vector3(0.112, 0.088, 0.05), Vector3(hinge_x, 0.65, -l))
			_trim(b, "paint:#e6a33e", Vector3(0.025, 0.115, 2*l-0.25), Vector3(x, 0.84, 0))
			_trim(b, STEEL, Vector3(0.048, 0.04, l-0.6), Vector3(x, 1.03, -l*0.5))
			_trim(b, RUBBER, Vector3(0.04, 0.06, 0.21), Vector3(x, 1.02, pillar-0.21))
		else:
			# The bonnet's shut line, along its curve.
			for q: int in 1 if _lite else 4:
				var z0: float = lerpf(front, l - 0.07, q / (1.0 if _lite else 4.0))
				var z1: float = lerpf(front, l - 0.07, (q + 1) / (1.0 if _lite else 4.0))
				_strip(b, RUBBER, Vector3(x*0.76, _bonnet(h, dip, front, l, z0) - 0.004, z0),
					Vector3(x*0.76, _bonnet(h, dip, front, l, z1) - 0.004, z1), 0.014)
		# A recessed belt moulding below the glass and a narrow door
		# shut line ahead of the handles break up the flat side pressings.
		_trim(b, RUBBER, Vector3(0.014, 0.028, front-back), Vector3(x, h-0.14, (front+back)*0.5))
		_trim(b, RUBBER, Vector3(0.011, h-0.76, 0.016), Vector3(x, 0.62, front-0.31))
		var foot := Vector3(sign_x*belt*0.42, h, front)
		_strip(b, RUBBER, foot, foot + Vector3(0.47, (top-h)*0.12, (nose-front)*0.12), 0.024)
		for z: float in [-l, l]:
			var lamp := Vector3(x*0.69, h-0.225 - (dip*0.72 if z > 0.0 else 0.0), z)
			_trim(b, RUBBER, Vector3(0.4, 0.165, 0.06), lamp)
			_trim(b, "paint:#e9e4c8" if z > 0 else "paint:#b83829", Vector3(0.345, 0.12, 0.08), lamp + Vector3.UP*0.022)
			_trim(b, "paint:#ef9029", Vector3(0.08, 0.12, 0.085), lamp + Vector3(sign_x*0.126,0.022,0))
	for z: float in [-l, l]:
		_block(b, RUBBER, Vector3(2*w-0.035, 0.14, 0.135), Vector3(0, 0.38, z), 0.044)
		# The bumper turns the corner and runs back to the wheel opening.
		for sign_x: float in [-1.0, 1.0]:
			_trim(b, RUBBER, Vector3(0.06, 0.13, 0.27), Vector3(sign_x*(w-0.022), 0.385, z - signf(z)*0.19))
		_trim(b, STEEL, Vector3(2*w-0.16, 0.022, 0.146), Vector3(0, 0.468, z))
		_trim(b, RUBBER, Vector3(0.46, 0.143, 0.152), Vector3(0, 0.404, z))
		_trim(b, "paint:#d5c697", Vector3(0.42, 0.112, 0.16), Vector3(0, 0.42, z))
	var grille: float = h - 0.225 - dip*0.72
	_trim(b, RUBBER, Vector3(w*1.12, 0.165, 0.038), Vector3(0, grille, l))
	_trim(b, STEEL, Vector3(w*1.12, 0.014, 0.05), Vector3(0, grille + 0.156, l))
	for j in 4:
		_trim(b, STEEL, Vector3(w*1.08, 0.012, 0.03), Vector3(0, grille + 0.024 + j*0.034, l + 0.012))
	_trim(b, STEEL, Vector3(0.09, 0.05, 0.034), Vector3(0, grille + 0.06, l + 0.018))
