extends Node3D
## One plate of Ferry Cut's ice (channel.gd): whole, with cracks that grow from where Lumi lands, then
## broken into floes that drift to its sides. This node stands at the plate's middle in the base's space;
## all points here are (x, z) metres from it.

const Rules := preload("res://planet/planets/rime/jobs/channel_rules.gd")
const ICE := preload("res://planet/planets/rime/jobs/channel_ice.gdshader")
const CRACK := preload("res://planet/planets/rime/jobs/channel_crack.gdshader")
const TOP_M: float = 0.17
const THICK_M: float = 0.36
const FOOT_M: float = -0.12
const MOST: int = 12           # floes, as many as the shader moves
const KEPT: int = 3            # of a plate's floes go on drifting; the others melt under
const CRACK_MPS: float = 8.5

var poly: PackedVector2Array
var thick: bool = false
var hits: int = 0
var broken: bool = false
var top: float = TOP_M
var at: Vector2                # the plate's middle in the base's metres

var keep_off := Vector2.INF    # something stands in the water here: no floe floats through it

var _seed: int = 0
var _keep: int = KEPT
var _mat: ShaderMaterial
var _slab: MeshInstance3D
var _cracks: MeshInstance3D
var _crack_mat: ShaderMaterial
var _floes: MeshInstance3D
var _body: StaticBody3D
var _room: PackedVector2Array  # where its floes may drift
var _split: Dictionary = {}
var _from: Array[Vector2] = []
var _reach := Vector3.ZERO
var _reach_to := Vector3.ZERO
var _water: float = 0.0
# The whole plate gives a little under him: a spring.
var _dip: float = 0.0
var _dip_v: float = 0.0
var _tip := Vector2.ZERO
var _tip_v := Vector2.ZERO
# The floes, one entry each.
var _mid := PackedVector2Array()
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _home := PackedVector2Array()
var _y := PackedFloat32Array()
var _y_v := PackedFloat32Array()
var _yaw := PackedFloat32Array()
var _yaw_v := PackedFloat32Array()
var _size := PackedFloat32Array()
var _size_to := PackedFloat32Array()
var _move := PackedVector4Array()
var _lean := PackedVector4Array()
var _age: float = 0.0
var _busy: bool = false


func setup(outline: PackedVector2Array, p_thick: bool, seed_: int, solid: bool = true, keep_floes: int = KEPT) -> void:
	at = Rules.middle(outline)
	poly = Transform2D(0.0, -at) * outline
	thick = p_thick
	top = THICK_M if thick else TOP_M
	_seed = seed_
	_keep = keep_floes
	position = Vector3(at.x, 0.0, at.y)
	_mat = ShaderMaterial.new()
	_mat.shader = ICE
	_mat.set_shader_parameter("milky", 1.0 if thick else 0.0)
	_move.resize(MOST)
	_lean.resize(MOST)
	_lean.fill(Vector4(0, 0, 1, 0))
	_send()
	var st := _begin()
	_block(st, poly, top, 0, 0.1, 0.55)
	_slab = _instance(st, _mat)
	_slab.name = "Slab"
	var rooms: Array[PackedVector2Array] = Geometry2D.offset_polygon(poly, -0.75)
	_room = Rules.largest(rooms) if not rooms.is_empty() else poly
	if not solid:
		return
	_body = StaticBody3D.new()
	_body.collision_layer = PhysLayers.PROP
	_body.collision_mask = 0
	var shape := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for p: Vector2 in Geometry2D.convex_hull(poly):
		pts.append(Vector3(p.x, top, p.y))
		pts.append(Vector3(p.x, -0.4, p.y))
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_body.add_child(cs)
	add_child(_body)


func holds(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p - at, poly)


## Lumi came down at p (metres from the middle). Nothing cracks yet: a push, for the spring.
func press(p: Vector2, hard: float) -> void:
	_dip_v -= 0.55 * hard
	_tip_v += p * 0.09 * hard
	_busy = true


## The next landing's cracks, from p. True when that was the last it could take.
func crack(p: Vector2) -> bool:
	hits += 1
	_from.append(p)
	if hits == 1:
		_split = Rules.split(poly, p, _seed)
	_draw_cracks()
	_reach_to[mini(hits, 3) - 1] = 14.0
	if hits == 2:
		_water = 0.55
	_busy = true
	return hits >= Rules.HITS


