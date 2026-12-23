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
##   glass_shards   Sun-Glass Flats: sand melted to glass, glinting in the pan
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
			var p := tower + Vector3(cos(a) * rad, 0, sin(a) * rad)
			if p.length() < 15.5 or p.length() > 44.5 or absf(p.x) < 3.5 and p.z < 0.0 and p.z > -22.0:
				continue  # keep the yard's middle, the lane north and the site's edge clear
			b.box("concrete", Vector3(0.9, 0.3, 0.9), KitMesh.xf(p + Vector3(0, 0.1, 0)), 0.05)
			var piv := p + Vector3(0, post, 0)
			if broken and rng.randf() < 0.14:
				# Off its post: the stump stands, the pane lies in the sand beside it.
				b.cyl("rusty", 0.13, post * rng.randf_range(0.35, 0.8), KitMesh.xf(p), 0.02, 8)
				fallen.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12)), p + Vector3(rng.randf_range(-1.5, 1.5), 0.22, rng.randf_range(1.2, 2.4))))
				continue
			b.cyl("dark_steel", 0.13, post, KitMesh.xf(p), 0.02, 8)
			b.box("dark_steel", Vector3(0.5, 0.32, 0.4), KitMesh.xf(p + Vector3(0, post - 0.2, 0)), 0.05)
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


## One sun mirror's head (origin at its pivot, face +Y): a steel frame with back ribs and the
## glass. Two surfaces, shared by every pane of a field.
static func _pane_mesh(dusty: bool) -> ArrayMesh:
	var key: String = "ochre_pane_%s" % dusty
	if OchreProps._cache.has(key):
		return OchreProps._cache[key]
	var b := KitMesh.Builder.new(733, OchreSites.KIT_PALETTE, "broken" if dusty else "restored")
	b.box("paint:main", Vector3(4.7, 0.12, 3.3), KitMesh.xf(Vector3(0, 0.16, 0)), 0.03)
	for x: float in [-1.5, 0.0, 1.5]:
		b.box("dark_steel", Vector3(0.12, 0.2, 3.0), KitMesh.xf(Vector3(x, 0.04, 0)), 0.02)
	b.box("dark_steel", Vector3(4.4, 0.16, 0.16), KitMesh.xf(Vector3(0, -0.08, 0)), 0.03)
	for x: float in [-1.12, 1.12]:
		for z: float in [-0.78, 0.78]:
			b.box("mirror", Vector3(2.2, 0.04, 1.52), KitMesh.xf(Vector3(x, 0.235, z)), 0.008)
	var m: ArrayMesh = b.commit()
	for s: int in m.get_surface_count():
		var nm: String = m.surface_get_name(s)
		m.surface_set_material(s, OchreSites.mat("mirror_dusty" if dusty else "mirror") if nm == "mirror" else KitMat.for_key(nm, b.state, true, OchreSites.KIT_PALETTE))
	OchreProps._cache[key] = m
	return m


# --- Truck Stop OH-7 ------------------------------------------------------------------------------------

