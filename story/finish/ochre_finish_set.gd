class_name OchreFinishSet
extends SubViewportContainer
## [ochre-finish] The film set of Ochre's finish moment (story/finish/ochre_finish.gd): a pit of
## its own in its own 3D world, shown full screen under the film's black bars. Nothing here is in
## the game world, so the film cannot change it; free the node and everything is gone.
##
## What stands on it, all from Ochre's own kit:
##   the pit            OchrePit (planet/planets/ochre/pit.gd) with a rock and ground of the film's own;
##   Spring Terraces    OchreSites "oasis" on a levelled pad on the rim, its gate turned to the pit;
##   the stream         a channel cut from the spring pool down the nine benches, across the wide
##                      bench and down to the pond on the pit floor, and the water that runs in it;
##   the benches' pools long shallow basins on every bench, filled from the stream outward, with
##                      small falls between them;
##   the wide bench     Bench Cut's wind pump beside the stream, Mirror Field's mirrors behind it;
##   everything living, the machines and Sam's lamp line: story/finish/ochre_finish_life.gd.
## The numbers are in data/planets/ochre/finish_shots.json ("place"). The terrain is sampled on a
## worker thread; `built` turns true when the set can be shown.
##
## The director moves the film with: frame(t, dt) once a drawn frame, the `amounts` (damp, pool,
## front, green_front, pools, terraces, pond, pump, glint, wave, dust), and place_camera(). All lengths along the stream
## are metres from the pool's edge; `marks` names the places (crest, bench_top, bench_foot, pond).

const GROUND := preload("res://story/finish/ochre_finish_ground.gdshader")
const WATER := preload("res://story/finish/ochre_finish_water.gdshader")
const SKY := preload("res://planet/planets/ochre/ochre_sky.gdshader")
const STREAM := preload("res://story/finish/ochre_finish_stream.gdshader")
const WET := preload("res://story/finish/ochre_finish_wet.gdshader")
const GLINT := preload("res://story/finish/ochre_finish_glint.gdshader")
const BASIN: float = 0.6  # how deep the benches' pools are dug, metres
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
var amounts: Dictionary = {"damp": 0.0, "pool": 0.0, "front": 0.0, "green_front": 0.0, "pools": -100.0, "terraces": 0.0, "pond": 0.0, "pond_clear": -1.0, "pump": 0.0, "glint": 0.0, "wave": -1.0, "dust": 0.0, "wide": 1.0}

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
var _offs := PackedFloat32Array()
var _rows: Array = []
var _leaving: bool = false  # the film is going: the sampling stops at once
var _steps: Array[Callable] = []  # what is still to be built, one a frame
var _made: Dictionary = {}
var _t: float = 0.0

var _terrain_mat: ShaderMaterial
var _stream_mat: ShaderMaterial
var _rill_mat: ShaderMaterial
var _pools_mat: ShaderMaterial
var _waters: Array[ShaderMaterial] = []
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
var _pump_old: Node3D
var _mirrors_old: Node3D
var life: OchreFinishLife
var _env: Environment
var _sky_mat: ShaderMaterial
var _sun: DirectionalLight3D
var _sun_b: DirectionalLight3D
var _look_key: String = ""
var _found: bool = false  # the pit as it was found (before) or as it is now
var _site: Node3D
var _rings := PackedFloat32Array()  # the ground mesh's rings (pit radius), inside out


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.world_3d = World3D.new()
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED  # until it is built: drawn unseen, every step of the building was a slow frame
	# No antialiasing of its own kind: in play every pipeline would be made again (story/space_stage.gd).
	if Settings.quality >= Settings.Quality.HIGH:
		vp.scaling_3d_scale = 1.4
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if RenderingServer.get_current_rendering_method() != "gl_compatibility" else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	add_child(vp)
	_layout()
	_light()
	cam = Camera3D.new()
	cam.near = 0.2
	cam.far = 9000.0
	vp.add_child(cam)
	cam.current = true
	life = OchreFinishLife.new()
	life.name = "Life"
	life.set_ = self
	vp.add_child(life)
	_task = WorkerThreadPool.add_task(_sample_ground, true, "Ochre finish set")


