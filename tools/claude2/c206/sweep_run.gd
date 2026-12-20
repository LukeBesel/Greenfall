extends RefCounted
## Claude 2 C206-C210 (docs/claude2/C206.md): the reach oracle over one real world (loaded by
## sweep.gd once the shipped game is up). Three passes, all on the game's own field and colliders:
##
##   HOT    Lumi is put at stands round every hub pad (and, on Verdance, at the densest hinterland
##          clusters); the game streams its colliders in round him; every live piece of every dirty
##          counted cell within HOT_R of him is judged by the oracle against those colliders
##          (C206), by the oracle without them (C209), by the shipped test on a sample
##          (HexLeftovers.why), and for a clear line from the scoop (C208).
##   C209   at each stand: which grid nodes the streamed colliders close against which the cold
##          footprints close, near him and in rings out to 90 m (where colliders stop being loaded).
##   COLD   every dirty counted cell of the world, footprints + water + slope only (C207, C210).
##
## A piece is UNREACHABLE when no stand within the scoop's reach is joined to open ground. A cell is
## STRANDED when, with every reachable piece taken, it is under the clean threshold and the
## leftover rule cannot flip it (under leftover_from removed, or a piece left that the shipped test
## calls takeable): Lumi alone can never finish it.

const WATER := 5
const HOT_R: float = 40.0

var tree: SceneTree
var so: Node
var g: OrbitPlanet
var sm: SiteManager
var cells: SphereCells
var grid: SphereGrid
var field: SphereField
var terrain: SphereTerrain
var w: Node3D
var lumi: Patch
var ko: YardKeepOut
var hinter: Hinterland
var space: PhysicsDirectSpaceState3D
var hl: HexLeftovers
var hl_cold: HexLeftovers
var Oracle: Script
var hot: RefCounted
var cold: RefCounted
var fine_hot: RefCounted
var fine_cold: RefCounted
var R: float = 1.0
var pid_name: String = ""

var region_union: Dictionary = {}   # cell -> first hub
var mark: Dictionary = {}           # cell -> coverage char
var cases: Array = []               # unreachable pieces
var los_cases: Array = []
var tot: Dictionary = {}            # running totals (string -> number)
var hub_tot: Dictionary = {}        # hub -> {string -> number}
var matrix: Dictionary = {}         # "hot=.. cold=.. ship=.." -> pieces
var los_who: Dictionary = {}
var hot_only_who: Dictionary = {}
var bands: Dictionary = {}          # band label -> [interior footprint nodes, of them closed by a collider]
var hot_cells: Dictionary = {}
var t_start: int = 0


static func arg_f(k: String, d: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.split("=")[1])
	return d


static func has_arg(k: String) -> bool:
	for a: String in OS.get_cmdline_user_args():
		if a == "--" + k or a.begins_with("--" + k + "="):
			return true
	return false


func _add(k: String, n: float = 1.0, hub: int = -1) -> void:
	tot[k] = float(tot.get(k, 0.0)) + n
	if hub >= 0:
		var h: Dictionary = hub_tot.get(hub, {})
		h[k] = float(h.get(k, 0.0)) + n
		hub_tot[hub] = h


func _n(k: String) -> int:
	return int(tot.get(k, 0.0))


func _mk(p_space: PhysicsDirectSpaceState3D) -> RefCounted:
	var o: RefCounted = Oracle.new()
	o.call("from_patch", lumi)
	o.call("use_field", field, p_space)
	return o


