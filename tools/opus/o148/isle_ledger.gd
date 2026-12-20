extends RefCounted
## O148: the planet's last dirty counted cell on an island's edge, through save and Continue.

const WATER := 5

var g: OrbitPlanet
var so: Node
var sm: SiteManager
var cells: SphereCells
var grid: SphereGrid
var field: SphereField
var led: RefCounted


func _init(p_g: OrbitPlanet, p_so: Node) -> void:
	g = p_g
	so = p_so
	sm = g.site_manager
	cells = g.cells
	grid = g.grid
	field = g.field
	led = load("res://tools/opus/o148/count_ledger.gd").new(g, so)


## Counted land cells no land walk from any hub reaches, with a lake neighbour; sorted.
func island_edges() -> Array[int]:
	led.own_counts()
	var reach: Dictionary = led.land_reach()
	var out: Array[int] = []
	for c: int in led.counted:
		if reach.has(c):
			continue
		for nb: int in grid.neighbors(c):
			if cells.state[nb] == WATER:
				out.append(c)
				break
	out.sort()
	return out


func _counted_dirty() -> Array[int]:
	var out: Array[int] = []
	led._union()
	led.own_counts()
	for c: int in led.counted:
		if cells.is_dirty(c):
			out.append(c)
	return out


func _cell_line(tag: String, c: int) -> Dictionary:
	var live := 0
	var vol := 0.0
	if field.materialized[c] == 1:
		for pid: int in field.pieces_in(c):
			if field.piece_alive[pid] == 1:
				live += 1
				vol += field.piece_vol[pid]
	var d := {"cell": c, "junk": snappedf(cells.junk[c], 0.0001), "state": cells.state[c], "mat": field.materialized[c],
		"left": snappedf(field.hex_left[c], 0.001), "total": snappedf(field.hex_total[c], 0.001), "live": live, "vol": snappedf(vol, 0.001),
		"removed": snappedf(field.removed_fraction(c), 0.0001) if field.materialized[c] == 1 else -1.0}
	print("[o148] %s cell %s" % [tag, JSON.stringify(d)])
	return d


func run(tree: SceneTree, phase: String) -> int:
	var fails := 0
	var pid_planet: String = str(g.get("planet_id"))
	if phase == "write":
		var isles := island_edges()
		print("[o148] write %s: island-edge counted cells %d: %s" % [pid_planet, isles.size(), str(isles.slice(0, 12))])
		if isles.is_empty():
			print("[o148] FAIL no island edge on this planet")
			return 1
		var t: int = isles[0]
		var n := 0
		for c: int in led.counted:
			if c != t and cells.is_dirty(c):
				SphereWork.write_cell(cells, field, c, 0.0)
				n += 1
		# The last cell: laid and part taken by hand (a pile with a history, not a fresh cell).
		field.materialize(t)
		var ids: PackedInt32Array = field.pieces_in(t)
		var took := 0
		for k: int in ids.size():
			if k % 3 == 0 and field.piece_alive[ids[k]] == 1:
				field.remove_piece(ids[k])
				took += 1
		g.write_cell(t)
		var left := _counted_dirty()
		var own: Vector2i = led.own_counts()
		print("[o148] write: crews cleaned %d cells, Lumi took %d of %d pieces of cell %d; counted dirty now %s; own %d/%d hud %.6f" % [n, took, ids.size(), t, str(left), own.x, own.y, Homeward.hud_fraction(false)])
		_cell_line("write", t)
		Homeward.store_current(Homeward.hud_fraction(false))
		await tree.create_timer(0.5).timeout
		for k: int in 600:
			if not SaveManager.loading() and not SaveManager.in_flight():
				break
			await tree.process_frame
		print("[o148] save gate: enabled %s dev_dir '%s' loading %s in_flight %s" % [str(SaveManager.enabled), SaveManager.dev_dir, str(SaveManager.loading()), str(SaveManager.in_flight())])
		var ok: bool = SaveManager.save_game()
		print("[o148] write saved=%s stored=%.6f cap=%.3f" % [str(ok), Homeward.stored_pct(maxi(0, Homeward.current_planet())), Homeward.cap_for(maxi(0, Homeward.current_planet()))])
		return 0 if ok and left.size() == 1 else 1
	# --- read -------------------------------------------------------------------------------------
	fails += int(led.report_ledgers("read"))
	var left := _counted_dirty()
	print("[o148] read %s: counted dirty cells %s" % [pid_planet, str(left)])
	if left.size() != 1:
		print("[o148] FAIL the save did not bring back exactly one dirty counted cell")
		return fails + 1
	var t: int = left[0]
	var isles := island_edges()
	print("[o148] read: it is %s island edge" % ("an" if isles.has(t) else "NOT an"))
	var before := _cell_line("read (as loaded)", t)
	field.materialize(t)
	var laid := _cell_line("read (laid)", t)
	# Who can get there: crews route over land (SphereCrew), so no hub's crew reaches an island.
	var reach: Dictionary = led.land_reach()
	print("[o148] read: crews' land route from any hub reaches it: %s" % str(reach.has(t)))
	var tr := TargetReach.for_world(so.get("w"), true)
	var why := {}
	var reachable := 0
	for pid: int in field.pieces_in(t):
		if field.piece_alive[pid] == 1:
			var r: String = tr.reach(field.piece_pos[pid])
			why[r] = int(why.get(r, 0)) + 1
			if r == "":
				reachable += 1
	print("[o148] read: TargetReach on its %d live pieces: %s (walking; the island is cut off by water, so Hover Jets)" % [int(laid["live"]), str(why)])
	# Finish it by hand and see the planet whole.
	for pid: int in field.pieces_in(t):
		if field.piece_alive[pid] == 1:
			field.remove_piece(pid)
	g.write_cell(t)
	var own: Vector2i = led.own_counts()
	var hf: float = Homeward.hud_fraction(false)
	var newly: Array = Homeward.store_current(hf)
	print("[o148] read: after the last pile own %d/%d hud %.6f, store_current -> %s, stored %.6f (cap %.3f)" % [own.x, own.y, hf, str(newly), Homeward.stored_pct(maxi(0, Homeward.current_planet())), Homeward.cap_for(maxi(0, Homeward.current_planet()))])
	if own.x != own.y or absf(hf - 1.0) > 1e-9:
		fails += 1
		print("[o148] FAIL the planet is not whole after the last pile")
	fails += int(led.report_ledgers("finished"))
	return fails
