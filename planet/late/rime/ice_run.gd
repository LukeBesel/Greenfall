extends RefCounted
## [late] The Ice Run on Rime: a bobsled run of blue ice, from a start house on a derrick tower 30 m up, through nine
## banked bends and a block of ice, to a long run-out by the yard. Lumi rides it (systems/late/late_ride.gd).
## Origin in the middle of the work, +Z towards the yard; all of it lies within 90 x 70 m.
##   stage 1  the run: tower, lift, trough, trestles, tunnel, sled
##   stage 2  night dress: lamps frozen into the walls, lanterns, flags, a grandstand with guests of ice
## The line is ice_run_path.gd; trough and trestles ice_run_track.gd; tower, lift, sled and landing ice_run_house.gd;
## stage 2 ice_run_fest.gd; what the ride asks for ice_run_root.gd.

const Path := preload("ice_run_path.gd")
const Geo := preload("ice_run_mesh.gd")
const Track := preload("ice_run_track.gd")
const House := preload("ice_run_house.gd")
const Fest := preload("ice_run_fest.gd")
const Root := preload("ice_run_root.gd")
const ICE := preload("ice_run_ice.gdshader")
const LIGHT := preload("ice_run_light.gdshader")
const CLOTH := preload("ice_run_flag.gdshader")
const BLOCK := preload("res://planet/planets/rime/rime_prop_ice.gdshader")


