extends RefCounted
## O166 driver (loaded by tools/opus/o166/probe.gd after the real boot). Lays the same cells into
## fresh production SphereFields built on the live globe (grid, terrain, cells) with the live
## field's masks, junk set and callables (keep-out, part_avoid, pile_block, pile_clear, before_lay,
## small_only), in several load orders, then runs the start area's own tidy pass
## (SphereField.relocate_blocked with the live StartJunkTidy's HexLeftovers.covered) in the same
## order, and compares identities per cell slot:
##   piece: model, place (1 cm), size class, volume (1e-4), alive, embed
##   ledger: hex_left, hex_total, clean
##   Parts: save key (cell * 4 + k) and place; wreck landmarks per cell
## The live field (laid in the game's own streaming order) is compared too, for cells it made.

var g: Node
var so: Node
var f: Object
var R: float = 300.0


func _init(p_g: Node, p_so: Node) -> void:
	g = p_g
	so = p_so
	f = g.get("field")
	R = _arg_f("o166-r", 300.0)


func run(tree: SceneTree) -> int:
	var fails: int = 0
	var grid: Object = g.get("grid")
	var sites: Array = g.get("sites")
	var regions: Array = [["start", int(sites[0]["cell"])]]
	if _has("o166-far") and sites.size() > 3:
		regions.append(["site3", int(sites[3]["cell"])])
	var tidy: Node = so.get_node_or_null("StartJunkTidy")
	var hidden: Callable = Callable()
	var hlo: Object = tidy.get("hl") if tidy else null
	if hlo == null:  # the tidy's own HexLeftovers (same constructor) when the node holds none
		hlo = load("res://planet/orbit/hex_leftovers.gd").call("for_world", so.get("w"))
	if hlo != null and hlo.get("space") != null:
		hidden = Callable(hlo, "covered")
	for reg: Array in regions:
		var c0: int = int(reg[1])
		var cs: PackedInt32Array = grid.call("cells_within", grid.get("centers")[c0], R, c0)
		var base: Array = Array(cs)
		base.sort()
		var orders: Dictionary = {}
		orders["ascending"] = base.duplicate()
		var rev: Array = base.duplicate()
		rev.reverse()
		orders["descending"] = rev
		var near: Array = base.duplicate()
		var ctr: Vector3 = grid.get("centers")[c0]
		near.sort_custom(func(a: int, b: int) -> bool: return (grid.get("centers")[a] as Vector3).distance_to(ctr) < (grid.get("centers")[b] as Vector3).distance_to(ctr))
		orders["inside_out"] = near.duplicate()
		var far: Array = near.duplicate()
		far.reverse()
		orders["outside_in"] = far
		for s: int in 3:
			var sh: Array = base.duplicate()
			var rng := RandomNumberGenerator.new()
			rng.seed = 166000 + s
			for i: int in range(sh.size() - 1, 0, -1):
				var j: int = rng.randi_range(0, i)
				var t: int = sh[i]
				sh[i] = sh[j]
				sh[j] = t
			orders["shuffle%d" % s] = sh
		var hide: float = _arg_f("o166-hide", 0.0)
		if hide > 0.0:  # a stand-in collider mask: a fixed share of 3 m squares, by place alone
			hidden = func(p: Vector3) -> bool:
				var q: Vector3i = Vector3i((p / 3.0).floor())
				return float(absi(hash([q.x, q.y, q.z, 166])) % 1000) < hide * 1000.0
		print("[o166] region %s: centre cell %d, %d cells within %.0f m, %d orders, tidy hidden=%s" % [reg[0], c0, base.size(), R, orders.size(), hidden.is_valid()])
		var ref: Dictionary = {}
		var ref_name: String = ""
		for nm: String in orders:
			var sig: Dictionary = _lay(orders[nm], hidden)
			if ref.is_empty():
				ref = sig
				ref_name = nm
				print("[o166]   %s: %d pieces, %d parts, %d wrecks, %d dropped by the tidy, %d moved" % [nm, sig["n_pieces"], sig["n_parts"], sig["n_lm"], sig["dropped"], sig["moved"]])
				continue
			fails += _compare(ref_name, ref, nm, sig)
		# The live field: the game's own streaming order, for cells it made.
		fails += _compare_live(ref_name, ref, base)
	return fails


