class_name RimeHubSite
extends TidewellEnv
## [p_seas] Rime's placeable hub-site prefabs for the walkable globe, same API shape as TideSite:
## compact local scenes (about 80-90 m across) on their own ice patch, no world-origin
## assumptions. (Extends TidewellEnv only to share its prop helpers: _lumpy, _blob_slab,
## _scatter_models and the TideProps kit helpers; nothing of the sea is built.)
##   RimeHubSite.place(site_id, root, stage, restoration, opts) -> RimeHubSite
##     site_id      one of SITES
##     stage        0 ruin, 1 restored, 2 futuristic
##     restoration  0..1: rust, moss, thawed pools, lit windows
##     opts         {"radius": m (ground patch), "seed": int, "hub": {"variant": 0|1}} (SiteBuilders.site_opts)
##   anchors() -> {name: [Vector3, yaw]}: the base's clear, flat yard spots (SitePrefab reads it).
##   set_state(stage, restoration) re-dresses a built site.
## Sites: hub_camp (the drill camp: cabins on skids, greenhouse dome, tanks, comms mast, snowcat),
## derrick (a Ledger core-drill derrick frozen into the ice), borehole (the shaft with its
## headframe), hot_springs (geothermal pools and a bathhouse).
## Ground: drifts, pressure ridges, cracks and hollows (rime_ice.gdshader masks), a compacted pad
## with steel plates, timber kerbs and grit; never a flat slab. Colliders: the ice (WORLD) and
## every structure (PROP).

const SITES: Dictionary = {
	"hub_camp": {"kind": "hub", "radius": 44.0, "pad": 20.0},
	"derrick": {"kind": "landmark", "radius": 42.0, "pad": 12.0},
	"borehole": {"kind": "landmark", "radius": 46.0, "pad": 18.0},
	"hot_springs": {"kind": "landmark", "radius": 40.0, "pad": 9.0},
	# Hub bases built by RimeBases (rime_bases.gd): a standard yard (anchors()) round the centre,
	# the base's own feature round it, flattened ground under every structure.
	"hub_springs": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	"hub_derrick": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	"hub_lake": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	"hub_melt": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	"hub_borehole": {"kind": "hub", "radius": 46.0, "pad": 12.0},
	"hub_glasshouse": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	"hub_depot": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	"hub_relay": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	# The seven bases that used to repeat a prefab (rime_more_bases.gd; RimeBases.BY_HUB).
	"hub_coldstore": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	"hub_mess": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	"hub_halt": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	"hub_shaft": {"kind": "hub", "radius": 46.0, "pad": 12.0},
	"hub_ferry": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	"hub_weather": {"kind": "hub", "radius": 44.0, "pad": 12.0},
	"hub_bend": {"kind": "hub", "radius": 44.0, "pad": 12.0},
}
const ICE_SHADER := preload("res://planet/planets/rime/rime_ice.gdshader")
const PROP_ICE_SHADER := preload("res://planet/planets/rime/rime_prop_ice.gdshader")
const POOL_SHADER := preload("res://planet/planets/rime/rime_pool.gdshader")
const Settled := preload("res://planet/planets/rime/rime_settled.gd")

var site_id: String = ""
var radius: float = 44.0
var pad_r: float = 16.0
var ground_mat: ShaderMaterial
var _hn := FastNoiseLite.new()
var _rn := FastNoiseLite.new()
var _pools_mi: Array[MeshInstance3D] = []
var _steam: Array[CPUParticles3D] = []
var _decks: Array[Vector3] = []
var _ice_bounds: Array[AABB] = []
var ice_spots: Array[Vector3] = []  # x, z, half width of each lasting block of ice: animals walk round them
var _banks: Dictionary = {}  # group -> SurfaceTool of snow heaped on the ground (bank_snow)
var _ice_b: Dictionary = {}  # group -> PropBatch.Batch of glassy ice (custom material, not kit)
## Where snow and icicles have settled on things that always stand here: the builders say so, _make bakes it.
var settled := Settled.Spots.new()
var cold: Settled  # the snow and ice itself (rime_settled.gd), null before it is made
## Per-hub re-dress (opts.hub.variant): 1 mirrors and turns the feature layout, swaps paints/props.
var variant: int = 0
var _landmark: Dictionary = {}  # landmark_info()
## The base's hubs[] entry (opts.hub): its id picks the base's own look, its landmark.kind names
## the landmark the builder marks.
var hub: Dictionary = {}
## The seven newer bases lay their feature out in plain site space (RimeBases.L does not mirror
## or turn it); the yard keeps the variant's mirror.
var layout_plain: bool = false
## Flattened discs (x, z, radius) under structures: the drift noise fades out over them.
var _flat: Array[Vector3] = []
## Keep-clear discs (x, z, radius) round the anchors: no clutter, no props.
var _keep: Array[Vector3] = []
var _anchor_d: Dictionary = {}


static func place(p_site: String, root: Node3D, p_stage: int = 0, p_restoration: float = 0.0, opts: Dictionary = {}) -> RimeHubSite:
	var s := RimeHubSite.new()
	var hub: Variant = opts.get("hub", {})
	if hub is Dictionary:
		s.hub = hub
	p_site = RimeBases.resolve(p_site, s.hub)
	s.name = "RimeSite_" + p_site
	s.variant = int((hub as Dictionary).get("variant", opts.get("variant", 0))) if hub is Dictionary else int(opts.get("variant", 0))
	if RimeBases.is_more(p_site):
		s.variant = 1  # these seven are laid out round the mirrored yard only
	s.set_notify_transform(true)
	root.add_child(s)
	s._make(p_site, int(opts.get("seed", hash(p_site) % 100000)), float(opts.get("radius", float(SITES.get(p_site, {}).get("radius", 44.0)))))
	s.set_state(p_stage, p_restoration)
	s._watch_night()
	return s


## [O051] SiteBuilders' async entry: the same site as place(), handing frames back between
## its build steps behind the loading screen (and in play under the hub's play budget).
static func build_async(root: Node3D, p_site: String, p_stage: int, p_restoration: float, opts: Dictionary = {}) -> void:
	var s := RimeHubSite.new()
	var hub: Variant = opts.get("hub", {})
	if hub is Dictionary:
		s.hub = hub
	p_site = RimeBases.resolve(p_site, s.hub)
	s.name = "RimeSite_" + p_site
	s.variant = int((hub as Dictionary).get("variant", opts.get("variant", 0))) if hub is Dictionary else int(opts.get("variant", 0))
	if RimeBases.is_more(p_site):
		s.variant = 1  # these seven are laid out round the mirrored yard only
	s.set_notify_transform(true)
	s._unhurried = bool(opts.get("unhurried", false))
	root.add_child(s)
	await s._make(p_site, int(opts.get("seed", hash(p_site) % 100000)), float(opts.get("radius", float(SITES.get(p_site, {}).get("radius", 44.0)))), true)
	if is_instance_valid(s):
		s.set_state(SiteBuilders.tide_stage(p_stage), p_restoration)
		s._watch_night()


# Sites sit on different tangent planes. A moving globe must carry the
# snow line and the internal fracture pattern with it.
func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSFORM_CHANGED or not is_inside_tree():
		return
	var local := global_transform.affine_inverse()
	for key in ["ice:ice", "ice:frost", "ice:clear"]:
		if _mats.has(key):
			_mats[key].set_shader_parameter("site_from_world", local)


func _process(_delta: float) -> void:
	pass


## A film's set (rime_finish_set.gd) is built beside the running game: its parts come one by one, never two in
## a frame. The graphics driver makes what a part needs when it appears, and the whole base at once held the
## game for seconds on an old Mac.
var _unhurried: bool = false


func _next_part(at: String) -> void:
	if _unhurried:
		await get_tree().process_frame
		await get_tree().process_frame
	else:
		await BuildBudget.check(at)


## yielding: BuildBudget.check between the steps (build_async only; place() stays synchronous).
func _make(p_site: String, seed_v: int, r: float, yielding: bool = false) -> void:
	site_id = p_site
	if site_id == "hub_camp":
		_museum_ground = Museum.ground("rime")
	radius = r
	pad_r = float(SITES.get(p_site, {}).get("pad", 14.0))
	_rng.seed = seed_v
	_hn.seed = seed_v + 7
	_hn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hn.frequency = 0.045
	_hn.fractal_octaves = 3
	_rn.seed = seed_v + 19
	_rn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_rn.frequency = 0.03
	_rn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_rn.fractal_octaves = 2
	for g: String in ["always", "ruin", "green", "mid", "future"]:
		var n := Node3D.new()
		n.name = g.capitalize()
		add_child(n)
		_groups[g] = n
	if site_id == "hub_camp":
		_camp_anchors()
	elif RimeBases.has(site_id):
		RimeBases.plan(self)
	_ground()
	add_to_group("snow_ground")  # the animals stand on this snow (rime_life.gd)
	if yielding and _unhurried:
		await _next_part("")
	_pad_dressing()
	if yielding and _unhurried:
		await _next_part("")
	_ice_rocks()
	if yielding:
		await _next_part("rime:ground")
	match site_id:
		"hub_camp":
			_site_camp()
		"derrick":
			_site_derrick()
		"borehole":
			_site_borehole()
		"hot_springs":
			_site_springs()
		_:
			if RimeBases.has(site_id):
				var later: Array = []
				RimeBases.build(self, later if yielding and _unhurried else null)
				for lay: Callable in later:
					await _next_part("")
					lay.call()
	if yielding:
		await _next_part("rime:site")
	await _set_ice(yielding)
	_ice_bounds.clear()
	_flush_banks()
	for g: String in _ice_b:
		if yielding and _unhurried:
			await _next_part("")
		(_ice_b[g] as PropBatch.Batch).flush(_groups[g])
	if yielding:
		await BuildBudget.check("rime:ice2")
	cold = Settled.new()
	cold.bake(settled, seed_v)
	cold.stand_in(_groups["always"])


func set_state(p_stage: int, p_restoration: float) -> void:
	stage = clampi(p_stage, 0, 2)
	restore = clampf(p_restoration, 0.0, 1.0)
	var vis: Dictionary = {"always": true, "ruin": stage == 0, "green": stage >= 1, "mid": stage == 1, "future": stage == 2}
	for g: String in _groups:
		(_groups[g] as Node3D).visible = vis[g]
	var warm: float = restore if stage >= 1 else restore * 0.3
	if ground_mat:
		# Moss in patches and hollows, never a carpet (owner: no flat green carpets): the ice
		# shader's moss covers almost everything at restore 1, so the ground gets at most 0.45.
		ground_mat.set_shader_parameter("restore", warm * 0.45)
	for mi: MeshInstance3D in _pools_mi:
		mi.set_instance_shader_parameter("thaw", warm)
	for st: CPUParticles3D in _steam:
		st.emitting = stage >= 1
	if cold != null:
		cold.dress(stage)
	TideProps.set_rust(self, stage, restore)


# --- Ground ----------------------------------------------------------------------------------------

## The ploughed lanes from the yard to the rim: directions from +Z (the way in) in radians, half
## width and the snow left lying on them, in metres.
const LANES: Array[float] = [0.0, 2.1, -2.1]
const LANE_M: float = 2.6
const LANE_H: float = 0.3


## Metres from the middle of the nearest ploughed lane.
static func _off_lane(x: float, z: float) -> float:
	var off: float = INF
	for a: float in LANES:
		var dir := Vector2(sin(a), cos(a))
		var p := Vector2(x, z)
		if p.dot(dir) > 0.0:
			off = minf(off, absf(p.cross(dir)))
	return off


## Height and masks (crevasse, drift, ridge, hollow) at local x, z.
func _hm(x: float, z: float) -> Array:
	var d: float = Vector2(x, z).length()
	var pad: float = smoothstep(pad_r, pad_r + 7.0, d)
	for f: Vector3 in _flat:
		pad = minf(pad, smoothstep(f.z, f.z + 4.5, Vector2(x - f.x, z - f.y).length()))
	var edge: float = 1.0 - smoothstep(radius * 0.8, radius, d)
	var n: float = _hn.get_noise_2d(x, z)
	var rg: float = _rn.get_noise_2d(x * 1.3, z)
	var drift: float = clampf(n * 0.9 + 0.45, 0.0, 1.0)
	var ridge: float = smoothstep(0.37, 1.0, rg) * (0.79 + 0.19 * drift)
	var h: float = (drift * 2.4 + ridge * 3.4) * pad * edge
	h += 0.3 * pad * edge * _hn.get_noise_2d(x * 4.0, z * 4.0)
	var crev: float = smoothstep(0.86, 0.97, _rn.get_noise_2d(x * 2.2 + 40.0, z * 2.2)) * pad
	var hollow: float = clampf(-n, 0.0, 1.0) * pad
	h -= crev * 0.5
	# Ploughed ways out of the camp. The drifts rise over a robot's head and they are walls to the
	# crew (SphereObstacles): without a lane some bases were a closed ring of snow.
	if d > pad_r:
		h = lerpf(minf(h, LANE_H), h, smoothstep(LANE_M, LANE_M + 2.5, _off_lane(x, z)))
	# The rim blends down to the globe surface (y = 0).
	# The pad is boot-trodden, compacted snow (never bare blue ice), with grit near its middle.
	var snow: float = lerpf(0.75 - 0.25 * clampf(_hn.get_noise_2d(x * 3.0, z * 3.0), 0.0, 1.0), drift, pad)
	return [h, crev, snow, ridge * pad, hollow]


