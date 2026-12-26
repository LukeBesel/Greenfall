class_name OchreHubs
extends RefCounted
## [planet-ochre] The heroes that make each of Ochre's eight bases its own place (data/planets.json
## ochre.hubs[], "prefab" + "variant"). OchreSites.build calls these; each returns the landmark
## HubPurpose wakes: {pos: the wake console (site-local, on the ground), top: the beacon}.
##   mirror_field   Mirror Field: rows of sun mirrors round a receiver tower (power for home)
##   truck_stop     Truck Stop OH-7: the giant haul truck with the fuel, half under the sand, and
##                  the lizard that lives under its bumper (data/homeward.json lore "ochre_half")
##   kit_landmark   an art-kit landmark (HubLandmarks: windpump, smokestack, radio_mast...) in
##                  Ochre's colours (data/landmarks.json planets.ochre), facing the site centre
##   bench_wall     Bench Cut: the stepped wall of the first pit rising behind the yard
##   slag_heaps     Slag Dunes: dark heaps of waste rock round the yard
##   glass_works    Sun-Glass Flats: the fused pan, sheets on the flats, the cutters' racks
##   depot_works    Old Haul Depot: the gate and name board, the rail spur and carts, the shed frame
## Ruined (stage 1): dust, tilted and fallen parts, no lights. Woken (2+): clean, lit, turning.
## Futuristic (4+): planters and fresh paint, like the rest of OchreSites.

const MIRROR_ROWS: int = 4
const SAND := Color(1.0, 0.78, 0.55)
const SLAG := Color(0.34, 0.3, 0.31)
const STRATA: Array[Color] = [Color(0.95, 0.6, 0.38), Color(0.82, 0.46, 0.3), Color(0.7, 0.4, 0.34)]


## The quarry rock the pit's boulders use (vertex colour tints it).
static func rock_mat() -> Material:
	return OchreProps.boulder(4).surface_get_material(0)


## An art-kit landmark at `pos`, its front (+Z, where the console is) turned to the site centre.
static func kit_landmark(site: Node3D, kind: String, pos: Vector3, stage: int, seed_v: int) -> Dictionary:
	var n: HubLandmarkNode = HubLandmarks.create(kind, stage, seed_v, "ochre")
	var to_c := Vector3(-pos.x, 0, -pos.z)
	var yaw: float = atan2(to_c.x, to_c.z) if to_c.length() > 0.1 else 0.0
	n.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	site.add_child(n)
	var d: HubLandmarks.Data = n.data if n.data else HubLandmarks.data_for(kind, HubLandmarks.state_for_level(stage), seed_v, "ochre")
	var kiosk: Vector3 = d.kiosk if d and d.kiosk != Vector3.ZERO else Vector3(0, 0, 4.0)
	var top: Vector3 = d.top if d and d.top != Vector3.ZERO else Vector3(0, 14.0, 0)
	return {"pos": n.transform * Vector3(kiosk.x, 0, kiosk.z + 1.5), "top": n.transform * top}


# --- Mirror Field ------------------------------------------------------------------------------------

## Heliostats in arcs round a 25 m receiver tower: about fifty panes, each 4.6 x 3.2 m on a 3 m
## pedestal, so the field reads as a field from the far side of the plain. Ruined: dull, sanded
## panes, a third of them drooped or face down, some off their posts, the receiver dark. Woken:
## bright glass that turns with the brighter sun (OchreMotion.tracker) to throw it on the receiver,
## which glows warm.
static func mirror_field(site: Node3D, b: KitMesh.Builder, stage: int) -> Dictionary:
	var broken: bool = stage <= 1
	var st: String = OchreSites.kit_state(stage)
	var tower := Vector3(21.0, 0, -17.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7311
	# The receiver tower: a lattice with two decks, the receiver drum and its glowing band.
	var h: float = 23.0
	var tt: Transform3D = KitMesh.xf(tower, Vector3(0, -40.0, 0))
	b.add("concrete", KitMesh.bevel_cylinder(4.2, 0.6, 0.1, 12), tt)
	OchreLandmarks.lattice(b, tt * KitMesh.xf(Vector3(0, 0.6, 0)), h - 0.6, 2.6, 1.15, 6, "paint:pole", "paint:accent", 0.18)
	for dy: float in [h * 0.5, h]:
		var wd: float = lerpf(2.6, 1.15, dy / h) + 1.0
		b.box("dark_steel", Vector3(wd * 2.0, 0.14, wd * 2.0), tt * KitMesh.xf(Vector3(0, dy, 0)), 0.03)
		for k: int in 4:
			var a: float = PI * 0.5 * k + PI * 0.25
			var a2: float = a + PI * 0.5
			KitProps.railing(b, tt, Vector3(cos(a), 0, sin(a)) * wd * 1.38 + Vector3(0, dy + 0.08, 0), Vector3(cos(a2), 0, sin(a2)) * wd * 1.38 + Vector3(0, dy + 0.08, 0), 1.0, "paint:rail", st)
	KitProps.ladder(b, tt * KitMesh.xf(Vector3(0, 0.6, 2.7), Vector3(-3.6, 0, 0)), h - 0.8)
	var ry: float = h + 0.15
	var tilt := Vector3(0, 0, -7.0) if broken else Vector3.ZERO
	var rt: Transform3D = tt * KitMesh.xf(Vector3(0, ry, 0), tilt)
	b.add("paint:main" if not broken else "rusty", KitMesh.bevel_cylinder(1.7, 4.4, 0.18, 20), rt)
	b.add("trim:warm" if not broken else "dark_steel", KitMesh.bevel_cylinder(1.76, 2.2, 0.05, 20), rt * KitMesh.xf(Vector3(0, 1.1, 0)))
	b.add("hazard", KitMesh.bevel_cylinder(1.78, 0.3, 0.04, 20), rt * KitMesh.xf(Vector3(0, 0.15, 0)))
	b.add("paint:accent", KitMesh.lathe(PackedVector3Array([Vector3(1.9, 0, 1), Vector3(1.9, 0.25, 1), Vector3(0.5, 0.9, 1), Vector3(0, 0.9, 0)]), 20), rt * KitMesh.xf(Vector3(0, 4.4, 0)))
	b.rod("paint:pole", rt * Vector3(0, 5.2, 0), rt * Vector3(0, 7.4, 0), 0.05, 6)
	if not broken:
		b.lights.append({"pos": tower + Vector3(0, ry + 2.2, 0), "color": KitMat.GLOW["warm"], "range": 22.0, "energy": 2.4})
	_avoid_add(Vector2(tower.x, tower.z), 6.5)
	# The heliostats: arcs round the tower on its yard side and behind it. Posts and yokes are in
	# the depot's mesh; the panes are one MultiMesh so they can turn together.
	var aim: Vector3 = tower + Vector3(0, ry + 2.2, 0)
	var post: float = 3.0
	var pivots := PackedVector3Array()
	var xfs: Array[Transform3D] = []
	var fallen: Array[Transform3D] = []
	var start_sun := Vector3(0.35, 0.8, 0.3).normalized()
	for row: int in MIRROR_ROWS:
		var rad: float = 10.5 + row * 6.3
		var n: int = int(TAU * rad * 0.82 / 6.1)
		for i: int in n:
			var a: float = lerpf(-0.55, PI * 1.4, (i + 0.5) / float(n)) + (0.12 if row % 2 == 1 else 0.0)
			var p: Vector3 = OchreSites.on_sand(tower + Vector3(cos(a) * rad, 0, sin(a) * rad))
			if Vector2(p.x, p.z).length() < 15.5 or Vector2(p.x, p.z).length() > 44.5 or absf(p.x) < 3.5 and p.z < 0.0 and p.z > -22.0:
				continue  # keep the yard's middle, the lane north and the site's edge clear
			b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(0.62, -0.1, 0), Vector3(0.62, 0.2, 0), Vector3(0.56, 0.26, 0), Vector3(0, 0.26, 0)]), 12), KitMesh.xf(p))
			var piv := p + Vector3(0, post, 0)
			if broken and rng.randf() < 0.14:
				# Off its post: the stump stands, the pane lies in the sand beside it.
				_pedestal(b, p, post * rng.randf_range(0.35, 0.8), "rusty")
				fallen.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12)), p + Vector3(rng.randf_range(-1.5, 1.5), 0.08, rng.randf_range(1.2, 2.4))))
				continue
			_pedestal(b, p, post - 0.5, "paint:pole")
			_turntable(b, p + Vector3(0, post - 0.5, 0), atan2(tower.x - p.x, tower.z - p.z), i % 3 == 0)
			if broken:
				var droop: bool = rng.randf() < 0.4
				var yaw: float = rng.randf() * TAU if droop else atan2(tower.x - p.x, tower.z - p.z) + rng.randf_range(-0.9, 0.9)
				var pitch: float = rng.randf_range(0.95, 1.35) if droop else rng.randf_range(-0.25, 0.45)
				xfs.append(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)), piv))
			else:
				pivots.append(piv)
				xfs.append(OchreMotion.head_xf(piv, aim, start_sun))
	xfs.append_array(fallen)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _pane_mesh(broken)
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var holder: Node3D = OchreMotion.tracker(mm, pivots, aim) if not broken else Node3D.new()
	holder.name = "Mirrors"
	site.add_child(holder)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = 900.0
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mmi.custom_aabb = AABB(Vector3(-50, -1, -50), Vector3(100, 12, 100))
	holder.add_child(mmi)
	if broken:
		OchreLandmarks.drifts(site, tower, 5.0, 5, 731, 2.4)
	elif stage >= 4:
		for k: int in 3:
			KitProps.planter(b, tt * KitMesh.xf(Vector3(-2.6 + k * 2.6, 0, 6.2)), 2.2, st)
	return {"pos": tt * Vector3(0, 0, 8.6), "top": tower + Vector3(0, h + 6.0, 0)}


## A mirror's post up to its drive: a flanged tube on anchor bolts.
static func _pedestal(b: KitMesh.Builder, p: Vector3, h: float, key: String) -> void:
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(0.36, 0.26, 0), Vector3(0.36, 0.3, 0), Vector3(0.21, 0.31, 0),
		Vector3(0.17, 0.44, 0), Vector3(0.15, h, 0), Vector3(0, h, 0)]), 12), KitMesh.xf(p))
	for k: int in 4:
		var a: float = PI * 0.5 * k + PI * 0.25
		b.add("dark_steel", KitMesh.bolt(0.035, 0.06), KitMesh.xf(p + Vector3(cos(a) * 0.29, 0.3, sin(a) * 0.29)))


## The drive on top of a post: the slewing ring, its gearbox and motor, the cable down to a junction
## box (on every third post) and the two cheeks that hold the head's axle.
static func _turntable(b: KitMesh.Builder, p: Vector3, yaw: float, box: bool) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.16, -0.02, 0), Vector3(0.27, 0.0, 0), Vector3(0.27, 0.09, 0), Vector3(0.22, 0.1, 0), Vector3(0.22, 0.17, 0), Vector3(0, 0.17, 0)]), 14), t)
	b.box("paint:main", Vector3(0.3, 0.2, 0.34), t * KitMesh.xf(Vector3(0, 0.25, -0.06)), 0.03)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.085, 0, 0), Vector3(0.085, 0.24, 0), Vector3(0.06, 0.27, 0), Vector3(0, 0.27, 0)]), 8), t * KitMesh.xf(Vector3(0, 0.08, -0.22), Vector3(-90, 0, 0)))
	for sx: float in [-0.2, 0.2]:
		b.box("dark_steel", Vector3(0.05, 0.42, 0.22), t * KitMesh.xf(Vector3(sx, 0.36, 0)), 0.01)
	if box:
		b.box("paint:main", Vector3(0.3, 0.4, 0.16), t * KitMesh.xf(Vector3(0, -1.25, 0.22)), 0.02)
		b.rod("rubber", t * Vector3(0.05, -1.05, 0.2), t * Vector3(0.12, 0.2, 0.12), 0.02, 5)


## One sun mirror's head (origin at its pivot, face +Y): eight glass facets on pads, each canted a
## little towards the middle, over four pressed ribs on a round torque tube. Shared by every mirror
## of a field. A dusty head has lost a facet and cracked its frame's paint.
static func _pane_mesh(dusty: bool) -> ArrayMesh:
	var key: String = "ochre_pane_%s" % dusty
	if OchreProps._cache.has(key):
		return OchreProps._cache[key]
	var b := KitMesh.Builder.new(733, OchreSites.KIT_PALETTE, "broken" if dusty else "restored")
	# The torque tube along X with its end caps and the clamp at the drive.
	b.add("paint:pole", KitMesh.lathe(PackedVector3Array([Vector3(0, -2.15, 0), Vector3(0.11, -2.15, 0), Vector3(0.11, 2.15, 0), Vector3(0, 2.15, 0)]), 12), KitMesh.xf(Vector3.ZERO, Vector3(0, 0, 90)))
	for x: float in [-0.3, 0.3]:
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.11, -0.03, 0), Vector3(0.17, -0.03, 0), Vector3(0.17, 0.03, 0), Vector3(0.11, 0.03, 0)]), 12), KitMesh.xf(Vector3(x, 0, 0), Vector3(0, 0, 90)))
	# Ribs: deep at the tube and thin at the tips, with a rail along the back of every facet row.
	for x: float in [-1.75, -0.58, 0.58, 1.75]:
		for side: float in [-1.0, 1.0]:
			var pts: Array[Vector2] = [Vector2(0.08, -0.13), Vector2(0.75, -0.02), Vector2(1.62, 0.12), Vector2(1.62, 0.17), Vector2(0.08, 0.17)]
			_rib(b, "dark_steel", x, side, pts, 0.05)
	for z: float in [-1.45, -0.32, 0.32, 1.45]:
		b.box("dark_steel", Vector3(4.6, 0.045, 0.07), KitMesh.xf(Vector3(0, 0.185, z)), 0.0)
	# The linear drive that tips the head, from the tube's lever to the rib.
	b.rod("steel", Vector3(0.3, -0.42, 0.1), Vector3(0.58, 0.02, 0.95), 0.035, 6)
	b.rod("dark_steel", Vector3(0.3, -0.42, 0.1), Vector3(0.4, -0.27, 0.4), 0.06, 8)
	b.box("dark_steel", Vector3(0.05, 0.42, 0.12), KitMesh.xf(Vector3(0.3, -0.22, 0.05)), 0.0)
	for i: int in 4:
		for j: int in 2:
			if dusty and i == 3 and j == 0:
				continue
			var x: float = (i - 1.5) * 1.165
			var z: float = (j - 0.5) * 1.65
			# Canted so that all eight throw to one spot; a cracked one has slipped on its pads.
			var tilt := Vector3(-z * 1.1, 0, x * 1.1)
			if dusty and i == 1 and j == 1:
				tilt += Vector3(3.0, 2.0, -4.0)
			var at: Transform3D = KitMesh.xf(Vector3(x, 0.245 + 0.004 * (x * x + z * z), z), tilt)
			b.box("paint:main", Vector3(1.13, 0.03, 1.61), at, 0.008)
			b.add("mirror", _facet(1.09, 1.57), at * KitMesh.xf(Vector3(0, 0.0165, 0)))
	var m: ArrayMesh = b.commit()
	for s: int in m.get_surface_count():
		var nm: String = m.surface_get_name(s)
		m.surface_set_material(s, OchreSites.mat("mirror_dusty" if dusty else "mirror") if nm == "mirror" else KitMat.for_key(nm, b.state, true, OchreSites.KIT_PALETTE))
	OchreProps._cache[key] = m
	return m