func _new_field() -> Object:
	var sf: GDScript = load("res://planet/orbit/sphere_field.gd")
	var f2: Object = sf.new(g.get("grid"), g.get("terrain"), g.get("cells"), int(f.get("seed_value")))
	for k: String in ["density", "biome", "biome_set", "landmark_defs", "parts_def", "keep_out", "part_avoid", "pile_block", "pile_clear", "before_lay", "locked_biomes", "hex_hub", "hex_water", "small_only", "leftover_from"]:
		var v: Variant = f.get(k)
		f2.set(k, v.duplicate() if (v is Dictionary or v is Array or v is PackedByteArray) else v)
	if "lift1_only" in f:
		f2.set("lift1_only", (f.get("lift1_only") as Dictionary).duplicate())
	return f2


func _lay(order: Array, hidden: Callable) -> Dictionary:
	var f2: Object = _new_field()
	for c: int in order:
		f2.call("materialize", c)
	var dropped: int = 0
	var moved: int = 0
	var cov: Dictionary = (f.get("small_only") as Dictionary)
	var every: bool = _arg_f("o166-hide", 0.0) > 0.0  # the late keep-out sweep (OrbitSites) reaches every cell
	for c: int in order:  # the start area's tidy, in the same order (StartJunkTidy.tidy_cell)
		if every or cov.has(c):
			var r: Array = f2.call("relocate_blocked", c, hidden)
			moved += (r[0] as PackedInt32Array).size()
			dropped += (r[1] as PackedInt32Array).size()
	var sig: Dictionary = _sig(f2, order)
	sig["dropped"] = dropped
	sig["moved"] = moved
	return sig


## cell -> {"p": [piece strings by slot], "ledger": str, "parts": [str], "lm": str}
func _sig(ff: Object, cells: Array) -> Dictionary:
	var out: Dictionary = {"cells": {}, "n_pieces": 0, "n_parts": 0, "n_lm": 0}
	var pos: PackedVector3Array = ff.get("piece_pos")
	var model: Array = ff.get("piece_model")
	var size: PackedByteArray = ff.get("piece_size")
	var vol: PackedFloat32Array = ff.get("piece_vol")
	var alive: PackedByteArray = ff.get("piece_alive")
	var embed: PackedFloat32Array = ff.get("piece_embed")
	var cl: Dictionary = ff.get("_cell_landmark")
	var lms: Array = ff.get("landmarks")
	var cparts: Dictionary = ff.get("_cell_parts")
	var pkey: PackedInt32Array = ff.get("_part_key")
	var ppos: PackedVector3Array = ff.get("part_pos")
	for c: int in cells:
		if (ff.get("materialized") as PackedByteArray)[c] == 0:
			continue
		var ps: Array = []
		for pid: int in ff.call("pieces_in", c):
			ps.append("%s|%s|%d|%.4f|%d|%.2f" % [model[pid], _q(pos[pid]), size[pid], vol[pid], alive[pid], embed[pid]])
		out["n_pieces"] += ps.size()
		var parts: Array = []
		for i: int in cparts.get(c, PackedInt32Array()):
			parts.append("%d@%s" % [pkey[i], _q(ppos[i])])
		out["n_parts"] += parts.size()
		var lm: String = ""
		if cl.has(c):
			var d: Dictionary = lms[cl[c]]
			lm = "%s@%s" % [d["model"], _q(d["pos"])]
			out["n_lm"] += 1
		var hl: float = (ff.get("hex_left") as PackedFloat32Array)[c] if ff.get("hex_left") is PackedFloat32Array else float(ff.get("hex_left")[c])
		var ht: float = (ff.get("hex_total") as PackedFloat32Array)[c] if ff.get("hex_total") is PackedFloat32Array else float(ff.get("hex_total")[c])
		out["cells"][c] = {"p": ps, "ledger": "%.4f/%.4f/%d" % [hl, ht, int(bool(ff.call("is_clean", c)))], "parts": parts, "lm": lm}
	return out


