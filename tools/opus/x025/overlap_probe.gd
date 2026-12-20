extends RefCounted
## [x025] Clearance of the new prefab landmarks: for Tidewell hubs 0, 1, 6, 7 and Rime hubs 0, 1, 10
## (every hub whose prefab has a landmark spot), the kit model's solids against every other collider
## of the site (shape AABBs in site space; floors whose top is under the landmark's foot + 0.3 m are
## not counted), plus the rocket pad and other anchors within the model's foot.
## Run: from tests/test_opus_x025.gd (test_clearance), which needs the autoloads.

static func _aabb_of(cs: CollisionShape3D, to_site: Transform3D) -> AABB:
	var sh: Shape3D = cs.shape
	var local: AABB
	if sh is BoxShape3D:
		local = AABB(-(sh as BoxShape3D).size * 0.5, (sh as BoxShape3D).size)
	else:
		local = sh.get_debug_mesh().get_aabb()
	return (to_site * cs.global_transform) * local


## Returns one line per hub; "overlaps 0" on every line when the models stand clear.
static func run(root: Node3D) -> PackedStringArray:
	var out: PackedStringArray = []
	for job: Array in [["tidewell", 0], ["tidewell", 1], ["tidewell", 6], ["tidewell", 7], ["rime", 0], ["rime", 1], ["rime", 10]]:
		var planet: String = job[0]
		var hi: int = job[1]
		var hub: Dictionary = HubPlan.entry(planet, hi)
		var opts: Dictionary = {"hub": hub, "hub_index": hi, "seed": 1234}
		var s: Node3D = TideSite.place(str(hub["prefab"]), root, 0, 0.0, opts) if planet == "tidewell" else RimeHubSite.place(str(hub["prefab"]), root, 0, 0.0, opts)
		var lm: HubLandmarkNode = null
		for c: Node in s.get_children():
			if c is HubLandmarkNode:
				lm = c
		if lm == null:
			out.append("[x025] %s hub %d %s: no landmark" % [planet, hi, hub["prefab"]])
			s.free()
			continue
		var inv: Transform3D = s.global_transform.affine_inverse()
		var mine: Array[AABB] = []
		for sd: Array in lm.data.solids:
			mine.append((lm.transform * Transform3D(Basis(), sd[0])) * AABB(-(sd[1] as Vector3) * 0.5, sd[1]))
		var foot_y: float = lm.position.y
		var hits: PackedStringArray = []
		var n_other: int = 0
		var todo: Array[Node] = [s]
		while not todo.is_empty():
			var n: Node = todo.pop_back()
			todo.append_array(n.get_children())
			if not n is CollisionShape3D or n.get_parent() == null:
				continue
			var ab: AABB = _aabb_of(n, inv)
			var is_mine: bool = false
			for m: AABB in mine:
				if m.grow(-0.001).is_equal_approx(ab.grow(-0.001)):
					is_mine = true
			if is_mine:
				continue
			n_other += 1
			if ab.end.y <= foot_y + 0.3 or (ab.size.x > 40.0 and ab.size.z > 40.0):
				continue  # a floor under it, or the site's whole ground
			for m: AABB in mine:
				if m.intersects(ab):
					hits.append("%s @(%.1f,%.1f,%.1f) size (%.1f,%.1f,%.1f)" % [n.get_parent().name, ab.get_center().x, ab.get_center().y, ab.get_center().z, ab.size.x, ab.size.y, ab.size.z])
					break
		var ad: Dictionary = s.call("anchors") if s.has_method("anchors") else {}
		var near: PackedStringArray = []
		for k: String in ad:
			var p: Vector3 = (ad[k] as Array)[0]
			var d: float = Vector2(p.x - lm.position.x, p.z - lm.position.z).length()
			if d < HubLandmarks.foot(lm.kind, planet) + 2.0:
				near.append("%s %.1f m" % [k, d])
		var ext := AABB(lm.position, Vector3.ZERO)
		for m: AABB in mine:
			ext = ext.merge(m)
		var li: Dictionary = s.call("landmark_info")
		out.append("[x025] %s hub %d %s %s at (%.1f, %.2f, %.1f) foot %.1f: %d own solids, %d other colliders, overlaps %d %s; anchors within foot+2: %s; console (%.1f, %.2f, %.1f); solids span x %.1f..%.1f z %.1f..%.1f" % [
			planet, hi, hub["prefab"], lm.kind, lm.position.x, lm.position.y, lm.position.z, HubLandmarks.foot(lm.kind, planet),
			mine.size(), n_other, hits.size(), str(hits), str(near), (li["pos"] as Vector3).x, (li["pos"] as Vector3).y, (li["pos"] as Vector3).z, ext.position.x, ext.end.x, ext.position.z, ext.end.z])
		s.free()
	return out
