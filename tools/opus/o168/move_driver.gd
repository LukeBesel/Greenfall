extends RefCounted
## O168: move a base twice over collectible cells, then reconstruct the pickups that remain.
##
## Per base (default: every base that holds a keepsake in data/treasures.json):
##   L1     build the base at level 1 the way a walk-in does (SiteManager.build_hub, footprint
##          clear and probe), host its hub systems the game's way (HubFrame._set_hub: Treasures
##          plans and saves its spots in flags.treasure_spots, EasterEggs plans its props) and take
##          a pickup ledger: every keepsake, every egg prop, and the spot a CD would lie on in every
##          counted dirty cell within NEAR_M (CdFinds.spot: hex centre + offset, open ground).
##   move 1 SiteManager.set_level(i, A) (the stage restyle and its _reprobe of the cells under new
##          buildings), colliders settled; the same pickups judged again where they now lie.
##   move 2 SiteManager.set_level(i, B), the same.
##   revisit leave the base and come back (HubFrame._set_hub(-1), _set_hub(i)): the hub systems
##          rebuild from GameState alone, as a Continue next to the base does. The remaining pickups
##          reconstructed from flags (independent ledger: data/treasures.json minus kept, the saved
##          spots, the egg found flags) are compared with what the live world registered.
## Every pickup is judged with TargetReach.for_world(w, true) (keep-out and colliders): reach() ""
## means Lumi can stand within 2 m of it on free ground that escapes to open land.

const NEAR_M := 140.0

var g: OrbitPlanet
var so: SliceOrbit
var w: Node
var sm: SiteManager
var cells: SphereCells
var grid: SphereGrid
var field: SphereField
var hf: HubFrame
var fails: int = 0
var samples: PackedStringArray = []


func _init(p_g: OrbitPlanet, p_so: SliceOrbit) -> void:
	g = p_g
	so = p_so
	w = so.w
	sm = g.site_manager
	cells = g.cells
	grid = g.grid
	field = g.field
	hf = so.hub_frame