static func _q(v: Vector3) -> String:
	return "%d,%d,%d" % [roundi(v.x * 100.0), roundi(v.y * 100.0), roundi(v.z * 100.0)]


func _compare(an: String, a: Dictionary, bn: String, b: Dictionary) -> int:
	var cells_diff: int = 0
	var slots_diff: int = 0
	var model_only: int = 0
	var place_diff: int = 0
	var count_diff: int = 0
	var ledger_diff: int = 0
	var parts_diff: int = 0
	var lm_diff: int = 0
	var examples: Array = []
	var small_only: Dictionary = f.get("small_only")
	var in_start: int = 0
	for c: int in a["cells"]:
		var x: Dictionary = a["cells"][c]
		var y: Dictionary = b["cells"].get(c, {})
		if y.is_empty():
			cells_diff += 1
			continue
		var bad: bool = false
		if (x["p"] as Array).size() != (y["p"] as Array).size():
			count_diff += 1
			bad = true
		for k: int in mini((x["p"] as Array).size(), (y["p"] as Array).size()):
			if x["p"][k] != y["p"][k]:
				slots_diff += 1
				bad = true
				var px: PackedStringArray = str(x["p"][k]).split("|")
				var py: PackedStringArray = str(y["p"][k]).split("|")
				if px[0] != py[0]:
					model_only += 1
				if px[1] != py[1]:
					place_diff += 1
				if examples.size() < 6:
					examples.append("cell %d slot %d%s: %s vs %s" % [c, k, " (small_only)" if small_only.has(c) else "", x["p"][k], y["p"][k]])
		if x["ledger"] != y["ledger"]:
			ledger_diff += 1
			bad = true
			if examples.size() < 10:
				examples.append("cell %d ledger %s vs %s" % [c, x["ledger"], y["ledger"]])
		if x["parts"] != y["parts"]:
			parts_diff += 1
			bad = true
		if x["lm"] != y["lm"]:
			lm_diff += 1
			bad = true
		if bad:
			cells_diff += 1
			if small_only.has(c):
				in_start += 1
	print("[o166]   %s vs %s: cells differing %d (%d in the small_only start area), piece slots differing %d (model %d, place %d), piece counts %d, ledgers %d, Parts %d, wrecks %d; %s: %d pieces, %d dropped, %d moved" % [an, bn, cells_diff, in_start, slots_diff, model_only, place_diff, count_diff, ledger_diff, parts_diff, lm_diff, bn, b["n_pieces"], b["dropped"], b["moved"]])
	for e: String in examples:
		print("[o166]     %s" % e)
	return cells_diff


func _compare_live(an: String, a: Dictionary, cells: Array) -> int:
	var live: Dictionary = _sig(f, cells)
	live["dropped"] = -1
	live["moved"] = -1
	# only cells the live game made, untouched by play (fresh boot: nobody cleaned yet)
	var sub: Dictionary = {"cells": {}}
	for c: int in live["cells"]:
		sub["cells"][c] = a["cells"].get(c, {})
	print("[o166]   live field made %d of %d cells (streaming order)" % [(live["cells"] as Dictionary).size(), cells.size()])
	live["n_pieces"] = 0
	return _compare(an + "(fresh)", sub, "live", live)


static func _has(k: String) -> bool:
	for a: String in OS.get_cmdline_user_args():
		if a == "--" + k or a.begins_with("--" + k + "="):
			return true
	return false


static func _arg_f(k: String, dv: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.split("=")[1])
	return dv
