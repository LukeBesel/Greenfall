extends RefCounted
## VD30 (issue #98): with the Bot Fabricator built at the home base (SIMULATED unlock on Verdance:
## --fabricator --fabricator-build), can Lumi get from the depot to the workbench and the Bot Bay?
##  1. Positions (start-site-local metres, the frame of verdance_site.gd's anchors): the Depot,
##     every FabricatorModel (the yard's own on the "fabricator" anchor, and BotFabricator's
##     _place_model one at depot * MODEL_OFFSET), its FabricatorSolid box as a site-local rect,
##     the workbench, the Bot Bay's E spot; the solid colliders the Fabricator's box overlaps.
##  2. A 0.5 m map of the yard by TargetReach.why (colliders counted): '.' free, '#' solid,
##     'b' building footprint, 'w' water, 's' steep; 'F' a free-looking cell under a Fabricator
##     box... (never: a box cell is '#'); 'D' depot, 'W' workbench, 'K' Bot Bay E spot.
##     A flood from the depot's free side: is any cell in E reach of the bench / bay joined to it,
##     and the walk length (8-way grid steps).
##  3. Approach rings: 16 directions round the bench and the bay at 1.5 / 2.5 m: free and joined?
##  4. Walk-ins with a controller (left stick only): from 6 m out in --vd30-dirs directions, Lumi
##     faces the station and the stick is held for up to 6 s. Logged: reached (the station's own
##     prompt took E), seconds, closest distance, end spot, the HUD prompt text and whether it shows
##     a pad glyph, and what stopped him (the solid collider in front) when he did not get there.
## Lines: [vd30] ...

const TAG: String = "[vd30]"
const STEP: float = 0.5
const HALF: float = 14.0

var tree: SceneTree
var so: SliceOrbit
var w: Node
var args: Dictionary = {}
var sp: SitePrefab
var inv: Transform3D
var faults: Array[String] = []
var _keys: Dictionary = {}


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for k: int in 600:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	if so == null:
		print("%s FAIL no SliceOrbit" % TAG)
		tree.quit(2)
		return
	w = so.w
	for k: int in 480:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(4.0).timeout
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	for cur: String in ["cubes", "parts"]:
		GameState.currencies[cur] = BigNum.from_float(1.0e9)
		EventBus.currency_changed.emit(cur, GameState.currencies[cur])
	# The yard as a player has it by the time a Fabricator could stand there: bench fixed, every
	# yard build up (shack over the bench, Bot Bay, Locker, ...). Forced state, labelled.
	Camp.set_bench_ok(true)
	var camp: Camp = Camp.of(w)
	if camp:
		camp.call("_apply_bench", true, false)
	for id: String in YardBuilds.IDS:
		if not YardBuilds.built(id):
			YardBuilds.mark_built(id)
			YardBuilds.events.built.emit(id)
	for k: int in 24:
		await tree.create_timer(0.5).timeout
	for r: Node in w.get_children():
		if r is MachineReveal:
			r.queue_free()
	sp = so.sites.sm.prefab(0)
	inv = sp.global_transform.affine_inverse()
	var fab_on: bool = BotFabricator.built(w)
	print("%s Fabricator built at the home base: %s (%s)" % [TAG, str(fab_on), "SIMULATED unlock: --fabricator --fabricator-build" if fab_on else "control run, no Fabricator"])
	# Lumi to the yard centre so every yard collider is loaded.
	var patch: Patch = w.get("patch") as Patch
	patch.place_on_sphere(_g(0.0, 4.0), _dirw(0.0, -1.0, 0.0, 4.0))
	for k: int in 30:
		await tree.physics_frame
	var info: Dictionary = _positions()
	var grid: Dictionary = _map(info)
	_rings(info, grid)
	if not args.has("vd30-no-walk"):
		await _walks(info)
	print("%s ---- %d faults" % [TAG, faults.size()])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	print("%s %s" % [TAG, "PASS" if faults.is_empty() else "FAIL"])
	tree.quit(0)


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


# --- frames -----------------------------------------------------------------------------------

func _loc(p: Vector3) -> Vector3:
	return inv * p


func _g(x: float, z: float) -> Vector3:
	var d: Vector3 = (sp.global_transform * Vector3(x, 0.0, z)).normalized()
	return so.globe.terrain.ground(d)


func _dirw(x0: float, z0: float, x1: float, z1: float) -> Vector3:
	var a: Vector3 = _g(x0, z0)
	var b: Vector3 = _g(x1, z1)
	var u: Vector3 = a.normalized()
	var v: Vector3 = b - a
	return (v - u * v.dot(u)).normalized()


