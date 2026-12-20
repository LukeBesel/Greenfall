extends RefCounted
## O167 driver (loaded by tools/opus/o167/probe.gd after the real boot).
## For border pairs (A, B) of ordinary dirty land cells 100-400 m from the start pad:
##   1. the live field makes A and B (as walking up to them does);
##   2. A changes through a production path while B is left alone:
##        lumi_edge  SphereField.remove_piece on A's pieces nearest B (Lumi working the shared edge)
##                   until 40% of A's volume is gone
##        crew       SphereField.reduce_to(A, 0.6) (robots, the unloaded catch-up's live write)
##        mixed      lumi_edge to 20%, then reduce_to(A, 0.5)
##      then OrbitPlanet.write_cell(A) (the saved fraction, SphereCells.junk);
##   3. revisit: a fresh SphereField on the same globe (the live callables and masks, as a Continue
##      or a return flight rebuilds it from the saved fractions) makes A and B again.
## Compared: A's surviving pieces (model + place, 1 cm) before vs after; pieces back on A's edge
## half facing B that Lumi had cleared; ledger fraction; ownership (a piece of A whose place lies
## in another cell, and the reverse for B); B unchanged.

var g: Node
var so: Node
var f: Object


func _init(p_g: Node, p_so: Node) -> void:
	g = p_g
	so = p_so
	f = g.get("field")