func _ground() -> void:
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = ICE_SHADER
	ground_mat.set_shader_parameter("snow_tex", AssetLib.tex("snow_02", "diff"))
	ground_mat.set_shader_parameter("snow_nrm", AssetLib.tex("snow_02", "nor_gl"))
	ground_mat.set_shader_parameter("moss_tex", AssetLib.tex("leafy_grass", "diff"))
	var pal: Dictionary = (PlanetEnvs.entry("rime") as Dictionary).get("palette", {})
	for k: Array in [["ice", "ice_col"], ["ice_deep", "ice_deep"], ["snow", "snow_tint"], ["crevasse", "crev_col"], ["moss", "moss_col"]]:
		if pal.has(k[0]):
			var c: Array = pal[k[0]]
			ground_mat.set_shader_parameter(k[1], Color(float(c[0]), float(c[1]), float(c[2])))
	# Site pads can sit on any side of the sphere. Keep masks, grain and slope
	# in the tangent frame of the camp, even when it is moved after construction.
	ground_mat.set_shader_parameter("site_local", true)
	ground_mat.set_shader_parameter("site_r", radius)
	var gp := Vector3.ZERO
	ground_mat.set_shader_parameter("moss_centre", Vector2(gp.x, gp.z))
	ground_mat.set_shader_parameter("moss_off", 0.0)
	ground_mat.set_shader_parameter("moss_r", radius * 1.4)
	var sv: Array = []
	for i: int in 8:
		sv.append(Vector4(gp.x, gp.z, pad_r * 1.5, 0.7) if i == 0 and site_id in ["derrick", "borehole"] else Vector4(0, 0, -1, 0))
	ground_mat.set_shader_parameter("sites", sv)
	var rings: int = RINGS
	# Spend vertices on the pressure ridges where the old angular spacing
	# exceeded two metres. Each band doubles its predecessor at a shared seam.
	var inner := 0
	var previous := 0
	var outer := 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A single centre avoids collapsed triangles and divergent normals at spawn.
	# The snow lies SNOW_LIFT_M over the globe's own ground (_snow_vertex).
	var centre := _hm(0,0)
	st.set_color(Color(centre[1],centre[2],centre[3],centre[4]))
	st.add_vertex(Vector3(0,centre[0]+SNOW_LIFT_M,0))
	for i: int in range(1,rings+1):
		var spokes := _spokes(i)
		var rr: float = radius * pow(float(i) / rings, RING_POW)
		for j: int in spokes:
			var ang: float = TAU * float(j) / spokes
			var x: float = cos(ang) * rr
			var z: float = sin(ang) * rr
			var a: Array = _hm(x, z)
			st.set_color(Color(float(a[1]), float(a[2]), float(a[3]), float(a[4])))
			st.add_vertex(Vector3(x, _snow_vertex(float(a[0]), rr), z))
		if previous == 0:
			for j in spokes:
				st.add_index(0)
				st.add_index(outer + j)
				st.add_index(outer + (j + 1) % spokes)
		else:
			var stride := 1 if previous == spokes else 2
			for j in previous:
				var left := inner + j
				var right := inner + (j + 1) % previous
				var start := outer + j * stride
				var end := outer + ((j + 1) * stride) % spokes
				if stride == 2:
					st.add_index(left)
					st.add_index(start)
					st.add_index(start + 1)
					start += 1
				for idx: int in [left, start, right, right, start, end]:
					st.add_index(idx)
		inner = outer
		previous = spokes
		outer += spokes
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "SiteIce"
	mi.mesh = mesh
	mi.material_override = ground_mat
	_groups["always"].add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	_groups["always"].add_child(body)


## Night (0..1): roughens the bare ice so giantshine spreads instead of mirroring a black sky,
## and lights the crevasses (rime_ice.gdshader). Sky owners call this with their night amount.
func set_night(v: float) -> void:
	if ground_mat:
		ground_mat.set_shader_parameter("night", clampf(v, 0.0, 1.0))


## Nothing on the globe told a base "night": it looks at the sky's own day amount once a second.
var _sky_owner: Node
var _night: float = 0.0


func _watch_night() -> void:
	var t := Timer.new()
	t.name = "NightWatch"
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(_look_at_sky)
	add_child(t)
	_look_at_sky()


func _look_at_sky() -> void:
	if _sky_owner == null or not is_instance_valid(_sky_owner):
		var n: Node = get_parent()
		while n and n.get("sky_director") == null:
			n = n.get_parent()
		_sky_owner = n
	if _sky_owner == null:
		return
	var sky := _sky_owner.get("sky_director") as SkyDirector
	if sky == null:
		return
	var v: float = 1.0 - clampf(sky.daylight, 0.0, 1.0)
	if absf(v - _night) > 0.02 or (v != _night and (v == 0.0 or v == 1.0)):
		_night = v
		set_night(v)


## Rings of the snow mesh, and how they spread out from the middle.
const RINGS: int = 40
const RING_POW: float = 0.85
## The snow lies this far over the globe's ground. Level snow used to lie exactly on it (and crevasses
## under it), so the dark ground came through in saw teeth round every building.
const SNOW_LIFT_M: float = 0.025


static func _spokes(ring: int) -> int:
	return 18 if ring <= 4 else (36 if ring <= 10 else (72 if ring <= 21 else 144))


func _snow_vertex(h: float, rr: float) -> float:
	var inside: float = 1.0 - smoothstep(radius * 0.9, radius, rr)
	return lerpf(h, maxf(h, 0.0) + SNOW_LIFT_M, inside)


## Height of the snow as it is drawn at local x, z. It reads the mesh's own corners: the smooth height
## between them can be half a metre higher on a peak, and things set on it hung in the air.
func ground_y(x: float, z: float) -> float:
	var d: float = Vector2(x, z).length()
	if d <= pad_r:
		return float(_hm(x, z)[0])
	var ring: int = clampi(int(RINGS * pow(minf(d / radius, 1.0), 1.0 / RING_POW)), 1, RINGS - 1)
	var at := Vector2(x, z)
	var step: float = TAU / _spokes(ring)
	var k: float = floorf(fposmod(at.angle(), TAU) / step)
	# The cell of _ground's mesh around the point: its corners inside, then outside (three where the
	# spokes double).
	var left := _corner(ring, k * step)
	var right := _corner(ring, (k + 1.0) * step)
	var rim: Array[Vector3] = [_corner(ring + 1, k * step), _corner(ring + 1, (k + 1.0) * step)]
	var tris: Array = [[left, rim[0], right], [right, rim[0], rim[1]]]
	if _spokes(ring + 1) != _spokes(ring):
		var mid := _corner(ring + 1, (k + 0.5) * step)
		tris = [[left, rim[0], mid], [left, mid, right], [right, mid, rim[1]]]
	# The rings are straight between their corners, so a point can lie a little outside its cell:
	# the triangle that holds it best answers.
	var best: float = -INF
	var h: float = 0.0
	for t: Array in tris:
		var a: Vector3 = t[0]
		var u := Vector2(t[1].x - a.x, t[1].z - a.z)
		var v := Vector2(t[2].x - a.x, t[2].z - a.z)
		var q := at - Vector2(a.x, a.z)
		var area: float = u.cross(v)
		var wu: float = q.cross(v) / area
		var wv: float = u.cross(q) / area
		var held: float = minf(minf(wu, wv), 1.0 - wu - wv)
		if held > best:
			best = held
			h = a.y + (t[1].y - a.y) * wu + (t[2].y - a.y) * wv
	return h


## A corner of the snow mesh: ring, and angle round the middle.
func _corner(ring: int, ang: float) -> Vector3:
	var rr: float = radius * pow(float(ring) / RINGS, RING_POW)
	return Vector3(cos(ang) * rr, _snow_vertex(_hm(cos(ang) * rr, sin(ang) * rr)[0], rr), sin(ang) * rr)


func _ice_mat(key: String) -> ShaderMaterial:
	if _mats.has("ice:" + key):
		return _mats["ice:" + key]
	var s := ShaderMaterial.new()
	s.shader = PROP_ICE_SHADER
	s.set_shader_parameter("site_local", true)
	s.set_shader_parameter("site_from_world", global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY)
	if key == "clear":
		s.set_shader_parameter("snow_top", 0.5)
	if key == "frost":
		# Rime frost is white: in the blue of thick ice the lumps in the windows looked like boulders.
		s.set_shader_parameter("rough_add", 0.3)
		s.set_shader_parameter("ice_deep", Color(0.7, 0.78, 0.86))
		s.set_shader_parameter("ice_col", Color(0.86, 0.91, 0.96))
		s.set_shader_parameter("snow_top", 0.9)
		s.set_shader_parameter("pale", 0.28)
	_mats["ice:" + key] = s
	return s


## The compacted pad: steel deck plates and walkway gratings, timber kerbs round its edge, grit
## and boot-trodden snow, marker poles with flags.
func _pad_dressing() -> void:
	var a := TideProps.builder(self, "always")
	var o := Vector3.ZERO
	var bs := Basis()
	var n: int = int(pad_r * pad_r * 0.06)
	if RimeBases.has(site_id):
		n = 0
		RimeBases.yard_plates(self, a)
	for k: int in n:
		var ang: float = _rng.randf() * TAU
		var d: float = sqrt(_rng.randf()) * pad_r * 0.9
		var p := Vector3(cos(ang) * d, 0.0, sin(ang) * d)
		var s := Vector3(_rng.randf_range(1.6, 2.6), 0.08, _rng.randf_range(1.2, 2.0))
		TideProps.box(a, o, bs, p + Vector3(0, 0.03, 0), s, TideProps.m(self, "steel"), Vector3(_rng.randf_range(-1, 1), _rng.randf() * 180.0, _rng.randf_range(-1, 1)), 0.03)
	var kerb_n: int = int(TAU * pad_r / 2.6)
	for k: int in kerb_n:
		if k % 7 == 3:
			continue  # gaps for paths out
		var ang: float = TAU * (float(k) + 0.5) / kerb_n
		var p := Vector3(cos(ang), 0, sin(ang)) * (pad_r + 0.6)
		p.y = ground_y(p.x, p.z) + 0.15
		var tilt := Vector3(_rng.randf_range(-3, 3), -rad_to_deg(ang) + 90.0, _rng.randf_range(-4, 4))
		if _in_flat(p, 1.2) or in_keep(p, 1.2):
			continue
		TideProps.box(a, o, bs, p, Vector3(2.3, 0.35, 0.4), TideProps.m(self, "timber2"), tilt, 0.06)
	for k: int in 8:
		var ang: float = TAU * k / 8.0 + 0.2
		var p := Vector3(cos(ang), 0, sin(ang)) * (pad_r + 4.0)
		p.y = ground_y(p.x, p.z)
		var turn := Vector3(0, _rng.randf() * 360.0, 0)
		if _in_flat(p, 0.45) or in_keep(p, 0.45):
			continue
		TideProps.pipe(a, o, bs, p + Vector3(0, -0.3, 0), p + Vector3(0, 2.2, 0), 0.04, TideProps.m(self, "orange"), 6)
		TideProps.box(a, o, bs, p + Basis(Vector3.UP, deg_to_rad(turn.y)) * Vector3(0.22, 0, 0) + Vector3(0, 1.95, 0), Vector3(0.42, 0.28, 0.02), TideProps.m(self, "red"), turn, 0.005)  # its edge stays on the pole
	TideProps.flush(self, a, "always")


