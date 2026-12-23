extends RefCounted
## Anvil's third vision, at Tallstack: the miners' head office at the end of a wet day. The windows
## go out floor by floor, the last people leave by the gate, and one small window in the basement
## stays lit, because nobody told whoever counts down there.

const WET := "res://art/shaders/visions/anvil_office_wet.gdshader"
const GLASS := "res://art/shaders/visions/anvil_office_glass.gdshader"
const BEDS: Array = [["anvil_office_rain", -9.0, true], ["anvil_office_steps", -7.0, false], ["anvil_office_count", -4.5, false]]

## When each one steps out of the door, in seconds; the last had the lone window upstairs.
const LEAVE: Array[float] = [-19.0, -18.2, -13.5, -9.8, -9.1, -6.0, -3.0, -2.3, -0.4, 2.6, 3.3, 8.8]
const PACE: float = 1.42
const LAST_PACE: float = 1.55
const HALL_OFF: float = 10.6
const GATE_OFF: float = 16.9


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	var out := PackedStringArray([WET, GLASS, VisionKit.SKY, VisionKit.SHAFT, VisionKit.BEAST])
	for t: String in ["red_brick", "concrete_wall_008", "rusty_painted_metal"]:
		for m: String in ["diff", "nor_gl", "arm"]:
			out.append(AssetLib.TEX_DIR % [t, t, m])
	return out


