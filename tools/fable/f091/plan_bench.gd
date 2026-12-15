extends RefCounted
## [F091] The work behind the load's longest unsplittable frame, timed piece by piece on the
## loaded game, and the hashes that say whether two loads made the same world. Loaded at run time
## by plan_probe.gd (it names game classes, which a -s script cannot do before the autoloads).

const SpotPlan := preload("res://systems/fable/f091/spot_plan.gd")


static func _ms(us: int) -> String:
	return "%.1f" % (us / 1000.0)


## The planner's inputs for a hub's curiosities, as EasterEggs._setup_globe builds them.
static func egg_inputs(eg: EasterEggs) -> Dictionary:
	var f: SphereField = eg.world.field
	var ids: Array[String] = eg.globe_eggs(EasterEggs._data_cache, PlanetCfg.current_or(), f.seed_value)
	var avoid: Array[Vector3] = [Vector3.ZERO]
	var so: Node = eg.world.get("orbit")
	if so:
		for nm: String in ["bench", "depot", "bin", "pod", "signal_tower", "telescope", "radio", "locker", "nursery", "rocket_pad", "stations", "bot_bay"]:
			avoid.append(eg.to_local(so.call("yard_point", nm)))
	for s: Dictionary in Outposts.plan_cells(eg, f, eg.frame_cells, {}, eg.hub_index):
		avoid.append(s["pos"] as Vector3)
	return {"f": f, "ids": ids, "avoid": avoid, "seed": f.seed_value + 9091 + eg.hub_index * 31}


static func plan_text(plan: Array[Dictionary]) -> String:
	var rows: PackedStringArray = []
	for p: Dictionary in plan:
		rows.append("%s/%d/%s/%d/%s/%s" % [p["id"], int(p["part"]), str(p["final"]), int(p["hex"]), var_to_str(p["pos"]), var_to_str(float(p["yaw"]))])
	return "\n".join(rows)


## Times the pieces on the loaded game and checks the stepped planner against the game's.
static func bench(root: Node, slice_us: int) -> Dictionary:
	var eg := root.find_child("EasterEggs", true, false) as EasterEggs
	var tr_ := root.find_child("Treasures", true, false) as Treasures
	var res: Dictionary = {}
	if eg == null:
		print("[f091] no EasterEggs node: is the globe loaded?")
		return res
	var f: SphereField = eg.world.field
	print("[f091] hub %d region: %d cells, %d landmarks on the field" % [eg.hub_index, eg.frame_cells.size(), f.landmarks.size()])
	# Outposts: the scan the eggs ask for again (cached after the first call of a load).
	var t: int = Time.get_ticks_usec()
	var op: Array[Dictionary] = Outposts._plan_cells_now(eg, f, eg.frame_cells, {}, eg.hub_index)
	res["outposts_us"] = Time.get_ticks_usec() - t
	print("[f091] Outposts plan, uncached: %s ms (%d sites)" % [_ms(res["outposts_us"]), op.size()])
	var inp: Dictionary = egg_inputs(eg)
	var ids: Array[String] = inp["ids"]
	var avoid: Array[Vector3] = inp["avoid"]
	var one: Array[int] = []
	var plan: Array[Dictionary] = []
	for i: int in 5:
		t = Time.get_ticks_usec()
		plan = EasterEggs.plan_spots_cells(eg, f, eg.frame_cells, ids, eg.defs, avoid, int(inp["seed"]))
		one.append(Time.get_ticks_usec() - t)
	one.sort()
	res["plan_us"] = one[2]
	print("[f091] EasterEggs.plan_spots_cells, one call: median %s ms of 5 (%s to %s), %d ids, %d spots" % [
		_ms(one[2]), _ms(one[0]), _ms(one[4]), ids.size(), plan.size()])
	var want: String = plan_text(plan)
	for budget: int in [0, slice_us, 4000, 1]:
		var sp := SpotPlan.new()
		t = Time.get_ticks_usec()
		sp.start(eg, f, eg.frame_cells, ids, eg.defs, avoid, int(inp["seed"]))
		var start_us: int = Time.get_ticks_usec() - t
		var worst: int = start_us
		var total: int = start_us
		while true:
			t = Time.get_ticks_usec()
			var fin: bool = sp.step(budget)
			var d: int = Time.get_ticks_usec() - t
			worst = maxi(worst, d)
			total += d
			if fin:
				break
		var same: bool = plan_text(sp.out) == want
		print("[f091] stepped planner, budget %s ms: %d steps, longest step %s ms, total %s ms, %d attempts (longest %s ms), start %s ms, same plan: %s" % [
			_ms(budget), sp.steps, _ms(worst), _ms(total), sp.attempts, _ms(sp.longest_us), _ms(start_us), str(same)])
		res["step_%d" % budget] = {"steps": sp.steps, "worst_us": worst, "total_us": total, "same": same}
	if tr_ != null:
		var here: Array[Dictionary] = []
		for d: Dictionary in Treasures.list(tr_.planet) + Treasures.cds(tr_.planet):
			if int(d.get("site", -1)) == tr_.hub_index:
				here.append(d)
		var tav: Array[Vector3] = avoid.slice(0, 13)
		var min_r: float = float(Treasures.cfg().get("min_spawn_m", 22.0))
		var tsum: int = 0
		for k: int in here.size():
			t = Time.get_ticks_usec()
			var p: Dictionary = tr_._plan(f, here[k], tav, min_r, k)
			var d_us: int = Time.get_ticks_usec() - t
			tsum += d_us
			print("[f091] Treasures._plan %s: %s ms -> hex %d" % [here[k]["id"], _ms(d_us), int(p.get("hex", -1))])
			if not p.is_empty():
				tav.append(p["pos"] as Vector3)
		res["treasures_us"] = tsum
	return res


