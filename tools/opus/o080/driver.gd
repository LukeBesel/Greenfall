extends Node
## O080 probe driver (see probe.gd). Flies the route like tools/opus/o008, then per planet walks
## the bases with an empty wallet and prints the real card / hint / beam at each.

var _route: Array[int] = []
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _only_first := false
var _busy := false
var _matrix := false
var _rows := true
var _ob_rule: Objectives
var _cost_sum := 0
var _oracle := 0
var _cost_max := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o080-route="):
			for s: String in a.trim_prefix("--o080-route=").split(","):
				if s != "":
					_route.append(int(s))
		if a == "--o080-here":
			_only_first = true
		if a == "--o080-matrix":
			_matrix = true
		if a == "--o080-matrix-only":
			_matrix = true
			_rows = false


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _process(delta: float) -> void:
	if _busy:
		return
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
				print("[o080] FAIL timed out waiting for a world (%s)" % _phase)
				get_tree().quit(1)
		"settle":
			if _t > 12.0:
				_busy = true
				await _walk_bases(w)
				_busy = false
				if _leg >= _route.size() or _only_first:
					print("[o080] DONE")
					get_tree().quit(0)
					return
				var to := _route[_leg]
				_leg += 1
				var why := SystemMap.launch_blocker(w, to)
				if why != "":
					print("[o080] launch %d blocked: %s" % [to, why])
					_t = 0.0
					return
				print("[o080] launch %s -> %s" % [Homeward.planet_name(_planet), Homeward.planet_name(to)])
				HomewardDirector.launch_planet(w, to)
				_phase = "landing"
				_t = 0.0


func _broke() -> void:
	for id: Variant in GameState.currencies.keys():
		GameState.currencies[id] = BigNum.zero()


func _empty_hands(p: Patch) -> void:
	if p.compartment:
		p.compartment.take_all()
	for b: Variant in p.carried:
		if b is Node and is_instance_valid(b):
			(b as Node).queue_free()
	p.carried.clear()


func _stand(w: Node, at: Vector3) -> void:
	var so: SliceOrbit = OrbitSites.of(w).so
	var p := w.get("patch") as Node3D
	p.global_position = so.globe.terrain.ground(at.normalized()) + at.normalized() * 0.3


func _walk_bases(w: Node) -> void:
	var tree := get_tree()
	var os_ := OrbitSites.of(w)
	var sm := os_.sm
	var pid := sm.planet_id
	var ob := w.get("objectives") as Objectives
	var p := w.get("patch") as Patch
	print("[o080] === %s: %d bases, rocket at site %d, rocket unlocked %s, drive %d, share %.3f" % [pid, sm.sites.size(), os_.rocket_site(), str(os_.rocket_unlocked()), Homeward.drive(), Homeward.clean_share(Homeward.current_planet())])
	var order: Array[int] = []
	for i: int in range(1, sm.sites.size()):
		order.append(i)
	order.append(0)
	if not _rows:
		order.clear()
	for i: int in order:
		var pad := sm.pad_xf(i).origin
		_stand(w, pad)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 40000:
			await tree.process_frame
			if os_.purpose == null or os_.purpose.site == i or (i == 0 and os_.purpose.site <= 0):
				if Time.get_ticks_msec() - t0 > 4000:
					break
		_stand(w, pad)
		_empty_hands(p)
		_broke()
		for k: int in 90:
			await tree.process_frame
		_broke()
		for k: int in 30:
			await tree.process_frame
		var fy := FarYard.of(w)
		var t1 := Time.get_ticks_msec()
		while i > 0 and fy and not (fy.depot(i) and is_instance_valid(fy.depot(i)) and fy.depot(i).is_inside_tree()) and Time.get_ticks_msec() - t1 < 20000:
			await tree.process_frame
		_row(w, ob, p, i)
	_stand(w, sm.pad_xf(0).origin)
	for k: int in 30:
		await tree.process_frame
	if _matrix:
		_bound(w)


func _site_of(sm: SiteManager, at: Vector3) -> String:
	var best := -1
	var bd := INF
	for i: int in sm.sites.size():
		var d := OrbitUp.ground_dist(at, sm.pad_xf(i).origin)
		if d < bd:
			bd = d
			best = i
	return "%s+%dm" % [HubPlan.hub_name(sm.planet_id, best) if best >= 0 else "?", roundi(bd)]