func _v2(p: Vector3) -> String:
	var l: Vector3 = _loc(p)
	return "(%.2f, %.2f)" % [l.x, l.z]


func _yaw_deg(n: Node3D) -> float:
	var b: Basis = (inv.basis * n.global_transform.basis).orthonormalized()
	return rad_to_deg(atan2(b.x.z * -1.0, b.x.x))


# --- 1. positions -----------------------------------------------------------------------------

func _positions() -> Dictionary:
	var out: Dictionary = {}
	var dp: Node3D = w.get("depot") as Node3D
	out["depot"] = dp.global_position
	print("%s depot %s yaw %.0f deg (anchor 'depot' %s)" % [TAG, _v2(dp.global_position), _yaw_deg(dp), str(sp.anchor_local("depot").origin)])
	var bench: Vector3 = so.bench_position()
	out["bench"] = bench
	print("%s workbench point %s (E reach %.1f m, 3D distance; anchor 'bench' %s)" % [TAG, _v2(bench), SliceOrbit.BENCH_RANGE, str(sp.anchor_local("bench").origin)])
	# Interactables round the yard (the Bot Bay's E spot among them).
	var ia: Interactables = w.get("interactables") as Interactables
	for e: Dictionary in ia._items:
		var nv: Variant = e["node"]
		if not is_instance_valid(nv):
			continue
		var n: Node3D = nv
		if not n.is_inside_tree() or _loc(n.global_position).length() > 20.0:
			continue
		var pr: Variant = e["prompt"]
		var txt: String = (str((pr as Callable).call()) if pr is Callable else str(pr)).strip_edges().replace("\n", " ")
		var nm: String = str(n.get_parent().name) + "/" + str(n.name)
		print("%s E spot %s at %s r %.1f shown %s prompt '%s'" % [TAG, nm, _v2(n.global_position), float(e["r"]), str(n.is_visible_in_tree()), txt.left(40)])
		if txt.to_lower().contains("bot bay") or nm.to_lower().contains("botbay") or nm.to_lower().contains("bot_bay"):
			if not out.has("bay") and n.is_visible_in_tree():
				out["bay"] = n.global_position
				out["bay_r"] = float(e["r"])
				out["bay_node"] = n
	# Every Fabricator model and its solid.
	var models: Array[Node] = []
	var stack: Array[Node] = [w]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is FabricatorModel:
			models.append(n)
		for c: Node in n.get_children():
			stack.append(c)
	var boxes: Array = []
	var space: PhysicsDirectSpaceState3D = (w as Node3D).get_world_3d().direct_space_state
	for m: Node in models:
		var fm: Node3D = m
		var bf: BotFabricator = BotFabricator.of(w)
		var who: String = "BotFabricator._place_model (depot * MODEL_OFFSET)" if bf != null and bf.model == fm else "YardSite slot 'fabricator' anchor"
		print("%s FabricatorModel %s under %s at %s yaw %.0f deg, shown %s (%s); %.2f m from the workbench point, %.2f m from the depot" % [TAG, str(fm.get_path()).right(60), str(fm.get_parent().name), _v2(fm.global_position), _yaw_deg(fm), str(fm.is_visible_in_tree()), who,
			_flat(fm.global_position, bench), _flat(fm.global_position, out["depot"])])
		var solid: CollisionObject3D = fm.find_child("FabricatorSolid", true, false) as CollisionObject3D
		if solid == null:
			for c: Node in fm.get_children():
				if c is CollisionObject3D:
					solid = c
		if solid == null:
			print("%s   no solid found under it" % TAG)
			continue
		for ow: int in solid.get_shape_owners():
			var sh: Shape3D = solid.shape_owner_get_shape(ow, 0)
			var xf: Transform3D = solid.global_transform * solid.shape_owner_get_transform(ow)
			if sh is BoxShape3D:
				var hs: Vector3 = (sh as BoxShape3D).size * 0.5
				var lo := Vector2(INF, INF)
				var hi := Vector2(-INF, -INF)
				for sx: float in [-1.0, 1.0]:
					for sz: float in [-1.0, 1.0]:
						var c3: Vector3 = _loc(xf * Vector3(hs.x * sx, -hs.y, hs.z * sz))
						lo = Vector2(minf(lo.x, c3.x), minf(lo.y, c3.z))
						hi = Vector2(maxf(hi.x, c3.x), maxf(hi.y, c3.z))
				var lb: Vector3 = _loc(bench)
				var inside: bool = lb.x > lo.x and lb.x < hi.x and lb.z > lo.y and lb.z < hi.y
				print("%s   solid %s layer %d enabled %s: box %s, site rect x %.2f..%.2f z %.2f..%.2f; workbench point inside it: %s" % [TAG, str(solid.name), solid.collision_layer, str(solid.is_inside_tree() and fm.is_visible_in_tree()),
					str((sh as BoxShape3D).size), lo.x, hi.x, lo.y, hi.y, str(inside)])
				boxes.append([lo, hi, fm.is_visible_in_tree()])
				if inside and fm.is_visible_in_tree():
					faults.append("the workbench point %s is inside the Fabricator solid (rect x %.2f..%.2f z %.2f..%.2f) of %s" % [_v2(bench), lo.x, hi.x, lo.y, hi.y, str(fm.get_path()).right(50)])
				# What else is solid where the box is.
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = sh
				q.transform = xf
				q.collision_mask = PhysLayers.SOLID
				var names: Array[String] = []
				for h: Dictionary in space.intersect_shape(q, 64):
					var co: Object = h["collider"]
					if co == solid or not (co is Node) or (co as Node).is_in_group("ground"):
						continue
					var nm2: String = str((co as Node).get_path()).right(70)
					var co3: Node3D = co as Node3D
					var s: String = "%s at %s" % [nm2, _v2(co3.global_position) if co3 else "?"]
					if not names.has(s):
						names.append(s)
				print("%s   overlaps %d other solid bodies: %s" % [TAG, names.size(), "; ".join(names)])
	out["boxes"] = boxes
	out["models"] = models.size()
	if models.size() > 1:
		var shown: int = models.filter(func(m: Node) -> bool: return (m as Node3D).is_visible_in_tree()).size()
		print("%s %d FabricatorModels in the world, %d shown" % [TAG, models.size(), shown])
		if shown > 1:
			faults.append("%d Fabricator models shown at the home base (one Fabricator built)" % shown)
	return out


