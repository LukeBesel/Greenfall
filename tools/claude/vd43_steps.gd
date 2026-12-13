extends RefCounted
## VD43 (issue #98): parked wrecks' wheels and their contact with the road, stripped against repaired,
## at a kerb and in a driveway, on the start town (hub 0) and the open ground round it.
## Measured, per car (site-local metres, + = above the ground, - = sunk into it):
##   town    every parked wreck of the start town's StreetFurniture. Context: "kerb" (its middle on a
##           road band: parked along the kerb), "lot" (parking lot), "open" (vacant lot, forecourt).
##           With wheels: the bottom of each tyre against the ground under it. Without (stripped):
##           the body's four bottom corners against the ground under each.
##           Repaired (56b6e46e only: planet/street_vehicles.gd show_repairs): the same, in the
##           pose the game gives a repaired car (upright, four full tyres). FORCED: drawn with a
##           TownLife whose repair_mix is 1 everywhere (the real one stops refitting while shot).
##           c11b84d9 has no repaired pose ("not in snapshot"): its wrecks are read from the
##           baked wreck meshes (tyre vertices by their paint colour).
##   drive   hinterland cars (the yards' "wreck in the drive" and the field wrecks): the four tyre
##           bottoms against the ground under each; "drive" when a hinterland house stands within 9 m.
## The ground is a physics ray along the site's up (the town's colliders and the hinterland's prop
## body left out), and for the town also the layout's surface (road 0, sidewalk CityView._walk_h()).
## --vd43-shots=DIR (rendered): close frames of the worst kerb wreck, a kerb car on wheels and the
## worst drive car (56b: stripped, then FORCED repaired), and one from the play camera at an ordinary
## distance. Lines: [vd43] ...

const TAG: String = "[vd43]"
const GAP_FLAG: float = 0.05  # a tyre / corner this far off the ground (either way) is listed
const FAULT_M: float = 0.10   # a group with a tyre / corner this far off is a FAULT (cars on their roof left out)

var tree: SceneTree
var so: SliceOrbit
var w: Node
var p: Patch
var args: Dictionary = {}
var faults: Array[String] = []
var notes: Array[String] = []
var space: PhysicsDirectSpaceState3D
var exclude: Array[RID] = []
var sf: Node3D
var site: Node3D
var layout: CityLayout
var walk_h: float = 0.0
var n_shot: int = 0
var town: Array[Dictionary] = []   # {i, ctx, kind, wheels, centre (world), up, gaps: [..], src}
var drive: Array[Dictionary] = []


class FullLife extends TownLife:
	func repair_mix(_key: Vector2i) -> float:
		return 1.0


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for k: int in 900:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	for k: int in 600:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(6.0).timeout
	p = w.get("patch") as Patch
	space = p.get_world_3d().direct_space_state
	exclude.append(p.get_rid())
	sf = _nearest_furniture()
	if sf == null:
		faults.append("no StreetFurniture in the tree")
		_finish()
		return
	site = sf.get_parent() as Node3D
	layout = site.get("layout") as CityLayout
	var city: Node = site.get("city")
	walk_h = float(city.call("_walk_h")) if city and city.has_method("_walk_h") else CityLayout.CURB_H
	var fb: Node = sf.get_node_or_null("FurnitureBody")
	if fb is CollisionObject3D:
		exclude.append((fb as CollisionObject3D).get_rid())
	var hl: Node = so.sites.get("hinterland")
	if hl and hl.get("_body") is CollisionObject3D:
		exclude.append((hl.get("_body") as CollisionObject3D).get_rid())
	print("%s site %s, furniture %s, sidewalk top %.2f m, Lumi %.1f m from the site's middle" % [TAG, site.name, sf.get_path(), walk_h,
		p.global_position.distance_to(site.global_position)])
	if sf.get("_parking") != null:
		_town_56b()
	else:
		_town_c11()
	_summary("town", town)
	if args.has("vd43-shots"):
		await _shots()
	if hl:
		await _go_to_drive(hl)
		_drive(hl)
	_summary("hinterland", drive)
	if args.has("vd43-shots") and hl:
		await _drive_shots()
	_finish()