func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_plan_steps()
	elif not _steps.is_empty():
		(_steps.pop_front() as Callable).call()
		if not _steps.is_empty():
			return
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		built = true
		print("[ochre-finish] set built: stream %.0f m (crest %.0f, bench %.0f-%.0f, pond %.0f)" % [length,
			float(marks.get("crest", 0.0)), float(marks.get("bench_top", 0.0)), float(marks.get("bench_foot", 0.0)), float(marks.get("pond", 0.0))])


func _exit_tree() -> void:
	# A task left unwaited holds this script past the end of the game (see StorySfx.finish_pending).
	_leaving = true
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _p(key: String, fallback: float) -> float:
	return float((cfg.get("place", {}) as Dictionary).get(key, fallback))


# --- Where everything is -----------------------------------------------------------------------

func _layout() -> void:
	pit = OchrePit.new(int(_p("pit_seed", 7.0)))
	pit.n5.frequency = 0.0  # every bench lies level, so water can lie on it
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
		if r <= minf(far, OchrePit.R_OUT - 1.0):
			_rings.append(r)
	# More rings on the walls (the beds' ledges) and on out to the horizon.
	for k: int in OchrePit.N_UP:
		for u: float in [0.06, 0.21, 0.4, 0.6, 0.79, 0.94]:
			_rings.append(OchrePit.FIELD_OUT + OchrePit.STEP_P * k + OchrePit.WALL_W * u)
	for u: float in [0.06, 0.21, 0.4, 0.6, 0.79, 0.94]:
		_rings.append(OchrePit.FLOOR_R + 3.5 * u)
		_rings.append(OchrePit.FIELD_IN - 3.5 + 3.5 * u)
	var out_r: float = OchrePit.R_OUT
	while out_r < far:
		_rings.append(out_r)
		out_r *= 1.09
	_rings.sort()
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
	# Across the pit from the spring, on the rim.
	var lo_rho: float = OchrePit.RIM_RHO + _p("lookout_out", 5.0)
	var lo_at: Vector2 = pit.world_at(_th0 + PI, lo_rho)
	anchors["lookout"] = Transform3D(_frame_b, Vector3(lo_at.x, float(pit.sample(_th0 + PI, lo_rho)[0]), lo_at.y))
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
	if rho > OchrePit.FIELD_OUT and rho < OchrePit.RIM_RHO:
		y = _worked(y, th, rho, s)
	var lat: float = 999.0
	if rho <= _rho_a + 2.0 and rho >= _rho_b:
		lat = angle_difference(path_th(rho), th) * rho * OchrePit.squash(th)
		if absf(lat) < _ch_out:
			y = minf(y, lerpf(_bed(rho) - _carve(w.distance_to(_site_c)), y, smoothstep(_ch_in, _ch_out, absf(lat))))
	return [y, s[1], s[2], s[3], s[4] if rho < OchrePit.RIM_RHO + 2.0 else 0.0, lat]


## The benches as the film needs them: a shallow basin along each, and beds that stand out of the walls.
func _worked(y: float, th: float, rho: float, s: Array) -> float:
	var k: int = int((rho - OchrePit.FIELD_OUT) / OchrePit.STEP_P)
	if float(s[2]) > 0.5:
		var top: float = OchrePit.STEP_H * (k + 1)
		var a: float = s[3]
		var m: float = (1.0 - smoothstep(1.3, 2.0, absf(y - top)))
		y = lerpf(y, minf(y, top + 0.02), m * (1.0 - smoothstep(0.3, 0.5, a)))  # no berm: the pools stand level with the crest
		m *= smoothstep(0.07, 0.16, a) * (1.0 - smoothstep(0.76, 0.86, a))
		return lerpf(y, top - BASIN, m)
	var w: Vector2 = pit.world_at(th, rho)  # by place, not by angle: there is no seam where the circle closes
	var lift: float = y + _nz.get_noise_2d(w.x * 0.35, w.y * 0.35) * 1.6
	var bed: float = 2.3
	var f: float = fposmod(lift / bed, 1.0)
	var ledge: float = (smoothstep(0.25, 0.85, f) - f) * bed
	var e: float = float(s[3])
	return y + ledge * 0.75 * smoothstep(0.0, 0.15, e) * smoothstep(1.0, 0.85, e) + _nz.get_noise_3d(w.x * 2.2, y * 1.5, w.y * 2.2) * 0.5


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


