class_name TrashPileView
extends Node3D
## Draws the trash piles of the near cells (TrashPiles): a dark packed core, padding pieces in the
## same models as the junk itself, a stain on the ground, a soft collider and a few flies. The
## pieces Lumi takes are the hex's own (SphereJunkView); this follows them down as they go.

const FLIES: int = 2
const FLIES_M: float = 13.0
const STAIN_M: float = 34.0
const FILL_BY_QUALITY: Array[float] = [0.5, 0.75, 1.0, 1.2]
const CORE_K: float = 0.8            # the core's size inside the heap
const SOLID_K := Vector2(0.66, 0.72) # the collider's share of radius and height: Lumi wades into the foot
const SLUMP_AT: Array[float] = [0.7, 0.4]  # a big heap visibly settles as it passes these shares
const DIG_M: float = 0.036           # how far a tipped drum or tyre may reach under the ground (the shader sinks it 12 mm more)
const WRECK_REACH: float = 1.05      # a car's far corners, as a share of the heap's radius
const RARE_APART_M: float = 250.0    # between two of a rare look (the yellow hatchback)
const SOLID_MIN_M: float = 0.65      # lower heaps have no collider


class Shown:
	var pile: TrashPiles.Pile
	var root: Node3D
	var body: StaticBody3D
	var stain: Decal
	var core: int = -1
	var near: bool = true
	var drawn_left: float = -1.0
	var fill: Array[Fill] = []


class Fill:
	var handle: int = -1
	var model: String
	var look: String
	var at: Vector2     # share of the radius
	var deep: float     # share of the surface height it sits at
	var gone_at: float  # hidden once less than this share is left
	var turn: Basis
	var lift: float
	var feet: PackedVector3Array  # its outermost points (JunkLooks.feet)
	var tilt: Basis               # the pose `low` was measured in
	var place: Transform3D        # where a wreck stands (world): it does not sink with the heap
	var wreck: bool = false
	var low: float = INF          # its lowest point in that pose, from the pivot


var field: SphereField
var quality: int = 2
var _pool := InstancePool.new()
var _cells: Dictionary = {}  # cell -> Array[Shown]
var _flies: Array[CPUParticles3D] = []
var _wrecks: Dictionary = {}  # TrashPiles.Pile -> the look of its car
var _look_t: float = 0.0
static var _stain_albedo: Texture2D
static var _stain_orm: Texture2D


func setup(p_field: SphereField, p_quality: int) -> void:
	field = p_field
	quality = p_quality
	_pool.name = "Fill"
	add_child(_pool)


func show_cell(cell: int, near: bool) -> void:
	if _cells.has(cell):
		return
	var list: Array[Shown] = []
	for p: TrashPiles.Pile in field.piles_of(cell):
		if p.left > 0.0:
			list.append(_build(p, near))
	if not list.is_empty():
		_cells[cell] = list


func drop_cell(cell: int) -> void:
	for s: Shown in _cells.get(cell, []):
		_erase(s)
	_cells.erase(cell)


## Pieces left or came: the heaps of the cell stand as high as what is left of them.
func refresh(cell: int) -> void:
	if not _cells.has(cell):
		return
	var standing: Array[TrashPiles.Pile] = field.piles_of(cell)
	var keep: Array[Shown] = []
	for s: Shown in _cells[cell]:
		if s.pile.left > 0.0 and standing.has(s.pile):
			var was: float = s.drawn_left
			_stand(s)
			for at: float in SLUMP_AT:
				if was > at and s.pile.left <= at and s.pile.shape.w > 1.2:
					_slump(s)
			keep.append(s)
		else:
			_slump(s)
			_erase(s)
	_cells[cell] = keep


## The cell crossed into or out of the band drawn in full detail.
func set_near(cell: int, near: bool) -> void:
	for s: Shown in _cells.get(cell, []):
		if s.near == near:
			continue
		s.near = near
		for f: Fill in s.fill:
			if f.handle >= 0:
				_pool.drop(f.handle)
				f.handle = -1
		s.drawn_left = -1.0
		_stand(s)