func run(p_tree: SceneTree, p_so: Node) -> void:
	tree = p_tree
	so = p_so
	t_start = Time.get_ticks_msec()
	g = so.get("globe")
	sm = g.site_manager
	cells = g.cells
	grid = g.grid
	field = g.field
	terrain = g.terrain
	R = terrain.R
	w = so.get("w")
	lumi = w.get("patch")
	ko = g.yard_keep_out()
	var os: Variant = so.get("sites")
	hinter = os.get("hinterland") if os != null else null
	space = w.get_world_3d().direct_space_state
	pid_name = str(g.planet_id)
	Oracle = load("res://systems/claude2/c206/reach_oracle.gd")
	hl = HexLeftovers.for_world(w)
	hl_cold = HexLeftovers.for_world(w)
	hl_cold.space = null
	hl_cold.lumi = null
	hl_cold.reach.space = null
	hot = _mk(space)
	cold = _mk(null)
	fine_hot = _mk(space)
	fine_cold = _mk(null)
	print("[c206] planet=%s R=%.0f cells=%d hubs=%d hinterland=%s keep_out=%s clean_threshold=%.3f leftover_from=%.2f" % [pid_name, R, cells.n,
		g.sites.size(), str(hinter != null), str(ko != null), field.clean_threshold, field.leftover_from])
	print("[c206] dims %s" % JSON.stringify(hot.call("dims")))
	print("[c206] shipped probes: TargetReach box %s at tan %.2f (%.0f deg), reach %.1f m, step %.1f m; JumpReach r %.2f h %.2f; HexLeftovers near %.0f m" % [
		str(TargetReach.PROBE), TargetReach.MAX_RISE, rad_to_deg(atan(TargetReach.MAX_RISE)), TargetReach.REACH_M, TargetReach.STEP_M, JumpReach.BODY_R, JumpReach.BODY_H, HexLeftovers.NEAR_M])
	_union()
	print("[c206] counted cells %d (dirty %d)" % [_counted().size(), _dirty_n()])
	if not has_arg("c206-no-hot"):
		await _hot_pass()
	if not has_arg("c206-no-cold"):
		_cold_pass()
	_report()


func _union() -> void:
	region_union.clear()
	for i: int in g.sites.size():
		for c: int in grid.cells_around(int(g.sites[i]["cell"]), SiteManager.REGION_RINGS):
			if not region_union.has(c):
				region_union[c] = i


func _is_counted(c: int) -> bool:
	return region_union.has(c) and cells.state[c] != WATER and (cells.flags[c] & SphereCells.F_HUB) == 0


func _counted() -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: int in region_union:
		if _is_counted(c):
			out.append(c)
	out.sort()
	return out


func _dirty_n() -> int:
	var n: int = 0
	for c: int in region_union:
		if _is_counted(c) and cells.is_dirty(c):
			n += 1
	return n


func _site_xz(hub: int, p: Vector3) -> Vector2:
	var inv: Transform3D = (g.sites[hub]["transform"] as Transform3D).affine_inverse()
	var lp: Vector3 = inv * p
	return Vector2(lp.x, lp.z)


func _set_mark(c: int, ch: String) -> void:
	var order: String = "ncH0uX"
	if order.find(ch) > order.find(str(mark.get(c, "n"))):
		mark[c] = ch


# --- One piece ---------------------------------------------------------------------------------

## The oracle's verdict for a piece: o's grid first, then fo (anchored on the piece) at finer steps,
## then with Hover Jets. {"v": walk|hop|none, "why", "o": the oracle that found the stand, "stand",
## "fine": step when a finer grid found it, "hover": true when only Hover Jets reach it, "shut": nodes}
func _verdict(o: RefCounted, fo: RefCounted, p: Vector3) -> Dictionary:
	o.set("shut_nodes", 0)
	var r: Dictionary = o.call("reach", p)
	r["o"] = o
	if str(r["v"]) != "none":
		return r
	r["shut"] = int(o.get("shut_nodes"))
	for s: float in [0.25, 0.125]:
		fo.call("set_anchor", p.normalized(), s)
		var r2: Dictionary = fo.call("reach", p)
		if str(r2["v"]) != "none":
			r2["o"] = fo
			r2["fine"] = s
			return r2
	fo.set("hover", true)
	fo.call("set_anchor", p.normalized(), 0.5)
	var r3: Dictionary = fo.call("reach", p)
	fo.set("hover", false)
	fo.call("set_anchor", p.normalized(), 0.5)
	if str(r3["v"]) != "none":
		r["hover"] = true
	return r


func _blockers(p: Vector3) -> String:
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 1.6
	q.shape = sp
	q.collision_mask = int(hot.get("body_mask"))
	q.transform = Transform3D(Basis(), p + p.normalized() * 0.6)
	var seen: Dictionary = {}
	for hit: Dictionary in space.intersect_shape(q, 16):
		var co: Object = hit.get("collider")
		if bool(hot.call("_solid_hit", co)):
			seen[_short(co)] = true
	return ", ".join(seen.keys().slice(0, 4)) if not seen.is_empty() else "-"