func _flat(a: Vector3, b: Vector3) -> float:
	var la: Vector3 = _loc(a)
	var lb: Vector3 = _loc(b)
	return Vector2(la.x - lb.x, la.z - lb.z).length()


# --- 2. map -----------------------------------------------------------------------------------

func _map(info: Dictionary) -> Dictionary:
	var patch: Patch = w.get("patch") as Patch
	var tr_: TargetReach = TargetReach.for_world(w, true, patch)
	var n: int = int(HALF * 2.0 / STEP) + 1
	var cell: Dictionary = {}  # Vector2i -> why
	for iz: int in n:
		for ix: int in n:
			var x: float = -HALF + ix * STEP
			var z: float = -HALF + iz * STEP
			var d: Vector3 = _g(x, z).normalized()
			cell[Vector2i(ix, iz)] = tr_.why(d)
	var to_i: Callable = func(p: Vector3) -> Vector2i:
		var l: Vector3 = _loc(p)
		return Vector2i(roundi((l.x + HALF) / STEP), roundi((l.z + HALF) / STEP))
	# Flood from the free cell nearest the depot (on the yard side: the depot faces into the yard).
	var dpi: Vector2i = to_i.call(info["depot"])
	var start: Vector2i = Vector2i(-1, -1)
	var best: float = INF
	for k: Vector2i in cell:
		if cell[k] == "" and float((k - dpi).length()) < best and k.x > dpi.x:
			best = float((k - dpi).length())
			start = k
	var dist: Dictionary = {start: 0}
	var qu: Array[Vector2i] = [start]
	var nb: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
	while not qu.is_empty():
		var a: Vector2i = qu.pop_front()
		for o: Vector2i in nb:
			var b: Vector2i = a + o
			if dist.has(b) or not cell.has(b) or cell[b] != "":
				continue
			if o.x != 0 and o.y != 0 and (cell.get(Vector2i(a.x + o.x, a.y), "x") != "" or cell.get(Vector2i(a.x, a.y + o.y), "x") != ""):
				continue  # no corner cutting
			dist[b] = int(dist[a]) + 1
			qu.append(b)
	var start_l: Vector2 = Vector2(-HALF + start.x * STEP, -HALF + start.y * STEP)
	print("%s map: 0.5 m grid x,z -%.0f..%.0f (site-local), flood start (depot's yard side) (%.1f, %.1f), %d free cells joined" % [TAG, HALF, HALF, start_l.x, start_l.y, dist.size()])
	# Targets.
	var targets: Array = [["workbench", info["bench"], SliceOrbit.BENCH_RANGE - 0.15, "W"]]
	if info.has("bay"):
		targets.append(["Bot Bay", info["bay"], float(info["bay_r"]) - 0.15, "K"])
	else:
		faults.append("no Bot Bay E spot found in the yard")
	for t: Array in targets:
		var tl: Vector3 = _loc(t[1])
		var n_in: int = 0
		var n_join: int = 0
		var steps: int = 1 << 30
		for k: Vector2i in cell:
			var x: float = -HALF + k.x * STEP
			var z: float = -HALF + k.y * STEP
			if Vector2(x - tl.x, z - tl.z).length() > float(t[2]):
				continue
			if cell[k] != "":
				continue
			n_in += 1
			if dist.has(k):
				n_join += 1
				steps = mini(steps, int(dist[k]))
		print("%s reach %s %s: %d free cells in E reach, %d joined to the depot, shortest walk ~%.1f m (8-way 0.5 m grid)" % [TAG, t[0], "(%.2f, %.2f)" % [tl.x, tl.z], n_in, n_join, steps * STEP if n_join > 0 else -1.0])
		if n_join == 0:
			faults.append("%s cannot be reached from the depot (no free cell in E reach joined to it)" % t[0])
	# Draw.
	var marks: Dictionary = {to_i.call(info["depot"]): "D", to_i.call(info["bench"]): "W"}
	if info.has("bay"):
		marks[to_i.call(info["bay"])] = "K"
	var sym: Dictionary = {"": ".", "solid": "#", "building": "b", "water": "w", "steep": "s"}
	print("%s legend: . free and joined to the depot, , free but cut off, # solid collider, b building footprint, w water, s steep; D depot, W workbench point, K Bot Bay E spot, + the box of a shown Fabricator; rows z -%.0f (top) .. +%.0f, columns x -%.0f .. +%.0f" % [TAG, HALF, HALF, HALF, HALF])
	for iz: int in n:
		var row: String = ""
		for ix: int in n:
			var k := Vector2i(ix, iz)
			var ch: String = str(sym.get(cell[k], "?"))
			if ch == "." and not dist.has(k):
				ch = ","
			var x: float = -HALF + ix * STEP
			var z: float = -HALF + iz * STEP
			for b: Array in info["boxes"]:
				var lo: Vector2 = b[0]
				var hi: Vector2 = b[1]
				if bool(b[2]) and x > lo.x and x < hi.x and z > lo.y and z < hi.y and ch == "#":
					ch = "+"
			if marks.has(k):
				ch = marks[k]
			row += ch
		print("%s map %+6.1f %s" % [TAG, -HALF + iz * STEP, row])
	return {"cell": cell, "dist": dist, "to_i": to_i}


