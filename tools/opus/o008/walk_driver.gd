extends Node
## O008 probe driver, added to the tree after the game boots (see return_probe.gd).

var _route: Array[int] = []
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _fails: Array[String] = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o008-route="):
			for s: String in a.trim_prefix("--o008-route=").split(","):
				_route.append(int(s))


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _process(delta: float) -> void:
	_step(delta)


func _step(delta: float) -> bool:
	_t += delta
	var w := _world()
	match _phase:
		"boot", "landing":
			if w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not bool(get_tree().root.get_node("SaveManager").call("in_flight")):
				if _t > 3.0 and Homeward.current_planet() != _planet:
					_planet = Homeward.current_planet()
					_t = 0.0
					_phase = "settle"
			if _t > 600.0:
				_fail("timed out waiting for a world (%s)" % _phase)
				get_tree().quit(1)
				return true
		"settle":
			if _t > 12.0:
				_report(w)
				if _leg >= _route.size():
					print("[o008] %s" % ("PASS" if _fails.is_empty() else "FINDINGS: " + "; ".join(_fails)))
					get_tree().quit(0 if _fails.is_empty() else 1)
					return true
				var to := _route[_leg]
				_leg += 1
				var why := SystemMap.launch_blocker(w, to)
				if why != "":
					_fail("%s -> %s blocked: %s" % [Homeward.planet_name(_planet), Homeward.planet_name(to), why])
					_phase = "settle"
					_t = 0.0
					return false
				print("[o008] launch %s -> %s at %.1f s after touchdown" % [Homeward.planet_name(_planet), Homeward.planet_name(to), _t])
				HomewardDirector.launch_planet(w, to)
				_phase = "landing"
				_t = 0.0
	return false


func _report(w: Node) -> void:
	var os_ := OrbitSites.of(w)
	var sm := os_.sm
	var field: Variant = w.get("field")
	var pid := str(Homeward.planet_def(_planet)["id"])
	var grid: SphereGrid = field.grid
	var n: int = grid.centers.size()
	var hover := w.has_meta("hover_water")
	# Bridge cells: water hexes whose centre lies on the Wend Bridge deck (repaired or not).
	var deck := {}
	if pid == "verdance" and Bellford.active() and Bellford.inst != null and Bellford.inst.bridge != null:
		for c: int in n:
			if field.is_water(c) and Bellford.inst.bridge.on_deck(field.hex_center(c)):
				deck[c] = true
	var fixed := pid == "verdance" and Bellford.active() and Bellford.bridge_fixed()
	var water := 0
	for c: int in n:
		if field.is_water(c):
			water += 1
	var home := int(sm.sites[0]["cell"])
	var lumi: int = int(field.hex_at_exact((w.get("patch") as Node3D).global_position))
	var step_m: float = field.hex_center(home).distance_to(field.hex_center(int(grid.neighbors(home)[0])))
	print("[o008] %s: %d cells, %d water (%.1f%%), hover_water %s, Wend Bridge cells %d (repaired %s), hex step %.1f m, rocket at site %d, Lumi on cell %d" % [
		pid, n, water, 100.0 * water / n, str(hover), deck.size(), str(fixed), step_m, os_.rocket_site(), lumi])
	_terrain = os_.so.globe.terrain
	_h.clear()
	_slope_max = tan(deg_to_rad(42.0))  # SphereMotor.max_slope
	for mode: String in ["no deck", "deck", "slope"]:
		if mode == "deck" and deck.is_empty():
			continue
		_use_slope = mode == "slope"
		var dk: Dictionary = {} if mode == "no deck" else deck
		if mode == "slope" and not fixed:
			dk = {}
		var dist := _bfs(field, grid, home, hover, dk)
		var comps := _components(field, grid, hover, dk)
		var rows: Array[String] = []
		for i: int in sm.sites.size():
			var c := int(sm.sites[i]["cell"])
			var d: int = int(dist.get(c, -1))
			var name := HubPlan.hub_name(pid, i)
			var tag := "home" if HubPlan.is_home(pid, i) else ("main" if HubPlan.is_main(pid, i) else "opt")
			rows.append("%s[%s]=%s" % [name, tag, ("%.0f m" % (d * step_m)) if d >= 0 else ("WATER" if field.is_water(c) else "CUT OFF")])
			if d < 0:
				_fail("%s (%s): %s %s cannot be walked to from home" % [pid, mode, tag, name])
		var lumi_ok: bool = dist.has(lumi)
		if pid == "verdance" and Bellford.active() and Bellford.inst != null and not Bellford.inst.geo.is_empty():
			var east := int(field.hex_at_exact(BellfordRiver.to_dir(Bellford.inst.geo, BellfordRiver.east_core(Bellford.inst.geo)) * (field.hex_center(home).length())))
			var de: int = int(dist.get(east, -1))
			print("[o008] verdance (%s): east bank town core cell %d is %s from home on foot (straight line %.0f m)" % [mode, east,
				("%.0f m" % (de * step_m)) if de >= 0 else "NOT reachable", field.hex_center(home).distance_to(field.hex_center(east))])
		print("[o008] %s walk from home (%s): %d land components, home's holds %d of %d walkable cells; Lumi %s; %s" % [pid, mode, comps.x, dist.size(), comps.y,
			"reaches home" if lumi_ok else "CANNOT reach home", ", ".join(rows)])


## Hop counts from `from` over walkable cells (land, or water when hovering, or a deck cell).
func _bfs(field: Variant, grid: SphereGrid, from: int, hover: bool, deck: Dictionary) -> Dictionary:
	var dist := {from: 0}
	var q: Array[int] = [from]
	var h := 0
	while h < q.size():
		var c: int = q[h]
		h += 1
		for nb: int in grid.neighbors(c):
			if nb < 0 or dist.has(nb):
				continue
			if field.is_water(nb) and not hover and not deck.has(nb):
				continue
			if _use_slope and not _climbable(field, c, nb):
				continue
			dist[nb] = int(dist[c]) + 1
			q.append(nb)
	return dist


var _terrain: Variant
var _h := {}
var _slope_max := 1.0
var _use_slope := false


## Centre-to-centre grade between neighbouring hexes within SphereMotor.max_slope (a coarse
## proxy: one sample per 16 m hex, so a cliff inside a hex is not seen).
func _climbable(field: Variant, a: int, b: int) -> bool:
	var pa: Vector3 = field.hex_center(a)
	var pb: Vector3 = field.hex_center(b)
	var ha: float = _hgt(a, pa)
	var hb: float = _hgt(b, pb)
	return absf(hb - ha) <= _slope_max * pa.distance_to(pb)


func _hgt(c: int, p: Vector3) -> float:
	if not _h.has(c):
		_h[c] = float(_terrain.height(p.normalized()))
	return float(_h[c])


## x: number of walkable components, y: walkable cells in all.
func _components(field: Variant, grid: SphereGrid, hover: bool, deck: Dictionary) -> Vector2i:
	var seen := {}
	var k := 0
	var total := 0
	for c: int in grid.centers.size():
		if seen.has(c) or (field.is_water(c) and not hover and not deck.has(c)):
			continue
		k += 1
		var part := _bfs(field, grid, c, hover, deck)
		for x: Variant in part:
			seen[x] = true
		total += part.size()
	return Vector2i(k, total)


func _fail(s: String) -> void:
	_fails.append(s)
	print("[o008] CUT " + s)