## A flat pressed rib at x: the outline (z, y) on one side of the tube, both faces and the edge.
static func _rib(b: KitMesh.Builder, key: String, x: float, side: float, pts: Array[Vector2], thick: float) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var put := func(p: Vector3, nn: Vector3) -> void:
		v.append(p)
		n.append(nn)
		c.append(Color(0, 1, 0.5))
		uv.append(Vector2(p.z, p.y))
	for sx: float in [-1.0, 1.0]:
		var base: int = v.size()
		for p: Vector2 in pts:
			put.call(Vector3(x + sx * thick * 0.5, p.y, side * p.x), Vector3(sx, 0, 0))
		for k: int in range(1, pts.size() - 1):
			KitMesh._emit_tri(idx, base, base + k, base + k + 1, v[base], v[base + k], v[base + k + 1], Vector3(sx, 0, 0))
	for k: int in pts.size():
		var p: Vector2 = pts[k]
		var q: Vector2 = pts[(k + 1) % pts.size()]
		var d: Vector2 = (q - p).normalized()
		var nn := Vector3(0, -d.x, side * d.y)
		var base: int = v.size()
		for sx: float in [-1.0, 1.0]:
			put.call(Vector3(x + sx * thick * 0.5, p.y, side * p.x), nn)
			put.call(Vector3(x + sx * thick * 0.5, q.y, side * q.x), nn)
		KitMesh._emit_tri(idx, base, base + 1, base + 3, v[base], v[base + 1], v[base + 3], nn)
		KitMesh._emit_tri(idx, base, base + 3, base + 2, v[base], v[base + 3], v[base + 2], nn)
	b.add(key, [v, n, c, uv, idx])


## A sheet of glass w by d facing +Y.
static func _facet(w: float, d: float) -> Array:
	var v := PackedVector3Array([Vector3(-w, 0, -d) * 0.5, Vector3(w, 0, -d) * 0.5, Vector3(w, 0, d) * 0.5, Vector3(-w, 0, d) * 0.5])
	var n := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var white := Color(0, 1, 0.5)
	return [v, n, PackedColorArray([white, white, white, white]), PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]), PackedInt32Array([0, 1, 2, 0, 2, 3])]


# --- Truck Stop OH-7 ------------------------------------------------------------------------------------

## The forecourt's frame: its long axis (+X) runs south-east along the lane the road trucks used,
## +Z looks back at the yard. The yard's own spots (pad, bin, build spots) are inside 15 m of the
## centre; everything of the stop stands outside that.
const STOP_AT := Vector3(17.0, 0, -17.0)
const STOP_YAW: float = -PI * 0.25
const TYRE_R: float = 3.0
const TYRE_W: float = 1.9


## Truck Stop OH-7: a fuel stop on the haul road that one truck never left. North-west the giant
## haul truck OH-7 (twice the depot trucks' size) where it stopped, its ruts still in the sand
## behind it; north the fuel tank (the landmark); north-east the fuel island under its canopy on
## an oil-stained apron, the road trucks' lane running through; beyond it the tin diner; west a
## stack of haul tyres; the sign pylon where the lane comes in. Under the truck's bumper a worn
## hollow and a flat warm rock: something small lives there (the lizard the story calls Load 42;
## only its place is shown, never the animal). Ruined: dust, the far canopy bay down, a pump
## over, tyres flat and half buried, the diner's awning hanging. Woken: canopy straight and lit,
## hoses on the pumps, the tyres stacked, a lamp over the diner's door.
static func truck_stop(site: Node3D, stage: int, _restore: float, rng: RandomNumberGenerator) -> Dictionary:
	var ruined: bool = stage <= 1
	var st: String = OchreSites.kit_state(stage)
	# Ruined, OH-7 sits low on flat tyres and leans a little to its bad side.
	var settle: Basis = Basis(Vector3.RIGHT, deg_to_rad(2.2)) if ruined else Basis()
	var truck_xf := Transform3D(Basis(Vector3.UP, -0.55) * settle * Basis.from_scale(Vector3.ONE * 2.1), Vector3(-19.0, -0.55 if ruined else 0.0, -18.0))
	var tb := OchreProps.Batch.new()
	# OH-7 keeps its rig yellow when it is cleaned up (the depot's trucks go white at the last stage).
	OchreSites.truck(tb, truck_xf, OchreSites.mat("paint_ruin" if ruined else "paint_mid"), ruined)
	# Its number, stencilled on a plate bolted to each side of the bed.
	var bed: Transform3D = truck_xf * ProcMesh.xf(Vector3(-1.2, 3.0, 0), Vector3(0, 0, -6.0 if not ruined else -16.0))
	for side: float in [-1.0, 1.0]:
		var plate: Transform3D = bed * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0.6, 1.25, side * 2.78))
		tb.add(OchreProps.kbox(Vector3(3.3, 1.5, 0.08)), plate, OchreSites.mat("cream"))
		OchreLandmarks.marking(site, "OH-7", plate.orthonormalized() * Transform3D(Basis(), Vector3(0, -0.08, 0.12)), 2.4, Color(0.3, 0.1, 0.07) if not ruined else Color(0.36, 0.25, 0.2))
	# Drifted sand against the wheels while ruined.
	if ruined:
		for k: int in 7:
			var off := Vector3(rng.randf_range(-7.0, 7.0), -0.4, rng.randf_range(-4.0, 4.0))
			var s: float = rng.randf_range(2.2, 3.6)
			tb.add(OchreProps.boulder(8 + k % 3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s * 1.6, s * 0.45, s)), Transform3D(Basis(Vector3.UP, -0.55), Vector3(-19.0, 0, -18.0)) * off), rock_mat(), SAND)
	if not await OchreSites.breathe(site, "truck"):
		return {}
	OchreSites._avoid.append([Vector2(-19.0, -18.0), 15.0])
	var b := KitMesh.Builder.new(8800 + stage, OchreSites.KIT_PALETTE, st)
	var marks: SurfaceTool = OchreSites.marks_begin()
	var f := Transform3D(Basis(Vector3.UP, STOP_YAW), STOP_AT)
	_load_42(site, b, tb, marks, Transform3D(Basis(Vector3.UP, -0.55), Vector3(-19.0, 0, -18.0)), stage)
	# The fuel tank (the landmark): a big horizontal tank on saddles, ladder, hose to the truck.
	var tk := Vector3(2.0, 0, -27.0)
	_fuel_tank(b, Transform3D(Basis(Vector3.UP, deg_to_rad(30.0)), tk), ruined, st)
	var hose_a: Vector3 = tk + Basis(Vector3.UP, deg_to_rad(30.0)) * Vector3(-1.5, 1.0, -4.6)
	var hose_b: Vector3 = truck_xf * Vector3(1.6, 0.6, -1.0)
	if not ruined:
		b.tube("rubber", PackedVector3Array([hose_a, (hose_a + hose_b) * 0.5 + Vector3(0, -0.6, 0), hose_b]), 0.14, 8, 0.5)
		for p: Vector3 in [Vector3(22.0, 0, 4.0), Vector3(-20.0, 0, 14.0), Vector3(4.0, 0, 22.0)]:
			KitProps.lamp_post(b, KitMesh.xf(OchreSites.on_sand(p)), 4.5, st)
		# The buried feed from the tank to the island surfaces at a manifold by the pumps.
		KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([tk + Vector3(3.2, 0.5, 2.6), tk + Vector3(5.4, 0.5, 4.0), tk + Vector3(5.4, 0.12, 4.0)]), 0.13, "paint:pipe")
	else:
		KitProps.debris(b, KitMesh.xf(Vector3(6.0, 0, 6.0)), 10.0, 30)
	OchreSites._avoid.append([Vector2(tk.x, tk.z), 7.0])
	if not await OchreSites.breathe(site, "fuel tank"):
		return {}
	_fuel_island(site, b, tb, marks, f, stage)
	if not await OchreSites.breathe(site, "fuel island"):
		return {}
	_diner(site, b, f * Vector3(14.0, 0, -10.2), STOP_YAW, stage)
	if not await OchreSites.breathe(site, "diner"):
		return {}
	_tyre_stack(b, tb, Vector3(-28.5, 0, 4.5), stage)
	_stop_tracks(marks, f, Transform3D(Basis(Vector3.UP, -0.55), Vector3(-19.0, 0, -18.0)), stage)
	if not await OchreSites.breathe(site, "tyres"):
		return {}
	tb.flush(site, true, 900.0)
	if not await OchreSites.breathe(site, "truck meshes"):
		return {}
	OchreSites.marks_commit(site, marks)
	# Salvage crates and drums by the diner's back wall, bollards where the lane meets the yard.
	KitProps.crate_stack(b, KitMesh.xf(OchreSites.on_sand(f * Vector3(21.5, 0, -11.5)), Vector3(0, 25, 0)), 5, st)
	for k: int in 4:
		KitProps.barrel(b, KitMesh.xf(OchreSites.on_sand(f * Vector3(7.0 + k * 0.85, 0, -8.6))), "paint:barrel", ruined and k % 2 == 0)
	for k: int in 5:
		var bp2: Vector3 = OchreSites.on_sand(f * Vector3(-12.0 + k * 6.0, 0, 9.3))
		b.cyl("hazard", 0.17, 0.95, KitMesh.xf(bp2 + Vector3(0, 0, 0), Vector3(7.0 if ruined and k % 2 == 1 else 0.0, 0, -9.0 if ruined and k == 3 else 0.0)), 0.03, 8)
	if stage >= 4:
		for k: int in 4:
			KitProps.planter(b, KitMesh.xf(OchreSites.on_sand(Vector3(-4.0 + k * 3.0, 0, 18.0))), 2.2, st)
	var sign_at := Vector3(30.0, 0, 8.0)
	OchreLandmarks.sign_pylon(site, b, sign_at, atan2(-sign_at.x, -sign_at.z) + 0.5, stage)
	if not await OchreSites.breathe(site, "sign"):
		return {}
	OchreSites._kit_commit(site, b, stage, "TruckStop")
	var front: Vector3 = tk + Basis(Vector3.UP, deg_to_rad(30.0)) * Vector3(4.6, 0, 0)
	return {"pos": front, "top": Vector3(-19.0, 0, -18.0) + Basis(Vector3.UP, -0.55) * Vector3(2.1, 13.4, 0.0)}


## Where Load 42 lives, and nothing of the animal: under OH-7's front bumper a shallow hollow
## worn smooth in the sand with a low rim, a flat rock out in the sun in front of it, and a thin
## wavy line in the dust between the two. A driver's tin tag on a stake names the tenant.
static func _load_42(site: Node3D, b: KitMesh.Builder, _tb: OchreProps.Batch, marks: SurfaceTool, tf: Transform3D, stage: int) -> void:
	var den: Vector3 = tf * Vector3(10.4, 0, 2.6)
	var rock: Vector3 = tf * Vector3(14.1, 0, 3.6)
	# The hollow: a low ring of pushed-up sand round a smooth darker dish.
	var rim := PackedVector3Array([Vector3(0.3, -0.02, 0), Vector3(0.44, 0.1, 0), Vector3(0.6, 0.08, 0), Vector3(0.85, -0.03, 0)])
	var ring: ArrayMesh = OchreProps._prim_mesh(KitMesh.lathe(rim, 14), Vector3.ZERO)
	var small := OchreProps.Batch.new()  # too low to matter underfoot: no collider
	small.add(ring, Transform3D(Basis.from_scale(Vector3(1.25, 1.0, 0.9)).rotated(Vector3.UP, -0.2), den + Vector3(0, OchreSites.ground_y(den.x, den.z), 0)), rock_mat(), SAND.darkened(0.06))
	OchreSites.mark_blot(marks, Vector2(den.x, den.z), 0.62, Color(0.3, 0.16, 0.1, 0.7), 42, 0.03)
	# The sun-rock: flat, pale, big enough to lie along.
	small.add(OchreProps.boulder(5), Transform3D(Basis(Vector3.UP, 0.7) * Basis.from_scale(Vector3(0.75, 0.16, 0.5)), rock + Vector3(0, OchreSites.ground_y(rock.x, rock.z) + 0.02, 0)), rock_mat(), Color(0.86, 0.72, 0.58))
	small.add(OchreProps.boulder(6), Transform3D(Basis(Vector3.UP, 2.1) * Basis.from_scale(Vector3(0.3, 0.12, 0.24)), rock + Vector3(0.75, OchreSites.ground_y(rock.x, rock.z), 0.35)), rock_mat(), Color(0.8, 0.62, 0.48))
	for mi: MeshInstance3D in small.flush(site, false, 90.0):
		mi.set_meta("no_collide", true)
	# The trail between them: one thin line that wanders, as a tail leaves it.
	var path := PackedVector2Array()
	for k: int in 13:
		var u: float = k / 12.0
		var p: Vector3 = den.lerp(rock, lerpf(0.14, 0.86, u))
		var side: Vector3 = (rock - den).normalized().cross(Vector3.UP)
		p += side * sin(u * TAU * 2.5) * 0.09
		path.append(Vector2(p.x, p.z))
	OchreSites.mark_ribbon(marks, path, 0.022, Color(0.4, 0.24, 0.16, 0.55), 0.5, 0.03)
	# The tag: a strip of tin on a stake, the kind the drivers used for parking bays.
	var tag: Vector3 = tf * Vector3(11.3, 0, 4.4)
	var ty: float = OchreSites.ground_y(tag.x, tag.z)
	var face: float = -0.55 + PI * 0.5 + 0.35
	var tt := Transform3D(Basis(Vector3.UP, face) * Basis(Vector3.BACK, deg_to_rad(-6.0 if stage <= 1 else -2.0)), tag + Vector3(0, ty, 0))
	b.rod("dark_steel", tt * Vector3(0, -0.1, 0), tt * Vector3(0, 0.62, 0), 0.025, 6)
	b.box("paint:main", Vector3(0.62, 0.24, 0.03), tt * KitMesh.xf(Vector3(0, 0.66, 0.02)), 0.008)
	OchreLandmarks.marking(site, TranslationServer.translate("Load 42"), tt * Transform3D(Basis(), Vector3(0, 0.655, 0.04)), 0.15, Color(0.28, 0.12, 0.08), 40.0)