func _short(o: Object) -> String:
	var s: String = HexLeftovers.describe(o)
	var parts: PackedStringArray = s.split("/")
	for i: int in parts.size():  # node names carry instance numbers: keep the kind
		var nm: String = parts[i]
		while not nm.is_empty() and (nm[nm.length() - 1].is_valid_int() or nm[nm.length() - 1] == "@" or nm[nm.length() - 1] == "_"):
			nm = nm.substr(0, nm.length() - 1)
		parts[i] = nm
	return "/".join(parts)


## Judges every live piece of a made cell. is_hot: with the streamed colliders (and the cold oracle
## beside it). Returns the cell's coverage char.
func _judge_cell(c: int, is_hot: bool, label: String) -> String:
	var hub: int = int(region_union[c])
	var mode: String = "hot" if is_hot else "cold"
	var alive: float = 0.0
	var un_vol: float = 0.0
	var un_n: int = 0
	var un_findable: int = 0
	var pieces: int = 0
	var first_case: int = cases.size()
	for pid: int in field.pieces_in(c):
		if field.piece_alive[pid] == 0:
			continue
		pieces += 1
		var p: Vector3 = field.piece_pos[pid]
		alive += field.piece_vol[pid]
		var v: Dictionary = _verdict(hot if is_hot else cold, fine_hot if is_hot else fine_cold, p)
		var vs: String = str(v["v"])
		_add(mode + "_pieces", 1.0, hub)
		_add(mode + "_" + vs, 1.0, hub)
		if v.has("fine"):
			_add(mode + "_fine_grid_only")
		var ship: String = "?"
		var sample: bool = (pid % (7 if is_hot else 50)) == 0
		if vs == "none" or sample:
			ship = (hl.why(pid, false) if is_hot else hl_cold.why(pid, false, false))
			if ship == "":
				ship = "ok"
		if is_hot:
			var cv: Dictionary = _verdict(cold, fine_cold, p)
			var cs: String = str(cv["v"])
			if cs != "none" and vs == "none":
				_add("c209_cold_ok_hot_none")
			elif cs == "none" and vs != "none":
				_add("c209_cold_none_hot_ok")
			if ship != "?":
				var key: String = "hot=%s cold=%s ship=%s" % [vs, cs, ship]
				matrix[key] = int(matrix.get(key, 0)) + 1
			if vs != "none":
				_los(v, p, c, pid, hub)
		elif ship != "?":
			var key2: String = "cold=%s ship=%s" % [vs, ship]
			matrix[key2] = int(matrix.get(key2, 0)) + 1
		if vs == "none":
			un_n += 1
			un_vol += field.piece_vol[pid]
			if ship == "ok":
				un_findable += 1
			if bool(v.get("hover", false)):
				_add(mode + "_none_needs_hover", 1.0, hub)
			var xz: Vector2 = _site_xz(hub, p)
			cases.append({"mode": mode, "label": label, "c": c, "pid": pid, "hub": hub, "why": str(v["why"]), "ship": ship, "shut": int(v.get("shut", 0)),
				"hover": bool(v.get("hover", false)), "p": p, "xz": xz, "vol": field.piece_vol[pid], "stands": int(v.get("stands", 0)),
				"who": _blockers(p) if is_hot else ("building" if ko and ko.in_building(p.normalized()) else "-")})
	var total: float = maxf(field.hex_total[c], 0.001)
	var ghost: float = maxf(0.0, field.hex_left[c] - alive)
	var removed: float = 1.0 - (un_vol + ghost) / total
	_add(mode + "_cells", 1.0, hub)
	var ch: String = "H" if is_hot else "c"
	if pieces == 0 and field.hex_left[c] > 0.0:
		_add(mode + "_cells_empty", 1.0, hub)
		ch = "0"
	elif un_n > 0:
		_add(mode + "_cells_with_unreachable", 1.0, hub)
		ch = "u"
		if removed < field.clean_threshold - 0.0005 and (removed < field.leftover_from or un_findable > 0):
			ch = "X"
			_add(mode + "_cells_stranded", 1.0, hub)
			for k: int in range(first_case, cases.size()):
				(cases[k] as Dictionary)["stranded"] = true
			var xz2: Vector2 = _site_xz(hub, terrain.ground(grid.centers[c]))
			print("[c206] STRANDED %s cell %d hub%d at (%.0f, %.0f): %d of %d pieces unreachable (%.1f%% of the cell's junk), %d of them takeable by the shipped test, removed at best %.1f%%" % [
				mode, c, hub, xz2.x, xz2.y, un_n, pieces, 100.0 * un_vol / total, un_findable, 100.0 * removed])
	_set_mark(c, ch)
	return ch