# Share six split floes across both rubble and pressure ridges. Their own
# seed avoids changing camp layout, landmarks or the placement of loot.
func _floe(variant_id: int) -> ArrayMesh:
	var key := "floe_%d" % (variant_id % 6)
	if _mats.has(key):
		return _mats[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3761 + variant_id % 6
	var edge := PackedVector3Array()
	var base := PackedVector3Array()
	for i in 9:
		var a := (i + rng.randf_range(-0.25, 0.25)) * TAU / 9.0
		var r := rng.randf_range(0.36, 0.56)
		var x := r * cos(a)
		var z := r * sin(a)
		edge.append(Vector3(x, 0.38 + x * 0.22 + rng.randf_range(-0.16, 0.1), z))
		base.append(Vector3(x * 0.9, -0.5, z * 0.9))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in edge.size():
		var j := (i + 1) % edge.size()
		for v: Vector3 in [Vector3.UP * 0.5, edge[i], edge[j], edge[i], base[i], edge[j],
				edge[j], base[i], base[j], Vector3.DOWN * 0.5, base[j], base[i]]:
			st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	_mats[key] = mesh
	return mesh


## A pressure break lifts one end of a plate. Smaller shards lean into
## the same split, with their low ends embedded in the drift.
func _pressure_break(p: Vector3, size: float, yaw: float, k: int) -> void:
	var along := Basis(Vector3.UP, deg_to_rad(yaw))
	var pitch := 28.0 + float(k * 17 % 31)
	var lean := float(k * 13 % 23) - 11.0
	var count := 2 + k % 2
	for j in count:
		var offset := along * Vector3((j - 0.5) * 0.38, 0, -j * 0.32) * size
		var root := p + offset
		var extent := Vector3(1.7 - 0.26 * j, 0.62 - 0.08 * j, 1.65 - 0.36 * j)
		var reach := extent.x * size * 0.61
		if _in_flat(root, reach) or in_keep(root, reach):
			continue
		root.y = minf(p.y, ground_y(root.x, root.z) - 0.22)
		var angle := Vector3(pitch - j * 8.0, yaw + j * lean, lean - j * 7.0)
		lay_ice(_floe(k + j), _lxf(root, angle, extent * size), _ice_mat("frost" if j == 0 else "clear"))


func _ice_rocks() -> void:
	# Preserve the seed formerly consumed by the empty kit builder.
	_rng.randi()
	for k: int in 48:
		var ang: float = _rng.randf() * TAU
		var d: float = _rng.randf_range(pad_r + 5.0, radius * 0.9)
		var p := Vector3(cos(ang) * d, 0, sin(ang) * d)
		if _in_flat(p, 1.5) or _off_lane(p.x, p.z) < LANE_M + 2.0:
			continue
		p.y = ground_y(p.x, p.z) - 0.3
		var s: float = _rng.randf_range(0.8, 2.6)
		if k % 3 == 0:
			lay_ice(_floe(int(k / 3.0)), _lxf(p, Vector3(_rng.randf_range(-35, 35), _rng.randf() * 360.0, _rng.randf_range(-30, 30)), Vector3(s * 2.2, s * 0.5, s * 1.6)), _ice_mat("clear"))
		else:
			_pressure_break(p, s, _rng.randf() * 360.0, k)
	# Pressure ridges: rows of tilted slabs shoved up where the ridge noise peaks.
	var placed: int = 0
	for k: int in 400:
		if placed >= 34:
			break
		var ang: float = _rng.randf() * TAU
		var d: float = _rng.randf_range(pad_r + 7.0, radius * 0.88)
		var p := Vector3(cos(ang) * d, 0, sin(ang) * d)
		if _rn.get_noise_2d(p.x * 1.3, p.z) < 0.55 or _in_flat(p, 2.0) or _off_lane(p.x, p.z) < LANE_M + 2.0:
			continue
		placed += 1
		p.y = ground_y(p.x, p.z) - 0.4
		var sz := Vector3(_rng.randf_range(1.6, 3.4), _rng.randf_range(0.3, 0.6), _rng.randf_range(1.2, 2.4))
		var yaw: float = rad_to_deg(atan2(_rn.get_noise_2d(p.x * 1.3 + 1.0, p.z) - _rn.get_noise_2d(p.x * 1.3 - 1.0, p.z), _rn.get_noise_2d(p.x * 1.3, p.z + 1.0) - _rn.get_noise_2d(p.x * 1.3, p.z - 1.0)))
		lay_ice(_floe(placed), _lxf(p, Vector3(_rng.randf_range(25, 60), yaw, _rng.randf_range(-12, 12)), sz), _ice_mat("clear" if k % 3 == 0 else "ice"))


func _steam_at(p: Vector3, r: float) -> void:
	var st := CPUParticles3D.new()
	st.amount = 10
	st.lifetime = 5.0
	st.local_coords = true
	st.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	st.emission_box_extents = Vector3(r * 0.7, 0.05, r * 0.7)
	st.preprocess = 2.0
	st.direction = Vector3.UP
	st.spread = 12.0
	st.gravity = Vector3(0, 0.25, 0)
	st.initial_velocity_min = 0.3
	st.initial_velocity_max = 0.7
	st.scale_amount_min = 2.0
	st.scale_amount_max = 4.0
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _steam.is_empty():
		_setup_steam_resources(st)
	else:
		st.mesh = _steam[0].mesh
		st.color_ramp = _steam[0].color_ramp
		st.scale_amount_curve = _steam[0].scale_amount_curve
	st.position = p
	st.add_to_group("warm_spot")  # animals sleep beside it (fauna/planets/rime_life.gd)
	st.set_meta("warm_r", r / 0.6)
	st.emitting = false
	_groups["always"].add_child(st)
	_steam.append(st)


func _setup_steam_resources(st: CPUParticles3D) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	st.color_ramp = fade
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.5))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = gt
	m.albedo_color = Color(0.95, 0.97, 1.0, 0.35)
	q.material = m
	st.mesh = q
	var cr := Curve.new()
	cr.add_point(Vector2(0, 0.4))
	cr.add_point(Vector2(1, 1.0))
	st.scale_amount_curve = cr


# --- Pieces ----------------------------------------------------------------------------------------

## A shallow wind ridge over the roof. Sink the rim inside the bevel and
## use the cabin position for variation without advancing the site's RNG.
static func _roof_drift(hx: float, hz: float, phase: float) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	const STRIDE := 17
	for row in 9:
		var v := (row - 4) / 4.0
		for col in STRIDE:
			var u := (col - 8) / 8.0
			var ripple := sin(phase + u * 6.5 + v * 2.0)
			var ridge := v - 0.24 * ripple - 0.18
			var depth := 0.14 + 0.24 * exp(-5.0 * ridge * ridge) + 0.045 * ripple
			var edge := maxf(absf(u), absf(v))
			var h := lerpf(depth, -0.18, smoothstep(0.68, 1.0, edge))
			points.append(Vector3(u * (hx - 0.16 + 0.05 * ripple), h, v * (hz - 0.16 + 0.055 * ripple)))
			if row and col:
				var d := points.size() - 1
				var a := d - STRIDE - 1
				indices.append_array([a, a + 1, d, a, d, d - 1])
	normals.resize(points.size())
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var n := (points[c] - points[a]).cross(points[b] - points[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size():
		normals[i] = normals[i].normalized()
	colors.resize(points.size())
	colors.fill(Color.WHITE)
	uvs.resize(points.size())
	return [points, normals, colors, uvs, indices]


## A modular cabin on skids: rounded bevel body, snow cap on the roof, window row, door with a
## porch and steps, heater vent, chimney, antenna. Lit windows / porch lamp when restored.
func _cabin(a: KitMesh.Builder, grn: KitMesh.Builder, fut: KitMesh.Builder, c: Vector3, yaw: float, size: Vector3, paint: String) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var o: Vector3 = c + Vector3(0, ground_y(c.x, c.z), 0)
	var hx: float = size.x * 0.5
	var hz: float = size.z * 0.5
	# Cross sleepers carry the skids. Sink each foot to the drift below it.
	for u in [-0.76,0.0,0.76]:
		var x: float = hx*u
		for side in [-1,1]:
			var z: float = side*(hz-0.5)
			var foot := o + bs*Vector3(x,0,z)
			var low := minf(0.0,ground_y(foot.x,foot.z)-o.y)-0.12
			TideProps.box(a,o,bs,Vector3(x,(low+0.17)*0.5,z),Vector3(0.58,0.17-low,0.95),TideProps.m(self,"steel"),Vector3.ZERO,0.035)
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, o, bs, Vector3(-hx - 0.4, 0.25, sd * (hz - 0.5)), Vector3(hx + 0.4, 0.25, sd * (hz - 0.5)), 0.16, TideProps.m(self, "steel"), 8)
		TideProps.pipe(a, o, bs, Vector3(hx + 0.4, 0.25, sd * (hz - 0.5)), Vector3(hx + 0.75, 0.55, sd * (hz - 0.5)), 0.16, TideProps.m(self, "steel"), 8)
	TideProps.box(a, o, bs, Vector3(0, 0.55, 0), Vector3(size.x - 0.3, 0.3, size.z - 0.3), TideProps.m(self, "steel"))
	TideProps.box(a, o, bs, Vector3(0, 0.7 + size.y * 0.5, 0), size, TideProps.m(self, paint), Vector3.ZERO, 0.32)
	TideProps.box(a, o, bs, Vector3(0, 0.7 + size.y * 0.25, 0), Vector3(size.x + 0.04, 0.14, size.z + 0.04), TideProps.m(self, "navy"), Vector3.ZERO, 0.04)
	a.add(TideProps.m(self, "snow"), _roof_drift(hx, hz, c.x + c.z), Transform3D(bs, o + Vector3.UP * (size.y + 0.7)))
	var nw: int = int(size.x / 1.5)
	for w: int in nw:
		var wx: float = -hx + 1.0 + w * (size.x - 2.0) / maxf(1.0, nw - 1)
		if absf(wx - hx * 0.45) < 0.8:
			continue
		TideProps.box(a, o, bs, Vector3(wx, 0.7 + size.y * 0.6, hz + 0.02), Vector3(0.9, 0.7, 0.12), TideProps.m(self, "navy"), Vector3.ZERO, 0.05)
		TideProps.box(a, o, bs, Vector3(wx, 0.7 + size.y * 0.6, hz + 0.08), Vector3(0.7, 0.52, 0.04), TideProps.m(self, "glass"), Vector3.ZERO, 0.01)
		TideProps.box(grn, o, bs, Vector3(wx, 0.7 + size.y * 0.6, hz + 0.11), Vector3(0.66, 0.48, 0.02), TideProps.m(self, "glass_lit"), Vector3.ZERO, 0.005)
	var dx: float = hx * 0.45
	TideProps.box(a, o, bs, Vector3(dx, 0.7 + 1.05, hz + 0.03), Vector3(1.1, 2.1, 0.14), TideProps.m(self, "navy"))
	TideProps.box(a, o, bs, Vector3(dx, 0.62, hz + 0.9), Vector3(1.8, 0.14, 1.5), TideProps.m(self, "steel"), Vector3.ZERO, 0.03)
	# Load-bearing landing posts and stair stringers under the open treads.
	for side in [-1,1]:
		var x: float = dx+side*0.49
		TideProps.pipe(a,o,bs,Vector3(x,-0.18,hz+1.49),Vector3(x,0.59,hz+1.49),0.062,TideProps.m(self,"steel"),8)
		TideProps.pipe(a,o,bs,Vector3(x,0.55,hz+1.56),Vector3(x,-0.055,hz+2.69),0.054,TideProps.m(self,"steel"),8)
	for k: int in 3:
		TideProps.box(a, o, bs, Vector3(dx, 0.45 - k * 0.17, hz + 1.85 + k * 0.32), Vector3(1.2, 0.08, 0.32), TideProps.m(self, "steel"), Vector3.ZERO, 0.02)
	TideProps.rail(a, o, bs, [Vector3(dx - 0.85, 0.68, hz + 0.2), Vector3(dx - 0.85, 0.68, hz + 1.6)] as Array[Vector3], 0.9, TideProps.m(self, "ledger"), 0.03)
	TideProps.lamp(a, grn, o, bs, Vector3(dx, 0.7 + 2.45, hz + 0.05), Vector3(0, 0, 1), TideProps.m(self, "steel"), TideProps.m(self, "lamp_warm"))
	TideProps.vent(a, o, bs, Vector3(-hx - 0.04, 0.7 + size.y * 0.55, 0), 0.9, 0.7, Vector3(-1, 0, 0), TideProps.m(self, "steel"), TideProps.m(self, "dark"))
	TideProps.pipe(a, o, bs, Vector3(-hx * 0.5, 0.7 + size.y, -hz * 0.4), Vector3(-hx * 0.5, 0.7 + size.y + 1.3, -hz * 0.4), 0.12, TideProps.m(self, "steel"), 8)
	TideProps.pipe(a, o, bs, Vector3(-hx * 0.5, 0.7 + size.y + 1.3, -hz * 0.4), Vector3(-hx * 0.5, 0.7 + size.y + 1.45, -hz * 0.4), 0.24, TideProps.m(self, "dark"), 8)
	TideProps.pipe(a, o, bs, Vector3(hx * 0.6, 0.7 + size.y, -hz * 0.3), Vector3(hx * 0.6, 0.7 + size.y + 2.4, -hz * 0.3), 0.03, TideProps.m(self, "steel"), 6)
	TideProps.decal(a, o, bs, Vector3(-hx * 0.45, 0.7 + size.y * 0.55, hz + 0.02), Vector3(0, 0, 1), 0.9, 0.9, "logo")
	TideProps.box(fut, o, bs, Vector3(0, 0.7 + size.y * 0.5, 0), size + Vector3(0.1, 0.1, 0.1), TideProps.m(self, "white"), Vector3.ZERO, 0.36)
	TideProps.box(fut, o, bs, Vector3(0, 0.7 + size.y * 0.25, 0), Vector3(size.x + 0.16, 0.04, size.z + 0.16), TideProps.m(self, "lamp_cool"), Vector3.ZERO, 0.01)
	# Icicles along both long eaves, none over the door; snow on the porch lamp; the chimney smokes when woken.
	var edge: float = 0.7 + size.y - 0.24
	settled.eave(o, bs, Vector3(-hx + 0.4, edge, hz + 0.005), Vector3(hx - 0.4, edge, hz + 0.005), Vector3(0, 0, 1), Vector2(dx + hx - 1.2, dx + hx + 0.4))
	settled.eave(o, bs, Vector3(-hx + 0.4, edge, -hz - 0.005), Vector3(hx - 0.4, edge, -hz - 0.005), Vector3(0, 0, -1))
	settled.lamp(o, bs, Vector3(dx, 0.7 + 2.45, hz + 0.05), Vector3(0, 0, 1))
	settled.chimneys.append(o + bs * Vector3(-hx * 0.5, 0.7 + size.y + 1.45, -hz * 0.4))
	TideProps.solid_box(_groups["always"], o, bs, Vector3(0, 0.7 + size.y * 0.5, 0), size + Vector3(0.8, 1.4, 0.3))
	_decks.append(Vector3(o.x, o.z, maxf(hx, hz)))


## Roll the cylinder into both end caps. Profile coordinates are radius,
## distance along the tank axis and edge wear. Only the weld gets heavy wear.
static func _tank_shell(ln: float, r: float) -> Array:
	var profile := PackedVector3Array()
	for end: int in [-1, 1]:
		for k in 6:
			var angle := (k if end == -1 else 5 - k) * PI / 10.0
			var radius := r * sin(angle)
			var inset := r * 0.36 * (1.0 - cos(angle))
			var x := ln * 0.5 + end * (ln * 0.5 - inset)
			profile.append(Vector3(radius, x, 0.58 if radius > r * 0.99 else 0.0))
	return KitMesh.lathe(profile, 24)


## A horizontal tank on a skid frame with hazard bands and a ladder.
func _tank(a: KitMesh.Builder, c: Vector3, yaw: float, ln: float, r: float, paint: String) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var o: Vector3 = c + Vector3(0, ground_y(c.x, c.z), 0)
	var axis := bs * Vector3.RIGHT
	var start := o + bs * Vector3(-ln * 0.5, r + 0.5, 0)
	a.add(TideProps.m(self, paint), _tank_shell(ln, r), KitMesh.look_y(start, axis))
	var metal := TideProps.m(self, "steel_plain")
	var seal := TideProps.m(self, "dark_rubber")
	for side: float in [-1.0, 1.0]:
		var outward := Vector3.RIGHT * side
		var end := Vector3(side * ln * 0.5, r + 0.5, 0)
		TideProps.pipe(a, o, bs, end - outward * 0.06, end + outward * 0.02, r * 0.39, seal, 16)
		TideProps.pipe(a, o, bs, end + outward * 0.02, end + outward * 0.06, r * 0.35, metal, 16)
		for k in 6:
			var angle := k * TAU / 6.0
			var bolt := end + Vector3(0, cos(angle), sin(angle)) * (r * 0.27)
			TideProps.pipe(a, o, bs, bolt + outward * 0.055, bolt + outward * 0.095, 0.038, TideProps.m(self, "dark"), 6)
	TideProps.pipe(a, o, bs, Vector3(-ln * 0.3, r + 0.5, 0), Vector3(-ln * 0.3 + 0.3, r + 0.5, 0), r + 0.03, TideProps.m(self, "hazard"), 20)
	for x: float in [-ln * 0.32, ln * 0.32]:
		TideProps.box(a, o, bs, Vector3(x, (r + 0.5) * 0.5, 0), Vector3(0.35, r + 0.5, r * 1.7), TideProps.m(self, "steel"))
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, o, bs, Vector3(-ln * 0.5, 0.12, sd * r * 0.8), Vector3(ln * 0.5, 0.12, sd * r * 0.8), 0.12, TideProps.m(self, "steel"), 8)
	TideProps.ladder(a, o, bs, Vector3(ln * 0.2, 0.1, r + 0.15), Vector3(ln * 0.2, r * 2.0 + 0.5, r * 0.4 + 0.15), 0.5, Vector3(0, 0, 1), TideProps.m(self, "steel"))
	TideProps.pipe(a, o, bs, Vector3(0, r * 2.0 + 0.45, 0), Vector3(0, r * 2.0 + 0.85, 0), 0.25, TideProps.m(self, "steel"), 10)
	var cap := Vector3(0, r * 2.0 + 0.85, 0)
	TideProps.pipe(a, o, bs, cap, cap + Vector3.UP * 0.075, 0.33, TideProps.m(self, "dark"), 12)
	for side: float in [-1.0, 1.0]:
		var band := Vector3(side * ln * 0.32, r + 0.5, 0)
		TideProps.pipe(a, o, bs, band - Vector3.RIGHT * 0.05, band + Vector3.RIGHT * 0.05, r + 0.045, TideProps.m(self, "steel_plain"), 20)
	TideProps.solid_box(_groups["always"], o, bs, Vector3(0, r + 0.5, 0), Vector3(ln, r * 2.0 + 1.0, r * 2.0))


