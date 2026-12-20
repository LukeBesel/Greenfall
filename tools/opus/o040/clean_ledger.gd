extends RefCounted
## O040 (docs/opus/O040.md): what "this world is fully clean" means, read from the real globe's
## packed arrays with this file's own rules, and compared against a snapshot taken the moment the
## world was finished. Nothing here calls the counter it checks (SiteManager.planet_counts is read
## only to compare against the independent count).

const WATER := 5

var so: Node
var g: OrbitPlanet
var sm: SiteManager
var cells: SphereCells
var field: SphereField
var bad := PackedInt32Array()  # clean cells with live pieces (visible_on_clean), first 64


func _init(p_so: Node) -> void:
	so = p_so
	g = so.get("globe")
	sm = g.site_manager
	cells = g.cells
	field = g.field


static func _dirty(cells_: SphereCells, c: int) -> bool:
	return cells_.junk[c] > SphereCells.CLEAN_LEFT and (cells_.state[c] == 0 or cells_.state[c] == WATER)


## Every dirty cell on the globe (land or lake), by this file's rule.
func dirty_cells() -> PackedInt32Array:
	var out := PackedInt32Array()
	var jk := cells.junk
	var st := cells.state
	for c: int in cells.n:
		if jk[c] > SphereCells.CLEAN_LEFT and (st[c] == 0 or st[c] == WATER):
			out.append(c)
	return out


## (clean, counted) over the union of every hub region (all_regions rule), independent walk.
func own_counts() -> Vector2i:
	var n := 0
	var ok := 0
	var seen: Dictionary = {}
	for i: int in g.sites.size():
		for c: int in g.grid.cells_around(int(g.sites[i]["cell"]), SiteManager.REGION_RINGS):
			if seen.has(c):
				continue
			seen[c] = true
			if cells.state[c] == WATER or (cells.flags[c] & SphereCells.F_HUB) != 0:
				continue
			n += 1
			if not (cells.state[c] == 0 and cells.junk[c] > SphereCells.CLEAN_LEFT):
				ok += 1
	return Vector2i(ok, n)


## Visible junk on clean ground: live pieces of made cells, litter carpets, floaters.
func visible_on_clean() -> Dictionary:
	var pieces := 0
	var piece_cells := 0
	var unflipped := 0
	bad = PackedInt32Array()
	for c: int in cells.n:
		if field.materialized[c] == 0:
			continue
		if _dirty(cells, c):
			continue
		var live := 0
		for pid: int in field.pieces_in(c):
			if field.piece_alive[pid] == 1:
				live += 1
		if live > 0:
			pieces += live
			piece_cells += 1
			if bad.size() < 64:
				bad.append(c)
		if field.hex_clean[c] == 0:
			unflipped += 1
	var litter_cells := 0
	var lit: Variant = so.w.get("litter")
	if lit != null and is_instance_valid(lit):
		var lc: Variant = (lit as Object).get("_cell")
		if lc is Dictionary:
			for c: Variant in lc:
				if not _dirty(cells, int(c)):
					litter_cells += 1
	return {"pieces": pieces, "piece_cells": piece_cells, "unflipped": unflipped, "litter_cells": litter_cells}


func materialized_count() -> int:
	var n := 0
	for c: int in cells.n:
		n += field.materialized[c]
	return n


## The progress and reward ledger a finished world must keep.
static func rewards() -> Dictionary:
	var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
	return {
		"stored0": Homeward.stored_pct(0),
		"restored0": Homeward.restored(0),
		"relics": Homeward.relics().duplicate(),
		"picks": Homeward.picks(),
		"techs": Homeward.techs().duplicate(),
		"beats": (Homeward.state().get("beats", []) as Array).duplicate(),
		"hexes_paid": paid.size(),
		"hexes_cleaned": float(GameState.stats.get("hexes_cleaned", 0.0)),
		"planets_restored": float(GameState.stats.get("planets_restored", 0.0)),
		"cubes": GameState.get_currency("cubes").to_float(),
		"parts": GameState.get_currency("parts").to_float(),
	}


func snapshot() -> Dictionary:
	var pc: Vector2i = sm.planet_counts()
	var own := own_counts()
	var d := dirty_cells()
	return {
		"planet": str(g.get("planet_id")),
		"pc": [pc.x, pc.y],
		"own": [own.x, own.y],
		"fraction": sm.planet_fraction(),
		"hud": Homeward.hud_fraction(false),
		"world_counts": [cells.world_counts.x, cells.world_counts.y],
		"clean_fraction": cells.clean_fraction(),
		"dirty": Array(d),
		"cleaned_count": field.cleaned_count,
		"built": Array(sm.built),
		"rewards": rewards(),
	}