## C208: the tool's line of sight for a reachable piece.
func _los(v: Dictionary, p: Vector3, c: int, pid: int, hub: int) -> void:
	var o: RefCounted = v["o"]
	_add("los_pieces")
	var hit: Dictionary = o.call("los", v["stand"], p)
	if hit.is_empty():
		_add("los_clear_nearest_stand")
		return
	var rl: Dictionary = o.call("reach_los", p)
	if bool(rl.get("clear", false)):
		_add("los_clear_other_stand")
		if str(rl.get("v", "")) == "hop" and str(v["v"]) == "walk":
			_add("los_clear_only_after_hop")
		return
	var blk: Dictionary = rl.get("block", hit)
	var jump: bool = bool(blk.get("jumpable", false))
	_add("los_blocked_jumpable" if jump else "los_blocked_tall", 1.0, hub)
	var who: String = _short_s(str(blk.get("who", "?")))
	var key: String = ("jumpable " if jump else "tall ") + who
	los_who[key] = int(los_who.get(key, 0)) + 1
	if los_cases.size() < 400:
		los_cases.append({"c": c, "pid": pid, "hub": hub, "xz": _site_xz(hub, p), "who": who, "top": float(blk.get("top", 0.0)), "jump": jump,
			"tried": int(rl.get("tried", 0)), "v": str(v["v"]), "vol": field.piece_vol[pid]})


func _short_s(s: String) -> String:
	var parts: PackedStringArray = s.split("/")
	for i: int in parts.size():
		var nm: String = parts[i]
		while not nm.is_empty() and (nm[nm.length() - 1].is_valid_int() or nm[nm.length() - 1] == "@" or nm[nm.length() - 1] == "_"):
			nm = nm.substr(0, nm.length() - 1)
		parts[i] = nm
	return "/".join(parts)


# --- Hot pass ----------------------------------------------------------------------------------

func _stands() -> Array:
	var out: Array = []
	var n_hubs: int = mini(g.sites.size(), int(arg_f("c206-hubs", 99.0)))
	var n_st: int = int(arg_f("c206-stands", 5.0))
	var offs: Array[Vector2] = [Vector2.ZERO, Vector2(45, 0), Vector2(-45, 0), Vector2(0, 45), Vector2(0, -45), Vector2(64, 64), Vector2(-64, -64), Vector2(64, -64), Vector2(-64, 64)]
	for i: int in n_hubs:
		var pad: Vector3 = sm.pad_xf(i).origin
		var d: Vector3 = pad.normalized()
		var f: Basis = SphereGrid.frame(d)
		for k: int in mini(n_st, offs.size()):
			out.append(["hub%d.%d" % [i, k], i, (d * R + f.x * offs[k].x + f.z * offs[k].y).normalized() * R])
	return out


func _goto(hub: int, pos: Vector3) -> void:
	var tr: TargetReach = TargetReach.for_field(field)
	var stand: Vector3 = tr.open_spot(pos) if tr else terrain.ground(pos.normalized())
	lumi.place_on_sphere(stand + stand.normalized() * 0.3, lumi.forward())
	lumi.velocity = Vector3.ZERO
	await tree.process_frame
	if hub > 0 and sm.prefabs[hub] == null:
		var p: SitePrefab = sm.build_hub(hub, true)
		for k: int in 900:
			if not is_instance_valid(p) or p.is_built:
				break
			await tree.process_frame
	await tree.create_timer(arg_f("c206-wait", 3.0)).timeout
	if hinter != null and is_instance_valid(hinter):
		for k: int in 900:
			if hinter.is_settled():
				break
			await tree.process_frame
	for k: int in 4:
		await tree.physics_frame