## The hinterland builds its cars round Lumi only: walk him (FORCED: placed) to the nearest yard
## with a "wreck in the drive" (a car entry with a house within 9 m) and wait for it to fill in.
func _go_to_drive(hl: Node) -> void:
	var dec: Dictionary = hl.get("_decided")
	var houses: Array[Vector3] = []
	var cars_at: Array[Transform3D] = []
	for c: int in dec:
		for en: Array in dec[c]:
			if int(en[0]) >= 0:
				houses.append((en[1] as Transform3D).origin)
			elif int(en[0]) == -1:
				cars_at.append(en[1])
	var lumi: Vector3 = p.global_position
	var best: Transform3D
	var bd: float = INF
	for xf: Transform3D in cars_at:
		var nh: float = INF
		for h: Vector3 in houses:
			nh = minf(nh, h.distance_to(xf.origin))
		if nh <= 9.0 and xf.origin.distance_to(lumi) < bd:
			bd = xf.origin.distance_to(lumi)
			best = xf
	print("%s hinterland: %d car entries decided, %d houses; nearest drive car %.0f m from Lumi" % [TAG, cars_at.size(), houses.size(), bd])
	if bd == INF:
		notes.append("hinterland: no drive car decided round the start")
		return
	var up: Vector3 = best.origin.normalized()
	var side: Vector3 = up.cross(best.basis.z.normalized()).normalized()
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	var stand: Vector3 = tr_.open_spot(best.origin + side * 4.0)
	p.place_on_sphere(stand, (best.origin - stand).normalized())
	for k: int in 40:
		await tree.create_timer(0.5).timeout
		var mmi: MultiMeshInstance3D = hl.get_node_or_null("Prop_car") as MultiMeshInstance3D
		if mmi and mmi.multimesh.instance_count > 0 and not BuildBudget.active():
			break
	await tree.create_timer(4.0).timeout
	print("%s hinterland: Lumi placed %.1f m from that car" % [TAG, p.global_position.distance_to(best.origin)])


# --- The start town --------------------------------------------------------------------------------

func _ctx(local: Vector3) -> String:
	var s: int = layout.surface_at(local.x, local.z)
	if s == CityLayout.Surface.ROAD:
		return "kerb"
	match layout.block_type_at(local.x, local.z):
		CityLayout.Block.PARKING:
			return "lot"
	return "open"


func _ground_local(local: Vector3) -> float:
	return walk_h if layout.surface_at(local.x, local.z) == CityLayout.Surface.SIDEWALK else 0.0


## Height of world point q over the physics ground along `up` (+ above, - sunk); NAN when no hit.
func _gap(q: Vector3, up: Vector3) -> float:
	var ex: Array[RID] = exclude.duplicate()
	for k: int in 6:
		var rq := PhysicsRayQueryParameters3D.create(q + up * 4.0, q - up * 4.0)
		rq.exclude = ex
		var hit: Dictionary = space.intersect_ray(rq)
		if hit.is_empty():
			return NAN
		var col: Object = hit["collider"]
		# The ground: the globe's terrain and the town's flat; a prop box (car, bin) is stepped past.
		if col is StaticBody3D and _is_prop_box(col as StaticBody3D, int(hit["shape"])):
			ex.append(hit["rid"])
			continue
		return (q - (hit["position"] as Vector3)).dot(up)
	return NAN


func _is_prop_box(b: StaticBody3D, shape_i: int) -> bool:
	var owner_id: int = b.shape_find_owner(shape_i)
	if owner_id < 0:
		return false
	var s: Shape3D = b.shape_owner_get_shape(owner_id, 0)
	return s is BoxShape3D or s is CylinderShape3D or s is CapsuleShape3D


