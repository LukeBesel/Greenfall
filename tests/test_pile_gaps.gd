extends GutTest
## Nothing in a trash heap may hang in the air, on any planet (each has its own junk models): every
## piece as the mesh it is drawn with, against the drawn meshes and the ground under it, with the
## heap whole and with half of it taken. test_heap_settle.gd does the same, finer, for Verdance.
## And the loose pieces: none hangs over the ground as it is drawn, none lies wholly under it.

const PLANETS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]
const HEAPS: int = 5
const GAP_M: float = 0.12
const GRID_M: float = 0.08

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _view(pid: String) -> SphereJunkView:
	var f := SphereField.new(_grid, _terrain, SphereCells.new(_grid.cell_count()), 4471)
	f.density = maxf(0.0, float(PlanetLook.junk(pid).get("density", 1.0)))
	f.biome_set = PlanetLook.register_junk(pid)
	if not f.biome_set.is_empty():
		f.biome = str(PlanetLook.junk(pid).get("biome", ""))
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.solids.set_physics_process(false)
	view.setup(f)
	var heaps: int = 0
	for c: int in _grid.cells_around(_grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized()), 14):
		f.materialize(c)
		view._grow_pid_arrays()
		var k: int = -1
		view._shown_cells[c] = true
		view._band[c] = 2
		for id: int in f.pieces_in(c):
			k += 1
			view._grp[id] = view._group_for(f.piece_model[id], f.piece_vol[id], view._loose_look(id, c * 4096 + k, 0.0))
			view._street_lift[id] = 0.0
			view._append(id, 1)
		view._settle_todo.append(c)
		for p: TrashPiles.Pile in f.piles_of(c):
			heaps += 1 if p.total >= 15 else 0
		if heaps >= HEAPS:
			break
	view.settle_shown(true)
	return view


## Per live piece of the heap: [bottoms, tops] over a grid (cell -> height over the ground).
func _drawn(view: SphereJunkView, p: TrashPiles.Pile) -> Array:
	var f: SphereField = view.sfield
	var fi: Basis = SphereGrid.frame(_grid.centers[p.cell]).inverse()
	var out: Array = []
	for pid: int in p.pids:
		var bot: Dictionary = {}
		var top: Dictionary = {}
		out.append([bot, top])
		if f.piece_alive[pid] == 0 or f.piece_embed[pid] <= 0.0:
			continue
		var xf: Transform3D = view._xf(pid, true)
		var l: Vector2 = f.cell_local(p.cell, xf.origin)
		var o := Vector3(l.x, xf.origin.length() - (f.piece_pos[pid].length() - f.piece_lift[pid] - f.piece_rest[pid]), l.y)
		var t := Transform3D(fi * xf.basis, o)
		var faces: PackedVector3Array = t * view._g_mm[view._grp[pid] * 2].mesh.get_faces()
		for k: int in range(0, faces.size(), 3):
			var a: Vector3 = faces[k]
			var ab: Vector3 = faces[k + 1] - a
			var ac: Vector3 = faces[k + 2] - a
			var n: int = clampi(int(ceil(sqrt(maxf(ab.length_squared(), ac.length_squared())) / GRID_M)), 1, 30)
			for i: int in n + 1:
				for j: int in n + 1 - i:
					var q: Vector3 = a + ab * (float(i) / n) + ac * (float(j) / n)
					var at := Vector2i(floori(q.x / GRID_M), floori(q.z / GRID_M))
					bot[at] = minf(bot.get(at, INF), q.y)
					top[at] = maxf(top.get(at, -INF), q.y)
	return out


## The worst gap under a piece of the heap: [metres, which].
func _worst(view: SphereJunkView, p: TrashPiles.Pile) -> Array:
	var f: SphereField = view.sfield
	var drawn: Array = _drawn(view, p)
	var worst: Array = [0.0, ""]
	for i: int in drawn.size():
		var bot: Dictionary = drawn[i][0]
		if bot.is_empty():
			continue
		var gap: float = INF
		for k: Vector2i in bot:
			var mine: float = bot[k]
			var under: float = 0.0
			for j: int in drawn.size():
				var lo: float = drawn[j][0].get(k, INF)
				if j != i and (lo < mine or (j < i and lo < float(drawn[i][1][k]) and float(drawn[j][1][k]) > mine)):
					under = maxf(under, float(drawn[j][1][k]))
			gap = minf(gap, maxf(mine - under, 0.0))
			if gap <= 0.0:
				break
		if gap > float(worst[0]):
			worst = [gap, "%s look '%s' in a %s %s heap" % [f.piece_model[p.pids[i]], view._g_look[view._grp[p.pids[i]]], p.size, p.kind]]
	return worst


func test_no_piece_hangs_in_a_heap_on_any_planet() -> void:
	for planet: String in PLANETS:
		var view: SphereJunkView = _view(planet)
		var f: SphereField = view.sfield
		var seen: int = 0
		var most: float = 0.0
		for p: TrashPiles.Pile in f.all_piles:
			if p.total < 15 or seen >= HEAPS:
				continue
			seen += 1
			for step: int in 2:
				if step == 1:
					var take: int = int(p.total * 0.5)
					for pid: int in p.pids:
						if take > 0 and f.piece_alive[pid] == 1:
							f.remove_piece(pid)
							view.hide_piece(pid)
							take -= 1
					view.refresh_hex(p.cell)
				var w: Array = _worst(view, p)
				most = maxf(most, w[0])
				assert_lt(float(w[0]), GAP_M, "%s, %s: %s" % [planet, ["whole", "half taken"][step], w[1]])
		assert_eq(seen, HEAPS, planet)
		gut.p("%s: %d heaps, worst gap %.3f m" % [planet, seen, most])


## A loose piece stands on the ground as it is drawn (triangles of about five metres, not the
## smooth height the field seats it by), and enough of it shows to be seen and picked up.
func test_loose_pieces_lie_on_the_drawn_ground() -> void:
	for planet: String in PLANETS:
		var view: SphereJunkView = _view(planet)
		var f: SphereField = view.sfield
		var n: int = 0
		var hung: int = 0
		var hidden: int = 0
		var most: float = 0.0
		for c: int in view._shown_cells:
			if f.hex_water[c] == 1:
				continue
			for pid: int in f.pieces_in(c):
				if f.piece_embed[pid] > 0.0:
					continue
				view._lay[pid] = Vector3(INF, 0, 0)
				var xf: Transform3D = view._xf(pid, true)
				var low: float = INF
				var high: float = -INF
				for q: Vector3 in JunkLooks.feet(f.piece_model[pid], view._g_look[view._grp[pid]]):
					var w: Vector3 = xf * q
					var ground: Plane = view._face_under(c, w.normalized())
					if ground.normal != Vector3.ZERO:  # else over the next cell
						var over: float = w.length() - ground.d / ground.normal.dot(w.normalized()) - 0.012
						low = minf(low, over)
						high = maxf(high, over)
				if low == INF:
					continue
				n += 1
				most = maxf(most, low)
				hung += 1 if low > 0.03 else 0
				hidden += 1 if high < 0.01 else 0
		gut.p("%s: %d loose pieces, highest %.3f m over the ground, %d over 3 cm, %d out of sight" % [planet, n, most, hung, hidden])
		assert_gt(n, 100, planet)
		assert_eq(hung, 0, planet + ": hang over the ground")
		assert_eq(hidden, 0, planet + ": lie wholly under it")