## The giant haul truck OH-7, parked for years: twice the depot trucks' size, its wheels in drifted
## sand while ruined, the fuel tank beside it (the landmark), a little lizard under the bumper, a
## cordon and salvage crates round it. Woken: dug out, lamps on, fuel hose to the tank.
static func truck_stop(site: Node3D, stage: int, _restore: float, rng: RandomNumberGenerator) -> Dictionary:
	var ruined: bool = stage <= 1
	var st: String = OchreSites.kit_state(stage)
	var truck_xf := Transform3D(Basis(Vector3.UP, -0.55) * Basis.from_scale(Vector3.ONE * 2.1), Vector3(-19.0, 0.0, -18.0))
	var tb := OchreProps.Batch.new()
	# OH-7 keeps its rig yellow when it is cleaned up (the depot's trucks go white at the last stage).
	OchreSites.truck(tb, truck_xf, OchreSites.mat("paint_ruin" if ruined else "paint_mid"), ruined)
	# Its number, stencilled on a plate bolted to each side of the bed.
	var bed: Transform3D = truck_xf * ProcMesh.xf(Vector3(-1.2, 3.0, 0), Vector3(0, 0, -6.0 if not ruined else -16.0))
	for side: float in [-1.0, 1.0]:
		var plate: Transform3D = bed * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0.6, 1.25, side * 2.78))
		tb.add(OchreProps.kbox(Vector3(3.3, 1.5, 0.08)), plate, OchreSites.mat("cream"))
		OchreLandmarks.marking(site, "OH-7", plate * Transform3D(Basis(), Vector3(0, -0.04, 0.05)), 1.15, Color(0.3, 0.1, 0.07) if not ruined else Color(0.36, 0.25, 0.2))
	# Drifted sand against the wheels while ruined.
	if ruined:
		for k: int in 7:
			var off := Vector3(rng.randf_range(-7.0, 7.0), -0.4, rng.randf_range(-4.0, 4.0))
			var s: float = rng.randf_range(2.2, 3.6)
			tb.add(OchreProps.boulder(8 + k % 3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s * 1.6, s * 0.45, s)), truck_xf * (off / 2.1)), rock_mat(), SAND)
	tb.flush(site, true, 900.0)
	OchreSites._avoid.append([Vector2(-19.0, -18.0), 15.0])
	# The lizard ("Load 42"): a small sand-coloured body, tail and head, in the bumper's shade.
	var lz := OchreProps.Batch.new()
	var lp: Vector3 = truck_xf * Vector3(0.0, 0.0, 3.4)
	var lmat: Material = OchreSites.mat("cream")
	var dir := Basis(Vector3.UP, -0.55 + 2.2)
	lz.box(lp + Vector3(0, 0.08, 0), Vector3(0.16, 0.08, 0.34), lmat, dir)
	lz.box(lp + dir * Vector3(0, 0.08, 0.24), Vector3(0.11, 0.07, 0.14), lmat, dir)
	lz.box(lp + dir * Vector3(0, 0.05, -0.36), Vector3(0.05, 0.04, 0.4), lmat, dir * Basis(Vector3.UP, 0.4))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-0.1, 0.12]:
			lz.box(lp + dir * Vector3(sx * 0.12, 0.03, sz), Vector3(0.1, 0.03, 0.04), lmat, dir)
	for mi: MeshInstance3D in lz.flush(site, false, 60.0):
		mi.set_meta("no_collide", true)
	# The fuel tank (the landmark): a big horizontal tank on saddles, ladder, hose to the truck.
	var b := KitMesh.Builder.new(8800 + stage, OchreSites.KIT_PALETTE, st)
	var tk := Vector3(2.0, 0, -27.0)
	var tx: Transform3D = KitMesh.xf(tk, Vector3(0, 0, 90)) * KitMesh.xf(Vector3(-2.6, 0, 0))
	b.add("paint:main" if not ruined else "rusty", KitMesh.bevel_cylinder(2.3, 9.0, 0.2, 24), KitMesh.xf(tk + Vector3(0, 2.6, 0), Vector3(90, 30, 0)) * KitMesh.xf(Vector3(0, -4.5, 0)))
	for k: int in 3:
		var sp: Vector3 = tk + Basis(Vector3.UP, deg_to_rad(30.0)) * Vector3(0, 0, -3.5 + k * 3.5)
		b.box("concrete", Vector3(3.6, 0.6, 0.8), KitMesh.xf(sp + Vector3(0, 0.3, 0), Vector3(0, 30, 0)))
		b.box("dark_steel", Vector3(3.2, 1.2, 0.4), KitMesh.xf(sp + Vector3(0, 1.0, 0), Vector3(0, 30, 0)))
	for k: int in 3:
		var bp: Vector3 = tk + Basis(Vector3.UP, deg_to_rad(30.0)) * Vector3(0, 2.6, -3.0 + k * 3.0)
		b.add("paint:accent" if k != 1 else "hazard", KitMesh.bevel_cylinder(2.36, 0.3, 0.05, 24), KitMesh.xf(bp, Vector3(90, 30, 0)))
	b.decal("label_scrap", Vector2(2.6, 0.7), KitMesh.xf(tk + Basis(Vector3.UP, deg_to_rad(30.0)) * Vector3(2.37, 3.0, 0), Vector3(0, 120, 0)))
	KitProps.ladder(b, KitMesh.xf(tk + Basis(Vector3.UP, deg_to_rad(30.0)) * Vector3(2.4, 0.0, 2.0), Vector3(0, 120, 0)), 4.6)
	var hose_a: Vector3 = tk + Basis(Vector3.UP, deg_to_rad(30.0)) * Vector3(-1.5, 1.0, -4.6)
	var hose_b: Vector3 = truck_xf * Vector3(1.6, 0.6, -1.0)
	if not ruined:
		b.tube("rubber", PackedVector3Array([hose_a, (hose_a + hose_b) * 0.5 + Vector3(0, -0.6, 0), hose_b]), 0.14, 8, 0.5)
		for p: Vector3 in [Vector3(22.0, 0, 4.0), Vector3(-20.0, 0, 14.0), Vector3(4.0, 0, 22.0), Vector3(20.0, 0, -16.0)]:
			KitProps.lamp_post(b, KitMesh.xf(p), 4.5, st)
	else:
		KitProps.debris(b, KitMesh.xf(Vector3(6.0, 0, 6.0)), 10.0, 30)
	OchreSites._avoid.append([Vector2(tk.x, tk.z), 7.0])
	# The cordon round the dig and the salvage crates.
	for k: int in 16:
		var a: float = TAU * k / 16.0
		var p := Vector3(cos(a) * 32.0, 0, sin(a) * 28.0)
		var tilt: float = (rng.randf_range(-35.0, 35.0) if ruined and k % 3 == 0 else 0.0)
		if p.distance_to(Vector3(-19.0, 0, -18.0)) < 17.0 or p.distance_to(tk) < 8.0:
			continue  # the cordon opens where the truck and its tank stand
		b.box("hazard", Vector3(1.8, 0.75, 0.3), KitMesh.xf(p + Vector3(0, 0.38, 0), Vector3(tilt, -rad_to_deg(a) + 90.0, 0)))
	KitProps.crate_stack(b, KitMesh.xf(Vector3(18.0, 0, 10.0), Vector3(0, 25, 0)), 5, st)
	for k: int in 4:
		KitProps.barrel(b, KitMesh.xf(Vector3(12.0 + k * 0.8, 0, -20.0)), "paint:barrel", ruined and k % 2 == 0)
	if stage >= 2:
		OchreSites._kb(site, "module_small", Vector3(-24.0, 0, 14.0), 60.0, stage, 91)
	if stage >= 4:
		for k: int in 4:
			KitProps.planter(b, KitMesh.xf(Vector3(-4.0 + k * 3.0, 0, 18.0)), 2.2, st)
	var sign_at := Vector3(21.0, 0, 18.0)
	OchreLandmarks.sign_pylon(site, b, sign_at, atan2(-sign_at.x, -sign_at.z) + 0.5, stage)
	OchreSites._kit_commit(site, b, stage, "TruckStop")
	var front: Vector3 = tk + Basis(Vector3.UP, deg_to_rad(30.0)) * Vector3(4.6, 0, 0)
	return {"pos": front, "top": truck_xf * Vector3(1.0, 6.4, 0.0)}