## The stop's fuel tank, 9 m long along Z of t on three saddles: dished ends, plate seams, a manway
## and a railed walk on top, a vent stack, a fill line with its valves at the front end, a sight
## gauge and a stair ladder on the yard side (+X).
static func _fuel_tank(b: KitMesh.Builder, t: Transform3D, ruined: bool, st: String) -> void:
	var r: float = 2.3
	var cy: float = 2.6
	var shell: String = "rusty" if ruined else "paint:main"
	var along: Transform3D = t * KitMesh.xf(Vector3(0, cy, 0), Vector3(90, 0, 0))  # +Y of the lathe runs along the tank
	var prof := PackedVector3Array([Vector3(0, -4.95, 0)])
	for k: int in range(1, 7):
		var a: float = deg_to_rad(90.0 * k / 6.0)
		prof.append(Vector3(r * sin(a), -4.2 - 0.75 * cos(a), 0))
	for k: int in 7:
		var a: float = deg_to_rad(90.0 * k / 6.0)
		prof.append(Vector3(r * cos(a), 4.2 + 0.75 * sin(a), 0))
	b.add(shell, KitMesh.lathe(prof, 32), along)
	# Weld seams between the plates, and the straps that hold it down over the saddles.
	for y: float in [-4.2, -2.1, 0.0, 2.1, 4.2]:
		b.add(shell, _hoop(r, 0.022, 0.05), along * KitMesh.xf(Vector3(0, y, 0)))
	b.add("paint:accent", _hoop(r, 0.012, 0.55), along * KitMesh.xf(Vector3(0, 1.05, 0)))
	for y: float in [-3.3, 0.35, 3.3]:
		b.add("dark_steel", _hoop(r, 0.035, 0.16), along * KitMesh.xf(Vector3(0, y, 0)))
		var at: Transform3D = t * KitMesh.xf(Vector3(0, 0, y))
		b.box("concrete", Vector3(4.0, 0.45, 0.95), at * KitMesh.xf(Vector3(0, 0.22, 0)), 0.05)
		# A saddle: a web with a flange each side and ribs, up to the belly's curve.
		for sx: float in [-1.0, 1.0]:
			b.box("dark_steel", Vector3(0.09, 1.5, 0.5), at * KitMesh.xf(Vector3(sx * 1.55, 1.1, 0), Vector3(0, 0, sx * 6.0)), 0.015)
			b.box("dark_steel", Vector3(0.07, 0.62, 0.46), at * KitMesh.xf(Vector3(sx * 0.62, 0.72, 0)), 0.012)
			b.add("dark_steel", KitMesh.bolt(0.05, 0.08), at * KitMesh.xf(Vector3(sx * 1.8, 0.45, 0.3)))
			b.add("dark_steel", KitMesh.bolt(0.05, 0.08), at * KitMesh.xf(Vector3(sx * 1.8, 0.45, -0.3)))
		b.box("dark_steel", Vector3(3.3, 0.75, 0.06), at * KitMesh.xf(Vector3(0, 0.75, 0)), 0.012)
		b.box("dark_steel", Vector3(3.8, 0.06, 0.6), at * KitMesh.xf(Vector3(0, 0.47, 0)), 0.012)
	# On top: the manway with its bolted lid, the vent stack, and a grating walk with a rail.
	var top: float = cy + r
	b.box("dark_steel", Vector3(1.3, 0.06, 6.4), t * KitMesh.xf(Vector3(0.35, top + 0.12, 0.1)), 0.012)
	for z: float in [-2.9, -1.0, 1.0, 3.0]:
		b.box("dark_steel", Vector3(1.3, 0.3, 0.06), t * KitMesh.xf(Vector3(0.35, top - 0.03, z)), 0.0)
	if ruined:
		KitProps.railing(b, t, Vector3(0.95, top + 0.15, -3.05), Vector3(0.95, top + 0.15, 0.4), 1.0, "paint:rail", st)
	else:
		KitProps.railing(b, t, Vector3(0.95, top + 0.15, -3.05), Vector3(0.95, top + 0.15, 1.55), 1.0, "paint:rail", st)
		KitProps.railing(b, t, Vector3(0.95, top + 0.15, 2.45), Vector3(0.95, top + 0.15, 3.25), 1.0, "paint:rail", st)
	KitProps.railing(b, t, Vector3(-0.3, top + 0.15, -3.05), Vector3(0.95, top + 0.15, -3.05), 1.0, "paint:rail", st)
	var mw: Transform3D = t * KitMesh.xf(Vector3(-0.62, top - 0.12, 1.3))
	b.add(shell, KitMesh.lathe(PackedVector3Array([Vector3(0.42, 0, 0), Vector3(0.42, 0.34, 0), Vector3(0.53, 0.34, 0), Vector3(0.53, 0.47, 0), Vector3(0.48, 0.5, 0), Vector3(0, 0.53, 0)]), 18), mw)
	for k: int in 10:
		var a: float = TAU * k / 10.0
		b.add("dark_steel", KitMesh.bolt(0.03, 0.05), mw * KitMesh.xf(Vector3(cos(a) * 0.47, 0.49, sin(a) * 0.47)))
	b.tube("paint:pipe", PackedVector3Array([t * Vector3(-0.5, top - 0.1, -1.6), t * Vector3(-0.5, top + 1.5, -1.6), t * Vector3(-0.95, top + 1.5, -1.6), t * Vector3(-0.95, top + 1.2, -1.6)]), 0.07, 10, 0.2)
	# The end nearest the truck: the draw-off with two valves and a hose coupling, and a drain.
	var ez: float = -4.75
	b.tube("paint:pipe", PackedVector3Array([t * Vector3(-1.0, 1.35, -4.4), t * Vector3(-1.0, 1.35, ez - 0.55), t * Vector3(-1.5, 1.0, ez - 0.55), t * Vector3(-1.5, 1.0, ez + 0.15)]), 0.11, 12, 0.22)
	for z: float in [-0.12, -0.36]:
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.1, 0, 0), Vector3(0.2, 0, 0), Vector3(0.2, 0.05, 0), Vector3(0.1, 0.05, 0)]), 12), t * KitMesh.xf(Vector3(-1.0, 1.35, ez + z), Vector3(90, 0, 0)))
	b.box("paint:accent", Vector3(0.22, 0.24, 0.2), t * KitMesh.xf(Vector3(-1.0, 1.42, ez - 0.22)), 0.03)
	b.rod("steel", t * Vector3(-1.0, 1.5, ez - 0.22), t * Vector3(-1.0, 1.78, ez - 0.22), 0.02, 6)
	b.add("paint:accent", KitMesh.lathe(PackedVector3Array([Vector3(0.15, 0, 0), Vector3(0.18, 0.015, 0), Vector3(0.15, 0.03, 0), Vector3(0.12, 0.015, 0), Vector3(0.15, 0, 0)]), 16), t * KitMesh.xf(Vector3(-1.0, 1.76, ez - 0.22)))
	b.box("dark_steel", Vector3(0.3, 0.025, 0.03), t * KitMesh.xf(Vector3(-1.0, 1.775, ez - 0.22)), 0.0)
	# The sight gauge and the maker's plate on the yard side.
	b.box("dark_steel", Vector3(0.07, 2.0, 0.2), t * KitMesh.xf(Vector3(r + 0.05, cy, -2.7)), 0.02)
	b.box("glass", Vector3(0.04, 1.8, 0.09), t * KitMesh.xf(Vector3(r + 0.09, cy, -2.7)), 0.01)
	b.decal("label_scrap", Vector2(2.4, 0.65), t * KitMesh.xf(Vector3(r + 0.035, cy + 0.1, -0.85), Vector3(0, 90, 0)))
	KitProps.ladder(b, t * KitMesh.xf(Vector3(r + 0.25, 0.0, 2.0), Vector3(0, 90, 0)), top + 0.15)
	b.box("dark_steel", Vector3(1.75, 0.05, 0.75), t * KitMesh.xf(Vector3(1.75, top + 0.12, 2.0)), 0.01)
	for z: float in [1.62, 2.38]:
		b.rod("paint:rail", t * Vector3(0.95, top + 1.15, z), t * Vector3(r + 0.25, top + 1.15, z), 0.025, 6)
		b.rod("paint:rail", t * Vector3(r + 0.25, top + 0.1, z), t * Vector3(r + 0.25, top + 1.15, z), 0.025, 6)
	if ruined:
		# A torn seam patched long ago, and the lid of the manway thrown on the sand.
		b.box("rusty", Vector3(0.05, 1.1, 1.3), t * KitMesh.xf(Vector3(r * cos(0.5) + 0.02, cy + r * sin(0.5), 3.1), Vector3(0, 0, rad_to_deg(0.5))), 0.01)
	else:
		b.box("trim:warm", Vector3(0.1, 0.12, 0.22), t * KitMesh.xf(Vector3(0.95, top + 1.22, 3.25)), 0.02)


## A band of width w standing `out` proud of a cylinder of radius r, centred on y = 0.
static func _hoop(r: float, out: float, w: float) -> Array:
	return KitMesh.lathe(PackedVector3Array([Vector3(r - 0.02, -w * 0.5, 0), Vector3(r + out, -w * 0.5, 0), Vector3(r + out, w * 0.5, 0), Vector3(r - 0.02, w * 0.5, 0)]), 32)