func run(_tree: SceneTree) -> int:
	var grid: Object = g.get("grid")
	var cells: Object = g.get("cells")
	var c0: int = int(g.call("start_cell"))
	var ctr0: Vector3 = grid.get("centers")[c0]
	var rm: float = float(grid.get("radius_m"))
	var ring: PackedInt32Array = grid.call("cells_within", ctr0, 400.0, c0)
	var want: int = int(_arg_f("o167-pairs", 60.0))
	var pairs: Array = []
	var used: Dictionary = {}
	var hh: PackedByteArray = f.get("hex_hub")
	var rng := RandomNumberGenerator.new()
	rng.seed = 167
	var cand: Array = Array(ring)
	cand.sort()
	for i: int in range(cand.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t: int = cand[i]
		cand[i] = cand[j]
		cand[j] = t
	for a: int in cand:
		if pairs.size() >= want:
			break
		var da: float = (grid.get("centers")[a] as Vector3).distance_to(ctr0) * rm
		if da < 100.0 or used.has(a) or not _ok(a, hh, cells):
			continue
		for b: int in grid.call("neighbors", a):
			if used.has(b) or not _ok(b, hh, cells):
				continue
			pairs.append([a, b, ["lumi_edge", "crew", "mixed"][pairs.size() % 3]])
			used[a] = true
			used[b] = true
			break
	print("[o167] %d border pairs (A changed, B untouched), 100-400 m from the pad" % pairs.size())
	var before: Dictionary = {}
	for pr: Array in pairs:
		f.call("materialize", pr[0])
		f.call("materialize", pr[1])
	for pr: Array in pairs:
		var a: int = pr[0]
		var b: int = pr[1]
		var removed_edge: int = _mutate(a, b, str(pr[2]))
		g.call("write_cell", a)
		before[a] = {"ids": _ids(f, a), "edge": _edge_alive(f, a, b), "left": 1.0 - float(f.call("removed_fraction", a)), "removed_edge": removed_edge}
		before[b] = {"ids": _ids(f, b)}
	# revisit
	var f2: Object = _new_field()
	# the field's own save record (GameState.orbit field part) carried over, as a Continue does
	var saved: Dictionary = JSON.parse_string(JSON.stringify(f.call("to_dict")))
	f2.call("apply_dict", saved)
	print("[o167]   field save record keys: %s" % str(saved.keys()))
	for pr: Array in pairs:
		f2.call("materialize", pr[0])
		f2.call("materialize", pr[1])
	var stats: Dictionary = {}
	var fails: int = 0
	var own_bad: int = 0
	var b_changed: int = 0
	var ledger_bad: int = 0
	for pr: Array in pairs:
		var a: int = pr[0]
		var b: int = pr[1]
		var mode: String = pr[2]
		var s1: Array = before[a]["ids"]
		var s2: Array = _ids(f2, a)
		var keep: int = 0
		var set2: Dictionary = {}
		for x: String in s2:
			set2[x] = true
		for x: String in s1:
			if set2.has(x):
				keep += 1
		var edge2: int = _edge_alive(f2, a, b)
		var left2: float = float((f2.get("hex_left") as PackedFloat32Array)[a]) / maxf(0.0001, float((f2.get("hex_total") as PackedFloat32Array)[a]))
		if absf(left2 - float(before[a]["left"])) > 0.02:
			ledger_bad += 1
		own_bad += _foreign(f2, a, grid) + _foreign(f2, b, grid)
		if _ids(f2, b) != before[b]["ids"]:
			b_changed += 1
		var st: Dictionary = stats.get(mode, {"pairs": 0, "s1": 0, "s2": 0, "keep": 0, "edge1": 0, "edge2": 0, "cleared_edge": 0})
		st["pairs"] += 1
		st["s1"] += s1.size()
		st["s2"] += s2.size()
		st["keep"] += keep
		st["edge1"] += int(before[a]["edge"])
		st["edge2"] += edge2
		st["cleared_edge"] += int(before[a]["removed_edge"])
		stats[mode] = st
	for mode: String in stats:
		var st: Dictionary = stats[mode]
		print("[o167]   %s: %d pairs; A survivors before %d, after revisit %d, same piece (model+place) %d (%.1f%%); pieces on A's half facing B: before %d, after %d (Lumi had cleared %d there)" % [mode, st["pairs"], st["s1"], st["s2"], st["keep"], 100.0 * float(st["keep"]) / maxf(1.0, float(st["s1"])), st["edge1"], st["edge2"], st["cleared_edge"]])
		if int(st["keep"]) < int(st["s1"]):
			fails += int(st["s1"]) - int(st["keep"])
	print("[o167]   ledger fraction off by > 2%%: %d; pieces laid in another cell (A or B): %d; untouched B changed: %d" % [ledger_bad, own_bad, b_changed])
	fails += ledger_bad + own_bad + b_changed
	return fails


func _ok(c: int, hh: PackedByteArray, cells: Object) -> bool:
	return hh[c] == 0 and not bool(f.call("is_water", c)) and bool(cells.call("is_dirty", c)) \
		and not (f.get("small_only") as Dictionary).has(c) and float((cells.get("junk") as PackedFloat32Array)[c]) > 0.99


## Pieces of A whose place is nearer B's centre than the mid-line (A's half facing B).
func _edge_alive(ff: Object, a: int, b: int) -> int:
	var grid: Object = g.get("grid")
	var ca: Vector3 = grid.get("centers")[a]
	var cb: Vector3 = grid.get("centers")[b]
	var n: int = 0
	for pid: int in ff.call("pieces_in", a):
		if (ff.get("piece_alive") as PackedByteArray)[pid] == 1:
			var d: Vector3 = (ff.get("piece_pos") as PackedVector3Array)[pid].normalized()
			if (d - ca).dot(cb - ca) > 0.0:
				n += 1
	return n


func _mutate(a: int, b: int, mode: String) -> int:
	var grid: Object = g.get("grid")
	var ca: Vector3 = grid.get("centers")[a]
	var cb: Vector3 = grid.get("centers")[b]
	var removed_edge: int = 0
	if mode == "lumi_edge" or mode == "mixed":
		var target: float = 0.4 if mode == "lumi_edge" else 0.2
		var pids: Array = Array(f.call("pieces_in", a))
		pids.sort_custom(func(p: int, q: int) -> bool:
			return ((f.get("piece_pos") as PackedVector3Array)[p].normalized() - ca).dot(cb - ca) > ((f.get("piece_pos") as PackedVector3Array)[q].normalized() - ca).dot(cb - ca))
		for pid: int in pids:
			if float(f.call("removed_fraction", a)) >= target:
				break
			if (f.get("piece_alive") as PackedByteArray)[pid] == 1:
				if ((f.get("piece_pos") as PackedVector3Array)[pid].normalized() - ca).dot(cb - ca) > 0.0:
					removed_edge += 1
				f.call("remove_piece", pid)
	if mode == "crew" or mode == "mixed":
		f.call("reduce_to", a, 0.6 if mode == "crew" else 0.5)
	return removed_edge


func _ids(ff: Object, c: int) -> Array:
	var out: Array = []
	for pid: int in ff.call("pieces_in", c):
		if (ff.get("piece_alive") as PackedByteArray)[pid] == 1:
			# place on the ground (5 cm, height left out: heaps shrink with the cell's fraction)
			var p: Vector3 = (ff.get("piece_pos") as PackedVector3Array)[pid].normalized() * float(g.get("grid").get("radius_m"))
			out.append("%s|%d,%d,%d" % [(ff.get("piece_model") as Array)[pid], roundi(p.x * 20), roundi(p.y * 20), roundi(p.z * 20)])
	out.sort()
	return out


func _foreign(ff: Object, c: int, grid: Object) -> int:
	var n: int = 0
	for pid: int in ff.call("pieces_in", c):
		if (ff.get("piece_alive") as PackedByteArray)[pid] == 1:
			var p: Vector3 = (ff.get("piece_pos") as PackedVector3Array)[pid]
			if int(grid.call("cell_at_exact", p.normalized())) != c:
				n += 1
	return n


func _new_field() -> Object:
	var sf: GDScript = load("res://planet/orbit/sphere_field.gd")
	var f2: Object = sf.new(g.get("grid"), g.get("terrain"), g.get("cells"), int(f.get("seed_value")))
	for k: String in ["density", "biome", "biome_set", "landmark_defs", "parts_def", "keep_out", "part_avoid", "pile_block", "pile_clear", "before_lay", "locked_biomes", "hex_hub", "hex_water", "small_only", "leftover_from"]:
		var v: Variant = f.get(k)
		f2.set(k, v.duplicate() if (v is Dictionary or v is Array or v is PackedByteArray) else v)
	return f2


static func _arg_f(k: String, dv: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.split("=")[1])
	return dv
