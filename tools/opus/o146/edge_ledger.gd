extends RefCounted
## O146: physical access to every live piece in the counted dirty cells that touch a building,
## round each base. Three verdicts per piece:
##   A  TargetReach.reach (what guides and audits use: footprints grown 1 m, a slim probe box)
##   B  Lumi's own body can stand somewhere that leads out to open ground and the scoop cone
##      from there covers the piece (the game's pickup: SphereField.find_scoop_target_sized,
##      reach 2.4 m from 0.25 m ahead of him, no wall test)
##   C  B, and nothing solid lies between the scoop and the piece (no pickup through a wall)
## Then per cell: Lumi takes every B piece (or every C piece); do the game's clean rules finish it?

const RINGS := SiteManager.REGION_RINGS
const STEP := 0.5           # standing grid (m)
const BODY_R := 0.5         # Patch.BODY_R
const BODY_H := 0.95        # Patch._fit_shape
const BODY_Y := 0.25 + 0.475
const BODY_MASK := 1 | 4 | 32  # Patch.collision_mask: WORLD | CUBE | PROP
const SCOOP_AHEAD := 0.25   # Patch.SCOOP_AHEAD
const REACH := 2.4          # data/patch.json scoop_reach (no upgrades)
const UP_MAX := 2.5         # find_scoop_target_sized: |d . up| <= 2.5
const ESCAPE_M := 26.0      # as TargetReach
const FLOOD_MAX := 14000

var g: OrbitPlanet
var so: Node
var w: Node
var sm: SiteManager
var cells: SphereCells
var grid: SphereGrid
var field: SphereField
var terrain: SphereTerrain
var ko: YardKeepOut
var region: Dictionary = {}
var samples: PackedStringArray = []

# per hub
var _xf: Transform3D
var _inv: Transform3D
var _c_local: Vector3
var _node: Dictionary = {}   # Vector2i -> 1 free, 2 blocked
var _conn: Dictionary = {}   # Vector2i -> 1 leads out, 2 shut in
var _space: PhysicsDirectSpaceState3D
var _cyl: PhysicsShapeQueryParameters3D
var _ray: PhysicsRayQueryParameters3D
var _tr: TargetReach


func _init(p_g: OrbitPlanet, p_so: Node) -> void:
	g = p_g
	so = p_so
	w = so.get("w")
	sm = g.site_manager
	cells = g.cells
	grid = g.grid
	field = g.field
	terrain = g.terrain
	ko = g.yard_keep_out()
	for i: int in g.sites.size():
		for c: int in grid.cells_around(int(g.sites[i]["cell"]), RINGS):
			region[c] = true
	_cyl = PhysicsShapeQueryParameters3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = BODY_R
	cy.height = BODY_H
	_cyl.shape = cy
	_cyl.collision_mask = BODY_MASK
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collision_mask = PhysLayers.SOLID


func _counted_dirty(c: int) -> bool:
	return region.has(c) and cells.state[c] != 5 and (cells.flags[c] & SphereCells.F_HUB) == 0 and cells.is_dirty(c) and field.hex_clean[c] == 0


# --- the standing grid, in the base's own frame (gnomonic: rays from the planet's centre) ------

func _dir_of(q: Vector2i) -> Vector3:
	return (_xf * Vector3(q.x * STEP, 0.0, q.y * STEP)).normalized()


func _q_of(p: Vector3) -> Vector2:
	var pl: Vector3 = _inv * p
	var t: float = -_c_local.y / (pl.y - _c_local.y)
	var h: Vector3 = _c_local + (pl - _c_local) * t
	return Vector2(h.x, h.z) / STEP


func _is_ground(co: Object) -> bool:
	return co is Node and (co as Node).is_in_group("ground")


func _free(q: Vector2i) -> bool:
	var v: int = int(_node.get(q, 0))
	if v != 0:
		return v == 1
	var d: Vector3 = _dir_of(q)
	var ok := true
	var c: int = grid.cell_at(d)
	if c < 0 or field.is_water(c) or _tr._steep(d):
		ok = false
	else:
		_cyl.transform = Transform3D(SphereGrid.frame(d), terrain.ground(d) + d * BODY_Y)
		for h: Dictionary in _space.intersect_shape(_cyl, 8):
			if not _is_ground(h.get("collider")):
				ok = false
				break
	_node[q] = 1 if ok else 2
	return ok


