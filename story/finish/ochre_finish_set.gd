class_name OchreFinishSet
extends SubViewportContainer
## [ochre-finish] The film set of Ochre's finish moment (story/finish/ochre_finish.gd): a pit of
## its own in its own 3D world, shown full screen under the film's black bars. Nothing here is in
## the game world, so the film cannot change it; free the node and everything is gone.
##
## What stands on it, all from Ochre's own kit:
##   the pit            OchrePit (planet/planets/ochre/pit.gd) with the planet's terrain material;
##   Spring Terraces    OchreSites "oasis" on a levelled pad on the rim, its gate turned to the pit;
##   the stream         a channel cut from the spring pool down the nine benches, across the wide
##                      bench and down to the pond on the pit floor, and the water that runs in it;
##   the wide bench     Bench Cut's wind pump beside the stream, Mirror Field's mirrors behind it;
##   Lumi and Juno      the game's own models, standing by the pool.
## The numbers are in data/planets/ochre/finish_shots.json ("place"). The terrain is sampled on a
## worker thread; `built` turns true when the set can be shown.
##
## The director moves the film with: frame(t, dt) once a drawn frame, the `amounts` (damp, pool,
## front, green_front, terraces, green, pond, pump, glint), and place_camera(). All lengths along the stream
## are metres from the pool's edge; `marks` names the places (crest, bench_top, bench_foot, pond).

const TERRAIN := preload("res://planet/planets/ochre/ochre_terrain.gdshader")
const WATER := preload("res://planet/planets/ochre/ochre_water.gdshader")
const SKY := preload("res://planet/planets/ochre/ochre_sky.gdshader")
const STREAM := preload("res://story/finish/ochre_finish_stream.gdshader")
const VERGE := preload("res://story/finish/ochre_finish_verge.gdshader")
const WET := preload("res://story/finish/ochre_finish_wet.gdshader")
const GLINT := preload("res://story/finish/ochre_finish_glint.gdshader")
const SPRAY := preload("res://story/finish/ochre_finish_spray.gdshader")
## The gap in the terrace walls the water leaves by (OchreSites.TERRACE_PATHS, fortieths of a turn).
const GATE_LANE: int = 12
const DR: float = 0.4  ## step of the stream's table, in the pit's own radius units

var cfg: Dictionary = {}
var vp: SubViewport
var cam: Camera3D
var built: bool = false
var pit: OchrePit
## Named places: Transform3D, x right of the stream looking down it, y up, z back up the slope.
var anchors: Dictionary = {}
## Named lengths along the stream, metres from the pool's edge.
var marks: Dictionary = {}
var length: float = 0.0
## What the director sets each frame (0..1 unless noted).
var amounts: Dictionary = {"damp": 0.0, "pool": 0.0, "front": 0.0, "green_front": 0.0, "terraces": 0.0, "green": 0.0, "pond": 0.0, "pond_clear": -1.0, "pump": 0.0, "glint": 0.0, "wide": 1.0}

var _th0: float = 1.9
var _sq0: float = 1.0
var _site_rho: float = 440.0
var _site_c := Vector2.ZERO
var _crest := Vector2.ZERO
var _pad_y: float = 99.5
var _pad_r: float = 44.0
var _pad_blend: float = 34.0
var _in := Vector2.ZERO  # toward the pit's centre
var _right := Vector2.ZERO
var _frame_b := Basis()
var _rho_a: float = 0.0  # the stream's table runs from here (pool edge)...
var _rho_b: float = 0.0  # ...down to here (in the pond)
var _p_bed := PackedFloat32Array()
var _p_s := PackedFloat32Array()
var _p_pos := PackedVector3Array()
var _nz := FastNoiseLite.new()
var _ch_in: float = 1.3
var _ch_out: float = 4.2
var _ch_depth: float = 0.3
var _ch_fill: float = 0.18
var _meander: float = 2.4
var _task: int = -1
var _made: Dictionary = {}
var _t: float = 0.0

var _terrain_mat: ShaderMaterial
var _stream_mat: ShaderMaterial
var _verge_mat: ShaderMaterial
var _wet_mat: ShaderMaterial
var _glint_mat: ShaderMaterial
var _spray_mat: ShaderMaterial
var _mirrors: Node3D
var _mirrors_seen_m: float = 420.0  # from the air the field's lamp and panes burn out as one white patch: drawn only this near
var _site_ground: ShaderMaterial
var _pool: MeshInstance3D
var _pool_mat: ShaderMaterial
var _pond: MeshInstance3D
var _pond_mat: ShaderMaterial
var _pond_y: float = 0.0
var _pump: HubLandmarkNode
var _pump_angle: float = 0.0
var _plants: Array = []  # [MultiMesh, Array of [Transform3D, metres]]
var _site: Node3D
var _rings := PackedFloat32Array()  # the ground mesh's rings (pit radius), inside out


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.world_3d = World3D.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_2X
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	add_child(vp)
	_layout()
	_light()
	cam = Camera3D.new()
	cam.near = 0.2
	cam.far = 4000.0
	vp.add_child(cam)
	cam.current = true
	_task = WorkerThreadPool.add_task(_sample_ground, true, "Ochre finish set")


