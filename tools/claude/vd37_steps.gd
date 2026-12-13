extends Node
## [VD37, issue #98] Planet 1 (Verdance) only. Probe, no production change.
## For every town Lumi's rocket visits (the start town, then each --orbit-hop arrival) it rebuilds
## the road paint geometry exactly as StreetFurniture._road_paint lays it (same junction loop,
## same live-arm rule, same _quad drop rule: wet or beyond town_r - 3), giving
##   crossing  = the zebra's whole footprint: centre ic + d*6.6, +-1.3 m along the road (ZEBRA_HALF),
##               +-(3.85 + 0.28) m across (the eight stripes),
##   stop line = centre ic + d*8.6 + across*2.2, +-2.1 m across, +-0.16 m along,
## and collects the parked vehicles (colliders of the vehicle sizes, as tools/claude/vd36_steps.gd)
## with their rotated BODY footprints. Per town it prints: the town's layout seed, crossings, stop
## lines, vehicles, every vehicle corner inside a crossing, every vehicle body overlapping a crossing,
## the closest vehicle corner to a crossing and the closest vehicle body to a stop line.
## fresh mode saves right after the start town is measured and copies the slot to
## vd37_snapshot.save; reload mode copies it back before the game starts (Continue on that save)
## and measures the towns again. Both write vd37_<mode>.json; reload compares with fresh.

const TAG := "[vd37]"
const SIZES := [
	[1.9, 1.45, 4.4], [1.9, 1.45, 3.9], [2.05, 2.2, 4.9],
	[1.9, 1.45, 4.0], [1.9, 1.45, 3.55], [2.05, 2.2, 4.35],
]
const BODY := [[1.78, 4.3], [1.78, 3.8], [1.95, 4.8], [1.78, 3.90], [1.78, 3.45], [1.95, 4.25]]
const KIND := ["saloon", "hatch", "van", "saloon", "hatch", "van"]
var mode := "fresh"
var hop_n := 0
var seen := {}
var out := {}
var fails: Array[String] = []


func pre() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--vd37="):
			mode = a.get_slice("=", 1)
		if a.begins_with("--orbit-hop="):
			hop_n = a.get_slice("=", 1).split(",").size()
	if mode == "reload":
		var snap := SaveManager.save_dir().path_join("vd37_snapshot.save")
		if not FileAccess.file_exists(snap):
			print("%s FAIL no snapshot %s" % [TAG, snap])
			return
		DirAccess.copy_absolute(snap, SaveManager.slot_path())
		for ext: String in [".tmp", ".bak"]:
			if FileAccess.file_exists(SaveManager.slot_path() + ext):
				DirAccess.remove_absolute(SaveManager.slot_path() + ext)
		print("%s reload: snapshot copied over the slot" % TAG)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func say(s: String) -> void:
	print("%s %s %s" % [TAG, mode, s])


