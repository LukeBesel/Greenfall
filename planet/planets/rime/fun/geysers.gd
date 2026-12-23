extends "res://planet/planets/rime/fun/piece.gd"
## Warm vents in the ice between the bases: a low mound with a blue, melted rim and a breath of steam.
## Lumi steps on one, it gurgles and lifts him on a column of steam, and sets him down a few metres on, the
## way he was going. They lie in short rows beside the snowcat trail, a flight apart, so a row is a way to
## travel. Here and there one is a poor thing that only manages a "pfff" (until it has had enough), and some
## blow up a boot, a kettle or a duck, which then lies about like any other trash: the scoop takes it.
##
## The flight is Lumi's own motor (SphereMotor): each physics tick it gets the speed the arc asks for, so
## walls, heaps and props stop him as in a hop. Where it sets him down is looked for before he leaves the
## ground (_landing()); with no free place ahead he goes straight up and comes down where he was. The sled, the
## boost, a film and a rocket flight are left alone. Nothing here is saved: the places come from the
## planet's seed, and what the vents threw about is only litter.

const VENT_SHADER := preload("res://planet/planets/rime/fun/vent_ground.gdshader")
const EDGE_M: float = 290.0     # no vent nearer a base than this: yards, chapters' ices and jobs are there
const ROW_EVERY_M: float = 1000.0
const GAP_M: float = 13.5       # from vent to vent in a row: one flight and two steps
const SHORT_M: float = 2.0      # a flight to the next vent ends this far before it
const SEE_M: float = 70.0
const STEP_M: float = 0.85      # this near the mouth he is on it
const FREE_M: float = 1.9       # and this far off it is ready for him again
const NEAR_M: float = 3.4       # it stirs
const FAST: float = 7.5         # faster than this over the ground (boost) he is past it already
const RISE_S: float = 1.1
const HANG_S: float = 0.15
const SINK_S: float = 1.45
const PFFF_PATIENCE: int = 4    # a poor vent's tries before it lifts him after all
const TOY_KEEP: int = 3
const FALL: float = 9.0         # what the toys fall with (they are light)

## [the junk's kind, its size in litres, how high its middle lies, its size in the world]
const TOYS: Dictionary = {
	"boot": ["rubber", 0.4, 0.16, 1.2],
	"duck": ["rubber", 0.2, 0.14, 1.0],
	"kettle": ["metal", 0.4, 0.13, 1.5],
}

## Each: {"dir": Vector3, "up": metres it lifts, "poor": bool, "toys": bool, "row": int}. By row, along the trail.
var vents: Array[Dictionary] = []
var toys: Dictionary = {}       # number -> {"kind", "node", "vel", "spin", "bounces", "rest"}
var ride: Dictionary = {}       # the flight he is on: {"vent", "t", "from", "way", "far", "up"}; {} on the ground

var _placed: bool = false
var _edge: int = 0               # the pipeline's runs looked at so far
var _row_n: int = 0
var _near: Dictionary = {}      # vent number -> its node, standing now
var _steam: Dictionary = {}     # vent number -> its breath
var _busy: int = -1             # he has not stepped off this one yet
var _hold: float = 0.0          # the moment between the step and the lift
var _stirred: int = -1
var _blubs: int = 0
var _blub_s: float = 0.0
var _tries: Dictionary = {}     # a poor vent's tries
var _toy_s: float = 14.0
var _toy_n: int = 0
var _column: CPUParticles3D
var _rng := RandomNumberGenerator.new()


func _wake() -> void:
	_rng.randomize()


func _exit_tree() -> void:
	ride = {}


# --- Where they are -------------------------------------------------------------------------------

func _tend() -> void:
	if land == null or not bool(land.get("_planned")):
		return
	if not _placed:
		_place_some()
		return
	var here: Vector3 = lumi().global_position
	for i: int in vents.size():
		var far: float = (vents[i]["dir"] as Vector3 * terrain.R).distance_to(here)
		if _near.has(i):
			if far > SEE_M + 8.0:
				(_near[i] as Node).queue_free()
				_near.erase(i)
				_steam.erase(i)
		elif far < SEE_M:
			_stand(i)
			break  # one a look
	for n: int in toys.keys():
		if (toys[n]["node"] as Node3D).global_position.distance_to(here) > SEE_M:
			_drop_toy(n)
	if _near.is_empty() and _column != null and ride.is_empty():
		_column.queue_free()
		_column = null


