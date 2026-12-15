extends RefCounted
## A low rosette and a few airy grass sprays growing out of the same joint.
## Shares the plant atlas, bend weights and one surface with the grass it
## replaces. Only the close street band gets the folded leaves.

static var _tuft: ArrayMesh
static var _mat: ArrayMesh


## Creeping leaves sit at the same height as the kit's moss. Its lawn
## texture reads as isolated dark discs against the much lighter paving.
static func mat() -> ArrayMesh:
	if _mat == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			var p := Vector3(q.x - 0.5, 0.03, q.y - 0.5)
			var uv := (Vector2(0.012, 0.012) + q * 0.976) * 0.25 # atlas tile 0
			_vert(st, p, Vector3.UP, uv, 0.0, 0.78 + q.y * 0.19, q.x)
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.add_index(i)
		_mat = st.commit()
	return _mat


static func tuft() -> ArrayMesh:
	if _tuft == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Uneven leaves curl away from a short central crown.
		var n := _leaf(st, 0, 0.0, 0.42, 0.78, 0.089, 0.24)
		n = _leaf(st, n, 1.69, 0.72, 0.51, 0.081, 0.13)
		n = _leaf(st, n, 3.53, 0.51, 0.66, 0.107, -0.16)
		n = _leaf(st, n, 5.10, 0.89, 0.48, 0.057, -0.09)
		# Fine blades behind the broad leaves, then a taller spray of seed.
		n = _spray(st, n, 0.05, 0.45, 0.61, 5)
		n = _spray(st, n, 1.23, 0.39, 0.76, 5)
		n = _spray(st, n, 2.38, 0.46, 0.53, 5)
		_spray(st, n, 2.91, 0.35, 1.04, 15)
		_tuft = st.commit()
	return _tuft


static func _vert(st: SurfaceTool, p: Vector3, normal: Vector3, uv: Vector2, sway: float, light: float, phase: float) -> void:
	st.set_normal(normal.normalized())
	st.set_uv(uv)
	st.set_color(Color(sway, light, phase, 0.5))
	st.add_vertex(p)


static func _leaf(st: SurfaceTool, start: int, yaw: float, height: float, reach: float, width: float, curl: float) -> int:
	var out := Vector3(cos(yaw), 0, sin(yaw))
	var side := Vector3.UP.cross(out)
	var root := out * 0.03
	var phase := yaw / TAU
	# The narrow green ramps in atlas tile 7 shade the ridge and edges.
	_vert(st, root, Vector3.UP, Vector2(0.78, 0.49), 0.0, 0.42, phase)
	for row: int in 2:
		var mid := root + out * reach * (0.18 if row == 0 else 0.63)
		mid += side * curl * (0.17 if row == 0 else 0.53)
		mid.y = height * (0.67 if row == 0 else 1.0)
		for edge: int in [-1, 0, 1]:
			var p := mid + side * width * edge * (0.84 if row == 0 else 1.0)
			p.y += width * (0.28 if edge == 0 else -0.13)
			var normal := Vector3.UP + side * edge * 0.65 + out * (0.35 if row == 1 else -0.42)
			var uv := Vector2(0.90 if edge == 0 else 0.78, 0.39 if row == 0 else 0.29)
			_vert(st, p, normal, uv, 0.06 if row == 0 else 0.16, 0.7 + row * 0.24, phase)
	var tip := root + out * reach + side * curl + Vector3.UP * (height * 0.74)
	_vert(st, tip, Vector3.UP + out, Vector2(0.90, 0.26), 0.23, 1.0, phase)
	for i: int in [0, 1, 2, 0, 2, 3, 1, 4, 2, 2, 4, 5, 2, 5, 3, 3, 5, 6, 4, 7, 5, 5, 7, 6]:
		st.add_index(start + i)
	return start + 8


static func _spray(st: SurfaceTool, start: int, yaw: float, half_width: float, height: float, tile: int) -> int:
	var out := Vector3(cos(yaw), 0, sin(yaw))
	var side := Vector3.UP.cross(out)
	var corner := Vector2(tile % 4, floori(tile / 4.0))
	for q: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		var p := side * (q.x * 2.0 - 1.0) * half_width + out * (0.036 + q.y * 0.15)
		p.y = height * q.y
		var uv := (corner + Vector2(0.012 + q.x * 0.976, 0.988 - q.y * 0.976)) * 0.25
		_vert(st, p, Vector3.UP + out * 0.31, uv, 0.3 * q.y, 0.4 + 0.6 * q.y, yaw / TAU)
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.add_index(start + i)
	return start + 4