## A glass greenhouse dome: ribbed white frame on a kerb ring; ruined it has lost most panes,
## restored it is glazed, green inside and warmly lit.
func _dome(a: KitMesh.Builder, ruin: KitMesh.Builder, grn: KitMesh.Builder, c: Vector3, r: float) -> void:
	var o: Vector3 = c + Vector3(0, ground_y(c.x, c.z), 0)
	var bs := Basis()
	TideProps.pipe(a, o, bs, Vector3(0, 0.0, 0), Vector3(0, 0.5, 0), r + 0.4, TideProps.m(self, "steel"), 32)
	var ribs: int = 10
	for k: int in ribs:
		var ang: float = TAU * k / ribs
		var prev := Vector3(cos(ang) * r, 0.5, sin(ang) * r)
		for j: int in range(1, 7):
			var lat: float = PI * 0.5 * float(j) / 6.0
			var p := Vector3(cos(ang) * r * cos(lat), 0.5 + r * sin(lat), sin(ang) * r * cos(lat))
			TideProps.pipe(a, o, bs, prev, p, 0.09, TideProps.m(self, "cream"), 6)
			prev = p
	for lat: float in [0.3, 0.65, 1.0]:
		var rr: float = r * cos(lat)
		for k: int in 20:
			var a0: float = TAU * k / 20.0
			var a1: float = TAU * (k + 1) / 20.0
			TideProps.pipe(a, o, bs, Vector3(cos(a0) * rr, 0.5 + r * sin(lat), sin(a0) * rr), Vector3(cos(a1) * rr, 0.5 + r * sin(lat), sin(a1) * rr), 0.07, TideProps.m(self, "cream"), 6)
	var glass := SphereMesh.new()
	glass.radius = r - 0.05
	glass.height = r - 0.05
	glass.is_hemisphere = true
	glass.radial_segments = 30
	glass.rings = 10
	TideProps.add_mesh(grn, "glasshouse", glass, Transform3D(Basis(), o + Vector3(0, 0.5, 0)))
	var bed := SphereMesh.new()
	bed.radius = r * 0.8
	bed.height = r * 0.8
	bed.is_hemisphere = true
	bed.radial_segments = 16
	bed.rings = 5
	TideProps.add_mesh(grn, TideProps.m(self, "soil"), bed, Transform3D(Basis.from_scale(Vector3(1, 0.25, 1)), o + Vector3(0, 0.45, 0)))
	for k: int in 7:
		var ang: float = _rng.randf() * TAU
		var q: Vector3 = Vector3(cos(ang), 0, sin(ang)) * r * _rng.randf_range(0.15, 0.6)
		var s: float = _rng.randf_range(0.6, 1.2)
		var top := 0.45 + 0.25 * sqrt(maxf(0, bed.radius * bed.radius - q.length_squared()))
		RimeBases.hotbed_plant(grn, o + q + Vector3.UP * (top - 0.09), minf(s * 1.65, r * 0.36), ang)
	TideProps.add_mesh(grn, TideProps.m(self, "lamp_warm"), glass, Transform3D(Basis.from_scale(Vector3(0.12, 0.12, 0.12)), o + Vector3(0, r + 0.2, 0)))
	# Ruin: a few cracked panes left, broken glass and frame bits in the snow.
	for k: int in 4:
		var ang: float = _rng.randf() * TAU
		var lat: float = _rng.randf_range(0.2, 0.9)
		var p := Vector3(cos(ang) * r * cos(lat), 0.5 + r * sin(lat), sin(ang) * r * cos(lat))
		TideProps.box(ruin, o, bs, p, Vector3(1.4, 0.04, 1.2), "glasshouse", Vector3(rad_to_deg(lat) * 0.0, -rad_to_deg(ang), 90.0 - rad_to_deg(lat)), 0.01)
	for k: int in 5:
		var q := Vector3(_rng.randf_range(-r, r), 0.1, _rng.randf_range(-r, r)) * 1.2
		TideProps.pipe(ruin, o, bs, q, q + Vector3(_rng.randf_range(-1.5, 1.5), 0.05, _rng.randf_range(-1.5, 1.5)), 0.08, TideProps.m(self, "cream"), 6)
	TideProps.solid_cyl(_groups["always"], o, bs, Vector3.ZERO, Vector3(0, r, 0), r)


# Test once while building the site, before the scatter is instanced.
# Keep the random yaw draw even for discarded props to preserve the layout.
func _place_debris(heap: Array[Transform3D], p: Vector3, toppled := false) -> void:
	var rotation_frame := Basis(Vector3.UP, _rng.randf() * TAU)
	if toppled:
		rotation_frame = rotation_frame.rotated(Vector3.RIGHT, _rng.randf_range(-0.5, 0.5))
	if _room_for_debris(p, 0.65):
		heap.append(Transform3D(rotation_frame, p))


func _room_for_debris(p: Vector3, radius: float) -> bool:
	if in_keep(p, radius):
		return false
	var prop := AABB(p - Vector3(radius, 0.0, radius), Vector3(radius * 2.0, 1.35, radius * 2.0))
	for bounds in _ice_bounds:
		if bounds.intersects(prop):
			return false
	return true


func _ice_spot(bb: AABB) -> void:
	ice_spots.append(Vector3(bb.get_center().x, bb.get_center().z, (bb.size.x + bb.size.z) * 0.21))


