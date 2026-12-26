class_name ObjectiveHex
extends Node3D
## [onboard] Outlines an objective's target hex on the ground: a line that follows the hex's
## natural border (the same HexField.border_warp the junk placement and the ground use); the % is on
## the card and the HUD line. Fades between targets; hides with the HUD (cinematics, menus).
## The job reads as a thin amber beam with a warm centre, with a low haze
## on the far edge so the line survives a shallow viewing angle. Subtle
## cream outlines for the cell under Lumi stay distinct from the job.
const PULSE_HZ: float = 0.35  # [fx] a slow breath (0.6)
const STEP_M: float = 0.25  ## contour grid spacing
const WIDTH_M: float = 0.6  ## the ribbon (the bright core in the shader is ~1/4 of it) [v9d] was 0.22: hard to see from 12 m
## [v9d] A low glowing curtain stands on the border of the objective's hex (not the dimmer focus
## outline), so the target reads from across the street, over the junk (step frames, 13 Nov).
const CURTAIN_M: float = 0.5  # [fx] a low band, ankle high (1.5: a wall of light)
const WASH_M: float = 0.0  ## the inner wash band
const LIFT_M: float = 0.045
const PAD_LIFT_M: float = 0.22
const CLIMB_M: float = 1.6  ## [fx] the line stands on a pad or kerb up to this high over the terrain
const MIN_LOOP_M: float = 2.0  ## drop warp islands smaller than this
const HEIGHT_REFRESH_S: float = 0.6

const SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.26, 1.0);
uniform float alpha = 1.0;
uniform float energy = 2.1;
uniform bool goal = false;
uniform mat4 yard_from_hex = mat4(1.0);
uniform float yard_half = -1.0;
varying vec2 yard_pos;
void vertex() {
	yard_pos = (yard_from_hex * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	float a;
	vec3 col = tint.rgb;
	// Size the smallest features in screen pixels. A fixed-width band
	// swamped nearby pickups, but making it thin throughout lost the far side.
	float px = min(fwidth(UV.y), 0.5);
	if (COLOR.a > 0.75) {
		float d = abs(UV.y - 0.5) * 2.0;
		float width = goal ? min(0.28, 0.075 + 1.12 * px) : 0.125;
		float feather = clamp(px, 0.025, 0.24);
		float core = 1.0 - smoothstep(width - feather, width + feather, d);
		float halo = exp(-d * d * 6.0);
		a = 0.88 * core + (goal ? 0.27 : 0.16) * halo;
		if (goal) {
			float filament = 1.0 - smoothstep(0.0, width * 1.34 + feather, d);
			col = mix(tint.rgb * vec3(1.0, 0.68, 0.46), vec3(1.0, 0.94, 0.63), 0.87 * filament);
		}
	} else if (COLOR.a > 0.25) {
		// The same surface viewed from up close only has a short ground glow.
		float far_edge = smoothstep(0.025, 0.14, px);
		float y = max(0.0, 1.0 - UV.y);
		a = mix(0.33 * y * y * y * y, 0.68 * y * y, far_edge);
	} else {
		a = pow(1.0 - UV.y, 2.2) * 0.1;
	}
	// Cut the entire ribbon, including its halo and standing curtain, at the quay.
	float edge = max(abs(yard_pos.x), abs(yard_pos.y));
	a *= smoothstep(yard_half, yard_half + 0.12, edge);
	ALBEDO = col * energy;
	ALPHA = clamp(a * alpha, 0.0, 1.0);
}
"""

var world: Node
## [onboard] The focus outline (the hex Lumi stands in) is dimmer and has no % label.
var show_label: bool = false  # owner: no floating text; the % is on the card and the HUD line
var strength: float = 1.0
var hex: int = -1
var _want: int = -1
var _alpha: float = 0.0
var _mat: ShaderMaterial
var _mi: MeshInstance3D
var _label: Label3D
var _loops: Array[PackedVector2Array] = []
var _inward: Array[float] = []
var _height_t: float = 0.0
var _cache: Dictionary = {}  # hex -> loops (contours cost ~30 ms; Lumi walks back and forth)

static var _shader: Shader
static var _shader_mix: Shader  # [v10guide] the objective's laser line


func _ready() -> void:
	top_level = true
	add_to_group("guide_3d")  # [v11film] a rewatch of the opening film hides the guide marks
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	if strength >= 1.0:  # [v10guide] critic 21: the objective's outline reads in daylight
		if _shader_mix == null:
			_shader_mix = Shader.new()
			_shader_mix.code = SHADER_CODE.replace("blend_add", "blend_mix")
		_mat.shader = _shader_mix
		_mat.set_shader_parameter("energy", 1.0)
		_mat.set_shader_parameter("goal", true)
	_mi = MeshInstance3D.new()
	_mi.material_override = _mat
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.fixed_size = true  # a steady ~24 px at 720p however far the camera is
	_label.font = UITheme.font()
	_label.font_size = 64
	_label.pixel_size = 0.0008
	_label.outline_size = 14
	_label.outline_modulate = Color(0, 0, 0, 0.55)
	_label.modulate = FxPalette.PAY
	_label.render_priority = 2
	_label.outline_render_priority = 1
	add_child(_label)
	visible = false


## Shows the outline around hex h (-1 hides it). A new hex fades in after the old one fades out.
func set_hex(h: int) -> void:
	_want = h


func _process(delta: float) -> void:
	if world == null or world.get("field") == null:
		return
	var f: HexField = world.field
	var hud_on: bool = world.get("hud") == null or (world.hud as CanvasLayer).visible
	var modal: bool = world.has_method("any_modal_open") and bool(world.call("any_modal_open"))
	var show_: bool = _want >= 0 and _want == hex and hud_on and not modal
	_alpha = move_toward(_alpha, 1.0 if show_ else 0.0, delta * (1.6 if show_ else 3.5))
	if _want != hex and _alpha <= 0.0:
		hex = _want
		if hex >= 0:
			_build(f)
	visible = _alpha > 0.0 and hex >= 0
	if not visible:
		return
	var frac: float = f.removed_fraction(hex)
	var laser: bool = _mat.shader == _shader_mix
	var beat: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * TAU * PULSE_HZ)
	if laser:  # [v10guide] a clear pulse, steady under reduced motion
		_mat.set_shader_parameter("alpha", _alpha * (0.85 if Settings.reduced_motion else 0.78 + 0.14 * beat))
		_mat.set_shader_parameter("tint", FxPalette.shown(FxPalette.MARK))
	else:
		_mat.set_shader_parameter("alpha", strength * _alpha * (0.8 if Settings.reduced_motion else 0.6 + 0.4 * beat))
		_mat.set_shader_parameter("tint", FxPalette.PAY)
	_label.pixel_size = 0.0008 * Settings.text_factor()
	_label.text = "%d%%" % int(floor(frac * 100.0))
	_label.visible = show_label
	_label.modulate.a = _alpha
	_label.outline_modulate.a = 0.55 * _alpha
	_height_t -= delta
	if _height_t <= 0.0:  # junk mounds settle as the hex is cleaned: keep the line on the ground
		_height_t = HEIGHT_REFRESH_S
		_mesh(f)


func _build(f: HexField) -> void:
	if f is SphereField:  # [orbB] the globe: the cell's own frame and corners
		_build_sphere(f as SphereField)
		return
	_clip_yard(null)
	if not _cache.has(hex):
		_cache[hex] = contour(f, hex, maxf(STEP_M, f.hex_size * 0.06))
	_loops = _cache[hex]
	_inward.clear()
	for loop: PackedVector2Array in _loops:
		_inward.append(_inward_sign(f, loop))
	_height_t = 0.0
	_mesh(f)
	var c: Vector3 = f.hex_center(hex)
	_label.position = Vector3(c.x, _surface(f, c.x, c.z) + 1.9, c.z)


## +1 when a loop's left-hand normal points into the hex, else -1.
func _inward_sign(f: HexField, loop: PackedVector2Array) -> float:
	var n: int = loop.size()
	var vote: float = 0.0
	for k: int in [0, n / 3, (2 * n) / 3]:
		var a: Vector2 = loop[k]
		var b: Vector2 = loop[(k + 1) % n]
		var t: Vector2 = (b - a).normalized()
		var nl := Vector2(-t.y, t.x)
		vote += signf(inside_value(f, hex, a + nl * 0.3))
	return 1.0 if vote >= 0.0 else -1.0


## Use the same site frames as the junk keep-out, even while a yard is still streaming in.
## Only look up the pad on a change of cell. A distant pad on the far side of the globe
## can project onto the same x/z, so only consider pads within a cell of the quay.
func _clip_yard(ko: YardKeepOut) -> void:
	if ko:
		var local: Transform3D = ko.xf_inv * global_transform
		for inv: Transform3D in ko.pads.values():
			var candidate: Transform3D = inv * global_transform
			if candidate.origin.length_squared() < local.origin.length_squared():
				local = candidate
		if local.origin.length_squared() < 40.0 * 40.0:
			_mat.set_shader_parameter("yard_from_hex", Projection(local))
			_mat.set_shader_parameter("yard_half", YardKeepOut.PAD_HALF_M)
			return
	_mat.set_shader_parameter("yard_half", -1.0)


## [orbB] On the globe this node sits on the cell's centre with local up (+Y); loops are in metres
## east/south of it, along the cell's real corners (subdivided so the line hugs the terrain).
func _build_sphere(f: SphereField) -> void:
	var ctr: Vector3 = f.grid.centers[hex]
	var fr: Basis = SphereGrid.frame(ctr)
	global_transform = Transform3D(fr, f.terrain.ground(ctr))
	_clip_yard(f.keep_out.get_object() as YardKeepOut if f.keep_out.is_valid() else null)
	if not _cache.has(hex):
		var loop := PackedVector2Array()
		var cs: PackedVector3Array = f.grid.corners(hex)
		for k: int in cs.size():
			var a: Vector3 = cs[k] - ctr
			var b: Vector3 = cs[(k + 1) % cs.size()] - ctr
			var pa := Vector2(a.dot(fr.x), a.dot(fr.z)) * f.grid.radius_m
			var pb := Vector2(b.dot(fr.x), b.dot(fr.z)) * f.grid.radius_m
			for s: int in 6:
				loop.append(pa.lerp(pb, s / 6.0))
		var arr: Array[PackedVector2Array] = [loop]
		_cache[hex] = arr
	_loops = _cache[hex]
	_inward.clear()
	for loop: PackedVector2Array in _loops:  # the left normal points in when it faces the centre
		var a: Vector2 = loop[0]
		var t: Vector2 = (loop[1] - a).normalized()
		_inward.append(1.0 if Vector2(-t.y, t.x).dot(-a) >= 0.0 else -1.0)
	_height_t = 0.0
	_mesh(f)
	_label.position = Vector3(0.0, _surface(f, 0.0, 0.0) + 1.9, 0.0)


func _surface(f: HexField, x: float, z: float) -> float:
	if f is SphereField and hex >= 0:  # [orbB] ground (+ heap) height in this node's frame
		var sf: SphereField = f
		var ctr: Vector3 = sf.grid.centers[hex]
		var fr: Basis = SphereGrid.frame(ctr)
		var d: Vector3 = (ctr + (fr.x * x + fr.z * z) / sf.grid.radius_m).normalized()
		var g: Vector3 = sf.terrain.ground(d)
		g += d * sf.ground_height(hex, g)
		# [fx] The line lies on what Lumi walks on: the yard's pad, a quay, a kerb stand over the
		# terrain, and the line drawn on the terrain was hidden under them ("Clean the glowing hex"
		# and nothing to see at the first base: G12's frames, 9 Dec). Static things only, up to CLIMB_M.
		if is_inside_tree() and get_world_3d() != null:
			# from above Lumi's own feet too: the yard's pad can stand higher over the terrain than CLIMB_M
			var lumi: Node3D = world.get("patch") as Node3D if world else null
			var top: float = maxf(g.length() + CLIMB_M, (lumi.global_position.length() + 1.0) if lumi else 0.0)
			# Parked cars, furniture and moving bodies must occlude the line, never lift it.
			var q := PhysicsRayQueryParameters3D.create(d * top, g - d * 0.05, PhysLayers.WORLD)
			q.collide_with_areas = false
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit["collider"] is StaticBody3D:
				g = (hit["position"] as Vector3) + d * PAD_LIFT_M  # a pad's drawn top stands over its collider
		return (global_transform.affine_inverse() * g).y
	var lay: CityLayout = f.layout
	var y: float = lay.height_at(x, z) if lay else 0.0
	var p := Vector3(x, 0.0, z)
	return y + f.ground_height(f.hex_at(p + (f.border_warp(p) if f.natural_borders else Vector3.ZERO)), p)


func _mesh(f: HexField) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for li: int in _loops.size():
		var loop: PackedVector2Array = _loops[li]
		var inw: float = _inward[li]
		var n: int = loop.size()
		var ys := PackedFloat32Array()
		ys.resize(n)
		for i: int in n:
			ys[i] = _surface(f, loop[i].x, loop[i].y) + LIFT_M
		var dist: float = 0.0
		for i: int in n:
			var j: int = (i + 1) % n
			var seg: float = loop[i].distance_to(loop[j])
			_quad(st, loop, ys, i, dist, dist + seg, inw, true)
			if WASH_M > 0.0:
				_quad(st, loop, ys, i, dist, dist + seg, inw, false)
			if strength >= 1.0:
				_curtain(st, loop, ys, i, dist, dist + seg)
			dist += seg
	_mi.mesh = st.commit()


static func _normal_at(loop: PackedVector2Array, i: int) -> Vector2:
	var n: int = loop.size()
	var t: Vector2 = (loop[(i + 1) % n] - loop[(i - 1 + n) % n]).normalized()
	return Vector2(-t.y, t.x)


## One segment of the line ribbon (line = true) or of the inner wash band.
func _quad(st: SurfaceTool, loop: PackedVector2Array, ys: PackedFloat32Array, i: int, u0: float, u1: float, inw: float, line: bool) -> void:
	var n: int = loop.size()
	var j: int = (i + 1) % n
	var na: Vector2 = _normal_at(loop, i) * inw
	var nb: Vector2 = _normal_at(loop, j) * inw
	var a: Vector2 = loop[i]
	var b: Vector2 = loop[j]
	var v: Array[Vector3] = []
	var uv: Array[Vector2] = []
	if line:
		var h: float = WIDTH_M * 0.5
		v = [_v3(a - na * h, ys[i]), _v3(a + na * h, ys[i]), _v3(b + nb * h, ys[j]), _v3(b - nb * h, ys[j])]
		uv = [Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0)]
	else:
		v = [_v3(a, ys[i] - 0.005), _v3(a + na * WASH_M, ys[i] - 0.005), _v3(b + nb * WASH_M, ys[j] - 0.005), _v3(b, ys[j] - 0.005)]
		uv = [Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0)]
	var col := Color(1, 1, 1, 1.0 if line else 0.0)
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.set_uv(uv[k])
		st.add_vertex(v[k])


## [v9d] One segment of the standing glow on the border (UV.y 0 at the ground, 1 at the top).
func _curtain(st: SurfaceTool, loop: PackedVector2Array, ys: PackedFloat32Array, i: int, u0: float, u1: float) -> void:
	var j: int = (i + 1) % loop.size()
	var v: Array[Vector3] = [_v3(loop[i], ys[i]), _v3(loop[i], ys[i] + CURTAIN_M), _v3(loop[j], ys[j] + CURTAIN_M), _v3(loop[j], ys[j])]
	var uv: Array[Vector2] = [Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0)]
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(1, 1, 1, 0.5))
		st.set_uv(uv[k])
		st.add_vertex(v[k])


static func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


# --- The contour (pure; tests) -----------------------------------------------------------------

## > 0 inside hex h, < 0 outside, 0 on its border: half the distance margin to the nearest
## neighbouring centre, measured at the warped position (hex cells are the Voronoi cells of the
## centres, so this is continuous and exact at the edges).
static func inside_value(f: HexField, h: int, p: Vector2) -> float:
	var p3 := Vector3(p.x, 0.0, p.y)
	if f.natural_borders:
		p3 += f.border_warp(p3)
	var w := Vector2(p3.x, p3.z)
	var a: Vector2i = f.hex_axial[h]
	var c: Vector2 = Hex.axial_to_world(a, f.hex_size)
	var dc: float = w.distance_to(c)
	var m: float = INF
	for d: Vector2i in Hex.DIRECTIONS:
		m = minf(m, w.distance_to(Hex.axial_to_world(a + d, f.hex_size)) - dc)
	return m * 0.5


## The hex's border as closed loops in the XZ plane (marching squares over inside_value, linear
## edge interpolation, one Chaikin pass). Warp islands under MIN_LOOP_M are dropped.
static func contour(f: HexField, h: int, step_m: float = STEP_M) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if h < 0 or h >= f.hex_count():
		return out
	var c3: Vector3 = f.hex_center(h)
	var ext: float = f.hex_size * 2.2 + step_m * 2.0
	var n: int = int(ceil(ext * 2.0 / step_m)) + 1
	var o := Vector2(c3.x - ext, c3.z - ext)
	var val := PackedFloat32Array()
	val.resize(n * n)
	for j: int in n:
		for i: int in n:
			val[j * n + i] = inside_value(f, h, o + Vector2(i, j) * step_m)
	# Edge ids: horizontal (i,j)-(i+1,j) = 2*(j*n+i); vertical (i,j)-(i,j+1) = 2*(j*n+i)+1.
	var pts: Dictionary = {}
	var adj: Dictionary = {}
	for j: int in n - 1:
		for i: int in n - 1:
			var v0: float = val[j * n + i]
			var v1: float = val[j * n + i + 1]
			var v2: float = val[(j + 1) * n + i + 1]
			var v3: float = val[(j + 1) * n + i]
			var code: int = (1 if v0 > 0.0 else 0) | (2 if v1 > 0.0 else 0) | (4 if v2 > 0.0 else 0) | (8 if v3 > 0.0 else 0)
			if code == 0 or code == 15:
				continue
			var eb: int = 2 * (j * n + i)  # bottom: (i,j)-(i+1,j)
			var er: int = 2 * (j * n + i + 1) + 1  # right: (i+1,j)-(i+1,j+1)
			var et: int = 2 * ((j + 1) * n + i)  # top: (i,j+1)-(i+1,j+1)
			var el: int = 2 * (j * n + i) + 1  # left: (i,j)-(i,j+1)
			var p00: Vector2 = o + Vector2(i, j) * step_m
			var p10: Vector2 = p00 + Vector2(step_m, 0)
			var p11: Vector2 = p00 + Vector2(step_m, step_m)
			var p01: Vector2 = p00 + Vector2(0, step_m)
			pts[eb] = _lerp0(p00, p10, v0, v1)
			pts[er] = _lerp0(p10, p11, v1, v2)
			pts[et] = _lerp0(p01, p11, v3, v2)
			pts[el] = _lerp0(p00, p01, v0, v3)
			var segs: Array = []
			match code:
				1, 14: segs = [[el, eb]]
				2, 13: segs = [[eb, er]]
				3, 12: segs = [[el, er]]
				4, 11: segs = [[er, et]]
				6, 9: segs = [[eb, et]]
				7, 8: segs = [[el, et]]
				5, 10:
					var mid: bool = (v0 + v1 + v2 + v3) * 0.25 > 0.0
					if (code == 5) == mid:
						segs = [[el, et], [eb, er]]
					else:
						segs = [[el, eb], [er, et]]
			for s: Array in segs:
				_link(adj, int(s[0]), int(s[1]))
				_link(adj, int(s[1]), int(s[0]))
	# Walk the segment graph into loops.
	var seen: Dictionary = {}
	for start: Variant in adj:
		if seen.has(start):
			continue
		var loop := PackedVector2Array()
		var prev: int = -1
		var cur: int = int(start)
		var length: float = 0.0
		while cur >= 0 and not seen.has(cur):
			seen[cur] = true
			if not loop.is_empty():
				length += loop[-1].distance_to(pts[cur])
			loop.append(pts[cur])
			var nxt: int = -1
			for e: Variant in adj[cur]:
				if int(e) != prev and not seen.has(e):
					nxt = int(e)
					break
			prev = cur
			cur = nxt
		if loop.size() >= 4 and length >= MIN_LOOP_M:
			out.append(_chaikin(loop))
	return out


static func _lerp0(a: Vector2, b: Vector2, va: float, vb: float) -> Vector2:
	var d: float = va - vb
	var t: float = 0.5 if absf(d) < 1e-6 else clampf(va / d, 0.0, 1.0)
	return a.lerp(b, t)


static func _link(adj: Dictionary, a: int, b: int) -> void:
	if not adj.has(a):
		adj[a] = []
	(adj[a] as Array).append(b)


## One pass of corner cutting on a closed loop: the marching-squares stair-steps become a curve.
static func _chaikin(loop: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n: int = loop.size()
	for i: int in n:
		var a: Vector2 = loop[i]
		var b: Vector2 = loop[(i + 1) % n]
		out.append(a.lerp(b, 0.25))
		out.append(a.lerp(b, 0.75))
	return out
