class_name TrashPileView
extends Node3D
## What a trash pile has besides its pieces: a stain on the ground, a solid body the shape of what
## is stacked there now, a few flies, and at a wide scrap heap a car wreck at its foot.
## The pile itself is the hex's own junk pieces, stacked (TrashPiles.stack) and drawn by
## SphereJunkView like every other piece: nothing here pads a heap out, so everything a player
## sees in a pile can be picked up (Lucas, 23 Dec 2026).

const FLIES: int = 2
const FLIES_M: float = 13.0
const STAIN_M: float = 34.0
const SLUMP_AT: Array[float] = [0.7, 0.4]  # a big heap audibly settles as it passes these shares
const WRECK_REACH: float = 1.05      # a car's far corners, as a share of the radius kept for the heap
const RARE_APART_M: float = 250.0    # between two of a rare look (the yellow hatchback)


class Shown:
	var pile: TrashPiles.Pile
	var root: Node3D
	var body: StaticBody3D
	var stain: Decal
	var near: bool = true
	var drawn_left: float = -1.0
	var tilt := Vector2.ZERO  # the ground's rise per metre along the heap's own x and z
	var fill: Array[Fill] = []  # its wreck, if it has one


class Fill:
	var handle: int = -1
	var model: String
	var look: String
	var place: Transform3D        # where the wreck stands (world)
	var wreck: bool = false


