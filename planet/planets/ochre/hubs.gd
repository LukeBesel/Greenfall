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
const SLAG := Color(0.5, 0.4, 0.38)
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

## Heliostats in arcs north-east of the yard, all aimed at a receiver on a lattice tower. Ruined:
## dusty brown panes, a third of them tipped or fallen, the receiver dark. Woken: bright steel panes
## turned to the tower, its receiver glowing warm.
static func mirror_field(site: Node3D, b: KitMesh.Builder, stage: int) -> Dictionary:
	var broken: bool = stage <= 1
	var tower := Vector3(20.0, 0, -16.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7311
	# The receiver tower: four legs, cross braces, a deck, the receiver box and its glowing face.
	var h: float = 17.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.rod("dark_steel", tower + Vector3(sx * 2.2, 0, sz * 2.2), tower + Vector3(sx * 1.0, h, sz * 1.0), 0.16)
	for k: int in 5:
		var y0: float = k * h / 5.0
		var y1: float = (k + 1) * h / 5.0
		var w0: float = lerpf(2.2, 1.0, y0 / h)
		var w1: float = lerpf(2.2, 1.0, y1 / h)
		for s: float in [-1.0, 1.0]:
			b.rod("paint:accent", tower + Vector3(-w0, y0, s * w0), tower + Vector3(w1, y1, s * w1), 0.06)
			b.rod("paint:accent", tower + Vector3(s * w0, y0, -w0), tower + Vector3(s * w1, y1, w1), 0.06)
	b.add("concrete", KitMesh.bevel_cylinder(3.2, 0.6, 0.1, 12), KitMesh.xf(tower))
	b.box("paint:main", Vector3(3.4, 0.3, 3.4), KitMesh.xf(tower + Vector3(0, h, 0)))
	b.box("paint:main" if not broken else "rusty", Vector3(2.6, 3.2, 2.6), KitMesh.xf(tower + Vector3(0, h + 1.75, 0), Vector3(0, 0, -6.0 if broken else 0.0)))
	for k: int in 4:
		var a: float = PI * 0.5 * k
		var face: Transform3D = KitMesh.xf(tower + Vector3(sin(a) * 1.32, h + 1.9, cos(a) * 1.32), Vector3(0, rad_to_deg(a), 0))
		b.box("trim:warm" if not broken else "dark_steel", Vector3(2.0, 2.2, 0.06), face)
	b.box("hazard", Vector3(3.5, 0.25, 3.5), KitMesh.xf(tower + Vector3(0, h + 0.28, 0)))
	KitProps.ladder(b, KitMesh.xf(tower + Vector3(0, 0.3, 2.2)), h - 0.2)
	_avoid_add(Vector2(tower.x, tower.z), 5.0)
	# The heliostats: arcs round the tower on its yard side and behind it.
	var placed: int = 0
	for row: int in MIRROR_ROWS:
		var rad: float = 9.0 + row * 5.5
		var n: int = 7 + row * 3
		for i: int in n:
			var a: float = lerpf(-0.35, PI * 1.25, (i + 0.5) / float(n)) + (0.08 if row % 2 == 1 else 0.0)
			var p := tower + Vector3(cos(a) * rad, 0, sin(a) * rad)
			if p.length() < 14.0 or p.length() > 43.0:  # keep the yard's middle and the site edge clear
				continue
			_heliostat(b, p, tower + Vector3(0, h + 1.8, 0), broken and rng.randf() < 0.35, broken, rng)
			placed += 1
	if stage >= 4:
		for k: int in 3:
			KitProps.planter(b, KitMesh.xf(tower + Vector3(-5.0 + k * 2.6, 0, 5.5)), 2.2, OchreSites.kit_state(stage))
	return {"pos": tower + Vector3(-3.0, 0, 6.0), "top": tower + Vector3(0, h + 4.0, 0)}


## One sun mirror on its post, turned to `aim` (half way between the suns' sky and the receiver).
static func _heliostat(b: KitMesh.Builder, p: Vector3, aim: Vector3, fallen: bool, dusty: bool, rng: RandomNumberGenerator) -> void:
	var post: float = 1.9
	b.cyl("dark_steel", 0.09, post, KitMesh.xf(p), 0.02, 8)
	b.box("dark_steel", Vector3(0.5, 0.2, 0.5), KitMesh.xf(p + Vector3(0, 0.1, 0)))
	var to: Vector3 = (aim - (p + Vector3(0, post, 0))).normalized()
	var yaw: float = rad_to_deg(atan2(to.x, to.z))
	# The pane faces half way between straight up and the receiver (a mirror bounces the sun).
	var n: Vector3 = (to + Vector3.UP).normalized()
	var tilt: float = rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
	if fallen:
		tilt = rng.randf_range(62.0, 85.0)
		yaw += rng.randf_range(-40.0, 40.0)
	var head: Transform3D = KitMesh.xf(p + Vector3(0, post + 0.1, 0), Vector3(0, yaw, 0)) * KitMesh.xf(Vector3.ZERO, Vector3(tilt, 0, 0))
	b.box("paint:accent" if not dusty else "rusty", Vector3(2.5, 0.1, 1.7), head)
	b.box("steel" if not dusty else "dark_steel", Vector3(2.36, 0.05, 1.56), head * KitMesh.xf(Vector3(0, 0.07, 0)))
	if not dusty:
		b.box("trim:cool", Vector3(2.3, 0.01, 0.05), head * KitMesh.xf(Vector3(0, 0.1, -0.6)))


# --- Truck Stop OH-7 ------------------------------------------------------------------------------------

## The giant haul truck OH-7, parked for years: twice the depot trucks' size, its wheels in drifted
## sand while ruined, the fuel tank beside it (the landmark), a little lizard under the bumper, a
## cordon and salvage crates round it. Woken: dug out, lamps on, fuel hose to the tank.
static func truck_stop(site: Node3D, stage: int, _restore: float, rng: RandomNumberGenerator) -> Dictionary:
	var ruined: bool = stage <= 1
	var st: String = OchreSites.kit_state(stage)
	var truck_xf := Transform3D(Basis(Vector3.UP, -0.55) * Basis.from_scale(Vector3.ONE * 2.1), Vector3(-6.0, 0.0, -4.0))
	var tb := OchreProps.Batch.new()
	OchreSites.truck(tb, truck_xf, OchreSites._paint(stage), ruined)
	# Drifted sand against the wheels while ruined.
	if ruined:
		for k: int in 7:
			var off := Vector3(rng.randf_range(-7.0, 7.0), -0.4, rng.randf_range(-4.0, 4.0))
			var s: float = rng.randf_range(2.2, 3.6)
			tb.add(OchreProps.boulder(8 + k % 3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s * 1.6, s * 0.45, s)), truck_xf * (off / 2.1)), rock_mat(), SAND)
	tb.flush(site, true, 900.0)
	OchreSites._avoid.append([Vector2(-6.0, -4.0), 15.0])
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
	var tk := Vector3(14.0, 0, -12.0)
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
		for p: Vector3 in [Vector3(22.0, 0, 4.0), Vector3(-20.0, 0, 14.0), Vector3(4.0, 0, 22.0), Vector3(-22.0, 0, -18.0)]:
			KitProps.lamp_post(b, KitMesh.xf(p), 4.5, st)
	else:
		KitProps.debris(b, KitMesh.xf(Vector3(6.0, 0, 6.0)), 10.0, 30)
	OchreSites._avoid.append([Vector2(tk.x, tk.z), 7.0])
	# The cordon round the dig and the salvage crates.
	for k: int in 16:
		var a: float = TAU * k / 16.0
		var p := Vector3(cos(a) * 32.0, 0, sin(a) * 28.0)
		var tilt: float = (rng.randf_range(-35.0, 35.0) if ruined and k % 3 == 0 else 0.0)
		b.box("hazard", Vector3(1.8, 0.75, 0.3), KitMesh.xf(p + Vector3(0, 0.38, 0), Vector3(tilt, -rad_to_deg(a) + 90.0, 0)))
	KitProps.crate_stack(b, KitMesh.xf(Vector3(18.0, 0, 10.0), Vector3(0, 25, 0)), 5, st)
	for k: int in 4:
		KitProps.barrel(b, KitMesh.xf(Vector3(10.0 + k * 0.8, 0, -18.0)), "paint:barrel", ruined and k % 2 == 0)
	if stage >= 2:
		OchreSites._kb(site, "module_small", Vector3(-24.0, 0, 14.0), 60.0, stage, 91)
	if stage >= 4:
		for k: int in 4:
			KitProps.planter(b, KitMesh.xf(Vector3(-4.0 + k * 3.0, 0, 18.0)), 2.2, st)
	OchreSites._kit_commit(site, b, stage, "TruckStop")
	var front: Vector3 = tk + Basis(Vector3.UP, deg_to_rad(30.0)) * Vector3(4.6, 0, 0)
	return {"pos": front, "top": tk + Vector3(0, 6.0, 0)}