## One spoke of the ground, from the pit's middle out to the horizon.
func _sample_row(j: int) -> void:
	if _leaving:
		return
	var th: float = _th0 + _offs[j]
	var sq: float = OchrePit.squash(th)
	var nr: int = _rings.size()
	var last: bool = j == _offs.size() - 1
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var lv_div: float = float(OchrePit.LEVELS - 1)
	var ab: Vector2 = _crest - _site_c
	for i: int in nr:
		var rho: float = _rings[i]
		var g: Array = ground(th, rho)
		var w: Vector2 = pit.world_at(th, rho)
		v.append(Vector3(w.x, g[0], w.y))
		c.append(Color(float(g[1]) / lv_div, g[2], g[3], g[4]))
		uv.append(Vector2(th * rho * sq, rho))
		var away: float = absf(float(g[5]))
		if away > 900.0:
			away = absf(_offs[j]) * rho * sq
		if rho > OchrePit.RIM_RHO + 1.0:  # on the plateau: from the channel, or from the base's own ground
			away = w.distance_to(_site_c + ab * clampf((w - _site_c).dot(ab) / ab.length_squared(), 0.0, 1.0))
		uv2.append(Vector2(away, metres_at(minf(rho, _rho_a))))
		if not last and i < nr - 1:
			var a: int = j * nr + i
			idx.append_array(PackedInt32Array([a, a + 1, a + nr, a + nr, a + 1, a + nr + 1]))
	_rows[j] = [v, c, uv, uv2, idx]


func _sample_ground() -> void:
	var t0: int = Time.get_ticks_msec()
	_offs = _spokes()
	var nr: int = _rings.size()
	var ns: int = _offs.size()
	# A row of ground is worked out by itself, so every core can take some of them.
	_rows.resize(ns)
	var crew: int = WorkerThreadPool.add_group_task(_sample_row, ns, -1, true, "Ochre finish ground")
	WorkerThreadPool.wait_for_group_task_completion(crew)
	if _leaving:
		return
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	var parts: Array = [PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
	for row: Array in _rows:
		for k: int in parts.size():
			parts[k].append_array(row[k])
	_rows.clear()
	arr[Mesh.ARRAY_VERTEX] = parts[0]
	arr[Mesh.ARRAY_COLOR] = parts[1]
	arr[Mesh.ARRAY_TEX_UV] = parts[2]
	arr[Mesh.ARRAY_TEX_UV2] = parts[3]
	arr[Mesh.ARRAY_INDEX] = parts[4]
	var st := SurfaceTool.new()
	st.create_from_arrays(arr, Mesh.PRIMITIVE_TRIANGLES)
	st.generate_normals()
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
	var t1: int = Time.get_ticks_msec()
	life.plan()
	var t2: int = Time.get_ticks_msec()
	_made = {"terrain": st.commit_to_arrays(), "water": ws.commit_to_arrays(), "pools": _sample_pools(), "rills": _sample_rills(), "mesas": _sample_mesas(), "feet": feet,
		"ms": Time.get_ticks_msec() - t0, "part": "ground %d, life %d" % [t1 - t0, t2 - t1], "verts": ns * nr}


## Table mountains on the plain, so the horizon has a shape. Same rock as the pit.
func _sample_mesas() -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_p("pit_seed", 7.0)) + 60
	var at: int = 0
	for k: int in int(_p("mesas", 16.0)):
		var side: float = lerpf(-1.05, 1.05, (k + rng.randf()) / _p("mesas", 16.0))
		var far_m: float = rng.randf_range(1900.0, 4700.0)
		var dir2: Vector2 = Vector2(-_in.x, -_in.y).rotated(side)
		var c: Vector2 = OchrePit.CENTER + dir2 * far_m
		var r: float = rng.randf_range(90.0, 330.0)
		var h: float = rng.randf_range(60.0, 170.0)
		var base: float = OchrePit.RIM_Y - 6.0
		var n: int = 28
		var prof: Array = [[1.75, 0.0], [1.35, 0.24], [1.1, 0.46], [1.03, 0.5], [1.0, 0.72], [0.95, 0.76], [0.93, 1.0], [0.85, 1.03], [0.0, 1.05]]
		for ring: Array in prof:
			for i: int in n + 1:
				var a: float = TAU * (i % n) / n
				var wob: float = 1.0 + 0.3 * _nz.get_noise_2d(cos(a) * 34.0 + k * 90.0, sin(a) * 34.0) + 0.1 * _nz.get_noise_2d(cos(a) * 160.0 + k * 90.0, sin(a) * 160.0)
				var q: Vector2 = c + Vector2(cos(a), sin(a) * 0.7) * r * float(ring[0]) * wob
				st.set_color(Color(1.0, 0.0, 0.5, 0.0))
				st.set_uv(Vector2(TAU * i / n * r, 5000.0))
				st.set_uv2(Vector2(9999.0, 0.0))
				st.add_vertex(Vector3(q.x, base + h * float(ring[1]), q.y))
		for j: int in prof.size() - 1:
			for i: int in n:
				var a0: int = at + j * (n + 1) + i
				var b0: int = a0 + n + 1
				for idx: int in [a0, a0 + 1, b0, b0, a0 + 1, b0 + 1]:
					st.add_index(idx)
		at += prof.size() * (n + 1)
	st.generate_normals()
	return st.commit_to_arrays()