func _hot_pass() -> void:
	# As the game stands at a fresh start, before he is moved anywhere.
	for k: int in 4:
		await tree.physics_frame
	_hot_sweep("spawn", 0)
	_c209("spawn")
	for s: Array in _stands():
		await _goto(int(s[1]), s[2])
		_hot_sweep(str(s[0]), int(s[1]))
		_c209(str(s[0]))
	# --c206-cells=a,b,c: stand at these cells too (to put real colliders to a cold verdict).
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--c206-cells="):
			for cs: String in a.split("=")[1].split(","):
				var c: int = int(cs)
				if c < 0 or c >= cells.n or not region_union.has(c):
					continue
				var hb: int = int(region_union[c])
				await _goto(hb, terrain.ground(grid.centers[c]))
				_hot_sweep("cell%d" % c, hb)
				_c209("cell%d" % c)
	if hinter != null and is_instance_valid(hinter):
		var n: int = int(arg_f("c206-hinter", 6.0))
		var spots: Array[Vector3] = HinterWalk._dense_spots(hinter, n) if n > 0 else ([] as Array[Vector3])
		var k: int = 0
		for sp: Vector3 in spots:
			await _goto(-1, sp)
			_hot_sweep("hinter%d" % k, -1)
			_c209("hinter%d" % k)
			k += 1


func _hot_sweep(label: String, hub: int) -> void:
	var t0: int = Time.get_ticks_msec()
	var pos: Vector3 = lumi.global_position
	var d0: Vector3 = pos.normalized()
	hot.call("set_anchor", d0, 0.5)
	cold.call("set_anchor", d0, 0.5)
	hot.set("queries", 0)
	var n_cells: int = 0
	var n_new: int = 0
	var p0: int = _n("hot_pieces")
	var u0: int = _n("hot_none")
	var x0: int = _n("hot_cells_stranded")
	var hop0: int = _n("hot_hop")
	for c: int in grid.cells_within(d0, HOT_R):
		if not _is_counted(c) or not cells.is_dirty(c):
			continue
		if hot_cells.has(c):
			continue  # judged from an earlier stand (the stands overlap)
		hot_cells[c] = true
		field.materialize(c)
		field.relocate_blocked(c)
		n_cells += 1
		n_new += 1
		_judge_cell(c, true, label)
	var where: Vector2 = _site_xz(maxi(hub, 0), pos) if hub >= 0 else Vector2.ZERO
	print("[c206] hot %s%s: cells %d, pieces %d (hop-only %d, unreachable %d), stranded cells %d, town built %s, %d physics queries, %d ms" % [label,
		" at (%.0f, %.0f)" % [where.x, where.y] if hub >= 0 else "", n_cells, _n("hot_pieces") - p0, _n("hot_hop") - hop0, _n("hot_none") - u0, _n("hot_cells_stranded") - x0,
		str(hub < 0 or (sm.prefabs[hub] != null and (sm.prefabs[hub] as SitePrefab).is_built)), int(hot.get("queries")), Time.get_ticks_msec() - t0])
	_add("hot_stands")