# --- 3. approach rings ------------------------------------------------------------------------

func _rings(info: Dictionary, grid: Dictionary) -> void:
	var patch: Patch = w.get("patch") as Patch
	var tr_: TargetReach = TargetReach.for_world(w, true, patch)
	var dist: Dictionary = grid["dist"]
	var to_i: Callable = grid["to_i"]
	var list: Array = [["workbench", info["bench"]]]
	if info.has("bay"):
		list.append(["Bot Bay", info["bay"]])
	for t: Array in list:
		var tl: Vector3 = _loc(t[1])
		for r: float in [1.5, 2.5]:
			var s: String = ""
			var open: int = 0
			for k: int in 16:
				var a: float = TAU * k / 16.0
				var x: float = tl.x + sin(a) * r
				var z: float = tl.z - cos(a) * r
				var why: String = tr_.why(_g(x, z).normalized())
				var joined: bool = why == "" and dist.has(to_i.call(_g(x, z)))
				s += "o" if joined else ("," if why == "" else why.left(1))
				open += 1 if joined else 0
			print("%s ring %s r %.1f m (16 dirs from site -z clockwise; o open and joined, , free but cut off, # solid, b building): %s  (%d/16 open)" % [TAG, t[0], r, s.replace("s", "#"), open])


# --- 4. walk-ins ------------------------------------------------------------------------------