## The benches' pools: one flat strip a bench, all the way round; the shader draws the banks.
func _sample_pools() -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at: int = 0
	var cross: Array[float] = [0.04, 0.35, 0.62, 0.92]
	for k: int in OchrePit.N_UP:
		var r0: float = OchrePit.FIELD_OUT + OchrePit.STEP_P * k + OchrePit.WALL_W
		var width: float = OchrePit.STEP_P - OchrePit.WALL_W
		var mid: float = OchrePit.FIELD_OUT + OchrePit.STEP_P * k + 11.0
		var n: int = ceili(TAU * mid / 5.0)
		for i: int in n + 1:
			var off: float = lerpf(-PI, PI, float(i) / n)
			var th: float = _th0 + off
			var sq: float = OchrePit.squash(th)
			var fit: float = 1.0
			for e: float in [0.25, 0.7]:
				fit = minf(fit, 1.0 - smoothstep(0.35, 0.8, absf(float(ground(th, r0 + width * e)[0]) - OchrePit.STEP_H * (k + 1) + BASIN)))
			for e: float in cross:
				var w: Vector2 = pit.world_at(th, r0 + width * e)
				st.set_color(Color(fit, 0, 0))
				st.set_uv(Vector2(th * mid * sq, e))
				st.set_uv2(Vector2(absf(off) * mid * sq, float(k)))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(w.x, OchrePit.STEP_H * (k + 1) - _p("pool_down", 0.1), w.y))
			if i < n:
				for c: int in cross.size() - 1:
					var a: int = at + i * cross.size() + c
					var b: int = a + cross.size()
					for idx: int in [a, a + 1, b, b, a + 1, b + 1]:
						st.add_index(idx)
		at += (n + 1) * cross.size()
	return st.commit_to_arrays()


