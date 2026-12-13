extends Node
## [VD36, issue #98] Planet 1 (Verdance) only. Probe, no production change.
## Each time a town's StreetFurniture is built (the start town, then each --orbit-hop arrival), the
## probe collects every parked vehicle in that town's site from its collider: a box whose size is
## one of the vehicle sizes StreetFurniture._car gives (width + 0.1, height, length + 0.1; the
## sizes differ between c11b84d9 and 56b6e46e and are listed in SIZES). For every pair it computes
## the true gap between the two ROTATED footprints (convex polygon distance in the town's ground
## plane), and reports the closest pairs: the collider gap (what stops Lumi) and the body (bumper)
## gap between the rotated body footprints (BODY), the yaw difference and the kinds. Overlapping footprints are reported as overlaps.
## Can Lumi pass with a bale: a carried bale has no collider (JunkCube.set_carried disables its
## shape), so Lumi's solid with a bale is his own cylinder (Patch.BODY_R 0.5, height 0.95, lifted
## 0.25). The probe sweeps exactly that shape with his collision mask through the gap, 3 m each
## side of its narrowest point, along the gap's own direction, and names what stops it. The bale
## (up to 0.6 m, carried 1.3 m up) is compared with the vehicle roof heights separately.

const TAG := "[vd36]"
## [width, height, length] of the colliders: c11b84d9 then 56b6e46e.
## PropColliders.box_shape rounds every size to 0.05 m, so these are the rounded sizes.
const SIZES := [
	[1.9, 1.45, 4.4], [1.9, 1.45, 3.9], [2.05, 2.2, 4.9],
	[1.9, 1.45, 4.0], [1.9, 1.45, 3.55], [2.05, 2.2, 4.35],
]
## The bodies themselves [width, length] (StreetFurniture._car / street_vehicles.gd).
const BODY := [[1.78, 4.3], [1.78, 3.8], [1.95, 4.8], [1.78, 3.90], [1.78, 3.45], [1.95, 4.25]]
const KIND := ["saloon", "hatch", "van", "saloon", "hatch", "van"]
const TOP_N := 3
var seen := {}
var gt := 0.0
var towns: Array = []
var hop_n := 0
var done_after := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--orbit-hop="):
			hop_n = a.get_slice("=", 1).split(",").size()
	_run.call_deferred()


func _process(delta: float) -> void:
	gt += delta


func say(s: String) -> void:
	print("%s %s" % [TAG, s])


func _run() -> void:
	var wall := Time.get_ticks_msec()
	var fr := 0
	while Time.get_ticks_msec() - wall < 1500000:
		await get_tree().process_frame
		fr += 1
		if fr % 1200 == 0:
			var names := PackedStringArray()
			for f2: Node in get_tree().root.find_children("*", "StreetFurniture", true, false):
				names.append("%s(%s)" % [f2.get_parent().name, "body" if f2.get_node_or_null("FurnitureBody") else "nobody"])
			say("debug frame %d loader %s furniture %s" % [fr, str(Loader.active), ", ".join(names)])
		if Loader.active:
			continue
		for f: Node in get_tree().root.find_children("*", "StreetFurniture", true, false):
			if not is_instance_valid(f):
				continue
			# Every far town's node is named VerdanceSite_ruin_block: key on the hub index too.
			var key := "%s hub %s (%s)" % [str(f.get_parent().name), str(f.get_parent().get("hub_index")), str(f.get_parent().get("district_name"))]
			if seen.has(key) or not f.is_inside_tree():
				continue
			if f.get_node_or_null("FurnitureBody") == null:
				continue
			# The site builds over many frames (BuildBudget): wait for its `made`, else the wrecks
			# may only be partly placed (the first VD36 run measured two towns half built).
			if f.get_parent().get("_made") != true:
				continue
			seen[key] = true
			for i in 30:
				await get_tree().process_frame
			await get_tree().physics_frame
			await get_tree().physics_frame
			if not is_instance_valid(f):
				seen.erase(key)
				break
			_measure(f, key)
			break  # the list may hold towns freed meanwhile: look again next frame
		if seen.size() >= hop_n + 1:
			break
	_summary()
	get_tree().quit(0)


func _kind_of(size: Vector3) -> int:
	for i: int in SIZES.size():
		var s: Array = SIZES[i]
		if absf(size.x - s[0]) < 0.011 and absf(size.y - s[1]) < 0.011 and absf(size.z - s[2]) < 0.011:
			return i
	return -1


