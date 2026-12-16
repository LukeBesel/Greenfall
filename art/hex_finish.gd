extends RefCounted
## One short-lived light on the actual cell boundary. The field and map
## share the timing and palette. Neither effect owns any progression.
const LIFE := 1.45
const LIMIT := 12
const MINT := Color(0.18, 1.0, 0.68)
const CORE := Color(0.84, 1.0, 0.94)
const GROUP := &"live_hex_finishes"
static var _shader: Shader


static func play(world: Node3D, grid: SphereGrid, surface: SphereSurface, cell: int, center: Vector3) -> void:
	if not world.is_inside_tree() or not surface or not grid:
		return
	var camera := world.get_viewport().get_camera_3d()
	if not camera or camera.global_position.distance_squared_to(center) > 115.0 * 115.0:
		return
	var tree := world.get_tree()
	if tree.get_node_count_in_group(GROUP) >= LIMIT:
		return
	var light := MeshInstance3D.new()
	light.name = "HexFinish"
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	light.mesh = ribbon(surface, grid.corners(cell), center)
	var mat := ShaderMaterial.new()
	if not _shader:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float age = 0.0;
uniform bool still;
uniform vec4 mint : source_color;
uniform vec4 core : source_color;
void fragment() {
	// The interior carries distance from the centre in the 2..3 band.
	if (UV.y > 1.5) {
		float r = UV.y - 2.0;
		float front = 1.0 - pow(1.0 - smoothstep(0.0, 0.88, age), 1.35);
		float d = front - r;
		float width = clamp(fwidth(r), 0.012, 0.065);
		float ridge = 1.0 - smoothstep(0.0, width * 1.65, abs(d));
		float haze = exp(-abs(d) * 10.0);
		float echo = 1.0 - smoothstep(0.0, width, abs(d - 0.11));
		float fade = smoothstep(0.0, 0.10, age) * (1.0 - smoothstep(0.65, 0.94, age));
		ALBEDO = mix(vec3(0.015,0.78,0.95), mint.rgb, smoothstep(-0.08,0.02,d));
		ALBEDO += core.rgb * ridge * 0.72;
		ALPHA = still ? 0.0 : fade * (0.48 * haze + 0.4 * ridge + 0.25 * echo);
	} else {
		float edge = abs(UV.y);
		float head = age * 1.65 - UV.x;
		float wake = still ? 1.0 : smoothstep(-0.08, 0.04, head);
		float glint = still ? 0.0 : 1.0 - smoothstep(0.0, 0.12, abs(head));
		float line = 1.0 - smoothstep(0.025, clamp(fwidth(UV.y), 0.16, 0.42), edge);
		float halo = (1.0 - edge) * (1.0 - edge);
		ALBEDO = mix(mint.rgb, core.rgb, line * 0.82) * (1.0 + glint * 1.7);
		ALPHA = (0.32 * halo + 0.60 * line) * wake * (1.0 - smoothstep(0.62, 1.0, age));
	}
}
"""
	mat.shader = _shader
	mat.set_shader_parameter("still", Settings.reduced_motion)
	mat.set_shader_parameter("mint", MINT)
	mat.set_shader_parameter("core", CORE)
	light.material_override = mat
	world.add_child(light)
	light.add_to_group(GROUP)
	light.global_position = center
	var tween := light.create_tween()
	tween.tween_method(func(age: float) -> void: mat.set_shader_parameter("age", age), 0.0, 1.0, LIFE)
	tween.tween_callback(light.queue_free)


## Subdivide the arc once on completion so the ribbon follows hills.
## Both ends of each side light up at once and meet in the middle.
static func ribbon(surface: SphereSurface, corners: PackedVector3Array, center: Vector3) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	# Adjacent sides share a radial join, even on the twelve pentagons.
	var axis := surface.up_at(center)
	for i: int in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		for j: int in range(0 if i == 0 else 1, 9):
			var t := j / 8.0
			var up := a.lerp(b, t).normalized()
			var pos := surface.ground(up) - center + up * 0.19
			var cross_edge := (up * axis.dot(up) - axis).normalized() * 0.72
			for side: float in [-1.0, 1.0]:
				verts.append(pos + cross_edge * side)
				uv.append(Vector2(1.0 - absf(2.0 * t - 1.0), side))
	# Share one draw call with the rim. Four rings keep the wave close to
	# the ground without sampling the terrain again during playback.
	var indices := PackedInt32Array()
	for k in range(verts.size() - 2):
		indices.append_array([k, k + 1, k + 2])
	var origin := verts.size()
	verts.append(surface.ground(axis) - center + axis * 0.14)
	uv.append(Vector2(0, 2))
	var steps := corners.size() * 4
	for ring in range(1, 5):
		var r := ring / 4.0
		var base := verts.size()
		for i in steps:
			var side := i >> 2
			var end := corners[side].lerp(corners[(side + 1) % corners.size()], (i % 4) / 4.0).normalized()
			var up := axis.lerp(end, r).normalized()
			verts.append(surface.ground(up) - center + up * 0.14)
			uv.append(Vector2(0, 2 + r))
			var a := base + i
			var b := base + (i + 1) % steps
			if ring == 1:
				indices.append_array([origin, a, b])
			else:
				indices.append_array([a - steps, a, b, b, b - steps, a - steps])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