func _town_56b() -> void:
	var park: RefCounted = sf.get("_parking")
	var cmap: Dictionary = (park.get_script() as GDScript).get_script_constant_map()
	var L: Array = cmap["LENGTH"]
	var W: Array = cmap["WIDTH"]
	var ax: float = cmap["AXLE_FRACTION"]
	var batches: Dictionary = park.get("_batches")
	var cars: Array = park.get("cars")
	var gx: Transform3D = sf.global_transform
	var up: Vector3 = site.global_transform.basis.y.normalized()
	print("%s town: %d parked cars (planet/street_vehicles.gd); repaired pose present" % [TAG, cars.size()])
	for i: int in cars.size():
		var car: Dictionary = cars[i]
		var k: int = car["kind"]
		var mesh: Mesh = (batches[k] as MultiMesh).mesh
		var bb: AABB = mesh.get_aabb()
		var upright: Transform3D = car["upright"]
		var wreck: Transform3D = car["wreck"]
		var flats: Array = car["flats"]
		var ctx: String = _ctx(upright.origin)
		var e: Dictionary = {"i": i, "ctx": ctx, "kind": k, "centre": gx * upright.origin, "up": up, "src": "56b"}
		# As the game shows it now (no block repaired at a fresh start).
		var stripped: bool = flats.is_empty()
		e["wheels"] = not stripped
		if wreck.basis.y.y < 0.0:
			e["ctx"] = "roof"  # flipped onto its roof: its tyres point up
		e["now"] = _pose_gaps(gx, up, wreck, k, L, W, ax, bb, flats, stripped)
		e["repaired"] = _pose_gaps(gx, up, upright, k, L, W, ax, bb, [0.0, 0.0, 0.0, 0.0], false)
		e["upright"] = upright
		e["wreck"] = wreck
		town.append(e)