func count() -> int:
	var n: int = 0
	for cell: int in _cells:
		n += (_cells[cell] as Array).size()
	return n


func fill_count() -> int:
	return _pool.live()


func _build(p: TrashPiles.Pile, near: bool) -> Shown:
	var s := Shown.new()
	s.pile = p
	s.near = near
	s.root = Node3D.new()
	s.root.name = "Pile%d" % p.id
	add_child(s.root)
	s.root.global_transform = field.pile_transform(p.cell, p.shape)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([field.seed_value, p.cell, p.shape, 77])
	var table: Array = p.spec()["fill"]
	var sum: float = 0.0
	for e: Array in table:
		sum += float(e[1])
	var small: bool = field.small_only.has(p.cell)
	var n: int = int(PI * p.shape.z * p.shape.z * float(p.size_spec()["fill"]) * FILL_BY_QUALITY[quality])
	for k: int in n:
		var pick: float = rng.randf() * sum
		var e: Array = table[0]
		for row: Array in table:
			pick -= float(row[1])
			if pick < 0.0:
				e = row
				break
		var f := Fill.new()
		f.model = e[0]
		if not AssetLib.has_mesh(f.model):
			continue
		f.look = JunkLooks.pick(f.model, hash([p.cell, p.id, k]))
		var room: float = float(JunkLooks.spec(f.look).get("room", 0.0))
		if p.shape.z < room:  # a washing machine or a trolley would hide a small heap
			f.look = JunkLooks.pick_small(f.model, hash([p.cell, p.id, k]))
			room = 0.0
		var out: float = sqrt((k + 0.5) / n)
		f.at = Vector2.from_angle(k * 2.39996 + rng.randf_range(-0.35, 0.35)) * out * 0.95
		f.deep = rng.randf_range(0.62, 0.98)
		f.gone_at = clampf(lerpf(0.5, 0.05, out) + rng.randf_range(-0.1, 0.4), 0.02, 0.92)
		var size: float = float(e[2]) * rng.randf_range(0.88, 1.12) * (minf(1.0, 1.0 / float(e[2])) if small else 1.0)
		if room > 0.0:
			size = clampf(size, 0.95, 1.05)  # large junk stays its true size
		var lie: bool = rng.randf() < 0.45 and f.model != "trashbag" and not JunkLooks.is_flat(f.look)
		var yaw: float = rng.randf() * TAU
		if lie and bool(JunkLooks.spec(f.look).get("split", false)):
			yaw = PI * 0.5 - f.at.angle() + (yaw / TAU - 0.5) * 1.2  # the split faces out of the heap
		f.turn = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, (PI * 0.5 if lie else 0.0) + rng.randf_range(-0.35, 0.35)) * Basis(Vector3.BACK, rng.randf_range(-0.35, 0.35))
		f.turn = f.turn.scaled(Vector3.ONE * size)
		f.lift = -AssetLib.model_aabb(f.model).position.y * size * (0.0 if lie else 1.0)
		f.feet = JunkLooks.feet(f.model, f.look)
		s.fill.append(f)
	if p.shape.w >= SOLID_MIN_M:
		s.body = MoundColliders.make(s.root, Vector4(0, 0, p.shape.z, p.shape.w))
	_add_wreck(s)
	s.stain = _stain(p, rng)
	s.stain.visible = not DevHooks.has("no-stain")
	s.root.add_child(s.stain)
	s.core = _pool.add(_pool.group("core", _core_mesh), Transform3D())
	_stand(s)
	return s


## A heap settling, or its last bit going: dust round its foot and a soft shift.
func _slump(s: Shown) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var at: Vector3 = s.root.global_position
	if cam == null or cam.global_position.distance_to(at) > STAIN_M:
		return
	var size: float = clampf(s.pile.shape.w / 3.0, 0.0, 1.0)
	Audio.pile_slump(size, at)
	var f: Basis = s.root.global_basis
	for k: int in 2 + int(size * 4.0):
		var side: Vector2 = Vector2.from_angle(k * 2.4) * s.pile.shape.z * 0.7
		Vfx.burst("dust", at + f.x * side.x + f.z * side.y + f.y * 0.15, Color(0.42, 0.38, 0.32, 0.45), 0.4 + size * 0.5)


