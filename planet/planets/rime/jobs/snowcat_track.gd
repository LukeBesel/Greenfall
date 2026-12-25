extends Node3D
## The groomed snow of Snowcat Depot: a comb's strip wherever the snowcat has been (snowcat.gd). A strip is
## a row of points in the base's own x and z, METRE apart, laid on whatever ground is there. It is saved as
## plain numbers and built again from them, so it stays for good. The oldest strips off the track go when
## there are more than MOST points; the flagged track itself is always filled up once it is done.

const SHADER := preload("res://planet/planets/rime/jobs/snowcat_track.gdshader")
const METRE: float = 0.8
const HALF: float = 1.6
const CHUNK: int = 24           # rows to a mesh
const MOST: int = 900
const NEAR_M: float = 1.5       # groomed already: another row this close and along the same way adds nothing
const BEHIND: int = 8            # a strip's own last rows, no reason to end it
const SEE_M: float = 220.0
const LIFT_M: float = 0.03
const SPARE: int = 3

var floor_at: Callable          # (Vector3) -> Vector3, the ground there
var frame: Transform3D          # the base's own space
var strips: Array = []          # PackedVector2Array each, in the order they were made
var _mat: ShaderMaterial
var _chunks: Array = []         # one Array of MeshInstance3D for each strip
var _rows: Array[PackedVector3Array] = []  # four points for each row, one array for each strip
var _open: bool = false         # the last strip goes on
var _serial: int = 0
var _fill: Array[MeshInstance3D] = []
var _fill_mat: ShaderMaterial


func _init() -> void:
	name = "Groomed"
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER


func points() -> int:
	var n: int = 0
	for s: PackedVector2Array in strips:
		n += s.size()
	return n


## [[x, z, x, z, ..], ..] in tenths of a metre, for the save.
func to_save() -> Array:
	var out: Array = []
	for s: PackedVector2Array in strips:
		if s.size() < 2:
			continue
		var flat: Array = []
		for p: Vector2 in s:
			flat.append(roundi(p.x * 10.0))
			flat.append(roundi(p.y * 10.0))
		out.append(flat)
	return out


static func from_save(saved: Variant) -> Array:
	var out: Array = []
	if not saved is Array:
		return out
	for flat: Variant in saved:
		if not flat is Array:
			continue
		var s := PackedVector2Array()
		@warning_ignore("integer_division")
		for i: int in (flat as Array).size() / 2:
			s.append(Vector2(float(flat[i * 2]), float(flat[i * 2 + 1])) * 0.1)
		if s.size() >= 2:
			out.append(s)
	return out


## Everything saved, a few rows a frame.
func build(saved: Variant) -> void:
	for s: PackedVector2Array in from_save(saved):
		strips.append(s)
		_rows.append(PackedVector3Array())
		_chunks.append([])
		var k: int = strips.size() - 1
		for i: int in s.size():
			_rows[k].append_array(_row(s, i))
			if i % 16 == 15:
				await get_tree().process_frame
				if not is_inside_tree():
					return
		for c: int in ceili(s.size() / float(CHUNK)):
			_draw(k, c)
	_open = false


## The comb is down at p. Rows are added as it comes along; true when one was.
func comb(p: Vector3) -> bool:
	var at3: Vector3 = frame.affine_inverse() * p
	var at := Vector2(at3.x, at3.z)
	if not _open:
		if groomed(at, NEAR_M * 0.5):
			return false
		_open = true
		strips.append(PackedVector2Array([at]))
		_rows.append(PackedVector3Array())
		_chunks.append([])
		return false
	var k: int = strips.size() - 1
	var s: PackedVector2Array = strips[k]
	if s[s.size() - 1].distance_to(at) < METRE:
		return false
	s.append(at)
	strips[k] = s
	var n: int = s.size()
	if n == 2:
		_rows[k].append_array(_row(s, 0))
	else:  # the last row did not know yet where the way went on
		var again: PackedVector3Array = _row(s, n - 2)
		for i: int in 4:
			_rows[k][(n - 2) * 4 + i] = again[i]
	_rows[k].append_array(_row(s, n - 1))
	@warning_ignore("integer_division")
	var c: int = (n - 1) / CHUNK
	if c > 0 and (n - 1) % CHUNK <= 2:  # its last rows were thin while they were the strip's end
		_draw(k, c - 1)
	_draw(k, c)
	if _on_combed(at, k):
		lift()
	return true


## The comb comes up: the strip ends here.
func lift() -> void:
	if not _open:
		return
	_open = false
	var k: int = strips.size() - 1
	if (strips[k] as PackedVector2Array).size() < 3:
		_drop(k)
	while points() > MOST and strips.size() > 1:
		_drop(0)


func _drop(k: int) -> void:
	for mi: MeshInstance3D in _chunks[k]:
		mi.queue_free()
	strips.remove_at(k)
	_rows.remove_at(k)
	_chunks.remove_at(k)


## Whether combed snow lies within r of a point (base space).
func groomed(p: Vector2, r: float) -> bool:
	for s: PackedVector2Array in strips:
		for q: Vector2 in s:
			if q.distance_squared_to(p) < r * r:
				return true
	return false