## Snow heaped on the ground at xf (a _lumpy, half extents in its scale): drawn with the ground's own
## material, and its foot takes the ground's light, so a heap grows out of the yard. A heap in the
## kit's white snow stood on it as a pale patch with corners. Flushed with the ice (_flush_banks).
func bank_snow(group: String, mesh: Mesh, xf: Transform3D) -> void:
	if not _banks.has(group):
		_banks[group] = SurfaceTool.new()
		(_banks[group] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var st: SurfaceTool = _banks[group]
	var arr: Array = mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var turn: Basis = xf.basis.inverse().transposed()
	var pts := PackedVector3Array()
	var over := PackedFloat32Array()
	for v: Vector3 in at:
		var q: Vector3 = xf * v
		pts.append(q)
		# The lower half of a lump lies in the ground: no need to ask how high that is there.
		over.append(-1.0 if v.y < -0.3 else q.y - ground_y(q.x, q.z))
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for t: int in range(0, idx.size(), 3):
		if maxf(over[idx[t]], maxf(over[idx[t + 1]], over[idx[t + 2]])) < -0.02:
			continue  # quite under the snow
		for c: int in 3:
			var i: int = idx[t + c]
			st.set_normal(Vector3.UP.lerp((turn * nor[i]).normalized(), smoothstep(0.0, 0.3, over[i])).normalized())
			st.set_color(Color(0.0, 0.8, 0.0, 0.0))
			st.add_vertex(pts[i])


func _flush_banks() -> void:
	for g: String in _banks:
		var mi := MeshInstance3D.new()
		mi.name = "SnowBanks"
		mi.mesh = (_banks[g] as SurfaceTool).commit()
		mi.material_override = ground_mat
		(_groups[g] as Node3D).add_child(mi)
	_banks.clear()


func _ice_add(group: String, mesh: Mesh, xf: Transform3D, mat: Material) -> void:
	_ice_bounds.append(xf * mesh.get_aabb())
	if group == "always":
		_ice_spot(_ice_bounds[-1])
	if not _ice_b.has(group):
		_ice_b[group] = PropBatch.Batch.new()
	(_ice_b[group] as PropBatch.Batch).add(mesh, xf, mat)


# --- Ice in the way -----------------------------------------------------------------------------

## Ice up to this height over the snow is hovered over (data/patch.json move.max_step): it stays scenery.
const LOW_ICE_M: float = 0.45
## Solid ice keeps this far from walls, lanes and spots, so nothing between them gets too narrow for Lumi.
const ICE_GAP_M: float = 1.5
## Two solid floes this close count as one wall when it comes to shutting ground in (_joins).
const ICE_RING_M: float = 2.0
var _laid_ice: Array = []  # [mesh, transform, material, banked] of ice lying on the snow, until _set_ice


## A floe or boulder lying on the snow. Whether it is solid, or has to be smaller, is settled once the
## whole base stands (_set_ice). banked: heaped against a building on purpose, it may touch it.
func lay_ice(mesh: Mesh, xf: Transform3D, mat: Material, banked: bool = false) -> void:
	_ice_bounds.append(xf * mesh.get_aabb())
	_laid_ice.append([mesh, xf, mat, banked])


## The laid ice goes into the batch. What Lumi can't hover over is solid: one body, a hull a piece, of
## the part that shows. Where a solid piece would stand in the way it is broken down to a low shard, or
## left out when nothing much would be left of it.
func _set_ice(yielding: bool = false) -> void:
	if _laid_ice.is_empty():
		return
	var walls: Array = _wall_outlines()
	# Only resources and values across the waits. A site may go away during a slice.
	var grounds: Array = []  # [transform, footprint, hull, banked]
	var floes: Array = []  # the solid ones: [outline, middle, reach, cluster, those Lumi can't pass between]
	if not _ice_b.has("always"):
		_ice_b["always"] = PropBatch.Batch.new()
	for k: int in _laid_ice.size():
		if yielding and k % 12 == 11:
			await BuildBudget.check("rime:ice")
		var piece: Array = _laid_ice[k]
		var xf: Transform3D = piece[1]
		var hull: Array = _over_snow(piece[0], xf)
		if float(hull[2]) >= LOW_ICE_M:
			if _ice_in_the_way(hull[1], walls, piece[3]) or not _joins(hull[1], floes):
				var f: float = LOW_ICE_M * 0.8 / float(hull[2])
				if f < 0.3:
					continue
				var at := Vector3(xf.origin.x, ground_y(xf.origin.x, xf.origin.z), xf.origin.z)
				xf = Transform3D(xf.basis.scaled(Vector3.ONE * f), at + (xf.origin - at) * f)
			else:
				# The hull stands in the piece's own heading, so the robots' walls (SphereObstacles)
				# and the trash's keep-out fit round it instead of round a box laid north to south.
				var turn := Transform3D(Basis(Vector3.UP, atan2(-xf.basis.x.z, xf.basis.x.x)), Vector3(xf.origin.x, 0, xf.origin.z))
				var points: PackedVector3Array = turn.affine_inverse() * (hull[0] as PackedVector3Array)
				var shape := ConvexPolygonShape3D.new()
				shape.points = points
				var foot := Rect2(points[0].x, points[0].z, 0, 0)
				for q: Vector3 in points:
					foot = foot.expand(Vector2(q.x, q.z))
				grounds.append([turn, foot, shape, piece[3]])
		(_ice_b["always"] as PropBatch.Batch).add(piece[0], xf, piece[2])
		_ice_spot(xf * (piece[0] as Mesh).get_aabb())
	_laid_ice.clear()
	if grounds.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "SolidIce"
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	for ground: Array in grounds:
		var cs := CollisionShape3D.new()
		cs.shape = ground[2]
		cs.transform = ground[0]
		cs.set_meta("banked", ground[3])
		body.add_child(cs)
	_groups["always"].add_child(body)
	_keep_trash_off(grounds)


## What shows of an ice piece: [its hull's points, its outline from above, its height over the snow].
func _over_snow(mesh: Mesh, xf: Transform3D) -> Array:
	var key: String = "hull_%d" % mesh.get_instance_id()
	if not _mats.has(key):
		_mats[key] = _hull_points(mesh)
	var pts: PackedVector3Array = xf * (_mats[key] as PackedVector3Array)
	var box := AABB(pts[0], Vector3.ZERO)
	for q: Vector3 in pts:
		box = box.expand(q)
	var c: Vector3 = box.get_center()
	var low: float = INF
	for o: Vector2 in [Vector2.ZERO, Vector2(0.4, 0), Vector2(-0.4, 0), Vector2(0, 0.4), Vector2(0, -0.4)]:
		low = minf(low, float(_hm(c.x + o.x * box.size.x, c.z + o.y * box.size.z)[0]))
	low = maxf(low - 0.1, box.position.y)
	var over := PackedVector3Array()
	var under := PackedVector3Array()
	var up: float = -INF
	for q: Vector3 in pts:
		if q.y >= low:
			over.append(q)
			up = maxf(up, q.y - ground_y(q.x, q.z))
		else:
			under.append(q)
	if up < LOW_ICE_M:
		return [over, PackedVector2Array(), up]
	var rim := PackedVector2Array()  # where the hull goes into the snow
	for u: Vector3 in under:
		for q: Vector3 in over:
			var at: Vector3 = q.lerp(u, (q.y - low) / (q.y - u.y))
			rim.append(Vector2(at.x, at.z))
	rim = _eight_corners(rim)
	var flat: PackedVector2Array = rim.duplicate()
	for q: Vector3 in over:
		flat.append(Vector2(q.x, q.z))
	for q: Vector2 in rim:
		over.append(Vector3(q.x, low, q.y))
	return [over, Geometry2D.convex_hull(flat), up]


## A simpler outline: the farthest point each of eight ways.
static func _eight_corners(pts: PackedVector2Array) -> PackedVector2Array:
	var out: Dictionary = {}
	for k: int in 8 if not pts.is_empty() else 0:
		var dir := Vector2.from_angle(TAU * k / 8.0)
		var best: Vector2 = pts[0]
		for q: Vector2 in pts:
			if q.dot(dir) > best.dot(dir):
				best = q
		out[best] = true
	return PackedVector2Array(out.keys())


## The corners a mesh's hull needs: its own when there are few, else the farthest one in 26 directions.
static func _hull_points(mesh: Mesh) -> PackedVector3Array:
	var all: Dictionary = {}
	for q: Vector3 in mesh.get_faces():
		all[q] = true
	if all.size() <= 24:
		return PackedVector3Array(all.keys())
	var out: Dictionary = {}
	for x: int in range(-1, 2):
		for y: int in range(-1, 2):
			for z: int in range(-1, 2):
				var dir := Vector3(x, y, z)
				var best: Vector3 = all.keys()[0]
				for q: Vector3 in all:
					if q.dot(dir) > best.dot(dir):
						best = q
				out[best] = true
	return PackedVector3Array(out.keys())


## What already stands at the base, from above: [outline, middle, reach].
func _wall_outlines() -> Array:
	var out: Array = []
	for n: Node in find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		if cs.shape == null or cs.shape is ConcavePolygonShape3D:
			continue  # the snow itself
		var xf: Transform3D = cs.transform
		var up: Node = cs.get_parent()
		while up is Node3D and up != self:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var box: AABB = SphereObstacles._shape_aabb(cs.shape)
		var pts := PackedVector2Array()
		for k: int in 8:
			var q: Vector3 = xf * box.get_endpoint(k)
			pts.append(Vector2(q.x, q.z))
		out.append(_outline(Geometry2D.convex_hull(pts)))
	return out


static func _outline(pts: PackedVector2Array) -> Array:
	var mid := Vector2.ZERO
	for q: Vector2 in pts:
		mid += q / pts.size()
	var r: float = 0.0
	for q: Vector2 in pts:
		r = maxf(r, q.distance_to(mid))
	return [pts, mid, r]


## Puts a solid floe with this outline to the others. False when it would close a ring with them: ground
## in the middle of it, and the trash there, would be shut in.
static func _joins(outline: PackedVector2Array, floes: Array) -> bool:
	var me: Array = _outline(outline)
	var near: Array[int] = []
	for i: int in floes.size():
		var o: Array = floes[i]
		if (o[1] as Vector2).distance_to(me[1]) < float(o[2]) + float(me[2]) + ICE_RING_M and _gap(outline, o[0]) < ICE_RING_M:
			for j: int in near:
				if floes[j][3] == o[3] and not i in (floes[j][4] as Array):
					return false
				if _hole([me, o, floes[j]]):
					return false
			near.append(i)
	me.append(floes.size())
	me.append(near)
	for i: int in near:
		(floes[i][4] as Array).append(floes.size())
		var old: int = floes[i][3]
		for o: Array in floes:
			if o[3] == old:
				o[3] = floes.size()
	floes.append(me)
	return true


## Is there standing room for the middle of Lumi between three floes that lie close together?
static func _hole(three: Array) -> bool:
	for u: int in 9:
		for v: int in 9 - u:
			var q: Vector2 = (three[0][1] as Vector2) * (u / 8.0) + (three[1][1] as Vector2) * (v / 8.0) + (three[2][1] as Vector2) * ((8 - u - v) / 8.0)
			if three.all(func(o: Array) -> bool: return _gap(o[0], PackedVector2Array([q])) > 0.5):
				return true
	return false


## Would solid ice with this outline narrow a way, a spot, level ground or the landmark's foot?
func _ice_in_the_way(outline: PackedVector2Array, walls: Array, banked: bool = false) -> bool:
	for q: Vector2 in outline:
		if _off_lane(q.x, q.y) < LANE_M:
			return true
	for list: Array in [_keep] if banked else [_keep, _flat]:
		for d: Vector3 in list:
			if _gap(outline, PackedVector2Array([Vector2(d.x, d.y)])) < d.z + (ICE_GAP_M if list == _keep else 0.0):
				return true
	if _landmark.has("pos"):
		var foot: Vector3 = _landmark["pos"]
		if _gap(outline, PackedVector2Array([Vector2(foot.x, foot.z)])) < ICE_GAP_M * 2.0:
			return true
	var mine: Array = _outline(outline)
	for w: Array in walls:
		if (w[1] as Vector2).distance_to(mine[1]) > float(w[2]) + float(mine[2]) + ICE_GAP_M:
			continue
		var gap: float = _gap(outline, w[0])
		if gap < ICE_GAP_M and not (banked and gap < 0.3):
			return true
	return false


## Metres between two outlines (or an outline and a point), 0 where they meet.
static func _gap(a: PackedVector2Array, b: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(b[0], a) or (b.size() > 2 and not Geometry2D.intersect_polygons(a, b).is_empty()):
		return 0.0
	var best: float = INF
	for pair: Array in [[a, b], [b, a]]:
		var line: PackedVector2Array = pair[1]
		for q: Vector2 in pair[0]:
			for k: int in line.size():
				best = minf(best, q.distance_to(Geometry2D.get_closest_point_to_segment(q, line[k], line[(k + 1) % line.size()])))
	return best


## No trash is laid inside solid ice, where nobody could get at it: each piece's ground joins the
## planet's keep-out, and trash that lay there already moves off it. The hexes keep the rest of theirs.
func _keep_trash_off(grounds: Array) -> void:
	var globe: Node = get_parent()
	while globe and not globe.has_method("outskirts_keep_out"):
		globe = globe.get_parent()
	if globe == null or globe.get("field") == null:
		return  # a preview or a test without the planet
	var clear := globe.call("outskirts_keep_out") as YardKeepOut
	var items: Array = []
	for g: Array in grounds:
		# 0.4 m round the ice. The full metre a building gets would bar more ways than the ice does.
		items.append([global_transform * (g[0] as Transform3D), (g[1] as Rect2).grow(0.4 - YardKeepOut.FOOT_GROW_M)])
	clear.add_world("rime_ice_%s" % hub.get("id", site_id), items)
	var sites: OrbitSites = OrbitSites.of(globe.get_parent())
	if sites:
		sites.sweep_ground(global_position, radius)


## A lattice comms mast with a dish, guy lines and a red beacon (lit when restored).
## Names what the builder has just put up at p (its foot, h metres tall) as the base's landmark. The
## wake point is `out` metres from the foot, on the side of the yard.
func mark_landmark(lk: String, p: Vector3, h: float, out: float) -> void:
	var at: Vector3 = p + Vector3(-p.x, 0, -p.z).normalized() * out
	at.y = ground_y(at.x, at.z)
	var named: Variant = hub.get("landmark")
	if named is Dictionary and str((named as Dictionary).get("kind", "")) != "":
		lk = str((named as Dictionary)["kind"])  # the data names the kind; the builder made the thing
	_landmark = {"kind": lk, "pos": at, "top": Vector3(p.x, ground_y(p.x, p.z) + h, p.z)}


## HubPurpose.landmark(): {kind, pos (where Lumi wakes it), top (the beacon)}, {} without one.
func landmark_info() -> Dictionary:
	return _landmark


func _mast(a: KitMesh.Builder, grn: KitMesh.Builder, c: Vector3, h: float) -> void:
	var o: Vector3 = c + Vector3(0, ground_y(c.x, c.z), 0)
	var bs := Basis()
	TideProps.box(a, o, bs, Vector3(0, 0.2, 0), Vector3(2.0, 0.4, 2.0), TideProps.m(self, "steel"))
	TideProps.tower(a, o, bs, Vector3.ZERO, 0.4, h, 0.7, 0.35, 3, TideProps.m(self, "red"), 0.08, 1.6)
	for k: int in 3:
		var y: float = h * (0.3 + k * 0.3)
		if k % 2 == 0:
			TideProps.tower(a, o, bs, Vector3.ZERO, y, y + 1.4, lerpf(0.72, 0.36, y / h), lerpf(0.72, 0.36, (y + 1.4) / h), 3, TideProps.m(self, "cream"), 0.09, 0.7)
	TideProps.pipe(a, o, bs, Vector3(0.3, h * 0.72, 0), Vector3(0.9, h * 0.72, 0.3), 0.05, TideProps.m(self, "steel"), 6)
	TideProps.pipe(a, o, bs, Vector3(1.0, h * 0.72 - 0.05, 0.35), Vector3(1.25, h * 0.72 + 0.05, 0.45), 0.8, TideProps.m(self, "cream"), 18)
	for k: int in 3:
		var ang: float = TAU * k / 3.0 + 0.4
		var g := Vector3(cos(ang), 0, sin(ang)) * h * 0.55
		g.y = ground_y(c.x + g.x, c.z + g.z) - o.y
		TideProps.pipe(a, o, bs, Vector3(0, h * 0.85, 0), g, 0.015, TideProps.m(self, "dark"), 4)
		TideProps.box(a, o, bs, g + Vector3(0, 0.15, 0), Vector3(0.5, 0.3, 0.5), TideProps.m(self, "steel"))
	TideProps.pipe(a, o, bs, Vector3(0, h, 0), Vector3(0, h + 0.4, 0), 0.06, TideProps.m(self, "steel"), 6)
	TideProps.pipe(grn, o, bs, Vector3(0, h + 0.4, 0), Vector3(0, h + 0.65, 0), 0.14, TideProps.m(self, "lamp_red"), 8)
	TideProps.solid_cyl(_groups["always"], o, bs, Vector3.ZERO, Vector3(0, h, 0), 0.9)


## A little snowcat: body, glazed cab, two rubber track units with tread ribs, a roof light bar.
func _snowcat(a: KitMesh.Builder, grn: KitMesh.Builder, c: Vector3, yaw: float, paint: String) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var o: Vector3 = c + Vector3(0, ground_y(c.x, c.z), 0)
	var rubber := TideProps.m(self, "dark_rubber")
	var metal := TideProps.m(self, "steel_plain")
	var enamel := TideProps.m(self, paint)
	var glass := "windscreen"
	var red := TideProps.m(self, "red")
	# A recessed cab, overhanging visor and short engine bonnet.
	TideProps.box(a, o, bs, Vector3(0, 1.16, -0.14), Vector3(2.25, 0.68, 3.7), enamel, Vector3.ZERO, 0.16)
	TideProps.box(a, o, bs, Vector3(0, 1.98, -0.6), Vector3(2.04, 1.12, 2.02), rubber, Vector3.ZERO, 0.13)
	TideProps.box(a, o, bs, Vector3(0, 2.56, -0.6), Vector3(2.25, 0.14, 2.27), enamel, Vector3.ZERO, 0.06)
	TideProps.box(a, o, bs, Vector3(0, 2.69, 0.17), Vector3(1.76, 0.13, 0.16), metal)
	TideProps.box(a, o, bs, Vector3(0, 1.52, 1.04), Vector3(1.05, 0.09, 0.84), metal)
	for k: int in 6:
		TideProps.box(a, o, bs, Vector3(0, 1.57, 0.76 + k * 0.11), Vector3(0.93, 0.025, 0.06), rubber)
	for sd: float in [-1.0, 1.0]:
		var x := sd * 1.15
		TideProps.box(a, o, bs, Vector3(x, 0.49, 0), Vector3(0.75, 0.95, 4.0), rubber, Vector3.ZERO, 0.3)
		TideProps.box(a, o, bs, Vector3(x, 1.04, 0), Vector3(0.9, 0.12, 3.89), enamel, Vector3.ZERO, 0.05)
		for k: int in 12:
			for y: float in [0.04, 0.94]:
				TideProps.box(a, o, bs, Vector3(x, y, -1.65 + k * 0.3), Vector3(0.82, 0.08, 0.12), metal)
		for k: int in 4:
			var axle := Vector3(sd * 1.51, 0.46, -1.29 + k * 0.86)
			var out := Vector3.RIGHT * sd
			TideProps.pipe(a, o, bs, axle, axle + out * 0.06, 0.34, metal, 12)
			TideProps.pipe(a, o, bs, axle + out * 0.06, axle + out * 0.09, 0.26, rubber, 12)
			TideProps.pipe(a, o, bs, axle + out * 0.09, axle + out * 0.14, 0.13, enamel, 8)
		for end: float in [-1.0, 1.0]:
			TideProps.box(a, o, bs, Vector3(sd * 0.45, 2.05, -0.6 + end * 1.018), Vector3(0.84, 0.76, 0.04), glass)
			TideProps.box(a, o, bs, Vector3(sd * 1.03, 2.05, -0.6 + end * 0.44), Vector3(0.045, 0.74, 0.82), glass)
			TideProps.box(a, o, bs, Vector3(x, 0.49, end * 2.0), Vector3(0.81, 0.09, 0.06), metal)
			# The wipers sit on the outer pane, clear of the central seal.
			var pivot := Vector3(sd * 0.23, 1.72, -0.6 + end * 1.06)
			var joint := pivot + Vector3(sd * 0.31, 0.21, 0)
			var blade := Vector3(sd * 0.26, 0.09, 0)
			TideProps.pipe(a, o, bs, pivot, joint, 0.016, rubber, 5)
			TideProps.pipe(a, o, bs, joint - blade, joint + blade, 0.022, rubber, 5)
		TideProps.box(a, o, bs, Vector3(sd * 1.04, 1.52, -0.6), Vector3(0.08, 0.29, 1.76), enamel)
		TideProps.box(a, o, bs, Vector3(sd * 1.1, 1.59, -0.99), Vector3(0.06, 0.05, 0.25), rubber)
		TideProps.pipe(a, o, bs, Vector3(sd, 2.28, 0.29), Vector3(sd * 1.36, 2.36, 0.29), 0.033, metal, 6)
		TideProps.box(a, o, bs, Vector3(sd * 1.36, 2.25, 0.29), Vector3(0.17, 0.31, 0.09), rubber)
		TideProps.box(a, o, bs, Vector3(sd * 0.79, 1.2, -1.99), Vector3(0.33, 0.15, 0.1), red)
		TideProps.box(a, o, bs, Vector3(sd * 0.79, 1.24, 1.7), Vector3(0.44, 0.34, 0.13), rubber)
		TideProps.pipe(grn, o, bs, Vector3(sd * 0.79, 1.24, 1.76), Vector3(sd * 0.79, 1.24, 1.8), 0.12, TideProps.m(self, "lamp_warm"), 10)
		TideProps.pipe(a, o, bs, Vector3(sd * 0.64, 1, 1.47), Vector3(sd * 0.64, 0.56, 2.28), 0.09, metal, 8)
	TideProps.box(a, o, bs, Vector3(0, 0.56, 2.29), Vector3(3.35, 0.94, 0.21), TideProps.m(self, "ledger"), Vector3(-20, 0, 0), 0.06)
	TideProps.box(a, o, bs, Vector3(0, 0.13, 2.49), Vector3(3.38, 0.18, 0.16), metal, Vector3(-20, 0, 0))
	TideProps.solid_box(_groups["always"], o, bs, Vector3(0, 1.3, 0), Vector3(3.0, 2.6, 4.4))


# --- Sites -----------------------------------------------------------------------------------------

## The heat duct's middle over the snow: its underside is above Lumi's and the robots' heads.
const DUCT_M: float = 2.85


## The drill camp hub: a plated yard for the machines (_camp_anchors) and, round it, three cabins on
## skids, a greenhouse dome, fuel tanks, a comms mast, a snowcat, a sled, crates and drums; string
## lights down both sides (restored).
func _site_camp() -> void:
	var a := TideProps.builder(self, "always")
	var ruin := TideProps.builder(self, "ruin")
	var grn := TideProps.builder(self, "green")
	var fut := TideProps.builder(self, "future")
	_cabin(a, grn, fut, Vector3(-12.5, 0, -17.0), 0.5, Vector3(8.0, 2.8, 3.6), "orange")
	_cabin(a, grn, fut, Vector3(6.0, 0, -17.5), -0.2, Vector3(6.5, 2.6, 3.4), "cream")
	_cabin(a, grn, fut, Vector3(16.5, 0, 1.5), -1.3, Vector3(6.0, 2.6, 3.4), "teal")
	_dome(a, ruin, grn, Vector3(-18.0, 0, 11.0), 5.0)
	_tank(a, Vector3(15.0, 0, 13.5), -0.88, 6.0, 1.0, "red")
	_tank(a, Vector3(18.0, 0, 11.0), -0.88, 5.0, 0.9, "cream")
	_mast(a, grn, Vector3(15.0, 0, -10.0), 14.0)
	mark_landmark("radio_mast", Vector3(15.0, 0, -10.0), 14.0, 2.5)
	_snowcat(a, grn, Vector3(-7.5, 0, 17.3), 2.4, "ledger")
	# The heat duct between the two northern cabins, over the way out: Lumi walks under it.
	var w0 := Vector3(-9.2, ground_y(-9.2, -18.8) + DUCT_M, -18.8)
	var w1 := Vector3(3.0, ground_y(3.0, -18.1) + DUCT_M, -18.1)
	TideProps.pipe(a, Vector3.ZERO, Basis(), w0, w1, 0.5, TideProps.m(self, "cream"), 16)
	var along: Vector3 = (w1 - w0).normalized()
	for k: int in 6:
		var p: Vector3 = w0.lerp(w1, (k + 0.5) / 6.0)
		TideProps.pipe(a, Vector3.ZERO, Basis(), p - along * 0.07, p + along * 0.07, 0.55, TideProps.m(self, "navy"), 16)
	var leg: Vector3 = w0.lerp(w1, 0.5)
	leg.y = ground_y(leg.x, leg.z)
	TideProps.pipe(a, leg, Basis(), Vector3(0, -0.2, 0), Vector3(0, DUCT_M - 0.45, 0), 0.12, TideProps.m(self, "steel"), 10)
	TideProps.box(a, leg, Basis(), Vector3(0, DUCT_M - 0.52, 0), Vector3(0.5, 0.1, 0.9), TideProps.m(self, "steel"), Vector3.ZERO, 0.02)
	TideProps.solid_cyl(_groups["always"], leg, Basis(), Vector3.ZERO, Vector3(0, DUCT_M, 0), 0.15)
	# Clutter: crates, drums, a sled, a workbench, pallets.
	var cols: Array[String] = ["orange", "teal", "red", "ledger", "cream"]
	for k: int in 10:
		var ang: float = _rng.randf() * TAU
		var d: float = _rng.randf_range(4.0, 15.0)
		var p := Vector3(cos(ang) * d, 0, sin(ang) * d)
		if _on_deck(p):
			continue
		p.y = ground_y(p.x, p.z)
		var s: float = _rng.randf_range(0.6, 1.1)
		var frame := Basis(Vector3.UP, _rng.randf() * PI * 0.5)
		if not _room_for_debris(p, s * 0.85):
			continue
		TideProps.box(ruin, p, frame, Vector3(0, s * 0.35, 0), Vector3(s, s * 0.7, s * 1.3), TideProps.m(self, cols[k % 5]), Vector3.ZERO, 0.06)
		for side: float in [-1.0, 1.0]:
			TideProps.box(ruin, p, frame, Vector3(0, s * 0.35, side * s * 0.39), Vector3(s + 0.025, s * 0.7 + 0.025, 0.055), TideProps.m(self, "dark"))

	var pts: Array[Transform3D] = []
	for k: int in 12:
		var ang: float = _rng.randf() * TAU
		var d: float = _rng.randf_range(3.0, 17.0)
		var p := Vector3(cos(ang) * d, 0, sin(ang) * d)
		if _on_deck(p):
			continue
		p.y = ground_y(p.x, p.z)
		_place_debris(pts, p)
	_scatter_models(["Barrel_01", "barrel_03", "propane_tank", "metal_toolbox", "wooden_crate_02", "small_lpg_tank"], pts, _groups["ruin"], 200.0)
	var sl := Vector3(-3.4, 0, 17.6)
	sl.y = ground_y(sl.x, sl.z)
	TideProps.box(a, sl, Basis(Vector3.UP, 0.6), Vector3(0, 0.45, 0), Vector3(1.2, 0.12, 2.6), TideProps.m(self, "timber"))
	settled.top(sl, Basis(Vector3.UP, 0.6), Vector3(0, 0.51, 0), Vector2(1.2, 2.6), 0.16)
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, sl, Basis(Vector3.UP, 0.6), Vector3(sd * 0.55, 0.06, -1.3), Vector3(sd * 0.55, 0.06, 1.5), 0.05, TideProps.m(self, "steel"), 6)
		TideProps.pipe(a, sl, Basis(Vector3.UP, 0.6), Vector3(sd * 0.55, 0.06, 1.5), Vector3(sd * 0.55, 0.4, 1.75), 0.05, TideProps.m(self, "steel"), 6)
	# Lamp posts outside the machines' ground, three a side, and string lights along them (lit when
	# restored). None over the pad, the pod or the way in.
	for side: Array in [[Vector3(-11.0, 0, 13.2), Vector3(-12.2, 0, 4.2), Vector3(-12.0, 0, -11.4)], [Vector3(12.0, 0, -12.2), Vector3(12.2, 0, -3.9), Vector3(12.2, 0, 8.4)]]:
		var last := Vector3.INF
		for p: Vector3 in side:
			p.y = ground_y(p.x, p.z)
			TideProps.pipe(a, p, Basis(), Vector3.ZERO, Vector3(0, 3.6, 0), 0.08, TideProps.m(self, "steel"), 8)
			TideProps.lamp(a, grn, p, Basis(), Vector3(0, 3.5, 0), Vector3(-signf(p.x), 0, 0), TideProps.m(self, "steel"), TideProps.m(self, "lamp_warm"))
			settled.lamp(p, Basis(), Vector3(0, 3.5, 0), Vector3(-signf(p.x), 0, 0))
			settled.disc(p + Vector3(0, 3.6, 0), 0.1, 0.09)
			TideProps.solid_cyl(_groups["always"], p, Basis(), Vector3.ZERO, Vector3(0, 3.6, 0), 0.15)
			var top: Vector3 = p + Vector3(0, 3.5, 0)
			if last.is_finite():
				# The bulbs and their line appear together when power comes back.
				TideProps.light_string(self, grn, Vector3.ZERO, Basis(), last, top, 10, 0.7)
			last = top
	# Ruin: drifted junk heaps, a toppled drum stack, snow-buried sheet metal.
	var heap: Array[Transform3D] = []
	for k: int in 40:
		var ang: float = _rng.randf() * TAU
		var d: float = _rng.randf_range(2.0, pad_r + 6.0)
		var p := Vector3(cos(ang) * d, 0, sin(ang) * d)
		if _on_deck(p):
			continue
		p.y = ground_y(p.x, p.z) - 0.1
		_place_debris(heap, p, true)
	_scatter_models(["Barrel_01", "old_tyre", "trashbag", "wooden_crate_02", "metal_trash_can", "cardboard_box_01", "rusted_wheel_rim_01", "metal_jerrycan"], heap, _groups["ruin"], 200.0)
	for k: int in 8:
		var p := Vector3(_rng.randf_range(-14, 14), 0, _rng.randf_range(-12, 14))
		if in_keep(p, 1.0):
			continue
		p.y = ground_y(p.x, p.z) + 0.05
		TideProps.box(ruin, p, Basis(), Vector3.ZERO, Vector3(_rng.randf_range(1.0, 2.2), 0.06, _rng.randf_range(0.6, 1.3)), TideProps.m(self, ["red", "steel", "orange"][k % 3]), Vector3(_rng.randf_range(-10, 10), _rng.randf() * 360.0, _rng.randf_range(-10, 10)), 0.02)
		bank_snow("always", _lumpy(k % 4, 0.35, 1.6), _lxf(p + Vector3(0.4, -0.1, 0.2), Vector3(0, _rng.randf() * 360.0, 0), Vector3(1.2, 0.35, 0.8)))
	(load("res://planet/sites/hub_landmarks_rime.gd") as GDScript).call("dress", self, a, ruin, grn, fut)
	TideProps.flush(self, a, "always")
	TideProps.flush(self, ruin, "ruin")
	TideProps.flush(self, grn, "green")
	TideProps.flush(self, fut, "future")


## A Ledger core-drill derrick frozen into the ice: a lattice tower on a drill floor, drawworks
## shed, pipe rack, mud tanks, icicles; the ice grips its feet when ruined; restored it is a
## geothermal tap with a warm vent.
func _site_derrick() -> void:
	var a := TideProps.builder(self, "always")
	var ruin := TideProps.builder(self, "ruin")
	var grn := TideProps.builder(self, "green")
	var fut := TideProps.builder(self, "future")
	var o := Vector3(0, ground_y(0, 0), 0)
	var bs := Basis(Vector3.UP, 0.4) * Basis(Vector3.FORWARD, deg_to_rad(3.0))
	TideProps.box(a, o, bs, Vector3(0, 1.0, 0), Vector3(8.0, 2.0, 8.0), TideProps.m(self, "navy"))
	TideProps.box(a, o, bs, Vector3(0, 2.1, 0), Vector3(8.6, 0.25, 8.6), TideProps.m(self, "steel"))
	TideProps.box(a, o, bs, Vector3(0, 0.15, 0), Vector3(8.2, 0.3, 8.2), TideProps.m(self, "hazard"), Vector3.ZERO, 0.06)
	TideProps.rail(a, o, bs, [Vector3(-4.1, 2.2, -4.1), Vector3(4.1, 2.2, -4.1), Vector3(4.1, 2.2, 4.1), Vector3(-4.1, 2.2, 4.1)] as Array[Vector3], 1.0, TideProps.m(self, "ledger"))
	TideProps.tower(a, o, bs, Vector3.ZERO, 2.2, 28.0, 3.0, 0.9, 4, TideProps.m(self, "orange"), 0.2, 2.8, PI * 0.25)
	TideProps.box(a, o, bs, Vector3(0, 28.8, 0), Vector3(2.4, 1.6, 2.4), TideProps.m(self, "ledger"))
	TideProps.box(a, o, bs, Vector3(0, 17.0, 0), Vector3(3.4, 0.2, 3.4), TideProps.m(self, "steel"))
	TideProps.pipe(a, o, bs, Vector3(0, -2.0, 0), Vector3(0, 27.0, 0), 0.2, TideProps.m(self, "steel"), 10)
	TideProps.pipe(a, o, bs, Vector3(0, 9.0, 0), Vector3(0, 11.0, 0), 0.6, TideProps.m(self, "ledger"), 12)  # travelling block
	for k: int in 3:
		var y: float = 6.0 + k * 7.0
		var r: float = lerpf(3.0, 0.9, (y - 2.2) / 25.8)
		for c: int in 4:
			var ang: float = TAU * c / 4.0 + PI * 0.25
			var q := Vector3(cos(ang) * r, y, sin(ang) * r)
			var ic := CylinderMesh.new()
			ic.top_radius = _rng.randf_range(0.1, 0.2)
			ic.bottom_radius = 0.0
			ic.height = _rng.randf_range(0.8, 2.4)
			ic.radial_segments = 5
			_ice_add("ruin", ic, Transform3D(bs, o + bs * (q + Vector3(0, -ic.height * 0.5 - 0.15, 0))), _ice_mat("clear"))
	# Drawworks shed, pipe rack with drill pipe, mud tanks.
	_cabin(a, grn, fut, Vector3(7.5, 0, -2.0), 0.4 + PI * 0.5, Vector3(5.0, 2.6, 3.2), "orange")
	var rk := Vector3(-8.0, ground_y(-8.0, 2.0), 2.0)
	for x: float in [-2.5, 0.0, 2.5]:
		TideProps.box(a, rk, Basis(Vector3.UP, 0.4), Vector3(x, 0.5, 0), Vector3(0.3, 1.0, 3.0), TideProps.m(self, "steel"))
	for k: int in 9:
		TideProps.pipe(a, rk, Basis(Vector3.UP, 0.4), Vector3(-4.0, 1.15 + (k / 3) * 0.24, -0.6 + (k % 3) * 0.3 + (k / 3) * 0.15), Vector3(4.0, 1.15 + (k / 3) * 0.24, -0.6 + (k % 3) * 0.3 + (k / 3) * 0.15), 0.11, TideProps.m(self, "steel" if k % 2 == 0 else "red"), 8)
	_tank(a, Vector3(-3.0, 0, -9.0), 0.4, 5.0, 1.0, "ledger")
	_tank(a, Vector3(1.5, 0, -10.5), 0.4, 4.0, 0.9, "teal")
	# Ruin: ice grips the drill floor, a fallen crown block, junk.
	_ice_add("ruin", _lumpy(3, 0.35, 1.6), Transform3D(bs * Basis.from_scale(Vector3(6.5, 2.6, 6.0)), o + Vector3(0, -0.8, 0)), _ice_mat("ice"))
	TideProps.box(ruin, o, Basis(), Vector3(6.0, 0.8, 6.0), Vector3(2.4, 1.6, 2.4), TideProps.m(self, "ledger"), Vector3(20, 35, 40))
	var heap: Array[Transform3D] = []
	for k: int in 26:
		var ang: float = _rng.randf() * TAU
		var d: float = _rng.randf_range(6.0, 20.0)
		var p := Vector3(cos(ang) * d, 0, sin(ang) * d)
		p.y = ground_y(p.x, p.z) - 0.1
		_place_debris(heap, p)
	_scatter_models(["Barrel_01", "rusted_wheel_rim_02", "old_tyre", "metal_jerrycan", "can_rusted"], heap, _groups["ruin"], 200.0)
	# Restored: a warm geothermal vent at the foot, lamps; future: white tap pod with light lines.
	TideProps.pipe(grn, o, bs, Vector3(0, 2.3, 0), Vector3(0, 2.5, 0), 1.2, TideProps.m(self, "lamp_warm"), 18)
	_steam_at(o + Vector3(0, 3.0, 0), 1.2)
	TideProps.pipe(fut, o, bs, Vector3(0, 29.5, 0), Vector3(0, 33.0, 0), 1.5, TideProps.m(self, "white"), 18)
	for c: int in 2:
		var ang: float = PI * c + PI * 0.25
		TideProps.pipe(fut, o, bs, Vector3(cos(ang) * 3.05, 2.3, sin(ang) * 3.05), Vector3(cos(ang) * 0.95, 27.5, sin(ang) * 0.95), 0.04, TideProps.m(self, "lamp_cool"), 4)
	TideProps.flush(self, a, "always")
	TideProps.flush(self, ruin, "ruin")
	TideProps.flush(self, grn, "green")
	TideProps.flush(self, fut, "future")
	TideProps.solid_box(_groups["always"], o, bs, Vector3(0, 1.5, 0), Vector3(8.6, 3.0, 8.6))
	TideProps.solid_box(_groups["always"], rk, Basis(Vector3.UP, 0.4), Vector3(0, 0.8, 0), Vector3(8.0, 1.6, 3.0))


## The borehole: a wide shaft ringed by a concrete collar with a hazard kerb and rail, a headframe
## with sheave wheels over it, a winder house; cold mist when ruined, warm glow when restored.
func _site_borehole() -> void:
	var a := TideProps.builder(self, "always")
	var ruin := TideProps.builder(self, "ruin")
	var grn := TideProps.builder(self, "green")
	var fut := TideProps.builder(self, "future")
	var o := Vector3(0, 0.0, 0)
	var bs := Basis()
	var r: float = 7.0
	# Collar: segmented chunky ring blocks (not one cylinder), hazard kerb, rail.
	var segs: int = 20
	for k: int in segs:
		var ang: float = TAU * (k + 0.5) / segs
		var p := Vector3(cos(ang), 0, sin(ang)) * (r + 1.2)
		TideProps.box(a, o, bs, p + Vector3(0, 0.4, 0), Vector3(2.0, 1.2, TAU * (r + 1.2) / segs + 0.05), TideProps.m(self, "concrete"), Vector3(0, -rad_to_deg(ang), 0), 0.12)
		TideProps.box(a, o, bs, p + Vector3(0, 1.05, 0) - Vector3(cos(ang), 0, sin(ang)) * 0.75, Vector3(0.4, 0.14, TAU * (r + 0.4) / segs), TideProps.m(self, "hazard"), Vector3(0, -rad_to_deg(ang), 0), 0.03)
	var rp: Array[Vector3] = []
	for k: int in 25:
		var ang: float = TAU * k / 24.0
		rp.append(Vector3(cos(ang), 0, sin(ang)) * (r + 2.0) + Vector3(0, 1.0, 0))
	TideProps.rail(a, o, bs, rp, 1.0, TideProps.m(self, "ledger"))
	# The shaft itself: dark walls going down with ring stiffeners, a black bottom.
	TideProps.pipe(a, o, bs, Vector3(0, -14.0, 0), Vector3(0, -14.2, 0), r + 0.2, TideProps.m(self, "dark"), 32)
	for k: int in 6:
		var y: float = -0.5 - k * 2.2
		for j: int in 24:
			var a0: float = TAU * j / 24.0
			var a1: float = TAU * (j + 1) / 24.0
			TideProps.box(a, o, bs, Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5)) * (r + 0.1) + Vector3(0, y - 1.0, 0), Vector3(0.3, 2.2, TAU * r / 24.0 + 0.05), TideProps.m(self, "concrete" if k < 2 else "dark"), Vector3(0, -rad_to_deg((a0 + a1) * 0.5), 0), 0.04)
	# Headframe: two A-frame trusses, a sheave deck with two wheels, cables down the hole.
	var ht: float = 18.0
	for sd: float in [-1.0, 1.0]:
		TideProps.truss(a, o, bs, Vector3(sd * (r + 1.5), 1.0, -3.0), Vector3(sd * 1.5, ht, 0), 1.4, 1.2, TideProps.m(self, "ledger"), 0.16)
		TideProps.truss(a, o, bs, Vector3(sd * (r + 1.5), 1.0, 3.0), Vector3(sd * 1.5, ht, 0), 1.4, 1.2, TideProps.m(self, "ledger"), 0.16)
	TideProps.box(a, o, bs, Vector3(0, ht + 0.4, 0), Vector3(5.0, 0.8, 3.0), TideProps.m(self, "red"))
	for sd: float in [-0.9, 0.9]:
		var wheel := TorusMesh.new()
		wheel.inner_radius = 1.5
		wheel.outer_radius = 1.75
		wheel.rings = 24
		wheel.ring_segments = 6
		TideProps.add_mesh(a, TideProps.m(self, "steel_plain"), wheel, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), o + Vector3(sd, ht + 1.9, 0)))
		TideProps.pipe(a, o, bs, Vector3(sd, ht + 1.9, -0.3), Vector3(sd, ht + 1.9, 0.3), 0.25, TideProps.m(self, "steel"), 10)
		TideProps.pipe(a, o, bs, Vector3(sd + 1.6 * signf(sd), ht + 1.9, 0), Vector3(sd + 1.6 * signf(sd), -6.0, 0), 0.04, TideProps.m(self, "dark"), 4)
	TideProps.box(a, o, bs, Vector3(1.0, -4.0, 0), Vector3(1.6, 2.4, 1.6), TideProps.m(self, "ledger"))  # cage, half way down
	TideProps.pipe(grn, o, bs, Vector3(0, ht + 0.8, 0), Vector3(0, ht + 1.0, 0), 0.2, TideProps.m(self, "lamp_red"), 8)
	# Winder house with a cable run to the sheaves.
	_cabin(a, grn, fut, Vector3(-15.0, 0, 6.0), 0.6, Vector3(6.0, 3.2, 4.0), "teal")
	TideProps.pipe(a, Vector3.ZERO, bs, Vector3(-13.0, ground_y(-13.0, 6.0) + 3.8, 5.0), Vector3(-0.9, ht + 1.9, 0), 0.04, TideProps.m(self, "dark"), 4)
	_tank(a, Vector3(12.0, 0, -9.0), -0.5, 5.0, 1.0, "red")
	# Warm glow from the shaft when restored, cold mist when ruined (both steam particles).
	TideProps.pipe(grn, o, bs, Vector3(0, -12.0, 0), Vector3(0, -11.8, 0), r - 0.5, TideProps.m(self, "lamp_warm"), 28)
	_steam_at(o + Vector3(0, 0.5, 0), r * 0.6)
	var heap: Array[Transform3D] = []
	for k: int in 30:
		var ang: float = _rng.randf() * TAU
		var d: float = _rng.randf_range(r + 4.0, 24.0)
		var p := Vector3(cos(ang) * d, 0, sin(ang) * d)
		p.y = ground_y(p.x, p.z) - 0.1
		_place_debris(heap, p)
	_scatter_models(["Barrel_01", "rusted_wheel_rim_01", "old_tyre", "metal_jerrycan", "concrete_road_barrier"], heap, _groups["ruin"], 200.0)
	for k: int in 6:
		var ang: float = _rng.randf() * TAU
		var p := Vector3(cos(ang), 0, sin(ang)) * (r + 4.5)
		p.y = ground_y(p.x, p.z)
		TideProps.box(ruin, p, Basis(), Vector3(0, 0.3, 0), Vector3(1.8, 0.6, 1.4), TideProps.m(self, "concrete"), Vector3(_rng.randf_range(-20, 20), _rng.randf() * 360.0, _rng.randf_range(-20, 20)), 0.1)
	TideProps.pipe(fut, o, bs, Vector3(0, 1.15, 0), Vector3(0, 1.2, 0), r + 0.5, TideProps.m(self, "lamp_cool"), 32)
	TideProps.flush(self, a, "always")
	TideProps.flush(self, ruin, "ruin")
	TideProps.flush(self, grn, "green")
	TideProps.flush(self, fut, "future")
	for k: int in 12:
		var ang: float = TAU * k / 12.0
		TideProps.solid_box(_groups["always"], o, bs, Vector3(cos(ang), 0, sin(ang)) * (r + 1.6), Vector3(2.6, 3.0, TAU * (r + 1.6) / 12.0 + 0.2), Vector3(0, -rad_to_deg(ang), 0))
	TideProps.solid_box(_groups["always"], o, bs, Vector3(0, 0.5, 0), Vector3(r * 1.6, 1.0, r * 1.6), Vector3.ZERO, PhysLayers.WORLD)  # lid: nobody falls in