func _erase(s: Shown) -> void:
	for f: Fill in s.fill:
		if f.handle >= 0:
			_pool.drop(f.handle)
	_pool.drop(s.core)
	s.root.queue_free()


## A car lengthwise at the foot of a wide heap, solid, inside the ground the heap keeps free. It
## stays put until the heap is gone.
func _add_wreck(s: Shown) -> void:
	var p: TrashPiles.Pile = s.pile
	var w: Dictionary = p.spec().get("wreck", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([field.seed_value, p.cell, p.shape, 78])
	if w.is_empty() or p.shape.z < float(w["room"]) or field.small_only.has(p.cell) or rng.randf() >= float(w["share"]):
		return
	var f := Fill.new()
	f.model = w["model"]
	if not AssetLib.has_mesh(f.model):
		return
	f.look = _wreck_look(p, f.model)
	var box: AABB = JunkLooks.look_aabb(f.look, f.model)
	var half: Vector3 = box.size * 0.5
	var away: float = sqrt(maxf(0.0, pow(p.shape.z * WRECK_REACH, 2.0) - half.z * half.z)) - half.x
	var angle: float = rng.randf() * TAU
	var turn := Basis(Vector3.UP, -angle + (PI if rng.randf() < 0.5 else 0.0))
	var mid: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * away
	var local := Transform3D(turn, mid - turn * Vector3(box.get_center().x, 0.0, box.get_center().z))
	f.wreck = true
	f.place = JunkLooks.on_slope(s.root.global_transform * local, box, field.terrain.ground)
	s.fill.append(f)
	var body: StaticBody3D = PropColliders.body(s.root, "WreckBody")
	body.global_transform = f.place
	PropColliders.add_box(body, Transform3D(Basis.IDENTITY, box.get_center()), box.size * 0.92)


## Two heaps in one view wear different cars where they can; a heap keeps its car.
func _wreck_look(p: TrashPiles.Pile, model: String) -> String:
	if not _wrecks.has(p):
		var taken := PackedStringArray([""])
		for cell: int in _cells:
			for other: Shown in _cells[cell]:
				if _wrecks.has(other.pile):
					taken.append(_wrecks[other.pile])
		var look: String = JunkLooks.pick_apart(model, hash([p.cell, p.id]), taken)
		if JunkLooks.is_rare(look) and rare_near(look, field.pile_transform(p.cell, p.shape).origin):
			taken.append(look)
			look = JunkLooks.pick_apart(model, hash([p.cell, p.id]), taken)
		_wrecks[p] = look if look != "" else model + "#0"
	return _wrecks[p]


## Whether a rare look already stands within RARE_APART_M, by itself or at a heap.
func rare_near(look: String, at: Vector3) -> bool:
	for p: TrashPiles.Pile in _wrecks:
		if _wrecks[p] == look and field.pile_transform(p.cell, p.shape).origin.distance_to(at) < RARE_APART_M:
			return true
	return field.landmarks.any(func(lm: Dictionary) -> bool: return lm.get("look", "") == look and (lm["pos"] as Vector3).distance_to(at) < RARE_APART_M)


## A tipped drum or an upright tyre at the foot of a heap: up until it digs in no deeper than DIG_M.
static func _out_of_ground(f: Fill, base: Transform3D, xf: Transform3D) -> Transform3D:
	var here: Transform3D = base.affine_inverse() * xf
	xf.origin += base.basis.y * maxf(0.0, -DIG_M - _low(f, here.basis) - here.origin.y)
	return xf


## The lowest point of a piece in this pose, measured from its pivot. Kept until the pose changes.
static func _low(f: Fill, tilt: Basis) -> float:
	if f.low == INF or not f.tilt.is_equal_approx(tilt):
		f.tilt = tilt
		f.low = 0.0 if f.feet.is_empty() else INF
		var down := Vector3(tilt.x.y, tilt.y.y, tilt.z.y)  # the row of the basis that gives the height
		for v: Vector3 in f.feet:
			f.low = minf(f.low, down.dot(v))
	return f.low


func _stand(s: Shown) -> void:
	var p: TrashPiles.Pile = s.pile
	if is_equal_approx(s.drawn_left, p.left):
		return
	s.drawn_left = p.left
	var base: Transform3D = s.root.global_transform
	var r: float = p.shape.z * TrashPiles.radius_k(p.left)
	var h: float = p.shape.w * TrashPiles.height_k(p.left)
	var slope: float = float(p.spec()["slope"])
	for f: Fill in s.fill:
		if f.wreck:
			if f.handle < 0:
				f.handle = _pool.add(_fill_group(f, s.near), f.place)
			continue
		if p.left < f.gone_at:
			if f.handle >= 0:
				_pool.drop(f.handle)
				f.handle = -1
			continue
		var out: float = f.at.length()
		var y: float = h * TrashPiles.profile(out, slope) * f.deep
		# lean with the heap's side
		var lean := Basis(Vector3(f.at.y, 0.0, -f.at.x).normalized() if out > 0.01 else Vector3.RIGHT, -atan2(h, r) * minf(1.0, out * 1.4) * 0.7)
		var xf := base * Transform3D(lean * f.turn, Vector3(f.at.x * r, y + f.lift - 0.05, f.at.y * r))
		xf = _out_of_ground(f, base, xf)
		if f.handle < 0:
			f.handle = _pool.add(_fill_group(f, s.near), xf)
		else:
			_pool.move(f.handle, xf)
	_pool.move(s.core, base * Transform3D(Basis.from_scale(Vector3(r * CORE_K, maxf(h * CORE_K, 0.01), r * CORE_K)), Vector3.ZERO))
	if s.body != null:
		MoundColliders.update(s.body, Vector3(r * SOLID_K.x, h * SOLID_K.y, r * SOLID_K.x), h > SOLID_MIN_M * 0.7)
	s.stain.modulate.a = clampf(0.35 + p.left, 0.0, 1.0)


func _fill_group(f: Fill, near: bool) -> int:
	var key: String = "%s|%s|%d" % [f.model, f.look, 0 if near else 1]
	return _pool.group(key, func() -> Mesh: return _fill_mesh(f.model, f.look, near),
		(func() -> Mesh: return _fill_mesh(f.model, f.look, false)) if near else Callable())


## The same meshes the loose junk is drawn with (SphereJunkView), so a heap adds no new art to load.
func _fill_mesh(model: String, look: String, near: bool) -> Mesh:
	var kit: Mesh = JunkLooks.look_mesh(look, 0 if near else 1) if look != "" else null
	if kit != null:
		return kit
	if near:
		return JunkLooks.dressed(AssetLib.model_mesh_lite(model, [320, 500, 700, 700][quality]), model)
	return JunkLooks.far(JunkFarSingle.single(JunkLod.far_mesh(model, JunkLod.FAR_TRIS[quality])), model)


## Unit heap: radius 1, height 1, lumpy, dark. It only closes the gaps between the pieces.
static func _core_mesh() -> Mesh:
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.frequency = 1.7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 7
	var segs: int = 18
	var at := func(ring: int, seg: int) -> Vector3:
		var dd: float = float(ring) / rings
		var side := Vector2.from_angle(float(seg % segs) / segs * TAU) * dd
		var bump: float = noise.get_noise_2d(side.x * 2.0, side.y * 2.0) * 0.28 * (1.0 - dd)
		return Vector3(side.x, TrashPiles.profile(dd) + bump - (0.06 if ring == rings else 0.0), side.y)
	for ring: int in rings:
		for seg: int in segs:
			var a: Vector3 = at.call(ring, seg)
			var b: Vector3 = at.call(ring, seg + 1)
			var c: Vector3 = at.call(ring + 1, seg + 1)
			var d: Vector3 = at.call(ring + 1, seg)
			for v: Vector3 in [a, b, c, a, c, d]:
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, AssetLib.pbr_material("rubble", 1.3, Color("332c25"), true))
	return mesh