## C209: streamed colliders against the cold footprints, node by node round the stand.
func _c209(label: String) -> void:
	var t0: int = Time.get_ticks_msec()
	var bfn: Callable = cold.get("building_fn")
	var has_b: bool = bfn.is_valid()
	var c0: Vector2i = hot.call("node_of", lumi.global_position)
	var near_n: int = int(30.0 / 0.5)
	var m: Array[int] = [0, 0, 0, 0]  # both, hot only, cold only, free
	var who: Dictionary = {}
	var q := PhysicsShapeQueryParameters3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = float(hot.get("body_r"))
	cyl.height = float(hot.get("body_h"))
	q.shape = cyl
	q.collision_mask = int(hot.get("body_mask"))
	for zi: int in range(-near_n, near_n + 1):
		for xi: int in range(-near_n, near_n + 1):
			if xi * xi + zi * zi > near_n * near_n:
				continue
			var n: Vector2i = c0 + Vector2i(xi, zi)
			var d: Vector3 = hot.call("dir_of", n)
			var cell: int = grid.cell_at(d)
			if cell < 0 or field.is_water(cell):
				continue
			var hb: bool = float(hot.call("support", n)) < 0.0
			var cb: bool = has_b and bool(bfn.call(d))
			m[(0 if cb else 1) if hb else (2 if cb else 3)] += 1
			if hb and not cb:
				var gp: Vector3 = terrain.ground(d)
				q.transform = Transform3D(SphereGrid.frame(d), gp + d * 0.9)
				for hit: Dictionary in space.intersect_shape(q, 8):
					var co: Object = hit.get("collider")
					if bool(hot.call("_solid_hit", co)):
						var k: String = _short(co)
						who[k] = int(who.get(k, 0)) + 1
						hot_only_who[k] = int(hot_only_who.get(k, 0)) + 1
						break
	_add("c209_near_both", m[0])
	_add("c209_near_hot_only", m[1])
	_add("c209_near_cold_only", m[2])
	_add("c209_near_free", m[3])
	# Rings: nodes well inside a footprint (the four points 1.5 m round them are in it too, so past
	# the 1 m the footprints are grown): how many does a loaded collider close?
	var line: PackedStringArray = []
	if has_b:
		var edges: Array[float] = [0.0, 30.0, 50.0, 58.0, 70.0, 90.0]
		var cnt: Array = []
		for b: int in edges.size() - 1:
			cnt.append([0, 0])
		var far_n: int = int(90.0 / 0.5)
		for zi2: int in range(-far_n, far_n + 1, 2):
			for xi2: int in range(-far_n, far_n + 1, 2):
				var r: float = sqrt(float(xi2 * xi2 + zi2 * zi2)) * 0.5
				if r >= 90.0:
					continue
				var n2: Vector2i = c0 + Vector2i(xi2, zi2)
				var d2: Vector3 = hot.call("dir_of", n2)
				if not bool(bfn.call(d2)):
					continue
				var inside: bool = true
				for o: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
					if not bool(bfn.call(hot.call("dir_of", n2 + o))):
						inside = false
						break
				if not inside:
					continue
				var b2: int = 0
				while b2 < edges.size() - 2 and r >= edges[b2 + 1]:
					b2 += 1
				cnt[b2][0] += 1
				if float(hot.call("support", n2)) < 0.0:
					cnt[b2][1] += 1
		for b3: int in cnt.size():
			var lab: String = "%d-%d m" % [int(edges[b3]), int(edges[b3 + 1])]
			var e: Array = bands.get(lab, [0, 0])
			e[0] += int(cnt[b3][0])
			e[1] += int(cnt[b3][1])
			bands[lab] = e
			line.append("%s %d/%d" % [lab, int(cnt[b3][1]), int(cnt[b3][0])])
	var wl: PackedStringArray = []
	var keys: Array = who.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(who[a]) > int(who[b]))
	for k2: String in keys.slice(0, 5):
		wl.append("%s x%d" % [k2, int(who[k2])])
	print("[c206] c209 %s: within 30 m (0.5 m nodes, dry) closed by both %d, by a streamed collider only %d, by a cold footprint only %d, open %d; collider-only: %s; footprint interiors closed by a collider, by ring: %s (%d ms)" % [
		label, m[0], m[1], m[2], m[3], ", ".join(wl) if not wl.is_empty() else "-", "; ".join(line) if not line.is_empty() else "no footprints on this world", Time.get_ticks_msec() - t0])


# --- Cold pass ---------------------------------------------------------------------------------

func _cold_pass() -> void:
	var t0: int = Time.get_ticks_msec()
	var budget_ms: int = int(arg_f("c206-cold-s", 1200.0) * 1000.0)
	var all: PackedInt32Array = _counted()
	var done: int = 0
	var skipped_clean: int = 0
	var cut: bool = false
	for c: int in all:
		if Time.get_ticks_msec() - t0 > budget_ms:
			cut = true
			break
		done += 1
		if not cells.is_dirty(c):
			skipped_clean += 1
			continue
		field.materialize(c)
		field.relocate_blocked(c)
		cold.call("set_anchor", grid.centers[c], 0.5)
		_judge_cell(c, false, "cold")
		if done % 1000 == 0:
			print("[c206] cold ... %d of %d cells, %d pieces, %d unreachable, %d ms" % [done, all.size(), _n("cold_pieces"), _n("cold_none"), Time.get_ticks_msec() - t0])
	tot["cold_visited"] = done
	tot["cold_counted"] = all.size()
	tot["cold_clean_skipped"] = skipped_clean
	print("[c206] cold pass: %d of %d counted cells visited%s (%d already clean), %d pieces, %d ms" % [done, all.size(), " (TIME BUDGET CUT)" if cut else "", skipped_clean,
		_n("cold_pieces"), Time.get_ticks_msec() - t0])


# --- Report ------------------------------------------------------------------------------------