# --- Bench Cut, Slag Dunes, Sun-Glass Flats --------------------------------------------------------------

## The first pit's wall behind the yard: three stepped benches rising in an arc from north-west to
## north-east, 36-46 m out, sand banked at each foot, tailings on the steps.
static func bench_wall(site: Node3D, _b: KitMesh.Builder, stage: int, rng: RandomNumberGenerator) -> void:
	# Repair brings back the truck's front wheel and opens the survey
	# beyond the pit. Until then keep the normal path to the bench.
	if stage >= 2:
		site.set_meta("quarry_rim", 49.0)
	var rock: Material = rock_mat()
	var bt := OchreProps.Batch.new()
	for tier: int in 3:
		var r: float = 36.0 + tier * 3.4
		var h: float = 4.0 + tier * 4.0
		var segs: int = 22
		for i: int in segs:
			var a: float = lerpf(PI * 1.05, PI * 1.95, (i + 0.5) / segs)
			var p := Vector3(cos(a) * r, h * 0.5 - 0.3, sin(a) * r)
			var w: float = TAU * r / 44.0 + 0.6
			bt.box(p, Vector3(w, h, 3.6), rock, Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, rng.randf_range(-0.04, 0.04)), STRATA[tier])
			if i % 3 == tier % 3:
				var s: float = rng.randf_range(1.0, 2.2)
				bt.add(OchreProps.boulder(4 + (i + tier) % 3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s * 1.4, s * 0.5, s)), Vector3(cos(a) * (r - 2.2), 0.0, sin(a) * (r - 2.2))), rock, SAND)
	bt.flush(site, true, 1200.0)
	if stage >= 2:
		var kb := KitMesh.Builder.new(5900 + stage, OchreSites.KIT_PALETTE, OchreSites.kit_state(stage))
		for k: int in 8:
			var a0: float = lerpf(PI * 1.1, PI * 1.9, k / 8.0)
			var a1: float = a0 + 0.09
			KitProps.railing(kb, Transform3D.IDENTITY, Vector3(cos(a0) * 42.8, 12.0, sin(a0) * 42.8), Vector3(cos(a1) * 42.8, 12.0, sin(a1) * 42.8), 1.0, "paint:rail", OchreSites.kit_state(stage))
		OchreSites._kit_commit(site, kb, stage, "BenchRail")