func _stain(p: TrashPiles.Pile, rng: RandomNumberGenerator) -> Decal:
	_make_stains()
	var d := Decal.new()
	var w: float = p.shape.z * 3.1
	d.size = Vector3(w, 1.4, w)
	d.rotation.y = rng.randf() * TAU
	d.texture_albedo = _stain_albedo
	d.texture_orm = _stain_orm
	d.normal_fade = 0.35
	d.upper_fade = 1.5
	d.lower_fade = 1.5
	d.distance_fade_enabled = true
	d.distance_fade_begin = STAIN_M
	d.distance_fade_length = 8.0
	return d


## Seeped, dark ground under a heap, damp in patches at its edge. Not mirror smooth: the low sky turned smoother patches white.
static func _make_stains() -> void:
	if _stain_albedo != null:
		return
	var n: int = 192
	var a := Image.create(n, n, true, Image.FORMAT_RGBA8)
	var o := Image.create(n, n, true, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 12
	noise.frequency = 0.022
	var fine := FastNoiseLite.new()
	fine.seed = 5
	fine.frequency = 0.09
	for y: int in n:
		for x: int in n:
			var dd: float = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(n, n) * 0.5) / (n * 0.5)
			var edge: float = 0.72 + noise.get_noise_2d(x, y) * 0.5
			var k: float = clampf((edge - dd) * 3.2, 0.0, 1.0) * (0.8 + 0.2 * fine.get_noise_2d(x, y)) * smoothstep(1.0, 0.86, dd)
			var wet: float = smoothstep(0.12, 0.3, noise.get_noise_2d(x + 400, y)) * smoothstep(0.4, 0.6, dd)
			var c: Color = Color(0.085, 0.07, 0.055).lerp(Color(0.035, 0.035, 0.032), wet)
			a.set_pixel(x, y, Color(c.r, c.g, c.b, k * lerpf(0.74, 0.9, wet)))
			o.set_pixel(x, y, Color(1.0, lerpf(0.9, 0.5, wet), 0.0, k))
	a.generate_mipmaps()
	o.generate_mipmaps()
	_stain_albedo = ImageTexture.create_from_image(a)
	_stain_orm = ImageTexture.create_from_image(o)