func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_dress()
		built = true
		print("[ochre-finish] set built: stream %.0f m (crest %.0f, bench %.0f-%.0f, pond %.0f)" % [length,
			float(marks.get("crest", 0.0)), float(marks.get("bench_top", 0.0)), float(marks.get("bench_foot", 0.0)), float(marks.get("pond", 0.0))])


func _exit_tree() -> void:
	# A task left unwaited holds this script past the end of the game (see StorySfx.finish_pending).
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _p(key: String, fallback: float) -> float:
	return float((cfg.get("place", {}) as Dictionary).get(key, fallback))


# --- Where everything is -----------------------------------------------------------------------

func _layout() -> void:
	pit = OchrePit.new(int(_p("pit_seed", 7.0)))
	_th0 = _p("angle", 1.9)
	_sq0 = OchrePit.squash(_th0)
	_site_rho = OchrePit.RIM_RHO + _p("site_out", 62.0)
	_pad_r = _p("pad_r", 44.0)
	_pad_blend = _p("pad_blend", 34.0)
	_ch_in = _p("channel_in", 1.3)
	_ch_out = _p("channel_out", 4.2)
	_ch_depth = _p("channel_depth", 0.3)
	_ch_fill = _p("water_depth", 0.18)
	_meander = _p("meander", 2.4)
	_nz.seed = int(_p("pit_seed", 7.0)) + 911
	_nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_nz.frequency = 0.03
	var dir := Vector2(cos(_th0), sin(_th0))
	_in = -dir
	_site_c = pit.world_at(_th0, _site_rho)
	_crest = pit.world_at(_th0, OchrePit.RIM_RHO)
	_pad_y = OchrePit.RIM_Y + _p("pad_up", 0.5)
	var f := Vector3(_in.x, 0.0, _in.y)
	var x := f.cross(Vector3.UP).normalized()
	_right = Vector2(x.x, x.z)
	_frame_b = Basis(x, Vector3.UP, -f)
	_rho_a = _site_rho - 10.6 / _sq0
	_rho_b = OchrePit.POND_R - 8.0
	# The stream's table: where it runs, how high its bed is (never uphill), how far it has come.
	var n: int = int((_rho_a - _rho_b) / DR) + 1
	_p_bed.resize(n)
	_p_s.resize(n)
	_p_pos.resize(n)
	var low: float = _pad_y
	for i: int in n:
		var rho: float = _rho_a - i * DR
		var th: float = path_th(rho)
		low = minf(low, _base_y(th, rho))
		_p_bed[i] = low
	# The water lies on the ground's own facets: its points are taken at the ground mesh's rings
	# and run straight between them, as the mesh does (a curve of its own sank into the wall feet).
	_rings = PackedFloat32Array()
	var far: float = _p("far", 1500.0)
	for r: float in pit.rings():
		if r <= far:
			_rings.append(r)
	var ring_pts: Array[Vector3] = []
	for r: float in _rings:
		ring_pts.append(_water_point(r))
	var s: float = 0.0
	var ring: int = _rings.size() - 2
	for i: int in n:
		var rho: float = _rho_a - i * DR
		while ring > 0 and _rings[ring] > rho:
			ring -= 1
		var along: float = clampf((rho - _rings[ring]) / maxf(_rings[ring + 1] - _rings[ring], 0.0001), 0.0, 1.0)
		_p_pos[i] = ring_pts[ring].lerp(ring_pts[ring + 1], along)
		if i > 0:
			s += _p_pos[i].distance_to(_p_pos[i - 1])
		_p_s[i] = s
	length = s
	marks = {
		"pool": 0.0,
		"gate": metres_at(_site_rho - 26.0 / _sq0),
		"crest": metres_at(OchrePit.RIM_RHO),
		"bench_top": metres_at(OchrePit.FIELD_OUT),
		"bench_foot": metres_at(OchrePit.FIELD_IN),
		"floor": metres_at(OchrePit.FLOOR_R),
		"pond": metres_at(OchrePit.POND_R + 1.0),
		"end": length,
	}
	var site_at := Vector3(_site_c.x, _pad_y, _site_c.y)
	anchors["spring"] = Transform3D(_frame_b, site_at)
	anchors["crest"] = Transform3D(_frame_b, Vector3(_crest.x, _pad_y, _crest.y))
	anchors["pit"] = Transform3D(_frame_b, Vector3(OchrePit.CENTER.x, 0.0, OchrePit.CENTER.y))
	anchors["pond"] = Transform3D(_frame_b, Vector3(OchrePit.CENTER.x, OchrePit.FLOOR_Y, OchrePit.CENTER.y))
	for k: String in (cfg.get("anchors", {}) as Dictionary).keys():
		if not k.begins_with("_"):
			anchors[k] = Transform3D(_frame_b, point_at(float(cfg["anchors"][k])))
			marks[k] = float(cfg["anchors"][k])


