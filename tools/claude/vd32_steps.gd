extends RefCounted
## VD32 (issue #98): fund one Scoopie, carry two bales after three sales, press E at the Bot Bay
## twice. After every press, sale and unload it logs the TARGET (what the game says E / the guide
## will do: Lumi's prompt, the HUD prompt line, the card's step and where its beam stands) and the
## ACTUAL action (what changed: bales in hand, the Bay's screen, robots, wallet, bales lying).
## Home base of Verdance, start yard.
## FORCED state (labelled in the log): the tutorial and brief marked done, the bench working, the
## Bot Bay marked built (as --open-botbay does: BotBay.mark_built + Research.grant salvage_logic),
## Baler 1 and Carry Stack 1 set (carry cap 2), wallet set to 0 cubes and the Scoopie's Parts
## added, the five bales made by the probe (JunkCube.create, not pressed from the chest), and Lumi
## put on his spots (place_on_sphere) instead of walked. REAL: every E is the interact key sent
## through Input; sales are the Depot's own pad check; the Scoopie is bought through the Bay
## screen's own row action ("build_scoopie" act, the same Callable a click runs).
## Lines: [vd32] ...

const TAG: String = "[vd32]"

var tree: SceneTree
var so: SliceOrbit
var w: Node
var p: Patch
var ob: Objectives
var bay: BotBay
var crew: SphereCrew
var sp: SitePrefab
var inv: Transform3D
var faults: Array[String] = []
var notes: Array[String] = []
var n_ev: int = 0
var sales: Array = []
var last_bales: int = 0
var spot_free := Vector2(6.0, -5.0)
var made: Array[JunkCube] = []


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for k: int in 600:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	for k: int in 480:
		if not bool(w.get("building")) and w.get("patch") != null and w.get("objectives") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(4.0).timeout
	p = w.get("patch") as Patch
	ob = w.get("objectives") as Objectives
	sp = so.sites.sm.prefab(0)
	inv = sp.global_transform.affine_inverse()
	var cr: Variant = so.get("crews")
	crew = (cr as Object).get("crew") as SphereCrew if cr != null else null
	print("%s revision: %s" % [TAG, _rev()])
	# --- FORCED setup ---
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	Camp.set_bench_ok(true)
	Research.grant("salvage_logic")
	BotBay.mark_built(BotBay.HOME)
	GameState.upgrades["baler"] = maxi(1, int(GameState.upgrades.get("baler", 0)))
	GameState.upgrades["carry_stack"] = maxi(1, int(GameState.upgrades.get("carry_stack", 0)))
	var fl: Fleet = w.get("fleet") as Fleet
	var cost: float = fl.build_cost("scoopie").to_float()
	var parts: float = fl.build_parts("scoopie").to_float()
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	GameState.add_currency("parts", BigNum.from_float(parts))
	await tree.create_timer(1.0).timeout
	bay = BotBay.of(w)
	var dp: Node3D = w.get("depot") as Node3D
	print("%s FORCED: tutorial done, bench ok, Bot Bay built (visible %s), baler %d, carry_stack lvl %d -> carry cap %d, cubes 0, parts %.0f (Scoopie costs %.0f cubes + %.0f parts), sell factor %.3f" % [TAG,
		str(bay.visible) if bay else "no bay", int(GameState.upgrades["baler"]), int(GameState.upgrades["carry_stack"]), p.carry_cap(), GameState.get_currency("parts").to_float(), cost, parts, float(dp.call("sell_factor"))])
	print("%s places (site m): Bay E spot %s, scale %s, bench %s, bin %s, free spot %s" % [TAG, _v2(bay.stand_point()), _v2(dp.global_position), _v2(w.call("bench_pos")), _v2(Objectives.bin_point(w)), str(spot_free)])
	EventBus.cube_cashed.connect(func(v: BigNum, _p2: Vector3) -> void: sales.append(v.to_float()))
	if crew:
		last_bales = crew.bales.size()
	_watch_unloads()
	_snap("start")
	# --- 1. Three sales ---
	var each: float = ceilf(cost / 3.0 / maxf(0.05, float(dp.call("sell_factor"))) * 1.05)
	for i: int in 3:
		await _stand_free()
		_spawn_bale(each + i)
		await _secs(0.5)
		await _press("sale %d: pick up" % (i + 1))
		await _sell("sale %d" % (i + 1))
	print("%s after three sales: cubes %.1f (Scoopie needs %.0f): %s" % [TAG, _cubes(), cost, "enough" if _cubes() >= cost else "SHORT"])
	if _cubes() < cost:
		notes.append("three sales paid %.1f, short of %.0f: topped up (forced)" % [_cubes(), cost])
		GameState.add_currency("cubes", BigNum.from_float(cost - _cubes()))
	# --- 2. Fund one Scoopie at the Bay (empty hands) ---
	await _stand_bay()
	await _secs(0.5)
	await _press("fund: open the Bay")
	if not bay.is_open():
		faults.append("fund: E at the Bay with empty hands did not open it")
	else:
		var ld: Object = bay.screen.get("_panel")
		var items: Array = (ld.get("provider") as Callable).call() if ld else []
		var act: Callable
		for it: Dictionary in items:
			if str(it.get("id", "")) == "build_scoopie" and it.has("act"):
				act = it["act"]
		var r0: int = fl.robot_total()
		var c0: float = _cubes()
		var ok: bool = act.is_valid() and bool(act.call())
		await _secs(1.5)
		_event("fund: Bay row build_scoopie", "row act %s; robots %d -> %d, cubes %.1f -> %.1f, Bay screen open %s" % [str(ok), r0, fl.robot_total(), c0, _cubes(), str(bay.is_open())])
		if fl.robot_total() != r0 + 1:
			faults.append("fund: the Scoopie row did not build one robot (%d -> %d)" % [r0, fl.robot_total()])
		if bay.is_open():
			await _press_action("open_upgrades", "fund: close the Bay screen")
	await _secs(2.0)
	# --- 3. Carry two bales ---
	await _stand_free()
	for i: int in 2:
		_spawn_bale(50.0 + i)
		await _secs(0.5)
		await _press("carry: pick up bale %d" % (i + 1))
	if p.carried.size() != 2:
		faults.append("carry: two presses on two bales left %d in hand" % p.carried.size())
	# --- 4. Two presses at the Bay with two bales ---
	await _stand_bay()
	await _secs(0.6)
	for i: int in 2:
		await _press("Bay with bales, press %d" % (i + 1))
		await _secs(0.4)
		_snap("Bay with bales, %.1f s after press %d" % [0.6, i + 1])
	var lying: int = _loose_near(bay.stand_point(), 3.0)
	if p.carried.size() == 2 and lying == 0 and not bay.is_open():
		notes.append("Bay with two bales: press 1 set the top bale down at the Bay, press 2 picked the same bale up again; net nothing, the Bay never opened (each press did what its prompt said)")
	elif p.carried.size() == 0 and not bay.is_open():
		notes.append("Bay with two bales: both presses set a bale down at the Bay (%d lying), the Bay never opened" % lying)
	print("%s at the Bay after two presses: %d in hand, %d loose bales within 3 m of its E spot, screen open %s" % [TAG, p.carried.size(), lying, str(bay.is_open())])
	# --- 5. Unload: the rest to the scale; then whatever lies at the Bay, picked up and sold ---
	if bay.is_open():
		await _press_action("open_upgrades", "close the Bay screen")
	if not p.carried.is_empty():
		await _sell("unload what is in hand")
	await _stand_bay()
	await _secs(0.5)
	var round_: int = 0
	while _loose_near(bay.stand_point(), 3.0) > 0 and round_ < 3:
		round_ += 1
		await _press("unload: pick up what lies at the Bay (%d)" % round_)
		if p.carried.is_empty():
			break
		await _sell("unload: sell what lay at the Bay (%d)" % round_)
		await _stand_bay()
		await _secs(0.5)
	# --- 6. Control: empty hands, the Bay pressed twice ---
	await _stand_bay()
	await _secs(0.5)
	await _press("control: empty hands, Bay press 1")
	await _press("control: empty hands, Bay press 2")
	if bay.is_open():
		await _press_action("open_upgrades", "control: close the Bay screen")
	# --- 7. The Scoopie's own unloads (bales it drops), for 60 s at time scale 4 ---
	await _stand_free()
	Engine.time_scale = 4.0
	await _secs(60.0)
	Engine.time_scale = 1.0
	_snap("end")
	print("%s ---- %d events, sales %s, %d faults" % [TAG, n_ev, str(sales.map(func(v: float) -> String: return "%.1f" % v)), faults.size()])
	for n: String in notes:
		print("%s NOTE %s" % [TAG, n])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	print("%s %s" % [TAG, "PASS" if faults.is_empty() else "FAIL"])
	tree.quit(0)