## Small falls from bench to bench, away from the stream: the pools running over.
func _sample_rills() -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_p("pit_seed", 7.0)) * 17 + 3
	var at: int = 0
	var each: int = int(_p("rills", 3.0))
	for k: int in OchrePit.N_UP:
		for i: int in each * 2:
			var sgn: float = 1.0 if i % 2 == 0 else -1.0
			# One above the other, a little out of line: each reads as a stream of its own.
			var off: float = sgn * lerpf(0.16, 1.3, (floorf(i / 2.0) + (0.35 if sgn > 0.0 else 0.7)) / each) + rng.randf_range(-0.012, 0.012)
			var th: float = _th0 + off
			var foot: float = OchrePit.FIELD_OUT + OchrePit.STEP_P * k
			var sq: float = OchrePit.squash(th)
			if absf(float(ground(th, foot + OchrePit.WALL_W + 5.0)[0]) - OchrePit.STEP_H * (k + 1) + BASIN) > 0.5:
				continue
			var hw: float = rng.randf_range(0.8, 1.4)
			var from_m: float = absf(off) * (foot + 11.0) * sq + 2.5 * k + 14.0
			var along: float = 0.0
			var prev := Vector3.ZERO
			var dir2 := Vector2(cos(th), sin(th))
			var side := Vector3(-dir2.y, 0.0, dir2.x)
			var pts: Array[Vector3] = []
			for j: int in 13:
				var rho: float = lerpf(foot + OchrePit.WALL_W + 2.6, foot - 1.6, j / 12.0)
				var w: Vector2 = pit.world_at(th, rho)
				var y: float = float(ground(th, rho)[0]) + 0.22
				if j > 0:
					y = minf(y, pts[j - 1].y)
				pts.append(Vector3(w.x, minf(y, OchrePit.STEP_H * (k + 1) - 0.02), w.y))
			for j: int in pts.size():
				if j > 0:
					along += pts[j].distance_to(prev)
				prev = pts[j]
				var steep: float = 0.0 if j < 2 or j > 11 else 1.0
				for e: float in [-1.0, 1.0]:
					st.set_color(Color(steep, side.x * 0.5 + 0.5, side.z * 0.5 + 0.5, 1.0))
					st.set_uv(Vector2(e * 0.5 + 0.5, from_m + along))
					st.set_uv2(Vector2(hw, 0.0))
					st.set_normal(Vector3(-dir2.x, 0.6, -dir2.y).normalized())
					st.add_vertex(pts[j] + side * e * hw)
				if j < pts.size() - 1:
					for idx: int in [at, at + 2, at + 1, at + 1, at + 2, at + 3]:
						st.add_index(idx)
				at += 2
	return st.commit_to_arrays()


# --- Building (main thread) --------------------------------------------------------------------

func _col(v: Variant, fb: Color) -> Color:
	return Color(float(v[0]), float(v[1]), float(v[2])) if v is Array and (v as Array).size() >= 3 else fb


func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


func _light() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY
	sky.sky_material = _sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME  # the sundown moves
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.glow_enabled = true
	_env.glow_intensity = 0.35
	_env.glow_hdr_threshold = 1.25
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.0
	_env.adjustment_enabled = true
	_env.set_meta("own_look", true)  # the quality preset leaves it alone (Settings.apply_quality_to_tree)
	var we := WorldEnvironment.new()
	we.environment = _env
	vp.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.08
	_sun.shadow_normal_bias = 2.0
	vp.add_child(_sun)
	_sun_b = DirectionalLight3D.new()
	_sun_b.shadow_enabled = false
	vp.add_child(_sun_b)
	set_look("day", "day", 0.0)


static func _mix(a: Variant, b: Variant, k: float) -> Variant:
	if a is Array and b is Array:
		var out: Array = []
		for i: int in (a as Array).size():
			out.append(lerpf(float(a[i]), float(b[i]), k))
		return out
	return lerpf(float(a), float(b), k)