## Where the water's surface is at pit radius rho (the pool's level on the base's own ground).
func _water_point(rho: float) -> Vector3:
	var r: float = clampf(rho, _rho_b, _rho_a)
	var w: Vector2 = pit.world_at(path_th(r), r)
	var d: float = w.distance_to(_site_c)
	var in_channel: float = _bed(r) - _carve(d) + _ch_fill
	return Vector3(w.x, lerpf(_pad_y + 0.07, in_channel, smoothstep(35.5, 41.0, d)), w.y)


## The stream's angle at pit radius rho: straight down the fall line, wandering a little on the way.
func path_th(rho: float) -> float:
	var env: float = smoothstep(OchrePit.RIM_RHO - 4.0, OchrePit.RIM_RHO - 34.0, rho) * smoothstep(OchrePit.POND_R, OchrePit.POND_R + 22.0, rho)
	return _th0 + _meander * _nz.get_noise_1d(rho) * env / (maxf(rho, 20.0) * _sq0)


func _idx(rho: float) -> float:
	return clampf((_rho_a - rho) / DR, 0.0, float(_p_bed.size() - 1))


func _bed(rho: float) -> float:
	var f: float = _idx(rho)
	var i: int = mini(int(f), _p_bed.size() - 2)
	return lerpf(_p_bed[i], _p_bed[i + 1], f - i)


## Metres along the stream at pit radius rho.
func metres_at(rho: float) -> float:
	var f: float = _idx(rho)
	var i: int = mini(int(f), _p_s.size() - 2)
	return lerpf(_p_s[i], _p_s[i + 1], f - i)


## The point of the stream `m` metres from the pool's edge (on the water).
func point_at(m: float) -> Vector3:
	var lo: int = 0
	var hi: int = _p_s.size() - 1
	while hi - lo > 1:
		@warning_ignore("integer_division")
		var mid: int = (lo + hi) / 2
		if _p_s[mid] <= m:
			lo = mid
		else:
			hi = mid
	var span: float = maxf(_p_s[hi] - _p_s[lo], 0.0001)
	return _p_pos[lo].lerp(_p_pos[hi], clampf((m - _p_s[lo]) / span, 0.0, 1.0))


func _carve(d_site: float) -> float:
	return _ch_depth * smoothstep(34.0, 40.0, d_site)


## The pit's ground with the levelled pad under the spring, before the channel is cut.
func _base_y(th: float, rho: float) -> float:
	return _padded(float(pit.sample(th, rho)[0]), pit.world_at(th, rho), rho)


