class_name AnvilHeat
extends RefCounted
## [anvil-heat] What molten slag does to the yard round it, at the three bases that have it (The Pour,
## Slagback Quarry, Blackglass Cut):
##   hot      warm light on its banks (nothing else lights a ruined yard at night), embers going up, and at
##            The Pour, whose furnace is the last one still running, dark smoke over the chimney
##   cooling  all of that fades with the heat (the crust itself: anvil_lava.gdshader); once it has shut,
##            grass and small flowers come back along the banks
## Everything follows from the slag's `heat`, and that from the base's stage and restoration, so a loaded
## save builds the same. Only on the globe (opts "hub"): the finish film lights and smokes its own set.
## Nothing here runs per frame: the lights follow the sun with the yard's own (YardArt.night_light), embers
## and smoke move in their shaders.

const LIGHT_COL := Color(1.0, 0.47, 0.2)
const LIGHT_E: float = 5.0
const LIGHT_M: float = 12.0
const LIGHT_UP: float = 2.4
const LIGHTS: Array[int] = [2, 3, 3, 3]          # by quality, Low first
## The Light renderer lets eight lamps shine on one mesh, and the yard's ground is one mesh: six for the
## site with its slag, two left for the player's machines and Lumi.
const SITE_LAMPS: int = 6
const EMBERS: Array[int] = [14, 26, 40, 52]
const TUFTS: Array[int] = [120, 220, 320, 400]   # for 100 m of bank
const CHIMNEY := Vector3(-6.0, 36.6, -18.0)      # the mouth of The Pour's furnace chimney (AnvilKit.furnace)
const SMOKE_H: float = 150.0                     # it has thinned away at two fifths of this
const CELL_M: float = 0.5
const YARD_M: float = 13.5                       # the ground the player builds on stays free
## The Pour's paving at the tap and its furnace's foot (AnvilSites._lava_forge): nothing grows through them.
const PAVED := Rect2(-18.0, -10.0, 24.0, 12.0)
const PLINTH_M: float = 9.6


## One run or pool of slag, in the site's frame.
class Flow:
	extends RefCounted
	var mi: MeshInstance3D
	var heat: float = 0.0
	var pool: bool = false
	var pts := PackedVector3Array()  # along the middle of a run; a pool's centre
	var half := Vector2.ZERO         # a run's half width (x); a pool's half axes
	var bank: float = 1.3            # m from its edge to where something can grow (past the slag stones)

	func length() -> float:
		if pool:
			return PI * (half.x + half.y)
		var out: float = 0.0
		for k: int in range(1, pts.size()):
			out += pts[k].distance_to(pts[k - 1])
		return out * 2.0

	## A spot on it: t = 0..1 along a run or round a pool, out = m beyond its edge (left or right of a run).
	func at(t: float, out: float, left: bool = false) -> Vector3:
		if pool:
			var a: float = TAU * t
			return pts[0] + Vector3(cos(a) * (half.x + out), 0.0, sin(a) * (half.y + out))
		var f: float = clampf(t, 0.0, 1.0) * (pts.size() - 1)
		var k: int = mini(int(f), pts.size() - 2)
		var way: Vector3 = (pts[k + 1] - pts[k]).normalized()
		var side := Vector3(-way.z, 0.0, way.x) * (half.x + out) * (-1.0 if left else 1.0)
		return pts[k].lerp(pts[k + 1], f - k) + side


## The slag of a built site. AnvilSites.lava_channel leaves its line on the node.
static func flows(root: Node3D) -> Array[Flow]:
	var out: Array[Flow] = []
	for nm: String in ["LavaChannel", "LavaPool", "SlagPool"]:
		var mi: MeshInstance3D = root.get_node_or_null(nm) as MeshInstance3D
		if mi == null or not mi.material_override is ShaderMaterial:
			continue
		var f := Flow.new()
		f.mi = mi
		f.heat = float((mi.material_override as ShaderMaterial).get_shader_parameter("heat"))
		if mi.has_meta("line"):
			f.pts = mi.get_meta("line")
			f.half = Vector2(float(mi.get_meta("width")) * 0.5, 0.0)
		else:
			var box: AABB = mi.mesh.get_aabb()
			f.pool = true
			f.pts.append(mi.position)
			f.half = Vector2(box.size.x, box.size.z) * 0.5
			if nm == "SlagPool":
				f.bank = 0.4  # no stones round this one
		out.append(f)
	return out