## Rows beside the trail, the same for the same planet: one run of the pipeline a look, so nobody notices.
func _place_some() -> void:
	var edges: Array = land.get("_edges")
	if _edge >= edges.size():
		_placed = true
		_clear_ground()
		return
	var e: Dictionary = edges[_edge]
	_edge += 1
	var ln: float = e["len"]
	var from_m: float = minf(EDGE_M, ln * 0.36)
	var room: float = ln - from_m * 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(land.get("seed_value")), int(e["a"]), int(e["b"]), 4021])
	var n: int = maxi(1, int(room / ROW_EVERY_M))
	for k: int in n:
		for turn: int in 14:
			var s: float = from_m + room * (k + rng.randf()) / n
			var lat: float = (22.0 + rng.randf_range(-1.5, 3.0)) if turn % 3 != 2 else -13.0
			var got: Array[Dictionary] = _row(e, s, lat, rng.randi_range(3, 4), rng, _row_n)
			if got.size() >= 2:
				vents.append_array(got)
				_row_n += 1
				break


## All of them at once (tests, the picture stage, --rime-fun).
func place_all() -> void:
	while not _placed:
		_place_some()


func _row(e: Dictionary, s: float, lat: float, n: int, rng: RandomNumberGenerator, row: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: int in n:
		var dir: Vector3 = land.call("_dir", e, s + (k - (n - 1) * 0.5) * GAP_M, lat + rng.randf_range(-1.3, 1.3))
		if not _good_ground(dir):
			if out.is_empty():
				continue
			break
		out.append({"dir": dir, "up": rng.randf_range(4.2, 6.8), "poor": false, "toys": rng.randf() < 0.45, "row": row})
	if out.size() >= 3 and row % 3 == 1:  # never the first: he learns from a good one what it should have been
		out[1]["poor"] = true
		out[1]["toys"] = false
	return out


func _good_ground(dir: Vector3) -> bool:
	var f: Basis = SphereGrid.frame(dir)
	var mid: Vector3 = terrain.ground(dir)
	for h: Vector3 in hubs:
		if h.angle_to(dir) * terrain.R < 170.0:
			return false
	for ring: float in [0.0, 1.8, 7.0, 13.0]:
		for k: int in (1 if ring == 0.0 else 8):
			var d: Vector3 = (dir + (f.x * cos(k * TAU / 8.0) + f.z * sin(k * TAU / 8.0)) * ring / terrain.R).normalized()
			var c: int = grid.cell_at(d)
			if cells.state[c] == 5 or cells.has_flag(c, SphereCells.F_SITE) or cells.has_flag(c, SphereCells.F_HUB):
				return false
			var step: float = absf((terrain.ground(d) - mid).dot(dir))
			if step > (0.22 if ring < 2.0 else 0.3 + ring * 0.14):
				return false
	for at: Array in land.call("entries_near", dir, 14.0):
		if int(at[0]) > 10 and (at[1] as Transform3D).origin.distance_to(mid) < 10.0:
			var scattered: bool = int(at[0]) >= 18 and not bool(land.call("line_near", (at[1] as Transform3D).origin.normalized(), 1.0))
			if not scattered:  # what a crew left by the trail stays; the open ice makes way (clear_disc)
				return false
	return true


## The ground round each vent is kept free of trash and of the open ice's own spires.
func _clear_ground() -> void:
	var items: Array = []
	for v: Dictionary in vents:
		var dir: Vector3 = v["dir"]
		var f: Basis = SphereGrid.frame(dir)
		land.call("clear_disc", dir, 8.0)
		for k: int in 2:  # a square and the same turned: near enough a disc
			items.append([Transform3D(f.rotated(dir, k * PI * 0.25), terrain.ground(dir)), Rect2(-3.3, -3.3, 6.6, 6.6)])
	if keep_out == null or items.is_empty():
		return
	keep_out.add_world("rimevents", items, true)
	# Trash laid before this (the ground round him while the game loads) moves off.
	var globe: OrbitPlanet = _globe()
	if globe == null or globe.field == null:
		return
	var sites: OrbitSites = OrbitSites.of(world)
	for v: Dictionary in vents:
		var at: Vector3 = terrain.ground(v["dir"])
		if at.distance_to(lumi().global_position) > 320.0:
			continue
		for c: int in globe.field.clear_piles_near(at, 3.8):
			globe.junk_view.piles_changed(c)
		if sites != null:
			sites.sweep_ground(at, 4.5)


func _globe() -> OrbitPlanet:
	var orbit: Object = world.get("orbit") as Object
	return orbit.get("globe") as OrbitPlanet if orbit != null else null


# --- What they look like --------------------------------------------------------------------------

static var _mound: ArrayMesh
static var _mound_mat: ShaderMaterial
static var _haze_mat: StandardMaterial3D


## The mound, 1.9 m from the mouth to the foot and lower than Lumi floats, so nothing trips.
static func mound() -> ArrayMesh:
	if _mound != null:
		return _mound
	const SIDES := 30
	# metres out, metres up, how far along (UV.x)
	const LINE: Array = [[0.0, 0.035, 0.0], [0.2, 0.04, 0.08], [0.29, 0.07, 0.2], [0.35, 0.14, 0.28], [0.44, 0.19, 0.36], [0.6, 0.17, 0.46], [0.85, 0.11, 0.6], [1.25, 0.05, 0.78], [1.9, 0.012, 1.0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var at := func(ring: int, k: int) -> void:
		var a: float = TAU * (k % SIDES) / SIDES  # the last column is the first one, or a seam shows
		var l: Array = LINE[ring]
		var lump: float = sin(a * 3.0 + 0.6) * 0.09 + sin(a * 5.0 + 2.1) * 0.06
		var r: float = float(l[0]) * (1.0 + lump * (0.7 if ring < 4 else 1.3))
		st.set_uv(Vector2(l[2], 0.0))
		st.add_vertex(Vector3(cos(a) * r, float(l[1]) * (1.0 + lump * 2.2) if ring > 1 else float(l[1]), sin(a) * r))
	for ring: int in LINE.size() - 1:
		for k: int in SIDES:
			for q: Vector2i in [Vector2i(ring, k), Vector2i(ring + 1, k + 1), Vector2i(ring, k + 1), Vector2i(ring, k), Vector2i(ring + 1, k), Vector2i(ring + 1, k + 1)]:
				at.call(q.x, q.y)
	st.index()
	st.generate_normals()
	_mound = st.commit()
	_mound_mat = ShaderMaterial.new()
	_mound_mat.shader = VENT_SHADER
	_mound_mat.set_shader_parameter("snow_tex", AssetLib.tex("snow_02", "diff"))
	return _mound


static func haze() -> StandardMaterial3D:
	if _haze_mat != null:
		return _haze_mat
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.32), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = t
	_haze_mat = m
	return m


func _stand(i: int) -> void:
	var v: Dictionary = vents[i]
	var dir: Vector3 = v["dir"]
	var n: Vector3 = terrain.ground_normal(dir)
	var f: Basis = SphereGrid.frame(n).rotated(n, float(i) * 2.399)
	var node := Node3D.new()
	node.name = "Vent%d" % i
	add_child(node)
	node.global_transform = Transform3D(f, terrain.ground(dir) + n * 0.02)
	var mi := MeshInstance3D.new()
	mi.mesh = mound()
	mi.material_override = _mound_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if bool(v["poor"]):  # small, and it leans
		mi.scale = Vector3(0.55, 1.15, 0.5)
		mi.rotation = Vector3(0.09, 0.0, 0.05)
	node.add_child(mi)
	var st: CPUParticles3D = _puffs(5 if bool(v["poor"]) else 12, 2.6)
	st.initial_velocity_min = 0.35
	st.initial_velocity_max = 0.7
	st.spread = 9.0
	st.scale_amount_min = 0.4 if bool(v["poor"]) else 0.9
	st.scale_amount_max = 0.6 if bool(v["poor"]) else 1.8
	st.color = Color(0.88, 0.94, 1.0, 0.46)
	st.preprocess = 2.0
	node.add_child(st)
	st.position.y = 0.05
	st.emitting = true
	_near[i] = node
	_steam[i] = st
	if bool(v["toys"]):
		AssetLib.fetch_model("rubber_boots")
		AssetLib.fetch_model("rubber_duck_toy")


func _puffs(amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(4, int(amount * Settings.particle_scale()))
	p.lifetime = life
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.direction = Vector3.UP
	p.gravity = Vector3(0.1, 0.12, 0.04)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.material = haze()
	p.mesh = q
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	p.emitting = false
	return p


## The column that carries him: one for all vents, it stands where it is needed.
func _blow(i: int, high: float) -> void:
	if _column == null:
		_column = _puffs(34, 0.95)
		_column.name = "Column"
		_column.spread = 5.0
		_column.damping_min = 1.2
		_column.damping_max = 2.4
		_column.scale_amount_min = 0.9
		_column.scale_amount_max = 1.7
		_column.color = Color(0.9, 0.95, 1.0, 0.55)
		add_child(_column)
	_column.global_transform = (_near[i] as Node3D).global_transform
	_column.initial_velocity_min = high * 1.05
	_column.initial_velocity_max = high * 1.45
	_column.restart()
	_column.emitting = true


# --- Stepping on one ------------------------------------------------------------------------------

func _motor() -> SphereMotor:
	var p: Patch = lumi() as Patch
	return p.sphere_motor if p != null else null


## Whether he may be lifted now: on foot, awake, nothing else has him.
func _may_lift() -> bool:
	var p: Patch = lumi() as Patch
	if p == null or p.sphere_motor == null or p.cine_hold or not p.can_process() or p.has_meta("aboard"):
		return false
	var sled: HoverSled = p.get_node_or_null("HoverSled") as HoverSled
	return (sled == null or not sled.mounted) and is_equal_approx(p.sphere_motor.speed_mult, 1.0)


## A film, a flight or a screen has him. (quiet() also counts a story chapter's step on the card, which can
## stand there for a whole walk: a vent that steams has to work.)
func _taken() -> bool:
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null and sites.hop != null and sites.hop.flying:
		return true
	return StoryScene.busy(world) or Loader.active or (world.has_method("any_modal_open") and bool(world.call("any_modal_open")))


func _physics_process(delta: float) -> void:
	if not ready_ or (_near.is_empty() and ride.is_empty()):
		return
	if not ride.is_empty():
		_fly(delta)
		return
	if not _may_lift():
		_hold = 0.0
		return
	var m: SphereMotor = _motor()
	var here: Vector3 = lumi().global_position
	var on: int = -1
	var best: float = NEAR_M
	for i: int in _near:
		var off: float = _flat(here - (_near[i] as Node3D).global_position, here)
		if off < best:
			best = off
			on = i
	if _busy >= 0 and (on != _busy or best > FREE_M):
		_busy = -1
	_stir(on, delta)
	if on < 0 or on == _busy or best > STEP_M or not m.grounded or m.altitude > 0.9 or m.hv.length() > FAST or _taken():
		_hold = 0.0
		return
	_hold += delta
	if _hold > 0.1:
		_hold = 0.0
		step_on(on)


static func _flat(v: Vector3, at: Vector3) -> float:
	var u: Vector3 = at.normalized()
	return (v - u * v.dot(u)).length()


## It hears him coming: the breath quickens and it goes blub, blub.
func _stir(i: int, delta: float) -> void:
	if i != _stirred:
		if _steam.has(_stirred):
			(_steam[_stirred] as CPUParticles3D).speed_scale = 1.0
		_stirred = i
		_blubs = 3 if i >= 0 and i != _busy else 0
		_blub_s = 0.0
		if _steam.has(i):
			(_steam[i] as CPUParticles3D).speed_scale = 1.8
	if _blubs <= 0:
		return
	_blub_s -= delta
	if _blub_s <= 0.0:
		_blubs -= 1
		_blub_s = _rng.randf_range(0.13, 0.24)
		sound("ri_vent_gurgle", "pop", _rng.randf_range(0.42, 0.6), -12.0)


func step_on(i: int) -> void:
	var v: Dictionary = vents[i]
	var m: SphereMotor = _motor()
	_busy = i
	var high: float = v["up"]
	if bool(v["poor"]):
		_tries[i] = int(_tries.get(i, 0)) + 1
		if int(_tries[i]) % PFFF_PATIENCE != 0:
			_pfff(i)
			return
		high = 7.0  # it had been saving up
	var here: Vector3 = lumi().global_position
	var u: Vector3 = here.normalized()
	var way: Vector3 = m.hv if m.hv.length() > 0.6 else (lumi() as Patch).forward()
	way = (way - u * way.dot(u)).normalized()
	var to: Vector3 = _landing(i, here, way)
	var flat: Vector3 = to - here
	flat -= u * flat.dot(u)
	ride = {"vent": i, "t": 0.0, "from": here, "way": flat.normalized() if flat.length() > 0.1 else way, "far": flat.length(), "up": high}
	_blow(i, high)
	(lumi() as Patch).model.hop(0.7)
	(lumi() as Patch).rumble(0.12, 0.1, 0.25)
	sound("ri_vent_lift", "steam", 0.72, -9.0)
	if bool(v["toys"]) and toys.size() < TOY_KEEP and _rng.randf() < 0.3:
		throw_toy(i)


func _pfff(i: int) -> void:
	var at: Vector3 = (_near[i] as Node3D).global_position
	Vfx.burst("steam", at + at.normalized() * 0.1, Color(0.86, 0.93, 1.0, 0.4), 0.35)
	sound("ri_vent_pfff", "steam", 1.9, -15.0)
	var m: SphereMotor = _motor()
	m.vv = 1.1  # his feet notice
	m.grounded = false


## Where the flight ends: just short of the next vent when one lies his way, else the first free place ahead,
## a little to the side or nearer; else where he stands.
func _landing(i: int, here: Vector3, way: Vector3) -> Vector3:
	var u: Vector3 = here.normalized()
	var best: float = cos(deg_to_rad(42.0))
	var next := Vector3.INF
	for k: int in _near:
		if k == i:
			continue
		var d: Vector3 = (_near[k] as Node3D).global_position - here
		d -= u * d.dot(u)
		if d.length() < 6.0 or d.length() > 18.0 or d.normalized().dot(way) < best:
			continue
		best = d.normalized().dot(way)
		next = here + d.normalized() * (d.length() - SHORT_M)
	if next != Vector3.INF and _way_free(here, next):  # (the ground before a vent is kept free)
		return next
	for bare_: bool in [true, false]:  # bare ground first; else between the loose bits, as anywhere he walks
		for far: float in [11.0, 8.5, 6.0, 4.5]:
			for turn: float in [0.0, 0.3, -0.3, 0.65, -0.65, 1.05, -1.05]:
				var to: Vector3 = here + way.rotated(u, turn) * far
				if (not bare_ or not _touches(ground(to) + u * 0.66, 0.55)) and _way_free(here, to):
					return to
	return here


var _probe: PhysicsShapeQueryParameters3D


## Free to land on, and nothing solid in the air on the way there.
func _way_free(from: Vector3, to: Vector3) -> bool:
	if not free_ground(to):
		return false
	for k: float in [0.2, 0.4, 0.6, 0.8]:
		var p: Vector3 = from.lerp(to, k)
		if _wet_or_built(p):
			return false
		# Over a heap he may fly; a wall or a post stops his motor however high he is (wall_from_above).
		if _touches(ground(p) + p.normalized() * (1.0 + 4.0 * sin(k * PI)), 0.7) or _touches(ground(p) + p.normalized() * 1.1, 0.7, PhysLayers.SOLID):
			return false
	return true


func _wet_or_built(p: Vector3) -> bool:
	var d: Vector3 = p.normalized()
	var c: int = grid.cell_at_exact(d)
	return c < 0 or cells.state[c] == 5 or cells.has_flag(c, SphereCells.F_SITE) or (keep_out != null and keep_out.in_building(d))


func free_ground(p: Vector3) -> bool:
	var u: Vector3 = up_at(p)
	var f: Basis = SphereGrid.frame(u)
	var mid: Vector3 = ground(p)
	for k: int in 7:
		var q: Vector3 = mid if k == 0 else mid + (f.x * cos(k * TAU / 6.0) + f.z * sin(k * TAU / 6.0)) * 1.4
		if _wet_or_built(q) or absf((ground(q) - mid).dot(u)) > 0.7:
			return false
	var globe: OrbitPlanet = _globe()
	if globe != null and globe.field != null:  # a heap, also one whose colliders are not up yet
		for c: int in grid.cells_around(grid.cell_at(u), 1):
			for shape: Vector4 in globe.field.hex_piles[c]:
				if globe.field.pile_transform(c, shape).origin.distance_to(mid) < shape.z + 1.0:
					return false
	return not _touches(mid + u * 1.2, 0.8)


func _touches(p: Vector3, r: float, mask: int = PhysLayers.SOLID | PhysLayers.MOUND | PhysLayers.ROBOT | PhysLayers.CUBE) -> bool:
	if _probe == null:
		_probe = PhysicsShapeQueryParameters3D.new()
		_probe.shape = SphereShape3D.new()
	_probe.collision_mask = mask
	(_probe.shape as SphereShape3D).radius = r
	_probe.transform = Transform3D(Basis.IDENTITY, p)
	return not get_world_3d().direct_space_state.intersect_shape(_probe, 1).is_empty()


## How high the arc is at t seconds, and how far along (0..1).
static func arc(t: float, high: float) -> Vector2:
	var y: float
	if t < RISE_S:
		y = high * smoothstep(0.0, 1.0, 0.12 + 0.88 * t / RISE_S) - high * smoothstep(0.0, 1.0, 0.12) * (1.0 - t / RISE_S)
	elif t < RISE_S + HANG_S:
		y = high
	else:
		y = high * (1.0 - smoothstep(0.0, 1.0, (t - RISE_S - HANG_S) / SINK_S))
	var all: float = RISE_S + HANG_S + SINK_S
	return Vector2(y, smoothstep(0.0, 1.0, lerpf(t / all, clampf((t - 0.15) / (all - 0.3), 0.0, 1.0), 0.6)))


func _fly(delta: float) -> void:
	var m: SphereMotor = _motor()
	if m == null or not _may_lift() or _taken():
		_end_ride()
		return
	var here: Vector3 = lumi().global_position
	var u: Vector3 = here.normalized()
	var from: Vector3 = ride["from"]
	var t: float = float(ride["t"]) + delta
	ride["t"] = t
	var all: float = RISE_S + HANG_S + SINK_S
	if t > 0.3 and m.grounded or t > all + 0.35 or here.distance_to(from) > 24.0:
		_end_ride()
		return
	if _column != null and _column.emitting and t > RISE_S * 0.8:
		_column.emitting = false
	var want: Vector2 = arc(minf(t + delta, all), ride["up"])
	var high: float = m.surface.altitude(here) - m.ride_height
	# The speed the arc asks for, and what the pull will take from it this tick.
	m.vv = clampf((want.x - high) / maxf(delta, 0.004) * 0.35 + (want.x - arc(minf(t, all), ride["up"]).x) / delta * 0.65, -8.0, 10.0)
	m.vv += (m.gravity_up if m.vv > 0.0 else m.gravity_down) * delta
	if t > all - 0.05:  # the last hand's width; and on a bit of trash his motor only stands once it has pushed down
		m.vv = -1.2 if t < all + 0.1 else -2.6
	m.grounded = false
	m.hopping = false
	var gone: Vector3 = here - from
	gone -= u * gone.dot(u)
	var way: Vector3 = ride["way"]
	way = (way - u * way.dot(u)).normalized()
	var to_go: Vector3 = way * (float(ride["far"]) * want.y) - gone
	m.hv = (to_go * 6.0 + way * float(ride["far"]) * (want.y - arc(minf(t, all), ride["up"]).y) / delta).limit_length(9.0)


func _end_ride() -> void:
	var landed: bool = _motor() != null and _motor().grounded
	ride = {}
	if _column != null:
		_column.emitting = false
	if landed:
		var at: Vector3 = lumi().global_position
		(lumi() as Patch).model.land(0.3)
		Vfx.burst("puff", at, Color(0.92, 0.96, 1.0, 0.5), 0.9)
		sound("ri_vent_land", "land", 1.1, -17.0)
	elif _motor() != null:
		(lumi() as Patch).model.air = false


# --- What they blow up ----------------------------------------------------------------------------

func _live(delta: float) -> void:
	if _near.is_empty() and toys.is_empty():
		return
	_toy_s -= delta
	if _toy_s <= 0.0:
		_toy_s = _rng.randf_range(35.0, 80.0)
		if ride.is_empty() and toys.size() < TOY_KEEP and not quiet():
			for i: int in _near:
				var m: float = (_near[i] as Node3D).global_position.distance_to(lumi().global_position)
				if bool(vents[i]["toys"]) and m > 4.0 and m < 32.0:
					var at: Vector3 = (_near[i] as Node3D).global_position
					Vfx.burst("steam", at + at.normalized() * 0.2, Color(0.88, 0.94, 1.0, 0.45), 0.8)
					throw_toy(i)
					break
	for n: int in toys:
		_toy_moves(toys[n], delta)


## Up it comes, over it goes, and there it lies.
func throw_toy(i: int, kind: String = "") -> bool:
	var from: Vector3 = (_near[i] as Node3D).global_position
	var u: Vector3 = up_at(from)
	var side: Vector3 = SphereGrid.frame(u).x.rotated(u, _rng.randf() * TAU)
	var ok: bool = false
	for turn: int in 6:
		if free_ground(from + side * 3.0):
			ok = true
			break
		side = side.rotated(u, TAU / 6.0)
	if not ok:
		return false
	if kind == "":
		kind = (TOYS.keys() as Array)[_toy_n % TOYS.size()]
	_toy_n += 1
	var node := MeshInstance3D.new()
	node.name = "Toy_%s%d" % [kind, _toy_n]
	node.mesh = toy_mesh(kind)
	node.scale = Vector3.ONE * float(TOYS[kind][3])
	add_child(node)
	node.global_position = from + u * 0.2
	toys[_toy_n] = {"kind": kind, "node": node, "vel": u * _rng.randf_range(6.0, 7.2) + side * _rng.randf_range(1.5, 1.9), "bounces": 0, "rest": false,
		"spin": (side.cross(u) + u * _rng.randf_range(-0.6, 0.6)).normalized() * _rng.randf_range(5.0, 8.0), "yaw": _rng.randf() * TAU}
	if not is_in_group("local_salvage"):
		add_to_group("local_salvage")  # the scoop looks here (player/patch.gd)
	sound("ri_vent_spit", "pop", 0.8, -8.0)
	return true


func _toy_moves(t: Dictionary, delta: float) -> void:
	var node: Node3D = t["node"]
	var p: Vector3 = node.global_position
	var u: Vector3 = p.normalized()
	if bool(t["rest"]):
		# Lumi bumps it: it hops away from him.
		var off: Vector3 = p - lumi().global_position
		if off.length_squared() < 0.36 and _motor() != null and _motor().hv.length() > 0.8:
			off -= u * off.dot(u)
			t["vel"] = off.normalized() * 1.6 + _motor().hv * 0.4 + u * 2.2
			t["spin"] = off.normalized().cross(u) * -5.0
			t["rest"] = false
			t["bounces"] = 1
			_toy_says(t)
		return
	var vel: Vector3 = t["vel"]
	vel -= u * FALL * delta
	p += vel * delta
	var spin: Vector3 = t["spin"]
	node.global_basis = Basis(spin.normalized(), spin.length() * delta) * node.global_basis
	var floor_: Vector3 = ground(p)
	var low: float = (p - floor_).dot(u)
	if low < 0.0 and vel.dot(u) < 0.0:
		p = floor_
		t["bounces"] = int(t["bounces"]) + 1
		var flat: Vector3 = (vel - u * vel.dot(u)) * 0.5
		if int(t["bounces"]) >= 3:
			t["rest"] = true
			var lie: Vector3 = terrain.ground_normal(p.normalized())
			var b: Basis = SphereGrid.frame(lie).rotated(lie, float(t["yaw"]))
			if str(t["kind"]) != "duck":  # a duck sits; the rest lies where it fell
				b = b * Basis(Vector3.RIGHT, 1.35)
			node.global_basis = b.scaled_local(Vector3.ONE * float(TOYS[t["kind"]][3]))
			p += lie * (0.05 if str(t["kind"]) != "duck" else -0.02)
		else:
			vel = flat - u * vel.dot(u) * 0.36
			t["spin"] = spin * 0.5
			_toy_says(t)
			Vfx.burst("puff", p, Color(0.92, 0.96, 1.0, 0.4), 0.4)
	t["vel"] = vel
	node.global_position = p


func _toy_says(t: Dictionary) -> void:
	match str(t["kind"]):
		"duck": sound("ri_duck", "rubber_duck", 1.0, -12.0)
		"kettle": sound("ri_kettle", "clink", 0.7, -10.0)
		_: sound("ri_boot", "thud", 1.5, -16.0)


static var _toy_meshes: Dictionary = {}


static func toy_mesh(kind: String) -> Mesh:
	if not _toy_meshes.has(kind):
		match kind:
			"boot": _toy_meshes[kind] = AssetLib.model_part("rubber_boots", "rubber_boots_l")
			"duck": _toy_meshes[kind] = AssetLib.model_mesh_lite("rubber_duck_toy", 1500)
			"kettle":  # the one from the old campsite (story/egg_props.gd campfire())
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.append_from(ProcMesh.sphere(0.12, 16, 9), 0, ProcMesh.xf(Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 0.85, 1.05)))
				st.append_from(ProcMesh.cyl(0.015, 0.03, 0.12, 8), 0, ProcMesh.xf(Vector3(0.12, 0.14, 0), Vector3(0, 0, -55)))
				st.append_from(ProcMesh.torus(0.07, 0.085, 14, 5), 0, ProcMesh.xf(Vector3(0, 0.22, 0), Vector3(90, 0, 0)))
				st.append_from(ProcMesh.cyl(0.02, 0.02, 0.03, 8), 0, ProcMesh.xf(Vector3(0, 0.21, 0)))
				var enamel := StandardMaterial3D.new()  # red enamel: steel lay in the snow like a black stone
				enamel.albedo_color = Color(0.6, 0.13, 0.1)
				enamel.roughness = 0.35
				st.set_material(enamel)
				_toy_meshes[kind] = st.commit()
	return _toy_meshes[kind]


func _drop_toy(n: int) -> void:
	(toys[n]["node"] as Node).queue_free()
	toys.erase(n)
	if toys.is_empty() and is_in_group("local_salvage"):
		remove_from_group("local_salvage")


# What player/patch.gd asks of loose salvage outside the field (as planet/sites/quay_salvage.gd).

func has_piece(n: int) -> bool:
	return toys.has(n)


func scoop_target(mouth: Vector3, direction: Vector3, reach: float, width: float) -> int:
	var best: int = -1
	var best_m: float = reach + 0.3
	for n: int in toys:
		if not bool(toys[n]["rest"]):
			continue
		var d: Vector3 = piece_transform(n).origin - mouth
		var u: Vector3 = up_at(mouth)
		d -= u * d.dot(u)
		var ahead: float = d.dot(direction)
		if ahead > -0.3 and (d - direction * ahead).length() < width * 0.5 + 0.2 and d.length() < best_m:
			best_m = d.length()
			best = n
	return best


func piece_transform(n: int) -> Transform3D:
	return (toys[n]["node"] as Node3D).global_transform


func piece_mesh(n: int) -> Mesh:
	return (toys[n]["node"] as MeshInstance3D).mesh


func nearest_on_deck(_at: Vector3) -> Variant:
	return null


func take_near(mouth: Vector3, direction: Vector3, reach: float, width: float) -> Dictionary:
	var n: int = scoop_target(mouth, direction, reach, width)
	if n < 0:
		return {}
	var kind: Array = TOYS[toys[n]["kind"]]
	var out: Dictionary = {"type": kind[0], "volume": kind[1], "mesh": piece_mesh(n), "xf": piece_transform(n), "on_arrival": Callable()}
	_toy_says(toys[n])
	_drop_toy(n)
	return out


# --- Dev ------------------------------------------------------------------------------------------

## Puts Lumi before the nearest row, facing along it. --rime-vent=N another row; --rime-vent-go: he is lifted.
func dev_show() -> void:
	place_all()
	print("[rime-fun] %d vents in %d rows, %d poor" % [vents.size(), int(vents.back()["row"]) + 1 if not vents.is_empty() else 0, vents.filter(func(v: Dictionary) -> bool: return v["poor"]).size()])
	if vents.is_empty():
		return
	var row: int = int(DevHooks.get_f("rime-vent", 0.0))
	var got: Array = vents.filter(func(v: Dictionary) -> bool: return int(v["row"]) == row)
	var a: Vector3 = terrain.ground(got[0]["dir"])
	var way: Vector3 = (terrain.ground(got[1]["dir"]) - a).normalized()
	dev_put(self, a - way * 4.2, way)
	if DevHooks.has("rime-vent-go"):
		await get_tree().create_timer(8.0).timeout
		if _near.has(vents.find(got[0])):
			dev_put(self, a - way * 0.1, way)
			throw_toy(vents.find(got[0]), "duck")


## Lumi and the view to a place on the globe (as orbit_sites.gd --hinter-goto).
static func dev_put(piece: Node3D, at: Vector3, way: Vector3) -> void:
	var p: Patch = piece.call("lumi") as Patch
	if p == null:
		return
	p.place_on_sphere(piece.call("ground", at), way)
	var orbit: Object = (piece.get("world") as Node).get("orbit") as Object
	var cam: Node = orbit.get("cam") as Node if orbit != null else null
	if cam != null and cam.has_method("reset_frame"):
		cam.call("reset_frame", way)
		cam.call("snap")