## Hot springs: three pools in rocky ice rims (frozen when ruined, steaming and turquoise when
## restored), a bathhouse cabin, a boardwalk, a pipe from a geothermal wellhead.
func _site_springs() -> void:
	var a := TideProps.builder(self, "always")
	var ruin := TideProps.builder(self, "ruin")
	var grn := TideProps.builder(self, "green")
	var fut := TideProps.builder(self, "future")
	var pm := ShaderMaterial.new()
	pm.shader = POOL_SHADER
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 1.0
	disc.radial_segments = 32
	disc.rings = 1
	var pools: Array[Vector3] = [Vector3(-3.0, 0, 2.0), Vector3(5.0, 0, -3.0), Vector3(2.0, 0, 7.5)]
	var radii: Array[float] = [4.0, 3.0, 2.4]
	for i: int in pools.size():
		var c: Vector3 = pools[i]
		c.y = ground_y(c.x, c.z)
		var rr: float = radii[i]
		var mi := MeshInstance3D.new()
		mi.mesh = disc
		mi.material_override = pm
		mi.position = c + Vector3(0, 0.12, 0)
		mi.scale = Vector3(rr * 2.0, 0.08, rr * 1.8)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_groups["always"].add_child(mi)
		_pools_mi.append(mi)
		var n: int = int(rr * 4.0)
		for k: int in n:
			var ang: float = TAU * k / n + _rng.randf_range(-0.1, 0.1)
			var p: Vector3 = c + Vector3(cos(ang) * rr, 0, sin(ang) * rr * 0.9)
			var s: float = _rng.randf_range(0.5, 1.0)
			_ice_add("always", _lumpy(k % 5, 0.4, 1.8), _lxf(p + Vector3(0, -0.05, 0), Vector3(0, _rng.randf() * 360.0, 0), Vector3(s * 1.2, s * 0.6, s)), _ice_mat("frost" if k % 3 else "ice"))
		_steam_at(c + Vector3(0, 0.4, 0), rr * 0.7)
	# Boardwalk between the pools to the bathhouse.
	var bw: Array[Vector3] = [Vector3(-12.0, 0, -6.0), Vector3(-6.0, 0, -3.0), Vector3(1.0, 0, 0.5), Vector3(8.5, 0, 3.5)]
	for i: int in bw.size() - 1:
		var p0: Vector3 = bw[i]
		var p1: Vector3 = bw[i + 1]
		var n: int = int(p0.distance_to(p1) / 0.45)
		var yaw: float = atan2(p1.x - p0.x, p1.z - p0.z)
		for k: int in n:
			var p: Vector3 = p0.lerp(p1, (k + 0.5) / n)
			p.y = maxf(ground_y(p.x, p.z), 0.0) + 0.35
			TideProps.box(a, p, Basis(Vector3.UP, yaw), Vector3.ZERO, Vector3(1.6, 0.1, 0.38), TideProps.m(self, "timber" if k % 4 else "timber2"), Vector3(0, 0, _rng.randf_range(-2, 2)), 0.03)
			if k % 5 == 0:
				for sd: float in [-0.7, 0.7]:
					TideProps.pipe(a, p, Basis(Vector3.UP, yaw), Vector3(sd, -0.8, 0), Vector3(sd, -0.05, 0), 0.08, TideProps.m(self, "timber2"), 6)
	_cabin(a, grn, fut, Vector3(-14.0, 0, -9.0), 0.5, Vector3(5.5, 2.6, 3.6), "red")
	# Geothermal wellhead and its insulated pipe to the pools.
	var wh := Vector3(10.0, 0, -9.0)
	wh.y = ground_y(wh.x, wh.z)
	TideProps.box(a, wh, Basis(), Vector3(0, 0.4, 0), Vector3(2.2, 0.8, 2.2), TideProps.m(self, "concrete"))
	TideProps.flanged_pipe(a, wh, Basis(), Vector3(0, 0.8, 0), Vector3(0, 2.6, 0), 0.32, TideProps.m(self, "red"), TideProps.m(self, "steel"), 0.9)
	TideProps.pipe(a, wh, Basis(), Vector3(-0.6, 2.2, 0), Vector3(0.6, 2.2, 0), 0.22, TideProps.m(self, "red"), 10)
	TideProps.pipe(a, wh, Basis(), Vector3(0, 2.6, 0), Vector3(0, 2.75, 0), 0.5, TideProps.m(self, "ledger"), 14)
	var prev: Vector3 = wh + Vector3(-0.6, 0.8, 0)
	for k: int in 6:
		var t: float = (k + 1) / 6.0
		var q: Vector3 = (wh + Vector3(-0.6, 0, 0)).lerp(pools[1] + Vector3(3.2, 0, 0), t)
		q.y = ground_y(q.x, q.z) + 0.55
		TideProps.pipe(a, Vector3.ZERO, Basis(), prev, q, 0.2, TideProps.m(self, "cream"), 10)
		TideProps.box(a, q + Vector3(0, -0.3, 0), Basis(), Vector3.ZERO, Vector3(0.3, 0.6, 0.6), TideProps.m(self, "steel"), Vector3.ZERO, 0.04)
		prev = q
	_steam_at(wh + Vector3(0, 3.0, 0), 0.4)
	# Ruin: frozen junk at the pool rims; restored: moss tufts and lanterns on posts.
	var heap: Array[Transform3D] = []
	for k: int in 24:
		var ang: float = _rng.randf() * TAU
		var d: float = _rng.randf_range(3.0, 18.0)
		var p := Vector3(cos(ang) * d, 0, sin(ang) * d)
		p.y = ground_y(p.x, p.z) - 0.1
		_place_debris(heap, p)
	_scatter_models(["Barrel_01", "old_tyre", "trashbag", "metal_jerrycan", "plastic_bottle_gallon"], heap, _groups["ruin"], 200.0)
	for k: int in 6:
		var p: Vector3 = bw[0].lerp(bw[bw.size() - 1], (k + 0.5) / 6.0) + Vector3(0, 0, 1.2)
		p.y = ground_y(p.x, p.z)
		TideProps.pipe(a, p, Basis(), Vector3.ZERO, Vector3(0, 1.6, 0), 0.06, TideProps.m(self, "timber2"), 6)
		TideProps.box(a, p, Basis(), Vector3(0, 1.75, 0), Vector3(0.32, 0.4, 0.32), TideProps.m(self, "steel"), Vector3(0, 45, 0), 0.05)
		TideProps.box(grn, p, Basis(), Vector3(0, 1.75, 0), Vector3(0.24, 0.32, 0.36), TideProps.m(self, "lamp_warm"), Vector3(0, 45, 0), 0.03)
	TideProps.flush(self, a, "always")
	TideProps.flush(self, ruin, "ruin")
	TideProps.flush(self, grn, "green")
	TideProps.flush(self, fut, "future")
	TideProps.solid_box(_groups["always"], wh, Basis(), Vector3(0, 1.3, 0), Vector3(2.2, 2.6, 2.2))