func _report() -> void:
	var keys: Array = tot.keys()
	keys.sort()
	var parts: PackedStringArray = []
	for k: String in keys:
		parts.append("%s=%d" % [k, int(tot[k])])
	print("[c206] totals %s" % " ".join(parts))
	var mk: Array = matrix.keys()
	mk.sort()
	for k2: String in mk:
		print("[c206] matrix %s: %d" % [k2, int(matrix[k2])])
	for lab: String in bands:
		print("[c206] c209 ring %s: %d of %d footprint-interior nodes closed by a streamed collider" % [lab, int(bands[lab][1]), int(bands[lab][0])])
	_top("c209 collider-only owners", hot_only_who, 12)
	_top("c208 line of sight blocked by", los_who, 12)
	for k3: int in mini(los_cases.size(), 10):
		var lc: Dictionary = los_cases[k3]
		print("[c206] c208 case cell %d piece %d hub%d at (%.1f, %.1f): reached by a %s, no clear line from any of %d stands; in the way: %s, top %.2f m (%s)" % [int(lc["c"]), int(lc["pid"]),
			int(lc["hub"]), (lc["xz"] as Vector2).x, (lc["xz"] as Vector2).y, str(lc["v"]), int(lc["tried"]), str(lc["who"]), float(lc["top"]), "hoppable" if bool(lc["jump"]) else "too tall to hop"])
	# Per hub.
	var hubs: Array = hub_tot.keys()
	hubs.sort()
	for h: int in hubs:
		var d: Dictionary = hub_tot[h]
		print("[c206] hub%d: cold cells %d pieces %d unreachable %d (hover %d) cells-with %d stranded %d empty %d | hot cells %d pieces %d hop-only %d unreachable %d cells-with %d stranded %d | los blocked hoppable %d tall %d" % [h,
			int(d.get("cold_cells", 0)), int(d.get("cold_pieces", 0)), int(d.get("cold_none", 0)), int(d.get("cold_none_needs_hover", 0)), int(d.get("cold_cells_with_unreachable", 0)),
			int(d.get("cold_cells_stranded", 0)), int(d.get("cold_cells_empty", 0)), int(d.get("hot_cells", 0)), int(d.get("hot_pieces", 0)), int(d.get("hot_hop", 0)), int(d.get("hot_none", 0)),
			int(d.get("hot_cells_with_unreachable", 0)), int(d.get("hot_cells_stranded", 0)), int(d.get("los_blocked_jumpable", 0)), int(d.get("los_blocked_tall", 0))])
	# Cases: by why and by what stands there; then the first few.
	var by: Dictionary = {}
	for cs: Dictionary in cases:
		var k4: String = "%s why=%s ship=%s%s%s who=%s" % [str(cs["mode"]), str(cs["why"]), str(cs["ship"]), " hover" if bool(cs["hover"]) else "", " STRANDED" if bool(cs.get("stranded", false)) else "", str(cs["who"])]
		by[k4] = int(by.get(k4, 0)) + 1
	_top("unreachable pieces by class", by, 40)
	var shown: int = 0
	for cs2: Dictionary in cases:
		if shown >= int(arg_f("c206-cases", 30.0)):
			break
		if not bool(cs2.get("stranded", false)) and shown >= 12:
			continue
		shown += 1
		print("[c206] case %s %s cell %d piece %d hub%d at (%.1f, %.1f): %s (stands %d, pocket %d nodes), shipped test: %s, vol %.2f, by: %s%s" % [str(cs2["mode"]), str(cs2["label"]), int(cs2["c"]),
			int(cs2["pid"]), int(cs2["hub"]), (cs2["xz"] as Vector2).x, (cs2["xz"] as Vector2).y, str(cs2["why"]), int(cs2["stands"]), int(cs2["shut"]), str(cs2["ship"]), float(cs2["vol"]), str(cs2["who"]),
			" STRANDED CELL" if bool(cs2.get("stranded", false)) else ""])
	_smallest()
	_coverage()
	print("[c206] RESULT planet=%s hot_stands=%d hot_cells=%d hot_pieces=%d hot_unreachable=%d hot_stranded_cells=%d cold_cells=%d cold_pieces=%d cold_unreachable=%d cold_stranded_cells=%d empty_cells=%d los_blocked=%d (%d ms)" % [pid_name,
		_n("hot_stands"), _n("hot_cells"), _n("hot_pieces"), _n("hot_none"), _n("hot_cells_stranded"), _n("cold_cells"), _n("cold_pieces"), _n("cold_none"), _n("cold_cells_stranded"),
		_n("cold_cells_empty"), _n("los_blocked_jumpable") + _n("los_blocked_tall"), Time.get_ticks_msec() - t_start])