var field: SphereField
var quality: int = 2
var _pool := InstancePool.new()
var _cells: Dictionary = {}  # cell -> Array[Shown]
var _flies: Array[CPUParticles3D] = []
var _wrecks: Dictionary = {}  # TrashPiles.Pile -> the look of its car
var _look_t: float = 0.0
## (place, m round it) -> bool: no car is set down there (planet/races/races.gd: the race courses).
static var keep_free: Callable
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
## again: they were stacked anew with nothing taken (HeapSettle), so their bodies are out of date.
func refresh(cell: int, again: bool = false) -> void:
	if not _cells.has(cell):
		return
	var standing: Array[TrashPiles.Pile] = field.piles_of(cell)
	var keep: Array[Shown] = []
	for s: Shown in _cells[cell]:
		if s.pile.left > 0.0 and standing.has(s.pile):
			var was: float = s.drawn_left
			_stand(s, again)
			for at: float in SLUMP_AT:
				if was > at and s.pile.left <= at and s.pile.reach > 1.8:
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
	s.tilt = _ground_tilt(s.root.global_transform, maxf(p.reach, 0.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([field.seed_value, p.cell, p.shape, 77])
	s.body = MoundColliders.make(s.root, Vector4(0, 0, p.reach, p.top))
	_add_wreck(s)
	s.stain = _stain(p, rng)
	s.stain.visible = not DevHooks.has("no-stain")
	s.root.add_child(s.stain)
	_stand(s)
	return s


## The ground's rise per metre along the heap's own x and z, from four points under it: the solid
## body leans with a bank or a shore as the pieces on it do.
func _ground_tilt(base: Transform3D, r: float) -> Vector2:
	var h := func(side: Vector3) -> float:
		return (field.terrain.ground((base.origin + side * r).normalized()) - base.origin).dot(base.basis.y)
	return Vector2(float(h.call(base.basis.x)) - float(h.call(-base.basis.x)), float(h.call(base.basis.z)) - float(h.call(-base.basis.z))) / (2.0 * r)


## A heap settling, or its last bit going: dust round its foot and a soft shift.
func _slump(s: Shown) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var at: Vector3 = s.root.global_position
	if cam == null or cam.global_position.distance_to(at) > STAIN_M:
		return
	var size: float = clampf(s.pile.reach / 3.0, 0.0, 1.0)
	Audio.pile_slump(size, at)
	var f: Basis = s.root.global_basis
	for k: int in 2 + int(size * 4.0):
		var side: Vector2 = Vector2.from_angle(k * 2.4) * s.pile.reach * 0.7
		Vfx.burst("dust", at + f.x * side.x + f.z * side.y + f.y * 0.15, Color(0.42, 0.38, 0.32, 0.45), 0.4 + size * 0.5)


func _erase(s: Shown) -> void:
	for f: Fill in s.fill:
		if f.handle >= 0:
			_pool.drop(f.handle)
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
	# Beside the heap, its near side in the heap's foot, and inside the ground kept for the heap.
	var away: float = minf(p.reach * 0.9 + half.x, sqrt(maxf(0.0, pow(p.shape.z * WRECK_REACH, 2.0) - half.z * half.z)) - half.x)
	var angle: float = rng.randf() * TAU
	var turn := Basis(Vector3.UP, -angle + (PI if rng.randf() < 0.5 else 0.0))
	var mid: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * away
	var local := Transform3D(turn, mid - turn * Vector3(box.get_center().x, 0.0, box.get_center().z))
	f.wreck = true
	f.place = JunkLooks.on_slope(s.root.global_transform * local, box, field.terrain.ground)
	if keep_free.is_valid() and keep_free.call(f.place.origin, half.z):
		return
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


## The heap as it stands now: its solid body is the shape of the pieces still stacked there
## (TrashPiles.hull), so Lumi walks against it, hops onto it and stands on it, and it is gone where
## the pieces are gone.
func _stand(s: Shown, again: bool = false) -> void:
	var p: TrashPiles.Pile = s.pile
	if not again and is_equal_approx(s.drawn_left, p.left) and not p.dirty:
		return
	s.drawn_left = p.left
	for f: Fill in s.fill:
		if f.wreck and f.handle < 0:
			f.handle = _pool.add(_fill_group(f, s.near), f.place)
	# A heap about to be set down for the first time gets its body then, not twice.
	if not again and not p.spread and field.heap_settle.is_valid():
		MoundColliders.update(s.body, Vector3.ONE, false)
		s.stain.modulate.a = clampf(0.35 + p.left, 0.0, 1.0)
		return
	# A copy: it is turned below, and the outline may be asked for again.
	var hull: PackedVector3Array = p.outline.duplicate() if not p.outline.is_empty() else TrashPiles.hull(p)
	# The heap's map lies in its cell's frame; the body in the heap's own (the two differ by a turn).
	var turn: Basis = s.root.global_basis.inverse() * SphereGrid.frame(field.grid.centers[p.cell])
	for k: int in hull.size():
		var v: Vector3 = turn * hull[k]
		hull[k] = Vector3(v.x, v.y + s.tilt.x * v.x + s.tilt.y * v.z + 0.02, v.z)
	MoundColliders.update(s.body, Vector3(p.reach, p.top, p.reach), not hull.is_empty(), 1.0, hull)
	s.stain.modulate.a = clampf(0.35 + p.left, 0.0, 1.0)


func _fill_group(f: Fill, near: bool) -> int:
	var key: String = "%s|%s|%d" % [f.model, f.look, 0 if near else 1]
	return _pool.group(key, func() -> Mesh: return _fill_mesh(f.model, f.look, near),
		(func() -> Mesh: return _fill_mesh(f.model, f.look, false)) if near else Callable())


## The wreck's mesh, near or far.
func _fill_mesh(model: String, look: String, near: bool) -> Mesh:
	var kit: Mesh = JunkLooks.look_mesh(look, 0 if near else 1) if look != "" else null
	if kit != null:
		return kit
	if near:
		return JunkLooks.dressed(AssetLib.model_mesh_lite(model, [320, 500, 700, 700][quality]), model)
	return JunkLooks.far(JunkFarSingle.single(JunkLod.far_mesh(model, JunkLod.FAR_TRIS[quality])), model)


func _stain(p: TrashPiles.Pile, rng: RandomNumberGenerator) -> Decal:
	_make_stains()
	var d := Decal.new()
	var w: float = maxf(p.reach, 1.0) * 3.1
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
			_flies[k].global_transform = s.root.global_transform.translated_local(Vector3.UP * (s.pile.top + 0.25))
			_flies[k].emission_sphere_radius = maxf(s.pile.reach, 0.5) * 0.6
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
