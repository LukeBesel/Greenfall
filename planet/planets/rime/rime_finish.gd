extends Node3D
## [rime-finish] Rime's own moment at 100% clean: the ice opens and the northern lights wake.
## WREN's promise on landing was "You used to ask me what a lake sounds like. Let's wake this one
## up so you can hear it." So, beside Lumi: a crack runs calmly out across the ice, opens into a
## lead of dark water that steams a little, warm light comes up from below it and from under the
## ice round the camp, and the aurora swells into slow green-violet curtains overhead.
## A letterboxed beat (story/cine.gd: Space pauses, Esc skips, HUD and controls always come back),
## about 34 s. Numbers: data/planets/rime/finish.json.
##   RimeFinish.play(world, ctx) -> Node   ctx: planet, index, lumi, site (all optional)
## The returned node emits `finished` exactly once (also when skipped). It never pauses the tree,
## may be freed at any moment, and stays afterwards as the opened water and a fainter aurora
## until the world is left (a second play() replaces it).
## Preview: planet/planets/rime/finish_preview.tscn. In the game: --rime-finish=S (needs the
## shared call, planet/planets/rime/shared_requests/finish_call.md).

signal finished

const GROUP: StringName = &"rime_finish"
const CFG_PATH := "res://data/planets/rime/finish.json"
const LEAD_SHADER := preload("res://planet/planets/rime/rime_lead.gdshader")
const AURORA_SHADER := preload("res://planet/planets/rime/rime_aurora.gdshader")

## Where the camera stands during the beat (x to the camera's side, y up, z along the crack from
## its start): the same places as _camera()'s keys, checked when the crack's line is chosen.
const CAM_SPOTS: Array[Vector3] = [Vector3(2.6, 1.7, -9.5), Vector3(3.4, 2.0, -7.5), Vector3(8.5, 3.6, 0.5), Vector3(9.5, 3.2, -4.0)]

# l10n:begin
const LINES: Array[String] = [
	"There. Hear that, Lumi? That is what a lake sounds like.",
	"And look up. The sky came out to listen.",
]
# l10n:end

var world: Node
var ctx: Dictionary = {}
## True once `finished` went out.
var done: bool = false
## Film seconds so far (dev capture reads it).
var _t: float = 0.0

var _cfg: Dictionary = {}
var _cine: Cine
var _fb := Basis()  # the local ground frame: x right of the crack, y up, z along it
var _o := Vector3.ZERO  # where the crack starts (ground)
var _lumi_at := Vector3.ZERO
var _side: float = 1.0  # which side of the crack the camera keeps to
var _len: float = 34.0
var _path: PackedVector3Array = PackedVector3Array()  # ground points along the crack, 1 m apart
var _lead_mat: ShaderMaterial
var _aurora_mats: Array[ShaderMaterial] = []
var _glow_mat: ShaderMaterial
var _steam: CPUParticles3D
var _lamp: OmniLight3D
var _cam_from := Transform3D()
var _cam_fov_from: float = 50.0
var _said: int = 0
var _cues: Dictionary = {}
var _ending: bool = false
var _slow: float = 0.0
var _arm: float = 1.0  # the camera's spring arm, 1 = where it wants to be


static func play(p_world: Node, p_ctx: Dictionary = {}) -> Node:
	if not is_instance_valid(p_world) or not p_world.is_inside_tree():
		return null
	for old: Node in p_world.get_tree().get_nodes_in_group(GROUP):
		old.remove_from_group(GROUP)
		old.queue_free()
	var n: Node3D = (load("res://planet/planets/rime/rime_finish.gd") as GDScript).new()
	n.name = "RimeFinish"
	n.set("world", p_world)
	n.set("ctx", p_ctx)
	n.add_to_group(GROUP)
	p_world.add_child(n)
	return n


static func config() -> Dictionary:
	if not FileAccess.file_exists(CFG_PATH):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
	return d if d is Dictionary else {}