func _measure(f: Node3D, key: String) -> void:
	var cars: Array = []
	var inv := f.global_transform.affine_inverse()
	for cs: Node in f.find_children("*", "CollisionShape3D", true, false):
		var sh := (cs as CollisionShape3D).shape
		if not sh is BoxShape3D or (cs as CollisionShape3D).disabled:
			continue
		var k := _kind_of((sh as BoxShape3D).size)
		if k < 0:
			continue
		var xf: Transform3D = inv * (cs as Node3D).global_transform
		var sz: Vector3 = (sh as BoxShape3D).size
		var c := Vector2(xf.origin.x, xf.origin.z)
		var ax := Vector2(xf.basis.x.x, xf.basis.x.z).normalized() * sz.x * 0.5
		var az := Vector2(xf.basis.z.x, xf.basis.z.z).normalized() * sz.z * 0.5
		var poly := PackedVector2Array([c + ax + az, c - ax + az, c - ax - az, c + ax - az])
		var bx := Vector2(xf.basis.x.x, xf.basis.x.z).normalized() * float(BODY[k][0]) * 0.5
		var bz := Vector2(xf.basis.z.x, xf.basis.z.z).normalized() * float(BODY[k][1]) * 0.5
		var body := PackedVector2Array([c + bx + bz, c - bx + bz, c - bx - bz, c + bx - bz])
		cars.append({"c": c, "poly": poly, "body": body, "kind": k, "size": sz, "yaw": rad_to_deg(atan2(xf.basis.z.x, xf.basis.z.z)),
			"ground": xf.origin.y - sz.y * 0.5, "node": cs})
	var pairs: Array = []
	for i: int in cars.size():
		for j: int in range(i + 1, cars.size()):
			var a: Dictionary = cars[i]
			var b: Dictionary = cars[j]
			if a.c.distance_to(b.c) > 9.0:
				continue
			var r := _poly_gap(a.poly, b.poly)
			pairs.append({"i": i, "j": j, "gap": r.gap, "pa": r.pa, "pb": r.pb, "overlap": r.overlap})
	pairs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.gap < y.gap)
	var town := {"key": key, "cars": cars.size(), "pairs": []}
	say("TOWN %s: %d parked vehicles, %d pairs within 9 m" % [key, cars.size(), pairs.size()])
	var overlaps := 0
	for p: Dictionary in pairs:
		if p.overlap:
			overlaps += 1
	for n: int in mini(TOP_N, pairs.size()):
		var p: Dictionary = pairs[n]
		var a: Dictionary = cars[p.i]
		var b: Dictionary = cars[p.j]
		var dyaw := absf(wrapf(a.yaw - b.yaw, -90.0, 90.0))
		var pt := _pass_test(f, p, a, b)
		var aa_gap := _aabb_gap(a.poly, b.poly)
		var bg: Dictionary = _poly_gap(a.body, b.body)
		p["body_gap"] = -1.0 if bg.overlap else float(bg.gap)
		var line := "  #%d %s@(%.1f,%.1f) yaw %.0f  +  %s@(%.1f,%.1f) yaw %.0f | collider gap %.3f m, body (bumper) gap %.3f m%s, yaw diff %.1f deg, axis-aligned box gap %.3f | Lumi with bale (1.00 m solid): %s" % [
			n + 1, KIND[a.kind], a.c.x, a.c.y, a.yaw, KIND[b.kind], b.c.x, b.c.y, b.yaw,
			p.gap, p.body_gap, " (OVERLAP)" if p.overlap else "", dyaw, aa_gap, pt.text]
		say(line)
		(town.pairs as Array).append({"gap": p.gap, "body_gap": p.body_gap, "pass": pt.ok, "dyaw": dyaw, "kinds": [KIND[a.kind], KIND[b.kind]], "why": pt.text})
	say("TOWN %s: %d overlapping pairs" % [key, overlaps])
	towns.append(town)


## Distance between two convex quads (0 and overlap = true if they intersect).
func _poly_gap(a: PackedVector2Array, b: PackedVector2Array) -> Dictionary:
	if not Geometry2D.intersect_polygons(a, b).is_empty():
		return {"gap": 0.0, "pa": a[0], "pb": b[0], "overlap": true}
	var best := INF
	var pa := Vector2.ZERO
	var pb := Vector2.ZERO
	for pass_i: int in 2:
		var p := a if pass_i == 0 else b
		var q := b if pass_i == 0 else a
		for v: Vector2 in p:
			for e: int in 4:
				var c := Geometry2D.get_closest_point_to_segment(v, q[e], q[(e + 1) % 4])
				var d := v.distance_to(c)
				if d < best:
					best = d
					pa = v if pass_i == 0 else c
					pb = c if pass_i == 0 else v
	return {"gap": best, "pa": pa, "pb": pb, "overlap": false}


