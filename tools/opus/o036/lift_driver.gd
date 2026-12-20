extends RefCounted
## O036 driver (loaded by tools/opus/o036/probe.gd after the real boot). Read-only on the live
## world apart from materializing the cells round the start pad, as walking there would.
##
## Live part: every alive field piece within R m (start pad's local x/z, as StartArea measures)
## is checked against the scoop's own rules (SphereField.find_scoop_target_sized): size class vs
## Lift, locked cell, 2.5 m vertical window, and a free standing spot for Lumi (no static solid,
## not the yard keep-out, not open water) within scoop reach. Per counted cell: Pace.hex_clearable
## at Lift 0/I/II. Also junk landmarks (wrecks) and the start site's lot junk props within R.
## Sweep part: alternate field seeds (and a heavy junk mix) laid with the live callables.

const SCOOP_UP: float = 2.5  # SphereField.find_scoop_target_sized: |d.dot(u)| > 2.5 skips the piece
const STAND_R: float = 1.3   # a standing spot this far from the piece (scoop reach ~1.4-2.4 m)

var g: Node
var so: Node
var f: Object
var R: float = 80.0
var inv: Transform3D
var pad: Vector3


func _init(p_g: Node, p_so: Node) -> void:
	g = p_g
	so = p_so
	f = g.get("field")
	R = _arg_f("o036-r", 80.0)
	inv = ((g.get("sites") as Array)[0]["transform"] as Transform3D).affine_inverse()
	pad = ((g.get("sites") as Array)[0]["transform"] as Transform3D).origin


func run(tree: SceneTree) -> int:
	var fails: int = 0
	var c0: int = int(g.call("start_cell"))
	var grid: Object = g.get("grid")
	var hs: float = float(f.get("hex_size"))
	var cand: PackedInt32Array = grid.call("cells_within", grid.get("centers")[c0], R + hs * 2.5, c0)
	for c: int in cand:
		f.call("materialize", c)
	for k: int in 30:
		await tree.physics_frame
	var so_r: float = float(load("res://planet/sites/start_area.gd").call("radius_m"))
	print("[o036] start cell %d, pad %s, R=%.0f m, small_only radius %.0f m (cell centre), station radius %.0f m, %d cells in reach" % [c0, pad, R, so_r, float(load("res://planet/sites/start_area.gd").call("station_radius_m")), cand.size()])
	fails += await _live(tree, cand)
	fails += _sweep()
	fails += _scoop_pass(tree, cand, 1)  # last: it takes the live junk
	return fails


# --- live world ---------------------------------------------------------------------------

func _local_d(p: Vector3) -> float:
	var lp: Vector3 = inv * p
	return Vector2(lp.x, lp.z).length()