func _on_deck(p: Vector3) -> bool:
	for d: Vector3 in _decks:
		if Vector2(p.x - d.x, p.z - d.y).length() < d.z + 1.2:
			return true
	return in_keep(p)


## Inside a keep-clear disc round an anchor (plus `pad` m).
func in_keep(p: Vector3, pad: float = 0.0) -> bool:
	for d: Vector3 in _keep:
		if Vector2(p.x - d.x, p.z - d.y).length() < d.z + pad:
			return true
	return false


func _in_flat(p: Vector3, pad: float = 0.0) -> bool:
	for f: Vector3 in _flat:
		if Vector2(p.x - f.x, p.z - f.y).length() < f.z + pad:
			return true
	return false


## The base's standard spots, site-local, for SitePrefab (func anchors() -> {name: [pos, yaw]}):
## rocket_pad (the launch plate, ~5.5 m clear round it), bench, locker, depot (the trash bin),
## bot_bay and door (the way in). All on the flat compacted yard, kept free of props/colliders.
func anchors() -> Dictionary:
	return _anchor_d.duplicate(true)


## Sets an anchor and its keep-clear disc.
func set_anchor(nm: String, p: Vector3, yaw: float, keep_r: float) -> void:
	p.y = 0.0
	_anchor_d[nm] = [p, yaw]
	_keep.append(Vector3(p.x, p.z, keep_r))