func _f(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


func _ready() -> void:
	_cfg = config()
	_len = _f("length_m", 34.0)
	_place()
	_build_lead()
	_build_glows()
	_build_steam()
	_build_aurora()
	_apply(0.0)
	_cine = Cine.new()
	_cine.world = world
	add_child(_cine)
	_cine.begin()
	if _cine.cam:
		_cine.cam.far = 2400.0
		_cam_from = _cine.cam.global_transform
		_cam_fov_from = _cine.cam.fov
	if DevHooks.has("intro-frames"):  # dev: the moment as a frame sequence (tools/intro_capture.gd)
		var cap := IntroCapture.new()
		cap.intro = self
		add_child(cap)
	print("[rime-finish] begins (%.0f s)" % _total())


func _total() -> float:
	return _f("total_s", 34.0)


# --- Where --------------------------------------------------------------------------------------

func _lumi() -> Node3D:
	var l: Variant = ctx.get("lumi")
	if l is Node3D and is_instance_valid(l):
		return l
	var p: Variant = world.get("patch") if is_instance_valid(world) else null
	return p as Node3D if p is Node3D and is_instance_valid(p) else null


func _site_centre() -> Variant:
	var s: Variant = ctx.get("site")
	if s is Node3D and is_instance_valid(s):
		return (s as Node3D).global_position
	if s is Vector3:
		return s
	return null


## Ground under p (a ray along the local up; the terrain, the site's ice). `ok` false when nothing
## was hit: the point then stays on the plane through the start.
func _ground(p: Vector3, up: Vector3) -> Array:
	var w3d: World3D = get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return [p, false]
	var q := PhysicsRayQueryParameters3D.create(p + up * 5.0, p - up * 7.0)
	var lumi: Node3D = _lumi()
	if lumi is CollisionObject3D:
		q.exclude = [(lumi as CollisionObject3D).get_rid()]
	var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return [p, false]
	return [hit["position"] as Vector3, true]


## Picks the crack's line: starting a few steps from Lumi, along the direction with the evenest
## ground (no cabin, tank or kerb in the way), and by choice leading away from the camp's middle.
func _place() -> void:
	var lumi: Node3D = _lumi()
	var cam: Camera3D = get_viewport().get_camera_3d()
	var at: Vector3 = lumi.global_position if lumi else (cam.global_position if cam else global_position)
	var up: Vector3 = WorldUp.at(world, at)
	var g: Array = _ground(at, up)
	_lumi_at = g[0] if g[1] else at
	var fb: Basis = Basis() if up.is_equal_approx(Vector3.UP) else SphereGrid.frame(up)
	var want := Vector3.ZERO
	var centre: Variant = _site_centre()
	if centre is Vector3:
		want = WorldUp.flat(world, at, at - (centre as Vector3))
	if want == Vector3.ZERO and cam:
		want = WorldUp.flat(world, at, -cam.global_basis.z)
	if want == Vector3.ZERO:
		want = fb.z
	var lead_in: float = _f("start_m", 5.0)
	# Candidate lines: [start, direction, cost of choosing it, outer side (+1 / -1 / 0 unknown)].
	var cands: Array = []
	var ring: float = _f("camp_ring_m", 29.0)
	if centre is Vector3 and WorldUp.flat(world, at, at - (centre as Vector3)) != Vector3.ZERO \
			and (at - (centre as Vector3)).length() < _f("camp_near_m", 75.0):
		# At a base: across the open ice just outside the yard, on Lumi's side of the camp, so the
		# camp and its lamps stand behind the water.
		var c: Vector3 = centre
		for i: int in 16:
			var ang: float = TAU * i / 16.0
			var out: Vector3 = want.rotated(up, ang)
			var along: Vector3 = up.cross(out)
			cands.append([c + out * ring - along * (_len * 0.5 + lead_in) , along, absf(wrapf(ang, -PI, PI)) * 0.25, -1.0])
	else:
		for i: int in 16:
			var ang: float = TAU * i / 16.0
			cands.append([_lumi_at, want.rotated(up, ang), absf(wrapf(ang, -PI, PI)) * 0.12, 0.0])
	var best: Array = cands[0]
	var best_score: float = INF
	for cand: Array in cands:
		var from: Vector3 = cand[0]
		var dir: Vector3 = cand[1]
		var right: Vector3 = up.cross(dir)
		var bumps: float = 0.0
		var prev: Vector3 = _ground(from + dir * lead_in, up)[0]
		var lo: float = INF
		var hi: float = -INF
		for k: int in 12:
			var p: Vector3 = from + dir * (lead_in + _len * k / 11.0)
			var h: Array = _ground(p, up)
			var step: float = absf(((h[0] as Vector3) - prev).dot(up))
			if not h[1]:
				bumps += 0.5
			elif step > 0.45:
				bumps += 1.0 + step
			prev = h[0]
			lo = minf(lo, prev.dot(up))
			hi = maxf(hi, prev.dot(up))
			# Room either side: walls and tanks beside the water crowd the picture.
			var chest: Vector3 = (h[0] as Vector3) + up * 1.2
			for sgn: float in [-1.0, 1.0]:
				if not _sees(chest, chest + right * sgn * 7.0):
					bumps += 0.6
		# The camera's places must be free too: a cabin beside the start hides the whole beat.
		var o_c: Vector3 = _ground(from + dir * lead_in, up)[0]
		var mid_c: Vector3 = _ground(from + dir * (lead_in + _len * 0.45), up)[0] + up * 1.4
		var worst: float = INF
		for sgn: float in ([float(cand[3])] if float(cand[3]) != 0.0 else [1.0, -1.0]):
			var blocked_n: float = 0.0
			for cp: Vector3 in CAM_SPOTS:
				var eye: Vector3 = o_c + right * (cp.x * sgn) + up * cp.y + dir * cp.z
				if not _sees(mid_c, eye):
					blocked_n += 2.0
				# The water itself must show: a drift between the camera and the lead hides it.
				for f: float in [0.25, 0.5, 0.75]:
					var wp: Vector3 = _ground(from + dir * (lead_in + _len * f), up)[0] + up * 0.25
					if not _sees(wp, eye):
						blocked_n += 0.7
				if not _sees(eye, eye + (dir * 60.0 + up * 22.0).normalized() * 40.0):
					blocked_n += 1.0
			worst = minf(worst, blocked_n)
		var score: float = bumps + float(cand[2]) + (hi - lo) * 1.2 + worst  # water lies level
		if score < best_score:
			best_score = score
			best = cand
	var best_dir: Vector3 = best[1]
	var g0: Array = _ground((best[0] as Vector3) + best_dir * lead_in, up)
	var start: Vector3 = g0[0]
	if float(best[3]) != 0.0:
		_lumi_at = start - best_dir * lead_in  # the camera's heights are measured from here
	var z: Vector3 = best_dir.normalized()
	var x: Vector3 = up.cross(z).normalized()
	_fb = Basis(x, up, z)
	_o = start
	global_transform = Transform3D(_fb, _o)
	# The path, a gentle wander, each point dropped onto the ground.
	var last_y: float = 0.0
	for k: int in int(_len) + 1:
		var s: float = float(k)
		var lx: float = sin(s * 0.21) * 1.1 + sin(s * 0.47 + 1.3) * 0.35
		var hgt: Array = _ground(_o + _fb * Vector3(lx, 0.0, s), up)
		var ly: float = ((hgt[0] as Vector3) - _o).dot(up) if hgt[1] else last_y
		if absf(ly - last_y) > 0.5:  # a prop in the way: pass under it at the old level
			ly = last_y
		last_y = ly
		_path.append(Vector3(lx, ly, s))
	# Water lies level: even the heights out along the line, so it does not ride over a drift.
	for pass_n: int in 3:
		var ys := PackedFloat32Array()
		for i: int in _path.size():
			var sum: float = 0.0
			for d: int in range(-3, 4):
				sum += _path[clampi(i + d, 0, _path.size() - 1)].y
			ys.append(sum / 7.0)
		for i: int in _path.size():
			_path[i].y = ys[i]
	# The camera keeps to the side with the clearer view of the water and of the sky.
	var mid: Vector3 = _o + _fb * (_path[int(_len * 0.45)] + Vector3(0, 1.0, 0))
	var votes: float = 0.0
	for sgn: float in [1.0, -1.0]:
		for cp: Vector3 in CAM_SPOTS:
			var from: Vector3 = _o + _fb * Vector3(cp.x * sgn, cp.y, cp.z)
			if _sees(from, mid):
				votes += sgn
			if _sees(from, from + _fb * Vector3(-4.0 * sgn, 30.0, 60.0).normalized() * 45.0):
				votes += sgn
	_side = -1.0 if votes < 0.0 else 1.0
	if float(best[3]) != 0.0:
		_side = float(best[3])  # x points at the camp, so the camera stands on the far side


func _sees(from: Vector3, to: Vector3) -> bool:
	return _first_hit(from, to) == INF


## Distance from `from` to the first thing between it and `to` (INF = a clear line). Cast both
## ways: trimesh colliders only stop a ray from their front.
func _first_hit(from: Vector3, to: Vector3) -> float:
	var w3d: World3D = get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return INF
	var near: float = INF
	var lumi: Node3D = _lumi()
	for pair: Array in [[from, to], [to, from]]:
		var q := PhysicsRayQueryParameters3D.create(pair[0], pair[1])
		if lumi is CollisionObject3D:
			q.exclude = [(lumi as CollisionObject3D).get_rid()]
		var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			near = minf(near, from.distance_to(hit["position"] as Vector3))
	return near


func _path_at(s: float) -> Vector3:
	var k: float = clampf(s, 0.0, float(_path.size() - 1))
	var i: int = mini(int(k), _path.size() - 2)
	return _path[i].lerp(_path[i + 1], k - float(i))


## Half width of the open water s metres along: a long lens, blunt at the near end.
func _half_width(s: float) -> float:
	var k: float = clampf(s / _len, 0.0, 1.0)
	return _f("width_m", 2.5) * pow(sin(PI * pow(k, 0.8)), 0.7) * smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.86, 1.0, k))