## What the load made, as hashes: every cell's arrays, the wreck landmarks, where the
## curiosities, keepsakes and outposts stand, and a fixed set of robot routes.
static func world_hashes(root: Node) -> Dictionary:
	var out: Dictionary = {}
	var eg := root.find_child("EasterEggs", true, false) as EasterEggs
	if eg == null:
		return out
	var f: SphereField = eg.world.field
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	for a: PackedByteArray in [f.hex_hub, f.hex_water, f.hex_clean, f.cells.state, f.cells.biome, f.cells.flags, f.cells.level, f.materialized]:
		hc.update(var_to_bytes(a.size()))
		if a.size() > 0:
			hc.update(a)
	hc.update(f.cells.junk.to_byte_array())
	out["cells"] = hc.finish().hex_encode().left(16)
	var rows: PackedStringArray = []
	for lm: Dictionary in f.landmarks:
		rows.append("%s|%s|%s" % [str(lm.get("id", "")), var_to_str(lm.get("pos", Vector3.ZERO)), str(lm.get("gone", false))])
	out["landmarks"] = "%d:%s" % [rows.size(), "\n".join(rows).sha256_text().left(16)]
	rows = []
	for e: Dictionary in eg.placed:
		var n: Node3D = e.get("node") as Node3D
		rows.append("%s/%d/%d/%s" % [e["id"], int(e.get("part", 0)), int(e.get("hex", -1)), var_to_str(n.position) if n else "-"])
	out["eggs"] = "%d:%s" % [rows.size(), "\n".join(rows).sha256_text().left(16)]
	var tr_ := root.find_child("Treasures", true, false) as Treasures
	rows = []
	if tr_:
		for e: Dictionary in tr_.placed:
			var n2: Node3D = e.get("node") as Node3D
			rows.append("%s/%d/%s" % [e["id"], int(e.get("hex", -1)), var_to_str(n2.position) if n2 else "-"])
	out["treasures"] = "%d:%s" % [rows.size(), "\n".join(rows).sha256_text().left(16)]
	rows = []
	for s: Dictionary in Outposts.plan_cells(eg, f, eg.frame_cells, {}, eg.hub_index):
		rows.append("%d/%s" % [int(s.get("hex", -1)), var_to_str(s["pos"])])
	out["outposts"] = "%d:%s" % [rows.size(), "\n".join(rows).sha256_text().left(16)]
	var crew: SphereCrew = SphereCrew.active
	if crew != null and crew.hub_cell >= 0:
		var reg: PackedInt32Array = eg.frame_cells
		var r := RandomNumberGenerator.new()
		r.seed = 91
		rows = []
		var found: int = 0
		for i: int in 200:
			var to: int = reg[r.randi() % reg.size()]
			var from: int = crew.hub_cell if i % 2 == 0 else reg[r.randi() % reg.size()]
			var path: PackedInt32Array = crew.route(from, to, "clean" if i % 4 < 2 else "haul")
			if path.size() > 0:
				found += 1
			rows.append("%d>%d:%s" % [from, to, str(path)])
		out["routes"] = "%d of 200:%s" % [found, "\n".join(rows).sha256_text().left(16)]
	return out