## The fuel island: a kerbed island with three pumps under a two-bay canopy on three columns, on
## a concrete apron. Ruined: the south-east bay has come down on its own column, a pump lies over,
## sand has blown in under the fallen roof, slabs are missing from the apron.
static func _fuel_island(site: Node3D, b: KitMesh.Builder, tb: OchreProps.Batch, marks: SurfaceTool, f: Transform3D, stage: int) -> void:
	var ruined: bool = stage <= 1
	var top: float = 5.9
	var X := func(p: Vector3, r: Vector3 = Vector3.ZERO) -> Transform3D: return f * KitMesh.xf(p, r)
	# The apron: 30 x 17 m of concrete slabs lying on the sand, a few gone while ruined.
	OchreSites.apron(site, f, Vector2(15.0, 8.5), 2.5, OchreSites.mat("apron"), func(ix: int, iz: int, nx: int, nz: int) -> bool:
		var edge: bool = ix == 0 or iz == 0 or ix == nx - 1 or iz == nz - 1
		var h: int = (ix * 7 + iz * 13 + ix * iz * 3) % 11
		return not ((edge and h < (5 if ruined else 2)) or (ruined and h == 7)))
	for k: int in 7:  # joints
		var jx: float = -15.0 + k * 5.0
		OchreSites.mark_ribbon(marks, PackedVector2Array([_xz(f * Vector3(jx, 0, -8.3)), _xz(f * Vector3(jx, 0, 8.3))]), 0.05, Color(0.2, 0.15, 0.12, 0.55), 0.0, 0.05)
	for k: int in 3:
		var jz: float = -5.0 + k * 5.0
		OchreSites.mark_ribbon(marks, PackedVector2Array([_xz(f * Vector3(-14.8, 0, jz)), _xz(f * Vector3(14.8, 0, jz))]), 0.05, Color(0.2, 0.15, 0.12, 0.55), 0.0, 0.05)
	# Oil: where engines idled in the two lanes, and a long old spill running off the island.
	var oil := Color(0.07, 0.055, 0.05, 0.78)
	var n_oil: int = 0
	for spot: Array in [[-6.5, 3.0, 1.5], [-2.0, 3.4, 1.0], [3.5, 2.7, 1.8], [8.5, 3.2, 1.1], [-5.0, -3.1, 1.3], [0.5, -2.8, 1.9], [6.0, -3.3, 1.2], [11.5, -2.6, 0.9], [-9.5, 0.9, 1.1]]:
		n_oil += 1
		OchreSites.mark_blot(marks, _xz(f * Vector3(spot[0], 0, spot[1])), float(spot[2]), oil, 500 + n_oil, 0.06)
	OchreSites.mark_ribbon(marks, PackedVector2Array([_xz(f * Vector3(2.0, 0, 1.0)), _xz(f * Vector3(3.6, 0, 4.2)), _xz(f * Vector3(6.2, 0, 7.6)), _xz(f * Vector3(7.0, 0, 10.5))]), 0.3, Color(0.11, 0.08, 0.06, 0.5), 2.5, 0.06)
	# The island and its bollards.
	b.box("concrete", Vector3(17.6, 0.3, 1.8), X.call(Vector3(0, 0.15, 0)), 0.08)
	for sx: float in [-9.3, 9.3]:
		for sz: float in [-0.55, 0.55]:
			b.cyl("hazard", 0.16, 1.1, X.call(Vector3(sx, 0, sz), Vector3(0, 0, 14.0 if ruined and sx > 0.0 and sz > 0.0 else 0.0)), 0.03, 8)
	# Columns: three I-posts on base blocks, a cross-head under the roof.
	for cx: float in [-6.5, 0.0, 6.5]:
		b.box("concrete", Vector3(1.0, 0.5, 1.0), X.call(Vector3(cx, 0.5, 0)), 0.06)
		if ruined and cx > 1.0:
			b.box("rusty", Vector3(0.5, 1.3, 0.5), X.call(Vector3(cx, 1.2, 0), Vector3(0, 0, -11.0)), 0.03)
			b.box("rusty", Vector3(0.5, 4.3, 0.5), X.call(Vector3(9.4, 0.42, -2.9), Vector3(86.0, 62.0, 0)), 0.03)
			continue
		b.box("paint:pole", Vector3(0.5, top - 0.7, 0.5), X.call(Vector3(cx, 0.7 + (top - 0.7) * 0.5, 0)), 0.04)
		b.box("dark_steel", Vector3(0.7, 0.3, 3.4), X.call(Vector3(cx, top - 0.16, 0)), 0.04)
		for sz: float in [-1.0, 1.0]:
			b.rod("dark_steel", f * Vector3(cx, top - 1.5, sz * 0.2), f * Vector3(cx, top - 0.3, sz * 1.6), 0.07, 6)
	# The roof, a bay each side of the middle column: deck, a coloured fascia, ribs, light strips.
	for bay: int in 2:
		var sx: float = -1.0 if bay == 0 else 1.0
		var down: bool = ruined and bay == 1
		var hinge: Transform3D = f * KitMesh.xf(Vector3(0, top, 0), Vector3(1.5 if down else 0.0, 0, -33.5 if down else (1.2 if ruined else 0.0)))
		b.box("paint:main", Vector3(10.0, 0.5, 9.2), hinge * KitMesh.xf(Vector3(sx * 5.0, 0.25, 0)), 0.06)
		b.box("paint:accent" if not ruined else "rusty", Vector3(10.06, 0.2, 9.26), hinge * KitMesh.xf(Vector3(sx * 5.0, 0.3, 0)), 0.03)
		for k: int in 3:
			b.box("dark_steel", Vector3(0.22, 0.26, 8.8), hinge * KitMesh.xf(Vector3(sx * (1.6 + k * 3.4), -0.12, 0)), 0.03)
		for sz: float in [-1.0, 1.0]:
			b.box("dark_steel", Vector3(9.6, 0.2, 0.2), hinge * KitMesh.xf(Vector3(sx * 5.0, -0.1, sz * 4.3)), 0.03)
			for k: int in 2:
				b.box("dark_steel", Vector3(1.9, 0.1, 0.5), hinge * KitMesh.xf(Vector3(sx * (3.0 + k * 4.2), -0.05, sz * 2.7)), 0.02)
				b.box("trim:warm", Vector3(1.7, 0.04, 0.34), hinge * KitMesh.xf(Vector3(sx * (3.0 + k * 4.2), -0.11, sz * 2.7)), 0.01)
	if ruined:
		# Sand blown in under the fallen bay, banked against its edge.
		for d: Array in [[7.6, 0.6, 3.6, 1.15, 3.0], [9.6, 3.0, 3.0, 0.8, 2.4], [9.2, -2.8, 3.2, 0.9, 2.6], [5.4, -1.2, 2.6, 0.7, 2.2], [11.0, 0.2, 2.8, 0.6, 3.4]]:
			var dp: Vector3 = f * Vector3(d[0], -0.35, d[1])
			tb.add(OchreProps.boulder(8 + int(d[0]) % 3), Transform3D(Basis(Vector3.UP, float(d[0])) * Basis.from_scale(Vector3(d[2], d[3], d[4])), dp), rock_mat(), SAND)
	else:
		b.lights.append({"pos": f * Vector3(-4.6, top - 0.9, 0), "color": KitMat.GLOW["warm"], "range": 13.0, "energy": 1.7})
		b.lights.append({"pos": f * Vector3(4.6, top - 0.9, 0), "color": KitMat.GLOW["warm"], "range": 13.0, "energy": 1.7})
	# The pumps: tall truck pumps, a meter window each side, a hose when the stop is awake.
	for k: int in 3:
		var px: float = [-4.4, -1.9, 2.7][k]
		var over: bool = ruined and k == 2
		var pt: Transform3D = X.call(Vector3(px, 0.3, 0), Vector3(0, 0, 0)) if not over else X.call(Vector3(px + 0.5, 0.75, 1.5), Vector3(84.0, 20.0, 0))
		b.box("dark_steel", Vector3(1.3, 0.24, 0.95), pt * KitMesh.xf(Vector3(0, 0.12, 0)), 0.04)
		b.box("paint:accent", Vector3(1.1, 1.5, 0.74), pt * KitMesh.xf(Vector3(0, 0.99, 0)), 0.06)
		b.box("paint:main", Vector3(1.18, 0.72, 0.8), pt * KitMesh.xf(Vector3(0, 2.1, 0)), 0.07)
		b.box("dark_steel", Vector3(1.24, 0.1, 0.86), pt * KitMesh.xf(Vector3(0, 2.5, 0)), 0.03)
		for sz: float in [-1.0, 1.0]:
			b.box("glass", Vector3(0.74, 0.36, 0.05), pt * KitMesh.xf(Vector3(0, 2.12, sz * 0.4)), 0.01)
			b.box("dark_steel", Vector3(0.16, 0.5, 0.14), pt * KitMesh.xf(Vector3(0.36, 1.2, sz * 0.4)), 0.03)
			if not ruined:
				b.tube("rubber", PackedVector3Array([pt * Vector3(-0.3, 1.74, sz * 0.4), pt * Vector3(-0.2, 0.7, sz * 0.72), pt * Vector3(0.36, 1.1, sz * 0.5)]), 0.045, 6, 0.3)
	OchreSites._avoid.append([Vector2(STOP_AT.x, STOP_AT.z), 12.0])
	for k: int in 5:
		var lane: Vector3 = f * Vector3(14.0 + k * 6.0, 0, 0)
		OchreSites._avoid.append([Vector2(lane.x, lane.z), 6.5])
	for q: Vector3 in [Vector3(-13.0, 0, -3.0), Vector3(-19.0, 0, -11.0), Vector3(-21.0, 0, -19.0)]:
		var w: Vector3 = f * q
		OchreSites._avoid.append([Vector2(w.x, w.z), 6.5])


## The diner and office: a tin shack on a concrete footing, a door and two windows to the lane,
## a red tin roof, an awning on two posts, the stop's number on a board above the eaves.
static func _diner(site: Node3D, b: KitMesh.Builder, at: Vector3, yaw: float, stage: int) -> void:
	var ruined: bool = stage <= 1
	var base: float = 0.0
	for c: Vector2 in [Vector2(-4.8, -2.8), Vector2(4.8, -2.8), Vector2(4.8, 3.6), Vector2(-4.8, 3.6), Vector2.ZERO]:
		var w: Vector3 = Transform3D(Basis(Vector3.UP, yaw), at) * Vector3(c.x, 0, c.y)
		base = maxf(base, OchreSites.ground_y(w.x, w.z))
	base += 0.28
	var t := Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, base, at.z))
	var X := func(p: Vector3, r: Vector3 = Vector3.ZERO) -> Transform3D: return t * KitMesh.xf(p, r)
	var w_: float = 8.6
	var d_: float = 4.6
	var h_: float = 3.0
	b.box("concrete", Vector3(w_ + 0.8, 1.6, d_ + 0.8), X.call(Vector3(0, -0.8, 0)), 0.08)
	b.box("concrete", Vector3(2.4, 1.4, 1.3), X.call(Vector3(0.6, -0.86, d_ * 0.5 + 0.9)), 0.06)
	b.box("dark_steel", Vector3(w_ - 0.3, h_ - 0.1, d_ - 0.3), X.call(Vector3(0, h_ * 0.5, 0)), 0.05)
	var wall: Dictionary = {"panel": Vector2(1.08, 1.5), "key": "paint:main", "depth": 0.14, "bolts": false,
		"missing": 0.1 if ruined else 0.0, "tilt": 1.0 if ruined else 0.0, "patch": 0.14 if stage == 2 or stage == 3 else 0.0}
	KitMesh.panel_wall(b, w_, h_, X.call(Vector3(-w_ * 0.5, 0, d_ * 0.5)), wall)
	KitMesh.panel_wall(b, w_, h_, X.call(Vector3(w_ * 0.5, 0, -d_ * 0.5), Vector3(0, 180, 0)), wall)
	KitMesh.panel_wall(b, d_, h_, X.call(Vector3(w_ * 0.5, 0, d_ * 0.5), Vector3(0, 90, 0)), wall)
	KitMesh.panel_wall(b, d_, h_, X.call(Vector3(-w_ * 0.5, 0, -d_ * 0.5), Vector3(0, -90, 0)), wall)
	# Door and windows on the lane side.
	var zf: float = d_ * 0.5 + 0.1
	b.box("dark_steel", Vector3(1.26, 2.3, 0.1), X.call(Vector3(0.6, 1.15, zf)), 0.02)
	b.box("paint:accent", Vector3(1.06, 2.14, 0.12), X.call(Vector3(0.6 + (0.25 if ruined else 0.0), 1.09, zf + (0.2 if ruined else 0.03)), Vector3(0, -28.0 if ruined else 0.0, 0)), 0.03)
	for wx: float in [-2.6, 3.0]:
		b.box("dark_steel", Vector3(2.0, 1.2, 0.1), X.call(Vector3(wx, 1.85, zf)), 0.02)
		b.box("glass", Vector3(1.8, 1.0, 0.06), X.call(Vector3(wx, 1.85, zf + 0.05)), 0.01)
		b.box("dark_steel", Vector3(0.06, 1.0, 0.08), X.call(Vector3(wx, 1.85, zf + 0.06)), 0.01)
		b.box("paint:main", Vector3(2.1, 0.08, 0.3), X.call(Vector3(wx, 1.2, zf + 0.12)), 0.02)
	# Roof: one slope of tin, back to front, proud of the walls all round.
	var roof: Transform3D = X.call(Vector3(0, h_ + 0.42, 0), Vector3(6.5, 0, 0))
	b.box("paint:accent" if not ruined else "rusty", Vector3(w_ + 1.0, 0.1, d_ + 1.3), roof, 0.03)
	for k: int in 9:
		b.box("paint:accent" if not ruined else "rusty", Vector3(0.09, 0.07, d_ + 1.3), roof * KitMesh.xf(Vector3(-w_ * 0.5 - 0.3 + k * (w_ + 0.6) / 8.0, 0.08, 0)), 0.02)
	b.box("dark_steel", Vector3(w_ + 0.2, 0.5, 0.16), X.call(Vector3(0, h_ + 0.2, -d_ * 0.5 + 0.1)), 0.03)
	# The awning over the door and its two posts (hanging by one edge while ruined).
	var aw: Transform3D = X.call(Vector3(0.6, h_ - 0.25, zf + 0.05), Vector3(11.0, 0, 0)) if not ruined else X.call(Vector3(0.6, h_ - 0.3, zf + 0.05), Vector3(68.0, 0, 3.0))
	b.box("paint:accent" if not ruined else "rusty", Vector3(4.4, 0.07, 2.2), aw * KitMesh.xf(Vector3(0, 0, 1.1)), 0.02)
	for sx: float in [-2.0, 2.0]:
		if ruined and sx > 0.0:
			b.rod("dark_steel", t * Vector3(0.6 + sx, -0.7, zf + 2.3), t * Vector3(0.6 + sx + 1.6, -0.55, zf + 3.4), 0.05, 6)
		else:
			b.rod("dark_steel", t * Vector3(0.6 + sx, -1.2, zf + 2.05), t * Vector3(0.6 + sx, h_ - 0.7, zf + 2.05), 0.05, 6)
	# The board above the eaves.
	var bd: Transform3D = X.call(Vector3(-1.4, h_ + 1.25, d_ * 0.5 - 0.5), Vector3(0, 0, -7.0 if ruined else 0.0))
	b.box("paint:main", Vector3(3.6, 1.1, 0.12), bd, 0.03)
	b.box("paint:accent", Vector3(3.7, 0.12, 0.14), bd * KitMesh.xf(Vector3(0, -0.55, 0)), 0.02)
	for sx: float in [-1.4, 1.4]:
		b.rod("dark_steel", bd * Vector3(sx, -0.5, -0.05), bd * Vector3(sx, -1.25, -0.25), 0.04, 6)
	OchreLandmarks.marking(site, "OH-7", bd * Transform3D(Basis(), Vector3(0, -0.02, 0.07)), 0.8, Color(0.33, 0.1, 0.07) if not ruined else Color(0.3, 0.2, 0.16), 160.0)
	# A bench by the door, a gas bottle, the cooler on the end wall.
	b.box("dark_steel", Vector3(1.9, 0.08, 0.45), X.call(Vector3(-2.6, 0.45, zf + 0.5), Vector3(0, 0, 9.0 if ruined else 0.0)), 0.02)
	for sx: float in [-0.8, 0.8]:
		b.box("dark_steel", Vector3(0.08, 0.45, 0.4), X.call(Vector3(-2.6 + sx, 0.22, zf + 0.5)), 0.02)
	b.cyl("paint:pipe", 0.2, 1.1, X.call(Vector3(3.9, 0.0, zf + 0.3)), 0.05, 10)
	b.box("paint:main", Vector3(0.7, 0.9, 1.2), X.call(Vector3(w_ * 0.5 + 0.42, 1.9, -0.6)), 0.06)
	b.box("dark_steel", Vector3(0.06, 0.7, 1.0), X.call(Vector3(w_ * 0.5 + 0.79, 1.9, -0.6)), 0.01)
	if not ruined:
		b.box("trim:warm", Vector3(0.5, 0.06, 0.2), X.call(Vector3(0.6, h_ - 0.42, zf + 0.5)), 0.01)
		b.lights.append({"pos": t * Vector3(0.6, h_ - 0.7, zf + 1.4), "color": KitMat.GLOW["warm"], "range": 9.0, "energy": 1.4})
	OchreSites._avoid.append([Vector2(at.x, at.z), 8.5])


## A haul tyre lying on its side at `t` (origin at the middle of its lower face).
static func _tyre(tb: OchreProps.Batch, t: Transform3D, r: float = TYRE_R, w: float = TYRE_W) -> void:
	var key: String = "ochre_tyre_%.2f_%.2f" % [r, w]
	if not OchreProps._cache.has(key):
		var r0: float = r * 0.52
		var prof := PackedVector3Array([Vector3(r0, w * 0.14, 0), Vector3(r0 + r * 0.07, 0.0, 0), Vector3(r * 0.9, 0.0, 0), Vector3(r, w * 0.12, 0),
			Vector3(r, w * 0.88, 0), Vector3(r * 0.9, w, 0), Vector3(r0 + r * 0.07, w, 0), Vector3(r0, w * 0.86, 0), Vector3(r0, w * 0.14, 0)])
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		OchreProps.put(st, OchreProps._prim_mesh(KitMesh.lathe(prof, 22), Vector3.ZERO), Transform3D.IDENTITY, Color.WHITE)
		for g: int in 16:  # tread lugs
			var a: float = TAU * g / 16.0
			OchreProps.put(st, OchreProps.kbox(Vector3(0.22, w * 0.8, 0.5)), Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * (r + 0.04), w * 0.5, sin(a) * (r + 0.04))), Color.WHITE)
		st.generate_normals()
		OchreProps._cache[key] = st.commit()
	tb.add(OchreProps._cache[key], t, OchreSites.mat("rubber"))