# --- Pieces -------------------------------------------------------------------------------------

func _ribbon(st: SurfaceTool, pts: PackedVector3Array, s0: float, widths: PackedFloat32Array, cover: float) -> void:
	const COLS := 8
	var lift: float = 0.06
	for i: int in pts.size() - 1:
		for j: int in COLS:
			var quad: Array = []
			for c: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var ii: int = i + int(c[1])
				var p: Vector3 = pts[ii]
				var fwd: Vector3 = (pts[mini(ii + 1, pts.size() - 1)] - pts[maxi(ii - 1, 0)])
				var right: Vector3 = Vector3.UP.cross(fwd).normalized()
				var across: float = (float(j + int(c[0])) / COLS * 2.0 - 1.0) * (widths[ii] * 1.35 + cover)
				var seg: float = p.distance_to(pts[0]) if s0 > 0.0 else p.z
				quad.append([p + right * across + Vector3(0, lift, 0), Vector2(across, s0 + seg), Vector2(widths[ii], 0.0)])
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.set_uv(quad[idx][1])
				st.set_uv2(quad[idx][2])
				st.add_vertex(quad[idx][0])


func _build_lead() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var widths := PackedFloat32Array()
	for i: int in _path.size():
		widths.append(_half_width(float(i)))
	_ribbon(st, _path, 0.0, widths, 1.3)
	# Side cracks: hairlines that leave the main one at a slant and die out.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var n_side: int = int(_f("side_cracks", 7.0))
	for b: int in n_side:
		var s: float = lerpf(2.0, _len - 3.0, (b + rng.randf() * 0.6) / n_side)
		var sgn: float = 1.0 if b % 2 == 0 else -1.0
		var ang: float = sgn * rng.randf_range(0.5, 1.1)
		var dir0 := Vector3(sin(ang), 0, cos(ang))
		# From the water's edge, not its middle (a hairline across open water).
		var from: Vector3 = _path_at(s) + dir0 * ((_half_width(s) * 1.5 + 0.9) / maxf(absf(dir0.x), 0.3))
		from.y = _path_at(s).y
		var pts := PackedVector3Array()
		var w0 := PackedFloat32Array()
		var ln: float = rng.randf_range(3.0, 7.5)
		var dir := Vector3(sin(ang), 0, cos(ang))
		var p: Vector3 = from
		for k: int in int(ln) + 1:
			pts.append(p)
			w0.append(0.0)
			dir = dir.rotated(Vector3.UP, rng.randf_range(-0.35, 0.35))
			var nxt: Vector3 = p + dir
			var hg: Array = _ground(_o + _fb * nxt, _fb.y)
			if hg[1]:
				var ny: float = ((hg[0] as Vector3) - _o).dot(_fb.y)
				if absf(ny - p.y) < 0.4:
					nxt.y = ny
			p = nxt
		_ribbon(st, pts, s + 0.5, w0, 0.45)
	_lead_mat = ShaderMaterial.new()
	_lead_mat.shader = LEAD_SHADER
	_lead_mat.render_priority = 2
	var mi := MeshInstance3D.new()
	mi.name = "Lead"
	mi.mesh = st.commit()
	mi.material_override = _lead_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# One warm light over the water, for the ice lips, the steam and Lumi.
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.62, 0.3)
	_lamp.omni_range = 15.0
	_lamp.omni_attenuation = 1.4
	_lamp.shadow_enabled = false
	_lamp.light_specular = 0.0  # no hot spot on the water
	_lamp.light_energy = 0.0
	_lamp.position = _path_at(_len * 0.42) + Vector3(0, 1.1, 0)
	add_child(_lamp)