# --- Bench Cut, Slag Dunes, Sun-Glass Flats --------------------------------------------------------------

## Bench Cut: the first pit's wall behind the yard. Three quarried benches, 4 m each, sweep in
## an arc from north-west to north-east (33-47 m out) in Ochre's banded rock, sand banked at each
## foot, the ends running down to the plain. The wind pump stands on the top bench; its riser
## comes down the steps to a stock tank in the yard. Restored: crops along the benches (the
## terrain shader's farms), a rail along the top.
const BENCH_R0: float = 33.5
const BENCH_TREAD: float = 4.0
const BENCH_RISE: float = 4.0
const BENCH_A0: float = PI * 1.05
const BENCH_A1: float = PI * 1.95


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
	var spokes: int = 60
	var grid: Array = []
	for j: int in spokes + 1:
		var f: float = float(j) / spokes
		var a: float = lerpf(BENCH_A0, BENCH_A1, f)
		var e: float = smoothstep(0.0, 0.14, f) * smoothstep(1.0, 0.86, f)
		var wob: float = nz.get_noise_1d(a * 9.0) * 0.55
		var row: Array = []
		for i: int in prof.size():
			var p: Array = prof[i]
			var rr: float = BENCH_R0 + float(p[0]) + wob * (1.0 if float(p[5]) > 0.5 else 0.3) + nz.get_noise_2d(a * 14.0, i * 3.7) * 0.25 * (1.0 - float(p[2]))
			var y: float = float(p[1])
			y = y * e if y > 0.0 else y
			row.append([Vector3(cos(a) * rr, y, sin(a) * rr), Color(float(p[4]), float(p[2]), float(p[3]), float(p[5]) * (1.0 if e > 0.5 else 0.0)), Vector2(a * rr, rr * 2.4)])
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for j: int in spokes:
		for i: int in prof.size() - 1:
			for q: Array in [[j, i], [j + 1, i], [j, i + 1], [j + 1, i], [j + 1, i + 1], [j, i + 1]]:
				var v: Array = grid[q[0]][q[1]]
				st.set_color(v[1])
				st.set_uv(v[2])
				st.add_vertex(v[0])
	st.generate_normals()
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
			bt.add(OchreProps.boulder(4 + (i + tier) % 3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s * 1.3, s * 0.8, s)), Vector3(cos(a) * r, tier * BENCH_RISE + (0.25 if tier > 0 else 0.4), sin(a) * r)), rock, STRATA[tier])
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


## Shards of sun-glass in the pan: thin glinting plates in the sand (fewer as it is cleaned).
static func glass_shards(site: Node3D, _stage: int, restore: float, rng: RandomNumberGenerator) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.78, 0.74, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.2
	m.roughness = 0.05
	m.emission_enabled = true
	m.emission = Color(0.3, 0.55, 0.5)
	m.emission_energy_multiplier = 0.25
	var bt := OchreProps.Batch.new()
	for i: int in int(90 * (1.0 - restore * 0.6)):
		var a: float = rng.randf() * TAU
		var r: float = rng.randf_range(12.0, 36.0)
		var s := Vector3(rng.randf_range(0.4, 1.4), 0.05, rng.randf_range(0.3, 0.9))
		bt.box(Vector3(cos(a) * r, 0.05, sin(a) * r), s, m, Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4)))
	for mi: MeshInstance3D in bt.flush(site, false, 250.0):
		mi.set_meta("no_collide", true)


static func _avoid_add(p: Vector2, r: float) -> void:
	OchreSites._avoid.append([p, r])
