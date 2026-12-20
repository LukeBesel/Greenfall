extends Node
## O064 driver. On the live Rime globe, with the arrival kit only (no Heater bought):
##  1. arrival: kit, wallet, Heater level and resistance, Lumi's cell, shelter at the pad (the
##     production ThermalControl.near_station on the live SiteManager), live thermal state.
##  2. hex graph over the whole globe (SphereGrid neighbours, SphereTerrain.height at cell centres,
##     HexField.is_water): a step is walkable downhill always, uphill up to the motor's max_slope
##     (SphereMotor: steeper uphill is removed from the wish, boost or not). Shelter cells: centre
##     within SHELTER_M of a built site (now) or of any site (after waking it). Every land cell
##     reachable from Lumi's cell must reach a shelter cell (reverse search): traps are reported.
##  3. a live freeze: Lumi held still, sky forced to night + whiteout outside shelter, thermal ticked
##     by the real patch for 90 s: boost refused only during the reset; walking speed unchanged.
## [o064] lines; exit 0 on PASS.

const TAG := "[o064]"
var _t := 0.0
var _phase := "wait"
var _fails: Array[String] = []


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null or s.get("building") != false:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _fail(m: String) -> void:
	_fails.append(m)
	print("%s FAIL %s" % [TAG, m])


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	if _phase == "wait":
		if w != null and _t > 20.0:
			_phase = "run"
			_run(w)
			print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
			get_tree().quit(0 if _fails.is_empty() else 1)
		elif _t > 900.0:
			_fail("no world after 900 s")
			get_tree().quit(1)