func _rev() -> String:
	var out: Array = []
	OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "--short=8", "HEAD"], out)
	return str(out[0]).strip_edges() if not out.is_empty() else "?"


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _g(v: Vector2) -> Vector3:
	return so.globe.terrain.ground((sp.global_transform * Vector3(v.x, 0.0, v.y)).normalized())


func _v2(pv: Variant) -> String:
	if not pv is Vector3:
		return "none"
	var l: Vector3 = inv * (pv as Vector3)
	return "(%.1f, %.1f)" % [l.x, l.z]


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _secs(s: float) -> void:  # game seconds (time scale applies), watching robot unloads meanwhile
	var left: float = s
	while left > 0.0:
		await tree.create_timer(minf(0.1, left)).timeout
		left -= 0.1
		_watch_unloads()


func _place(pos: Vector3) -> String:
	var dp: Node3D = w.get("depot") as Node3D
	var marks: Dictionary = {"Bay": bay.stand_point() if bay else null, "scale": dp.global_position, "bench": w.call("bench_pos"), "bin": Objectives.bin_point(w)}
	var best: String = ""
	var bd: float = 4.0
	for k: String in marks:
		if marks[k] is Vector3 and (marks[k] as Vector3).distance_to(pos) < bd:
			bd = (marks[k] as Vector3).distance_to(pos)
			best = k
	return best if best != "" else "site %s" % _v2(pos)