## The hour and the air: a look of finish_shots.json "light", or `k` of the way from one to another.
func set_look(from: String, to: String, k: float) -> void:
	var key: String = "%s>%s@%.4f" % [from, to, k]
	if key == _look_key:
		return
	_look_key = key
	var all: Dictionary = cfg.get("light", {})
	var look: Dictionary = {}
	var base: Dictionary = all.get("day", {})
	for id: String in base:
		look[id] = _mix((all.get(from, base) as Dictionary).get(id, base[id]), (all.get(to, base) as Dictionary).get(id, base[id]), k)
	var elev: float = deg_to_rad(float(look["sun_elev_deg"]))
	var azim: float = deg_to_rad(float(look["sun_azim_deg"]))
	# The azimuth turns from "behind the spring" (0) round the pit, so shots can be planned in the film's frame.
	var a: Vector3 = (_frame_b * Vector3(sin(azim) * cos(elev), sin(elev), cos(azim) * cos(elev))).normalized()
	var suns: Dictionary = SolarSystem.suns_for("ochre", a)
	# The companion keeps its place beside the first sun, on the side the pictures have room for it.
	var az_b: float = azim + deg_to_rad(float(look["sun_b_side_deg"]))
	var el_b: float = elev + deg_to_rad(float(look["sun_b_up_deg"]))
	var b: Vector3 = (_frame_b * Vector3(sin(az_b) * cos(el_b), sin(el_b), cos(az_b) * cos(el_b))).normalized()
	var low: Color = _col(look["horizon"], Color.WHITE)
	var high: Color = _col(look["zenith"], Color.WHITE)
	var energy: float = float(look["sky_energy"])
	for e: Array in [["sun_a_dir", a], ["sun_b_dir", b], ["sun_a_col", _v3(suns["a"]["color"])], ["sun_b_col", _v3(suns["b"]["color"])],
			["sun_a_size", float(suns["a"]["size"]) * OchreEnv.SUN_DEG], ["sun_b_size", float(suns["b"]["size"]) * OchreEnv.SUN_DEG],
			["horizon", _v3(low)], ["zenith", _v3(high)], ["haze", _v3(_col(look["haze"], Color.WHITE))], ["halo", float(look["halo"])],
			["dust", float(look["dust"])], ["energy", energy], ["clouds", float(look["clouds"])], ["disc_a", float(look["disc"])],
			["night_zenith", _v3(_col(look["night_high"], Color.BLACK))], ["night_horizon", _v3(_col(look["night_low"], Color.BLACK))]]:
		_sky_mat.set_shader_parameter(e[0], e[1])
	_env.ambient_light_energy = float(look["ambient"])
	_env.ambient_light_sky_contribution = float(look["sky_share"])
	_env.ambient_light_color = _col(look["ambient_color"], Color.WHITE)
	_env.tonemap_exposure = float(look["exposure"])
	_env.fog_density = float(look["fog"])
	_env.fog_light_color = _col(look["fog_color"], Color.WHITE)
	_env.adjustment_saturation = float(look["saturation"])
	_env.adjustment_contrast = float(look["contrast"])
	# The light comes in a little higher than the disc stands, or the pit's own walls would shade all of it.
	var lit: float = deg_to_rad(float(look["light_elev_deg"]))
	_sun.look_at_from_position(Vector3.ZERO, -(_frame_b * Vector3(sin(azim) * cos(lit), sin(lit), cos(azim) * cos(lit))), Vector3.UP)
	_sun.light_color = _col(look["sun_color"], Color.WHITE)
	_sun.light_energy = float(look["sun_energy"])
	_sun.visible = _sun.light_energy > 0.01
	_sun.directional_shadow_max_distance = float(look["shadow_far"])
	_sun_b.look_at_from_position(Vector3.ZERO, -b, Vector3.UP)
	_sun_b.light_color = _col(look["sun_b_color"], Color.WHITE)
	_sun_b.light_energy = float(look["sun_b_energy"])
	_sun_b.visible = _sun_b.light_energy > 0.01
	var m_low: Color = _col(look["mirror_low"], Color.WHITE)
	var m_high: Color = _col(look["mirror_high"], Color.WHITE)
	for m: ShaderMaterial in _waters:
		m.set_shader_parameter("sky_low", _v3(m_low))
		m.set_shader_parameter("sky_high", _v3(m_high))
		m.set_shader_parameter("wall_col", _v3(_col(look["mirror_wall"], Color.BLACK)))
		m.set_shader_parameter("turn", float(look["mirror_turn"]))
		m.set_shader_parameter("gloss", float(look["mirror_gloss"]))
		m.set_shader_parameter("sun_a", a)
		m.set_shader_parameter("sun_b", b)
		m.set_shader_parameter("sun_a_col", _v3(_sun.light_color) * minf(_sun.light_energy, 1.0) * float(look["glitter"]))
		m.set_shader_parameter("sun_b_col", _v3(_sun_b.light_color) * minf(_sun_b.light_energy * 1.6, 1.0) * float(look["glitter"]))
	for m: ShaderMaterial in [_stream_mat, _rill_mat]:
		if m:
			m.set_shader_parameter("light", float(look["daylight"]))
			m.set_shader_parameter("sky_shine", m_low * float(look["stream_shine"]))
	if _pools_mat:
		_pools_mat.set_shader_parameter("wall_up", float(look["bench_wall_up"]))
		_pools_mat.set_shader_parameter("mirror", float(look["bench_mirror"]))
	if _spray_mat:
		_spray_mat.set_shader_parameter("tint", Color(0.93, 0.96, 1.0).lerp(m_low, 1.0 - float(look["daylight"])))
	if life:
		life.set_dark(1.0 - float(look["daylight"]))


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