## Spare haul tyres, each taller than a doorway across: three stacked and one leaning on the
## stack once the stop is awake; ruined, thrown about, sunk in the sand and gone flat.
static func _tyre_stack(b: KitMesh.Builder, tb: OchreProps.Batch, at: Vector3, stage: int) -> void:
	var y: float = OchreSites.ground_y(at.x, at.z)
	if stage <= 1:
		_tyre(tb, Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, deg_to_rad(5.0)) * Basis.from_scale(Vector3(1.0, 0.8, 1.0)), at + Vector3(0, y - 0.75, 0)))
		_tyre(tb, Transform3D(Basis(Vector3.UP, 1.9) * Basis(Vector3.RIGHT, deg_to_rad(24.0)) * Basis.from_scale(Vector3(1.0, 0.85, 1.0)), at + Vector3(2.6, y + 0.3, 1.9)))
		var far: Vector3 = at + Vector3(-1.5, 0, 9.0)
		_tyre(tb, Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, deg_to_rad(-7.0)), far + Vector3(0, OchreSites.ground_y(far.x, far.z) - 1.05, 0)))
		# One still on edge, sunk to the rim and sagging.
		_tyre(tb, Transform3D(Basis(Vector3.UP, 2.5) * Basis(Vector3.RIGHT, deg_to_rad(83.0)) * Basis.from_scale(Vector3(1.0, 1.0, 0.86)), at + Vector3(-4.6, y + TYRE_R * 0.68, -3.4)))
		tb.add(OchreProps.boulder(9), Transform3D(Basis.from_scale(Vector3(4.6, 0.9, 3.6)), at + Vector3(1.2, y - 0.3, 0.8)), rock_mat(), SAND)
		tb.add(OchreProps.boulder(8), Transform3D(Basis.from_scale(Vector3(3.2, 0.8, 2.6)), at + Vector3(-4.8, y - 0.3, -3.0)), rock_mat(), SAND)
	else:
		for k: int in 3:
			_tyre(tb, Transform3D(Basis(Vector3.UP, 0.5 + k * 0.7), at + Vector3(0.16 * k, y - 0.12 + k * TYRE_W, -0.12 * k)))
		_tyre(tb, Transform3D(Basis(Vector3.UP, 2.3) * Basis(Vector3.RIGHT, deg_to_rad(78.0)), at + Vector3(-3.5, y + TYRE_R * 0.96, -3.3)))
		_tyre(tb, Transform3D(Basis(Vector3.UP, 1.1), at + Vector3(2.0, OchreSites.ground_y(at.x + 2.0, at.z + 7.4) - 0.12, 7.4)))
		# Chocks under the leaning one, a rack of tyre irons.
		for sx: float in [-1.0, 1.0]:
			b.box("hazard", Vector3(0.9, 0.5, 0.5), KitMesh.xf(at + Vector3(-3.5 + sx * 2.2, y + 0.2, -3.6 - sx * 1.9), Vector3(0, -40, 0)), 0.05)
	OchreSites._avoid.append([Vector2(at.x, at.z + 2.0), 10.0])


## Ruts: OH-7's own, twice as wide as a road, running back from its rear wheels to the edge of
## the stop (it drove in and never drove out), and the road trucks' lane each side of the island,
## in from the south-east and away north past the tank.
static func _stop_tracks(marks: SurfaceTool, f: Transform3D, tf: Transform3D, stage: int) -> void:
	var rut := Color(0.36, 0.2, 0.13, 0.62 if stage <= 1 else 0.55)
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for k: int in 9:
			var back: float = 4.0 + k * 3.4
			pts.append(_xz(tf * Vector3(-back, 0, side * 5.05 + sin(back * 0.09) * 1.3)))
		OchreSites.mark_ribbon(marks, _smooth(pts), 1.05, rut, 5.0)
		OchreSites.mark_ribbon(marks, _smooth(pts), 0.16, Color(0.3, 0.17, 0.11, 0.5), 5.0, 0.06)
	for lane: float in [-2.95, 2.95]:
		for side: float in [-0.92, 0.92]:
			var z: float = lane + side
			var pts := PackedVector2Array([_xz(f * Vector3(39.0, 0, z + 1.5)), _xz(f * Vector3(30.0, 0, z + 0.4)), _xz(f * Vector3(16.0, 0, z)), _xz(f * Vector3(-7.0, 0, z)),
				_xz(f * Vector3(-12.0, 0, z - 2.2)), _xz(f * Vector3(-16.5, 0, z - 7.0)), _xz(f * Vector3(-19.5, 0, z - 13.5)), _xz(f * Vector3(-21.0, 0, z - 20.0))])
			OchreSites.mark_ribbon(marks, _smooth(pts), 0.3, Color(0.33, 0.2, 0.14, 0.46), 6.0)


static func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## Two passes of corner cutting: a polyline's corners become curves.
static func _smooth(pts: PackedVector2Array, passes: int = 2) -> PackedVector2Array:
	var out: PackedVector2Array = pts
	for _p: int in passes:
		var nxt := PackedVector2Array([out[0]])
		for k: int in out.size() - 1:
			nxt.append(out[k].lerp(out[k + 1], 0.25))
			nxt.append(out[k].lerp(out[k + 1], 0.75))
		nxt.append(out[out.size() - 1])
		out = nxt
	return out


# --- Old Haul Depot ---------------------------------------------------------------------------------------

## The rail spur's line (site-local): north-south, east of the silo, clear of the gallery's legs.
const SPUR_X: float = 24.7
const SPUR_Z0: float = -39.0
const SPUR_Z1: float = -5.5
const GAUGE: float = 1.5
const TIMBER: String = "paint:#4d3a2b"


## What makes the home base a haul depot and not just a yard with a silo (all scenery, all outside
## the start yard's |x|, |z| < 11 m, none of it on a build spot or in the lane north):
##   - the gate on the haul road north of the pad: two lattice posts and the depot's name board;
##   - a rail spur past the silo with two ore carts, and the loading conveyor from the silo's
##     hopper out over the track;
##   - the frame of the depot's shed north-east of the yard, by the spots the player's own
##     buildings take, with stacked sleepers and drums under it.
## Ruined: the name board hangs by one end, the conveyor's head is down on the track, a cart lies
## off the rails with its ore spilled, the shed is bare ribs. Woken: board up and lit, conveyor
## and carts in line, half the shed's roof sheeted, a lamp under it.
static func depot_works(site: Node3D, b: KitMesh.Builder, stage: int) -> void:
	_depot_gate(site, b, stage)
	_depot_spur(site, b, stage)
	_depot_conveyor(b, stage)
	_depot_shed(site, b, stage)


static func _depot_gate(site: Node3D, b: KitMesh.Builder, stage: int) -> void:
	var ruined: bool = stage <= 1
	var gz: float = -15.6
	var half: float = 5.6
	var h: float = 7.4
	for sx: float in [-1.0, 1.0]:
		var lean := Vector3(0, 0, -3.0 if ruined and sx > 0.0 else 0.0)
		var pt: Transform3D = KitMesh.xf(Vector3(sx * half, 0, gz), lean)
		b.box("concrete", Vector3(2.0, 0.7, 2.0), KitMesh.xf(Vector3(sx * half, 0.3, gz)), 0.08)
		OchreLandmarks.lattice(b, pt * KitMesh.xf(Vector3(0, 0.6, 0)), h - 0.6, 0.62, 0.45, 5, "paint:pole", "paint:accent" if not ruined else "rusty", 0.08)
		b.box("dark_steel", Vector3(1.3, 0.16, 1.3), pt * KitMesh.xf(Vector3(0, h + 0.05, 0)), 0.03)
		# A boom barrier on each post, swung open along the road.
		b.box("hazard", Vector3(0.16, 0.16, 4.4), pt * KitMesh.xf(Vector3(-sx * 0.9, 1.25, -2.0), Vector3(-4.0 if ruined else 0.0, 12.0 * sx, 0)), 0.03)
		b.box("dark_steel", Vector3(0.3, 1.3, 0.3), pt * KitMesh.xf(Vector3(-sx * 0.9, 0.65, 0.0)), 0.04)
		for k: int in 2:
			b.cyl("hazard", 0.16, 0.9, KitMesh.xf(Vector3(sx * (half + 2.2 + k * 1.6), 0, gz + 0.4 + k * 0.5), Vector3(0, 0, 8.0 * sx if ruined and k == 1 else 0.0)), 0.03, 8)
		OchreSites._avoid.append([Vector2(sx * half, gz), 3.5])
	# The beam and the name board (a truss between the post heads, the board hung under it).
	var drop: Transform3D = KitMesh.xf(Vector3(-half, h - 0.2, gz), Vector3(0, 0, -24.0)) if ruined else KitMesh.xf(Vector3(-half, h - 0.2, gz))
	for dy: float in [0.0, 0.9]:
		if ruined and dy > 0.1:
			continue
		b.rod("paint:pole", Vector3(-half, h - 0.2 + dy, gz), Vector3(half, h - 0.2 + dy, gz), 0.09, 8)
	if not ruined:
		for k: int in 8:
			var x0: float = -half + k * half * 0.25
			b.rod("paint:pole", Vector3(x0, h - 0.2 + (0.9 if k % 2 == 0 else 0.0), gz), Vector3(x0 + half * 0.25, h - 0.2 + (0.0 if k % 2 == 0 else 0.9), gz), 0.045, 6)
	var bw: float = half * 2.0 - 1.6
	var board: Transform3D = drop * KitMesh.xf(Vector3(half, -1.15, 0))
	b.box("paint:accent" if not ruined else "rusty", Vector3(bw + 0.24, 1.74, 0.16), board, 0.05)
	b.box("paint:main", Vector3(bw, 1.5, 0.22), board, 0.04)
	for sx: float in [-1.0, 1.0]:
		b.rod("dark_steel", board * Vector3(sx * (bw * 0.5 - 0.5), 0.8, 0), board * Vector3(sx * (bw * 0.5 - 0.5), 1.2, 0), 0.04, 6)
		for sy: float in [-0.6, 0.6]:
			b.add("dark_steel", KitMesh.bolt(0.06, 0.05), board * KitMesh.xf(Vector3(sx * (bw * 0.5 - 0.22), sy, 0.11), Vector3(90, 0, 0)))
	var title: String = TranslationServer.translate(str(HubPlan.entry("ochre", 0).get("name", "Old Haul Depot"))).to_upper()
	var ink := Color(0.33, 0.1, 0.07) if not ruined else Color(0.34, 0.24, 0.19)
	# Measured, not guessed from the number of letters: "VIEUX DÉPÔT DE TRANSPORT" ran over the end of the board.
	var wide: float = UITheme.face("bold", 2).get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x / 96.0
	var th: float = minf(0.98, (bw - 1.1) / maxf(wide, 1.0))
	OchreLandmarks.marking(site, title, board * Transform3D(Basis(), Vector3(0, -0.04, 0.12)), th, ink, 420.0)
	OchreLandmarks.marking(site, title, board * Transform3D(Basis(Vector3.UP, PI), Vector3(0, -0.04, -0.12)), th, ink, 420.0)
	if not ruined:
		for sx: float in [-0.5, 0.5]:
			b.box("dark_steel", Vector3(0.5, 0.14, 0.4), KitMesh.xf(Vector3(sx * bw * 0.6, h - 0.5, gz + 0.5)), 0.03)
			b.rod("dark_steel", Vector3(sx * bw * 0.6, h - 0.2, gz), Vector3(sx * bw * 0.6, h - 0.46, gz + 0.5), 0.035, 6)  # its arm
			b.box("trim:warm", Vector3(0.4, 0.04, 0.3), KitMesh.xf(Vector3(sx * bw * 0.6, h - 0.59, gz + 0.5)), 0.01)
		b.lights.append({"pos": Vector3(0, h - 1.4, gz + 2.2), "color": KitMat.GLOW["warm"], "range": 13.0, "energy": 1.6})


static func _depot_spur(site: Node3D, b: KitMesh.Builder, stage: int) -> void:
	var ruined: bool = stage <= 1
	var st: String = OchreSites.kit_state(stage)
	# The bed: a strip of ballast lying on the sand.
	var mid := Vector3(SPUR_X, 0, (SPUR_Z0 + SPUR_Z1) * 0.5)
	OchreSites.apron(site, Transform3D(Basis(), mid), Vector2(1.9, (SPUR_Z1 - SPUR_Z0) * 0.5 + 0.6), 1.9, OchreSites.mat("ballast"))
	# Sleepers and rails follow the ground; too low to be a wall, so they do not collide.
	var r := KitMesh.Builder.new(4170 + stage, OchreSites.KIT_PALETTE, st)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4171
	var z: float = SPUR_Z0
	while z <= SPUR_Z1:
		var gone: bool = ruined and rng.randf() < 0.12
		var skew: float = rng.randf_range(-9.0, 9.0) if ruined and rng.randf() < 0.3 else rng.randf_range(-1.0, 1.0)
		if not gone:
			r.box(TIMBER, Vector3(2.4, 0.16, 0.26), KitMesh.xf(Vector3(SPUR_X, OchreSites.ground_y(SPUR_X, z) + 0.1, z), Vector3(0, skew, 0)), 0.03)
		z += 0.78
	for sx: float in [-1.0, 1.0]:
		var x: float = SPUR_X + sx * GAUGE * 0.5
		var z0: float = SPUR_Z0
		while z0 < SPUR_Z1 - 0.01:
			var z1: float = minf(z0 + 2.6, SPUR_Z1)
			var p0 := Vector3(x, OchreSites.ground_y(x, z0) + 0.26, z0)
			var p1 := Vector3(x, OchreSites.ground_y(x, z1) + 0.26, z1)
			r.rod("dark_steel", p0, p1, 0.075, 5)
			z0 = z1
	OchreLandmarks.commit(site, r, stage, "DepotRail", {}, false)
	# The buffer stop at the yard end.
	var by: float = OchreSites.ground_y(SPUR_X, SPUR_Z1 + 0.6)
	for sx: float in [-1.0, 1.0]:
		b.box("dark_steel", Vector3(0.24, 1.3, 0.24), KitMesh.xf(Vector3(SPUR_X + sx * GAUGE * 0.5, by + 0.65, SPUR_Z1 + 0.5)), 0.03)
		b.rod("dark_steel", Vector3(SPUR_X + sx * GAUGE * 0.5, by + 1.2, SPUR_Z1 + 0.5), Vector3(SPUR_X + sx * GAUGE * 0.5, by + 0.1, SPUR_Z1 + 2.0), 0.07, 6)
	b.box("hazard", Vector3(2.5, 0.42, 0.3), KitMesh.xf(Vector3(SPUR_X, by + 1.05, SPUR_Z1 + 0.4), Vector3(0, 0, 5.0 if ruined else 0.0)), 0.04)
	# Spare sleepers stacked by the buffer, criss-cross.
	_sleeper_stack(b, Vector3(SPUR_X + 4.1, OchreSites.ground_y(SPUR_X + 4.1, -9.0), -9.0), 20.0, 4, ruined)
	# The carts: one under the loading chute, one coupled behind it. Ruined, the second lies on
	# its side east of the track, its load spilled.
	var ore := OchreProps.Batch.new()
	_ore_cart(b, ore, Transform3D(Basis(), Vector3(SPUR_X, OchreSites.ground_y(SPUR_X, -16.7) + 0.34, -16.7)), true)
	if ruined:
		var off := Vector3(SPUR_X + 3.6, 0, -11.6)
		_ore_cart(b, ore, Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, deg_to_rad(-96.0)), off + Vector3(0, OchreSites.ground_y(off.x, off.z) + 1.0, 0)), false)
		for k: int in 6:
			var sp: Vector3 = off + Vector3(1.4 + (k % 3) * 0.9, 0, -1.2 + k * 0.55)
			ore.add(OchreProps.boulder(3 + k % 4), Transform3D(Basis(Vector3.UP, k * 1.3) * Basis.from_scale(Vector3.ONE * (0.5 - 0.05 * (k % 3))), Vector3(sp.x, OchreSites.ground_y(sp.x, sp.z) + 0.1, sp.z)), rock_mat(), STRATA[k % 3].darkened(0.25))
	else:
		_ore_cart(b, ore, Transform3D(Basis(), Vector3(SPUR_X, OchreSites.ground_y(SPUR_X, -12.9) + 0.34, -12.9)), false)
		b.rod("dark_steel", Vector3(SPUR_X, OchreSites.ground_y(SPUR_X, -15.1) + 0.9, -15.1), Vector3(SPUR_X, OchreSites.ground_y(SPUR_X, -14.5) + 0.9, -14.5), 0.06, 6)
	for mi: MeshInstance3D in ore.flush(site, true, 500.0):
		mi.set_meta("no_collide", true)
	var zz: float = SPUR_Z0
	while zz <= SPUR_Z1 + 2.0:
		OchreSites._avoid.append([Vector2(SPUR_X, zz), 4.2])
		zz += 4.0