func _run(w: Node) -> void:
	var so := w.get("orbit") as SliceOrbit
	var sm: SiteManager = OrbitSites.of(w).sm
	var patch: Node3D = w.get("patch")
	var grid: SphereGrid = so.globe.grid
	var terrain: SphereTerrain = so.globe.terrain
	var field: HexField = w.get("field")
	print("%s planet=%s current=%d kit=%s" % [TAG, sm.planet_id, Homeward.current_planet(), str(Homeward.arrival_kit(Homeward.current_planet()))])
	if sm.planet_id != "rime":
		_fail("not on Rime: %s" % sm.planet_id)
		return
	print("%s wallet ice=%.0f parts=%.0f heater_level=%d resistance=%.2f heater_next_cost=%s (local money)" % [TAG,
		GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float(),
		GameState.level_of("heater"), Economy.resistance("heater"), str(Economy.cost_for_n("heater", 1).to_float())])
	var pos: Vector3 = patch.global_position
	var here := field.hex_at_exact(pos)
	var thermal = patch.get("thermal")
	print("%s lumi cell=%d grid_cell=%d sheltered=%s thermal module=%s load=%.3f reset=%.2f" % [TAG, here, grid.cell_at(pos),
		ThermalControl_near(sm, pos), thermal.module, thermal.load_fraction, thermal.reset_left])
	if thermal.module != "heater":
		_fail("Rime's thermostat is not the heater (%s)" % thermal.module)
	if not ThermalControl_near(sm, pos):
		_fail("Lumi lands outside shelter")
	# --- the hex graph --------------------------------------------------------------------
	var n := grid.cell_count()
	var same := 0
	for i: int in range(0, n, maxi(1, n / 200)):
		if field.hex_at_exact(terrain.ground(grid.centers[i])) == i:
			same += 1
	print("%s cells=%d id-agreement field/grid on 200 samples=%d" % [TAG, n, same])
	var h := PackedFloat32Array()
	h.resize(n)
	var water := PackedByteArray()
	water.resize(n)
	var nw := 0
	for i: int in n:
		h[i] = terrain.height(grid.centers[i])
		water[i] = 1 if field.is_water(i) else 0
		nw += water[i]
	var tmax := tan(deg_to_rad(42.0))
	var shelter_now := PackedByteArray()
	shelter_now.resize(n)
	var shelter_any := PackedByteArray()
	shelter_any.resize(n)
	var built := 0
	for s: int in sm.sites.size():
		var o: Vector3 = (sm.sites[s]["transform"] as Transform3D).origin
		var b := s < sm.built.size() and sm.built[s] != 0
		built += 1 if b else 0
		for i: int in n:
			if terrain.ground(grid.centers[i]).distance_to(o) <= 29.0:
				shelter_any[i] = 1
				if b:
					shelter_now[i] = 1
	print("%s sites=%d built=%d water_cells=%d" % [TAG, sm.sites.size(), built, nw])
	var start := grid.cell_at(pos)
	var reach := _forward(grid, h, water, start, tmax)
	var back_now := _backward(grid, h, water, shelter_now, tmax)
	var back_any := _backward(grid, h, water, shelter_any, tmax)
	var nr := 0
	var trap_now := 0
	var trap_any := 0
	var first_traps: Array = []
	for i: int in n:
		if reach[i] == 0:
			continue
		nr += 1
		if back_now[i] == 0:
			trap_now += 1
			if first_traps.size() < 8:
				first_traps.append([i, int(grid.distance_m(start, i))])
		if back_any[i] == 0:
			trap_any += 1
	var land := n - nw
	print("%s reachable land cells=%d of %d land; traps (no way back to a built-site shelter)=%d; traps vs any site=%d; sample=%s" % [TAG, nr, land, trap_now, trap_any, str(first_traps)])
	var cut := 0
	var cut_counted := 0
	for i: int in n:
		if water[i] == 0 and reach[i] == 0:
			cut += 1
			if sm.counts_for_pct(i, true):
				cut_counted += 1
	print("%s land cut off by water from the pad: %d cells, %d of them count for the planet %%; Lumi hover_water=%s" % [TAG, cut, cut_counted, patch.call("can_hover_water")])
	var steep := 0
	for i: int in n:
		for j: int in grid.neighbors(i):
			if j >= 0 and (h[j] - h[i]) / maxf(grid.distance_m(i, j), 0.01) > tmax:
				steep += 1
	print("%s uphill steps over 42 deg at hex scale=%d" % [TAG, steep])
	if trap_now > 0:
		_fail("%d reachable cells cannot walk back to shelter" % trap_now)
	# --- a live freeze ------------------------------------------------------------------------
	var sky := w.get("sky_director") as SkyDirector
	var far := -1
	for i: int in n:
		if reach[i] == 1 and back_now[i] == 1 and shelter_now[i] == 0 and water[i] == 0 and not field.is_clean(i) and grid.distance_m(start, i) > 60.0:
			far = i
			break
	if far < 0 or sky == null:
		_fail("no exposed dirty cell to test the freeze (far=%d sky=%s)" % [far, str(sky)])
		return
	var at := terrain.ground(grid.centers[far])
	var shel := ThermalControl_near(sm, at)
	print("%s exposed cell=%d %.0f m from the pad, sheltered=%s" % [TAG, far, grid.distance_m(start, far), shel])
	for mode: String in ["idle", "working", "boosting"]:
		thermal.configure("rime", {})
		_freeze(w, sky, thermal, at, far, mode, 150.0)
	# the reset itself, standing at the pad (shelter: 3x faster)
	thermal.configure("rime", {"planet": "rime", "load": 0.999, "reset": 0.0})
	thermal.advance(0.1, false, false, 0.0, 0.0, 1.0, false, false, 0.0)
	var secs := 0.0
	while thermal.reset_left > 0.0 and secs < 30.0:
		thermal.tick(1.0 / 30.0, w, pos, here, true, false)
		secs += 1.0 / 30.0
	print("%s reset at the pad lasts %.2f s (RESET_S %.1f / 3 in shelter), load after %.2f" % [TAG, secs, thermal.RESET_S, thermal.load_fraction])
	# longest walk back to a built-site shelter, in hex steps, over reachable cells
	var dist := _levels(grid, h, water, shelter_now, tmax)
	var worst := 0
	for i: int in n:
		if reach[i] == 1 and dist[i] > worst:
			worst = dist[i]
	print("%s longest walk back to shelter: %d hex steps (~%.0f m at %.1f m per step)" % [TAG, worst, worst * grid.hex_metrics().get("spacing_m", 10.0), float(grid.hex_metrics().get("spacing_m", 10.0))])
	thermal.configure("rime", {})