func _row(w: Node, ob: Objectives, p: Patch, i: int) -> void:
	var os_ := OrbitSites.of(w)
	var sm := os_.sm
	var pid := sm.planet_id
	var def := ob.current()
	var hint := ob.situation_hint(0.0)
	var st := ob.step_target(def)
	var beam: Variant = ob.waypoint_target()
	var guide: Variant = ob.guide_target()
	var at := p.global_position
	var tag := "home" if HubPlan.is_home(pid, i) else ("main" if HubPlan.is_main(pid, i) else "opt")
	var fy := FarYard.of(w)
	var scale: Variant = null
	if i > 0 and fy and fy.depot(i) and is_instance_valid(fy.depot(i)) and fy.depot(i).is_inside_tree():
		scale = fy.depot(i).global_position
	elif i == 0 and w.get("depot") is Depot:
		scale = (w.get("depot") as Depot).global_position
	var hp := os_.purpose
	var local := hp.current_step(i) if hp and i > 0 else {}
	var bdesc := "none"
	if beam is Vector3:
		bdesc = "%dm @%s walk %s" % [roundi(OrbitUp.ground_dist(at, beam)), _site_of(sm, beam), _walk(w, at, beam)]
	var gdesc := "none"
	if guide is Vector3:
		gdesc = "%dm @%s" % [roundi(OrbitUp.ground_dist(at, guide)), _site_of(sm, guide)]
	var sid := str(def.get("id", ""))
	var target := -1
	if sid.begins_with("hub_wake_") or sid.begins_with("hub_fly_"):
		target = ob.plan_site(int(sid.get_slice("_", 2)))
	var tdesc := ""
	if target >= 0 and target < sm.sites.size():
		tdesc = " | step base %s walk %s" % [HubPlan.hub_name(pid, target), _walk(w, at, sm.pad_xf(target).origin)]
	var rs := os_.rocket_site()
	var rdesc := " | rocket @%s walk %s" % [HubPlan.hub_name(pid, rs), _walk(w, at, os_.rocket_spot.global_position)] if os_.rocket_spot and os_.rocket_spot.visible else " | rocket hidden"
	var walk_home := " | home walk %s" % _walk(w, at, sm.pad_xf(0).origin)
	if ob.has_method("_back_point") and target >= 0 and ob._other_base(def, os_):
		(ob.get("_back_walks") as Dictionary).clear()
		var t_us := Time.get_ticks_usec()
		var pick: Variant = ob.call("_back_point", def, os_)
		walk_home += " | _back_point cold %d us -> %s" % [Time.get_ticks_usec() - t_us, _site_of(sm, pick) if pick is Vector3 else "null"]
	print("[o080] %s site %d %s [%s] here=%d woken=%s seen=%s local_step=%s | card id=%s text=\"%s\" desc=\"%s\" price=%s | to=%s row=%s | hint=\"%s\" (to %s) | beam %s | juno %s | scale %s | lost=%s needs_home=%s" % [
		pid, i, HubPlan.hub_name(pid, i), tag, hp.site if hp else -9, str(HubPlan.woken(i)), str(HubPlan.seen(i)), str(local.get("do", "")),
		str(def.get("id", "")), str(def.get("text", "")).replace("\n", " / "), str(def.get("desc", "")).replace("\n", " / "),
		str(ob._step_price()), str(st.get("to", "")), str(st.get("row", [])), hint.replace("\n", " / "), ob.situation_to, bdesc, gdesc,
		("%dm" % roundi(OrbitUp.ground_dist(at, scale))) if scale is Vector3 else "NONE", str(ob.is_lost()), str(ob.needs_home())] + tdesc + rdesc + walk_home)


## Land walk (hex BFS, O008's rule: water stops Lumi unless hover_water) from `a` to `b`.
func _walk(w: Node, a: Vector3, b: Vector3) -> String:
	var field: Variant = w.get("field")
	var grid: SphereGrid = field.grid
	var from := int(field.hex_at_exact(a))
	var to := int(field.hex_at_exact(b))
	if from < 0 or to < 0:
		return "?"
	if from == to:
		return "0m"
	var hover := w.has_meta("hover_water")
	var dist := {from: 0}
	var q: Array[int] = [from]
	var h := 0
	while h < q.size():
		var c: int = q[h]
		h += 1
		if c == to:
			break
		for nb: int in grid.neighbors(c):
			if nb < 0 or dist.has(nb):
				continue
			if field.is_water(nb) and not hover and nb != to:
				continue
			dist[nb] = int(dist[c]) + 1
			q.append(nb)
	if not dist.has(to):
		return "NO LAND PATH"
	var step: float = field.hex_center(from).distance_to(field.hex_center(int(grid.neighbors(from)[0])))
	return "%dm" % roundi(int(dist[to]) * step)