func _padded(y: float, w: Vector2, rho: float) -> float:
	var out: float = smoothstep(OchrePit.RIM_RHO - 1.0, OchrePit.RIM_RHO + 6.0, rho)
	if out <= 0.0:
		return y
	var ab: Vector2 = _crest - _site_c
	var t: float = clampf((w - _site_c).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var d: float = w.distance_to(_site_c + ab * t)
	return lerpf(y, lerpf(_pad_y - 0.12, y, smoothstep(_pad_r, _pad_r + _pad_blend, d)), out)


## The set's ground at pit coordinates: [y, level, flat, across, in the pit, metres from the stream].
func ground(th: float, rho: float) -> Array:
	var s: Array = pit.sample(th, rho)
	var w: Vector2 = pit.world_at(th, rho)
	var y: float = _padded(float(s[0]), w, rho)
	var lat: float = 999.0
	if rho <= _rho_a + 2.0 and rho >= _rho_b:
		lat = angle_difference(path_th(rho), th) * rho * OchrePit.squash(th)
		if absf(lat) < _ch_out:
			y = minf(y, lerpf(_bed(rho) - _carve(w.distance_to(_site_c)), y, smoothstep(_ch_in, _ch_out, absf(lat))))
	return [y, s[1], s[2], s[3], s[4] if rho < OchrePit.RIM_RHO + 2.0 else 0.0, lat]


## Height at a point given in an anchor's own metres (x right of the stream, z up the slope).
func ground_at(xz: Vector2) -> float:
	var pc: Vector2 = pit.polar_of(xz.x, xz.y)
	return float(ground(pc.x, pc.y)[0])


# --- Sampling (worker thread: no nodes, no servers) --------------------------------------------

func _spokes() -> PackedFloat32Array:
	var side := PackedFloat32Array()
	var o: float = 0.0
	var step: float = _p("spoke_fine", 0.002)
	var coarse: float = TAU / _p("spokes_coarse", 200.0)
	while o < PI - coarse * 0.5:
		o += step
		step = minf(step * 1.12, coarse)
		side.append(minf(o, PI))
	side[side.size() - 1] = PI
	var out := PackedFloat32Array()
	for i: int in range(side.size() - 1, -1, -1):
		out.append(-side[i])
	out.append(0.0)
	out.append_array(side)
	return out


func _sample_ground() -> void:
	var t0: int = Time.get_ticks_msec()
	var offs: PackedFloat32Array = _spokes()
	var rs: PackedFloat32Array = _rings
	var nr: int = rs.size()
	var ns: int = offs.size()
	var lv_div: float = float(OchrePit.LEVELS - 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vs := SurfaceTool.new()
	vs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verge_w: float = _p("verge_width", 13.0)
	var v_idx := PackedInt32Array()
	v_idx.resize(ns * nr)
	v_idx.fill(-1)
	var v_n: int = 0
	var pos := PackedVector3Array()
	pos.resize(ns * nr)
	var site_edge: float = _site_rho - 33.0 / _sq0
	for j: int in ns:
		var th: float = _th0 + offs[j]
		var sq: float = OchrePit.squash(th)
		for i: int in nr:
			var rho: float = rs[i]
			var g: Array = ground(th, rho)
			var w: Vector2 = pit.world_at(th, rho)
			var p := Vector3(w.x, g[0], w.y)
			pos[j * nr + i] = p
			st.set_color(Color(float(g[1]) / lv_div, g[2], g[3], g[4]))
			st.set_uv(Vector2(th * rho * sq, rho))
			st.add_vertex(p)
			if absf(float(g[5])) < verge_w and rho < site_edge and rho > _rho_b:
				v_idx[j * nr + i] = v_n
				v_n += 1
				vs.set_color(Color(g[2], 0.0, 0.0, 1.0))
				vs.set_uv(Vector2(float(g[5]), metres_at(rho)))
				vs.add_vertex(p)
	for j: int in ns - 1:
		for i: int in nr - 1:
			var a: int = j * nr + i
			var b: int = (j + 1) * nr + i
			for idx: int in [a, a + 1, b, b, a + 1, b + 1]:
				st.add_index(idx)
			if v_idx[a] >= 0 and v_idx[a + 1] >= 0 and v_idx[b] >= 0 and v_idx[b + 1] >= 0:
				for idx: int in [a, a + 1, b, b, a + 1, b + 1]:
					vs.add_index(v_idx[idx])
	st.generate_normals()
	vs.generate_normals()
	# The water: a ribbon in the channel. COLOR: steepness, and the ribbon's sideways direction.
	var ws := SurfaceTool.new()
	ws.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = _p_pos.size()
	var wide: float = _p("stream_half", 1.45)
	var thin: float = _p("fall_half", 0.95)
	var feet: Array = []  # where each fall lands: [point, metres along the stream, height of the fall]
	var falling: bool = false
	var fall_top: float = 0.0
	for i: int in n:
		var a: Vector3 = _p_pos[maxi(i - 2, 0)]
		var b: Vector3 = _p_pos[mini(i + 2, n - 1)]
		var along: Vector3 = b - a
		var flat := Vector3(along.x, 0.0, along.z)
		var steep: float = clampf(absf(along.y) / maxf(flat.length(), 0.001), 0.0, 1.5) / 1.5
		var side: Vector3 = flat.normalized().cross(Vector3.UP)
		if steep > 0.3 and not falling:
			falling = true
			fall_top = _p_pos[i].y
		elif steep < 0.12 and falling:
			falling = false
			if fall_top - _p_pos[i].y > 3.0:
				feet.append([_p_pos[i], _p_s[i], fall_top - _p_pos[i].y])
		var hw: float = lerpf(wide, thin, smoothstep(0.1, 0.5, steep))
		hw *= lerpf(1.0, 2.6, smoothstep(float(marks["pond"]) - 6.0, float(marks["end"]), _p_s[i]))  # it fans out into the pond
		hw *= lerpf(0.75, 1.0, smoothstep(0.0, 14.0, _p_s[i]))
		var nrm: Vector3 = side.cross(along.normalized())
		if nrm.y < 0.0:
			nrm = -nrm
		for e: float in [-1.0, 1.0]:
			ws.set_color(Color(steep, side.x * 0.5 + 0.5, side.z * 0.5 + 0.5, 1.0))
			ws.set_uv(Vector2(e * 0.5 + 0.5, _p_s[i]))
			ws.set_uv2(Vector2(hw, 0.0))
			ws.set_normal(nrm)
			ws.add_vertex(_p_pos[i] + side * e * hw)
	for i: int in n - 1:
		for idx: int in [i * 2, i * 2 + 2, i * 2 + 1, i * 2 + 1, i * 2 + 2, i * 2 + 3]:
			ws.add_index(idx)
	# Plants along the banks, on level ground only: [kind, transform, metres].
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_p("pit_seed", 7.0)) * 31 + 5
	var plants: Array = []
	var m: float = float(marks["crest"]) + 3.0
	var gap: float = _p("plant_gap", 2.6)
	while m < float(marks["pond"]) - 2.0:
		m += gap * rng.randf_range(0.6, 1.5)
		var f: float = clampf(m / maxf(length, 1.0), 0.0, 1.0)
		var at: Vector3 = point_at(m)
		var off: float = rng.randf_range(2.6, 6.5) * (1.0 if rng.randf() < 0.5 else -1.0)
		var xz := Vector2(at.x, at.z) + _right * off
		var pc: Vector2 = pit.polar_of(xz.x, xz.y)
		var g: Array = ground(pc.x, pc.y)
		if float(g[2]) < 0.5 or float(g[3]) < 0.22 or float(g[3]) > 0.8:
			continue  # walls, crests and wall feet stay rock
		var kind: int = 3 if (f > 0.5 and rng.randf() < 0.22) else rng.randi_range(0, 2)
		var sc: float = rng.randf_range(0.8, 1.35) * (0.85 if kind == 3 else 1.0)
		plants.append([kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * sc), Vector3(xz.x, float(g[0]) - 0.04, xz.y)), m + absf(off) * 1.5])
	_made = {"terrain": st.commit_to_arrays(), "verge": vs.commit_to_arrays() if v_n > 0 else [], "water": ws.commit_to_arrays(), "plants": plants, "feet": feet,
		"ms": Time.get_ticks_msec() - t0, "verts": ns * nr}