static func _arg_s(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=")[1]
	return d


func _settle(tree: SceneTree, n: int, pf: SitePrefab = null) -> void:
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
			return
		await tree.physics_frame
		await tree.process_frame


func _hubs() -> Array[int]:
	var out: Array[int] = []
	var a: String = _arg_s("o168-hubs", "")
	if a == "all":
		for i: int in g.sites.size():
			out.append(i)
		return out
	if a != "":
		for s: String in a.split(","):
			out.append(int(s))
		return out
	for d: Dictionary in Treasures.list(sm.planet_id) + Treasures.cds(sm.planet_id):
		var s: int = int(d.get("site", -1))
		if s >= 0 and s < g.sites.size() and not out.has(s):
			out.append(s)
	out.sort()
	return out


func _region(i: int) -> PackedInt32Array:
	return grid.cells_around(int(g.sites[i]["cell"]), SiteManager.REGION_RINGS)


## The spot a CD dropped in hex hid would lie on now (CdFinds.spot, globe branch).
func _cd_spot(tr: TargetReach, hid: int) -> Vector3:
	var off := CdFinds.OFFSET
	var c: Vector3 = field.hex_center(hid)
	var fr: Basis = SphereGrid.frame(c.normalized())
	var gp: Vector3 = tr.open_spot((c + fr.x * off.x + fr.z * off.z).normalized())
	return gp + gp.normalized() * off.y


func _cd_cells(i: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var pc: int = int(g.sites[i]["cell"])
	for c: int in _region(i):
		if grid.distance_m(c, pc) <= NEAR_M and field.hex_hub[c] == 0 and not field.is_water(c) and not field.is_clean(c):
			out.append(c)
	return out


## The pickups of hub i as the live world shows them now: key -> {pos, hex, shown, kind}.
func _live(i: int) -> Dictionary:
	var out := {}
	var tn: Node = hf.node("Treasures")
	if tn:
		for e: Dictionary in tn.get("placed"):
			if is_instance_valid(e["node"]):
				out["t:" + str(e["id"])] = {"pos": (e["node"] as Node3D).global_position, "hex": int(e["hex"]), "shown": (e["node"] as Node3D).visible, "kind": "treasure"}
	var eg: Node = hf.node("EasterEggs")
	if eg:
		for e: Dictionary in eg.get("placed"):
			if is_instance_valid(e.get("node")):
				out["e:%s:%s" % [str(e.get("id", "")), str(e.get("part", ""))]] = {"pos": (e["node"] as Node3D).global_position, "hex": int(e.get("hex", -1)), "shown": (e["node"] as Node3D).visible, "kind": "egg"}
	return out


func _judge(tr: TargetReach, pos: Vector3) -> String:
	return tr.reach(pos)


func _snapshot(i: int, tag: String, cd_cells: PackedInt32Array, cd_l1: Dictionary, live_l1: Dictionary) -> Dictionary:
	var tr := TargetReach.for_world(w, true)
	var st := {"tag": tag, "keep_bad": 0, "keep_n": 0, "egg_bad": 0, "egg_n": 0, "egg_moved": 0, "cd_stale_bad": 0, "cd_now_bad": 0, "cd_n": cd_cells.size(), "cd_hub": 0, "keep_hub": 0, "egg_hub": 0, "why": {}}
	var live := _live(i)
	for k: String in live:
		var e: Dictionary = live[k]
		var r: String = _judge(tr, e["pos"])
		var is_keep: bool = e["kind"] == "treasure"
		st["keep_n" if is_keep else "egg_n"] += 1
		var hx: int = int(e["hex"])
		if hx >= 0 and field.hex_hub[hx] == 1:
			st["keep_hub" if is_keep else "egg_hub"] += 1
		if live_l1.has(k) and (live_l1[k]["pos"] as Vector3).distance_to(e["pos"]) > 0.05:
			st["egg_moved"] += 1 if not is_keep else 0
			if is_keep:
				samples.append("%s hub%d keepsake %s MOVED %.2f m" % [tag, i, k, (live_l1[k]["pos"] as Vector3).distance_to(e["pos"])])
		if r != "":
			st["keep_bad" if is_keep else "egg_bad"] += 1
			st["why"][r] = int(st["why"].get(r, 0)) + 1
			if samples.size() < 60:
				samples.append("%s hub%d %s at hex %d (hub cell %d, shown %s) unreachable: %s, %.1f m from the pad" % [tag, i, k, hx, field.hex_hub[hx] if hx >= 0 else -1, str(e["shown"]), r, (e["pos"] as Vector3).distance_to(grid.centers[int(g.sites[i]["cell"])] * g.terrain.R)])
	for c: int in cd_cells:
		if field.hex_hub[c] == 1:
			st["cd_hub"] += 1
		var stale: Vector3 = cd_l1[c]
		if tr.reach(stale) != "":
			st["cd_stale_bad"] += 1
		var now: Vector3 = _cd_spot(tr, c)
		if tr.reach(now) != "":
			st["cd_now_bad"] += 1
	return st


func _line(i: int, st: Dictionary) -> void:
	print("[o168] %s hub%d level %d: keepsakes %d (unreachable %d, on hub ground %d); egg props %d (unreachable %d, moved since L1 %d, on hub ground %d); CD cells %d (now hub ground %d): a CD left lying since L1 unreachable %d, a CD dropped now unreachable %d; why %s" % [
		st["tag"], i, sm.levels[i], st["keep_n"], st["keep_bad"], st["keep_hub"], st["egg_n"], st["egg_bad"], st["egg_moved"], st["egg_hub"], st["cd_n"], st["cd_hub"], st["cd_stale_bad"], st["cd_now_bad"], str(st["why"])])


## The independent ledger: what flags + data say remains to pick up at hub i.
func _ledger(i: int) -> Dictionary:
	var out := {}
	var spots: Dictionary = GameState.flags.get("treasure_spots", {}) if GameState.flags.get("treasure_spots") is Dictionary else {}
	for d: Dictionary in Treasures.list(sm.planet_id) + Treasures.cds(sm.planet_id):
		if int(d.get("site", -1)) != i:
			continue
		var id: String = str(d["id"])
		if Treasures.is_kept(id):
			continue
		var sp: Variant = spots.get(id)
		out["t:" + id] = sp
	return out


func _wait_eggs(tree: SceneTree) -> void:
	for k: int in 600:
		var eg: Node = hf.node("EasterEggs")
		if eg == null or eg.get("_placing_eggs") != true:
			break
		await tree.process_frame
	await _settle(tree, 2)


func run(tree: SceneTree) -> int:
	for k: int in 3000:  # the hub frame is built after the world is up (slice_orbit._build_hub_frame)
		hf = so.hub_frame
		if hf != null and hf.node("Treasures") != null:
			break
		await tree.process_frame
	if hf == null:
		print("[o168] ERROR no hub frame")
		return 99
	sm.set_process(false)
	hf.set_process(false)
	var levels: Array[int] = []
	for s: String in _arg_s("o168-levels", "3,5").split(","):
		levels.append(int(s))
	var hubs := _hubs()
	print("[o168] planet %s hubs %s levels 1 -> %s" % [sm.planet_id, str(hubs), str(levels)])
	var tot := {"keep_l1": 0, "keep_l1_bad": 0, "keep_after_bad": 0, "egg_after_bad": 0, "egg_l1_bad": 0, "cd_stale_bad": 0, "cd_now_bad": 0, "cd_n": 0, "ledger_miss": 0, "ledger_extra": 0, "keep_moved": 0, "egg_moved_revisit": 0}
	for i: int in hubs:
		var t0 := Time.get_ticks_msec()
		if i != 0:
			if sm.prefabs[i] != null:
				sm.free_hub(i)
				await _settle(tree, 2)
			sm.levels[i] = 1
			var p: SitePrefab = sm.build_hub(i, true)
			for k: int in 1200:
				if not is_instance_valid(p) or p.is_built:
					break
				await tree.process_frame
			await _settle(tree, 4, p)
			for k: int in 300:  # the footprint probe and the anchor fix (deferred, spread)
				if sm.probed.has(i):
					break
				await tree.process_frame
		else:
			sm.set_level(0, 1)
			await _settle(tree, 4, sm.prefabs[0])
		GameState.current_hub = i
		hf._set_hub(i)
		await _wait_eggs(tree)
		var cd_cells := _cd_cells(i)
		var tr := TargetReach.for_world(w, true)
		var cd_l1 := {}
		for c: int in cd_cells:
			cd_l1[c] = _cd_spot(tr, c)
		var live_l1 := _live(i)
		var st1 := _snapshot(i, "L1", cd_cells, cd_l1, live_l1)
		_line(i, st1)
		tot["keep_l1"] += st1["keep_n"]
		tot["keep_l1_bad"] += st1["keep_bad"]
		tot["egg_l1_bad"] += st1["egg_bad"]
		tot["cd_n"] += cd_cells.size()
		var last := st1
		for k: int in levels.size():
			sm.set_level(i, levels[k])
			await _settle(tree, 4, sm.prefabs[i])
			await _settle(tree, 4)
			last = _snapshot(i, "move%d" % (k + 1), cd_cells, cd_l1, live_l1)
			_line(i, last)
		tot["keep_after_bad"] += last["keep_bad"]
		tot["egg_after_bad"] += last["egg_bad"]
		tot["cd_stale_bad"] += last["cd_stale_bad"]
		tot["cd_now_bad"] += last["cd_now_bad"]
		# Revisit: the hub systems rebuilt from GameState alone.
		hf._set_hub(-1)
		await _settle(tree, 2)
		hf._set_hub(i)
		await _wait_eggs(tree)
		var rv := _snapshot(i, "revisit", cd_cells, cd_l1, live_l1)
		_line(i, rv)
		tot["egg_moved_revisit"] += rv["egg_moved"]
		var led := _ledger(i)
		var live := _live(i)
		for k: String in led:
			if not live.has(k):
				tot["ledger_miss"] += 1
				samples.append("revisit hub%d ledger has %s (spot %s) but the world shows none" % [i, k, str(led[k])])
			elif live_l1.has(k) and (live_l1[k]["pos"] as Vector3).distance_to(live[k]["pos"]) > 0.05:
				tot["keep_moved"] += 1
		for k: String in live:
			if k.begins_with("t:") and not led.has(k):
				tot["ledger_extra"] += 1
				samples.append("revisit hub%d world shows %s the ledger does not hold" % [i, k])
		print("[o168] hub%d done in %d ms" % [i, Time.get_ticks_msec() - t0])
		hf._set_hub(-1)
		if i != 0:
			sm.free_hub(i)
		await _settle(tree, 2)
	for s: String in samples:
		print("[o168] sample " + s)
	print("[o168] total %s: %s" % [sm.planet_id, str(tot)])
	fails = int(tot["keep_after_bad"]) - int(tot["keep_l1_bad"]) + int(tot["ledger_miss"]) + int(tot["ledger_extra"])
	return maxi(fails, 0) + int(tot["cd_now_bad"])