func _beam() -> String:
	var wp: Waypoint = ob.waypoint
	if wp == null:
		return "no waypoint"
	var r: Variant = wp.get("_raw")
	var b: Variant = r if r is Vector3 else wp.get("_target")
	return _place(b) if b is Vector3 else "nothing"


func _hud_prompt() -> String:
	var hud: Node = w.get("hud")
	var pl: Variant = hud.get("_prompt") if hud else null
	return (pl as Label).text.replace("\n", " ") if pl is Label and (pl as Label).visible else ""


func _state() -> Dictionary:
	var fl: Fleet = w.get("fleet") as Fleet
	return {"carried": p.carried.size(), "bay_open": bay.is_open() if bay else false, "robots": fl.robot_total(),
		"cubes": _cubes(), "sold": sales.size(), "loose_near": _loose_near(p.global_position, 3.0), "crew_bales": crew.bales.size() if crew else -1}


func _target() -> String:
	var cur: Dictionary = ob.current()
	return "prompt '%s', HUD '%s', card %s%s, beam on %s" % [str(p.prompt), _hud_prompt(), str(cur.get("id", "-")), (" ('%s')" % ob.situation) if ob.situation != "" else "", _beam()]


func _snap(label: String) -> void:
	n_ev += 1
	print("%s #%d %s | TARGET %s | at %s | state %s" % [TAG, n_ev, label, _target(), _place(p.global_position), str(_state())])


func _event(label: String, what: String) -> void:
	n_ev += 1
	print("%s #%d %s | ACTUAL %s | then TARGET %s" % [TAG, n_ev, label, what, _target()])


func _diff(a: Dictionary, b: Dictionary) -> String:
	var out: Array[String] = []
	if int(b["carried"]) > int(a["carried"]):
		out.append("picked up %d (hand %d)" % [int(b["carried"]) - int(a["carried"]), int(b["carried"])])
	elif int(b["carried"]) < int(a["carried"]):
		out.append("put down %d (hand %d)" % [int(a["carried"]) - int(b["carried"]), int(b["carried"])])
	if bool(b["bay_open"]) != bool(a["bay_open"]):
		out.append("Bay screen %s" % ("OPENED" if b["bay_open"] else "closed"))
	if int(b["robots"]) != int(a["robots"]):
		out.append("robots %d -> %d" % [int(a["robots"]), int(b["robots"])])
	if int(b["sold"]) != int(a["sold"]):
		out.append("sold %d" % (int(b["sold"]) - int(a["sold"])))
	if absf(float(b["cubes"]) - float(a["cubes"])) > 0.01:
		out.append("cubes %+.1f" % (float(b["cubes"]) - float(a["cubes"])))
	return ", ".join(out) if not out.is_empty() else "NOTHING changed"