class Set extends VisionScenes.Stage:
	const LEFT := -6.0      # the office front: z = 0, from here to the right
	const BAY := 3.6
	const BAYS := 7
	const FOOT := 1.35      # the stone foot with the basement windows in it
	const STOREY := 3.2
	const STOREYS := 4
	const DEPTH := 12.0
	const WALL := 0.34      # how deep the windows sit
	const LAST := 1         # the basement window that stays
	const LATE := 3         # the lone window on the third floor
	const GATE := Vector3(-9.1, 0, -0.6)
	const LAMP := Vector3(-9.1, 3.75, -0.6)
	const STACK := Vector3(33.0, 0, -30.0)
	const SUNS := Vector3(-0.66, 0.17, -1.0)
	const TOP := Color(0.13, 0.17, 0.26)
	const MID := Color(0.36, 0.27, 0.32)
	const LOW := Color(0.86, 0.42, 0.24)

	var _off: Array[Vector2] = []     # per window: second it goes out, chance; < -5 never lit
	var _tone: Array[Color] = []
	var _img: Image
	var _lit: ImageTexture
	var _wet: Array[ShaderMaterial] = []
	var _glass: ShaderMaterial
	var _sky: ShaderMaterial
	var _bulb: StandardMaterial3D
	var _halo: StandardMaterial3D
	var _hall: StandardMaterial3D
	var _brick: StandardMaterial3D
	var _stone: StandardMaterial3D
	var _paint: StandardMaterial3D
	var _walkers: Array[MultiMeshInstance3D] = []
	var _path: Curve3D
	var _gate_light: OmniLight3D
	var _hall_light: OmniLight3D
	var _last_light: OmniLight3D

	func _init() -> void:
		super()
		_rng.seed = 1931
		fog(Color(0.34, 0.28, 0.29), 0.0058)
		light_from(Vector3(-0.75, 0.75, 0.6), Color(0.72, 0.78, 1.0), 0.5)
		env.glow_intensity = 0.8
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 1.02
		_schedule()

	func steps() -> Array[Callable]:
		var out: Array[Callable] = [_materials, _glass_and_light, _heaven, _ground, _wall.bind(1), _wall.bind(2), _wall.bind(3), _wall.bind(4), _foot, _trim, _windows, _roof, _gate, _railings, _stack, _legs, _galleries, _far, _carts, _walk_way]
		for i: int in LEAVE.size():
			out.append(_person.bind(i))
		out.append_array([_air, _lamps])
		return out


	# --- When the lights go out

	func _schedule() -> void:
		for row: int in STOREYS + 1:
			var order: Array[int] = []
			for i: int in BAYS:
				order.append(i)
			for i: int in range(BAYS - 1, 0, -1):
				var j: int = _rng.randi_range(0, i)
				var o: int = order[i]
				order[i] = order[j]
				order[j] = o
			for i: int in BAYS:
				var top: int = STOREYS - row  # the top floor goes first
				var at: float = 0.7 + top * 1.75 + order[i] * 0.32 + r(-0.12, 0.12)
				if row == 0:
					at = 1000.0 if i == LAST else ([4.0, 0.0, -9.0, 5.9, -9.0, 2.2, -9.0][i] as float)
				elif row == STOREYS and i == LATE:
					at = 7.9
				elif [row, i] in [[4, 0], [3, 5], [2, 2], [1, 4]]:
					at = -9.0  # already dark
				_off.append(Vector2(at, _rng.randf()))
				_tone.append(Color(1.0, 0.62, 0.3) if row == 0 and i == LAST else Color(1.0, r(0.56, 0.7), r(0.24, 0.4)) * r(0.78, 1.0))

	func _on(at: float, t: float, fade: float = 1.1) -> float:
		return 1.0 - smoothstep(at, at + fade, t)

	func _show_lights(t: float) -> void:
		for row: int in STOREYS + 1:
			for i: int in BAYS:
				var k: int = row * BAYS + i
				_img.set_pixel(i, row, _tone[k] * _on(_off[k].x, t))
		_img.set_pixel(7, 0, Color(1.0, 0.72, 0.4) * _on(HALL_OFF, t, 1.3))
		_img.set_pixel(7, 1, Color(1.0, 0.7, 0.36) * _on(GATE_OFF, t, 1.5))
		_lit.update(_img)

	# --- Building it

	func _materials() -> void:
		_brick = AssetLib.pbr_material("red_brick", 0.42, Color(0.74, 0.6, 0.54), true)
		_stone = AssetLib.pbr_material("concrete_wall_008", 0.3, Color(0.78, 0.7, 0.62), true)
		_paint = AssetLib.pbr_material("rusty_painted_metal", 0.12, Color.WHITE, true)
		for m: StandardMaterial3D in [_brick, _stone, _paint]:
			m.vertex_color_use_as_albedo = true
			m.metallic = 0.0
			m.metallic_texture = null

	func _glass_and_light() -> void:
		_img = Image.create(8, STOREYS + 1, false, Image.FORMAT_RGBA8)
		_lit = ImageTexture.create_from_image(_img)
		_glass = VisionKit.mat(GLASS, {"lit": _lit})

	func _heaven() -> void:
		_sky = VisionKit.mat(VisionKit.SKY, {"sun_dir": SUNS, "sun2_dir": SUNS + Vector3(0.12, 0.05, 0.0), "sun_col": Color(1.0, 0.72, 0.5), "sun2_col": Color(1.0, 0.36, 0.16),
			"sun_power": 3.0, "sun_size": 0.026, "cloud": 0.7})
		add_child(VisionKit.dome(_sky))

	func _ground() -> void:
		var q := PlaneMesh.new()
		q.size = Vector2(260, 240)
		var m := _wet_mat({"rails": Vector4(8.4, 0.1, 1.45, 1.0)})
		add_child(VisionKit.node(q, m, Vector3.ZERO))
		# The pavement along the front, in long slabs.
		var s := VisionKit.Soup.new()
		_box(s, Vector3(LEFT - 1.0, -0.1, 0.0), Vector3(BAYS * BAY + 14.0, 0.2, 2.3), Color.WHITE)
		add_child(VisionKit.node(s.mesh(), _wet_mat({"sett": Vector2(1.15, 0.78), "stone": Color(0.33, 0.3, 0.28), "puddles": 0.5})))

	func _wet_mat(more: Dictionary) -> ShaderMaterial:
		var p: Dictionary = {"lit": _lit, "stone": Color(0.28, 0.25, 0.24), "front": Vector4(LEFT, BAY, FOOT, STOREY), "size": Vector2(BAYS, STOREYS), "gate_at": LAMP, "sun_dir": SUNS}
		p.merge(more)
		var m := VisionKit.mat(WET, p)
		_wet.append(m)
		return m

	func _quad(s: VisionKit.Soup, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
		var k: int = s.vert(a, n, col)
		s.vert(b, n, col)
		s.vert(c, n, col)
		s.vert(d, n, col)
		s._quad(k, k + 1, k + 2, k + 3)

	func _box(s: VisionKit.Soup, at: Vector3, size: Vector3, col: Color) -> void:
		_slab(s, Transform3D(Basis.from_scale(size), at + size * 0.5), col)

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

	func _rod(s: VisionKit.Soup, a: Vector3, b: Vector3, th: float, col: Color) -> void:
		var d: Vector3 = b - a
		var y: Vector3 = d.normalized()
		var x: Vector3 = (Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.BACK).cross(y).normalized()
		_slab(s, Transform3D(Basis(x * th, d, x.cross(y) * th), (a + b) * 0.5), col)

	func _bay_x(i: int) -> float:
		return LEFT + (i + 0.5) * BAY

	## One storey of brick, its windows let in under flat arches.
	func _wall(row: int) -> void:
		var s := VisionKit.Soup.new()
		var y0: float = FOOT + (row - 1) * STOREY
		var y1: float = y0 + STOREY
		var hw: float = 0.85
		var sill: float = y0 + 0.62
		var spring: float = y0 + 2.42
		for i: int in BAYS:
			var x: float = _bay_x(i)
			var tone := Color.WHITE * r(0.93, 1.05)
			var bottom: float = sill
			if row == 1 and i == 0:
				bottom = y0  # the door
			for sd: float in [-1.0, 1.0]:
				_quad(s, Vector3(x + sd * BAY * 0.5, y0, 0), Vector3(x + sd * hw, y0, 0), Vector3(x + sd * hw, y1, 0), Vector3(x + sd * BAY * 0.5, y1, 0), Vector3.BACK, tone)
				_quad(s, Vector3(x + sd * hw, bottom, 0), Vector3(x + sd * hw, bottom, -WALL), Vector3(x + sd * hw, spring, -WALL), Vector3(x + sd * hw, spring, 0), Vector3(-sd, 0, 0), tone * 0.8)
				# Brick piers between the bays, a hand proud.
				if sd > 0.0 or i == 0:
					var px: float = clampf(x + sd * BAY * 0.5 - 0.26, LEFT, LEFT + BAYS * BAY - 0.52)
					_box(s, Vector3(px, y0, 0), Vector3(0.52, STOREY - 0.12, 0.14), tone * 0.96)
			if bottom > y0:
				_quad(s, Vector3(x - hw, y0, 0), Vector3(x + hw, y0, 0), Vector3(x + hw, sill, 0), Vector3(x - hw, sill, 0), Vector3.BACK, tone)
			var prev := Vector3(x - hw, spring, 0)
			for k: int in range(1, 9):
				var u: float = k / 8.0
				var p := Vector3(x + lerpf(-hw, hw, u), spring + 0.22 * 4.0 * u * (1.0 - u), 0)
				var out := Vector3(0, 0, 0.05)
				var up := Vector3((p.x - x) * 0.12, 0.27, 0)
				var up0 := Vector3((prev.x - x) * 0.12, 0.27, 0)
				_quad(s, prev, p, Vector3(p.x, y1, 0), Vector3(prev.x, y1, 0), Vector3.BACK, tone)
				_quad(s, prev, p, p + Vector3(0, 0, -WALL), prev + Vector3(0, 0, -WALL), Vector3.DOWN, tone * 0.7)
				_quad(s, prev + out, p + out, p + up + out, prev + up0 + out, Vector3.BACK, tone * (0.72 if k % 2 == 0 else 0.62))
				_quad(s, prev + up0 + out, p + up + out, p + up, prev + up0, Vector3.UP, tone * 0.7)
				prev = p
		add_child(VisionKit.node(s.mesh(), _brick, Vector3.ZERO, true))

	## The stone foot of the house, with the small windows of the basement, and the steps to the door.
	func _foot() -> void:
		var s := VisionKit.Soup.new()
		var c := Color(0.72, 0.68, 0.66)
		var hw: float = 0.875
		for i: int in BAYS:
			var x: float = _bay_x(i)
			if i == 0:
				_quad(s, Vector3(x - BAY * 0.5, 0, 0.1), Vector3(x + BAY * 0.5, 0, 0.1), Vector3(x + BAY * 0.5, FOOT, 0.1), Vector3(x - BAY * 0.5, FOOT, 0.1), Vector3.BACK, c)
				continue
			for sd: float in [-1.0, 1.0]:
				_quad(s, Vector3(x + sd * BAY * 0.5, 0, 0.1), Vector3(x + sd * hw, 0, 0.1), Vector3(x + sd * hw, FOOT, 0.1), Vector3(x + sd * BAY * 0.5, FOOT, 0.1), Vector3.BACK, c)
				_quad(s, Vector3(x + sd * hw, 0.3, 0.1), Vector3(x + sd * hw, 0.3, -0.3), Vector3(x + sd * hw, 1.15, -0.3), Vector3(x + sd * hw, 1.15, 0.1), Vector3(-sd, 0, 0), c)
			_quad(s, Vector3(x - hw, 0, 0.1), Vector3(x + hw, 0, 0.1), Vector3(x + hw, 0.3, 0.1), Vector3(x - hw, 0.3, 0.1), Vector3.BACK, c)
			_quad(s, Vector3(x - hw, 1.15, 0.1), Vector3(x + hw, 1.15, 0.1), Vector3(x + hw, FOOT, 0.1), Vector3(x - hw, FOOT, 0.1), Vector3.BACK, c)
			_quad(s, Vector3(x - hw, 0.3, 0.1), Vector3(x + hw, 0.3, 0.1), Vector3(x + hw, 0.3, -0.3), Vector3(x - hw, 0.3, -0.3), Vector3.UP, c * 1.15)
			_quad(s, Vector3(x - hw, 1.15, 0.1), Vector3(x + hw, 1.15, 0.1), Vector3(x + hw, 1.15, -0.3), Vector3(x - hw, 1.15, -0.3), Vector3.DOWN, c * 0.7)
			_box(s, Vector3(x - hw - 0.12, 0.2, 0.1), Vector3(hw * 2.0 + 0.24, 0.1, 0.1), c * 1.1)
		_box(s, Vector3(LEFT - 0.06, FOOT - 0.1, 0.0), Vector3(BAYS * BAY + 0.12, 0.17, 0.2), c * 1.12)
		var dx: float = _bay_x(0)
		for k: int in 6:
			_box(s, Vector3(dx - 1.2, 0, 0.1), Vector3(2.4, FOOT * (6 - k) / 6.0, 0.34 * (k + 1)), c * (0.95 + 0.03 * (k % 2)))
		for sd: float in [-1.0, 1.0]:  # low walls beside the steps, and the door's stone surround
			_box(s, Vector3(dx + sd * 1.36 - 0.17, 0, 0.1), Vector3(0.34, 0.75, 2.1), c)
			_box(s, Vector3(dx + sd * 1.05 - 0.2, FOOT, 0.0), Vector3(0.4, 2.85, 0.2), c * 1.05)
		_box(s, Vector3(dx - 1.5, FOOT + 2.85, 0.0), Vector3(3.0, 0.24, 0.6), c * 1.08)
		add_child(VisionKit.node(s.mesh(), _stone, Vector3.ZERO, true))

	func _trim() -> void:
		var s := VisionKit.Soup.new()
		var c := Color(0.86, 0.8, 0.76)
		var wide: float = BAYS * BAY
		for row: int in range(1, STOREYS + 1):
			var y0: float = FOOT + (row - 1) * STOREY
			if row > 1:
				_box(s, Vector3(LEFT - 0.04, y0 - 0.12, 0), Vector3(wide + 0.08, 0.16, 0.2), c * 0.9)
			for i: int in BAYS:
				if row > 1 or i > 0:
					_box(s, Vector3(_bay_x(i) - 0.98, y0 + 0.5, -0.05), Vector3(1.96, 0.13, 0.2), c)
				_box(s, Vector3(_bay_x(i) - 0.13, y0 + 2.6, 0), Vector3(0.26, 0.4, 0.12), c)
		var roof: float = FOOT + STOREYS * STOREY
		_box(s, Vector3(LEFT - 0.1, roof - 0.12, 0), Vector3(wide + 0.2, 0.22, 0.26), c * 0.95)
		_box(s, Vector3(LEFT - 0.3, roof + 0.32, -0.1), Vector3(wide + 0.6, 0.2, 0.6), c)
		for i: int in BAYS * 6:
			_box(s, Vector3(LEFT + 0.15 + i * 0.6, roof + 0.1, 0), Vector3(0.26, 0.22, 0.38), c * 0.88)
		_box(s, Vector3(LEFT - 0.1, roof + 1.25, -0.42), Vector3(wide + 0.2, 0.12, 0.5), c)
		add_child(VisionKit.node(s.mesh(), _stone, Vector3.ZERO, true))

	func _windows() -> void:
		var s := VisionKit.Soup.new()
		for row: int in STOREYS + 1:
			for i: int in BAYS:
				if i == 0 and row < 2:
					continue
				var lo := Vector2(_bay_x(i) - 0.88, 0.3)
				var hi := Vector2(_bay_x(i) + 0.88, 1.15)
				var z: float = -0.24
				if row > 0:
					var y0: float = FOOT + (row - 1) * STOREY
					lo = Vector2(_bay_x(i) - 0.85, y0 + 0.62)
					hi = Vector2(_bay_x(i) + 0.85, y0 + 2.64)
					z = -WALL + 0.06
				_pane(s, lo, hi, z, Vector2(i, row), Color(_off[row * BAYS + i].y, r(0, 1), 0.2 if row == STOREYS and i == LATE else r(0, 1)))
		add_child(VisionKit.node(s.mesh(), _glass))
		# The hall behind the open door: a plain warm box.
		var h := VisionKit.Soup.new()
		var dx: float = _bay_x(0)
		var a := Vector3(dx - 1.9, FOOT, -2.6)
		var b := Vector3(dx + 1.9, FOOT + 2.8, -WALL)
		var w := Color(0.62, 0.5, 0.36)
		_quad(h, a, Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3.BACK, w)
		_quad(h, a, Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z), Vector3.RIGHT, w)
		_quad(h, Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), b, Vector3(b.x, b.y, a.z), Vector3.LEFT, w)
		_quad(h, a, Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3.UP, w * 0.5)
		_quad(h, Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), b, Vector3(a.x, b.y, b.z), Vector3.DOWN, w)
		_box(h, Vector3(dx - 0.95, FOOT, -2.58), Vector3(0.8, 2.1, 0.06), Color(0.2, 0.11, 0.07))
		_box(h, Vector3(dx + 0.2, FOOT, -2.58), Vector3(0.9, 0.95, 0.4), Color(0.24, 0.13, 0.08))
		_hall = StandardMaterial3D.new()
		_hall.vertex_color_use_as_albedo = true
		_hall.roughness = 0.95
		add_child(VisionKit.node(h.mesh(), _hall))

	func _pane(s: VisionKit.Soup, lo: Vector2, hi: Vector2, z: float, cell: Vector2, chance: Color) -> void:
		var k: int = s.vert(Vector3(lo.x, lo.y, z), Vector3.BACK, chance, Vector2(0, 1), cell)
		s.vert(Vector3(hi.x, lo.y, z), Vector3.BACK, chance, Vector2(1, 1), cell)
		s.vert(Vector3(hi.x, hi.y, z), Vector3.BACK, chance, Vector2(1, 0), cell)
		s.vert(Vector3(lo.x, hi.y, z), Vector3.BACK, chance, Vector2(0, 0), cell)
		s._quad(k, k + 1, k + 2, k + 3)

	## The rest of the block: its ends, parapet and chimneys, and the works wall to the right.
	func _roof() -> void:
		var s := VisionKit.Soup.new()
		var roof: float = FOOT + STOREYS * STOREY
		var right: float = LEFT + BAYS * BAY
		var c := Color.WHITE * 0.92
		for x: float in [LEFT, right]:
			_quad(s, Vector3(x, 0, 0), Vector3(x, 0, -DEPTH), Vector3(x, roof + 1.25, -DEPTH), Vector3(x, roof + 1.25, 0), Vector3(signf(x - 1.0), 0, 0), c)
		_box(s, Vector3(LEFT, roof, -0.35), Vector3(right - LEFT, 1.25, 0.35), c)
		for i: int in 4:
			var x: float = LEFT + 2.4 + i * 6.2
			_box(s, Vector3(x, roof, -4.7), Vector3(1.9, 4.9, 0.9), c * 0.85)
			_box(s, Vector3(x - 0.12, roof + 4.9, -4.82), Vector3(2.14, 0.22, 1.14), c * 0.7)
			for k: int in 3:
				_box(s, Vector3(x + 0.2 + k * 0.58, roof + 5.1, -4.4), Vector3(0.3, 0.55, 0.3), Color(0.9, 0.6, 0.45))
		_box(s, Vector3(right, 0, -0.6), Vector3(34, 3.4, 0.4), c * 0.85)
		for i: int in 7:
			_box(s, Vector3(right + 1.0 + i * 4.6, 0, -0.7), Vector3(0.7, 3.6, 0.6), c * 0.8)
		add_child(VisionKit.node(s.mesh(), _brick, Vector3.ZERO, true))
		var t := VisionKit.Soup.new()
		_box(t, Vector3(right, 3.4, -0.7), Vector3(34, 0.16, 0.6), Color(0.7, 0.66, 0.62))
		for k: int in 2:  # rain pipes
			var x: float = [LEFT + BAY * 2.0, LEFT + BAY * 5.0][k]
			_rod(t, Vector3(x + 0.36, 0.1, 0.16), Vector3(x + 0.36, roof + 0.1, 0.16), 0.11, Color(0.25, 0.24, 0.25))
		# Slates behind the parapet, and a row of dark dormers.
		var slate := Color(0.36, 0.38, 0.46)
		var e0 := Vector3(LEFT, roof + 0.7, -0.4)
		var e1 := Vector3(right, roof + 0.7, -0.4)
		var r0 := Vector3(LEFT + 3.4, roof + 4.0, -4.4)
		var r1 := Vector3(right - 3.4, roof + 4.0, -4.4)
		_quad(t, e0, e1, r1, r0, Vector3(0, 1, 1).normalized(), slate)
		for q: Array in [[e0, r0, -1.0], [e1, r1, 1.0]]:
			var back := Vector3((q[0] as Vector3).x, roof + 0.7, -9.0)
			_quad(t, q[0], q[1], q[1], back, Vector3(q[2], 1, 0).normalized(), slate)
		for i: int in 6:
			var x: float = LEFT + BAY * (i + 1)
			_box(t, Vector3(x - 0.62, roof + 1.0, -2.6), Vector3(1.24, 1.6, 1.5), slate * 1.25)
			_box(t, Vector3(x - 0.4, roof + 1.55, -1.12), Vector3(0.8, 0.85, 0.05), slate * 0.25)
			for sd: float in [-1.0, 1.0]:
				_quad(t, Vector3(x + sd * 0.78, roof + 2.55, -1.0), Vector3(x + sd * 0.78, roof + 2.55, -4.0), Vector3(x, roof + 3.2, -4.0), Vector3(x, roof + 3.2, -1.0), Vector3(sd * 0.6, 1, 0).normalized(), slate)
			_quad(t, Vector3(x - 0.7, roof + 2.58, -1.08), Vector3(x + 0.7, roof + 2.58, -1.08), Vector3(x, roof + 3.16, -1.08), Vector3(x, roof + 3.16, -1.08), Vector3.BACK, slate * 1.25)
		add_child(VisionKit.node(t.mesh(), _stone, Vector3.ZERO, true))

	## Two ore tubs left on the tram lines for the night.
	func _carts() -> void:
		var s := VisionKit.Soup.new()
		var rust := Color(0.5, 0.36, 0.28)
		for i: int in 2:
			var c := Vector3(16.6 + i * 3.1, 0, 8.4 + 0.725 + 0.1 * (16.6 + i * 3.1))
			var turn := Transform3D(Basis(Vector3.UP, -0.1), c)
			for sd: float in [-1.0, 1.0]:  # sloping sides, open at the top
				var lo: float = 0.42 * sd
				var hi: float = 0.85 * sd
				for face: float in [1.0, -1.0]:
					_quad(s, turn * Vector3(-0.85, 0.62, lo), turn * Vector3(0.85, 0.62, lo), turn * Vector3(1.2, 1.55, hi), turn * Vector3(-1.2, 1.55, hi), turn.basis * Vector3(0, -0.4 * face, sd * face).normalized(), rust)
					_quad(s, turn * Vector3(0.85 * sd, 0.62, -0.42), turn * Vector3(0.85 * sd, 0.62, 0.42), turn * Vector3(1.2 * sd, 1.55, 0.85), turn * Vector3(1.2 * sd, 1.55, -0.85), turn.basis * Vector3(sd * face, -0.35 * face, 0).normalized(), rust * 0.9)
				_rod(s, turn * Vector3(-1.24, 1.56, hi), turn * Vector3(1.24, 1.56, hi), 0.09, rust * 0.8)
				_rod(s, turn * Vector3(1.2 * sd, 1.56, -0.88), turn * Vector3(1.2 * sd, 1.56, 0.88), 0.09, rust * 0.8)
				_rod(s, turn * Vector3(-1.2, 0.5, 0.36 * sd), turn * Vector3(1.2, 0.5, 0.36 * sd), 0.16, IRON * 2.0)
				for x: float in [-0.62, 0.62]:
					for k: int in 6:  # a wheel of twelve sides
						_slab(s, turn * Transform3D(Basis(Vector3.BACK, PI * k / 6.0) * Basis.from_scale(Vector3(0.56, 0.15, 0.09)), Vector3(x, 0.29, 0.72 * sd)), IRON * 2.0)
			_quad(s, turn * Vector3(-1.12, 1.35, -0.76), turn * Vector3(1.12, 1.35, -0.76), turn * Vector3(1.12, 1.35, 0.76), turn * Vector3(-1.12, 1.35, 0.76), Vector3.UP, Color(0.2, 0.15, 0.13))
			_rod(s, turn * Vector3(-1.7, 0.5, 0), turn * Vector3(-1.2, 0.5, 0), 0.08, IRON * 2.0)
		add_child(VisionKit.node(s.mesh(), _paint, Vector3.ZERO, true))

	const IRON := Color(0.1, 0.095, 0.1)

	## Brick piers, stone caps, and iron leaves standing open.
	func _gate() -> void:
		var s := VisionKit.Soup.new()
		var t := VisionKit.Soup.new()
		var c := Color.WHITE * 0.9
		var stone := Color(0.8, 0.74, 0.7)
		for sd: float in [-1.0, 1.0]:
			var x: float = GATE.x + sd * 2.1
			_box(s, Vector3(x - 0.36, 0, GATE.z - 0.36), Vector3(0.72, 3.0, 0.72), c)
			_box(t, Vector3(x - 0.48, 3.0, GATE.z - 0.48), Vector3(0.96, 0.18, 0.96), stone)
			t.loft([[Vector3(x, 3.16, GATE.z), 0.16, 0.16], [Vector3(x, 3.3, GATE.z), 0.2, 0.2], [Vector3(x, 3.5, GATE.z), 0.26, 0.26], [Vector3(x, 3.7, GATE.z), 0.1, 0.1]], Vector3.RIGHT, 12, Vector2.ZERO, Vector2.ZERO, 0.0, stone, true)
		_box(s, Vector3(GATE.x + 2.4, 0, GATE.z - 0.2), Vector3(LEFT - GATE.x - 2.4, 2.3, 0.4), c)
		_box(t, Vector3(GATE.x + 2.4, 2.3, GATE.z - 0.26), Vector3(LEFT - GATE.x - 2.4, 0.14, 0.52), stone)
		_box(s, Vector3(-48, 0, GATE.z - 0.18), Vector3(48.0 + GATE.x - 2.4, 0.75, 0.36), c)
		_box(t, Vector3(-48, 0.75, GATE.z - 0.24), Vector3(48.0 + GATE.x - 2.4, 0.1, 0.48), stone)
		add_child(VisionKit.node(s.mesh(), _brick, Vector3.ZERO, true))
		add_child(VisionKit.node(t.mesh(), _stone, Vector3.ZERO, true))

	func _railings() -> void:
		var s := VisionKit.Soup.new()
		for i: int in 62:
			var x: float = GATE.x - 2.6 - i * 0.27
			_rod(s, Vector3(x, 0.8, GATE.z), Vector3(x, 2.25, GATE.z), 0.035, IRON)
		for y: float in [1.0, 2.1]:
			_rod(s, Vector3(GATE.x - 2.4, y, GATE.z), Vector3(GATE.x - 19.5, y, GATE.z), 0.05, IRON)
		for sd: float in [-1.0, 1.0]:  # the leaves, folded back into the lane
			var h := Vector3(GATE.x + sd * 1.72, 0.12, GATE.z - 0.1)
			var d := Vector3(sd * 0.22, 0, -0.975) * 1.65
			for k: int in 9:
				var a: Vector3 = h + d * (k / 8.0)
				_rod(s, a, a + Vector3(0, 2.1 + 0.35 * (1.0 - k / 8.0), 0), 0.04, IRON)
			for y: float in [0.1, 1.1, 1.95]:
				_rod(s, h + Vector3(0, y, 0), h + d + Vector3(0, y, 0), 0.055, IRON)
		# The arch over it, with the lamp hanging from its crown.
		var prev := Vector3(GATE.x - 2.1, 3.2, GATE.z)
		for k: int in range(1, 13):
			var u: float = k / 12.0
			var p := Vector3(GATE.x + lerpf(-2.1, 2.1, u), 3.2 + 1.25 * sin(PI * u), GATE.z)
			_rod(s, prev, p, 0.07, IRON)
			_rod(s, prev + Vector3(0, 0.22, 0), p + Vector3(0, 0.22, 0), 0.05, IRON)
			_rod(s, p, p + Vector3(0, 0.22, 0), 0.04, IRON)
			prev = p
		_rod(s, LAMP + Vector3(0, 0.22, 0), LAMP + Vector3(0, 0.75, 0), 0.035, IRON)
		s.loft([[LAMP + Vector3(0, 0.32, 0), 0.05, 0.05], [LAMP + Vector3(0, 0.24, 0), 0.12, 0.12], [LAMP + Vector3(0, 0.12, 0), 0.32, 0.32], [LAMP + Vector3(0, 0.09, 0), 0.33, 0.33]], Vector3.RIGHT, 12, Vector2.ZERO, Vector2.ZERO, 0.0, IRON, true)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.45
		add_child(VisionKit.node(s.mesh(), m, Vector3.ZERO, true))

	## The great stack: courses of plate, orange bands and two galleries, up into the cloud.
	func _stack() -> void:
		var s := VisionKit.Soup.new()
		var tall: float = 118.0
		var segs: int = 28
		var rings: Array[Vector3] = [Vector3(10.2, 0, 0), Vector3(10.2, 3, 0), Vector3(8.6, 3.1, 0), Vector3(8.6, 3.7, 0)]  # radius, height, tone
		for k: int in 20:
			var y: float = 3.7 + k * 5.9
			var rr: float = lerpf(7.0, 5.6, y / tall)
			var tone: float = 2.0 if k in [3, 9, 15] else 1.0
			rings.append_array([Vector3(rr, y, tone), Vector3(rr, y + 5.5, tone), Vector3(rr + 0.2, y + 5.55, 1), Vector3(rr + 0.2, y + 5.9, 1)])
		for g: float in [26.0, 62.0]:
			for i: int in rings.size():
				if rings[i].y > g:
					var rr: float = rings[i].x
					rings.insert(i, Vector3(rr, g + 0.4, 3))
					rings.insert(i, Vector3(rr + 2.3, g + 0.4, 3))
					rings.insert(i, Vector3(rr + 2.3, g, 3))
					rings.insert(i, Vector3(rr, g - 1.2, 3))
					break
		var tones: Array[Color] = [Color(0.5, 0.47, 0.45), Color(0.86, 0.72, 0.52), Color(0.8, 0.36, 0.16), Color(0.3, 0.27, 0.27)]
		for i: int in rings.size() - 1:
			var a: Vector3 = rings[i]
			var b: Vector3 = rings[i + 1]
			var slope := Vector2(b.y - a.y, a.x - b.x).normalized()
			var first: int = s.v.size()
			for k: int in segs + 1:
				var w: float = TAU * k / segs
				var d := Vector3(cos(w), 0, sin(w))
				var n: Vector3 = (d * slope.x + Vector3.UP * slope.y).normalized()
				s.vert(STACK + d * a.x + Vector3(0, a.y, 0), n, tones[int(a.z)])
				s.vert(STACK + d * b.x + Vector3(0, b.y, 0), n, tones[int(a.z)])
			for k: int in segs:
				var p: int = first + k * 2
				s._quad(p, p + 2, p + 3, p + 1)
		add_child(VisionKit.node(s.mesh(), _stone, Vector3.ZERO, true))

	## Its four lattice legs.
	func _legs() -> void:
		var s := VisionKit.Soup.new()
		var orange := Color(0.62, 0.32, 0.18)
		for k: int in 4:
			var a: float = TAU * k / 4.0 + 0.5
			var d := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-d.z, 0, d.x)
			var foot: Vector3 = STACK + d * 19.0
			var top: Vector3 = STACK + d * 7.4 + Vector3(0, 40, 0)
			for j: int in 8:
				var p: Vector3 = foot.lerp(top, j / 8.0)
				var q: Vector3 = foot.lerp(top, (j + 1) / 8.0)
				var w0: float = lerpf(2.0, 0.9, j / 8.0)
				var w1: float = lerpf(2.0, 0.9, (j + 1) / 8.0)
				for sg: float in [-1.0, 1.0]:
					_rod(s, p + side * w0 * sg, q + side * w1 * sg, 0.36, orange)
				_rod(s, p + side * w0, q - side * w1, 0.17, orange * 0.8)
				_rod(s, p - side * w0, q + side * w1, 0.17, orange * 0.8)
		add_child(VisionKit.node(s.mesh(), _stone, Vector3.ZERO, true))

	## The rails of its galleries, and the pipes over the yard.
	func _galleries() -> void:
		var s := VisionKit.Soup.new()
		var orange := Color(0.62, 0.32, 0.18)
		for g: float in [26.4, 62.4]:
			var rr: float = lerpf(7.0, 5.6, g / 118.0) + 2.2
			for k: int in 28:
				var a: float = TAU * k / 28.0
				var b: float = TAU * (k + 1) / 28.0
				var p: Vector3 = STACK + Vector3(cos(a) * rr, g, sin(a) * rr)
				var q: Vector3 = STACK + Vector3(cos(b) * rr, g, sin(b) * rr)
				_rod(s, p, p + Vector3(0, 1.2, 0), 0.09, orange)
				_rod(s, p + Vector3(0, 1.2, 0), q + Vector3(0, 1.2, 0), 0.09, orange)
		for k: int in 2:  # a pipe bridge from the works into the back of the office
			var z: float = -9.0 - k * 1.4
			_rod(s, Vector3(LEFT + BAYS * BAY - 1.0, 8.4 + k * 0.3, z), Vector3(60, 8.4 + k * 0.3, z), 0.8, Color(0.5, 0.4, 0.33))
		for i: int in 5:
			_rod(s, Vector3(25.0 + i * 8.0, 0, -9.7), Vector3(25.0 + i * 8.0, 8.0, -9.7), 0.4, orange * 0.8)
		add_child(VisionKit.node(s.mesh(), _stone, Vector3.ZERO, true))

	## The works town beyond the gate: roofs, sheds and lesser chimneys, soft in the wet air.
	func _far() -> void:
		var s := VisionKit.Soup.new()
		var c := Color(0.5, 0.36, 0.32)
		for i: int in 18:  # terraces down both sides of the lane
			var sd: float = -1.0 if i % 2 == 0 else 1.0
			var z: float = -20.0 - floorf(i / 2.0) * 9.5
			var x: float = -13.0 + sd * 8.0 + z * 0.1 - (4.0 if sd < 0.0 else 0.0)
			var h: float = 5.2 + r(-0.4, 0.8)
			_box(s, Vector3(x - 4.0, 0, z - 9.3), Vector3(8.0, h, 9.3), c)
			for q: float in [-1.0, 1.0]:
				_quad(s, Vector3(x + q * 4.2, h, z), Vector3(x + q * 4.2, h, z - 9.3), Vector3(x, h + 2.7, z - 9.3), Vector3(x, h + 2.7, z), Vector3(q, 1.4, 0).normalized(), c * 0.6)
			var k: int = s.vert(Vector3(x - 4.0, h, z), Vector3.BACK, c)
			s.vert(Vector3(x + 4.0, h, z), Vector3.BACK, c)
			s.vert(Vector3(x, h + 2.7, z), Vector3.BACK, c)
			s._face(k, k + 1, k + 2, Vector3.BACK)
			_box(s, Vector3(x - 0.6, h + 1.8, z - 2.2), Vector3(1.2, 2.4, 0.9), c * 0.8)
		for g: Array in [[-62.0, -120.0, 44.0], [-49.0, -135.0, 36.0], [-88.0, -110.0, 52.0], [-20.0, -170.0, 60.0], [-104.0, -150.0, 40.0]]:
			var at := Vector3(g[0], 0, g[1])
			var h: float = g[2]
			s.loft([[at, 3.4, 3.4], [at + Vector3(0, h * 0.5, 0), 2.7, 2.7], [at + Vector3(0, h - 1.5, 0), 2.2, 2.2], [at + Vector3(0, h, 0), 2.7, 2.7]], Vector3.RIGHT, 12, Vector2.ZERO, Vector2.ZERO, 0.0, c * 0.9, true)
		for i: int in 5:  # a mill with a saw-tooth roof
			var x: float = -96.0 + i * 11.0
			_box(s, Vector3(x, 0, -118), Vector3(11, 11, 20), c * 0.8)
			var k: int = s.vert(Vector3(x, 11, -98), Vector3.BACK, c * 0.8)
			s.vert(Vector3(x + 11, 11, -98), Vector3.BACK, c * 0.8)
			s.vert(Vector3(x + 11, 16, -98), Vector3.BACK, c * 0.8)
			s._face(k, k + 1, k + 2, Vector3.BACK)
		add_child(VisionKit.node(s.mesh(), _brick))

	# --- The people

	const COATS: Array[Color] = [Color(0.3, 0.28, 0.29), Color(0.38, 0.29, 0.22), Color(0.22, 0.26, 0.32), Color(0.36, 0.2, 0.17), Color(0.3, 0.31, 0.25)]
	const BROLLY: Array[Color] = [Color(0.17, 0.17, 0.19), Color(0.42, 0.14, 0.12), Color(0.17, 0.17, 0.2), Color(0.2, 0.28, 0.33)]

	func _walk_way() -> void:
		_path = Curve3D.new()
		var dx: float = _bay_x(0)
		for p: Array in [[Vector3(dx + 1.5, FOOT, -1.7), Vector3(-0.6, 0, 0.3)], [Vector3(dx, FOOT, -0.3), Vector3(0, 0, 0.5)], [Vector3(dx, FOOT, 0.35), Vector3(0, 0, 0.2)], [Vector3(dx - 0.1, 0.1, 2.1), Vector3(-0.1, 0, 0.35)],
			[Vector3(dx - 1.6, 0.0, 2.9), Vector3(-0.7, 0, 0.0)], [Vector3(GATE.x + 0.3, 0, GATE.z + 0.9), Vector3(-0.5, 0, -0.9)], [Vector3(GATE.x - 0.5, 0, GATE.z - 4.0), Vector3(-0.1, 0, -1.5)], [Vector3(GATE.x - 8.5, 0, -90), Vector3(-1, 0, -6)]]:
			_path.add_point(p[0], -(p[1] as Vector3), p[1])

	func _person(i: int) -> void:
		var coat: Color = COATS[i % COATS.size()]
		var skirt: bool = i in [1, 4, 7, 10]
		var under: bool = i % 5 != 3  # most have an umbrella, some turn a collar up
		var m := VisionKit.mat(VisionKit.BEAST, {"mode": 1, "many": true, "body_len": 1.7, "back": Color.WHITE, "mottle": 0.0, "rough": 0.8, "rim": 1.2})
		var one: Array[Transform3D] = [Transform3D()]
		var body := VisionKit.settler(1 if skirt else 0, coat, coat * 0.8 if skirt else Color(0.16, 0.16, 0.18), Color(0.16, 0.12, 0.1), 0.7 if under else 0.0)
		var n := VisionKit.many(_dressed(body, coat, skirt, under, BROLLY[i % BROLLY.size()]), m, one, PackedColorArray([Color(r(0, TAU), 0.34, 0.006, 4.75)]))
		n.custom_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 3.2, 2))
		n.set_meta("side", (0.55 if skirt else 0.0) + r(-0.12, 0.12))
		add_child(n)
		_walkers.append(n)

	## What they carry: a coat to the knee, a hat, a case, an umbrella.
	func _dressed(body: ArrayMesh, coat: Color, skirt: bool, under: bool, cloth: Color) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var arr: Array = body.surface_get_arrays(0)
		s.v = arr[Mesh.ARRAY_VERTEX]
		s.n = arr[Mesh.ARRAY_NORMAL]
		s.c = arr[Mesh.ARRAY_COLOR]
		s.uv = arr[Mesh.ARRAY_TEX_UV]
		s.uv2 = arr[Mesh.ARRAY_TEX_UV2]
		s.idx = arr[Mesh.ARRAY_INDEX]
		var z2 := Vector2.ZERO
		if not skirt:
			s.loft([[Vector3(0, 1.42, 0), 0.17, 0.12], [Vector3(0, 1.12, 0), 0.185, 0.14], [Vector3(0, 0.85, 0), 0.215, 0.18], [Vector3(0, 0.5, -0.01), 0.245, 0.225]], Vector3.RIGHT, 12, z2, z2, 0.0, coat, true)
			s.loft([[Vector3(0, 1.68, 0), 0.155, 0.17], [Vector3(0, 1.69, 0), 0.15, 0.165], [Vector3(0, 1.71, 0), 0.098, 0.11], [Vector3(0, 1.8, 0), 0.085, 0.1]], Vector3.RIGHT, 12, z2, z2, 0.0, coat * 0.6, true)
			_box(s, Vector3(-0.33, 0.45, -0.17), Vector3(0.08, 0.27, 0.36), Color(0.24, 0.15, 0.1))
		if under:
			var hand := Vector3(0.25, 1.38, 0.27)
			var tip := Vector3(0.1, 2.3, 0.1)
			_rod(s, hand - Vector3(0, 0.1, 0), tip, 0.022, Color(0.2, 0.17, 0.15))
			var axis: Vector3 = (tip - hand).normalized()
			var x: Vector3 = axis.cross(Vector3.BACK).normalized()
			var z: Vector3 = x.cross(axis)
			var last: int = 4
			for face: float in [1.0, -1.0]:  # the cloth from above and from below
				var first: int = s.v.size()
				for j: int in last + 1:
					var u: float = float(j) / last
					for k: int in 17:
						var a: float = TAU * k / 16.0
						var rib: float = 1.0 if k % 2 == 0 else lerpf(1.0, 0.93, u)
						var d: Vector3 = x * cos(a) + z * sin(a)
						s.vert(tip + d * 0.56 * u * rib - axis * (0.3 * u * u + (0.0 if k % 2 == 0 else -0.035 * u)), (axis + d * u * 0.8).normalized() * face, cloth * (1.0 if face > 0.0 else 0.6))
				for j: int in last:
					for k: int in 16:
						var p: int = first + j * 17 + k
						s._quad(p, p + 1, p + 18, p + 17)
		return s.mesh()

	# --- Air and lamps

	func _air() -> void:
		for g: Array in [
			# where, size, how thick, near fade
			[Vector3(-22, 5, -16), Vector2(60, 14), 0.4], [Vector3(-26, 8, -58), Vector2(110, 26), 0.55], [Vector3(-30, 14, -108), Vector2(190, 44), 0.6],
			[Vector3(36, 5, -14), Vector2(60, 13), 0.35], [Vector3(30, 52, -20), Vector2(90, 40), 0.6],
		]:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 2, "color": Color(0.5, 0.36, 0.35, float(g[2])), "speed": 0.012, "seed": r(0, 1), "near_m": 9.0})
			add_child(VisionKit.card(g[1], m, Transform3D(Basis(), g[0])))
		var p := CPUParticles3D.new()  # fine rain
		p.amount = 420
		p.lifetime = 1.5
		p.preprocess = 3.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(13, 0.5, 9)
		p.position = Vector3(2, 9.5, 11)
		p.direction = Vector3(-0.08, -1, 0)
		p.spread = 1.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 6.0
		p.initial_velocity_max = 7.5
		var q := QuadMesh.new()
		q.size = Vector2(0.009, 0.42)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		pm.albedo_color = Color(0.74, 0.72, 0.78, 0.34)
		pm.albedo_texture = VisionScenes.soft_dot()
		q.material = pm
		p.mesh = q
		add_child(p)

	func _lamps() -> void:
		var sp := SphereMesh.new()
		sp.radius = 0.13
		sp.height = 0.24
		sp.radial_segments = 12
		sp.rings = 6
		_bulb = StandardMaterial3D.new()
		_bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		add_child(VisionKit.node(sp, _bulb, LAMP))
		var glow := QuadMesh.new()  # the wet air round it
		glow.size = Vector2(4.6, 4.6)
		_halo = StandardMaterial3D.new()
		_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_halo.albedo_texture = VisionScenes.soft_dot()
		add_child(VisionKit.node(glow, _halo, LAMP + Vector3(0, 0, 0.2)))
		_gate_light = _omni(LAMP + Vector3(0, -0.1, 0.3), Color(1.0, 0.7, 0.4), 10.0)
		_hall_light = _omni(Vector3(_bay_x(0), FOOT + 2.2, -0.9), Color(1.0, 0.74, 0.44), 6.5)
		_last_light = _omni(Vector3(_bay_x(LAST), 0.8, 0.75), Color(1.0, 0.66, 0.34), 4.5)

	func _omni(at: Vector3, col: Color, reach: float) -> OmniLight3D:
		var l := OmniLight3D.new()
		l.position = at
		l.light_color = col
		l.omni_range = reach
		l.omni_attenuation = 1.2
		add_child(l)
		return l

	## Where the shadow in the basement is: along the shelf, a pause, and back.
	func _busy(t: float) -> float:
		var u: float = pingpong(t * 0.16 + 0.35, 1.0)
		return lerpf(-0.8, 0.8, smoothstep(0.12, 0.88, u)) + 0.05 * sin(t * 1.9)

	func tick(t: float) -> void:
		var u: float = glide(t)
		var near: float = smoothstep(0.35, 1.0, u)
		view(Vector3(lerpf(8.2, 5.6, u) - 2.6 * near, lerpf(1.75, 1.2, near), lerpf(29.0, 24.0, u) - 14.2 * near),
			Vector3(lerpf(5.6, -1.55, near), lerpf(6.9, 1.2, near), 0.0), lerpf(54.0, 39.0, near))
		if _last_light == null:
			return
		_show_lights(t)
		# The day goes too.
		var dusk: float = lerpf(1.0, 0.58, smoothstep(0.0, 18.0, t))
		ambient(Color(0.5, 0.52, 0.72), 0.55 * lerpf(1.0, 0.62, 1.0 - dusk))
		sun.light_energy = 0.55 * dusk
		env.fog_light_energy = dusk
		_sky.set_shader_parameter("sky_top", TOP * dusk)
		_sky.set_shader_parameter("sky_mid", MID * dusk)
		_sky.set_shader_parameter("sky_low", LOW * dusk)
		_sky.set_shader_parameter("cloud_lit", Color(0.72, 0.42, 0.36) * dusk)
		_sky.set_shader_parameter("cloud_dark", Color(0.2, 0.18, 0.24) * dusk)
		_glass.set_shader_parameter("sky", Color(0.34, 0.36, 0.5) * dusk)
		_glass.set_shader_parameter("shade_x", _busy(t))
		for m: ShaderMaterial in _wet:
			m.set_shader_parameter("dusk", dusk)
			m.set_shader_parameter("sky_top", TOP * dusk)
			m.set_shader_parameter("sky_low", LOW * dusk * 0.8)
		var g: float = _on(GATE_OFF, t, 1.5)
		_bulb.albedo_color = Color(0.05, 0.045, 0.04).lerp(Color(1.0, 0.72, 0.4) * 3.6, g)
		_gate_light.light_energy = 3.0 * g
		_halo.albedo_color = Color(1.0, 0.62, 0.32) * 0.42 * g
		var hall: float = _on(HALL_OFF, t, 1.3)
		_hall_light.light_energy = 2.6 * hall
		_hall.albedo_color = Color.WHITE * lerpf(0.1, 1.0, hall)
		_last_light.light_energy = 1.5
		for i: int in _walkers.size():
			var n: MultiMeshInstance3D = _walkers[i]
			var s: float = (t - LEAVE[i]) * (PACE if i < LEAVE.size() - 1 else LAST_PACE)
			n.visible = s > 0.0 and s < _path.get_baked_length() - 1.0
			if n.visible:
				var a: Vector3 = _path.sample_baked(s, true)
				var d: Vector3 = _path.sample_baked(s + 0.25, true) - _path.sample_baked(maxf(s - 0.25, 0.0), true)
				var yaw: float = atan2(d.x, d.z)
				var beside := Vector3(cos(yaw), 0, -sin(yaw)) * float(n.get_meta("side")) * smoothstep(3.0, 7.0, s)
				n.transform = Transform3D(Basis(Vector3.UP, yaw), a + beside)