func _walks(info: Dictionary) -> void:
	var patch: Patch = w.get("patch") as Patch
	var space: PhysicsDirectSpaceState3D = patch.get_world_3d().direct_space_state
	var tr_: TargetReach = TargetReach.for_world(w, true, patch)
	var ia: Interactables = w.get("interactables") as Interactables
	var dirs: int = int(args.get("vd30-dirs", "8"))
	var list: Array = [["workbench", info["bench"]]]
	if info.has("bay"):
		list.append(["Bot Bay", info["bay"]])
	# Controller in use: the prompt should show a pad glyph.
	var m := InputEventJoypadMotion.new()
	m.device = 0
	m.axis = JOY_AXIS_LEFT_X
	m.axis_value = 0.0
	Input.parse_input_event(m)
	Input.flush_buffered_events()
	for t: Array in list:
		var tl: Vector3 = _loc(t[1])
		var n_ok: int = 0
		var n_try: int = 0
		for k: int in dirs:
			var a: float = TAU * k / dirs
			var sx: float = tl.x + sin(a) * 6.0
			var sz: float = tl.z - cos(a) * 6.0
			if tr_.why(_g(sx, sz).normalized()) != "":
				print("%s walk %s from %d deg: start (%.1f, %.1f) not free (%s), skipped" % [TAG, t[0], roundi(rad_to_deg(a)), sx, sz, tr_.why(_g(sx, sz).normalized())])
				continue
			n_try += 1
			var gp: Vector3 = _g(sx, sz)
			var fwd: Vector3 = _dirw(sx, sz, tl.x, tl.z)
			patch.place_on_sphere(gp, fwd)
			so.cam.reset_frame(fwd)
			so.cam.snap()
			for f: int in 10:
				await tree.physics_frame
			_stick(-1.0)
			var t0: int = Time.get_ticks_msec()
			var reached: bool = false
			var secs: float = 0.0
			var closest: float = INF
			var stuck_t: float = 0.0
			var last: Vector3 = patch.global_position
			while secs < 6.0:
				await tree.physics_frame
				secs += 1.0 / float(Engine.physics_ticks_per_second)
				closest = minf(closest, _flat(patch.global_position, t[1]))
				var mine: bool = so.near_bench() if t[0] == "workbench" else ia.nearest(patch.global_position).get("node") == info["bay_node"]
				if mine and str(patch.prompt).strip_edges() != "":
					reached = true
					break
				if patch.global_position.distance_to(last) < 0.004:
					stuck_t += 1.0 / float(Engine.physics_ticks_per_second)
				else:
					stuck_t = 0.0
				last = patch.global_position
				if stuck_t > 0.8:
					break
			_stick(0.0)
			for f: int in 12:
				await tree.process_frame
			var hud_txt: String = _hud_prompt()
			var pad_glyph: bool = hud_txt != "" and not hud_txt.begins_with("E ") and not hud_txt.begins_with("E\t")
			var endl: Vector3 = _loc(patch.global_position)
			var line: String = "%s from %d deg: start (%.1f, %.1f), %s after %.1f s, closest %.2f m, ended (%.2f, %.2f), prompt '%s', HUD '%s' (pad glyph %s)" % [t[0], roundi(rad_to_deg(a)), sx, sz,
				"REACHED" if reached else ("STOPPED" if stuck_t > 0.8 else "not there"), secs, closest, endl.x, endl.z, str(patch.prompt).left(30).replace("\n", " "), hud_txt.left(30).replace("\n", " "), str(pad_glyph)]
			if not reached:
				var gu: Vector3 = patch.global_position.normalized()
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(patch.global_position + gu * 0.5, (t[1] as Vector3) + (t[1] as Vector3).normalized() * 0.5, PhysLayers.SOLID, [patch.get_rid()]))
				if not hit.is_empty():
					line += "; in the way: %s at %s" % [str((hit["collider"] as Node).get_path()).right(70) if hit["collider"] is Node else "?", _v2(hit["position"])]
			else:
				n_ok += 1
				if not pad_glyph:
					line += "; HUD prompt without a pad glyph"
			print("%s walk %s" % [TAG, line])
		print("%s walks %s: %d of %d straight approaches reached E" % [TAG, t[0], n_ok, n_try])


func _stick(y: float) -> void:
	var m := InputEventJoypadMotion.new()
	m.device = 0
	m.axis = JOY_AXIS_LEFT_Y
	m.axis_value = y
	Input.parse_input_event(m)
	Input.flush_buffered_events()


func _hud_prompt() -> String:
	var hud: Node = w.get("hud")
	if hud == null:
		return ""
	var pl: Label = hud.get("_prompt") as Label
	if pl == null or not pl.is_visible_in_tree():
		return ""
	return pl.text.strip_edges()