## Compares now against the finish snapshot `ref`. Returns failure strings.
func compare(ref: Dictionary, tag: String, allow_cubes_up: bool = true) -> Array[String]:
	var f: Array[String] = []
	var now := snapshot()
	var vis := visible_on_clean()
	var ref_dirty: Dictionary = {}
	for c: Variant in ref.get("dirty", []):
		ref_dirty[int(c)] = true
	var back := PackedInt32Array()
	for c: Variant in now["dirty"]:
		if not ref_dirty.has(int(c)):
			back.append(int(c))
	if not back.is_empty():
		f.append("%s: %d cells dirty again (first %s; junk %.3f state %d flags %d)" % [tag, back.size(), str(Array(back.slice(0, 8))),
			cells.junk[back[0]], cells.state[back[0]], cells.flags[back[0]]])
	var pc: Array = now["pc"]
	var own: Array = now["own"]
	if int(pc[0]) != int(pc[1]):
		f.append("%s: planet_counts %d/%d (not 100%%)" % [tag, pc[0], pc[1]])
	if int(own[0]) != int(own[1]) or int(own[1]) != int(pc[1]):
		f.append("%s: independent count %d/%d vs production %d/%d" % [tag, own[0], own[1], pc[0], pc[1]])
	if float(now["fraction"]) < float(ref["fraction"]) - 1e-9:
		f.append("%s: planet %% dropped %.6f -> %.6f" % [tag, ref["fraction"], now["fraction"]])
	if float(now["hud"]) >= 0.0 and float(now["hud"]) < float(ref["hud"]) - 1e-9:
		f.append("%s: HUD %% dropped %.6f -> %.6f" % [tag, ref["hud"], now["hud"]])
	if int(vis["pieces"]) > 0 or int(vis["litter_cells"]) > 0 or int(vis["unflipped"]) > 0:
		f.append("%s: visible junk on clean ground %s" % [tag, str(vis)])
	var r0: Dictionary = ref["rewards"]
	var r1: Dictionary = now["rewards"]
	if float(r1["stored0"]) < float(r0["stored0"]):
		f.append("%s: stored Verdance %% dropped %.4f -> %.4f" % [tag, r0["stored0"], r1["stored0"]])
	if bool(r0["restored0"]) and not bool(r1["restored0"]):
		f.append("%s: Verdance no longer restored" % tag)
	if (r1["relics"] as Array).size() != (r0["relics"] as Array).size() or int(r1["picks"]) != int(r0["picks"]):
		f.append("%s: relics/picks changed %s/%d -> %s/%d" % [tag, r0["relics"], r0["picks"], r1["relics"], r1["picks"]])
	for b: Variant in r0["beats"]:
		if not (b in (r1["beats"] as Array)):
			f.append("%s: story beat lost: %s" % [tag, b])
	if int(r1["hexes_paid"]) != int(r0["hexes_paid"]) or float(r1["hexes_cleaned"]) != float(r0["hexes_cleaned"]):
		f.append("%s: hex rewards changed paid %d -> %d, hexes_cleaned %.0f -> %.0f" % [tag, r0["hexes_paid"], r1["hexes_paid"], r0["hexes_cleaned"], r1["hexes_cleaned"]])
	if not allow_cubes_up and float(r1["cubes"]) > float(r0["cubes"]) + 0.5:
		f.append("%s: cubes rose %.1f -> %.1f with nothing to clean" % [tag, r0["cubes"], r1["cubes"]])
	print("[o040] %s pc=%d/%d own=%d/%d frac=%.6f hud=%.6f dirty=%d made=%d vis=%s stored=%.4f restored=%s beats=%d paid=%d cubes=%.1f -> %s" % [
		tag, pc[0], pc[1], own[0], own[1], now["fraction"], now["hud"], (now["dirty"] as Array).size(), materialized_count(), str(vis),
		r1["stored0"], str(r1["restored0"]), (r1["beats"] as Array).size(), r1["hexes_paid"], r1["cubes"], "ok" if f.is_empty() else "FAIL"])
	for s: String in f:
		print("[o040] FAIL " + s)
	return f