# --- Sounds (made on a worker thread) ------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"anvil_office_rain": return StorySfx.wav(FaunaSounds.loopify(_rain(rng), 1.0), true)
		"anvil_office_steps": return StorySfx.wav(_steps(rng))
		"anvil_office_count": return StorySfx.wav(_count(rng))
	return null


## Fine rain on stone, and a gutter that drips.
static func _rain(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(9.0)
	var lo: float = 0.0
	var hi: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		var n: float = rng.randf_range(-1.0, 1.0)
		hi += (n - hi) * 0.38
		lo += (hi - lo) * 0.09
		b[i] = (hi - lo) * 0.055 * (0.85 + 0.15 * sin(TAU * t / 4.5)) + lo * 0.12
	for k: int in 34:
		_knock(b, rng.randf_range(0.2, 8.6), rng.randf_range(900.0, 2100.0), 55.0, rng.randf_range(0.006, 0.026), 0.0, rng)
	return b


## Shoes on wet stone, each pair fading down the lane; the last is alone. Then the gate lamp's switch.
static func _steps(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	for at: float in LEAVE:
		var t: float = maxf(at + 0.9, 0.05)
		var beat: float = 0.66 * rng.randf_range(0.97, 1.03)
		while t < minf(at + 16.0, 19.5):
			var gone: float = t - at
			var amp: float = 0.1 * exp(-maxf(gone - 3.0, 0.0) * 0.2) * rng.randf_range(0.75, 1.1)
			_knock(b, t, rng.randf_range(150.0, 215.0), 48.0, amp, 0.8, rng)
			_knock(b, t + 0.07, rng.randf_range(240.0, 330.0), 70.0, amp * 0.4, 0.9, rng)
			t += beat
	_knock(b, GATE_OFF, 420.0, 60.0, 0.05, 0.6, rng)
	return b


## Down in the basement: an old adding machine at its steady work, heard once the street is quiet.
static func _count(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var t: float = 8.0
	var k: int = 0
	while t < 19.4:
		var g: float = smoothstep(7.5, 17.0, t)
		if k % 6 == 5:  # the lever comes over, and a small bell a long way in
			_knock(b, t, 105.0, 17.0, 0.12 * g, 0.35, rng)
			_knock(b, t + 0.2, 1320.0, 4.5, 0.011 * g, 0.0, rng)
			t += 0.95
		else:
			_knock(b, t, 340.0 + 24.0 * (k % 3), 62.0, 0.075 * g, 0.5, rng)
			t += 0.42
		k += 1
	return b


## One soft knock: a tone and a little noise that die away together.
static func _knock(b: PackedFloat32Array, at_s: float, f: float, fade: float, amp: float, noise: float, rng: RandomNumberGenerator) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	var lp: float = 0.0
	for i: int in mini(int(5.0 / fade * StorySfx.RATE), b.size() - at):
		var s: float = float(i) / StorySfx.RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
		b[at + i] += (sin(TAU * f * s) + lp * noise) * exp(-s * fade) * minf(s * 500.0, 1.0) * amp