## Gaps of a pose: four tyre bottoms (with wheels) or four body bottom corners (stripped), each
## against the physics ground and against the layout's surface.
func _pose_gaps(gx: Transform3D, up: Vector3, pose: Transform3D, k: int, L: Array, W: Array, ax: float, bb: AABB, flats: Array, stripped: bool) -> Dictionary:
	var pts: Array[Vector3] = []
	if stripped:
		var mesh: Mesh = ((sf.get("_parking") as RefCounted).get("_batches")[k] as MultiMesh).mesh
		var vs: Array[Vector3] = []
		for si: int in mesh.get_surface_count():
			for v: Vector3 in (mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				vs.append(pose * v)
		pts = _quadrant_lows(vs, pose.origin, pose.basis.z.normalized())
	else:
		for i: int in 4:
			var side: float = -1.0 if i < 2 else 1.0
			var axle: float = -ax if i % 2 == 0 else ax
			var flat: float = float(flats[i])
			# street_vehicles.gd _wheel_pose: centre at 0.33 - flat, the tyre squashed to that height.
			pts.append(pose * Vector3(side * (W[k] * 0.5 - 0.05), 0.0, axle * L[k]))
	return _measure(gx, up, pts)


## The lowest point of each quadrant round ctr (split along / across the car): a tyre's bottom, or a
## body corner when it has none.
func _quadrant_lows(vs: Array[Vector3], ctr: Vector3, along: Vector3) -> Array[Vector3]:
	along = Vector3(along.x, 0, along.z).normalized()
	var across := Vector3(-along.z, 0, along.x)
	var out: Array[Vector3] = []
	for qa: float in [-1.0, 1.0]:
		for qc: float in [-1.0, 1.0]:
			var best := Vector3(0, INF, 0)
			for v: Vector3 in vs:
				var d2: Vector3 = v - ctr
				if signf(d2.dot(along)) == qa and signf(d2.dot(across)) == qc and v.y < best.y:
					best = v
			if best.y < INF:
				out.append(best)
	return out


func _measure(gx: Transform3D, up: Vector3, pts: Array[Vector3]) -> Dictionary:
	var phys: Array[float] = []
	var lay: Array[float] = []
	var surf: Array[String] = []
	for q: Vector3 in pts:
		phys.append(_gap(gx * q, up))
		lay.append(q.y - _ground_local(q))
		surf.append(["lot", "road", "walk", "building", "yard"][clampi(layout.surface_at(q.x, q.z), 0, 4)] if layout else "?")
	return {"phys": phys, "layout": lay, "surf": surf}


func _town_c11() -> void:
	var rub: Color = KitMat.color("#141416").darkened(0.15)
	var bump: Color = KitMat.color("#2c2e31").darkened(0.15)
	var gx: Transform3D = sf.global_transform
	var up: Vector3 = site.global_transform.basis.y.normalized()
	# Every wreck vertex in furniture-local space, with its paint (tyre / bumper / other), on a 1 m grid.
	var cells: Dictionary = {}
	var nv: int = 0
	for c: Node in sf.get_children():
		if not (c is MeshInstance3D and str(c.name).begins_with("Wrecks_")):
			continue
		var mi: MeshInstance3D = c
		var am: ArrayMesh = mi.mesh as ArrayMesh
		for s: int in am.get_surface_count():
			var arr: Array = am.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var cu: Variant = arr[Mesh.ARRAY_CUSTOM0]
			var paint: bool = am.surface_get_name(s) == "paint" and cu is PackedFloat32Array and (cu as PackedFloat32Array).size() >= v.size() * 4
			for j: int in v.size():
				var q: Vector3 = mi.transform * v[j]
				var tag: int = 0
				if paint:
					var cf: PackedFloat32Array = cu
					var col := Color(cf[j * 4], cf[j * 4 + 1], cf[j * 4 + 2])
					if absf(col.r - rub.r) + absf(col.g - rub.g) + absf(col.b - rub.b) < 0.02:
						tag = 1
					elif absf(col.r - bump.r) + absf(col.g - bump.g) + absf(col.b - bump.b) < 0.02:
						tag = 2
				var key := Vector2i(floori(q.x), floori(q.z))
				if not cells.has(key):
					cells[key] = []
				(cells[key] as Array).append([q, tag])
				nv += 1
	# The cars' frames: their collider boxes (street_furniture.gd _car: W + 0.1 by L + 0.1, 1.47 or 2.2 high).
	var fb: CollisionObject3D = sf.get_node_or_null("FurnitureBody") as CollisionObject3D
	var boxes: Array = []
	if fb:
		for o: int in fb.get_shape_owners():
			for si: int in fb.shape_owner_get_shape_count(o):
				var sh: Shape3D = fb.shape_owner_get_shape(o, si)
				if sh is BoxShape3D:
					var sz: Vector3 = (sh as BoxShape3D).size
					if sz.x > 1.8 and sz.x < 2.15 and sz.z > 3.8 and sz.z < 5.1 and sz.y > 1.0 and sz.y < 2.5:
						boxes.append([sf.global_transform.affine_inverse() * (fb as Node3D).global_transform * fb.shape_owner_get_transform(o), sz])
	print("%s town: %d wreck vertices, %d car collider boxes (c11b84d9 baked wreck meshes; repaired pose not in snapshot)" % [TAG, nv, boxes.size()])
	for bi: int in boxes.size():
		var bx: Transform3D = boxes[bi][0]
		var bs: Vector3 = boxes[bi][1]
		var inv: Transform3D = bx.affine_inverse()
		var ctr: Vector3 = Vector3(bx.origin.x, 0.0, bx.origin.z)
		var tyres: Array[Vector3] = []
		var all: Array[Vector3] = []
		var bump_y: float = 0.0
		var bump_n: int = 0
		var r: int = 4
		for dx: int in range(-r, r + 1):
			for dz: int in range(-r, r + 1):
				var key2 := Vector2i(floori(ctr.x) + dx, floori(ctr.z) + dz)
				if not cells.has(key2):
					continue
				for it: Array in cells[key2]:
					var lq: Vector3 = inv * (it[0] as Vector3)
					if absf(lq.x) > bs.x * 0.5 + 0.3 or absf(lq.z) > bs.z * 0.5 + 0.3:
						continue
					all.append(it[0])
					if int(it[1]) == 1:
						tyres.append(it[0])
					elif int(it[1]) == 2:
						bump_y += (it[0] as Vector3).y
						bump_n += 1
		var with_wheels: bool = tyres.size() > 0
		var flipped: bool = bump_n > 0 and bump_y / bump_n > 0.8
		var along: Vector3 = bx.basis.z.normalized()
		var pts: Array[Vector3] = _quadrant_lows(tyres if with_wheels else all, ctr, along)
		var e: Dictionary = {"i": bi, "ctx": "roof" if flipped else _ctx(ctr), "kind": -1, "centre": gx * ctr, "up": up, "src": "c11",
			"wheels": with_wheels, "now": _measure(gx, up, pts), "local": ctr, "along": along}
		town.append(e)


# --- Hinterland (drives and fields) ----------------------------------------------------------------

func _drive(hl: Node) -> void:
	var mmi: MultiMeshInstance3D = hl.get_node_or_null("Prop_car") as MultiMeshInstance3D
	if mmi == null:
		notes.append("hinterland: no Prop_car")
		return
	# The drawn transforms are the decided entries' own (hinterland.gd _rebuild: prop_l gets e[1] as is,
	# cars within 320 m of Lumi); a headless MultiMesh does not keep its transforms, so read the entries.
	var dec0: Dictionary = hl.get("_decided")
	var car_xfs: Array[Transform3D] = []
	for c0: int in dec0:
		for en0: Array in dec0[c0]:
			if int(en0[0]) == -1 and (en0[1] as Transform3D).origin.distance_to(p.global_position) < 320.0:
				car_xfs.append(en0[1])
	print("%s hinterland: %s, %d cars drawn within 320 m of Lumi" % [TAG, mmi.get_path(), car_xfs.size()])
	var cmap: Dictionary = {}
	var wheels: Array[Vector3] = []
	if sf.get("_parking") != null:
		cmap = ((sf.get("_parking") as RefCounted).get_script() as GDScript).get_script_constant_map()
		var L0: float = (cmap["LENGTH"] as Array)[0]
		var W0: float = (cmap["WIDTH"] as Array)[0]
		for i: int in 4:
			wheels.append(Vector3((-1.0 if i < 2 else 1.0) * (W0 * 0.5 - 0.05), 0.0, (-1.0 if i % 2 == 0 else 1.0) * float(cmap["AXLE_FRACTION"]) * L0))
	else:
		for sx: float in [-0.78, 0.78]:  # hinterland.gd _prop_mesh("car"): tyres r 0.32 at y 0.32
			for sz: float in [-1.35, 1.35]:
				wheels.append(Vector3(sx - 0.11 * signf(sx), 0.0, sz))
	var houses: Array[Vector3] = []
	var dec: Dictionary = hl.get("_decided")
	for c: int in dec:
		for en: Array in dec[c]:
			if int(en[0]) >= 0:
				houses.append((en[1] as Transform3D).origin)
	for i: int in car_xfs.size():
		var xf: Transform3D = car_xfs[i]
		var up: Vector3 = xf.origin.normalized()
		var near_h: float = INF
		for hpos: Vector3 in houses:
			near_h = minf(near_h, hpos.distance_to(xf.origin))
		var phys: Array[float] = []
		var terr: SphereTerrain = hl.get("terrain") as SphereTerrain
		for wpt: Vector3 in wheels:
			# The globe's ground height (SphereTerrain.altitude: the analytic surface the terrain mesh
			# and Lumi's footing follow); the physics ray is used where it reaches ground.
			var g: float = _gap(xf * wpt, up)
			phys.append(terr.altitude(xf * wpt) if terr else g)
		drive.append({"i": i, "ctx": "drive" if near_h <= 9.0 else "field", "centre": xf.origin, "up": up, "xf": xf, "house_m": near_h,
			"wheels": true, "now": {"phys": phys, "layout": [], "surf": []}, "tilt": rad_to_deg(xf.basis.y.normalized().angle_to(up)),
			"lumi_m": xf.origin.distance_to(p.global_position)})


# --- Report ----------------------------------------------------------------------------------------

func _span(a: Array) -> Vector2:
	var lo: float = INF
	var hi: float = -INF
	for v: float in a:
		if is_nan(v):
			continue
		lo = minf(lo, v)
		hi = maxf(hi, v)
	return Vector2(lo, hi)


func _fmt(a: Array) -> String:
	var out: PackedStringArray = []
	for v: float in a:
		out.append("nan" if is_nan(v) else "%+.3f" % v)
	return "[" + ", ".join(out) + "]"


func _line(label: String, e: Dictionary, key: String) -> String:
	var m: Dictionary = e[key]
	var s: Vector2 = _span(m["phys"])
	var extra: String = ""
	if not (m["layout"] as Array).is_empty():
		extra = "; against the layout %s over %s" % [_fmt(m["layout"]), str(m["surf"])]
	return "%s %s #%d %s %s %s: %s off the ground %s (lowest %+.3f, highest %+.3f)%s%s" % [TAG, label, e["i"], e["ctx"], key,
		"tyres" if (e["wheels"] or key == "repaired") else "body corners (stripped)", "tyre bottoms" if (e["wheels"] or key == "repaired") else "corners",
		_fmt(m["phys"]), s.x, s.y, extra, (" tilt %.1f deg, house %.1f m, %.0f m from Lumi" % [e["tilt"], e["house_m"], e["lumi_m"]]) if e.has("tilt") else ""]


func _summary(label: String, list: Array[Dictionary]) -> void:
	var groups: Dictionary = {}
	for e: Dictionary in list:
		for key: String in ["now", "repaired"]:
			if not e.has(key):
				continue
			var g: String = "%s %s %s" % [e["ctx"], key, "wheels" if (e["wheels"] or key == "repaired") else "stripped"]
			if not groups.has(g):
				groups[g] = {"n": 0, "lo": INF, "hi": -INF, "off": 0, "sunk": 0, "float": 0, "nan": 0}
			var gg: Dictionary = groups[g]
			gg["n"] += 1
			var s: Vector2 = _span(e[key]["phys"])
			if s.x == INF:
				gg["nan"] += 1
				continue
			gg["lo"] = minf(gg["lo"], s.x)
			gg["hi"] = maxf(gg["hi"], s.y)
			if s.x < -GAP_FLAG:
				gg["sunk"] += 1
			if s.y > GAP_FLAG:
				gg["float"] += 1
			if s.x < -GAP_FLAG or s.y > GAP_FLAG:
				gg["off"] += 1
				print(_line(label, e, key))
	for g: String in groups:
		var gg3: Dictionary = groups[g]
		if not g.begins_with("roof") and gg3["n"] > gg3["nan"] and (gg3["lo"] < -FAULT_M or gg3["hi"] > FAULT_M):
			faults.append("%s %s: contact %+.3f .. %+.3f m (beyond %.2f m)" % [label, g, gg3["lo"], gg3["hi"], FAULT_M])
	for g: String in groups:
		var gg2: Dictionary = groups[g]
		print("%s %s %s: %d cars, contact %+.3f .. %+.3f m; %d with a point more than %.2f m off (%d sunk, %d floating); %d unmeasured" % [TAG, label, g,
			gg2["n"], gg2["lo"], gg2["hi"], gg2["off"], GAP_FLAG, gg2["sunk"], gg2["float"], gg2["nan"]])


# --- Frames ----------------------------------------------------------------------------------------

func _pick(list: Array[Dictionary], ctx: String, wheels: bool, key: String = "now") -> Dictionary:
	var best: Dictionary = {}
	var bd: float = -1.0
	for e: Dictionary in list:
		if e["ctx"] != ctx or bool(e["wheels"]) != wheels:
			continue
		var s: Vector2 = _span(e[key]["phys"])
		if s.x == INF:
			continue
		var d: float = maxf(absf(s.x), absf(s.y))
		if d > bd and (e["centre"] as Vector3).distance_to(p.global_position) < 300.0:
			bd = d
			best = e
	return best


func _shots() -> void:
	var dir: String = str(args["vd43-shots"])
	DirAccess.make_dir_recursive_absolute(dir)
	var picks: Array = [["kerb_stripped", _pick(town, "kerb", false)], ["kerb_wheels", _pick(town, "kerb", true)],
		["lot_stripped", _pick(town, "lot", false)]]
	var tl: Node = site.get_node_or_null("TownLife")
	for pk: Array in picks:
		var e: Dictionary = pk[1]
		if e.is_empty():
			print("%s shot %s: no such car" % [TAG, pk[0]])
			continue
		print("%s shot %s: car #%d at %s" % [TAG, pk[0], e["i"], str(e["centre"])])
		await _close(e, pk[0])
		if e["src"] == "56b" and pk[0] != "drive" and sf.has_method("show_vehicle_repairs"):
			if tl:
				tl.set_process(false)
			sf.call("show_vehicle_repairs", FullLife.new())  # FORCED: every car repaired
			await tree.create_timer(0.5).timeout
			await _close(e, pk[0] + "_repaired_forced")
			sf.call("show_vehicle_repairs", tl if tl else null)
			if tl:
				tl.set_process(true)
	# The play camera at an ordinary distance: Lumi 3.5 m beside the worst stripped kerb wreck, facing it.
	var e2: Dictionary = picks[0][1] if not (picks[0][1] as Dictionary).is_empty() else picks[1][1]
	if not e2.is_empty():
		var c: Vector3 = e2["centre"]
		var up: Vector3 = e2["up"]
		var side: Vector3 = _side_of(e2)
		var stand: Vector3 = c + side * 3.5
		var tr_: TargetReach = TargetReach.for_world(w, true, p)
		stand = tr_.open_spot(stand)
		p.place_on_sphere(stand, (c - stand).normalized())
		var cam: Node = so.get("cam")
		if cam and cam.has_method("reset_frame"):
			cam.call("reset_frame", (c - stand).normalized())
		await tree.create_timer(3.0).timeout
		print("%s shot play: Lumi %.1f m from car #%d, camera %.1f m from Lumi" % [TAG, stand.distance_to(c), e2["i"],
			tree.root.get_viewport().get_camera_3d().global_position.distance_to(p.global_position)])
		await _shot("play_distance")


func _drive_shots() -> void:
	var e: Dictionary = _pick(drive, "drive", true)
	if e.is_empty():
		e = _pick(drive, "field", true)
	if e.is_empty():
		print("%s shot drive: no car" % TAG)
		return
	print("%s shot drive: car #%d (%s) at %s" % [TAG, e["i"], e["ctx"], str(e["centre"])])
	await _close(e, "drive", false)


func _side_of(e: Dictionary) -> Vector3:
	var up: Vector3 = e["up"]
	var fwd: Vector3
	if e.has("upright"):
		fwd = (sf.global_transform.basis * (e["upright"] as Transform3D).basis.z).normalized()
	elif e.has("xf"):
		fwd = (e["xf"] as Transform3D).basis.z.normalized()
	else:
		fwd = (sf.global_transform.basis * (e["along"] as Vector3)).normalized()
	var s: Vector3 = up.cross(fwd).normalized()
	# The side away from the road's middle when it is a kerb car: the camera looks from the sidewalk.
	return s


func _close(e: Dictionary, name: String, move_lumi: bool = true) -> void:
	var c: Vector3 = e["centre"]
	var up: Vector3 = e["up"]
	var side: Vector3 = _side_of(e)
	var fwd: Vector3 = up.cross(side).normalized()
	var old: Camera3D = tree.root.get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.fov = 50.0
	tree.root.add_child(cam)
	for k: int in 2:
		var s2: Vector3 = side * (1.0 if k == 0 else -1.0)
		var eye: Vector3 = c + s2 * 3.6 + fwd * 1.4 + up * 0.55
		cam.global_position = eye
		cam.look_at(c + up * 0.3 + fwd * 0.6, up)
		cam.current = true
		if move_lumi:
			p.place_on_sphere(c + s2 * 8.0, -s2)  # Lumi near so the town stays streamed in
		await tree.create_timer(1.5).timeout
		await _shot("%s_side%d" % [name, k])
	cam.current = false
	cam.queue_free()
	if old:
		old.current = true


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	if img:
		n_shot += 1
		var fn: String = str(args["vd43-shots"]).path_join("%02d_%s.png" % [n_shot, name])
		img.save_png(fn)
		print("%s shot %s" % [TAG, fn])


# --- Plumbing --------------------------------------------------------------------------------------

func _nearest_furniture() -> Node3D:
	var best: Node3D = null
	var bd: float = INF
	for n: Node in tree.root.find_children("*", "StreetFurniture", true, false):
		var d: float = (n as Node3D).global_position.distance_to(p.global_position)
		if d < bd:
			bd = d
			best = n
	return best


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _finish() -> void:
	print("%s notes: %d" % [TAG, notes.size()])
	for n: String in notes:
		print("%s NOTE %s" % [TAG, n])
	print("%s %s (%d faults)" % [TAG, "PASS" if faults.is_empty() else "FAIL", faults.size()])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	tree.quit(1 if not faults.is_empty() else 0)