func _expect(prompt: String, before: Dictionary, after: Dictionary) -> String:
	match prompt:
		"pick_up":
			return "" if int(after["carried"]) > int(before["carried"]) else "prompt said pick up"
		"place":
			return "" if int(after["carried"]) < int(before["carried"]) else "prompt said place"
	if "Bot Bay" in prompt:
		return "" if bool(after["bay_open"]) or bool(before["bay_open"]) else "prompt said open the Bot Bay"
	return ""


func _press(label: String) -> void:
	_snap(label + " (before E)")
	var pr: String = str(p.prompt)
	if pr == "":
		pr = _hud_prompt()
	var a: Dictionary = _state()
	await _press_action("interact", "")
	await _secs(0.6)
	var b: Dictionary = _state()
	var d: String = _diff(a, b)
	_event(label + " (E)", d)
	var miss: String = _expect(pr, a, b)
	if miss != "":
		faults.append("%s: %s but E did: %s" % [label, miss, d])


func _press_action(action: String, label: String) -> void:
	var ev: InputEvent = null
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			ev = e.duplicate()
			break
	if ev == null:
		print("%s no key for %s" % [TAG, action])
		return
	await tree.physics_frame
	(ev as InputEventKey).pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	for k: int in 6:
		await tree.physics_frame
	var up: InputEventKey = ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	for k: int in 3:
		await tree.physics_frame
	if label != "":
		await _secs(0.5)
		_event(label, "Bay screen open %s" % str(bay.is_open()))


func _stand_at(pos: Vector3, look: Vector3) -> void:
	var gp: Vector3 = so.globe.terrain.ground(pos.normalized())
	var up: Vector3 = gp.normalized()
	var fwd: Vector3 = look - gp
	fwd = (fwd - up * fwd.dot(up)).normalized()
	p.place_on_sphere(gp, fwd)
	await _secs(0.3)


func _stand_free() -> void:
	await _stand_at(_g(spot_free), _g(spot_free + Vector2(0.0, 3.0)))


func _stand_bay() -> void:
	var at: Vector3 = bay.stand_point()
	await _stand_at(at, bay.global_position)


func _spawn_bale(value: float) -> void:
	var c := JunkCube.create(BigNum.from_float(value), SphereBales.bale_info(10.0))
	w.call("add_cube", c)
	var u: Vector3 = p.global_position.normalized()
	var f: Vector3 = p.forward()
	var at: Vector3 = so.globe.terrain.ground((p.global_position + f * 1.1).normalized())
	c.global_position = at + u * (c.size * 0.5 + 0.05)
	made.append(c)
	print("%s   (FORCED) a %.0f bale made in front of Lumi at %s" % [TAG, value, _v2(at)])


func _loose_near(pos: Vector3, r: float) -> int:
	var n: int = 0
	for nd: Node in tree.get_nodes_in_group("junk_cube"):
		var c: JunkCube = nd as JunkCube
		if c and is_instance_valid(c) and not c.carried and not c.claimed and c.global_position.distance_to(pos) < r:
			n += 1
	return n


func _sell(label: String) -> void:
	var dp: Node3D = w.get("depot") as Node3D
	var a: Dictionary = _state()
	await _stand_at(dp.global_position, dp.global_position + dp.global_basis.x)
	var t: float = 0.0
	while not p.carried.is_empty() and t < 12.0:
		await _secs(0.2)
		t += 0.2
	await _secs(1.5)
	var b: Dictionary = _state()
	_event(label + " (on the scale, FORCED stand)", _diff(a, b))
	if int(b["carried"]) > 0:
		faults.append("%s: %d bales still in hand after 12 s on the scale" % [label, int(b["carried"])])


func _watch_unloads() -> void:
	if crew == null:
		return
	var n: int = crew.bales.size()
	if n > last_bales:
		_event("UNLOAD: a robot dropped a bale (crew bales %d -> %d)" % [last_bales, n], "robot unload; Lumi at %s, hand %d" % [_place(p.global_position), p.carried.size()])
	last_bales = n
