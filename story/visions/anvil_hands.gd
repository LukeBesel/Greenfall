extends RefCounted
## Hands in the sand (Anvil, Cinder Gate): the evening before the last great pour, everyone in town
## pressed a hand into the sand the plate was cast in. We see the smallest hand go in, the iron run
## over all of them, and the plate go dark, but for the hands; the smallest stays warm the longest.

const SAND := "res://art/shaders/visions/anvil_hands.gdshader"
const BEDS: Array = [["anvil_hands_hall", -10.0, true], ["anvil_hands_pour", -7.0, false], ["anvil_hands_song", -11.0, false]]
const TILES: Array[String] = ["red_brick", "damp_sand", "rusty_metal_02"]

const POUR: float = 5.2    # the second the iron starts to fall
const FULL: float = 9.2    # and when the mould is full


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	var out := PackedStringArray([SAND, VisionKit.SHAFT])
	for t: String in TILES:
		for m: String in ["diff", "nor_gl", "arm"]:
			out.append(AssetLib.TEX_DIR % [t, t, m])
	return out


class Set extends VisionScenes.Stage:
	const HALF := Vector2(2.1, 1.2)            # the sand: half as wide and as deep as it is
	const TOP := 0.42                          # how high it lies
	const RIM := 0.12
	const GATE := Vector3(-2.1, TOP, -1.2)     # the corner the iron comes in at
	const BASIN := Vector3(-2.5, 0.56, -1.5)   # the brick basin it falls into
	const OUT := Vector3(0.781, 0.0, 0.625)    # from the ladle to the basin
	const LADLE := Vector3(-3.0, 1.6, -1.9)
	const SMALL := Vector3(-1.35, TOP, 1.05)   # the last hand
	const KNEE := Vector3(-1.515, 0.0, 1.54)   # where the child stands to press it
	const WALL_N := -8.0
	const WALL_W := -9.0
	const DUSK := Vector3(-0.3, 0.62, -1.0)    # the evening comes in by the north windows

	## One look of Settler each: kind, coat, trousers or skirt, hair, and who has it: x, z, which side
	## of the mould they stand at (0 far, 1 right, 2 left, 3 near; 4 further back), when their hand comes up.
	const TOWN: Array = [
		[1, Color(0.5, 0.24, 0.2), Color(0.3, 0.18, 0.16), Color(0.2, 0.12, 0.07), [[-1.02, -1.48, 0, 0.2], [2.38, 0.05, 1, 1.5], [1.0, -3.15, 4, 0.0], [-3.7, 0.7, 4, 0.0]]],
		[0, Color(0.27, 0.32, 0.43), Color(0.16, 0.15, 0.18), Color(0.1, 0.07, 0.05), [[-0.36, -1.5, 0, 0.9], [1.72, -1.47, 0, 0.0], [3.35, -0.35, 4, 0.0], [-0.75, -3.0, 4, 0.0]]],
		[1, Color(0.34, 0.38, 0.29), Color(0.24, 0.2, 0.17), Color(0.34, 0.31, 0.29), [[0.38, -1.48, 0, 1.7], [-2.4, 0.12, 2, 0.6], [2.45, -2.5, 4, 0.0]]],
		[0, Color(0.44, 0.34, 0.23), Color(0.2, 0.17, 0.15), Color(0.28, 0.25, 0.23), [[1.06, -1.5, 0, 0.5], [2.4, 0.76, 1, 0.8], [0.1, -3.2, 4, 0.0], [-3.6, 1.6, 4, 0.0]]],
		[2, Color(0.52, 0.42, 0.24), Color(0.2, 0.21, 0.29), Color(0.15, 0.09, 0.05), [[2.36, -0.62, 1, 1.2], [1.75, -2.75, 4, 0.0]]],
	]
	var _mats: Array[ShaderMaterial] = []
	var _bed: ShaderMaterial
	var _hot: Array[ShaderMaterial] = []       # iron in the ladle and in the basin
	var _fall: MeshInstance3D
	var _ladle: Node3D
	var _crowds: Array[MultiMesh] = []
	var _child: MultiMesh
	var _parent: MultiMesh
	var _founder: MultiMesh
	var _panes: StandardMaterial3D
	var _spark: MultiMesh
	var _sparks: Array[Vector4] = []           # x, z, when it rises, its own phase
	var _by_ladle: OmniLight3D
	var _by_plate: OmniLight3D
	var _by_hand: OmniLight3D

	func _init() -> void:
		super()
		_rng.seed = 1204
		ambient(Color(0.42, 0.42, 0.56), 0.42)
		fog(Color(0.15, 0.115, 0.115), 0.018)
		env.background_color = Color(0.03, 0.025, 0.03)
		light_from(DUSK, Color(0.6, 0.7, 1.0), 1.1)
		sun.directional_shadow_max_distance = 30.0
		env.tonemap_exposure = 1.2
		env.glow_intensity = 0.6
		env.adjustment_contrast = 1.06

	func steps() -> Array[Callable]:
		var out: Array[Callable] = [_floor, _north, _west, _windows, _roof, _mould, _sand, _pot, _crane, _stream]
		for i: int in TOWN.size():
			out.append(_folk.bind(i))
		out.append_array([_family, _beams, _embers, _lamps])
		return out

	# --- The casting hall

	func _quad(s: VisionKit.Soup, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
		var k: int = s.vert(a, n, col)
		s.vert(b, n, col)
		s.vert(c, n, col)
		s.vert(d, n, col)
		s._quad(k, k + 1, k + 2, k + 3)

	## A box from a unit cube's transform.
	func _slab(s: VisionKit.Soup, xf: Transform3D, col: Color) -> void:
		for ax: int in 3:
			for sg: float in [-0.5, 0.5]:
				var n := Vector3.ZERO
				var u := Vector3.ZERO
				var w := Vector3.ZERO
				n[ax] = sg
				u[(ax + 1) % 3] = 0.5
				w[(ax + 2) % 3] = 0.5
				_quad(s, xf * (n - u - w), xf * (n + u - w), xf * (n + u + w), xf * (n - u + w), (xf.basis * n).normalized(), col)

	## A box in a wall's own measure: `at` its lowest corner, z out of the wall.
	func _box(s: VisionKit.Soup, wall: Transform3D, at: Vector3, size: Vector3, col: Color) -> void:
		_slab(s, wall * Transform3D(Basis.from_scale(size), at + size * 0.5), col)

	func _rod(s: VisionKit.Soup, a: Vector3, b: Vector3, th: float, col: Color) -> void:
		var d: Vector3 = b - a
		var y: Vector3 = d.normalized()
		var x: Vector3 = (Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.BACK).cross(y).normalized()
		_slab(s, Transform3D(Basis(x * th, d, x.cross(y) * th), (a + b) * 0.5), col)

	func _stuff(tile: String, scale_: float, tint: Color) -> StandardMaterial3D:
		var m: StandardMaterial3D = AssetLib.pbr_material(tile, scale_, tint, true)
		m.vertex_color_use_as_albedo = true
		m.metallic = 0.0
		m.metallic_texture = null
		return m

	func _floor() -> void:
		var s := VisionKit.Soup.new()
		_box(s, Transform3D(), Vector3(WALL_W, -0.3, WALL_N), Vector3(19.0, 0.3, 18.0), Color.WHITE)
		add_child(VisionKit.node(s.mesh(), _stuff("damp_sand", 0.35, Color(0.5, 0.42, 0.38)), Vector3.ZERO, true))

	func _bays(wide: float) -> Array[float]:
		var out: Array[float] = []
		for i: int in int(wide / 3.0):
			out.append(-wide * 0.5 + 1.5 + i * 3.0)
		return out

	## Brick with tall windows in it, between piers.
	func _wall(xf: Transform3D, wide: float) -> void:
		var s := VisionKit.Soup.new()
		_box(s, xf, Vector3(-wide * 0.5, 0, -0.5), Vector3(wide, 2.3, 0.5), Color(0.8, 0.8, 0.8))
		_box(s, xf, Vector3(-wide * 0.5, 2.3, -0.5), Vector3(wide, 0.14, 0.6), Color(1.15, 1.1, 1.05))
		_box(s, xf, Vector3(-wide * 0.5, 7.0, -0.5), Vector3(wide, 2.6, 0.5), Color(0.75, 0.75, 0.75))
		for x: float in _bays(wide):
			for sd: float in [-1.5, 0.8]:
				_box(s, xf, Vector3(x + sd, 2.3, -0.5), Vector3(0.7, 4.7, 0.5), Color.WHITE * r(0.86, 1.0))
			_box(s, xf, Vector3(x - 1.75, 0, 0), Vector3(0.5, 9.6, 0.22), Color(0.9, 0.9, 0.9))
			_box(s, xf, Vector3(x - 0.9, 7.0, 0), Vector3(1.8, 0.3, 0.1), Color(1.15, 1.1, 1.05))
		add_child(VisionKit.node(s.mesh(), _stuff("red_brick", 0.42, Color(0.62, 0.5, 0.46)), Vector3.ZERO, true))

	func _side(which: int) -> Transform3D:
		return Transform3D(Basis(), Vector3(0, 0, WALL_N)) if which == 0 else Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(WALL_W, 0, 1.0))

	func _north() -> void:
		_wall(_side(0), 18.0)

	func _west() -> void:
		_wall(_side(1), 18.0)

	func _windows() -> void:
		var glass := VisionKit.Soup.new()
		var bars := VisionKit.Soup.new()
		for which: int in 2:
			var xf: Transform3D = _side(which)
			for x: float in _bays(18.0):
				for i: int in 3:
					for j: int in 5:  # panes, each a little cleaner or dirtier than the next
						var a := Vector3(x - 0.8 + i * 0.534, 2.44 + j * 0.912, -0.4)
						var c: Color = Color(0.36, 0.45, 0.72).lerp(Color(0.62, 0.44, 0.5), 0.75 - j * 0.18) * r(0.6, 1.0)
						_quad(glass, xf * a, xf * (a + Vector3(0.534, 0, 0)), xf * (a + Vector3(0.534, 0.912, 0)), xf * (a + Vector3(0, 0.912, 0)), xf.basis.z, c)
				for i: int in 2:
					_box(bars, xf, Vector3(x - 0.29 + i * 0.534, 2.44, -0.42), Vector3(0.05, 4.56, 0.08), Color(0.25, 0.23, 0.23))
				for j: int in 4:
					_box(bars, xf, Vector3(x - 0.8, 3.33 + j * 0.912, -0.42), Vector3(1.6, 0.05, 0.08), Color(0.25, 0.23, 0.23))
		_panes = StandardMaterial3D.new()
		_panes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_panes.vertex_color_use_as_albedo = true
		_panes.vertex_color_is_srgb = true
		_panes.disable_fog = true
		add_child(VisionKit.node(glass.mesh(), _panes))
		add_child(VisionKit.node(bars.mesh(), _iron_plain(), Vector3.ZERO, true))

	func _iron_plain() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.6
		return m

	func _roof() -> void:
		var s := VisionKit.Soup.new()
		var c := Color(0.5, 0.42, 0.4)
		_box(s, Transform3D(), Vector3(WALL_W - 0.5, 9.6, WALL_N - 0.5), Vector3(20, 0.3, 19), c * 0.5)
		for z: float in [-5.6, -2.6, 0.4, 3.4]:
			_rod(s, Vector3(WALL_W, 7.3, z), Vector3(10, 7.3, z), 0.2, c)
			_rod(s, Vector3(WALL_W, 9.3, z), Vector3(10, 9.3, z), 0.2, c)
			for i: int in 13:
				var x: float = WALL_W + i * 1.5
				_rod(s, Vector3(x, 7.3 if i % 2 == 0 else 9.3, z), Vector3(x + 1.5, 9.3 if i % 2 == 0 else 7.3, z), 0.11, c)
		for x: float in [-6.6, 5.4]:
			for z: float in [-5.6, 0.4]:
				_rod(s, Vector3(x, 0, z), Vector3(x, 7.3, z), 0.3, c * 0.9)
		add_child(VisionKit.node(s.mesh(), _stuff("rusty_metal_02", 0.3, Color(0.7, 0.62, 0.6)), Vector3.ZERO, true))

	# --- The mould and what goes into it

	## An iron box full of sand, the brick basin at its corner, and the runner between them.
	func _mould() -> void:
		var s := VisionKit.Soup.new()
		var c := Color(0.62, 0.55, 0.52)
		var o := Vector2(HALF.x + RIM, HALF.y + RIM)
		_box(s, Transform3D(), Vector3(-HALF.x, 0, -HALF.y), Vector3(HALF.x * 2.0, TOP - 0.02, HALF.y * 2.0), c * 0.4)
		for sd: float in [-1.0, 1.0]:
			_box(s, Transform3D(), Vector3(-o.x, 0, -o.y if sd < 0.0 else HALF.y), Vector3(o.x * 2.0, TOP + 0.035, RIM), c)
			_box(s, Transform3D(), Vector3(-o.x if sd < 0.0 else HALF.x, 0, -HALF.y), Vector3(RIM, TOP + 0.035, HALF.y * 2.0), c)
			for i: int in 7:  # ribs along the long sides
				_box(s, Transform3D(), Vector3(-1.86 + i * 0.6, 0.04, o.y if sd > 0.0 else -o.y - 0.05), Vector3(0.08, 0.36, 0.05), c * 0.9)
			for x: float in [-1.4, 1.4]:  # and the lugs it is lifted by
				_rod(s, Vector3(x, 0.24, sd * o.y), Vector3(x, 0.24, sd * (o.y + 0.17)), 0.09, c * 0.8)
		add_child(VisionKit.node(s.mesh(), _stuff("rusty_metal_02", 0.7, Color(0.75, 0.66, 0.62)), Vector3.ZERO, true))
		var b := VisionKit.Soup.new()
		var way := Transform3D(Basis(Vector3.UP, atan2(OUT.x, OUT.z)), BASIN)
		for k: Array in [[Vector3(-0.3, -0.56, -0.3), Vector3(0.6, 0.4, 0.6)], [Vector3(-0.3, -0.2, -0.3), Vector3(0.6, 0.26, 0.1)], [Vector3(-0.3, -0.2, -0.2), Vector3(0.1, 0.26, 0.5)], [Vector3(0.2, -0.2, -0.2), Vector3(0.1, 0.26, 0.5)],
				[Vector3(-0.2, -0.2, 0.2), Vector3(0.12, 0.26, 0.4)], [Vector3(0.08, -0.2, 0.2), Vector3(0.12, 0.26, 0.4)], [Vector3(-0.2, -0.2, 0.3), Vector3(0.4, 0.09, 0.3)]]:
			_box(b, way, k[0], k[1], Color.WHITE * r(0.85, 1.0))
		add_child(VisionKit.node(b.mesh(), _stuff("red_brick", 0.9, Color(0.7, 0.55, 0.5)), Vector3.ZERO, true))
		# The iron in the basin and down the runner, and over the rim.
		var h := VisionKit.Soup.new()
		_quad(h, way * Vector3(-0.2, -0.02, -0.2), way * Vector3(0.2, -0.02, -0.2), way * Vector3(0.2, -0.02, 0.2), way * Vector3(-0.2, -0.02, 0.2), Vector3.UP, Color.WHITE)
		_quad(h, way * Vector3(-0.08, -0.02, 0.2), way * Vector3(0.08, -0.02, 0.2), way * Vector3(0.08, -0.09, 0.62), way * Vector3(-0.08, -0.09, 0.62), Vector3.UP, Color.WHITE)
		var m := _melt()
		_hot.append(m)
		var n := VisionKit.node(h.mesh(), m)
		n.name = "InBasin"
		add_child(n)

	func _own(part: int, more: Dictionary = {}) -> ShaderMaterial:
		var p: Dictionary = {"part": part}
		p.merge(more)
		var m := VisionKit.mat(SAND, p)
		_mats.append(m)
		return m

	func _melt() -> ShaderMaterial:
		return _own(1)

	func _sand() -> void:
		var q := PlaneMesh.new()
		q.size = HALF * 2.0
		_bed = _own(0, {"gate": Vector2(GATE.x, GATE.z), "flow_from": POUR + 0.4, "flow_speed": 1.45})
		add_child(VisionKit.node(q, _bed, Vector3(0, TOP, 0)))

	## Turned on a wheel: a wall from (radius, height) points, closed all round.
	func _turned(prof: Array[Vector2], segs: int) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		for i: int in prof.size() - 1:
			var a: Vector2 = prof[i]
			var b: Vector2 = prof[i + 1]
			var n2 := Vector2(b.y - a.y, a.x - b.x).normalized()
			var first: int = s.v.size()
			for k: int in segs + 1:
				var w: float = TAU * k / segs
				var d := Vector3(cos(w), 0, sin(w))
				for p: Vector2 in [a, b]:
					s.vert(d * p.x + Vector3(0, p.y, 0), (d * n2.x + Vector3.UP * n2.y).normalized(), Color(0.34, 0.3, 0.3), Vector2(float(k) / segs, p.y))
			for k: int in segs:
				var q: int = first + k * 2
				s._quad(q, q + 2, q + 3, q + 1)
		return s.mesh()

	## The ladle: a bucket of iron that tips over its own middle.
	func _pot() -> void:
		_ladle = Node3D.new()
		_ladle.name = "Ladle"
		_ladle.position = LADLE
		add_child(_ladle)
		var prof: Array[Vector2] = [Vector2(0.002, -0.42), Vector2(0.3, -0.42), Vector2(0.36, -0.32), Vector2(0.41, 0.36), Vector2(0.45, 0.38), Vector2(0.45, 0.46), Vector2(0.38, 0.46), Vector2(0.35, 0.2)]
		_ladle.add_child(VisionKit.node(_turned(prof, 28), _iron_plain(), Vector3.ZERO, true))
		var top: Array[Vector2] = [Vector2(0.375, 0.36), Vector2(0.002, 0.36)]
		var m := _melt()
		_hot.append(m)
		_ladle.add_child(VisionKit.node(_turned(top, 24), m))

	## What it hangs from: a yoke, a chain and the crane's beam.
	func _crane() -> void:
		var s := VisionKit.Soup.new()
		var c := Color(0.32, 0.28, 0.28)
		var across: Vector3 = Vector3.UP.cross(OUT).normalized()
		for sd: float in [-1.0, 1.0]:
			_rod(s, LADLE + across * sd * 0.4, LADLE + across * sd * 0.56, 0.1, c)
			_rod(s, LADLE + across * sd * 0.53 - Vector3(0, 0.06, 0), LADLE + across * sd * 0.53 + Vector3(0, 0.95, 0), 0.07, c)
		_rod(s, LADLE + across * -0.6 + Vector3(0, 0.95, 0), LADLE + across * 0.6 + Vector3(0, 0.95, 0), 0.11, c)
		for i: int in 26:  # links, turned by turns
			var y: float = 2.62 + i * 0.155
			_slab(s, Transform3D(Basis(Vector3.UP, i * PI * 0.5) * Basis.from_scale(Vector3(0.09, 0.18, 0.03)), Vector3(LADLE.x, y, LADLE.z)), c)
		_box(s, Transform3D(), Vector3(WALL_W, 6.6, LADLE.z - 0.16), Vector3(19, 0.42, 0.32), c)
		_box(s, Transform3D(), Vector3(LADLE.x - 0.4, 6.35, LADLE.z - 0.3), Vector3(0.8, 0.5, 0.6), c * 1.2)
		add_child(VisionKit.node(s.mesh(), _iron_plain(), Vector3.ZERO, true))

	func _stream() -> void:
		var c := CylinderMesh.new()
		c.top_radius = 0.045
		c.bottom_radius = 0.032
		c.height = 1.0
		c.radial_segments = 12
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		_fall = VisionKit.node(c, _melt())
		add_child(_fall)

	# --- The town

	func _look(kind: int, coat: Color, low: Color, hair: Color, count: int) -> MultiMesh:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in count:
			xfs.append(Transform3D())
			cu.append(Color(0, 0, 0, 0))
		var n := VisionKit.many(VisionKit.settler(kind, coat, low, hair), _own(2, {"hip": 0.594 if kind == 2 else 0.9}), xfs, cu, true)
		n.custom_aabb = AABB(Vector3(-6, -0.5, -5), Vector3(12, 3, 10))
		add_child(n)
		return n.multimesh

	func _folk(i: int) -> void:
		var l: Array = TOWN[i]
		_crowds.append(_look(l[0], l[1], l[2], l[3], (l[4] as Array).size()))

	## The child, whoever brought them, and the founder at the ladle.
	func _family() -> void:
		_child = _look(2, Color(0.62, 0.3, 0.2), Color(0.2, 0.2, 0.27), Color(0.2, 0.12, 0.06), 1)
		_parent = _look(1, Color(0.3, 0.34, 0.45), Color(0.23, 0.2, 0.24), Color(0.16, 0.1, 0.06), 1)
		_founder = _look(0, Color(0.36, 0.27, 0.2), Color(0.17, 0.15, 0.14), Color(0.3, 0.28, 0.27), 1)

	func _stand(mm: MultiMesh, i: int, at: Vector3, yaw: float, pose: Color, kind: int = 0) -> void:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw), at - Vector3(0, 0.12 if kind == 1 else 0.0, 0)))
		mm.set_instance_custom_data(i, pose)

	## Legs that step once or twice while someone walks `u` 0..1 of a short way.
	func _stride(u: float, steps_: float) -> float:
		return 0.34 * sin(u * PI * steps_) * sin(PI * u)

	func _town(t: float) -> void:
		for i: int in TOWN.size():
			var kind: int = TOWN[i][0]
			var who: Array = TOWN[i][4]
			for k: int in who.size():
				var side: int = who[k][2]
				var p := Vector3(float(who[k][0]), 0, float(who[k][1]))
				var ph: float = fmod(i * 1.9 + k * 2.6, TAU)
				var easy: float = 0.02 * sin(t * 0.8 + ph)
				if side == 4:
					_stand(_crowds[i], k, p, atan2(-p.x * 0.8, -p.z), Color(0.1 + easy, 0.12, 0.1, 0), kind)
					continue
				var yaw: float = [0.0, -PI * 0.5, PI * 0.5, PI][side]
				var down: float = 1.0 - smoothstep(float(who[k][3]) + 0.8, float(who[k][3]) + 1.9, t)
				var back: float = smoothstep(3.6 + 0.06 * ph, 5.2 + 0.05 * ph, t)
				var bend: float = float([1.28, 0.95, 0.86][kind]) * down + 0.1 + easy  # so far that the hand reaches the sand
				# One hand in the sand, the other on the knee; then both at their sides.
				var pose := Color(bend, bend + (0.52 * down if kind == 2 else 0.06), maxf(bend - 0.5 * down, 0.1), _stride(back, 3.0))
				var home: Vector3 = p - Vector3(sin(yaw), 0, cos(yaw)) * 0.85 * back
				_stand(_crowds[i], k, home, yaw, pose, kind)

	func _three(t: float) -> void:
		var down: float = smoothstep(1.0, 2.0, t) * (1.0 - smoothstep(3.1, 4.0, t))
		var back: float = smoothstep(3.8, 5.5, t)
		var near: float = smoothstep(12.8, 16.0, t)  # when it is safe, they come closer again
		var at: Vector3 = KNEE + Vector3(-0.1 * back, 0, 0.95 * back - 0.75 * near)
		var bend: float = lerpf(0.35, 0.96, down) * (1.0 - 0.7 * back) + 0.22 * near + 0.015 * sin(t * 0.9)
		var stride: float = _stride(back, 4.0) + _stride(near, 2.0)
		_stand(_child, 0, at, PI, Color(bend, maxf(bend - 0.25, 0.05), bend + 0.52 * lerpf(1.0, 0.1, back), stride))
		_stand(_parent, 0, at + Vector3(-0.52, 0, 0.12), PI - 0.25, Color(0.1 + 0.22 * down + 0.05 * near, 0.15, 0.42, _stride(back, 3.0) + _stride(near, 1.0)), 1)
		var tip: float = _tip(t)
		_stand(_founder, 0, LADLE * Vector3(1, 0, 1) - OUT * 0.95, atan2(OUT.x, OUT.z), Color(0.12 + 0.3 * tip, 1.25 + 0.2 * tip, 1.25 + 0.2 * tip, 0.12))

	# --- Air and light

	func _beams() -> void:
		var d: Vector3 = -DUSK.normalized()
		var x: Vector3 = (Vector3.RIGHT - d * d.x).normalized()
		for i: int in 5:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 0, "color": Color(0.56, 0.66, 1.0, 0.13), "speed": 0.02, "scale": 2.2, "seed": 0.3 + i * 0.41, "near_m": 3.0, "far_m": 60.0})
			var from := Vector3(-7.5 + i * 3.0, 5.4, WALL_N)
			add_child(VisionKit.card(Vector2(2.4, 9.0), m, Transform3D(Basis(x, -d, x.cross(-d)), from + d * 4.4)))

	## Soft points of light, each in its own colour.
	func _dots(count: int) -> MultiMeshInstance3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.albedo_texture = VisionScenes.soft_dot()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = QuadMesh.new()
		mm.instance_count = count
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.custom_aabb = AABB(Vector3(-4, 0, -3), Vector3(8, 5, 6))
		return n

	func _embers() -> void:
		for i: int in 34:
			_sparks.append(Vector4(r(-1.9, 1.9), r(-1.0, 1.0), lerpf(POUR + 0.6, 13.0, i / 33.0), r(0, TAU)))
		var n := _dots(_sparks.size())
		add_child(n)
		_spark = n.multimesh

	func _rise(t: float) -> void:
		for i: int in _sparks.size():
			var s: Vector4 = _sparks[i]
			var u: float = clampf((t - s.z) / 5.0, 0.0, 1.0)
			var p := Vector3(s.x + 0.25 * sin(u * 5.0 + s.w) + u * 0.3, TOP + 0.05 + 2.3 * u, s.y + 0.2 * cos(u * 4.0 + s.w))
			_spark.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.05), p))
			_spark.set_instance_color(i, Color(1.0, 0.55, 0.2) * 0.9 * sin(PI * sqrt(u)))

	func _omni(at: Vector3, reach: float) -> OmniLight3D:
		var l := OmniLight3D.new()
		l.position = at
		l.omni_range = reach
		l.omni_attenuation = 1.1
		l.light_color = Color(1.0, 0.66, 0.34)
		l.light_energy = 0.0
		add_child(l)
		return l

	func _lamps() -> void:
		_by_ladle = _omni(LADLE + Vector3(0.35, 0.95, 0.35), 9.5)
		_by_plate = _omni(Vector3(0, 1.25, 0), 8.5)
		_by_hand = _omni(SMALL + Vector3(0, 0.36, 0), 2.4)

	# --- What happens

	## How far the ladle is tipped, 0..1.
	func _tip(t: float) -> float:
		return smoothstep(POUR - 1.3, POUR, t) * (1.0 - smoothstep(FULL - 1.2, FULL + 0.4, t))

	func _pour(t: float) -> void:
		var tip: float = _tip(t)
		var b := Basis(Vector3.UP.cross(OUT).normalized(), 0.62 * tip)
		_ladle.basis = b
		var lip: Vector3 = LADLE + b * (OUT * 0.4 + Vector3(0, 0.44, 0))
		var thick: float = smoothstep(POUR - 0.25, POUR + 0.5, t) * (1.0 - smoothstep(FULL - 1.3, FULL - 0.4, t))
		_fall.visible = thick > 0.02
		if _fall.visible:  # it falls from the lip into the middle of the basin
			var foot := Vector3(BASIN.x, BASIN.y - 0.02, BASIN.z)
			var up: Vector3 = lip - foot
			var x: Vector3 = up.cross(Vector3.FORWARD).normalized()
			_fall.transform = Transform3D(Basis(x * thick, up, x.cross(up).normalized() * thick), foot + up * 0.5)
		_hot[0].set_shader_parameter("heat", smoothstep(POUR - 0.1, POUR + 0.5, t) * exp(-maxf(t - FULL, 0.0) / 3.0))
		_hot[1].set_shader_parameter("heat", 0.86 * exp(-maxf(t - FULL, 0.0) / 5.0))

	func _light(t: float) -> void:
		var full: float = smoothstep(POUR + 0.5, FULL, t)
		var warm: float = exp(-maxf(t - FULL, 0.0) / 3.6)
		_by_ladle.light_energy = lerpf(2.1, 0.5, smoothstep(FULL - 1.0, FULL + 6.0, t)) + 1.4 * _tip(t)
		_by_plate.light_energy = 4.6 * full * warm
		_by_plate.light_color = Color(1.0, 0.4, 0.14).lerp(Color(1.0, 0.72, 0.42), warm)
		_by_hand.light_color = Color(1.0, 0.45, 0.16)
		_by_hand.light_energy = 1.1 * smoothstep(11.0, 16.0, t)
		var dusk: float = lerpf(1.0, 0.45, smoothstep(2.0, 18.0, t))
		_panes.albedo_color = Color.WHITE * dusk
		sun.light_energy = 1.1 * dusk
		ambient(Color(0.42, 0.42, 0.56), lerpf(0.42, 0.26, 1.0 - dusk))

	func _eye(t: float) -> void:
		if calm:  # the whole plate from one place
			var g: float = glide(t)
			view(Vector3(lerpf(0.7, 0.3, g), 2.75, lerpf(3.7, 3.5, g)), Vector3(-0.3, TOP, 0.05), 50.0)
			return
		# Beside the child; then up, to see the iron run; then down again to the smallest hand.
		var a: float = smoothstep(3.6, 9.8, t)
		var b: float = smoothstep(8.8, 13.4, t)
		var c: float = smoothstep(12.8, 19.2, t)
		var eye: Vector3 = Vector3(0.8, 1.12, 2.7).lerp(Vector3(1.3, 2.35, 3.25), a).lerp(Vector3(0.25, 3.35, 2.75), b).lerp(Vector3(-0.35, 1.7, 2.35), c)
		var to: Vector3 = Vector3(-1.3, 0.62, 0.95).lerp(Vector3(-0.7, 0.55, -0.35), a).lerp(Vector3(-0.1, TOP, 0.1), b).lerp(SMALL, c)
		view(eye, to, lerpf(lerpf(44.0, 50.0, a), 37.0, c))

	func tick(t: float) -> void:
		if _by_hand == null:
			return
		_eye(t)
		_light(t)
		_pour(t)
		_town(t)
		_three(t)
		_rise(t)
		for m: ShaderMaterial in _mats:
			m.set_shader_parameter("now", t)
		_bed.set_shader_parameter("pressed", smoothstep(1.9, 2.7, t))