## A side-tipping ore cart at `t` (origin on the rail head between the wheels, length along Z).
static func _ore_cart(b: KitMesh.Builder, ore: OchreProps.Batch, t: Transform3D, loaded: bool) -> void:
	b.box("dark_steel", Vector3(1.3, 0.2, 3.0), t * KitMesh.xf(Vector3(0, 0.5, 0)), 0.03)
	for sz: float in [-0.95, 0.95]:
		b.cyl("dark_steel", 0.07, 1.8, t * KitMesh.xf(Vector3(0.9, 0.3, sz), Vector3(0, 0, 90)), 0.01, 6)
		for sx: float in [-1.0, 1.0]:
			b.cyl("steel", 0.3, 0.14, t * KitMesh.xf(Vector3(sx * GAUGE * 0.5 + 0.07, 0.3, sz), Vector3(0, 0, 90)), 0.03, 12)
		b.box("dark_steel", Vector3(0.14, 0.9, 0.14), t * KitMesh.xf(Vector3(0, 1.0, sz * 1.5)), 0.02)
		b.box("dark_steel", Vector3(0.34, 0.2, 0.3), t * KitMesh.xf(Vector3(0, 0.62, sz * 1.72)), 0.03)
	# The tub: a V of two plates, end plates, a rim.
	for sx: float in [-1.0, 1.0]:
		b.box("paint:rail", Vector3(0.09, 1.34, 2.5), t * KitMesh.xf(Vector3(sx * 0.6, 1.36, 0), Vector3(0, 0, -sx * 24.0)), 0.02)
		b.box("dark_steel", Vector3(0.12, 0.12, 2.62), t * KitMesh.xf(Vector3(sx * 0.87, 1.98, 0)), 0.02)
		for k: int in 3:
			b.box("dark_steel", Vector3(0.07, 1.2, 0.09), t * KitMesh.xf(Vector3(sx * 0.66, 1.36, -0.9 + k * 0.9), Vector3(0, 0, -sx * 24.0)), 0.01)
	for sz: float in [-1.0, 1.0]:
		b.box("paint:rail", Vector3(1.72, 1.24, 0.09), t * KitMesh.xf(Vector3(0, 1.4, sz * 1.27)), 0.02)
	b.box("paint:rail", Vector3(0.7, 0.09, 2.5), t * KitMesh.xf(Vector3(0, 0.76, 0)), 0.02)
	if loaded:
		for k: int in 5:
			var s: float = [0.62, 0.5, 0.56, 0.44, 0.5][k]
			ore.add(OchreProps.boulder(2 + k), t * Transform3D(Basis(Vector3.UP, k * 1.7) * Basis.from_scale(Vector3(s, s * 0.8, s)), Vector3([0.0, -0.3, 0.25, 0.1, -0.15][k], 1.72 + [0.18, 0.0, 0.05, 0.12, 0.0][k], -0.9 + k * 0.45)), rock_mat(), STRATA[k % 3].darkened(0.22))


## A criss-cross stack of spare sleepers at `at` (its bottom middle).
static func _sleeper_stack(b: KitMesh.Builder, at: Vector3, yaw_deg: float, layers: int, ruined: bool) -> void:
	for l: int in layers:
		var along: bool = l % 2 == 0
		for k: int in 4:
			if ruined and l == layers - 1 and k > 1:
				continue
			var off: float = -0.9 + k * 0.6
			var t: Transform3D = KitMesh.xf(at, Vector3(0, yaw_deg, 0)) * KitMesh.xf(Vector3(off if along else 0.0, 0.11 + l * 0.2, 0.0 if along else off), Vector3(0, 0.0 if along else 90.0, 0))
			b.box(TIMBER, Vector3(0.26, 0.18, 2.4), t, 0.03)
	if ruined:
		b.box(TIMBER, Vector3(0.26, 0.18, 2.4), KitMesh.xf(at + Vector3(1.9, 0.12, 0.5), Vector3(4.0, yaw_deg + 55.0, 0)), 0.03)
		b.box(TIMBER, Vector3(0.26, 0.18, 2.4), KitMesh.xf(at + Vector3(1.5, 0.3, -0.9), Vector3(14.0, yaw_deg + 20.0, 0)), 0.03)


## The loading conveyor: from a feeder gate under the silo's hopper, between the frame's legs
## and out east over the track, on a trestle, to a chute above the cart. Ruined: the head end
## has dropped onto the track and the trestle has folded.
static func _depot_conveyor(b: KitMesh.Builder, stage: int) -> void:
	var ruined: bool = stage <= 1
	var silo := Vector3(17.0, 0, -18.0)
	var cz: float = -16.7
	var tail := Vector3(18.0, 3.05, cz)
	var head := Vector3(SPUR_X - 0.5, 4.3, cz) if not ruined else Vector3(SPUR_X - 1.1, 1.75, cz + 0.5)
	# Feeder gate under the cone and the cross chute onto the belt's tail.
	b.box("paint:accent" if not ruined else "rusty", Vector3(1.7, 0.8, 1.7), KitMesh.xf(silo + Vector3(0, 2.9, 0)), 0.06)
	b.box("dark_steel", Vector3(1.0, 0.5, 1.6), KitMesh.xf(Vector3(17.6, 2.75, -17.3), Vector3(-22.0, 30.0, 0)), 0.04)
	b.cyl("dark_steel", 0.07, 1.6, KitMesh.xf(silo + Vector3(1.4, 2.9, 0.0), Vector3(0, 0, 90)), 0.01, 6)
	b.cyl("hazard", 0.3, 0.1, KitMesh.xf(silo + Vector3(1.75, 2.9, 0.0), Vector3(0, 0, 90)), 0.02, 10)
	# The belt on its two stringers, idlers under it.
	var d: Vector3 = head - tail
	var side := Vector3(0, 0, 0.55)
	for sgn: float in [-1.0, 1.0]:
		b.rod("paint:accent" if not ruined else "rusty", tail + side * sgn, head + side * sgn, 0.09, 6)
		b.rod("dark_steel", tail + side * sgn + Vector3(0, 0.5, 0), head + side * sgn + Vector3(0, 0.5, 0), 0.035, 5)
	var n: int = 6
	for k: int in n + 1:
		var p: Vector3 = tail + d * (float(k) / n)
		b.cyl("dark_steel", 0.09, 1.2, KitMesh.xf(p + Vector3(0, 0.02, 0.6), Vector3(-90, 0, 0)), 0.01, 6)
		for sgn: float in [-1.0, 1.0]:
			b.rod("dark_steel", p + side * sgn, p + side * sgn + Vector3(0, 0.5, 0), 0.03, 4)
	var belt: Transform3D = KitMesh.look_y(tail + Vector3(0, 0.16, 0), d)
	b.box("rubber", Vector3(0.86, d.length() * (0.96 if not ruined else 0.6), 0.05), belt * KitMesh.xf(Vector3(0, d.length() * (0.5 if not ruined else 0.32), 0)), 0.01)
	b.cyl("dark_steel", 0.24, 1.0, KitMesh.xf(head + Vector3(0, 0.1, 0.5), Vector3(-90, 0, 0)), 0.03, 10)
	b.cyl("dark_steel", 0.2, 1.0, KitMesh.xf(tail + Vector3(0, 0.1, 0.5), Vector3(-90, 0, 0)), 0.03, 10)
	# Head: drive box and the chute down to the cart.
	b.box("paint:main", Vector3(0.7, 0.6, 0.5), KitMesh.xf(head + Vector3(-0.2, 0.25, -0.85)), 0.05)
	if not ruined:
		b.box("paint:accent", Vector3(0.9, 1.3, 1.0), KitMesh.xf(head + Vector3(0.55, -0.55, 0), Vector3(0, 0, 14.0)), 0.05)
		b.box("dark_steel", Vector3(0.7, 0.5, 0.8), KitMesh.xf(head + Vector3(0.5, -1.35, 0)), 0.04)
		# The trestle: an A each side, tied.
		var tx: float = lerpf(tail.x, head.x, 0.62)
		var ty: float = lerpf(tail.y, head.y, 0.62)
		for sgn: float in [-1.0, 1.0]:
			b.rod("paint:pole", Vector3(tx, ty, cz + sgn * 0.55), Vector3(tx - 0.7, 0.3, cz + sgn * 1.25), 0.07, 6)
			b.rod("paint:pole", Vector3(tx, ty, cz + sgn * 0.55), Vector3(tx + 0.7, 0.3, cz + sgn * 1.25), 0.07, 6)
			b.box("concrete", Vector3(2.0, 0.4, 0.6), KitMesh.xf(Vector3(tx, 0.15, cz + sgn * 1.25)), 0.05)
		b.rod("paint:pole", Vector3(tx - 0.45, 1.6, cz - 1.0), Vector3(tx + 0.45, 1.6, cz + 1.0), 0.04, 5)
	else:
		b.box("rusty", Vector3(0.9, 1.3, 1.0), KitMesh.xf(Vector3(SPUR_X - 2.6, 0.5, cz + 2.2), Vector3(74.0, 40.0, 10.0)), 0.05)
		for sgn: float in [-1.0, 1.0]:
			b.rod("rusty", Vector3(21.6, 0.3, cz + sgn * 1.1), Vector3(22.6 + sgn * 0.8, 1.9, cz + sgn * 0.3 + 0.6), 0.07, 6)
			b.box("concrete", Vector3(2.0, 0.4, 0.6), KitMesh.xf(Vector3(21.9, 0.15, cz + sgn * 1.25)), 0.05)