# --- Building (main thread) --------------------------------------------------------------------

func _col(v: Variant, fb: Color) -> Color:
	return Color(float(v[0]), float(v[1]), float(v[2])) if v is Array and (v as Array).size() >= 3 else fb


func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


func _light() -> void:
	var kind: Dictionary = PlanetEnvs.entry("ochre")
	var look: Dictionary = cfg.get("light", {})
	var elev: float = deg_to_rad(float(look.get("sun_elev_deg", 34.0)))
	var azim: float = deg_to_rad(float(look.get("sun_azim_deg", 40.0)))
	# The azimuth turns from "behind the spring" (0) round the pit, so shots can be planned in the film's frame.
	var a: Vector3 = (_frame_b * Vector3(sin(azim) * cos(elev), sin(elev), cos(azim) * cos(elev))).normalized()
	var suns: Dictionary = SolarSystem.suns_for("ochre", a)
	var b: Vector3 = (suns["b"]["dir"] as Vector3).normalized()
	var sk: Dictionary = kind.get("sky", {})
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = SKY
	sm.set_shader_parameter("sun_a_dir", a)
	sm.set_shader_parameter("sun_b_dir", b)
	sm.set_shader_parameter("sun_a_col", _v3(suns["a"]["color"]))
	sm.set_shader_parameter("sun_b_col", _v3(suns["b"]["color"]))
	sm.set_shader_parameter("sun_a_size", float(suns["a"]["size"]) * OchreEnv.SUN_DEG)
	sm.set_shader_parameter("sun_b_size", float(suns["b"]["size"]) * OchreEnv.SUN_DEG)
	sm.set_shader_parameter("horizon", _v3(_col(sk.get("horizon_restored"), Color(1.0, 0.78, 0.48))))
	sm.set_shader_parameter("zenith", _v3(_col(sk.get("zenith_restored"), Color(0.2, 0.45, 0.9))))
	sm.set_shader_parameter("haze", _v3(_col(sk.get("haze"), Color(0.98, 0.6, 0.3))))
	sm.set_shader_parameter("halo", float(sk.get("halo", 0.35)))
	sm.set_shader_parameter("dust", float(look.get("dust", 0.14)))
	sm.set_shader_parameter("energy", float(sk.get("energy", 0.75)))
	sm.set_shader_parameter("clouds", float(look.get("clouds", 0.35)))
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(look.get("ambient", 0.9))
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = float(look.get("exposure", 1.0))
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_hdr_threshold = 1.25
	env.fog_enabled = true
	env.fog_density = float(look.get("fog", 0.00022))
	env.fog_light_color = _col(look.get("fog_color"), Color(0.95, 0.74, 0.52))
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = float(look.get("saturation", 1.25))
	env.adjustment_contrast = float(look.get("contrast", 1.1))
	env.set_meta("own_look", true)  # the quality preset leaves it alone (Settings.apply_quality_to_tree)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun_cfg: Dictionary = kind.get("sun", {})
	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3.ZERO, -a, Vector3.UP)
	sun.light_color = _col(sun_cfg.get("color"), Color(1.0, 0.94, 0.8))
	sun.light_energy = float(look.get("sun_energy", 3.0))
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = float(look.get("shadow_far", 700.0))
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 2.0
	vp.add_child(sun)
	var sun_b := DirectionalLight3D.new()
	sun_b.look_at_from_position(Vector3.ZERO, -b, Vector3.UP)
	sun_b.light_color = _col(sun_cfg.get("b_color"), Color(1.0, 0.6, 0.36))
	sun_b.light_energy = float(look.get("sun_b_energy", 0.8))
	sun_b.shadow_enabled = false
	vp.add_child(sun_b)