## What is built on the main thread, one piece a frame while the screen is black.
func _plan_steps() -> void:
	var stage: int = int(_p("stage", 3.0))
	_steps = [_build_ground, _build_water, _build_pond, _build_site.bind(stage), _build_pump.bind(stage), _build_mirrors.bind(stage, false), _build_mirrors.bind(1, true)]
	_steps.append_array(life.steps())
	_steps.append(_build_last)


func _build_ground() -> void:
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = GROUND
	for e: Array in [["tex_rock", "quarry_wall", "diff"], ["nrm_rock", "quarry_wall", "nor_gl"], ["tex_gravel", "red_laterite_soil_stones", "diff"],
			["nrm_gravel", "red_laterite_soil_stones", "nor_gl"], ["tex_sand", "sand_01", "diff"], ["tex_crack", "mud_cracked_dry_03", "diff"], ["tex_grass", "leafy_grass", "diff"]]:
		_terrain_mat.set_shader_parameter(e[0], AssetLib.tex(e[1], e[2]))
	_add(_mesh(_made["terrain"]), _terrain_mat, "Pit", true)
	_add(_mesh(_made["mesas"]), _terrain_mat, "Mesas")


func _build_water() -> void:
	_stream_mat = ShaderMaterial.new()
	_stream_mat.shader = STREAM
	_stream_mat.render_priority = 2
	_add(_mesh(_made["water"]), _stream_mat, "Stream")
	_stream_mat.set_shader_parameter("end_m", float(marks["pond"]) - 3.0)
	_rill_mat = _stream_mat.duplicate()
	_rill_mat.set_shader_parameter("end_m", 1.0e6)
	_rill_mat.set_shader_parameter("body_amount", _p("rill_amount", 0.5))
	_add(_mesh(_made["rills"]), _rill_mat, "Rills")
	_pools_mat = _water_mat(2)
	_pools_mat.render_priority = 1
	_add(_mesh(_made["pools"]), _pools_mat, "Pools")
	_build_spray(_made["feet"])