# --- Sounds (made on a worker thread) ------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"anvil_hands_hall": return StorySfx.wav(FaunaSounds.loopify(_hall(rng), 1.5), true)
		"anvil_hands_pour": return StorySfx.wav(_iron(rng))
		"anvil_hands_song": return StorySfx.wav(_song())
	return null


## A big, high room: its air, and a furnace breathing somewhere behind the wall.
static func _hall(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(12.5)
	var a: float = 0.0
	var c: float = 0.0
	var low: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.05
		c += (a - c) * 0.04
		low += (c - low) * 0.008
		b[i] = (c - low) * 1.9 * (0.75 + 0.25 * sin(TAU * t / 5.5))
	return b


## People talking low until the smallest hand is in; then nobody does. The iron falls and runs, and at
## last it ticks as it cools.
static func _iron(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	for w: Array in [[0.6, 196.0, 3], [1.2, 124.0, 4], [2.9, 232.0, 2], [3.4, 150.0, 3], [3.9, 310.0, 2]]:
		var at: float = w[0]
		for k: int in int(w[2]):
			StorySfx._v_syll(b, at, rng.randf_range(0.12, 0.2), float(w[1]) * rng.randf_range(0.92, 1.1), rng.randf_range(380.0, 640.0), 0.035)
			at += rng.randf_range(0.16, 0.25)
	var lp: float = 0.0
	var lp2: float = 0.0
	var hi: float = 0.0
	for i: int in range(int((POUR - 0.3) * StorySfx.RATE), int(13.0 * StorySfx.RATE)):
		var t: float = float(i) / StorySfx.RATE
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.09
		lp2 += (lp - lp2) * 0.05
		hi += (n - hi) * 0.4
		var fall: float = smoothstep(POUR - 0.3, POUR + 0.8, t) * (1.0 - smoothstep(FULL - 1.4, FULL + 0.2, t))
		var run: float = smoothstep(POUR + 0.3, FULL - 0.6, t) * (1.0 - smoothstep(FULL, 13.0, t))
		b[i] += lp2 * (1.9 * fall + 1.1 * run) + (n - hi) * 0.012 * run
	_ring(b, 2.1, 92.0, 0.2, 16.0)  # the smallest hand, patted into the sand
	var s: float = 10.0
	while s < 19.2:
		_ring(b, s, rng.randf_range(820.0, 1900.0), rng.randf_range(0.008, 0.026), rng.randf_range(24.0, 46.0))
		s += rng.randf_range(0.22, 0.8)
	return b


static func _ring(b: PackedFloat32Array, at_s: float, f: float, amp: float, fade: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	for i: int in mini(int(6.0 / fade * StorySfx.RATE), b.size() - at):
		var s: float = float(i) / StorySfx.RATE
		b[at + i] += sin(TAU * f * s) * exp(-s * fade) * minf(s * 300.0, 1.0) * amp


## One warm chord that comes in with the iron, deep first, and stays until the last hand glows alone.
static func _song() -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	for v: Array in [[73.4, POUR + 0.4, 0.5], [110.0, 7.2, 0.42], [146.8, 9.0, 0.34], [185.0, 10.8, 0.24], [220.0, 12.4, 0.2], [293.7, 13.8, 0.12], [370.0, 15.0, 0.07]]:
		var from: float = v[1]
		for d: float in [-0.3, 0.35]:
			var ph: float = 0.0
			var step: float = TAU * (float(v[0]) + d) / StorySfx.RATE
			for i: int in range(int(from * StorySfx.RATE), b.size()):
				var t: float = float(i) / StorySfx.RATE
				ph += step
				b[i] += (sin(ph) + 0.18 * sin(ph * 2.0)) * smoothstep(from, from + 4.0, t) * (1.0 - smoothstep(17.6, 19.9, t)) * float(v[2]) * 0.17
	return b