func _live(tree: SceneTree, cand: PackedInt32Array) -> int:
	var fails: int = 0
	var small_only: Dictionary = f.get("small_only")
	var locked: Dictionary = f.get("locked")
	var alive: PackedByteArray = f.get("piece_alive")
	var psz: PackedByteArray = f.get("piece_size")
	var ppos: PackedVector3Array = f.get("piece_pos")
	var pmodel: Array = f.get("piece_model")
	var pmvol: PackedFloat32Array = f.get("piece_model_vol")
	var terrain: Object = g.get("terrain")
	var space: PhysicsDirectSpaceState3D = tree.root.find_world_3d().direct_space_state
	var n_all: int = 0
	var by_size: Array = [0, 0, 0]
	var heavy_l1: Array = []    # size > Lift I
	var locked_p: int = 0
	var high: Array = []
	var nostand: Array = []
	var in_ring: Array = [0, 0, 0]  # pieces by size beyond the small_only cells
	for c: int in cand:
		for pid: int in f.call("pieces_in", c):
			if alive[pid] == 0:
				continue
			var p: Vector3 = ppos[pid]
			var d: float = _local_d(p)
			if d > R:
				continue
			n_all += 1
			var sz: int = int(psz[pid])
			by_size[sz] += 1
			if not small_only.has(c):
				in_ring[sz] += 1
			var why: String = "%s vol %.2f d=%.1fm cell %d%s" % [pmodel[pid], pmvol[pid], d, c, "" if small_only.has(c) else " (not small_only)"]
			if sz > 1:
				heavy_l1.append(why)
			if locked.has(c):
				locked_p += 1
			var up: Vector3 = p.normalized()
			var gnd: Vector3 = terrain.call("ground", up)
			var h: float = p.length() - gnd.length()
			if absf(h) > SCOOP_UP - 0.6:
				high.append("%s h=%.2f" % [why, h])
			if not _stand_spot(space, p, up, terrain):
				nostand.append(why)
	print("[o036] live: %d pieces within %.0f m: small %d, medium %d, large %d; beyond small_only cells: small %d, medium %d, large %d" % [n_all, R, by_size[0], by_size[1], by_size[2], in_ring[0], in_ring[1], in_ring[2]])
	print("[o036] live: too heavy for Lift I: %d" % heavy_l1.size())
	for s: String in heavy_l1.slice(0, 40):
		print("[o036]   heavy %s" % s)
	print("[o036] live: in locked cells: %d; off the 2.5 m scoop window (|h| > 1.9 m): %d; no free standing spot within %.1f m: %d" % [locked_p, high.size(), STAND_R, nostand.size()])
	for s: String in high.slice(0, 20):
		print("[o036]   high %s" % s)
	for s: String in nostand.slice(0, 30):
		print("[o036]   nostand %s" % s)
	fails += heavy_l1.size() + locked_p + high.size() + nostand.size()
	# Per counted cell: can it be cleaned (95% rule) at each Lift?
	var pace: GDScript = load("res://core/pace.gd")
	var grid: Object = g.get("grid")
	var hh: PackedByteArray = f.get("hex_hub")
	var cl: Array = [0, 0, 0]
	var counted: int = 0
	var bad1: Array = []
	for c: int in cand:
		if hh[c] != 0 or bool(f.call("is_water", c)) or bool(f.call("is_clean", c)):
			continue
		if _local_d(grid.get("centers")[c] * float(grid.get("radius_m"))) > R:
			continue
		counted += 1
		for lv: int in 3:
			if bool(pace.call("hex_clearable", f, c, lv)):
				cl[lv] += 1
			elif lv == 1:
				bad1.append(c)
	print("[o036] live: %d dirty land cells (centre within %.0f m): clearable at Lift 0 %d, Lift I %d, Lift II %d; not at Lift I: %s" % [counted, R, cl[0], cl[1], cl[2], str(bad1)])
	fails += bad1.size()
	# Water cells in reach (Lumi needs a Skimmer or shore reach there) and wreck landmarks.
	var water: int = 0
	for c: int in cand:
		if bool(f.call("is_water", c)) and not bool(f.call("is_clean", c)) and _local_d(grid.get("centers")[c] * float(grid.get("radius_m"))) <= R:
			water += 1
	var lms: Array = []
	for lm: Dictionary in f.get("landmarks"):
		if lm.get("gone", false):
			continue
		var d2: float = _local_d(lm["pos"])
		if d2 <= R:
			lms.append("%s d=%.1fm" % [lm.get("model", "?"), d2])
	print("[o036] live: dirty water cells within %.0f m: %d; junk landmarks within %.0f m: %d %s" % [R, water, R, lms.size(), str(lms)])
	fails += lms.size()
	var sa: GDScript = load("res://planet/sites/start_area.gd")
	var big: PackedStringArray = sa.call("big_things", g, null)
	print("[o036] live: StartArea.big_things (its own %.0f m rule, no props): %d" % [float(sa.call("radius_m")), big.size()])
	for s: String in big:
		print("[o036]   big %s" % s)
	return fails


## A spot Lumi can stand on within STAND_R of the piece: no static solid in a 0.45 m ball at body
## height (junk pieces have no colliders of their own), outside the yard keep-out, on land.
func _stand_spot(space: PhysicsDirectSpaceState3D, p: Vector3, up: Vector3, terrain: Object) -> bool:
	var fr: Basis = load("res://planet/sphere/sphere_grid.gd").call("frame", up)
	var ko: Callable = f.get("keep_out")
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	q.shape = ball
	q.collide_with_areas = false
	for k: int in 12:
		var a: float = TAU * k / 12.0
		var dir: Vector3 = (p + (fr.x * cos(a) + fr.z * sin(a)) * STAND_R).normalized()
		var gp: Vector3 = terrain.call("ground", dir)
		if ko.is_valid() and bool(ko.call(gp.normalized())):
			continue
		var h: int = int(f.call("hex_at", gp))
		if h >= 0 and bool(f.call("is_water", h)):
			continue
		q.transform = Transform3D(Basis(), gp + dir * 0.7)
		if space.intersect_shape(q, 1).is_empty():
			return true
	return false


# --- scoop pass: Lumi's own target search at Lift I, from a free standing spot -------------