func _water_mat(kind: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WATER
	m.set_shader_parameter("kind", kind)
	_waters.append(m)
	return m


func _build_last() -> void:
	print("[ochre-finish] ground sampled in %d ms (%d points; %s)" % [int(_made["ms"]), int(_made["verts"]), str(_made["part"])])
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
	for k: String in ["dome", "pump", "mirrors", "crest", "pit", "pond", "falls", "bench", "lookout"]:
		if anchors.has(k):
			print("[ochre-finish] %s is at %s from the spring" % [k, str(((anchors["spring"] as Transform3D).affine_inverse() * (anchors[k] as Transform3D).origin).snappedf(0.1))])
	_look_key = ""
	show_found(false)
	_apply()


## The pit as it was found: the dead machines, the broken pump and mirrors; or as it is now.
func show_found(found: bool) -> void:
	_found = found
	_pump.visible = not found
	_pump_old.visible = found
	_mirrors.visible = not found
	_mirrors_old.visible = found
	life.show_found(found)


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
	_pond_mat = _water_mat(1)
	_pond_mat.set_shader_parameter("wall_up", _p("pond_wall_up", 0.34))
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
			_pool_mat = _water_mat(0)
			_pool_mat.set_shader_parameter("wall_up", 0.05)
			_pool.material_override = _pool_mat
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
	# Where Lumi and Juno stand to watch it (OchreFinishLife puts them there).
	var who: Dictionary = cfg.get("watchers", {})
	var a: float = lane + deg_to_rad(float(who.get("lane_deg", 34.0)))
	var r: float = float(who.get("r", 13.0))
	var seat: Vector3 = holder.transform * Vector3(cos(a) * r, 0.02, sin(a) * r)
	anchors["lumi"] = Transform3D(_frame_b, seat)


## The wind pump by the stream: turning now, and the broken one that stood there before.
func _build_pump(stage: int) -> void:
	var pc: Dictionary = cfg.get("pump", {})
	var at: Vector3 = point_at(float(pc.get("at", float(marks["bench_top"]) + 40.0)))
	var xz := Vector2(at.x, at.z) + _right * float(pc.get("side", 9.0))
	for lvl: int in [stage, 1]:
		var n: HubLandmarkNode = HubLandmarks.create("windpump", lvl, int(pc.get("seed", 4107)), "ochre")
		n.transform = Transform3D(_frame_b * Basis(Vector3.UP, deg_to_rad(float(pc.get("yaw_deg", 0.0)))), Vector3(xz.x, ground_at(xz) - 0.05, xz.y))
		vp.add_child(n)
		n.set_process(false)  # the film turns the wheel itself: still until the water comes
		if lvl == stage:
			_pump = n
		else:
			_pump_old = n
	anchors["pump"] = Transform3D(_frame_b, _pump.position)


func _build_mirrors(stage: int, old: bool) -> void:
	var mc: Dictionary = cfg.get("mirrors", {})
	var m_at: Vector3 = point_at(float(mc.get("at", float(marks["bench_top"]) + 70.0)))
	var mxz := Vector2(m_at.x, m_at.z) + _right * float(mc.get("side", -62.0))
	var holder := Node3D.new()
	holder.name = "MirrorFieldFound" if old else "MirrorField"
	holder.transform = Transform3D(_frame_b * Basis(Vector3.UP, deg_to_rad(float(mc.get("yaw_deg", 0.0)))), Vector3(mxz.x, ground_at(mxz) - 0.02, mxz.y))
	vp.add_child(holder)
	var b := KitMesh.Builder.new(4100 + stage, OchreSites.KIT_PALETTE, OchreSites.kit_state(stage))
	var lm: Dictionary = OchreHubs.mirror_field(holder, b, stage)
	OchreSites._kit_commit(holder, b, stage, "Mirrors")
	if old:
		_mirrors_old = holder
		return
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


# --- Running -----------------------------------------------------------------------------------

## One film frame: t is the film's second, dt the step (0 while the film is paused), into = seconds into the shot.
func frame(t: float, dt: float, into: float) -> void:
	_t = t
	if not built:
		return
	var turn: float = float(amounts["pump"])
	if turn > 0.0 and _pump and _pump.data:
		_pump_angle = fposmod(_pump_angle + _pump.data.spin_speed * turn * dt, TAU)
		_pump.set("_angle", _pump_angle)
		_pump.call("_pose")
	life.frame(t, dt, into)
	_apply()


func _apply() -> void:
	var front: float = float(amounts["front"])
	var green_front: float = float(amounts["green_front"])
	var pools: float = float(amounts["pools"])
	_terrain_mat.set_shader_parameter("front", front)
	_terrain_mat.set_shader_parameter("green_front", green_front)
	_terrain_mat.set_shader_parameter("pools", pools)
	_terrain_mat.set_shader_parameter("dry", 1.0 if _found else 0.12)
	_pools_mat.set_shader_parameter("pools", pools)
	_rill_mat.set_shader_parameter("front", pools)
	_rill_mat.set_shader_parameter("time_s", _t)
	_rill_mat.set_shader_parameter("wide", float(amounts["wide"]))
	for m: ShaderMaterial in _waters:
		m.set_shader_parameter("time_s", _t)
	_stream_mat.set_shader_parameter("front", front)
	_stream_mat.set_shader_parameter("time_s", _t)
	_stream_mat.set_shader_parameter("wide", float(amounts["wide"]))
	_spray_mat.set_shader_parameter("front", front)
	_spray_mat.set_shader_parameter("time_s", _t)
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
		_pool_mat.set_shader_parameter("still", e)
	var pond: float = float(amounts["pond"])
	_pond.position.y = _pond_y - _p("pond_low", 1.5) * (1.0 - pond)
	var clear: float = float(amounts["pond_clear"])
	_pond_mat.set_shader_parameter("clean", clear if clear >= 0.0 else pond)
	_glint_mat.set_shader_parameter("sweep", float(amounts["glint"]))
	if _mirrors:
		_mirrors.visible = not _found and cam.global_position.distance_to(_mirrors.global_position) < _mirrors_seen_m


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