## As a loaded save left it: its landings so far, or already open.
func restore(landings: Array, open: bool) -> void:
	for l: Array in landings:
		_from.append(Vector2(float(l[0]), float(l[1])))
	hits = _from.size()
	if hits > 0 or open:
		_split = Rules.split(poly, _from[0] if hits > 0 else Vector2(0.3, 0.2), _seed)
	if open:
		_break()
		for i: int in _pos.size():
			_pos[i] = _home[i]
			_vel[i] = Vector2.ZERO
			_size[i] = _size_to[i]
			_y[i] = 0.0
			_y_v[i] = 0.0
			_yaw_v[i] = 0.0
		_age = 60.0
		_send_floes()
		_busy = false
	elif hits > 0:
		_draw_cracks()
		_reach = Vector3(14.0, 14.0 if hits > 1 else 0.0, 0.0)
		_reach_to = _reach
		_water = 0.55 if hits > 1 else 0.0
		_send()


func shatter(hard: float = 1.0) -> void:
	_break()
	var c: Vector2 = _from[_from.size() - 1] if not _from.is_empty() else Vector2.ZERO
	for i: int in _pos.size():
		var away: Vector2 = _mid[i] - c
		var near: float = 1.0 / (1.0 + away.length() * 0.6)
		_vel[i] = away.normalized() * (0.35 + 0.75 * near) * hard
		_y_v[i] = -(0.35 + 0.9 * near) * hard
		_yaw_v[i] = (0.25 if i % 2 else -0.25) * hard
	_busy = true


func _break() -> void:
	broken = true
	_slab.visible = false
	if _cracks != null:
		_cracks.visible = false
	if _body != null:
		_body.collision_layer = 0
	var pieces: Array[PackedVector2Array] = _split["pieces"]
	var st := _begin()
	var big: Array = []
	for i: int in pieces.size():
		_block(st, pieces[i], top, i, 0.05, 0.22)
		var m: Vector2 = Rules.middle(pieces[i])
		_mid.append(m)
		_pos.append(Vector2.ZERO)
		_vel.append(Vector2.ZERO)
		_y.append(0.0)
		_y_v.append(0.0)
		_yaw.append(0.0)
		_yaw_v.append(0.0)
		_size.append(1.0)
		_size_to.append(0.0)
		_home.append(Vector2.ZERO)
		big.append([absf(Rules.area(pieces[i])), i])
		_lean[i] = Vector4(0, 0, 1, i * 1.9 + _seed)
	# The larger ones that lie well apart stay, smaller than they were; the rest melts.
	big.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var kept: Array[Vector2] = []
	for b: Array in big:
		var i: int = b[1]
		var away: Vector2 = _mid[i].normalized() * minf(1.1, 0.4 + _mid[i].length() * 0.4)
		_home[i] = _in_room(_mid[i] + away) - _mid[i]
		if kept.size() < _keep and (_mid[i] + _home[i]).distance_to(keep_off) > 1.5 and kept.all(func(o: Vector2) -> bool: return o.distance_to(_mid[i] + _home[i]) > 1.5):
			kept.append(_mid[i] + _home[i])
			_size_to[i] = clampf(sqrt((0.55 + 0.3 * (i % 3)) / maxf(b[0], 0.2)), 0.25, 0.75)
	_floes = _instance(st, _mat)
	_floes.name = "Floes"
	_floes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Moved in the shader: the engine must not hide them by where they were.
	_floes.extra_cull_margin = 3.0
	var pivots := _mid.duplicate()
	pivots.resize(MOST)
	_mat.set_shader_parameter("pivot", pivots)
	_mat.set_shader_parameter("afloat", 1.0)
	_send_floes()


func _in_room(p: Vector2) -> Vector2:
	if Geometry2D.is_point_in_polygon(p, _room):
		return p
	var best: Vector2 = _room[0]
	for i: int in _room.size():
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, _room[i], _room[(i + 1) % _room.size()])
		if q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
	return best


## A push on the open water at p: floes near it move off and rock.
func shove(p: Vector2, hard: float) -> void:
	for i: int in _pos.size():
		if _size[i] < 0.05:
			continue
		var d: Vector2 = _mid[i] + _pos[i] - p
		var k: float = hard * clampf(1.0 - d.length() / 2.2, 0.0, 1.0)
		if k > 0.0:
			_vel[i] += d.normalized() * k
			_y_v[i] -= k * 0.4
			_yaw_v[i] += k * (0.3 if i % 2 else -0.3)
			_busy = true