## For every alive piece round the pad (all cells in reach), stand on the piece's free spot facing
## it and ask the production search (Pace.find_scoop_target with Lumi's own reach, width and lift
## class) for a target; take what it returns through SphereField.remove_piece (the sweep at 95%
## included), until a round takes nothing. Then: pieces left within R and cells there not clean.
func _scoop_pass(tree: SceneTree, cand: PackedInt32Array, lift: int) -> int:
	var was: Dictionary = GameState.upgrades.duplicate()
	GameState.upgrades["lift_strength"] = lift
	var pace: GDScript = load("res://core/pace.gd")
	var lc: int = int(pace.call("lift_class"))
	var reach: float = Economy.stat("scoop_reach")
	var width: float = Economy.stat("scoop_width")
	var terrain: Object = g.get("terrain")
	var space: PhysicsDirectSpaceState3D = tree.root.find_world_3d().direct_space_state
	var alive: PackedByteArray = f.get("piece_alive")
	var taken: int = 0
	var rounds: int = 0
	var progress: bool = true
	while progress and rounds < 40:
		progress = false
		rounds += 1
		for c: int in cand:
			for pid: int in f.call("pieces_in", c):
				alive = f.get("piece_alive")
				if alive[pid] == 0:
					continue
				var p: Vector3 = (f.get("piece_pos") as PackedVector3Array)[pid]
				var up: Vector3 = p.normalized()
				var st: Vector3 = _stand_point(space, p, up, terrain)
				if st == Vector3.ZERO:
					continue
				var fwd: Vector3 = (p - st)
				fwd = (fwd - up * fwd.dot(up)).normalized()
				var origin: Vector3 = st + up * 0.2 + fwd * 0.25  # Patch.scoop_origin
				var got: int = int(pace.call("find_scoop_target", f, origin, fwd, reach, width, lc))
				if got >= 0:
					f.call("remove_piece", got)
					taken += 1
					progress = true
	var left: Array = []
	var ppos: PackedVector3Array = f.get("piece_pos")
	alive = f.get("piece_alive")
	for c: int in cand:
		for pid: int in f.call("pieces_in", c):
			if alive[pid] == 1 and _local_d(ppos[pid]) <= R:
				left.append("%s size %d d=%.1fm cell %d" % [(f.get("piece_model") as Array)[pid], (f.get("piece_size") as PackedByteArray)[pid], _local_d(ppos[pid]), c])
	var grid: Object = g.get("grid")
	var dirty: Array = []
	var hh: PackedByteArray = f.get("hex_hub")
	for c: int in cand:
		if hh[c] == 0 and not bool(f.call("is_water", c)) and not bool(f.call("is_clean", c)) \
				and _local_d(grid.get("centers")[c] * float(grid.get("radius_m"))) <= R:
			dirty.append(c)
	print("[o036] scoop pass at Lift %d (lift_class %d, reach %.2f, width %.2f): %d pieces taken in %d rounds; alive within %.0f m after: %d; land cells (centre within %.0f m) still dirty: %d %s" % [lift, lc, reach, width, taken, rounds, R, left.size(), R, dirty.size(), str(dirty.slice(0, 30))])
	for s2: String in left.slice(0, 20):
		print("[o036]   left %s" % s2)
	GameState.upgrades = was
	return left.size() + dirty.size()


func _stand_point(space: PhysicsDirectSpaceState3D, p: Vector3, up: Vector3, terrain: Object) -> Vector3:
	var fr: Basis = load("res://planet/sphere/sphere_grid.gd").call("frame", up)
	var ko: Callable = f.get("keep_out")
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	q.shape = ball
	for k: int in 12:
		var a: float = TAU * k / 12.0
		var dir: Vector3 = (p + (fr.x * cos(a) + fr.z * sin(a)) * STAND_R).normalized()
		var gp: Vector3 = terrain.call("ground", dir)
		if ko.is_valid() and bool(ko.call(gp.normalized())):
			continue
		var h: int = int(f.call("hex_at", gp))
		if h >= 0 and bool(f.call("is_water", h)):
			continue
		q.transform = Transform3D(Basis(), gp + dir * 0.7)
		if space.intersect_shape(q, 1).is_empty():
			return gp
	return Vector3.ZERO


# --- alternate seeds and heavy mixes --------------------------------------------------------

