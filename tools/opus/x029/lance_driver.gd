extends Node
## X029 driver (see lance_probe.gd). Phases: boot (Anvil) -> clean Anvil's counted land -> wait for
## the director's survey to record Heat Core -> launch to Rime -> landed: read the rocket list
## (OrbitSites.destinations), HubPlan.listed per site and the research gate; wake the main path in
## the hub-plan state (stands in for the player finishing it); grant Tractor Beam; finish Thermal
## Lance with Research._complete (the same path a finished study takes); read again and compare.

const RIME := 3
var _phase := "boot"
var _t := 0.0
var _fails: Array[String] = []


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _idle(w: Node) -> bool:
	return w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not SaveManager.in_flight()


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	if _t > 900.0:
		_fail("timeout in %s" % _phase)
		_end()
		return
	match _phase:
		"boot":
			if _idle(w) and _t > 2.0:
				print("[x029] boot on %s; techs %s" % [Homeward.planet_name(Homeward.current_planet()), Homeward.techs()])
				if not Homeward.has_tech("heat_core"):
					var sm := OrbitSites.of(w).sm
					var all := sm.all_regions_count()
					var n := 0
					for c: int in sm._region_of:
						if sm.counts_for_pct(c, all) and sm.cells.is_dirty(c):
							sm.cells.set_junk(c, 0.0)
							n += 1
					sm.cells.refresh_all()
					print("[x029] cleaned %d counted cells on %s" % [n, Homeward.planet_name(Homeward.current_planet())])
				_phase = "heat"
				_t = 0.0
		"heat":
			if Homeward.has_tech("heat_core"):
				print("[x029] Heat Core recorded after %.1f s; techs %s" % [_t, Homeward.techs()])
				var why := SystemMap.launch_blocker(w, RIME)
				if why != "":
					_fail("launch to Rime blocked: " + why)
					_end()
					return
				HomewardDirector.launch_planet(w, RIME)
				_phase = "landing"
				_t = 0.0
			elif _t > 60.0:
				_fail("no Heat Core after 60 s")
				_end()
		"landing":
			if _idle(w) and Homeward.current_planet() == RIME and _t > 3.0:
				_phase = "settle"
				_t = 0.0
		"settle":
			if _t > 3.0:
				_read(w)
				# Fly the real rocket hop to Ferry Cut (site 13) with the Lance researched.
				Research.done_list().append("thermal_lance")
				print("[x029] hop to Ferry Cut: listed %s" % HubPlan.listed("rime", 13))
				OrbitSites.of(w).hop_to(13)
				_phase = "hop"
				_t = 0.0
		"hop":
			if _t > 4.0 and _idle(w) and OrbitSites.of(w).sm.nearest == 13 and _t > 12.0:
				_eggs()
				_end()
			elif _idle(w) and OrbitSites.of(w).sm.nearest != 13 and fmod(_t, 15.0) < 0.05 and _t > 5.0:
				print("[x029] hop not taken yet (nearest %d, t %.0f): retry" % [OrbitSites.of(w).sm.nearest, _t])
				OrbitSites.of(w).hop_to(13)
			elif _t > 120.0:
				_fail("no arrival at Ferry Cut (nearest %d)" % OrbitSites.of(w).sm.nearest)
				_end()


func _snap(w: Node) -> Dictionary:
	var sites := OrbitSites.of(w)
	var pid: String = sites.sm.planet_id
	var listed: Array = []
	for e: Dictionary in HubPlan.entries(pid):
		if HubPlan.listed(pid, int(e["site"])):
			listed.append(int(e["site"]))
	var dest: Array = []
	for d: Dictionary in sites.destinations():
		dest.append(str(d.get("name", d.get("site"))))
	listed.sort()
	return {"listed": listed, "rocket": dest}


func _read(w: Node) -> void:
	var pid: String = OrbitSites.of(w).sm.planet_id
	print("[x029] on %s (%s); techs %s; sites %d" % [Homeward.planet_name(Homeward.current_planet()), pid, Homeward.techs(), OrbitSites.of(w).sm.sites.size()])
	print("[x029] research gate: thermal_lance status '%s' reason '%s'; tractor_beam has %s" % [Research.status("thermal_lance"), Research.reason("thermal_lance"), Research.has("tractor_beam")])
	var a := _snap(w)
	print("[x029] A as landed: listed %s; rocket %s" % [a.listed, a.rocket])
	for e: Dictionary in HubPlan.entries(pid):
		var s := int(e["site"])
		if HubPlan.is_main(pid, s) and not HubPlan.is_home(pid, s):
			HubPlan.state(s)["woken"] = true
	var b := _snap(w)
	print("[x029] B main path woken (%d/%d): listed %s; rocket %d %s" % [HubPlan.restored_main(pid), HubPlan.main_total(pid), b.listed, b.rocket.size(), b.rocket])
	for r: String in Research.requires("thermal_lance"):
		Research.grant(r)
	print("[x029] after prereqs: status '%s' reason '%s'" % [Research.status("thermal_lance"), Research.reason("thermal_lance")])
	Research._complete("thermal_lance")
	var c := _snap(w)
	print("[x029] C Thermal Lance researched (has %s, flag-read sites: frontiers only): listed %s; rocket %d %s" % [Research.has("thermal_lance"), c.listed, c.rocket.size(), c.rocket])
	var newl: Array = (c.listed as Array).filter(func(s: int) -> bool: return not (b.listed as Array).has(s))
	var newr: Array = (c.rocket as Array).filter(func(s: String) -> bool: return not (b.rocket as Array).has(s))
	print("[x029] NEW after Thermal Lance: listed %s; rocket %s" % [newl, newr])
	# A fresh gate check: before the Lance (undo) is the place hidden?
	Research.done_list().erase("thermal_lance")
	var d := _snap(w)
	print("[x029] D Lance undone: listed %s; rocket %d" % [d.listed, d.rocket.size()])
	print("[x029] RESULT new_places=%d %s" % [newr.size(), newr])


func _fail(s: String) -> void:
	_fails.append(s)
	print("[x029] FAIL " + s)


func _end() -> void:
	print("[x029] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
	get_tree().quit(0 if _fails.is_empty() else 1)


func _eggs() -> void:
	var es := load("res://story/eggs.gd")
	for n: Node in get_tree().root.find_children("*", "", true, false):
		if n.get_script() == es and n.get("hub_index") != null:
			var hub := int(n.get("hub_index"))
			var ids: Array = []
			for p: Variant in n.get("placed"):
				ids.append(str((p as Dictionary).get("id", p)) if p is Dictionary else str(p))
			print("[x029] eggs node hub %d (%s): frontier '%s', placed %d %s" % [hub, HubPlan.hub_name("rime", hub), EggPropsLate.globe_frontier("rime", hub), ids.size(), ids])