## The half-metre squares that lie on slag, for on_slag().
static func cells(root: Node3D) -> Dictionary:
	var out: Dictionary = {}
	for f: Flow in flows(root):
		var r: Vector2 = f.half + Vector2.ONE * 0.4 if f.pool else Vector2.ONE * (f.half.x * 1.3 + 0.3)
		for k: int in f.pts.size():
			var mids: Array[Vector3] = [f.pts[k]]
			if k > 0:
				mids.append(f.pts[k].lerp(f.pts[k - 1], 0.5))
			for m: Vector3 in mids:
				for i: int in range(floori((m.x - r.x) / CELL_M), ceili((m.x + r.x) / CELL_M) + 1):
					for j: int in range(floori((m.z - r.y) / CELL_M), ceili((m.z + r.y) / CELL_M) + 1):
						var d := Vector2(((i + 0.5) * CELL_M - m.x) / r.x, ((j + 0.5) * CELL_M - m.z) / r.y)
						if d.length_squared() <= 1.0:
							out[Vector2i(i, j)] = true
	return out


static func on_slag(wet: Dictionary, x: float, z: float) -> bool:
	return wet.has(Vector2i(floori(x / CELL_M), floori(z / CELL_M)))


## Called once at the end of every Anvil site's build (AnvilSites).
static func dress(kit: AnvilEnv, root: Node3D, opts: Dictionary) -> void:
	var ground: AnvilSites.PlantingSurface = null
	if kit.has_meta("planted"):
		ground = kit.get_meta("planted")
		kit.remove_meta("planted")
	if not opts.has("hub"):
		return
	var slag: Array[Flow] = flows(root)
	if slag.is_empty():
		return
	var heat: float = 0.0
	for f: Flow in slag:
		heat = maxf(heat, f.heat)
		if f.pool:
			# The pattern was drawn for a run 2.6 m wide: over a pool its plates came out four times too long.
			var own: ShaderMaterial = f.mi.material_override.duplicate()
			own.set_shader_parameter("wide", f.half.y * 2.4)
			f.mi.material_override = own
	var q: int = clampi(Settings.quality, 0, 3)
	_lights(root, slag, heat, q)
	_embers(root, slag, heat, q)
	if q > 0 and String(root.name).ends_with("lava_forge"):
		_smoke(root, heat)
	if ground:
		_banks(root, slag, heat, q, ground)


## A slag light's energy for that heat; 0 once it only glimmers.
static func light_energy(heat: float) -> float:
	var k: float = smoothstep(0.12, 0.9, heat)
	return LIGHT_E * k if k > 0.1 else 0.0


static func _lights(root: Node3D, slag: Array[Flow], heat: float, q: int) -> void:
	var e: float = light_energy(heat)
	if e <= 0.0:
		return
	var spots: Array[Vector3] = []
	var has_pool: bool = false
	for f: Flow in slag:
		has_pool = has_pool or f.pool
	for f: Flow in slag:
		if not f.pool:
			for t: float in ([0.04, 0.55] if has_pool else [0.3, 0.7, 0.5]):
				spots.append(f.at(t, -f.half.x))
	for f: Flow in slag:
		if f.pool:  # nearer the bank on the yard's side: from its middle little would reach the ground
			var dir: Vector3 = to_yard(root, f)
			var edge: float = 1.0 / Vector2(dir.x / f.half.x, dir.z / f.half.y).length()
			var in_: Vector3 = f.pts[0] + dir * maxf(edge - 3.0, 0.0)
			if slag.size() == 1:
				var side: Vector3 = dir.cross(Vector3.UP) * f.half.x * 0.5
				spots.append(in_ + side)
				spots.append(in_ - side)
			else:
				spots.insert(mini(1, spots.size()), in_)
	for k: int in mini(mini(LIGHTS[q], spots.size()), SITE_LAMPS - on_ground(root)):
		var o := OmniLight3D.new()
		o.name = "SlagLight%d" % k
		o.position = Vector3(spots[k].x, LIGHT_UP, spots[k].z)
		o.light_color = LIGHT_COL
		o.omni_range = LIGHT_M
		o.light_specular = 0.3
		YardArt.night_light(o, e)
		root.add_child(o)