func _top(title: String, d: Dictionary, n: int) -> void:
	var keys: Array = d.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(d[a]) > int(d[b]))
	for k: String in keys.slice(0, n):
		print("[c206] %s: %s x%d" % [title, k, int(d[k])])
	if keys.size() > n:
		print("[c206] %s: ... %d more classes" % [title, keys.size() - n])


## C210: the smallest physically unreachable case of this world: a hot one if there is any (real
## colliders), else a cold one; hover-only ones last; the smallest closed pocket first.
func _smallest() -> void:
	if cases.is_empty():
		print("[c206] smallest: no unreachable piece found on %s in what was swept" % pid_name)
		return
	var best: Dictionary = {}
	var best_key: Array = []
	for cs: Dictionary in cases:
		var key: Array = [0 if str(cs["mode"]) == "hot" else 1, 1 if bool(cs["hover"]) else 0, 0 if bool(cs.get("stranded", false)) else 1, int(cs["shut"]), int(cs["pid"])]
		if best.is_empty() or key < best_key:
			best = cs
			best_key = key
	var is_hot: bool = str(best["mode"]) == "hot"
	var p: Vector3 = best["p"]
	var o: RefCounted = fine_hot if is_hot else fine_cold
	if is_hot:
		# The colliders round it are loaded only while he is near: go back.
		print("[c206] smallest (hot; map drawn from the colliders loaded at the last stand only if still near)")
	o.call("set_anchor", p.normalized(), 0.25)
	print("[c206] smallest %s case on %s: cell %d piece %d hub%d at (%.1f, %.1f): %s, pocket %d nodes (%.1f m2 at the first grid), shipped test %s, by %s%s" % [str(best["mode"]), pid_name,
		int(best["c"]), int(best["pid"]), int(best["hub"]), (best["xz"] as Vector2).x, (best["xz"] as Vector2).y, str(best["why"]), int(best["shut"]), float(best["shut"]) * 0.25,
		str(best["ship"]), str(best["who"]), " (Hover Jets reach it)" if bool(best["hover"]) else ""])
	if not is_hot or lumi.global_position.distance_to(p) < 45.0:
		for row: String in str(o.call("map", p, 5.0)).split("\n"):
			print("[c206] | " + row)
		print("[c206] legend: P piece  # closed  . reached on foot  h hop only  ! standable but cut off  ~ water  1-9 on a top that many tenths of a metre up; 0.25 m per char")


## C210: coverage as text: one map per hub region (16 m per char, the hub in the middle).
func _coverage() -> void:
	if has_arg("c206-no-maps"):
		return
	print("[c206] coverage legend: n counted, not swept   c cold ok   H hot ok   0 no piece laid (O031)   u unreachable piece(s), cell still finishable   X stranded   (space) not counted / water / hub ground")
	for h: int in g.sites.size():
		var ctr: Vector3 = grid.centers[int(g.sites[h]["cell"])]
		var f: Basis = SphereGrid.frame(ctr)
		var half: int = 20
		var rows: Array = []
		for r: int in half * 2 + 1:
			var row: PackedStringArray = []
			row.resize(half * 2 + 1)
			row.fill(" ")
			rows.append(row)
		var n: int = 0
		for c: int in region_union:
			if int(region_union[c]) != h or not _is_counted(c):
				continue
			var d: Vector3 = grid.centers[c]
			var t: Vector3 = d * (1.0 / maxf(d.dot(ctr), 0.01)) - ctr
			var x: int = roundi(t.dot(f.x) * R / 16.0) + half
			var z: int = roundi(t.dot(f.z) * R / 16.0) + half
			if x < 0 or z < 0 or x > half * 2 or z > half * 2:
				continue
			n += 1
			var ch: String = str(mark.get(c, "n" if cells.is_dirty(c) else "."))
			var order: String = " .ncH0uX"
			if order.find(ch) > order.find(str(rows[z][x])):
				rows[z][x] = ch
		print("[c206] coverage hub%d (%d counted cells; '.' already clean):" % [h, n])
		for r2: int in rows.size():
			var s: String = "".join(rows[r2] as PackedStringArray)
			if s.strip_edges() != "":
				print("[c206] | " + s)