func _aabb_gap(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var ra := Rect2(a[0], Vector2.ZERO)
	var rb := Rect2(b[0], Vector2.ZERO)
	for v: Vector2 in a:
		ra = ra.expand(v)
	for v: Vector2 in b:
		rb = rb.expand(v)
	var dx := maxf(0.0, maxf(ra.position.x - rb.end.x, rb.position.x - ra.end.x))
	var dy := maxf(0.0, maxf(ra.position.y - rb.end.y, rb.position.y - ra.end.y))
	return Vector2(dx, dy).length()


## Lumi's own solid (his cylinder; the bale he carries has no collider) swept through the gap.
func _pass_test(f: Node3D, p: Dictionary, a: Dictionary, b: Dictionary) -> Dictionary:
	if p.overlap or p.gap < 0.01:
		return {"ok": false, "text": "NO (no gap)"}
	var n: Vector2 = (p.pb - p.pa).normalized()
	var d := Vector2(-n.y, n.x)
	var mid: Vector2 = (p.pa + p.pb) * 0.5
	var ground: float = (float(a.ground) + float(b.ground)) * 0.5
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.5
	cyl.height = 0.95
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cyl
	q.collision_mask = 1 | 4 | PhysLayers.PROP
	var space := f.get_world_3d().direct_space_state
	var basis := f.global_transform.basis.orthonormalized()
	var up := basis.y
	var lift := 0.25 + 0.475 + 0.02  # his hover, plus 2 cm so the paving's own top does not count
	var to_g := func(v: Vector2) -> Vector3:
		return f.global_transform * Vector3(v.x, ground, v.y) + up * lift
	var start: Vector3 = to_g.call(mid - d * 3.0)
	var end: Vector3 = to_g.call(mid + d * 3.0)
	q.transform = Transform3D(basis, start)
	var at_start := space.intersect_shape(q, 4)
	q.transform = Transform3D(basis, to_g.call(mid))
	var at_mid := space.intersect_shape(q, 8)
	q.transform = Transform3D(basis, start)
	q.motion = end - start
	var frac := space.cast_motion(q)
	var mid_names := _names(at_mid)
	var gap_ok: bool = float(p.gap) >= 1.0
	var swept := not frac.is_empty() and frac[0] >= 0.999
	var text := "%s (gap %s 1.00 m; standing in the gap hits [%s]; sweep 6 m through it %s%s)" % [
		"YES" if gap_ok and swept else "NO", ">=" if gap_ok else "<", mid_names,
		"clear" if swept else "stops at %.0f%%" % (100.0 * (frac[0] if not frac.is_empty() else 0.0)),
		"" if at_start.is_empty() else ", start blocked by [%s]" % _names(at_start)]
	return {"ok": gap_ok and swept, "text": text}


func _names(hits: Array) -> String:
	var out := PackedStringArray()
	for h: Dictionary in hits:
		var o: Object = h.get("collider")
		var nm := str((o as Node).name) if o is Node else str(o)
		var sid: int = int(h.get("shape", -1))
		if o is CollisionObject3D and sid >= 0:
			var owner_id: int = (o as CollisionObject3D).shape_find_owner(sid)
			var own: Object = (o as CollisionObject3D).shape_owner_get_owner(owner_id)
			if own is CollisionShape3D and (own as CollisionShape3D).shape is BoxShape3D:
				var k := _kind_of(((own as CollisionShape3D).shape as BoxShape3D).size)
				nm += "/" + (KIND[k] if k >= 0 else "box %s" % str(((own as CollisionShape3D).shape as BoxShape3D).size))
		out.append(nm)
	return ", ".join(out)


func _summary() -> void:
	say("SUMMARY %d towns measured" % towns.size())
	var worst := {}
	for t: Dictionary in towns:
		if (t.pairs as Array).is_empty():
			say("  %s: %d vehicles, no pair within 9 m" % [t.key, t.cars])
			continue
		var p: Dictionary = t.pairs[0]
		say("  %s: %d vehicles, closest body gap %.3f m (collider %.3f), yaw diff %.1f, %s/%s, Lumi with bale passes: %s" % [
			t.key, t.cars, p.body_gap, p.gap, p.dyaw, p.kinds[0], p.kinds[1], "yes" if p.pass else "NO"])
		if worst.is_empty() or float(p.gap) < float(worst.gap):
			worst = p.duplicate()
			worst["town"] = t.key
	if not worst.is_empty():
		say("CLOSEST of all: %s, body gap %.3f m" % [worst.town, worst.body_gap])