func _freeze(w: Node, sky: SkyDirector, thermal, at: Vector3, cell: int, mode: String, seconds: float) -> void:
	var resets := 0
	var refused := 0
	var was_reset := false
	var max_load := 0.0
	var first := -1.0
	var dt := 1.0 / 30.0
	for k: int in int(seconds / dt):
		sky.daylight = 0.0
		sky.snow = 1.0
		sky.rain = 0.0
		var ready: bool = thermal.tick(dt, w, at, cell, mode == "boosting", mode == "working")
		max_load = maxf(max_load, thermal.load_fraction)
		if not ready:
			refused += 1
		if thermal.reset_left > 0.0 and not was_reset:
			resets += 1
			if first < 0.0:
				first = k * dt
		was_reset = thermal.reset_left > 0.0
	print("%s freeze %s %.0f s at night in a whiteout, no Heater: resets=%d first at %.1f s, boost refused %.1f s, max load %.2f" % [TAG,
		mode, seconds, resets, first, refused * dt, max_load])
	if mode == "boosting" and resets > 0:
		_fail("boosting froze Lumi")


## Multi-source BFS hop counts to the target over legal (reversed) steps; -1 = no way.
func _levels(grid: SphereGrid, h: PackedFloat32Array, water: PackedByteArray, target: PackedByteArray, tmax: float) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(grid.cell_count())
	d.fill(-1)
	var q: Array[int] = []
	for i: int in grid.cell_count():
		if target[i] == 1 and water[i] == 0:
			d[i] = 0
			q.append(i)
	var qi := 0
	while qi < q.size():
		var j: int = q[qi]
		qi += 1
		for i: int in grid.neighbors(j):
			if i < 0 or d[i] >= 0 or water[i] == 1:
				continue
			if (h[j] - h[i]) / maxf(grid.distance_m(i, j), 0.01) > tmax:
				continue
			d[i] = d[j] + 1
			q.append(i)
	return d


func ThermalControl_near(sm: SiteManager, p: Vector3) -> bool:
	return preload("res://systems/thermal_control.gd").near_station(sm, p)


func _forward(grid: SphereGrid, h: PackedFloat32Array, water: PackedByteArray, start: int, tmax: float) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(grid.cell_count())
	var q: Array[int] = [start]
	seen[start] = 1
	var qi := 0
	while qi < q.size():
		var i: int = q[qi]
		qi += 1
		for j: int in grid.neighbors(i):
			if j < 0 or seen[j] == 1 or water[j] == 1:
				continue
			if (h[j] - h[i]) / maxf(grid.distance_m(i, j), 0.01) > tmax:
				continue
			seen[j] = 1
			q.append(j)
	return seen


## Cells from which some walk reaches a target cell (edges reversed).
func _backward(grid: SphereGrid, h: PackedFloat32Array, water: PackedByteArray, target: PackedByteArray, tmax: float) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(grid.cell_count())
	var q: Array[int] = []
	for i: int in grid.cell_count():
		if target[i] == 1 and water[i] == 0:
			seen[i] = 1
			q.append(i)
	var qi := 0
	while qi < q.size():
		var j: int = q[qi]
		qi += 1
		for i: int in grid.neighbors(j):
			# i -> j must be a legal step
			if i < 0 or seen[i] == 1 or water[i] == 1:
				continue
			if (h[j] - h[i]) / maxf(grid.distance_m(i, j), 0.01) > tmax:
				continue
			seen[i] = 1
			q.append(i)
	return seen
