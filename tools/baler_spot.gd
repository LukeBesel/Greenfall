extends RefCounted
## --baler-spot (headless, `-- --fresh --orbit --no-intro --baler-spot`): cleans the start region
## outward from the yard in steps and asks Stations where the auto-baler would land at each step.
## Flagged: a landing in a building, in water, on a steep bank or on a collider (a 1.6 m box).
## Prints [baler-spot] lines, exit 1 if any landing is flagged.

static func run_dev(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	await Loader.wait_done()
	await tree.create_timer(1.0).timeout
	var w: Node = so.w
	for k: int in 240:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	var st: Stations = Stations.of(w)
	var field: SphereField = w.get("field")
	var sm: SiteManager = so.globe.site_manager
	var reach: TargetReach = TargetReach.for_world(w, true, w.get("patch"))
	var reg: PackedInt32Array = sm.regions[0]
	var cells: Array = []
	var bad0: int = 0
	var n0: int = 0
	for id: int in reg:
		if field.is_water(id):
			continue
		var lp: Vector3 = st.to_local(field.hex_center(id))
		var d: float = Vector2(lp.x, lp.z).length()
		cells.append([d, id])
		if d >= 14.0 and field.hex_hub[id] != 2:
			n0 += 1
			if reach.why_ground(field.hex_center(id).normalized()) != "":
				bad0 += 1
	print("[baler-spot] region 0: %d land cells past 14 m, %d with the centre on non-walkable ground (building/water/steep)" % [n0, bad0])
	cells.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var done: int = 0
	var bad: int = 0
	var tries: int = 0
	for target: int in [8, 12, 16, 20, 25, 30, 40, 50, 60, 80, 100, 130, 160, 200, 250, 300, 400, cells.size()]:
		if target > cells.size():
			continue
		while done < target:
			field.force_clean(int(cells[done][1]))
			done += 1
		tries += 1
		if not _check(so, st, reach, "cleaned nearest %d cells%s" % [target, " (the whole region)" if target == cells.size() else ""]):
			bad += 1
	print("[baler-spot] %d of %d landings on non-walkable ground" % [bad, tries])
	tree.quit(0 if bad == 0 else 1)


## One landing: where Stations would put the press now, and what stands there. True when open.
static func _check(so: SliceOrbit, st: Stations, reach: TargetReach, what: String) -> bool:
	var sm: SiteManager = so.globe.site_manager
	var lp2: Vector3 = st.frontier_pos()
	var gp: Vector3 = so.globe.terrain.ground(st.to_global(lp2).normalized())
	var why: String = reach.why(gp.normalized())
	var sl: Vector3 = (sm.sites[0]["transform"] as Transform3D).affine_inverse() * gp
	var hits: Array = []
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.6, 1.6)
	q.shape = box
	q.collision_mask = PhysLayers.SOLID
	q.transform = Transform3D(SphereMath.basis_from_up_fwd(gp.normalized(), st.global_basis.z), gp + gp.normalized() * 1.2)
	for hit: Dictionary in (so.w as Node3D).get_world_3d().direct_space_state.intersect_shape(q, 6):
		var co: Object = hit.get("collider")
		if co is Node and not (co as Node).is_in_group("ground"):
			hits.append(str((co as Node).get_path()).right(70))
	var bench: Vector3 = (sm.sites[0]["transform"] as Transform3D).affine_inverse() * (so.call("yard_point", "bench") as Vector3)
	var by_bench: float = Vector2(sl.x - bench.x, sl.z - bench.z).length()
	var ok: bool = why == "" and hits.is_empty() and by_bench > 6.0
	print("[baler-spot] %s: baler would land at stations-local (%.1f, %.1f) = site (%.1f, %.1f), %.1f m from the workbench: %s; solids in a 1.6 m box there: %s" % [what, lp2.x, lp2.z, sl.x, sl.z, by_bench,
		"ok" if ok else "BAD (%s)" % (why if why != "" else ("on the yard's machines" if by_bench <= 6.0 else "solid")), str(hits)])
	return ok