## Level, from a pool's middle towards the yard the player works in.
static func to_yard(root: Node3D, f: Flow) -> Vector3:
	var yard: Vector3 = root.get_meta("yard_centre", Vector3.INF)
	if not yard.is_finite():
		yard = Vector3.ZERO
	return Vector3(yard.x - f.pts[0].x, 0.0, yard.z - f.pts[0].z).normalized()


## How many lit lamps of the site reach down to its ground (those high on a tower do not).
static func on_ground(root: Node3D) -> int:
	var n: int = 0
	for o: Node in root.find_children("*", "OmniLight3D", true, false):
		var l: OmniLight3D = o
		if l.visible and KitBatch._relative(l, root).origin.y - l.omni_range < 0.5:
			n += 1
	return n


static func _embers(root: Node3D, slag: Array[Flow], heat: float, q: int) -> void:
	var n: int = int(EMBERS[q] * smoothstep(0.35, 0.9, heat))
	if n < 4:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(root.name)) + 31
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = n
	var tap: Node3D = root.get_node_or_null("TapHole") as Node3D
	var box := AABB(slag[0].pts[0], Vector3.ZERO)
	for i: int in n:
		var f: Flow = slag[i % slag.size()]
		var p: Vector3
		if tap and i % 4 == 0:  # out of the furnace's mouth
			p = tap.position + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.5, 0.5), rng.randf_range(0.4, 1.6))
		else:
			var inside: float = -(f.half.y if f.pool else f.half.x) * rng.randf_range(0.2, 1.0)
			p = f.at(rng.randf(), inside, i % 2 == 0) + Vector3(0, 0.25, 0)
		box = box.expand(p)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf_range(6.0, 10.0), rng.randf_range(0.025, 0.055), rng.randf()))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://planet/planets/anvil/finish_ember.gdshader")
	mat.set_shader_parameter("live", 1.0)
	mat.set_shader_parameter("lift", 8.0)
	mat.set_shader_parameter("blow", 5.0)
	mat.set_shader_parameter("amount", 0.8)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SlagEmbers"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = box.grow(12.0)
	mmi.visibility_range_end = 80.0 if q == 0 else 130.0
	root.add_child(mmi)


## The last furnace still smokes: the crashed pod's column (one mesh, lit by the sky, so it is dark at
## night), its foot glowing out of the chimney.
static func _smoke(root: Node3D, heat: float) -> void:
	var k: float = smoothstep(0.2, 0.9, heat)
	if k < 0.1:
		return
	var cyl := CylinderMesh.new()
	cyl.height = SMOKE_H
	cyl.bottom_radius = 1.1
	cyl.top_radius = 24.0
	cyl.radial_segments = 20
	cyl.rings = 56
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/smoke_plume.gdshader")
	mat.set_shader_parameter("height", SMOKE_H)
	mat.set_shader_parameter("base_color", Color(0.2, 0.17, 0.15))
	mat.set_shader_parameter("top_color", Color(0.42, 0.38, 0.35))
	mat.set_shader_parameter("glow_color", Color(2.4, 0.95, 0.35))
	mat.set_shader_parameter("opacity", 0.55 * k)
	mat.set_shader_parameter("lean", 110.0)
	mat.set_shader_parameter("near_fade", 6.0)
	cyl.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "FurnaceSmoke"
	mi.mesh = cyl
	mi.position = CHIMNEY + Vector3(0, SMOKE_H * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-30, -SMOKE_H * 0.5, -30), Vector3(200, SMOKE_H, 105))
	mi.visibility_range_end = 420.0
	mi.add_to_group("see_through")
	mi.set_meta("no_collide", true)  # SitePrefab would make a wall of it
	root.add_child(mi)