## Warm light under the ice round the camp: soft amber patches on the ground that come up one
## after another, nearest first.
func _build_glows() -> void:
	var n: int = int(_f("under_ice_lights", 14.0))
	if n <= 0:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float wake = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.6, 0.24);
varying float delay;
void vertex() { delay = INSTANCE_CUSTOM.x; }
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float on = smoothstep(delay, delay + 0.3, wake);
	float core = pow(clamp(1.0 - r, 0.0, 1.0), 2.2);
	ALBEDO = warm;
	ALPHA = core * on * 0.5;
}"""
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = sh
	_glow_mat.render_priority = 1
	quad.material = _glow_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	var rng := RandomNumberGenerator.new()
	rng.seed = 5519
	var spots: Array = []
	var mid: Vector3 = _path_at(_len * 0.5)
	var tries: int = 0
	while spots.size() < n and tries < n * 6:
		tries += 1
		var ang: float = rng.randf() * TAU
		var dist: float = rng.randf_range(11.0, _f("lights_reach_m", 58.0))
		var lp: Vector3 = mid + Vector3(sin(ang) * dist, 0, cos(ang) * dist * 1.25)
		if absf(lp.x - _path_at(lp.z).x) < 7.0 and lp.z > -3.0 and lp.z < _len + 3.0:
			continue
		var hg: Array = _ground(_o + _fb * lp, _fb.y)
		if not hg[1]:
			continue
		var ly: float = ((hg[0] as Vector3) - _o).dot(_fb.y)
		if absf(ly - mid.y) > 1.6:  # a roof, a tank
			continue
		spots.append([Vector3(lp.x, ly + 0.09, lp.z), rng.randf_range(5.0, 10.0), clampf((dist - 11.0) / 50.0, 0.0, 1.0) * 0.7])
	mm.instance_count = spots.size()
	for i: int in spots.size():
		var r: float = spots[i][1]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(r, 1.0, r * rng.randf_range(0.6, 0.9))).rotated(Vector3.UP, rng.randf() * TAU), spots[i][0]))
		mm.set_instance_custom_data(i, Color(spots[i][2], 0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "UnderIce"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 8.0
	add_child(mmi)


func _build_steam() -> void:
	var st := CPUParticles3D.new()
	st.name = "Steam"
	st.amount = int(_f("steam_low" if Settings.quality <= 0 else "steam", 28.0 if Settings.quality <= 0 else 44.0))
	st.lifetime = 7.0
	st.local_coords = true
	var pts := PackedVector3Array()
	var s: float = 3.0
	while s < _len - 3.0:
		var hw: float = _half_width(s) * 0.6
		pts.append(_path_at(s) + Vector3(-hw, 0.15, 0))
		pts.append(_path_at(s) + Vector3(hw, 0.15, 0))
		pts.append(_path_at(s) + Vector3(0, 0.15, 0))
		s += 1.5
	st.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	st.emission_points = pts
	st.direction = Vector3.UP
	st.spread = 14.0
	st.gravity = Vector3(0.08, 0.1, 0.0)
	st.initial_velocity_min = 0.25
	st.initial_velocity_max = 0.6
	st.scale_amount_min = 1.6
	st.scale_amount_max = 3.6
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.5))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = gt
	m.albedo_color = Color(0.95, 0.93, 0.9, 0.3)
	q.material = m
	st.mesh = q
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	st.color_ramp = fade
	var cr := Curve.new()
	cr.add_point(Vector2(0, 0.35))
	cr.add_point(Vector2(1, 1.0))
	st.scale_amount_curve = cr
	st.emitting = false
	add_child(st)
	_steam = st


## Three curtains across the sky the crack points at, far off and high.
func _build_aurora() -> void:
	var bands: Array = _cfg.get("aurora_bands", [
		{"r": 520.0, "az": -0.25, "span": 1.5, "h0": 120.0, "h1": 400.0, "k": 1.0},
		{"r": 640.0, "az": 0.55, "span": 1.2, "h0": 190.0, "h1": 520.0, "k": 0.75},
		{"r": 430.0, "az": -1.0, "span": 1.0, "h0": 150.0, "h1": 380.0, "k": 0.6},
	])
	for bi: int in bands.size():
		var b: Dictionary = bands[bi]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SEG := 40
		const ROWS := 5
		var r: float = float(b.get("r", 500.0))
		var az0: float = float(b.get("az", 0.0))
		var span: float = float(b.get("span", 1.2))
		var grid: Array = []
		for i: int in SEG + 1:
			var u: float = float(i) / SEG
			var az: float = az0 + (u - 0.5) * 2.0 * span
			var rr: float = r * (1.0 + 0.12 * sin(u * 11.0 + bi * 2.0) + 0.05 * sin(u * 29.0))
			var col: Array = []
			for j: int in ROWS + 1:
				var v: float = float(j) / ROWS
				var y: float = lerpf(float(b.get("h0", 120.0)), float(b.get("h1", 380.0)), v)
				col.append([Vector3(sin(az) * rr, y, cos(az) * rr), Vector2(u, v), Vector3(-sin(az), 0, -cos(az))])
			grid.append(col)
		for i: int in SEG:
			for j: int in ROWS:
				for c: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var e: Array = grid[i + int(c[0])][j + int(c[1])]
					st.set_normal(e[2])
					st.set_uv(e[1])
					st.add_vertex(e[0])
		var mat := ShaderMaterial.new()
		mat.shader = AURORA_SHADER
		mat.set_shader_parameter("phase", bi * 1.7)
		mat.set_shader_parameter("rays", 38.0 + bi * 9.0)
		mat.set_meta("k", float(b.get("k", 1.0)))
		var mi := MeshInstance3D.new()
		mi.name = "Aurora%d" % bi
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 60.0
		add_child(mi)
		_aurora_mats.append(mat)


# --- The beat -------------------------------------------------------------------------------------

static func _ease(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)


## Everything the picture shows at film second t. After the film (`settled`), the calm rest state.
func _apply(t: float) -> void:
	var crack_s: float = _f("crack_from_s", 2.0)
	var crack_e: float = _f("crack_to_s", 11.0)
	var front: float = lerpf(-1.0, _len + 2.0, _ease(t, crack_s, crack_e) * 0.5 + 0.5 * clampf((t - crack_s) / (crack_e - crack_s), 0.0, 1.0))
	var open: float = _ease(t, _f("open_from_s", 6.5), _f("open_to_s", 17.0))
	var glow: float = _ease(t, _f("glow_from_s", 9.0), _f("glow_to_s", 19.0))
	var lights: float = clampf((t - _f("lights_from_s", 13.0)) / _f("lights_over_s", 9.0), 0.0, 1.0) * 1.3
	var aur: float = _ease(t, _f("aurora_from_s", 16.0), _f("aurora_to_s", 29.0))
	if done:
		front = _len + 2.0
		open = 1.0
		glow = _f("glow_after", 0.7)
		lights = 1.3
		aur = _f("aurora_after", 0.55)
	if _lead_mat:
		_lead_mat.set_shader_parameter("front", front)
		_lead_mat.set_shader_parameter("open", open)
		_lead_mat.set_shader_parameter("glow", glow)
		_lead_mat.set_shader_parameter("t_slow", _slow)
	if _glow_mat:
		_glow_mat.set_shader_parameter("wake", lights)
	if _lamp:
		_lamp.light_energy = glow * _f("lamp_energy", 1.6)
	if _steam:
		_steam.emitting = open > 0.35
	for m: ShaderMaterial in _aurora_mats:
		m.set_shader_parameter("strength", aur * float(m.get_meta("k", 1.0)) * _f("aurora_strength", 1.0))
		m.set_shader_parameter("t_slow", _slow)


## The camera: one unbroken slow move. From the play camera to a low look along the crack past
## Lumi, out to the side and up as the water opens, then a tilt to the sky.
func _camera(t: float) -> void:
	if _cine == null or not is_instance_valid(_cine) or _cine.cam == null or not is_instance_valid(_cine.cam):
		return
	var sx: float = _side
	var keys: Array = [
		[0.0, Vector3(sx * 2.6, 1.7, -9.5), Vector3(0, 0.3, 8.0), 50.0],
		[11.0, Vector3(sx * 3.4, 2.0, -7.5), Vector3(0, 0.2, 12.0), 50.0],
		[20.0, Vector3(sx * 8.5, 3.6, 0.5), Vector3(0, 0.6, _len * 0.5), 52.0],
		[29.0, Vector3(sx * 9.5, 3.2, -4.0), Vector3(sx * -4.0, 15.0, _len * 0.9), 56.0],
		[_total(), Vector3(sx * 9.8, 3.2, -4.6), Vector3(sx * -4.0, 16.5, _len * 0.9), 56.0],
	]
	if Settings.reduced_motion:  # one still place; only the look rises
		for k: Array in keys:
			k[1] = Vector3(sx * 8.5, 3.4, -3.0)
	var pos: Vector3 = keys[0][1]
	var look: Vector3 = keys[0][2]
	var fov: float = keys[0][3]
	for i: int in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if t >= float(a[0]):
			var k: float = smoothstep(0.0, 1.0, clampf((t - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0))
			pos = (a[1] as Vector3).lerp(b[1], k)
			look = (a[2] as Vector3).lerp(b[2], k)
			fov = lerpf(a[3], b[3], k)
	var base_y: float = (_lumi_at - _o).dot(_fb.y)
	var eye: Vector3 = _o + _fb * (pos + Vector3(0, base_y, 0))
	# A spring arm from the water: the camera stops short of a wall between it and the lead.
	var anchor: Vector3 = _o + _fb * (_path_at(clampf(pos.z + 6.0, 1.0, _len - 1.0)) + Vector3(0, 1.4, 0))
	var blocked: float = _first_hit(anchor, eye)
	if blocked < INF:
		_arm = minf(_arm, maxf(2.0, blocked - 0.5) / maxf(anchor.distance_to(eye), 0.01))
	else:
		_arm = minf(1.0, _arm + get_process_delta_time() * 0.15)
	eye = anchor.lerp(eye, _arm)
	var want := Transform3D(Basis(), eye).looking_at(_o + _fb * look, _fb.y)
	# The first seconds ease over from wherever the play camera was.
	var k_in: float = smoothstep(0.0, 1.0, clampf(t / _f("cam_in_s", 3.0), 0.0, 1.0))
	var cam: Camera3D = _cine.cam
	cam.global_transform = _cam_from.interpolate_with(want, k_in)
	cam.fov = lerpf(_cam_fov_from, fov, k_in)


func _cue(id: String, at: float, fn: Callable) -> void:
	if _t >= at and not _cues.has(id):
		_cues[id] = true
		fn.call()


func _say(n: int) -> void:
	# WREN speaks only where her tower stands (story/wren.gd awake()).
	var wv: Variant = world.get("wren") if is_instance_valid(world) else null
	if wv is Wren and (wv as Wren).awake() and is_instance_valid(_cine) and _cine.running:
		_cine.wren(tr(LINES[n]), (wv as Wren).stage())  # a film's line goes straight to the bar
	_said = n + 1


func _soft_rumble() -> void:
	if Settings.reduced_motion or Settings.shake_intensity <= 0.0 or not Settings.last_input_pad:
		return
	Input.start_joy_vibration(Settings.last_pad_device, 0.1 * Settings.shake_intensity, 0.05 * Settings.shake_intensity, 1.4)


func _process(delta: float) -> void:
	_slow = fmod(_slow + delta, 3600.0)
	if done:
		_apply(_t)
		return
	if _ending:
		_apply(_t)
		return
	_t += delta
	_apply(_t)
	_camera(_t)
	_cue("groan", _f("crack_from_s", 2.0) - 0.4, func() -> void:
		Audio.play("groan", 0.5, -15.0)
		_soft_rumble())
	_cue("creak", 6.0, func() -> void: Audio.play("groan", 0.62, -20.0))
	_cue("steam", 12.5, func() -> void: Audio.play("steam", 0.6, -20.0))
	_cue("line0", _f("line_1_s", 14.0), _say.bind(0))
	_cue("sparkle", _f("aurora_from_s", 16.0) + 4.0, func() -> void: Audio.play("sparkle", 0.7, -16.0))
	_cue("line1", _f("line_2_s", 23.5), _say.bind(1))
	var skipped: bool = is_instance_valid(_cine) and _cine.skipped
	if _t >= _total() or skipped:
		_wrap_up(skipped)


func _wrap_up(skipped: bool) -> void:
	if _ending:
		return
	_ending = true
	print("[rime-finish] %s at %.1f s" % ["skipped" if skipped else "played", _t])
	if is_instance_valid(_cine) and _cine.running:
		_cine.ended.connect(_finish, CONNECT_ONE_SHOT)
		# Under the fade the picture becomes its rest state, so a skip leaves the same world.
		get_tree().create_timer(0.4).timeout.connect(_settle)
		_cine.end()
	else:
		_finish()


func _settle() -> void:
	_t = _total()
	_apply(_t)


func _finish() -> void:
	if done:
		return
	done = true
	_t = _total()
	_apply(_t)
	print("[rime-finish] finished")
	finished.emit()


## True until the game has the screen back (tools/intro_capture.gd asks).
func busy() -> bool:
	return not done
