extends RefCounted
## O150: per base, the live pieces in counted dirty cells round the pad, before and after the
## base's footprint arrives or changes, and whether Lumi can reach each one (TargetReach with
## colliders). Then Lumi takes every piece he can reach in each cell that holds an unreachable
## one, and the game's own clean rules (95%, the leftover rule) say whether that cell finishes.
##
## Orders: lay-first (junk laid, then the base built: a landing or Continue next to an unbuilt
## base would do this), build-first (the normal walk-in), stage (build-first at level 1, then
## SiteManager.set_level up to 5 as the base levels up in play).

const RINGS := SiteManager.REGION_RINGS
const NEAR_M := 140.0  # Verdance hub town radius 120 m + margin; prefab bases reach 76 m corners

var g: OrbitPlanet
var so: Node
var w: Node
var sm: SiteManager
var cells: SphereCells
var grid: SphereGrid
var field: SphereField
var region: Dictionary = {}
var samples: PackedStringArray = []


func _init(p_g: OrbitPlanet, p_so: Node) -> void:
	g = p_g
	so = p_so
	w = so.get("w")
	sm = g.site_manager
	cells = g.cells
	grid = g.grid
	field = g.field
	for i: int in g.sites.size():
		for c: int in grid.cells_around(int(g.sites[i]["cell"]), RINGS):
			region[c] = true


func _counted_dirty(c: int) -> bool:
	return region.has(c) and cells.state[c] != 5 and (cells.flags[c] & SphereCells.F_HUB) == 0 and cells.is_dirty(c) and field.hex_clean[c] == 0