## Whether a free node leads out to ESCAPE_M over free nodes (cached for every node it visits).
func _leads_out(q0: Vector2i) -> bool:
	if _conn.has(q0):
		return int(_conn[q0]) == 1
	if not _free(q0):
		return false
	var lim2: float = pow(ESCAPE_M / STEP, 2.0)
	var seen: Dictionary = {q0: true}
	var stack: Array[Vector2i] = [q0]
	var order: Array[Vector2i] = []
	var out := false
	while not stack.is_empty():
		var at: Vector2i = stack.pop_back()
		order.append(at)
		if _conn.has(at):
			out = int(_conn[at]) == 1
			if out:
				break
			continue
		if Vector2(at - q0).length_squared() >= lim2 or order.size() >= FLOOD_MAX:
			out = true
			break
		var nxt: Array[Vector2i] = []
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = at + o
			if seen.has(q):
				continue
			seen[q] = true
			if _free(q):
				nxt.append(q)
		nxt.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a - q0).length_squared() < Vector2(b - q0).length_squared())
		stack.append_array(nxt)
	var tag: int = 1 if out else 2
	if out:
		for q: Vector2i in order:
			_conn[q] = 1
	else:
		for q: Vector2i in seen:
			if int(_node.get(q, 0)) == 1:
				_conn[q] = 2
	return out


## [B, C, best standing distance] for one piece.
func _pickup(pid: int) -> Array:
	var p: Vector3 = field.piece_pos[pid]
	var qc: Vector2 = _q_of(p)
	var r: int = int(ceil((REACH + SCOOP_AHEAD) / STEP)) + 1
	var b := false
	var c := false
	var best := INF
	for dx: int in range(-r, r + 1):
		for dz: int in range(-r, r + 1):
			var q := Vector2i(int(round(qc.x)) + dx, int(round(qc.y)) + dz)
			var d: Vector3 = _dir_of(q)
			var gnd: Vector3 = terrain.ground(d)
			var dv: Vector3 = p - gnd
			var hz: Vector3 = dv - d * dv.dot(d)
			var hd: float = hz.length()
			if hd > REACH + SCOOP_AHEAD or absf(dv.dot(d)) > UP_MAX + 0.2:
				continue
			if not _free(q) or not _leads_out(q):
				continue
			b = true
			best = minf(best, hd)
			if c:
				continue
			var fwd: Vector3 = hz / maxf(hd, 0.001)
			_ray.from = gnd + d * (BODY_Y) + fwd * SCOOP_AHEAD
			_ray.to = p + d * 0.05
			var ex: Array[RID] = []
			var blocked := false
			for k: int in 4:
				_ray.exclude = ex
				var hit: Dictionary = _space.intersect_ray(_ray)
				if hit.is_empty():
					break
				if _is_ground(hit.get("collider")):
					ex.append(hit["rid"])
					continue
				blocked = true
				break
			if not blocked:
				c = true
		if b and c:
			break
	return [b, c, best]