static func _mat(sh: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


static func build(stage: int, opts: Dictionary) -> Node3D:
	stage = clampi(stage, 1, 2)
	var low: bool = opts.get("low", false)
	var root: Root = Root.new()
	root.name = "IceRun"
	root.stage = stage
	root.ice = _mat(ICE)
	root.ice.set_shader_parameter("lit", 1.0 if stage >= 2 else 0.0)
	root.lights = _mat(LIGHT)
	root.block = _mat(BLOCK)
	root.block.set_shader_parameter("snow_top", 0.75)
	root.block.set_shader_parameter("ice_col", Color(0.36, 0.64, 0.86))
	root.block.set_shader_parameter("ice_deep", Color(0.05, 0.24, 0.5))
	var fresh := Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	var old: Node3D = fresh if stage == 1 else root
	Track.trough(old, root.ice, low)
	var frame := Geo.new()
	Track.cradle(frame, low)
	Track.trestles(frame, low)
	House.part(old, frame, "Trestles", KitMat.paint_vc("restored"))
	Track.berg(old, root.block, low)
	Track.bank(old)
	var g := Geo.new()
	var snow := Geo.new()
	var glow := Geo.new()
	House.tower(g, low)
	House.house(g, snow, glow, low)
	House.lift(old, g, glow, root.lights, root)
	House.landing(g, glow)
	House.sled(old, root)
	for q: int in glow.uv.size():
		glow.uv[q] = Vector2(-1000, 0)
	glow.paint = Color(0.45, 0.8, 1.0, 0.5)
	Track.bore_lights(glow)
	House.part(old, g, "Tower", KitMat.paint_vc("restored"))
	House.part(old, snow, "RoofSnow", KitMat.snow())
	House.part(old, glow, "Lights", root.lights, true)
	var drip: ShaderMaterial = root.block.duplicate()
	drip.set_shader_parameter("ice_col", Color(0.66, 0.84, 0.95))
	drip.set_shader_parameter("ice_deep", Color(0.24, 0.5, 0.72))
	_icicles(old, drip, low)
	# The first lamp goes with the sled: over the parked sled it lights the start house, on the way down its rider.
	_lamp(root.sled, root, Vector3(0, 2.5, 1.9), 9.0, 2.0, WARM_L, 0.2)
	_lamp(old, root, Path.frame((Track.BERG.x + Track.BERG.y) * 0.5) * Vector3(0, 2.4, 0), 12.0, 2.4, Color(0.5, 0.8, 1.0), 0.5)
	if not low:
		_lamp(old, root, Vector3(-35.6, 4.2, 20.6), 15.0, 3.0, WARM_L)
	if stage == 2:
		Fest.build(fresh, root, low)
		if not low:
			_lamp(fresh, root, Fest.STAND + Vector3(0, 4.6, 1.6), 11.0, 2.6, WARM_L)
			_lamp(fresh, root, Path.frame(424.0) * Vector3(1.5, 5.0, 0), 17.0, 2.2, WARM_L)
			_lamp(fresh, root, Vector3(-28.0, 4.6, 29.0), 10.0, 2.2, WARM_L)
	_solid(old, stage)
	root.set_meta("console", Vector3(-20.0, 0.0, 37.5))
	root.set_meta("top", Vector3(-40.0, 40.6, 16.5))
	return root


const WARM_L := Color(1.0, 0.66, 0.34)


## `e` its strength at night, `day` the share of that by day.
static func _lamp(parent: Node3D, root: Root, at: Vector3, reach: float, e: float, c: Color, day: float = 0.0) -> void:
	var l := OmniLight3D.new()
	l.name = "Lamp%d" % root.lamps.size()
	l.light_color = c
	l.omni_range = reach
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 140.0
	l.distance_fade_length = 50.0
	l.set_meta("e", e)
	l.set_meta("day", day)
	l.position = at
	parent.add_child(l)
	root.lamps.append(l)


## Icicles under the start deck and along the low side of the bends.
static func _icicles(parent: Node3D, mat: Material, low: bool) -> void:
	var g := Geo.new()
	g.lathe(PackedVector3Array([Vector3(0.0, -1.0, 0), Vector3(0.045, -0.5, 0), Vector3(0.1, 0.02, 0)]), 5, Transform3D.IDENTITY)
	var at: Array[Transform3D] = []
	var put := func(p: Vector3, i: int) -> void:
		var h: float = 0.35 + 0.9 * pow(Track._h(i, 3.0), 2.0)
		at.append(Transform3D(Basis().scaled(Vector3(0.7 + h * 0.6, h, 0.7 + h * 0.6)), p))
	var n: int = 0
	var gap: float = 0.62 if low else 0.33
	var z: float = House.Z0
	while z < House.Z1:
		for x: float in [-House.HX - 0.06, House.HX + 0.06]:
			if x < 0.0 or absf(z - Root.GATE_Z) > 1.5:
				put.call(Vector3(House.C.x + x, House.Y - 0.42, z), n)
			n += 1
		z += gap * (0.7 + 0.6 * Track._h(n, 1.0))
	var x2: float = -House.HX
	while x2 < House.HX:
		put.call(Vector3(House.C.x + x2, House.Y - 0.42, House.Z1 + 0.05), n)
		put.call(Vector3(House.C.x + x2, House.EAVE + 0.1, House.Z0 + 0.72), n + 50)
		n += 1
		x2 += gap * (0.8 + 0.6 * Track._h(n, 2.0))
	var s: float = 14.0
	while s < Track.BANK_FROM - 8.0:
		var f: Transform3D = Path.frame(s)
		if s < Track.BERG.x - 1.0 or s > Track.BERG.y + 1.0:
			var b: float = Path.bank(s)
			put.call(f * Vector3((0.7 if b > 0.0 else -0.7) + 0.5 * (Track._h(n, 5.0) - 0.5), -0.16, 0), n)
		n += 1
		s += (3.0 if low else 1.4) * (0.6 + 0.8 * Track._h(n, 4.0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = g.commit(true)
	mm.instance_count = at.size()
	for i: int in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = "Icicles"
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


# --- what stands solid ----------------------------------------------------------------------------------

## Plain shapes in a mesh that no camera draws (SitePrefab.collision_for makes the collider from it): what can be
## walked into or onto. The ice block and the snow bank are solid as they are. The high trough needs nothing: a ride
## passes through it anyway.
static func _solid(parent: Node3D, stage: int) -> void:
	var k := Geo.new()
	for s: float in Track.BENTS:
		var q: Array[Vector3] = Track.bent(s)
		for i: int in 2:
			var d: Vector3 = (q[i] - q[i + 2]).normalized()
			var l: float = minf(5.0, q[i].distance_to(q[i + 2]))
			k.beam(q[i + 2] - d, q[i + 2] + d * l, 0.7, 0.7)
			k.box(Vector3(1.3, 1.6, 1.3), Transform3D(Basis(), q[i + 2] + Vector3(0, -0.4, 0)))
	# The low stretches of the trough, as a gutter, down to where one can stand beside it.
	var from: float = 300.0
	while Path.frame(from).origin.y > 5.6:
		from += 1.0
	var base: int = k.v.size()
	var n: int = 0
	var s2: float = from
	while s2 <= Path.length() - 0.2:
		var f: Transform3D = Path.frame(s2)
		var b: float = Path.bank(s2)
		var r: Vector3 = Track.outer_rim(s2)
		var hi: float = r.x
		for p: Vector3 in [Vector3(hi, r.y, 0), Vector3(signf(hi) * 0.8, 0.1, 0), Vector3(0, -0.06, 0), Vector3(-signf(hi) * 0.8, 0.1, 0), Vector3(-signf(hi) * 1.5, 0.85, 0)] if b <= 0.0 else [Vector3(-hi, 0.85, 0), Vector3(-signf(hi) * 0.8, 0.1, 0), Vector3(0, -0.06, 0), Vector3(signf(hi) * 0.8, 0.1, 0), Vector3(hi, r.y, 0)]:
			k._vert(f * p, f.basis.y)
		n += 1
		s2 += 1.5
	k.rows(base, 5, n, false)
	k.rows(base, 5, n, true)
	House.solid(k)
	if stage == 2:
		Fest.solid(k)
	var mi := MeshInstance3D.new()
	mi.name = "Solid"
	mi.mesh = k.commit()
	mi.layers = 0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