## Whether the strip `now` has come to snow combed before, by an older strip or by itself a while ago: without the
## second it lay over itself lap after lap, and the older ones went to make room for it. It goes on over its own
## first rows, which are thin.
func _on_combed(p: Vector2, now: int) -> bool:
	for k: int in strips.size():
		var s: PackedVector2Array = strips[k]
		for i: int in range(SPARE if k == now else 0, s.size() - (BEHIND if k == now else 0)):
			if s[i].distance_squared_to(p) < 0.35 * 0.35:
				return true
	return false


## The stretches of the closed track (base space) nobody has combed yet, each a little over the ends beside it:
## both are thin there.
func gaps(loop: PackedVector2Array) -> Array:
	var n: int = loop.size()
	var bare := PackedByteArray()
	for p: Vector2 in loop:
		bare.append(0 if groomed(p, NEAR_M) else 1)
	var first: int = bare.find(0)
	if first < 0:
		var whole: PackedVector2Array = loop.duplicate()
		whole.append(loop[0])
		return [whole]
	var out: Array = []
	var run := PackedVector2Array()
	for i: int in range(first, first + n + 1):
		var j: int = i % n
		if bare[j] == 1:
			if run.is_empty():
				for back: int in range(SPARE, 0, -1):
					run.append(loop[posmod(j - back, n)])
			run.append(loop[j])
		elif not run.is_empty():
			for on: int in SPARE:
				run.append(loop[(j + on) % n])
			out.append(run)
			run = PackedVector2Array()
	return out


## Fills those stretches, so that the track is one ring. seconds: how slowly it comes in.
func close(loop: PackedVector2Array, seconds: float) -> void:
	for mi: MeshInstance3D in _fill:
		mi.queue_free()
	_fill.clear()
	_fill_mat = _mat.duplicate()
	_fill_mat.set_shader_parameter("show", 0.0 if seconds > 0.0 else 1.0)
	var done: int = 0
	for run: PackedVector2Array in gaps(loop):
		var rows := PackedVector3Array()
		for i: int in run.size():
			rows.append_array(_row(run, i))
			done += 1
			if done % 16 == 0:
				await get_tree().process_frame
				if not is_inside_tree():
					return
		for c: int in ceili(run.size() / float(CHUNK)):
			var mi := MeshInstance3D.new()
			_look(mi, _fill_mat)
			add_child(mi)
			_mesh_of(mi, run, rows, c, 0.0)
			_fill.append(mi)
	if seconds > 0.0:
		var mat: ShaderMaterial = _fill_mat
		create_tween().tween_method(func(v: float) -> void: mat.set_shader_parameter("show", v), 0.0, 1.0, seconds)


## Four points across the way, on the ground.
func _row(s: PackedVector2Array, i: int) -> PackedVector3Array:
	var a: Vector2 = s[maxi(i - 1, 0)]
	var b: Vector2 = s[mini(i + 1, s.size() - 1)]
	var way: Vector2 = (b - a).normalized() if a.distance_to(b) > 0.01 else Vector2.DOWN
	var side := Vector2(way.y, -way.x)  # with y up and the way z, this is x
	var out := PackedVector3Array()
	for k: int in 4:
		var p: Vector2 = s[i] + side * HALF * (k / 1.5 - 1.0)
		var g: Vector3 = floor_at.call(frame * Vector3(p.x, 0.0, p.y))
		out.append(frame.affine_inverse() * (g + g.normalized() * LIFT_M))
	return out


func _look(mi: MeshInstance3D, mat: ShaderMaterial) -> void:
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SEE_M
	mi.transform = frame


func _draw(k: int, c: int) -> void:
	var list: Array = _chunks[k]
	while list.size() <= c:
		var mi := MeshInstance3D.new()
		_look(mi, _mat)
		add_child(mi)
		list.append(mi)
	_serial += 1
	_mesh_of(list[c], strips[k], _rows[k], c, 0.2 + 0.8 * fposmod(k * 0.13, 1.0))


## Rows c * CHUNK to one past the next chunk's first, so that the meshes join.
func _mesh_of(mi: MeshInstance3D, s: PackedVector2Array, rows: PackedVector3Array, c: int, newer: float) -> void:
	var from: int = c * CHUNK
	var to: int = mini(from + CHUNK, s.size() - 1)
	if to <= from:
		return
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for i: int in range(from, to + 1):
		var a: Vector3 = rows[i * 4]
		var b: Vector3 = rows[i * 4 + 3]
		var x: Vector3 = (b - a).normalized()
		var on: Vector3 = (rows[mini(i + 1, s.size() - 1) * 4 + 1] - rows[maxi(i - 1, 0) * 4 + 1]).normalized()
		var up: Vector3 = on.cross(x).normalized()
		if up.y < 0.0:
			up = -up
		var there: float = clampf(minf(i, s.size() - 1 - i) / 2.0, 0.0, 1.0)
		for k: int in 4:
			v.append(rows[i * 4 + k])
			n.append(up)
			t.append_array([x.x, x.y, x.z, 1.0])
			uv.append(Vector2(HALF * (k / 1.5 - 1.0), i * METRE))
			col.append(Color(newer, 0, 0, there))
		if i < to:
			var q: int = (i - from) * 4
			for k: int in 3:
				idx.append_array([q + k, q + k + 1, q + k + 5, q + k, q + k + 5, q + k + 4])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TANGENT] = t
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = mesh