## One frame, while something here moves. lumi: where he is, metres from the middle.
func tick(delta: float, lumi: Vector2) -> void:
	if broken:
		if _busy or lumi.length_squared() < 25.0:
			_drift(delta, lumi)
		return
	if not _busy:
		return
	var dt: float = minf(delta, 0.033)
	_dip_v += (-_dip * 120.0 - _dip_v * 9.0) * dt
	_dip += _dip_v * dt
	_tip_v += (-_tip * 110.0 - _tip_v * 8.0) * dt
	_tip += _tip_v * dt
	_slab.position.y = _dip
	_slab.basis = Basis(Vector3(_tip.y, 0.0, -_tip.x).normalized(), _tip.length() * 0.1) if _tip.length() > 0.001 else Basis()
	for i: int in 3:
		_reach[i] = move_toward(_reach[i], _reach_to[i], delta * CRACK_MPS * (1.6 if i == 2 else 1.0))
	var want: float = 0.55 if hits > 1 else 0.0
	_water = move_toward(_water, want, delta * 0.5)
	_send()
	if absf(_dip) + absf(_dip_v) + _tip.length() + _tip_v.length() < 0.004 and _reach == _reach_to:
		_busy = false


func _drift(delta: float, lumi: Vector2) -> void:
	var dt: float = minf(delta, 0.033)
	_age += dt
	var moving: bool = _age < 9.0
	for i: int in _pos.size():
		if _size[i] <= 0.01 and _size_to[i] <= 0.0:
			_size[i] = 0.0
			_y[i] = -1.0
			continue
		var here: Vector2 = _mid[i] + _pos[i]
		# He hovers past and the water he pushes takes the floe along.
		var off: Vector2 = here - lumi
		if off.length() < 1.15:
			_vel[i] += off.normalized() * (1.15 - off.length()) * 5.0 * dt
			_yaw_v[i] += off.cross(_vel[i]) * 0.6 * dt
			_home[i] = _pos[i]
		off = here - keep_off
		if off.length() < 1.3:
			_vel[i] += off.normalized() * (1.3 - off.length()) * 6.0 * dt
			_home[i] = _pos[i]
		_vel[i] += (_home[i] - _pos[i]) * 0.22 * dt
		_vel[i] *= exp(-0.85 * dt)
		_pos[i] += _vel[i] * dt
		var held: Vector2 = _in_room(_mid[i] + _pos[i]) - _mid[i]
		if _age > 1.0 and held != _pos[i]:
			_pos[i] = _pos[i].lerp(held, minf(1.0, dt * 2.5))
			_vel[i] *= exp(-2.0 * dt)
		_yaw[i] += _yaw_v[i] * dt
		_yaw_v[i] *= exp(-0.8 * dt)
		var rest: float = -0.05 if _size_to[i] > 0.0 else -0.05 - maxf(0.0, _age - 1.6 - (i % 4) * 0.5) * 0.09
		_y_v[i] += ((rest - _y[i]) * 34.0 - _y_v[i] * 2.6) * dt
		_y[i] += _y_v[i] * dt
		if _age > 0.7:
			_size[i] = move_toward(_size[i], _size_to[i], dt * (0.1 if _size_to[i] > 0.0 else 0.2))
		if _vel[i].length() > 0.02 or absf(_y_v[i]) > 0.02 or absf(_size[i] - _size_to[i]) > 0.002:
			moving = true
	_busy = moving
	_send_floes()


func _send_floes() -> void:
	for i: int in _pos.size():
		_move[i] = Vector4(_pos[i].x, _pos[i].y, _y[i] if _size[i] > 0.0 else -2.0, _yaw[i])
		var l: Vector4 = _lean[i]
		l.x = clampf(_vel[i].x * 0.12, -0.12, 0.12) + _y_v[i] * 0.05 * cos(l.w)
		l.y = clampf(_vel[i].y * 0.12, -0.12, 0.12) + _y_v[i] * 0.05 * sin(l.w)
		l.z = maxf(_size[i], 0.001)
		_lean[i] = l
	_mat.set_shader_parameter("move", _move)
	_mat.set_shader_parameter("lean", _lean)