func _mesh(arrays: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	if not arrays.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _add(mesh: Mesh, mat: Material, name_: String, shadows: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4000.0  # one piece of ground, always somewhere in view
	vp.add_child(mi)
	return mi


func _dress() -> void:
	var stage: int = int(_p("stage", 3.0))
	_terrain_mat = OchreSites.terrain_mat(0.0, stage)
	_terrain_mat.set_shader_parameter("pan_amt", _p("salt_pans", 0.35))
	_add(_mesh(_made["terrain"]), _terrain_mat, "Pit", true)
	_verge_mat = ShaderMaterial.new()
	_verge_mat.shader = VERGE
	_verge_mat.set_shader_parameter("tex_leaf", AssetLib.tex("leafy_grass", "diff"))
	if not (_made["verge"] as Array).is_empty():
		_add(_mesh(_made["verge"]), _verge_mat, "Verge")
	_stream_mat = ShaderMaterial.new()
	_stream_mat.shader = STREAM
	_stream_mat.render_priority = 2  # over the banks' damp and green
	_add(_mesh(_made["water"]), _stream_mat, "Stream")
	_build_spray(_made["feet"])
	_build_pond()
	_build_site(stage)
	_build_bench(stage)
	_build_plants(_made["plants"])
	print("[ochre-finish] ground sampled in %d ms (%d points)" % [int(_made["ms"]), int(_made["verts"])])
	_made = {}
	if DevHooks.has("ochre-finish-mark"):  # dev: a tall red pole on the stream, that many metres along it
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.25
		cyl.bottom_radius = 0.25
		cyl.height = 30.0
		pole.mesh = cyl
		var red := StandardMaterial3D.new()
		red.albedo_color = Color(1, 0, 0)
		red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pole.material_override = red
		pole.position = point_at(DevHooks.get_f("ochre-finish-mark", 110.0)) + Vector3(0, 15, 0)
		vp.add_child(pole)
	for k: String in ["dome", "lumi", "pump", "mirrors", "crest", "pit", "pond", "falls", "bench"]:
		if anchors.has(k):
			print("[ochre-finish] %s is at %s from the spring" % [k, str(((anchors["spring"] as Transform3D).affine_inverse() * (anchors[k] as Transform3D).origin).snappedf(0.1))])
	_apply()


## A little spray where each fall lands: one soft card per foot, shown once the water is there.
func _build_spray(feet: Array) -> void:
	_spray_mat = ShaderMaterial.new()
	_spray_mat.shader = SPRAY
	_spray_mat.render_priority = 3
	if feet.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(_p("spray_wide", 5.5), _p("spray_high", 3.2))
	mm.mesh = q
	mm.instance_count = feet.size()
	for i: int in feet.size():
		var at: Vector3 = feet[i][0]
		mm.set_instance_transform(i, Transform3D(Basis(), at + Vector3(0, _p("spray_high", 3.2) * 0.36, 0)))
		mm.set_instance_custom_data(i, Color(float(feet[i][1]), float(i) * 0.37, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Spray"
	mmi.multimesh = mm
	mmi.material_override = _spray_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 4000.0
	vp.add_child(mmi)
	print("[ochre-finish] %d falls: %s" % [feet.size(), ", ".join(feet.map(func(f: Array) -> String: return "%.0f" % float(f[1])))])


## The pond on the pit floor: sludge and low at first; the film fills and clears it.
func _build_pond() -> void:
	_pond_mat = ShaderMaterial.new()
	_pond_mat.shader = WATER
	var oa: Color = OchreSites._pal("oasis", Color(0.1, 0.55, 0.54))
	_pond_mat.set_shader_parameter("oasis_deep", _v3(oa) * 0.45)
	_pond_mat.set_shader_parameter("oasis_shallow", _v3(oa.lightened(0.3)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 72
	var c: Vector2 = OchrePit.CENTER
	for i: int in n:
		var p0: Vector2 = pit.world_at(TAU * i / n, OchrePit.POND_R + 2.0)
		var p1: Vector2 = pit.world_at(TAU * (i + 1) / n, OchrePit.POND_R + 2.0)
		for e: Array in [[c, 0.0], [p1, 1.0], [p0, 1.0]]:
			st.set_uv(Vector2(e[1], 0.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3((e[0] as Vector2).x, 0.0, (e[0] as Vector2).y))
	_pond_y = OchrePit.FLOOR_Y - 0.28
	_pond = _add(st.commit(), _pond_mat, "Pond")


## Spring Terraces on its pad, the gate toward the pit; the pool empty, the ground dry.
func _build_site(stage: int) -> void:
	var holder := Node3D.new()
	holder.name = "SpringTerraces"
	var lane: float = TAU * GATE_LANE / 40.0
	holder.transform = Transform3D(Basis(Vector3.UP, lane - atan2(_in.y, _in.x)), Vector3(_site_c.x, _pad_y, _site_c.y))
	vp.add_child(holder)
	_site = OchreSites.build("oasis", holder, stage, 1.0, {"seed": int(_p("site_seed", 0.0))})
	var gm: MeshInstance3D = _site.get_node_or_null("Ground") as MeshInstance3D
	if gm and gm.material_override is ShaderMaterial:
		_site_ground = gm.material_override
	for ch: Node in _site.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is CylinderMesh and (ch as MeshInstance3D).material_override is ShaderMaterial:
			_pool = ch
			_pool_mat = _pool.material_override
			break
	anchors["dome"] = Transform3D(_frame_b, holder.transform * Vector3(-27.0, 0.0, 13.0))
	# The patch that darkens before the water shows.
	var disc := PlaneMesh.new()
	disc.size = Vector2(32.0, 32.0)
	_wet_mat = ShaderMaterial.new()
	_wet_mat.shader = WET
	var wet := MeshInstance3D.new()
	wet.name = "Damp"
	wet.mesh = disc
	wet.material_override = _wet_mat
	wet.position = Vector3(0, 0.035, 0)
	wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_site.add_child(wet)
	# Lumi and Juno by the pool, watching it (the game's own models, standing as they stand).
	var who: Dictionary = cfg.get("watchers", {})
	if bool(who.get("show", true)):
		var a: float = lane + deg_to_rad(float(who.get("lane_deg", 34.0)))
		var r: float = float(who.get("r", 13.0))
		var lumi := PatchModel.new()
		lumi.name = "Lumi"
		var at := Vector3(cos(a) * r, 0.02, sin(a) * r)
		_site.add_child(lumi)
		lumi.transform = Transform3D(Basis.looking_at(Vector3(-at.x, 0.0, -at.z), Vector3.UP), at)  # he faces -Z: the pool
		anchors["lumi"] = Transform3D(_frame_b, holder.transform * at)
		var juno := GlimBot.new()
		juno.name = "Juno"
		juno.target = lumi
		juno.set_meta("display_model", true)
		_site.add_child(juno)
		juno.set_light(2.5, 0.4)
		juno.snap_to_target()


## The wide bench: the wind pump by the stream, the mirror field behind it.
func _build_bench(stage: int) -> void:
	var pc: Dictionary = cfg.get("pump", {})
	var at: Vector3 = point_at(float(pc.get("at", float(marks["bench_top"]) + 40.0)))
	var xz := Vector2(at.x, at.z) + _right * float(pc.get("side", 9.0))
	_pump = HubLandmarks.create("windpump", stage, int(pc.get("seed", 4107)), "ochre")
	_pump.transform = Transform3D(_frame_b * Basis(Vector3.UP, deg_to_rad(float(pc.get("yaw_deg", 0.0)))), Vector3(xz.x, ground_at(xz) - 0.05, xz.y))
	vp.add_child(_pump)
	_pump.set_process(false)  # the film turns the wheel itself: still until the water comes
	anchors["pump"] = Transform3D(_frame_b, _pump.position)
	var mc: Dictionary = cfg.get("mirrors", {})
	var m_at: Vector3 = point_at(float(mc.get("at", float(marks["bench_top"]) + 70.0)))
	var mxz := Vector2(m_at.x, m_at.z) + _right * float(mc.get("side", -62.0))
	var holder := Node3D.new()
	holder.name = "MirrorField"
	holder.transform = Transform3D(_frame_b * Basis(Vector3.UP, deg_to_rad(float(mc.get("yaw_deg", 0.0)))), Vector3(mxz.x, ground_at(mxz) - 0.02, mxz.y))
	vp.add_child(holder)
	var b := KitMesh.Builder.new(4100 + stage, OchreSites.KIT_PALETTE, OchreSites.kit_state(stage))
	var lm: Dictionary = OchreHubs.mirror_field(holder, b, stage)
	OchreSites._kit_commit(holder, b, stage, "Mirrors")
	anchors["mirrors"] = Transform3D(_frame_b, holder.position)
	# One soft glint per mirror, in the order the light runs along the rows (OchreHubs.mirror_field).
	var tower: Vector3 = (lm.get("pos", Vector3(17, 0, -10)) as Vector3) - Vector3(-3.0, 0, 6.0)
	var spots: Array = []
	for row: int in OchreHubs.MIRROR_ROWS:  # the same places as OchreHubs.mirror_field
		var rad: float = 10.5 + row * 6.3
		var n: int = int(TAU * rad * 0.82 / 6.1)
		for i: int in n:
			var a: float = lerpf(-0.55, PI * 1.4, (i + 0.5) / float(n)) + (0.12 if row % 2 == 1 else 0.0)
			var p := tower + Vector3(cos(a) * rad, 0, sin(a) * rad)
			if p.length() < 15.5 or p.length() > 44.5 or absf(p.x) < 3.5 and p.z < 0.0 and p.z > -22.0:
				continue
			spots.append([p + Vector3(0, 3.2, 0), (i + 0.5) / float(n)])
	_mirrors = holder
	_mirrors_seen_m = float(mc.get("seen_m", 420.0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * float(mc.get("glint_size", 2.2))
	mm.mesh = q
	mm.instance_count = spots.size()
	for i: int in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i][0]))
		mm.set_instance_custom_data(i, Color(float(spots[i][1]), 0, 0, 0))
	_glint_mat = ShaderMaterial.new()
	_glint_mat.shader = GLINT
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Glints"
	mmi.multimesh = mm
	mmi.material_override = _glint_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi)


func _build_plants(list: Array) -> void:
	var meshes: Array[Mesh] = [OchreProps.aloe(3), OchreProps.agave(5), OchreProps.barrel_cactus(), OchreProps.palm(2)]
	for k: int in meshes.size():
		var mine: Array = []
		for e: Array in list:
			if int(e[0]) == k:
				mine.append([e[1], e[2]])
		if mine.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[k]
		mm.instance_count = mine.size()
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "BankPlants%d" % k
		mmi.multimesh = mm
		mmi.extra_cull_margin = 4000.0
		vp.add_child(mmi)
		_plants.append([mm, mine])


# --- Running -----------------------------------------------------------------------------------

## One film frame: t is the film's second, dt the step (0 while the film is paused).
func frame(t: float, dt: float) -> void:
	_t = t
	if not built:
		return
	var turn: float = float(amounts["pump"])
	if turn > 0.0 and _pump and _pump.data:
		_pump_angle = fposmod(_pump_angle + _pump.data.spin_speed * turn * dt, TAU)
		_pump.set("_angle", _pump_angle)
		_pump.call("_pose")
	_apply()


func _apply() -> void:
	var front: float = float(amounts["front"])
	var green_front: float = float(amounts["green_front"])
	var green: float = float(amounts["green"])
	_terrain_mat.set_shader_parameter("restore", green * _p("green_reach", 0.5))
	_terrain_mat.set_shader_parameter("time_s", _t)
	_stream_mat.set_shader_parameter("front", front)
	_stream_mat.set_shader_parameter("time_s", _t)
	_stream_mat.set_shader_parameter("wide", float(amounts["wide"]))
	_spray_mat.set_shader_parameter("front", front)
	_spray_mat.set_shader_parameter("time_s", _t)
	_verge_mat.set_shader_parameter("front", front)
	_verge_mat.set_shader_parameter("green_front", green_front)
	_verge_mat.set_shader_parameter("time_s", _t)
	_wet_mat.set_shader_parameter("grow", float(amounts["damp"]))
	_wet_mat.set_shader_parameter("pool", float(amounts["pool"]))
	if _site_ground:
		_site_ground.set_shader_parameter("restore", float(amounts["terraces"]))
		_site_ground.set_shader_parameter("time_s", _t)
	if _pool:
		var k: float = float(amounts["pool"])
		_pool.visible = k > 0.001
		var e: float = k * k * (3.0 - 2.0 * k)
		_pool.scale = Vector3(lerpf(0.16, 1.0, e), 1.0, lerpf(0.16, 1.0, e))
		_pool.position.y = lerpf(-0.03, 0.05, e)
		_pool_mat.set_shader_parameter("clean", lerpf(0.55, 1.0, e))
		_pool_mat.set_shader_parameter("time_s", _t)
	var pond: float = float(amounts["pond"])
	_pond.position.y = _pond_y - _p("pond_low", 1.5) * (1.0 - pond)
	var clear: float = float(amounts["pond_clear"])
	_pond_mat.set_shader_parameter("clean", clear if clear >= 0.0 else pond)
	_pond_mat.set_shader_parameter("time_s", _t)
	_glint_mat.set_shader_parameter("sweep", float(amounts["glint"]))
	if _mirrors:
		_mirrors.visible = cam.global_position.distance_to(_mirrors.global_position) < _mirrors_seen_m
	for e: Array in _plants:
		var mm: MultiMesh = e[0]
		var list: Array = e[1]
		for i: int in list.size():
			var grown: float = clampf((green_front - float(list[i][1])) / _p("plant_grow_m", 26.0), 0.0, 1.0)
			var s: float = 1.0 - pow(1.0 - grown, 3.0)
			var xf: Transform3D = list[i][0]
			mm.set_instance_transform(i, Transform3D(xf.basis * maxf(s, 0.001), xf.origin))


## Puts the camera: `pos` and `look` are world points.
func place_camera(pos: Vector3, look: Vector3, fov: float, near: float) -> void:
	cam.fov = fov
	cam.near = near
	if pos.distance_to(look) > 0.01:
		cam.look_at_from_position(pos, look, Vector3.UP)


## A point on the pit's own lines from a named place: x metres along the bench (to the right when
## looking down the stream), z metres up the slope, y metres above the ground there. A straight
## sideways step crosses benches, because the pit is not round; this one stays on its bench.
func bench_point(anchor: String, offset: Vector3) -> Vector3:
	var o: Vector3 = (anchors.get(anchor, anchors["spring"]) as Transform3D).origin
	var pc: Vector2 = pit.polar_of(o.x, o.z)
	var th: float = pc.x - offset.x / (maxf(pc.y, 20.0) * OchrePit.squash(pc.x))
	var rho: float = pc.y + offset.z / OchrePit.squash(th)
	var w: Vector2 = pit.world_at(th, rho)
	return Vector3(w.x, float(ground(th, rho)[0]) + offset.y, w.y)


## A point given as [x, y, z] in a named place's own metres (unknown names: the spring).
func world_point(anchor: String, offset: Vector3) -> Vector3:
	var xf: Transform3D = anchors.get(anchor, anchors["spring"])
	return xf * offset