func _sweep() -> int:
	var n: int = int(_arg_f("o036-seeds", 0.0))
	if n <= 0:
		return 0
	var fix: bool = "lift1_only" in f
	var fails: int = 0
	for mode: String in (["normal", "heavy"] if _has("o036-heavy") else ["normal"]):
		var tot_heavy: int = 0
		var worst: int = 0
		var worst_seed: int = -1
		var tot_bad_cells: int = 0
		var tot_pieces: int = 0
		var min_d: float = INF
		var seeds_bad: int = 0
		for s: int in n:
			var seed: int = 36000 + s
			var r: Dictionary = _lay(seed, mode == "heavy", fix)
			tot_heavy += int(r["heavy"])
			tot_pieces += int(r["pieces"])
			tot_bad_cells += int(r["bad_cells"])
			min_d = minf(min_d, float(r["min_d"]))
			if int(r["heavy"]) > 0 or int(r["bad_cells"]) > 0:
				seeds_bad += 1
			if int(r["heavy"]) > worst:
				worst = int(r["heavy"])
				worst_seed = seed
		print("[o036] sweep %s%s: %d seeds (36000..%d), %d pieces within %.0f m; seeds with a Lift-I-heavy piece or a cell not clearable at Lift I: %d; heavy pieces total %d (worst %d at seed %d, nearest %.1f m); cells not clearable at Lift I: %d" % [mode, " +fix" if fix else "", n, 36000 + n - 1, tot_pieces, R, seeds_bad, tot_heavy, worst, worst_seed, min_d, tot_bad_cells])
		fails += tot_heavy + tot_bad_cells
	return fails


func _lay(seed: int, heavy: bool, _fix: bool) -> Dictionary:
	var grid: Object = g.get("grid")
	var sf: GDScript = load("res://planet/orbit/sphere_field.gd")
	var f2: Object = sf.new(grid, g.get("terrain"), g.get("cells"), seed)
	for k: String in ["density", "biome", "biome_set", "landmark_defs", "parts_def", "keep_out", "part_avoid", "pile_block", "pile_clear", "locked_biomes", "hex_hub", "hex_water"]:
		var v: Variant = f.get(k)
		f2.set(k, v.duplicate() if (v is Dictionary or v is Array or v is PackedByteArray) else v)
	f2.set("small_only", (f.get("small_only") as Dictionary).duplicate())
	var c0: int = int(g.call("start_cell"))
	if "lift1_only" in f:  # the fixed build (O036 diff): its own Lift I ring, as laid by OrbitPlanet
		f2.set("lift1_only", (f.get("lift1_only") as Dictionary).duplicate())
	if heavy:  # every junk type weighted by how many of its models are large; twice the density
		var tw: Array[float] = []
		var sum: float = 0.0
		for id: Variant in Economy.junk_ids:
			var ms: Array = Economy.junk_types[id].get("models", [])
			var big: int = 0
			for m: Variant in ms:
				if float((m as Dictionary).get("vol", 0.5)) >= 1.5:
					big += 1
			var w: float = 0.02 + 10.0 * float(big) / maxf(1.0, float(ms.size()))
			tw.append(w)
			sum += w
		f2.set("_type_w", tw)
		f2.set("_type_wsum", sum)
		f2.set("density", float(f.get("density")) * 2.0)
	var hs: float = float(f2.get("hex_size"))
	var cand: PackedInt32Array = grid.call("cells_within", grid.get("centers")[c0], R + hs * 2.5, c0)
	var out := {"heavy": 0, "pieces": 0, "bad_cells": 0, "min_d": INF}
	var pace: GDScript = load("res://core/pace.gd")
	for c: int in cand:
		f2.call("materialize", c)
	var alive: PackedByteArray = f2.get("piece_alive")
	var psz: PackedByteArray = f2.get("piece_size")
	var ppos: PackedVector3Array = f2.get("piece_pos")
	for c: int in cand:
		for pid: int in f2.call("pieces_in", c):
			if alive[pid] == 0:
				continue
			var d: float = _local_d(ppos[pid])
			if d > R:
				continue
			out["pieces"] += 1
			if int(psz[pid]) > 1:
				out["heavy"] += 1
				out["min_d"] = minf(float(out["min_d"]), d)
		if (f2.get("hex_hub") as PackedByteArray)[c] == 0 and not bool(f2.call("is_water", c)) \
				and _local_d(grid.get("centers")[c] * float(grid.get("radius_m"))) <= R \
				and not bool(pace.call("hex_clearable", f2, c, 1)):
			out["bad_cells"] += 1
	return out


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