func _run() -> void:
	var wall := Time.get_ticks_msec()
	var fr := 0
	var last_new := Time.get_ticks_msec()
	var n_seen := 0
	while Time.get_ticks_msec() - wall < 1500000:
		await get_tree().process_frame
		fr += 1
		if seen.size() != n_seen:
			n_seen = seen.size()
			last_new = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - last_new > 150000:
			say("no new town for 150 s: a hop left a town before it finished building; stopping (%d of %d measured)" % [seen.size(), hop_n + 1])
			break
		if fr % 900 == 0:
			var st := PackedStringArray()
			for f0: Node in get_tree().root.find_children("*", "StreetFurniture", true, false):
				if is_instance_valid(f0) and f0.get_parent() != null:
					st.append("hub %s made %s body %s" % [str(f0.get_parent().get("hub_index")), str(f0.get_parent().get("_made")), str(f0.get_node_or_null("FurnitureBody") != null)])
			say("debug frame %d loader %s: %s" % [fr, str(Loader.active), ", ".join(st)])
		if Loader.active:
			continue
		for f: Node in get_tree().root.find_children("*", "StreetFurniture", true, false):
			if not is_instance_valid(f):
				continue
			var site: Node = f.get_parent()
			var key := "hub %s" % str(site.get("hub_index"))
			if seen.has(key) or not f.is_inside_tree() or f.get_node_or_null("FurnitureBody") == null:
				continue
			# The site builds over many frames (BuildBudget): wait for its `made` before measuring,
			# else the wrecks may only be partly placed.
			if site.get("_made") != true:
				continue
			seen[key] = true
			for i in 30:
				await get_tree().process_frame
			await get_tree().physics_frame
			if not is_instance_valid(f) or not is_instance_valid(site):
				seen.erase(key)
				break
			out[key] = _measure(f, site, key)
			if mode in ["fresh", "save"] and key == "hub 0":
				DirAccess.make_dir_recursive_absolute(SaveManager.slot_path().get_base_dir())
				var ok: bool = SaveManager.save_game()
				SaveManager.finish_write()
				DirAccess.copy_absolute(SaveManager.slot_path(), SaveManager.save_dir().path_join("vd37_snapshot.save"))
				say("saved after the start town: %s" % str(ok))
			break  # the list may hold towns freed while this one was measured: look again next frame
		if seen.size() >= hop_n + 1:
			break
	var f := FileAccess.open(SaveManager.save_dir().path_join("vd37_%s.json" % mode), FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  "))
	f.close()
	if mode == "reload":
		_compare()
	for x: String in fails:
		say("FAIL " + x)
	say("RESULT %s (%d towns, %d fault(s))" % ["PASS" if fails.is_empty() else "FAIL", out.size(), fails.size()])
	get_tree().quit(0 if fails.is_empty() else 1)


func _kind_of(size: Vector3) -> int:
	for i: int in SIZES.size():
		var s: Array = SIZES[i]
		if absf(size.x - s[0]) < 0.011 and absf(size.y - s[1]) < 0.011 and absf(size.z - s[2]) < 0.011:
			return i
	return -1


static func _rect(c: Vector2, along: Vector2, half_l: float, half_w: float) -> PackedVector2Array:
	var across := Vector2(-along.y, along.x)
	return PackedVector2Array([c + along * half_l + across * half_w, c - along * half_l + across * half_w,
		c - along * half_l - across * half_w, c + along * half_l - across * half_w])


func _paint(f: Node) -> Dictionary:
	var layout: Object = f.get("layout")
	var pitch: float = CityLayout.PITCH
	var n: int = int(ceil(float(layout.get("extent")) / pitch)) + 1
	var town_r: float = float(f.get("town_r"))
	var crossings: Array = []
	var stops: Array = []
	var dropped := 0
	for i: int in range(-n, n):
		for j: int in range(-n, n):
			var ic := Vector2((i + 0.5) * pitch, (j + 0.5) * pitch)
			if ic.length() > town_r or f.call("_wet", ic):
				continue
			var arms: Array = [[Vector2(1, 0), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)], [Vector2(-1, 0), Vector2i(i, j), Vector2i(i, j + 1)],
				[Vector2(0, 1), Vector2i(i, j + 1), Vector2i(i + 1, j + 1)], [Vector2(0, -1), Vector2i(i, j), Vector2i(i + 1, j)]]
			var live := 0
			for a: Array in arms:
				if f.call("_has", a[1]) or f.call("_has", a[2]):
					live += 1
			if live < 3:
				continue
			for a: Array in arms:
				if not (f.call("_has", a[1]) or f.call("_has", a[2])):
					continue
				var d: Vector2 = a[0]
				var across := Vector2(-d.y, d.x)
				var zc: Vector2 = ic + d * 6.6
				if f.call("_wet", zc) or zc.length() > town_r - 3.0:
					dropped += 1
				else:
					crossings.append({"poly": _rect(zc, d, 1.3, 3.85 + 0.28), "at": zc, "j": ic})
				var sc: Vector2 = ic + d * 8.6 + across * 2.2
				if not (f.call("_wet", sc) or sc.length() > town_r - 3.0):
					stops.append({"poly": _rect(sc, across, 2.1, 0.16), "at": sc, "j": ic})
	return {"crossings": crossings, "stops": stops, "dropped": dropped}