## Grass (kind 0) and small flowers (1) for both banks: [transforms, colours]. The base's own meadow keeps to
## its zones; this follows the slag, where the ground stays a little warm.
static func growth(root: Node3D, slag: Array[Flow], heat: float, q: int, ground: AnvilSites.PlantingSurface, kind: int) -> Array:
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	var grown: float = 1.0 - smoothstep(0.15, 0.6, heat)
	var metres: float = 0.0
	for f: Flow in slag:
		metres += f.length()
	var want: int = int(TUFTS[q] * (1.0 if kind == 0 else 0.2) * grown * clampf(metres / 100.0, 0.3, 1.2))
	var wet: Dictionary = cells(root)
	var yard: Vector3 = root.get_meta("yard_centre", Vector3.INF)
	if not yard.is_finite():
		yard = Vector3.ZERO
	var clear: Rect2 = root.get_meta("keep_clear", Rect2())
	var pour: bool = String(root.name).ends_with("lava_forge")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(root.name)) + 57 + kind
	for tries: int in want * 4:
		if xfs.size() >= want:
			break
		var f: Flow = _pick(slag, rng.randf() * metres)
		var p: Vector3 = f.at(rng.randf(), f.bank + 2.0 * rng.randf(), rng.randf() < 0.5)
		var y: float = ground.height(p.x, p.z)
		if not is_finite(y) or on_slag(wet, p.x, p.z) or Vector2(p.x - yard.x, p.z - yard.z).length() < YARD_M or AnvilSites._in_clear(clear, p, 0.5):
			continue
		if pour and on_paving(p):
			continue
		var h: float = rng.randf_range(0.28, 0.7) * (0.7 if kind == 1 else 1.0)
		var w: float = rng.randf_range(0.7, 1.15) * (0.6 if kind == 1 else 1.0)
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, h, w)), Vector3(p.x, y - 0.035, p.z)))
		var g: Color = Color(0.3, 0.5, 0.18).lerp(Color(0.52, 0.5, 0.21), rng.randf())  # young, some of it dry
		cols.append(Color(g.r, g.g, g.b, rng.randf()))
	return [xfs, cols]


## At The Pour: on the paving by the tap, or in the furnace's foot.
static func on_paving(p: Vector3) -> bool:
	return PAVED.has_point(Vector2(p.x, p.z)) or Vector2(p.x - CHIMNEY.x, p.z - CHIMNEY.z).length() < PLINTH_M


static func _banks(root: Node3D, slag: Array[Flow], heat: float, q: int, ground: AnvilSites.PlantingSurface) -> void:
	var meadow: MultiMeshInstance3D = root.get_node_or_null("Plants_meadow") as MultiMeshInstance3D
	if meadow == null:
		return
	for kind: int in 2:
		var made: Array = growth(root, slag, heat, q, ground, kind)
		var xfs: Array[Transform3D] = made[0]
		var cols: Array[Color] = made[1]
		if xfs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = kind == 1  # as AnvilSites.ground_cover: the petal mask on the Light renderer
		mm.mesh = Meadow._tuft_mesh() if kind == 0 else Meadow._flower_mesh()
		mm.instance_count = xfs.size()
		for i: int in xfs.size():
			mm.set_instance_transform(i, xfs[i])
			if kind == 1:
				mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, cols[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "BankGrass" if kind == 0 else "BankFlowers"
		mmi.multimesh = mm
		mmi.material_override = meadow.material_override  # the meadow's: one material for both
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 70.0 if q == 0 else 100.0
		root.add_child(mmi)


## The flow that metre m of all their banks belongs to.
static func _pick(slag: Array[Flow], m: float) -> Flow:
	for f: Flow in slag:
		m -= f.length()
		if m <= 0.0:
			return f
	return slag[slag.size() - 1]