## Every (wrong base i, main base j != i) pair: the walk the current rule asks for (to the
## parked rocket, here at home) and the walk the proposed rule asks for (straight to j when it is
## nearer on the ground than the rocket, as Objectives._back_point), both as land hex paths.
func _bound(w: Node) -> void:
	var os_ := OrbitSites.of(w)
	var sm := os_.sm
	var pid := sm.planet_id
	var field: Variant = w.get("field")
	var grid: SphereGrid = field.grid
	var n: int = grid.centers.size()
	var hover := w.has_meta("hover_water")
	var ship: Vector3 = os_.rocket_spot.global_position if os_.rocket_spot and os_.rocket_spot.visible else sm.pad_xf(os_.rocket_site()).origin
	var ship_cell := int(field.hex_at_exact(ship))
	var step: float = field.hex_center(ship_cell).distance_to(field.hex_center(int(grid.neighbors(ship_cell)[0])))
	var t0 := Time.get_ticks_msec()
	var obj := w.get("objectives") as Objectives
	_ob_rule = obj if obj.has_method("_walk_beats_ship") else null
	_cost_sum = 0
	_cost_max = 0
	if _ob_rule:
		(_ob_rule.get("_back_walks") as Dictionary).clear()
	var to_ship := _flood(field, grid, n, ship_cell, hover)
	var mains: Array[int] = []
	for j: int in range(1, sm.sites.size()):
		if HubPlan.is_main(pid, j) and j != os_.rocket_site():
			mains.append(j)
	var floods := {}
	for j: int in mains:
		floods[j] = _flood(field, grid, n, int(field.hex_at_exact(sm.pad_xf(j).origin)), hover)
	_oracle = 0
	var pairs := 0
	var better := 0
	var worse := 0
	var old_max := 0.0
	var new_max := 0.0
	var save_max := 0.0
	var worst := ""
	for i: int in sm.sites.size():
		if i == os_.rocket_site():
			continue
		var at := sm.pad_xf(i).origin
		var ci := int(field.hex_at_exact(at))
		var ws := float(to_ship[ci]) * step if to_ship[ci] >= 0 else INF
		for j: int in mains:
			if j == i:
				continue
			var fj: PackedInt32Array = floods[j]
			var wj := float(fj[ci]) * step if fj[ci] >= 0 else INF
			var pad := sm.pad_xf(j).origin
			var pick_pad := OrbitUp.ground_dist(at, pad) < OrbitUp.ground_dist(at, ship)
			if _ob_rule != null:
				var t_us := Time.get_ticks_usec()
				pick_pad = bool(_ob_rule.call("_walk_beats_ship", at, pad, ship))
				var dt := Time.get_ticks_usec() - t_us
				_cost_sum += dt
				_cost_max = maxi(_cost_max, dt)
			if pid == "verdance" and Bellford.active() and Bellford.on_east(at) != Bellford.on_east(pad):
				pick_pad = false
			var wn := wj if pick_pad else ws
			print("[o080pair] %s,%d,%d,%.0f,%.0f,%.0f,%.0f" % [pid, i, j, OrbitUp.ground_dist(at, pad), OrbitUp.ground_dist(at, ship), wj, ws])
			if wj < ws - 1.0:
				_oracle += 1
			pairs += 1
			old_max = maxf(old_max, ws)
			new_max = maxf(new_max, wn)
			if wn < ws - 1.0:
				better += 1
			elif wn > ws + 1.0:
				worse += 1
			if ws - wn > save_max:
				save_max = ws - wn
				worst = "%s -> %s: rocket %.0f m, straight %.0f m" % [HubPlan.hub_name(pid, i), HubPlan.hub_name(pid, j), ws, wj]
			if wn > ws + 1.0:
				print("[o080] %s WORSE %s -> %s: rocket %.0f m, straight %.0f m" % [pid, HubPlan.hub_name(pid, i), HubPlan.hub_name(pid, j), ws, wj])
	if _ob_rule:
		print("[o080] %s _walk_beats_ship cold cost: %d calls, total %d ms, max %d ms" % [pid, pairs, _cost_sum / 1000, _cost_max / 1000])
	print("[o080] %s bound: %d (wrong base, main base) pairs; walk asked today max %.0f m; with _back_point max %.0f m; shorter in %d, longer in %d; biggest saving %.0f m (%s); %d ms; straight walk shorter than the rocket walk in %d pairs" % [
		pid, pairs, old_max, new_max, better, worse, save_max, worst, Time.get_ticks_msec() - t0, _oracle])


func _flood(field: Variant, grid: SphereGrid, n: int, from: int, hover: bool) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(-1)
	dist[from] = 0
	var q := PackedInt32Array([from])
	var h := 0
	while h < q.size():
		var c: int = q[h]
		h += 1
		for nb: int in grid.neighbors(c):
			if nb < 0 or dist[nb] >= 0 or (field.is_water(nb) and not hover):
				continue
			dist[nb] = dist[c] + 1
			q.append(nb)
	return dist