func _cars(f: Node3D) -> Array:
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
		var c := Vector2(xf.origin.x, xf.origin.z)
		var bx := Vector2(xf.basis.x.x, xf.basis.x.z).normalized() * float(BODY[k][0]) * 0.5
		var bz := Vector2(xf.basis.z.x, xf.basis.z.z).normalized() * float(BODY[k][1]) * 0.5
		cars.append({"c": c, "kind": k, "yaw": rad_to_deg(atan2(xf.basis.z.x, xf.basis.z.z)),
			"body": PackedVector2Array([c + bx + bz, c - bx + bz, c - bx - bz, c + bx - bz])})
	cars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.c.x < b.c.x or (a.c.x == b.c.x and a.c.y < b.c.y))
	return cars


static func _gap(a: PackedVector2Array, b: PackedVector2Array) -> float:
	if not Geometry2D.intersect_polygons(a, b).is_empty():
		return 0.0
	var best := INF
	for pass_i: int in 2:
		var p := a if pass_i == 0 else b
		var q := b if pass_i == 0 else a
		for v: Vector2 in p:
			for e: int in q.size():
				best = minf(best, v.distance_to(Geometry2D.get_closest_point_to_segment(v, q[e], q[(e + 1) % q.size()])))
	return best


func _measure(f: Node3D, site: Node, key: String) -> Dictionary:
	var paint := _paint(f)
	var cars := _cars(f)
	var corners_in := 0
	var bodies_on := 0
	var best_corner := {"d": INF}
	var best_stop := {"d": INF}
	var hits := PackedStringArray()
	var stop_hits := PackedStringArray()
	var stops_on := 0
	var best_clear := {"d": INF}
	for car: Dictionary in cars:
		var on := false
		for cr: Dictionary in paint.crossings:
			for v: Vector2 in car.body:
				var inside := Geometry2D.is_point_in_polygon(v, cr.poly)
				var d := 0.0 if inside else _pt_poly(v, cr.poly)
				if inside:
					corners_in += 1
				if d < float(best_corner.d):
					best_corner = {"d": d, "car": "%s@(%.1f,%.1f) yaw %.0f" % [KIND[car.kind], car.c.x, car.c.y, car.yaw], "crossing": "(%.1f,%.1f)" % [cr.at.x, cr.at.y]}
			if not Geometry2D.intersect_polygons(car.body, cr.poly).is_empty():
				on = true
				hits.append("%s@(%.1f,%.1f) on crossing (%.1f,%.1f)" % [KIND[car.kind], car.c.x, car.c.y, cr.at.x, cr.at.y])
		if on:
			bodies_on += 1
		for st: Dictionary in paint.stops:
			var g := _gap(car.body, st.poly)
			if g <= 0.0:
				var cut := Geometry2D.intersect_polygons(car.body, st.poly)
				var area := 0.0
				for poly: PackedVector2Array in cut:
					area += absf(_area(poly))
				stop_hits.append("%s@(%.1f,%.1f) yaw %.0f over stop line (%.1f,%.1f): %.2f of its %.2f m2" % [KIND[car.kind], car.c.x, car.c.y, car.yaw, st.at.x, st.at.y, area, 4.2 * 0.32])
				stops_on += 1
			elif g < float(best_clear.d):
				best_clear = {"d": g, "car": "%s@(%.1f,%.1f) yaw %.0f" % [KIND[car.kind], car.c.x, car.c.y, car.yaw], "stop": "(%.1f,%.1f)" % [st.at.x, st.at.y]}
			if g < float(best_stop.d):
				best_stop = {"d": g, "car": "%s@(%.1f,%.1f) yaw %.0f" % [KIND[car.kind], car.c.x, car.c.y, car.yaw], "stop": "(%.1f,%.1f)" % [st.at.x, st.at.y]}
	var seed_v := int(site.get("seed_value")) if site.get("seed_value") != null else -1
	var r := {"seed": seed_v, "name": str(site.get("district_name")), "crossings": paint.crossings.size(), "stops": paint.stops.size(),
		"dropped": paint.dropped, "vehicles": cars.size(), "corners_in_crossing": corners_in, "bodies_on_crossing": bodies_on,
		"closest_corner_m": snappedf(float(best_corner.d), 0.001), "closest_corner": best_corner, "closest_stop_m": snappedf(float(best_stop.d), 0.001),
		"closest_stop": best_stop, "hits": hits, "car_sig": _sig(cars), "stop_lines_covered": stops_on,
		"closest_clear_stop_m": snappedf(float(best_clear.d), 0.001), "closest_clear_stop": best_clear, "stop_hits": stop_hits}
	say("TOWN %s %s seed %d: %d crossings, %d stop lines (%d arms dropped: wet/edge), %d vehicles | vehicle corners inside a crossing %d, bodies on a crossing %d | closest corner to a crossing %.3f m (%s, crossing %s) | closest body to a stop line %.3f m (%s, stop line %s)" % [
		key, r.name, seed_v, r.crossings, r.stops, r.dropped, r.vehicles, corners_in, bodies_on,
		float(best_corner.d), best_corner.get("car", "-"), best_corner.get("crossing", "-"), float(best_stop.d), best_stop.get("car", "-"), best_stop.get("stop", "-")])
	say("TOWN %s stop lines with a vehicle body over them: %d; closest vehicle not over one: %.3f m (%s, stop line %s)" % [key, stops_on,
		float(best_clear.d), best_clear.get("car", "-"), best_clear.get("stop", "-")])
	for h: String in hits:
		say("  %s %s" % [key, h])
	for h: String in stop_hits:
		say("  %s %s" % [key, h])
	return r


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i: int in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return a * 0.5