## Build the long slopes in yard metres so the quarry texture keeps a constant scale.
## The grooves run downhill, with a dust apron and iron-rich seams in the exposed cuts.
static func _slag_slope(st: SurfaceTool, origin: Vector3, yaw: float, size: float, height: float, seed_v: int) -> void:
	const SIDES := 36
	const RINGS := 12
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 0.67
	noise.fractal_octaves = 3
	var points := PackedVector3Array([origin + Vector3.UP * height])
	var colors := PackedColorArray([SLAG])
	for ring: int in range(1, RINGS + 1):
		var t := float(ring) / RINGS
		for i: int in SIDES:
			var angle := TAU * i / SIDES
			var d := Vector3(cos(angle), 0, sin(angle))
			var cut := noise.get_noise_2d(d.x * 4.0, d.z * 4.0)
			var p := d * Vector3(1.55, 0, 1) * size * t * (1.0 + 0.23 * cut)
			var ridge := noise.get_noise_2d(p.x, p.z)
			var fold := sin(t * PI)
			p.y = height * (1.0 - t + fold * (0.09 + 0.32 * cut + 0.19 * ridge)) - 0.52 * t
			var seam := sin(p.y * 8.0 + p.x * 0.35 + ridge)
			var tint := SLAG.lerp(STRATA[1], smoothstep(0.5, 1.0, seam) * 0.48)
			tint = tint.darkened(clampf(0.14 - ridge * 0.43 - cut * 0.36, 0.0, 0.6))
			points.append(origin + p.rotated(Vector3.UP, yaw))
			colors.append(tint.lerp(SAND, smoothstep(0.0, 0.88, 0.72 - p.y)))
	st.set_smooth_group(seed_v)
	for ring: int in RINGS:
		for i: int in SIDES:
			var a := 1 + ring * SIDES + i
			var b := 1 + ring * SIDES + (i + 1) % SIDES
			for j: int in ([0, a, b] if ring == 0 else [a - SIDES, a, b, a - SIDES, b, b - SIDES]):
				st.set_color(colors[j])
				st.add_vertex(points[j])
	st.set_smooth_group(-1)


## Dark heaps of slag south and west of the yard (Slag Dunes).
static func slag_heaps(site: Node3D, stage: int, rng: RandomNumberGenerator) -> void:
	var bt := OchreProps.Batch.new()
	var dark: Material = rock_mat()
	for k: int in 9:
		var a: float = lerpf(PI * 0.15, PI * 1.05, k / 8.0) + rng.randf_range(-0.08, 0.08)
		var r: float = rng.randf_range(33.0, 41.0)
		var s: float = rng.randf_range(4.0, 7.0)
		_slag_slope(bt.st_for(dark), Vector3(cos(a) * r, 0, sin(a) * r), rng.randf() * TAU, s, s * (0.52 if stage <= 3 else 0.36), 323 + k)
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
