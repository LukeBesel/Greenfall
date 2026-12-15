extends Node
## [F128] The checks of tools/fable/f128/pad_probe.gd on the loaded game.
## At home and at each far base after a real flight: take the pad pose, the
## ship's real solid, every machine spot of the yard and Lumi's place, all in
## the site's frame, and ask LandingOffsets whether the landing is safe and
## how much room is left. Then put a Bot Bay sized box on the step-off spot
## and a bale under the wing and ask for the nearest safe pad.

const LandingOffsets := preload("res://systems/fable/f128/landing_offsets.gd")

var done: bool = false
var rows: Array = []
var fails: PackedStringArray = []


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> bool:
	if not ok:
		fails.append(what)
		print("[f128] FAIL %s" % what)
	return ok


func _flat(site: Transform3D, world: Vector3) -> Vector2:
	var l := site.affine_inverse() * world
	return Vector2(l.x, l.z)


func _yaw(site: Transform3D, xf: Transform3D) -> float:
	var b := (site.affine_inverse() * xf).basis
	return atan2(b.z.x, b.z.z)


## The yard's things round the pad, site frame: far yards from their real
## nodes, home from the start yard's anchors.
func _obstacles(w: Node, sites: OrbitSites, i: int, site: Transform3D, names: PackedStringArray) -> Array:
	var out: Array = []
	var fy := FarYard.of(w)
	var root: Node3D = fy.get_node_or_null("FarYard_%d" % i) as Node3D if fy else null
	if root:
		for id: String in FarYard.ORDER:
			var holder := root.get_node_or_null("Spot_%s" % id) as Node3D
			if holder:
				out.append(LandingOffsets.box(_flat(site, holder.global_position), (FarYard.SPOTS[id] as Array)[2], _yaw(site, holder.global_transform)))
				names.append(id)
		var dep := root.get_node_or_null("Depot") as Node3D
		if dep:
			out.append(LandingOffsets.disc(_flat(site, dep.global_position), SiteReach.foot("depot")))
			names.append("depot")
			out.append(LandingOffsets.disc(_flat(site, root.global_transform * FarYard.BIN_AT), SiteReach.foot("bin")))
			names.append("bin")
	else:
		# Home: the real extent of every yard model that is showing.
		var p: SitePrefab = sites.sm.prefab(i)
		for n: Node in p.find_children("Yard_*", "Node3D", true, false):
			var pts := _model_points(site, n as Node3D)
			if pts.size() >= 3:
				out.append(LandingOffsets.poly(pts))
				names.append(str(n.name).trim_prefix("Yard_"))
	return out


## Site-flat corners of the visible meshes under a model that stand at
## least 0.25 m tall (ground marks and craters are not in the way).
func _model_points(site: Transform3D, model: Node3D) -> PackedVector2Array:
	var out := PackedVector2Array()
	var inv := site.affine_inverse()
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box := mi.get_aabb()
		var corners := PackedVector2Array()
		var top := -1.0e9
		for k: int in 8:
			var l := inv * (mi.global_transform * box.get_endpoint(k))
			top = maxf(top, l.y)
			corners.append(Vector2(l.x, l.z))
		if top >= 0.25:
			out.append_array(corners)
	return out


## Dev fixture: every home yard machine as built (state only, as --yard-all).
func _build_yard(w: Node) -> void:
	GameState.world["telescope"] = {"built": true}
	GameState.world["stations"] = {"conveyor": true, "recycler": true, "baler": {"pos": [0.0, 0.0]}}
	BotFabricator.state(BotFabricator.planet_of(w))["built"] = true
	for id: String in ["radio", "nursery", "composter", "lamps", "generator"]:
		YardBuilds.mark_built(id)


## Largest margin (m, to 5 cm) at which the ship still clears every obstacle.
func _room(lo: RefCounted, pos: Vector2, yaw: float, obstacles: Array) -> float:
	var keep: float = lo.margin_m
	var m := 0.0
	var best := -1.0
	while m <= 12.0:
		lo.margin_m = m
		if str(lo.fault(pos, yaw, obstacles)).begins_with("ship"):
			break
		best = m
		m += 0.05
	lo.margin_m = keep
	return best