static func _pt_poly(v: Vector2, poly: PackedVector2Array) -> float:
	var best := INF
	for e: int in poly.size():
		best = minf(best, v.distance_to(Geometry2D.get_closest_point_to_segment(v, poly[e], poly[(e + 1) % poly.size()])))
	return best


static func _sig(cars: Array) -> String:
	var parts := PackedStringArray()
	for c: Dictionary in cars:
		parts.append("%d:%.2f,%.2f,%.0f" % [c.kind, c.c.x, c.c.y, c.yaw])
	return str(hash(",".join(parts)))


func _compare() -> void:
	var path := SaveManager.save_dir().path_join("vd37_fresh.json")
	var fr := FileAccess.open(path, FileAccess.READ)
	if fr == null:
		fails.append("no %s" % path)
		return
	var fresh: Dictionary = JSON.parse_string(fr.get_as_text())
	for key: String in fresh:
		if not out.has(key):
			say("SKIP %s: not measured in this reload run (the hop left before the town was built); measure it with --orbit-hop=<hub>" % key)
			continue
		var a: Dictionary = fresh[key]
		var b: Dictionary = out[key]
		var same := true
		for k: String in ["seed", "crossings", "stops", "vehicles", "corners_in_crossing", "bodies_on_crossing", "closest_corner_m", "closest_stop_m", "car_sig", "stop_lines_covered", "closest_clear_stop_m"]:
			var va: Variant = a.get(k)
			var vb: Variant = b.get(k)
			var differs: bool = (absf(float(va) - float(vb)) > 1e-6) if (va is float or va is int) and (vb is float or vb is int) else str(va) != str(vb)
			if differs:
				same = false
				say("DIFF %s %s: fresh %s, reload %s" % [key, k, str(a.get(k)), str(b.get(k))])
		say("COMPARE %s seed %s: %s (closest corner %.3f / %.3f m, closest stop line %.3f / %.3f m)" % [key, str(a.seed), "same" if same else "DIFFERENT",
			float(a.closest_corner_m), float(b.closest_corner_m), float(a.closest_stop_m), float(b.closest_stop_m)])
		if not same:
			fails.append("%s differs after reload" % key)