## The depot's shed, north-east of the yard: six posts on blocks, three trusses, purlins, tin on
## part of the roof; a concrete floor, spare sleepers and drums under it.
static func _depot_shed(site: Node3D, b: KitMesh.Builder, stage: int) -> void:
	var ruined: bool = stage <= 1
	var st: String = OchreSites.kit_state(stage)
	var xs: Array = [12.7, 17.3, 21.9]
	var z0: float = -10.6
	var z1: float = -3.6
	var eave: float = 5.0
	var ridge: float = 6.5
	var zm: float = (z0 + z1) * 0.5
	# Its floor east of the yard's own plates (they end at x = 15).
	OchreSites.apron(site, Transform3D(Basis(), Vector3(19.0, 0, zm)), Vector2(3.8, 4.2), 1.9, OchreSites.mat("apron"))
	for i: int in 3:
		var x: float = xs[i]
		var bent: bool = ruined and i == 2
		for z: float in [z0, z1]:
			b.box("concrete", Vector3(0.9, 0.6, 0.9), KitMesh.xf(Vector3(x, 0.25, z)), 0.06)
			b.box("paint:pole", Vector3(0.3, eave - 0.5, 0.3), KitMesh.xf(Vector3(x, 0.5 + (eave - 0.5) * 0.5, z), Vector3(0, 0, -4.0 if bent else 0.0)), 0.03)
		var sag: float = -0.5 if bent else 0.0
		b.rod("paint:pole", Vector3(x, eave, z0), Vector3(x, ridge + sag, zm), 0.1, 6)
		b.rod("paint:pole", Vector3(x, eave, z1), Vector3(x, ridge + sag, zm), 0.1, 6)
		b.rod("paint:pole", Vector3(x, eave, z0), Vector3(x, eave, z1), 0.07, 6)
		b.rod("dark_steel", Vector3(x, eave, zm), Vector3(x, ridge + sag, zm), 0.05, 5)
		b.rod("dark_steel", Vector3(x, eave, zm), Vector3(x, eave + (ridge - eave) * 0.5, lerpf(z0, zm, 0.5)), 0.04, 5)
		b.rod("dark_steel", Vector3(x, eave, zm), Vector3(x, eave + (ridge - eave) * 0.5, lerpf(z1, zm, 0.5)), 0.04, 5)
		for z: float in [z0, z1]:  # knee braces
			var zin: float = 1.0 if z < zm else -1.0
			b.rod("dark_steel", Vector3(x, eave - 1.1, z), Vector3(x, eave, z + zin * 1.1), 0.045, 5)
	# Purlins and eave beams along the shed, wind braces in the end bay.
	var xa: float = float(xs[0]) - 0.5
	var xb: float = float(xs[2]) + 0.5
	for k: int in 4:
		var u: float = k / 3.0
		for sgn: float in [-1.0, 1.0]:
			var zp: float = lerpf(z0 if sgn < 0.0 else z1, zm, u)
			b.rod("dark_steel", Vector3(xa, lerpf(eave, ridge, u) + 0.1, zp), Vector3(xb, lerpf(eave, ridge, u) + 0.1 - (0.35 if ruined and k > 0 else 0.0), zp), 0.055, 5)
	for z: float in [z0, z1]:
		b.rod("dark_steel", Vector3(xs[0], 0.8, z), Vector3(xs[1], eave - 0.2, z), 0.035, 5)
		b.rod("dark_steel", Vector3(xs[1], 0.8, z), Vector3(xs[0], eave - 0.2, z), 0.035, 5)
	# Tin: the north slope sheeted (a few sheets left while ruined), the south slope open.
	var slope: float = rad_to_deg(atan2(ridge - eave, zm - z0))
	var run: float = Vector2(zm - z0, ridge - eave).length()
	var sheets: int = 8
	var sw: float = (xb - xa) / sheets
	var rng := RandomNumberGenerator.new()
	rng.seed = 4190
	for k: int in sheets:
		if ruined and not k in [0, 1, 4]:
			continue
		var slip: float = rng.randf_range(0.0, 0.5) if ruined else 0.0
		var roof: Transform3D = KitMesh.xf(Vector3(xa + (k + 0.5) * sw, (eave + ridge) * 0.5 + 0.22 - slip * 0.3, (z0 + zm) * 0.5 - slip), Vector3(-slope + (rng.randf_range(-5.0, 5.0) if ruined else 0.0), 0, rng.randf_range(-3.0, 3.0) if ruined else 0.0))
		b.box("paint:accent" if not ruined else "rusty", Vector3(sw - 0.04, 0.06, run + 0.5), roof, 0.015)
		b.box("paint:accent" if not ruined else "rusty", Vector3(0.08, 0.06, run + 0.5), roof * KitMesh.xf(Vector3(0, 0.06, 0)), 0.015)
	if stage >= 2:
		for k: int in 3:  # the first sheets of the south slope, as far as the crew has got
			var roof2: Transform3D = KitMesh.xf(Vector3(xa + (k + 0.5) * sw, (eave + ridge) * 0.5 + 0.22, (z1 + zm) * 0.5), Vector3(slope, 0, 0))
			b.box("paint:main", Vector3(sw - 0.04, 0.06, run + 0.5), roof2, 0.015)
			b.box("paint:main", Vector3(0.08, 0.06, run + 0.5), roof2 * KitMesh.xf(Vector3(0, 0.06, 0)), 0.015)
		b.rod("dark_steel", Vector3(xs[1], ridge - 0.1, zm), Vector3(xs[1], eave - 0.4, zm), 0.02, 4)
		b.cyl("dark_steel", 0.32, 0.16, KitMesh.xf(Vector3(xs[1], eave - 0.56, zm)), 0.03, 10)
		b.cyl("trim:warm", 0.2, 0.04, KitMesh.xf(Vector3(xs[1], eave - 0.6, zm)), 0.01, 10)
		b.lights.append({"pos": Vector3(xs[1], eave - 1.0, zm), "color": KitMat.GLOW["warm"], "range": 12.0, "energy": 1.7})
	# Under it: spare sleepers and the depot's drums, clear of the posts.
	_sleeper_stack(b, Vector3(19.6, 0.04, -8.4), 90.0, 5, ruined)
	_sleeper_stack(b, Vector3(19.4, 0.04, -5.4), 84.0, 3, false)
	for k: int in 7:
		var dp := Vector3(13.9 + (k % 4) * 0.82 + (0.41 if k >= 4 else 0.0), 0.04, -9.4 + (0.74 if k >= 4 else 0.0))
		KitProps.barrel(b, KitMesh.xf(dp), "paint:barrel" if k % 3 != 1 else "paint:pipe", ruined and k == 6)
	OchreSites._avoid.append([Vector2(17.3, zm), 7.5])


# --- Bench Cut, Slag Dunes, Sun-Glass Flats --------------------------------------------------------------

## Bench Cut: the first pit's wall behind the yard. Three quarried benches, 4 m each, sweep in
## an arc from north-west to north-east (33-47 m out) in Ochre's banded rock, sand banked at each
## foot, the ends running down to the plain. A haul road cuts through the wall (bench_cut), so the
## land behind it is a straight walk from the yard and not a way round. The wind pump stands on the top bench; its riser
## comes down the steps to a stock tank in the yard. Restored: crops along the benches (the
## terrain shader's farms), a rail along the top.
const BENCH_R0: float = 33.5
const BENCH_TREAD: float = 4.0
const BENCH_RISE: float = 4.0
const BENCH_A0: float = PI * 1.05
const BENCH_A1: float = PI * 1.95
const BENCH_CUT_A: float = PI * 1.44  # where the haul road goes through: wide enough for a straight walk to the outpost behind
const BENCH_CUT_HALF: float = 9.0     # half its flat floor, metres
const BENCH_CUT_SIDE: float = 7.0     # the benches step up again over this many metres


## How much of the wall stands at angle `a` (radians): 0 on the haul road's floor, 1 on the full wall.
static func bench_cut(a: float) -> float:
	var off: float = absf(a - BENCH_CUT_A) * (BENCH_R0 + 1.5 * BENCH_TREAD)
	return smoothstep(BENCH_CUT_HALF, BENCH_CUT_HALF + BENCH_CUT_SIDE, off)


static func bench_wall(site: Node3D, stage: int, rng: RandomNumberGenerator) -> Dictionary:
	# Repair opens the survey beyond the pit (glim_route: a half-circle outside the lip).
	if stage >= 2:
		site.set_meta("quarry_rim", 54.0)
	var nz := FastNoiseLite.new()
	nz.seed = 3391
	nz.frequency = 0.9
	# Profile rings: [radius past BENCH_R0, height, flat, across, level, in the pit].
	var prof: Array = [[-5.5, -0.1, 1.0, 0.5, 0.0, 0.0], [-2.0, 0.25, 1.0, 0.8, 0.0, 0.0], [-0.3, 0.9, 1.0, 1.0, 0.0, 0.0]]
	for k: int in 3:
		var r: float = k * BENCH_TREAD
		var y: float = k * BENCH_RISE
		var lvl: float = (k + 1) / 4.0
		prof.append([r, y + (0.7 if k == 0 else 0.3), 0.0, 0.0, lvl, 1.0])
		prof.append([r + 0.3, y + 2.0, 0.0, 0.5, lvl, 1.0])
		prof.append([r + 0.75, y + BENCH_RISE, 0.0, 1.0, lvl, 1.0])
		prof.append([r + 0.95, y + BENCH_RISE, 1.0, 0.02, lvl, 1.0])
		if k < 2:
			prof.append([r + BENCH_TREAD * 0.6, y + BENCH_RISE, 1.0, 0.5, lvl, 1.0])
			prof.append([r + BENCH_TREAD - 0.15, y + BENCH_RISE + 0.3, 1.0, 0.97, lvl, 1.0])
		else:
			prof.append([r + 3.4, y + BENCH_RISE, 1.0, 0.5, lvl, 1.0])
			prof.append([r + 5.6, y + BENCH_RISE - 0.2, 1.0, 0.1, lvl, 1.0])
	prof.append([15.6, 8.0, 0.0, 0.6, 0.75, 1.0])
	prof.append([17.6, 3.0, 0.0, 0.3, 0.75, 1.0])
	prof.append([19.5, -0.8, 0.0, 0.0, 0.75, 0.0])
	var spokes: int = 84
	var grid: Array = []
	for j: int in spokes + 1:
		var f: float = float(j) / spokes
		var a: float = lerpf(BENCH_A0, BENCH_A1, f)
		var e: float = smoothstep(0.0, 0.14, f) * smoothstep(1.0, 0.86, f) * bench_cut(a)
		var wob: float = nz.get_noise_1d(a * 9.0) * 0.55
		var row: Array = []
		for i: int in prof.size():
			var p: Array = prof[i]
			var rr: float = BENCH_R0 + float(p[0]) + wob * (1.0 if float(p[5]) > 0.5 else 0.3) + nz.get_noise_2d(a * 14.0, i * 3.7) * 0.25 * (1.0 - float(p[2]))
			var y: float = float(p[1])
			y = y * e if y > 0.0 else y
			row.append([Vector3(cos(a) * rr, y, sin(a) * rr), Color(float(p[4]), float(p[2]), float(p[3]), float(p[5]) * smoothstep(0.3, 0.8, e)), Vector2(a * rr, rr * 2.4)])
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Normals run on along the wall and break only at its crests and feet. With one to each triangle the
	# shader chose rock or gravel triangle by triangle, and the low ends and the back lay in straight-edged
	# patches. Behind the top bench it is one round slope.
	var lie: Array = []
	for j: int in spokes:
		var strip := PackedVector3Array()
		for i: int in prof.size() - 1:
			strip.append((grid[j + 1][i + 1][0] - grid[j][i][0]).cross(grid[j][i + 1][0] - grid[j + 1][i][0]))
			if strip[i].y < 0.0:
				strip[i] = -strip[i]
		lie.append(strip)
	var back: int = prof.size() - 4
	for j: int in spokes:
		for i: int in prof.size() - 1:
			# Clockwise from outside: the wall's collision only stops Lumi on a face's front.
			for q: Array in [[j, i], [j, i + 1], [j + 1, i], [j + 1, i], [j, i + 1], [j + 1, i + 1]]:
				var v: Array = grid[q[0]][q[1]]
				var up := Vector3.ZERO
				for sj: int in range(maxi(int(q[0]) - 2, 0), mini(int(q[0]) + 2, spokes)):
					up += lie[sj][i]
					if i >= back or int(q[1]) > back:
						up += lie[sj][clampi(2 * int(q[1]) - i - 1, 0, prof.size() - 2)]
				st.set_normal(up.normalized())
				st.set_color(v[1])
				st.set_uv(v[2])
				st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.name = "BenchWall"
	mi.mesh = st.commit()
	mi.material_override = OchreSites._tmat
	mi.visibility_range_end = 1400.0
	site.add_child(mi)
	# Fallen blocks at the foot of each face and on the treads.
	var rock: Material = rock_mat()
	var bt := OchreProps.Batch.new()
	for tier: int in 3:
		for i: int in 9:
			var a: float = lerpf(BENCH_A0 + 0.2, BENCH_A1 - 0.2, (i + rng.randf()) / 9.0)
			var s: float = rng.randf_range(0.6, 1.5) * (1.25 if tier == 0 else 0.8)
			var r: float = BENCH_R0 + tier * BENCH_TREAD - rng.randf_range(0.6, 2.0)
			var yaw: float = rng.randf() * TAU
			if bench_cut(a) < 1.0:
				continue  # the haul road stays clear
			bt.add(OchreProps.boulder(4 + (i + tier) % 3), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(s * 1.3, s * 0.8, s)), Vector3(cos(a) * r, tier * BENCH_RISE + (0.25 if tier > 0 else 0.4), sin(a) * r)), rock, STRATA[tier])
	bt.flush(site, true, 900.0)
	# The pump on the top bench and its riser down the steps.
	var pa: float = PI * 1.6
	var dir := Vector3(cos(pa), 0, sin(pa))
	var top_y: float = 3.0 * BENCH_RISE
	var foot: Vector3 = dir * (BENCH_R0 + 2.0 * BENCH_TREAD + 3.4) + Vector3(0, top_y, 0)
	var pipe := PackedVector3Array([foot + dir * -0.6 + Vector3(0, 0.7, 0)])
	for k: int in [2, 1, 0]:
		var face_r: float = BENCH_R0 + k * BENCH_TREAD - 0.75
		var y_hi: float = (k + 1) * BENCH_RISE + 0.45
		var y_lo: float = k * BENCH_RISE + (0.45 if k > 0 else 2.9)
		pipe.append(dir * face_r + Vector3(0, y_hi, 0))
		pipe.append(dir * face_r + Vector3(0, y_lo, 0))
	pipe.append(dir * (BENCH_R0 - 3.0) + Vector3(0, 2.9, 0))
	var lm: Dictionary = OchreLandmarks.wind_pump(site, foot, atan2(-dir.x, -dir.z), pipe, stage)
	if stage >= 2:
		var kb := KitMesh.Builder.new(5900 + stage, OchreSites.KIT_PALETTE, OchreSites.kit_state(stage))
		var rr: float = BENCH_R0 + 2.0 * BENCH_TREAD + 1.9
		for k: int in 12:
			var a0: float = lerpf(BENCH_A0 + 0.2, BENCH_A1 - 0.2, k / 12.0)
			var a1: float = a0 + (BENCH_A1 - BENCH_A0 - 0.4) / 12.0 * 0.86
			if absf(a0 - pa) < 0.14 or absf(a1 - pa) < 0.05:
				continue
			if bench_cut(a0) < 1.0 or bench_cut(a1) < 1.0 or (a0 < BENCH_CUT_A and a1 > BENCH_CUT_A):
				continue  # no rail over the haul road
			KitProps.railing(kb, Transform3D.IDENTITY, Vector3(cos(a0) * rr, top_y + 0.05, sin(a0) * rr), Vector3(cos(a1) * rr, top_y + 0.05, sin(a1) * rr), 1.0, "paint:rail", OchreSites.kit_state(stage))
		OchreLandmarks.commit(site, kb, stage, "BenchRail", {}, false)
	return lm