# --- Flies ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_look_t -= delta
	if _look_t > 0.0 or field == null:
		return
	_look_t = 0.6
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var near: Array = []
	for cell: int in _cells:
		for s: Shown in _cells[cell]:
			if bool(s.pile.spec()["flies"]) and s.pile.left > 0.3:
				var d: float = s.root.global_position.distance_to(cam.global_position)
				if d < FLIES_M:
					near.append([d, s])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k: int in FLIES:
		if k < near.size():
			if _flies.size() <= k:
				_flies.append(_make_flies())
			var s: Shown = near[k][1]
			_flies[k].global_transform = s.root.global_transform.translated_local(Vector3.UP * (s.pile.shape.w * TrashPiles.height_k(s.pile.left) + 0.25))
			_flies[k].emission_sphere_radius = s.pile.shape.z * 0.6
			_flies[k].emitting = true
		elif k < _flies.size():
			_flies[k].emitting = false


func _make_flies() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 9
	p.lifetime = 2.6
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.gravity = Vector3.ZERO
	p.direction = Vector3.RIGHT
	p.spread = 180.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.7
	p.orbit_velocity_min = 0.0
	p.tangential_accel_min = -2.2
	p.tangential_accel_max = 2.2
	p.radial_accel_min = -1.4
	p.radial_accel_max = -0.3
	var quad := QuadMesh.new()
	quad.size = Vector2(0.016, 0.012)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.03, 0.03)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = m
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p