func _send() -> void:
	if _move.size() == MOST and not broken:
		_mat.set_shader_parameter("move", _move)
		_mat.set_shader_parameter("lean", _lean)
	if _crack_mat != null:
		_crack_mat.set_shader_parameter("reach", _reach)
		_crack_mat.set_shader_parameter("water", _water)


# --- Meshes ---------------------------------------------------------------------------------------

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _instance(st: SurfaceTool, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	return mi


## A slab of ice: its top, a worn edge, the sides. rim: how far the white of the edge comes in.
static func _block(st: SurfaceTool, edge: PackedVector2Array, up: float, number: int, worn: float, rim: float) -> void:
	st.set_uv2(Vector2(number, 0))
	var c: Vector2 = Rules.middle(edge)
	var n: int = edge.size()
	var lip := PackedVector2Array()
	var inner := PackedVector2Array()
	for p: Vector2 in edge:
		var d: float = p.distance_to(c)
		lip.append(p.lerp(c, minf(worn / maxf(d, 0.01), 0.4)))
		inner.append(p.lerp(c, minf(rim / maxf(d, 0.01), 0.7)))
	var white := Color(1, 0, 0)
	var plain := Color(0, 0, 0)
	for i: int in n:
		var j: int = (i + 1) % n
		var out2: Vector2 = (edge[j] - edge[i]).orthogonal().normalized()
		if out2.dot(edge[i] - c) < 0.0:
			out2 = -out2
		var out := Vector3(out2.x, 0, out2.y)
		var soft: Vector3 = (out + Vector3.UP).normalized()
		_quad(st, _v(edge[i], FOOT_M), _v(edge[j], FOOT_M), _v(edge[j], up - worn * 0.6), _v(edge[i], up - worn * 0.6), out, plain, plain)
		_quad(st, _v(edge[i], up - worn * 0.6), _v(edge[j], up - worn * 0.6), _v(lip[j], up), _v(lip[i], up), soft, white, white)
		_quad(st, _v(lip[i], up), _v(lip[j], up), _v(inner[j], up), _v(inner[i], up), Vector3.UP, white, plain)
		_tri(st, _v(inner[i], up), _v(inner[j], up), _v(c, up), Vector3.UP, plain, plain, plain)


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, low: Color, high: Color) -> void:
	_tri(st, a, b, c, n, low, low, high)
	_tri(st, a, c, d, n, low, high, high)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_normal(n)
	var turned: bool = (c - a).cross(b - a).dot(n) < 0.0
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cc if turned else cb)
	st.add_vertex(c if turned else b)
	st.set_color(cb if turned else cc)
	st.add_vertex(b if turned else c)


## Every crack of the landings so far, as ribbons on the top.
func _draw_cracks() -> void:
	var st := _begin()
	var any: bool = false
	var lines: Array = (_split["lines"] as Array).duplicate()
	for i: int in range(1, _from.size()):
		for l: PackedVector2Array in Rules.star(_from[i], poly, _seed + i * 11):
			lines.append([i + 1, l])
	for l: Array in lines:
		var line: PackedVector2Array = l[1]
		var stage: int = l[0]
		if line.size() < 2 or stage > hits:
			continue
		any = true
		var from: Vector2 = _from[stage - 1]
		var wide: float = [0.0, 0.2, 0.16, 0.12][stage]
		var way: float = 0.0
		for i: int in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var side: Vector2 = (b - a).normalized().orthogonal() * wide
			var da: float = a.distance_to(from)
			var db: float = maxf(b.distance_to(from), da)
			way += a.distance_to(b)
			st.set_color(Color((stage - 1) * 0.5, 0, 0))
			st.set_normal(Vector3.UP)
			for v: Array in [[a - side, da, -1.0], [b - side, db, -1.0], [b + side, db, 1.0], [a - side, da, -1.0], [b + side, db, 1.0], [a + side, da, 1.0]]:
				st.set_uv(Vector2(v[1], v[2]))
				st.add_vertex(_v(v[0], top + 0.008))
	if not any:
		return
	if _cracks == null:
		_crack_mat = ShaderMaterial.new()
		_crack_mat.shader = CRACK
		_cracks = MeshInstance3D.new()
		_cracks.name = "Cracks"
		_cracks.material_override = _crack_mat
		_cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_slab.add_child(_cracks)
	_cracks.mesh = st.commit()
	_send()