func _look_at(w: Node, sites: OrbitSites, i: int, lumi: Patch) -> Dictionary:
	sites._sync_rocket()
	var ship: ShipModel = sites.hop.parked()
	var site: Transform3D = sites.sm.sites[i]["transform"]
	var pad: Transform3D = sites.sm.pad_xf(i)
	var row := {"site": i, "name": HubPlan.hub_name(sites.sm.planet_id, i)}
	if not _check(ship != null and ship.visible, "site %d: a ship stands on the pad" % i):
		return row
	var lo := LandingOffsets.new()
	var faces := HubHop.solid_shape(ship).get_faces()
	lo.outline = LandingOffsets.outline_of(faces)
	var reach := 0.0
	for p: Vector2 in lo.outline:
		reach = maxf(reach, p.length())
	var names := PackedStringArray()
	var obstacles := _obstacles(w, sites, i, site, names)
	var pos := _flat(site, pad.origin)
	var yaw := _yaw(site, pad)
	var step: Vector2 = LandingOffsets.to_site(pos, yaw, lo.step_off)
	var lumi_at := _flat(site, lumi.global_position)
	row["look"] = ship.tier
	row["ship_reach_m"] = snappedf(reach, 0.01)
	row["ship_to_pad_m"] = snappedf(ship.global_position.distance_to(pad.origin), 0.01)
	row["pad"] = [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(rad_to_deg(yaw), 0.1)]
	row["lumi_from_step_m"] = snappedf(lumi_at.distance_to(step), 0.01)
	row["things"] = names
	row["fault"] = lo.fault(pos, yaw, obstacles)
	row["fault_carrying"] = lo.fault(pos, yaw, obstacles, true)
	var each := {}
	for k: int in obstacles.size():
		var one := _room(lo, pos, yaw, [obstacles[k]])
		if one < 3.0:
			each[names[k]] = snappedf(one, 0.01)
	row["room_by_thing_m"] = each  # only those within 3 m of the ship; -1 = the ship's outline overlaps it
	var fix: Dictionary = lo.plan(pos, yaw, obstacles, true)
	row["nearest_safe"] = {"found": fix.found, "moved_m": fix.moved_m, "offset": [snappedf((fix.offset as Vector2).x, 0.01), snappedf((fix.offset as Vector2).y, 0.01)]}
	row["room_m"] = snappedf(_room(lo, pos, yaw, obstacles), 0.01)
	var nearest := 1.0e9
	var who := ""
	for k: int in obstacles.size():
		var edge := 1.0e9
		for q: Vector2 in LandingOffsets.shape_of(obstacles[k]):
			edge = minf(edge, q.distance_to(step))
		if edge < nearest:
			nearest = edge
			who = names[k]
	row["step_to_nearest_m"] = snappedf(nearest, 0.01)
	row["step_nearest"] = who
	_check(row["fault"] == "", "site %d: the real landing is safe (%s)" % [i, row["fault"]])
	_check(float(row["lumi_from_step_m"]) < 1.5, "site %d: Lumi stands at the step-off spot (%.2f m)" % [i, row["lumi_from_step_m"]])
	# New machinery on the step-off spot, then a bale under the wing as well.
	var crowd := obstacles.duplicate()
	crowd.append(LandingOffsets.box(step, (FarYard.SPOTS["bot_bay"] as Array)[2], yaw))
	var a: Dictionary = lo.plan(pos, yaw, crowd, true)
	row["machine_on_step"] = {"fault": a.fault, "found": a.found, "moved_m": a.moved_m, "tried": a.tried}
	crowd.append(LandingOffsets.disc(LandingOffsets.to_site(pos, yaw, Vector2(-2.0, 0.5)), lo.bale_r))
	var b: Dictionary = lo.plan(pos, yaw, crowd, true)
	row["and_bale_under_wing"] = {"fault": b.fault, "found": b.found, "moved_m": b.moved_m, "tried": b.tried}
	row["safe_with_both"] = a.found and b.found
	print("[f128] %s" % JSON.stringify(row))
	return row


func _run() -> void:
	var w: Node = get_tree().current_scene
	var sites := OrbitSites.of(w)
	var lumi := w.get("patch") as Patch
	if sites == null or sites.sm == null or lumi == null:
		_check(false, "the loaded scene has rocket sites and Lumi")
		_end()
		return
	var planet: String = sites.sm.planet_id
	var home := 0
	var far: Array[int] = []
	for e: Dictionary in HubPlan.entries(planet):
		if HubPlan.is_home(planet, int(e["site"])):
			home = int(e["site"])
		else:
			far.append(int(e["site"]))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f128-sites="):
			far.clear()
			for s: String in a.get_slice("=", 1).split(","):
				far.append(int(s))
	if "--f128-build-yard" in OS.get_cmdline_user_args():
		_build_yard(w)
	for site: int in far:
		if not _check(await sites.hop_to(site), "flew to site %d" % site):
			continue
		await get_tree().create_timer(2.0).timeout
		rows.append(_look_at(w, sites, site, lumi))
	if _check(await sites.hop_to(home), "flew home"):
		await get_tree().create_timer(2.0).timeout
		rows.append(_look_at(w, sites, home, lumi))
	_end()


func _end() -> void:
	print("[f128] %d landings, %d failed checks" % [rows.size(), fails.size()])
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f128-json="):
			var fa := FileAccess.open(a.get_slice("=", 1), FileAccess.WRITE)
			if fa != null:
				fa.store_string(JSON.stringify({"rows": rows, "fails": fails}, "\t"))
	SaveManager.finish_write()
	done = true