func _near(i: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var pc: int = int(g.sites[i]["cell"])
	for c: int in grid.cells_around(pc, int(ceil(NEAR_M / 15.0)) + 1):
		if grid.distance_m(c, pc) <= NEAR_M and _counted_dirty(c):
			out.append(c)
	return out


func _near_all(i: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var pc: int = int(g.sites[i]["cell"])
	for c: int in grid.cells_around(pc, int(ceil(NEAR_M / 15.0)) + 1):
		if grid.distance_m(c, pc) <= NEAR_M:
			out.append(c)
	return out


func _lay(cs: PackedInt32Array) -> void:
	for c: int in cs:
		if field.materialized[c] == 0 and cells.is_dirty(c):
			field.materialize(c)


## Waits n physics ticks, then (with a prefab) until its bodies answer physics queries: in a
## headless -s run they can take a hundred-odd frames to show in the space after the build.
## Lumi has been working here: take `share` of each cell's live pieces by hand (every k-th piece),
## and write the cell, before the base changes.
var midway: float = 0.0
var midway_taken: int = 0


func _midway(cs: PackedInt32Array) -> void:
	if midway <= 0.0:
		return
	var step: int = maxi(1, int(round(1.0 / midway)))
	for c: int in cs:
		if field.materialized[c] == 0 or field.hex_clean[c] == 1:
			continue
		var k := 0
		for pid: int in field.pieces_in(c):
			if field.piece_alive[pid] == 1:
				if k % step == 0:
					field.remove_piece(pid)
					midway_taken += 1
				k += 1
		g.write_cell(c)


func _settle(tree: SceneTree, n: int = 4, pf: SitePrefab = null) -> void:
	for k: int in n:
		await tree.physics_frame
		await tree.process_frame
	if pf == null or not is_instance_valid(pf):
		return
	var bodies := pf.find_children("*", "CollisionObject3D", true, false)
	if bodies.is_empty():
		return
	var sp := (w as Node3D).get_world_3d().direct_space_state
	var qq := PhysicsShapeQueryParameters3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.5, 0.5, 0.5)
	qq.shape = bx
	qq.collision_mask = 0xFFFFFFFF
	for k: int in 600:
		var all := true
		for b: Node in bodies.slice(0, 20):
			if not is_instance_valid(b):
				continue
			var co := b as CollisionObject3D
			if co.collision_layer == 0 or not co.is_inside_tree():
				continue
			qq.transform = Transform3D(Basis.IDENTITY, co.global_position)
			var hit := false
			for h: Dictionary in sp.intersect_shape(qq, 8):
				if h.get("collider") == co:
					hit = true
			if not hit and co.get_child_count() > 0:
				all = false
				break
		if all:
			print("[o150] bodies answer after %d extra frames" % k)
			return
		await tree.physics_frame
		await tree.process_frame
	print("[o150] note: some bodies never answered a query at their origin (shapes off-centre)")


## piece id -> why ("" free) for every live piece of the given cells.
func _whys(cs: PackedInt32Array) -> Dictionary:
	var tr := TargetReach.for_world(w, true)
	var out := {}
	for c: int in cs:
		if field.materialized[c] == 0:
			continue
		for pid: int in field.pieces_in(c):
			if field.piece_alive[pid] == 1:
				out[pid] = tr.why(field.piece_pos[pid])
	return out


## Compares two why-maps over the cells still counted. Returns a stats dictionary, and the
## unreachable pieces per cell in st["bad"] (cell -> Array of pids).
func _compare(i: int, tag: String, cs: PackedInt32Array, before: Dictionary, after: Dictionary) -> Dictionary:
	var tr := TargetReach.for_world(w, true)
	var st := {"near": cs.size(), "cleared": 0, "counted": 0, "live": 0, "free_before": 0, "new_blocked": 0, "unreach": 0, "unreach_vol": 0.0, "why": {}, "bad": {}}
	for c: int in cs:
		if not _counted_dirty(c):
			st["cleared"] += 1
			continue
		st["counted"] += 1
		for pid: int in field.pieces_in(c):
			if field.piece_alive[pid] == 0:
				continue
			st["live"] += 1
			var wb: String = str(before.get(pid, "?"))
			var wa: String = str(after.get(pid, ""))
			if wb == "":
				st["free_before"] += 1
			if wa == "":
				continue
			if wb == "":
				st["new_blocked"] += 1
			if tr.reach(field.piece_pos[pid]) == "":
				continue
			st["unreach"] += 1
			st["unreach_vol"] += field.piece_vol[pid]
			st["why"][wa] = int(st["why"].get(wa, 0)) + 1
			if not st["bad"].has(c):
				st["bad"][c] = []
			st["bad"][c].append(pid)
			if samples.size() < 8:
				samples.append("%s hub%d cell %d piece %d why %s size %d" % [tag, i, c, pid, wa, int(field.piece_size[pid])])
	return st


## Lumi takes every reachable live piece in each cell with an unreachable one; does it finish?
func _sim(i: int, tag: String, bad: Dictionary) -> Dictionary:
	var sim := {"cells": 0, "finish": 0, "stuck_under_rule": 0, "stuck_findable": 0, "worst_removed": 1.0}
	var hl: HexLeftovers = HexLeftovers.for_world(w)
	for c: int in bad:
		sim["cells"] += 1
		var keep: Array = bad[c]
		for pid: int in field.pieces_in(c):
			if field.piece_alive[pid] == 1 and not keep.has(pid):
				field.remove_piece(pid)
		if field.hex_clean[c] == 1 or field.check_clean(c):
			sim["finish"] += 1
			continue
		var rf: float = field.removed_fraction(c)
		sim["worst_removed"] = minf(sim["worst_removed"], rf)
		if rf < field.leftover_from:
			sim["stuck_under_rule"] += 1
		else:
			sim["stuck_findable"] += 1
		if samples.size() < 30:
			var fl := 0
			for pid: int in keep:
				if field.piece_alive[pid] == 1 and hl and hl.findable(pid):
					fl += 1
			samples.append("STUCK %s hub%d cell %d: removed %.2f (rule %.2f), %d unreachable left, %d of them 'findable' to the leftover rule" % [tag, i, c, rf, field.leftover_from, keep.size(), fl])
	return sim


func _line(i: int, tag: String, st: Dictionary, sim: Dictionary, ms: int) -> void:
	print("[o150] %s hub%d: near %d, cleared by the change %d, counted %d; live %d (free before %d), newly blocked %d, unreachable %d (%.1f vol) %s; Lumi takes the rest in %d cells: finish %d, stuck under the %.0f%% rule %d, stuck on 'findable' pieces %d, worst removed %.2f (%d ms)" % [
		tag, i, st["near"], st["cleared"], st["counted"], st["live"], st["free_before"], st["new_blocked"], st["unreach"], st["unreach_vol"], str(st["why"]),
		sim["cells"], sim["finish"], field.leftover_from * 100.0, sim["stuck_under_rule"], sim["stuck_findable"], sim["worst_removed"], ms])


## How long each hub town takes to build in play (SiteManager's own play budget, a few ms a
## frame), in frames; at 60 fps every frame is at least 16.7 ms.
func timing(tree: SceneTree, max_hubs: int) -> int:
	sm.set_process(false)
	var n := 0
	for i: int in range(1, g.sites.size()):
		if n >= max_hubs:
			break
		n += 1
		var t0 := Time.get_ticks_msec()
		var p: SitePrefab = sm.build_hub(i)
		var frames := 0
		var work_ms := 0.0
		while is_instance_valid(p) and not p.is_built and frames < 20000:
			var f0 := Time.get_ticks_usec()
			await tree.process_frame
			work_ms += (Time.get_ticks_usec() - f0) / 1000.0
			frames += 1
		var real_s: float = maxf(frames / 60.0, (Time.get_ticks_msec() - t0) / 1000.0)
		print("[o150] timing hub%d: built in play over %d frames (%.0f ms wall here); at 60 fps at least %.1f s. Distance from BUILD_R (%.0f m) a rider covers meanwhile: walk 4.6 m/s %.0f m, boost ~8 m/s %.0f m, sled I boosted 30 m/s %.0f m, sled III boosted 47 m/s %.0f m" % [i, frames, Time.get_ticks_msec() - t0, frames / 60.0, SiteManager.BUILD_R, 4.6 * frames / 60.0, 8.0 * frames / 60.0, 30.4 * frames / 60.0, 47.5 * frames / 60.0])
		sm.free_hub(i)
		await tree.process_frame
	return 0


func run(tree: SceneTree, order: String, max_hubs: int) -> int:
	if order == "timing":
		return await timing(tree, max_hubs)
	sm.set_process(false)  # the distance streamer would free far towns while they build
	var tot := {"unreach": 0, "stuck": 0, "sim_cells": 0, "new_blocked": 0, "hubs": 0}
	for i: int in range(1, g.sites.size()):
		if tot["hubs"] >= max_hubs:
			break
		tot["hubs"] += 1
		var t0 := Time.get_ticks_msec()
		var cs := _near(i)
		if order == "lay-first":
			_lay(cs)
			_midway(cs)
		await _settle(tree, 1)
		var before := _whys(cs)
		var p: SitePrefab = sm.build_hub(i, true)
		for k: int in 900:
			if not is_instance_valid(p) or p.is_built:
				break
			await tree.process_frame
		await _settle(tree, 4, p)
		# Let OrbitSites' late keep-out sweep (if any) run dry, as the game's frames would.
		var osites: Variant = so.get("sites")
		var swept_frames := 0
		while osites != null and osites.get("_late_q") != null and not (osites.get("_late_q") as Array).is_empty() and swept_frames < 5000:
			await tree.process_frame
			swept_frames += 1
		if swept_frames > 0:
			print("[o150] hub%d late keep-out sweep ran %d frames, moved/dropped %d so far" % [i, swept_frames, int(osites.get("moved_off_roads"))])
		if OS.get_cmdline_user_args().has("--o150-dbg"):
			for k: int in 300:
				if k % 60 == 0 and is_instance_valid(p):
					print("[o150] dbg hub%d frame %d: built %s, nodes %d, meshes %d, bodies %d, shapes %d" % [i, k, str(p.is_built), p.find_children("*", "", true, false).size(), p.find_children("*", "MeshInstance3D", true, false).size(), p.find_children("*", "CollisionObject3D", true, false).size(), p.find_children("*", "CollisionShape3D", true, false).size()])
				await tree.process_frame
		if order != "lay-first":
			_lay(cs)
			before = {}
			for pid: int in _whys(cs).keys():
				before[pid] = ""  # laid after the build: free unless laid inside (counted below)
		var tag := order
		if order == "stage":
			_midway(cs)
			before = _whys(cs)  # level 1, built
			for l: int in range(2, 6):
				sm.set_level(i, l)
				await _settle(tree, 3, sm.prefabs[i])
			await _settle(tree, 4, sm.prefabs[i])
		var after := _whys(cs)
		# Sanity: do the base's colliders and footprints show at all? Every cell centre round the pad.
		var trc := TargetReach.for_world(w, true)
		var seen := {}
		for c: int in _near_all(i):
			var wy: String = trc.why(grid.centers[c])
			if wy != "":
				seen[wy] = int(seen.get(wy, 0)) + 1
		var pf: SitePrefab = sm.prefabs[i]
		if is_instance_valid(pf):
			var bodies := pf.find_children("*", "CollisionObject3D", true, false)
			var layers := {}
			var hit_at := 0
			var sp := (w as Node3D).get_world_3d().direct_space_state
			var qq := PhysicsShapeQueryParameters3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(0.5, 0.5, 0.5)
			qq.shape = bx
			qq.collision_mask = 0xFFFFFFFF
			for b: Node in bodies.slice(0, 40):
				var co := b as CollisionObject3D
				layers[co.collision_layer] = int(layers.get(co.collision_layer, 0)) + 1
				qq.transform = Transform3D(Basis.IDENTITY, co.global_position)
				if not sp.intersect_shape(qq, 1).is_empty():
					hit_at += 1
			print("[o150] dbg hub%d prefab in tree %s, bodies %d, layers(first 40) %s, a query at a body's origin hits %d/%d" % [i, str(pf.is_inside_tree()), bodies.size(), str(layers), hit_at, mini(40, bodies.size())])
		print("[o150] %s hub%d cell centres within %.0f m that are not free ground: %s" % [order, i, NEAR_M, str(seen)])
		var st := _compare(i, tag, cs, before, after)
		var sim := _sim(i, tag, st["bad"])
		_line(i, tag, st, sim, Time.get_ticks_msec() - t0)
		tot["unreach"] += int(st["unreach"])
		tot["new_blocked"] += int(st["new_blocked"])
		tot["sim_cells"] += int(sim["cells"])
		tot["stuck"] += int(sim["stuck_under_rule"]) + int(sim["stuck_findable"])
		sm.free_hub(i)
		await tree.process_frame
	for s: String in samples:
		print("[o150] sample " + s)
	tot["midway_taken"] = midway_taken
	print("[o150] total %s %s (midway %.2f): %s" % [g.planet_id, order, midway, str(tot)])
	return 1 if int(tot["stuck"]) > 0 else 0