## Level ground under the camp's buildings that stand out on the drifts ([x, z, radius]).
const CAMP_FLATS: Array[Vector3] = [Vector3(-12.5, -17.0, 5.6), Vector3(6.0, -17.5, 5.0), Vector3(16.5, 1.5, 5.0),
	Vector3(-18.0, 11.0, 6.0), Vector3(15.0, 13.5, 3.9), Vector3(18.0, 11.0, 3.6), Vector3(-7.5, 17.3, 3.2)]


## The drill camp's yard: the start yard's plan (VerdanceSite.start_yard_plan), so every machine has its
## own ground. The camp stands round it, never on it: about 11 m from the middle is the machines'.
## Every spot is set here, so SiteReach.fix_anchors moves none of them.
func _camp_anchors() -> void:
	var hall: Rect2 = Museum.ground("rime")  # level ground, and no ridge or floe, where the Museum is built later
	_flat.append(Vector3(hall.get_center().x, hall.get_center().y, hall.size.length() * 0.5 + 0.5))
	_flat.append_array(CAMP_FLATS)
	set_anchor("rocket_pad", Vector3(0, 0, -6.5), 0.0, 4.5)
	set_anchor("door", Vector3(0, 0, 9.5), 0.0, 1.5)
	var plan: Dictionary = VerdanceSite.start_yard_plan("rime")
	for nm: String in plan:
		set_anchor(nm, plan[nm][0], plan[nm][1], 3.5 if nm == "pod" else SiteReach.foot(nm) + 0.8)
	var sled: Vector3 = _anchor_d["rocket_pad"][0] + SledPost.PARK
	_keep.append(Vector3(sled.x, sled.z, 2.8))
	_keep.append(Vector3(3.9, 7.4, 2.8))  # the Air Scrubbers (YardSite.scrubber_xf)