## One slag tip: a long flat-topped bank with sides at the angle loose rock rests at, darker
## bands where each load was tipped, a paler dust skirt at the foot.
static func _slag_tip(st: SurfaceTool, origin: Vector3, yaw: float, half_l: float, half_w: float, height: float, seed_v: int) -> void:
	const SIDES := 30
	const RINGS := 7
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 0.11
	var prof: Array = [[0.0, 1.0], [0.3, 1.0], [0.42, 0.93], [0.58, 0.62], [0.76, 0.3], [0.9, 0.1], [1.0, -0.05], [1.12, -0.12]]
	var pts: Array = []
	for i: int in SIDES:
		var a: float = TAU * i / SIDES
		var ca: float = cos(a)
		var sa: float = sin(a)
		# A rounded-rectangle footprint (superellipse), wobbling a little.
		var k: float = pow(pow(absf(ca), 3.0) + pow(absf(sa), 3.0), -1.0 / 3.0)
		var rim := Vector3(ca * half_l * k, 0, sa * half_w * k) * (1.0 + noise.get_noise_2d(ca * 20.0, sa * 20.0) * 0.16)
		var col_n: float = noise.get_noise_2d(ca * 55.0 + 9.0, sa * 55.0)
		var ring: Array = []
		for r: int in RINGS + 1:
			var t: float = float(prof[r][0])
			var p: Vector3 = rim * t
			p.y = height * float(prof[r][1]) * (1.0 + noise.get_noise_2d(p.x * 3.0, p.z * 3.0) * 0.07)
			var c: Color = SLAG.darkened(0.25 + 0.2 * col_n).lerp(STRATA[2].darkened(0.3), smoothstep(0.2, 0.6, noise.get_noise_2d(p.y * 9.0, a * 3.0)) * 0.5)
			c = c.lerp(SAND.darkened(0.3), smoothstep(0.82, 1.1, t) * 0.75)
			ring.append([origin + p.rotated(Vector3.UP, yaw), c])
		pts.append(ring)
	st.set_smooth_group(seed_v)
	for i: int in SIDES:
		var j: int = (i + 1) % SIDES
		for r: int in RINGS:
			var quad: Array = [pts[i][r], pts[i][r + 1], pts[j][r + 1], pts[i][r], pts[j][r + 1], pts[j][r]]
			if r == 0:
				quad = [pts[i][0], pts[i][1], pts[j][1]]
			for v: Array in quad:
				st.set_color(v[1])
				st.add_vertex(v[0])
	st.set_smooth_group(-1)


## Slag Dunes: tips of dark waste rock south and west of the yard, the tallest 7 m. They are
## graded lower once the base is restored.
static func slag_heaps(site: Node3D, stage: int, rng: RandomNumberGenerator) -> void:
	var bt := OchreProps.Batch.new()
	var dark: Material = rock_mat()
	var n: int = 6
	for k: int in n:
		var a: float = lerpf(PI * 0.16, PI * 1.04, k / float(n - 1)) + rng.randf_range(-0.05, 0.05)
		var r: float = rng.randf_range(36.5, 39.5)
		var hl: float = rng.randf_range(8.0, 11.0)
		var hh: float = rng.randf_range(4.2, 7.0) * (1.0 if stage <= 3 else 0.72)
		_slag_tip(bt.st_for(dark), Vector3(cos(a) * r, 0, sin(a) * r), -a + PI * 0.5 + rng.randf_range(-0.25, 0.25), hl, rng.randf_range(5.0, 6.2), hh, 323 + k)
	bt.st_for(dark).index()
	bt.flush(site, true, 1200.0)
	OchreSites._avoid.append([Vector2(0, 30.0), 6.0])


## Fused sun-glass: sand the two suns melted, bottle-green in the body, nearly black where it is
## deep, amber in streaks. It is smooth enough to throw the suns back as a soft highlight (never
## a mirror), and at a low angle it takes the colour of the sky. `dust` sands it over (ruined).
static func sunglass_mat(dust: float) -> ShaderMaterial:
	var key: String = "ochre_sunglass_%.2f" % dust
	if OchreProps._cache.has(key):
		return OchreProps._cache[key]
	if not OchreProps._cache.has("ochre_sunglass_shader"):
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 deep : source_color = vec3(0.006, 0.035, 0.028);
uniform vec3 body : source_color = vec3(0.025, 0.15, 0.11);
uniform vec3 warm : source_color = vec3(0.26, 0.17, 0.05);
uniform vec3 sky : source_color = vec3(0.95, 0.8, 0.6);
uniform vec3 sand : source_color = vec3(0.74, 0.56, 0.4);
uniform float dust = 0.0;
varying vec3 wp;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz + wp.y * 0.37;
	float n = vn(p * 0.2) * 0.6 + vn(p * 0.85 + 3.0) * 0.4;
	float streak = vn(vec2(p.x * 0.11 + p.y * 0.06, p.y * 1.3 - p.x * 0.4));
	vec3 c = mix(deep, body, smoothstep(0.22, 0.78, n));
	c = mix(c, warm, smoothstep(0.64, 0.92, streak) * 0.4);
	vec3 nn = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	float f = pow(1.0 - clamp(dot(nn, normalize(VIEW)), 0.0, 1.0), 4.0);
	c = mix(c, sky * 0.7, f * 0.42);
	// Blown sand: grains and a ragged edge, not soft pale clouds (Lumi stands right on it).
	float near = 1.0 - smoothstep(14.0, 45.0, length(VERTEX));
	float grit = vn(p * 5.3) * 0.45 + mix(0.5, vn(p * 17.0), near) * 0.33 + mix(0.5, vn(p * 47.0), near) * 0.22;
	float lie = vn(p * 0.45 + 7.0) * 0.6 + vn(p * 2.3) * 0.22 + (grit - 0.5) * 0.7 + 0.09;
	float d = dust * mix(0.25, 1.45, smoothstep(0.38, 0.62, lie));
	d = clamp(d, 0.0, 0.92);
	ALBEDO = mix(c, sand * (0.62 + 0.6 * grit), d);
	ROUGHNESS = mix(mix(0.1, 0.19, n), 0.9, d);
	SPECULAR = mix(0.6, 0.3, d);
	NORMAL = nn;
}
"""
		OchreProps._cache["ochre_sunglass_shader"] = sh
	var m := ShaderMaterial.new()
	m.shader = OchreProps._cache["ochre_sunglass_shader"]
	m.set_shader_parameter("dust", dust)
	OchreProps._cache[key] = m
	return m


## Sun-Glass Flats, all its glass in one mesh: the pan in the middle (one great sheet, cracked into
## plates that each lie a hair differently, so the suns catch them one after another as Lumi
## moves), smaller sheets out across the swept ground, loose shards, and the cut sheets standing
## in the glass-cutters' racks. Ruined: sanded over, the racks down and their sheets broken.
static func glass_works(site: Node3D, b: KitMesh.Builder, stage: int, restore: float, rng: RandomNumberGenerator) -> void:
	var ruined: bool = stage <= 1
	var m: ShaderMaterial = sunglass_mat(0.6 if ruined else lerpf(0.22, 0.03, clampf(restore * 1.5, 0.0, 1.0)))
	var bt := OchreProps.Batch.new()
	var st: SurfaceTool = bt.st_for(m)
	# The pan: rings of plates, each a flat facet tipped by a few centimetres.
	var rings: Array = [0.0, 3.4, 6.6, 9.2, 11.1]
	var segs: int = 18
	var grid: Array = []
	for i: int in rings.size():
		var row := PackedVector3Array()
		for j: int in segs:
			var a: float = TAU * j / segs + (0.09 if i % 2 == 1 else 0.0) + rng.randf_range(-0.05, 0.05)
			var r: float = float(rings[i]) * (rng.randf_range(0.93, 1.07) if i < rings.size() - 1 and i > 0 else 1.0)
			var dy: float = rng.randf_range(-0.055, 0.055) if i > 0 and i < rings.size() - 1 else (0.0 if i == 0 else -0.06)
			row.append(Vector3(cos(a) * r, 0.085 + dy, sin(a) * r))
		grid.append(row)
	for i: int in rings.size() - 1:
		for j: int in segs:
			var a0: Vector3 = grid[i][j]
			var a1: Vector3 = grid[i][(j + 1) % segs]
			var b0: Vector3 = grid[i + 1][j]
			var b1: Vector3 = grid[i + 1][(j + 1) % segs]
			if i == 0:
				_glass_tri(st, a0, b0, b1)
			else:
				_glass_tri(st, a0, b0, b1)
				_glass_tri(st, a0, b1, a1)
	# Sheets out on the flats, lying on the ground as it runs.
	var n_sheets: int = 9 if ruined else 15
	for k: int in n_sheets:
		var a: float = TAU * k / n_sheets + rng.randf_range(-0.15, 0.15)
		var r: float = rng.randf_range(13.5, 35.0)
		var c := Vector2(cos(a), sin(a)) * r
		if OchreSites._avoided(c):
			continue
		var rad: float = rng.randf_range(1.6, 3.9)
		var nv: int = rng.randi_range(5, 7)
		var yaw: float = rng.randf() * TAU
		var stretch: float = rng.randf_range(0.6, 1.0)
		var cv := Vector3(c.x, OchreSites.ground_y(c.x, c.y) + 0.09, c.y)
		var rim: Array[Vector3] = []
		for v: int in nv:
			var va: float = TAU * v / nv
			var q := c + Vector2(cos(va) * rad * rng.randf_range(0.75, 1.1), sin(va) * rad * stretch * rng.randf_range(0.75, 1.1)).rotated(yaw)
			rim.append(Vector3(q.x, OchreSites.ground_y(q.x, q.y) + 0.035, q.y))
		for v: int in nv:
			_glass_tri(st, cv, rim[v], rim[(v + 1) % nv])
	# Loose shards (fewer as the flats are cleaned).
	for i: int in int(70 * (1.0 - restore * 0.7)):
		var a: float = rng.randf() * TAU
		var r: float = rng.randf_range(12.0, 36.0)
		var s := Vector3(rng.randf_range(0.4, 1.3), 0.05, rng.randf_range(0.3, 0.8))
		bt.box(Vector3(cos(a) * r, OchreSites.ground_y(cos(a) * r, sin(a) * r) + 0.06, sin(a) * r), s, m, Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.35)))
	# The cutters' racks, in the first bed, their long side to the pan.
	var k_rack: int = 0
	for deg: float in [22.0, 76.0, 182.0, 262.0, 338.0]:
		var a: float = deg_to_rad(deg)
		var at := Vector3(cos(a) * 17.7, 0, sin(a) * 17.7)
		at.y = OchreSites.ground_y(at.x, at.z)
		_glass_rack(b, bt, m, Transform3D(Basis(Vector3.UP, -a + PI * 0.5), at), stage, k_rack)
		OchreSites._avoid.append([Vector2(at.x, at.z), 3.2])
		k_rack += 1
	# The cutting table by the pump hut: a sheet laid flat on trestles, a straightedge across it.
	var tt: Transform3D = KitMesh.xf(Vector3(27.5, OchreSites.ground_y(27.5, -5.0), -5.0), Vector3(0, 28.0, 0))
	for sx: float in [-1.1, 1.1]:
		b.box(TIMBER, Vector3(0.12, 0.84, 1.5), tt * KitMesh.xf(Vector3(sx, 0.42, 0)), 0.02)
		b.box(TIMBER, Vector3(0.2, 0.1, 1.8), tt * KitMesh.xf(Vector3(sx, 0.05, 0)), 0.02)
	b.box("dark_steel", Vector3(2.9, 0.06, 1.7), tt * KitMesh.xf(Vector3(0, 0.87, 0)), 0.01)
	if not ruined:
		bt.box(tt * Vector3(0, 0.93, 0), Vector3(2.6, 0.05, 1.5), m, tt.basis)
		b.box("paint:rail", Vector3(0.08, 0.03, 1.8), tt * KitMesh.xf(Vector3(0.4, 0.97, 0), Vector3(0, 6.0, 0)), 0.005)
	for mi: MeshInstance3D in bt.flush(site, false, 600.0):
		mi.name = "SunGlass"
		mi.set_meta("no_collide", true)


static func _glass_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var flip: bool = (b - a).cross(c - a).y > 0.0
	for v: Vector3 in ([a, c, b] if flip else [a, b, c]):
		st.set_color(Color.WHITE)
		st.add_vertex(v)


## A glass rack at `t` (long side along X): two skids, an A-frame at each end, a ridge bar and a
## rail each side, timber bearers; three cut sheets leaning on each side. Ruined: every other
## rack is on its side, and the sheets are in pieces on the ground.
static func _glass_rack(b: KitMesh.Builder, bt: OchreProps.Batch, m: Material, t: Transform3D, stage: int, k: int) -> void:
	var ruined: bool = stage <= 1
	var f: Transform3D = t
	if ruined and k % 2 == 0:
		f = t * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(84.0)), Vector3(0, 0.55, 0.3))
	var frame: String = "paint:pole" if not ruined else "rusty"
	for sz: float in [-0.75, 0.75]:
		b.box("dark_steel", Vector3(3.4, 0.12, 0.16), f * KitMesh.xf(Vector3(0, 0.06, sz)), 0.02)
		b.box(TIMBER, Vector3(3.0, 0.1, 0.3), f * KitMesh.xf(Vector3(0, 0.17, sz * 0.72)), 0.02)
		b.rod(frame, f * Vector3(-1.55, 1.3, sz * 0.42), f * Vector3(1.55, 1.3, sz * 0.42), 0.035, 5)
	for sx: float in [-1.55, 1.55]:
		for sz: float in [-0.75, 0.75]:
			b.rod(frame, f * Vector3(sx, 0.1, sz), f * Vector3(sx, 2.35, 0), 0.05, 6)
		b.rod(frame, f * Vector3(sx, 0.75, -0.5), f * Vector3(sx, 0.75, 0.5), 0.035, 5)
	b.rod(frame, f * Vector3(-1.7, 2.35, 0), f * Vector3(1.7, 2.35, 0), 0.05, 6)
	if ruined:
		# What is left of the load: a few big pieces flat in the sand beside it.
		for j: int in 4:
			var p: Vector3 = t * Vector3(-1.4 + j * 0.95, 0.05, 1.5 + (j % 2) * 0.7)
			bt.box(Vector3(p.x, OchreSites.ground_y(p.x, p.z) + 0.05, p.z), Vector3(0.9 - 0.12 * j, 0.04, 0.6 + 0.1 * j), m, t.basis * Basis(Vector3.UP, j * 0.9) * Basis(Vector3.RIGHT, 0.06 * (j - 1.5)))
		return
	for sz: float in [-1.0, 1.0]:
		for j: int in 3:
			var lean: float = deg_to_rad(15.5 + j * 0.8) * sz
			var wd: float = [2.7, 2.5, 2.1][j]
			var ht: float = [1.95, 1.8, 1.55][j]
			var foot: Vector3 = Vector3((j - 1) * 0.12, 0.23, sz * (0.62 + j * 0.075))
			var bs: Basis = Basis(Vector3.RIGHT, -lean)
			bt.box(f * (foot + bs * Vector3(0, ht * 0.5, 0)), Vector3(wd, ht, 0.045), m, f.basis * bs)


static func _avoid_add(p: Vector2, r: float) -> void:
	OchreSites._avoid.append([p, r])