func _edge_cells(i: int, r_m: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var pc: int = int(g.sites[i]["cell"])
	for c: int in grid.cells_around(pc, int(ceil(r_m / 15.0)) + 1):
		if grid.distance_m(c, pc) > r_m or not _counted_dirty(c):
			continue
		var ctr: Vector3 = grid.centers[c]
		var f: Basis = SphereGrid.frame(ctr)
		var touch := false
		for ring: float in [0.0, 3.0, 6.0, 8.5]:
			for k: int in (1 if ring == 0.0 else 8):
				var a: float = TAU * k / 8.0
				var d: Vector3 = (ctr + (f.x * cos(a) + f.z * sin(a)) * ring / grid.radius_m).normalized()
				if ko and ko.in_building(d):
					touch = true
					break
				_cyl.transform = Transform3D(SphereGrid.frame(d), terrain.ground(d) + d * BODY_Y)
				for h: Dictionary in _space.intersect_shape(_cyl, 4):
					if not _is_ground(h.get("collider")):
						touch = true
						break
				if touch:
					break
			if touch:
				break
		if touch:
			out.append(c)
	return out


func _settle(tree: SceneTree, n: int) -> void:
	for k: int in n:
		await tree.physics_frame
		await tree.process_frame


func run(tree: SceneTree, max_hubs: int, r_m: float, from_i: int = 0) -> int:
	sm.set_process(false)
	var tot := {"hubs": 0, "cells": 0, "pieces": 0, "A": 0, "B": 0, "C": 0, "A_not_B": 0, "B_not_A": 0, "B_not_C": 0, "none": 0,
		"stuck_B": 0, "stuck_C": 0, "stuck_A": 0}
	for i: int in range(from_i, g.sites.size()):
		if tot["hubs"] >= max_hubs:
			break
		tot["hubs"] += 1
		var t0 := Time.get_ticks_msec()
		var built := false
		if sm.prefabs[i] == null:
			var p: SitePrefab = sm.build_hub(i, true)
			for k: int in 900:
				if not is_instance_valid(p) or p.is_built:
					break
				await tree.process_frame
			built = true
		await _settle(tree, 150)  # headless: bodies can take ~100 frames to answer queries (O034)
		_xf = sm.sites[i]["transform"]
		_inv = _xf.affine_inverse()
		_c_local = _inv * Vector3.ZERO
		_node = {}
		_conn = {}
		_space = (w as Node3D).get_world_3d().direct_space_state
		_tr = TargetReach.for_world(w, true)
		var cs := _edge_cells(i, r_m)
		for c: int in cs:
			if field.materialized[c] == 0:
				field.materialize(c)
		var st := {"cells": cs.size(), "pieces": 0, "A": 0, "B": 0, "C": 0, "A_not_B": 0, "B_not_A": 0, "B_not_C": 0, "none": 0}
		var per_cell: Dictionary = {}
		for c: int in cs:
			var lst: Array = []
			for pid: int in field.pieces_in(c):
				if field.piece_alive[pid] == 0:
					continue
				var a: bool = _tr.reach(field.piece_pos[pid]) == ""
				var bc: Array = _pickup(pid)
				var b: bool = bc[0]
				var cc: bool = bc[1]
				st["pieces"] += 1
				st["A"] += int(a)
				st["B"] += int(b)
				st["C"] += int(cc)
				if a and not b:
					st["A_not_B"] += 1
					if samples.size() < 10:
						samples.append("hub%d cell %d piece %d: TargetReach says reachable, Lumi's body can't get a scoop on it" % [i, c, pid])
				if b and not a:
					st["B_not_A"] += 1
				if b and not cc:
					st["B_not_C"] += 1
				if not b:
					st["none"] += 1
				lst.append([pid, a, b, cc])
			per_cell[c] = lst
		# Per cell: take every piece of one class; does the cell finish by the game's rules?
		var stuck := {"A": 0, "B": 0, "C": 0}
		for k: int in [1, 2, 3]:
			var name: String = ["", "A", "B", "C"][k]
			for c: int in per_cell:
				var lst: Array = per_cell[c]
				var takes := 0
				var miss := 0
				for e: Array in lst:
					if bool(e[k]):
						takes += 1
					else:
						miss += 1
				if miss == 0:
					continue
				# Simulate on the real field only for the last pass (B then C would double-remove):
				# the volume rule instead, as SphereField.check_clean / _leftover_flip apply it.
				var tot_v: float = field.hex_total[c]
				var left_v: float = 0.0
				var findable_left := false
				for e: Array in lst:
					if not bool(e[k]):
						left_v += field.piece_vol[int(e[0])]
						if field.leftover_check.is_valid() and bool(field.leftover_check.call(int(e[0]))):
							findable_left = true
				var removed: float = 1.0 - left_v / maxf(tot_v, 0.001)
				var finishes: bool = removed >= field.clean_threshold or (removed >= field.leftover_from and not findable_left)
				if not finishes:
					stuck[name] += 1
					if samples.size() < 30:
						samples.append("STUCK by %s: hub%d cell %d removed %.2f of the cell, %d pieces left (%s)" % [name, i, c, removed, miss, "some 'findable' to the leftover rule" if findable_left else "none findable"])
		print("[o146] hub%d%s: edge cells %d, live pieces %d: TargetReach %d, body+scoop %d, body+scoop without a wall between %d; TargetReach-yes/body-no %d, body-yes/TargetReach-no %d, scoop through a wall only %d, no standing spot at all %d; cells that can't finish taking A %d / B %d / C %d (%d ms, %d nodes)" % [
			i, " (built now)" if built else "", st["cells"], st["pieces"], st["A"], st["B"], st["C"], st["A_not_B"], st["B_not_A"], st["B_not_C"], st["none"], stuck["A"], stuck["B"], stuck["C"], Time.get_ticks_msec() - t0, _node.size()])
		for k: String in st:
			tot[k] = int(tot.get(k, 0)) + int(st[k])
		tot["stuck_A"] += stuck["A"]
		tot["stuck_B"] += stuck["B"]
		tot["stuck_C"] += stuck["C"]
		if built:
			sm.free_hub(i)
			await tree.process_frame
	for s: String in samples:
		print("[o146] sample " + s)
	print("[o146] total %s: %s" % [g.planet_id, str(tot)])
	return 1 if int(tot["stuck_B"]) > 0 else 0
