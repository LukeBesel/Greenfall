extends RefCounted
## VD27 (issue #98): a crew bale that a Haul Bug has claimed is moved while the hauler is on its
## final approach. The start yard of Verdance, two Haul Bugs at the home base (spawned by the probe),
## one test bale at a time, a crew bale record like a Scoopie's (SphereCrew._drop_bale's fields).
## Trials:
##   control  the bale lies still: the hauler fetches it and sells it (calibrates the take distance).
##   nudge    3 m out, the cube is moved 1.5 m sideways (a bump; FORCED move of the cube).
##   shove    3 m out, the cube is moved across the street (FORCED teleport of the cube).
##   carry    3 m out, Lumi presses E for real (interact key), is put across the street with it
##            (FORCED teleport of Lumi, the bale in his arms) and presses the drop key for real.
##   race     Lumi presses E for real at trigger distances round the hauler's take distance, then is
##            put on the depot's scale (FORCED teleport) to sell what he holds.
## Logged per trial: who claimed it, when the claim / record went, where the hauler was when it took
## the bale (distance to the cube), the bale's end, every sale (crew bale_cashed and the Depot's
## EventBus.cube_cashed) and the wallet's change. A FAULT is two sales of one bale, a hauler taking a
## bale more than 3 m from it, or a bale lost (no sale and nothing left lying).
## Lines: [vd27] ...

const TAG: String = "[vd27]"

var tree: SceneTree
var so: SliceOrbit
var w: Node
var crew: SphereCrew
var args: Dictionary = {}
var sp: SitePrefab
var inv: Transform3D
var faults: Array[String] = []
var sales: Array = []  # [kind, value, t]
var t_now: float = 0.0
var spot_a := Vector2(6.0, -5.0)
var spot_b := Vector2.ZERO
var take_d0: float = -1.0
var n_trial: int = 0


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for k: int in 600:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	for k: int in 480:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(4.0).timeout
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	Camp.set_bench_ok(true)
	crew = (so.get("crews") as Object).get("crew") as SphereCrew
	if crew == null:
		print("%s FAIL no crew" % TAG)
		tree.quit(2)
		return
	sp = so.sites.sm.prefab(0)
	inv = sp.global_transform.affine_inverse()
	crew.bale_cashed.connect(func(v: float) -> void:
		sales.append(["hauler", v, t_now])
		print("%s   sale by a Haul Bug: %.2f at t %.2f" % [TAG, v, t_now]))
	EventBus.cube_cashed.connect(func(v: BigNum, _p: Vector3) -> void:
		sales.append(["depot", v.to_float(), t_now])
		print("%s   sale at the Depot (Lumi's): %.2f at t %.2f" % [TAG, v.to_float(), t_now]))
	# Across the street: the first free point of a few out of the yard, 12-16 m from A.
	var tr_: TargetReach = TargetReach.for_world(w, true, w.get("patch"))
	for c: Vector2 in [Vector2(2.0, -12.0), Vector2(-2.0, 16.0), Vector2(15.0, -6.0), Vector2(-14.0, -4.0)]:
		if tr_.why(_g(c).normalized()) == "" and tr_.reach(_g(c)) == "":
			spot_b = c
			break
	print("%s bale spot A %s, across the street B %s (site-local m); depot %s, sell factor %.3f" % [TAG, str(spot_a), str(spot_b), _v2((w.get("depot") as Node3D).global_position), float((w.get("depot") as Node).call("sell_factor"))])
	var nh: int = int(args.get("vd27-haulers", "2"))
	for k: int in nh:
		crew.spawn("haulbug", 1, crew.depot_of(crew.hub_cell), crew.hub_cell)
	print("%s %d Haul Bugs spawned at the home base (forced); robots now %d" % [TAG, nh, crew.units.size()])
	for k: int in 20:
		await tree.create_timer(0.5).timeout
	var only: String = str(args.get("vd27-only", "control,nudge,shove,carry,race"))
	for kind: String in ["control", "nudge", "shove", "carry"]:
		if only.contains(kind):
			await _trial(kind, 3.0)
	if only.contains("race"):
		var base: float = take_d0 if take_d0 > 0.0 else 1.0
		var n: int = int(args.get("vd27-races", "8"))
		for k: int in n:
			await _trial("race", base + 0.08 + 0.12 * k)
	print("%s ---- %d trials, %d faults" % [TAG, n_trial, faults.size()])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	print("%s %s" % [TAG, "PASS" if faults.is_empty() else "FAIL"])
	tree.quit(0)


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


func _v2(p: Vector3) -> String:
	var l: Vector3 = inv * p
	return "(%.2f, %.2f)" % [l.x, l.z]


func _flat(a: Vector3, b: Vector3) -> float:
	var la: Vector3 = inv * a
	var lb: Vector3 = inv * b
	return Vector2(la.x - lb.x, la.z - lb.z).length()


func _wallet() -> float:
	return (GameState.currencies.get("cubes", BigNum.from_float(0.0)) as BigNum).to_float()


func _press(action: String) -> void:
	var ev: InputEvent = null
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			ev = e.duplicate()
			break
	if ev == null:
		print("%s no key for %s" % [TAG, action])
		return
	(ev as InputEventKey).pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await tree.physics_frame
	await tree.physics_frame
	var up: InputEventKey = ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


func _rec(id: int) -> Dictionary:
	for b: Dictionary in crew.bales:
		if int(b["id"]) == id:
			return b
	return {}


func _haulers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: Dictionary in crew.units:
		if str(u["role"]) == "haul":
			out.append(u)
	return out


func _unit_pos(u: Dictionary) -> Vector3:
	if u["bot"] != null:
		return (u["bot"] as SphereBot).global_position
	return crew.surface.ground(crew.unit_dir(u))


func _settled() -> bool:
	var patch: Patch = w.get("patch") as Patch
	if not patch.carried.is_empty() or not crew.bales.is_empty():
		return false
	for u: Dictionary in _haulers():
		if not (u["carry"] as Array).is_empty() or int(u["bale"]) >= 0:
			return false
	return true


func _trial(kind: String, trig: float) -> void:
	n_trial += 1
	var patch: Patch = w.get("patch") as Patch
	# Quiet start: nothing carried, no bales, haulers empty.
	for k: int in 240:
		if _settled():
			break
		await tree.create_timer(0.5).timeout
	var value: float = 1000.0 + 37.0 * n_trial
	# A loose bale adopted by the crew (SphereBales.adopt: the record and its cube at once, as
	# for a bale Lumi leaves lying); the record pays value * the Depot's factor / trade mult.
	var cube0 := JunkCube.create(BigNum.from_float(value), SphereBales.bale_info(10.0))
	(w.get("_cubes_root") as Node).add_child(cube0)
	cube0.global_position = _g(spot_a) + _g(spot_a).normalized() * cube0.size * 0.5
	var id: int = crew.bale_view.adopt(cube0)
	# Lumi beside it, on the side away from the depot, facing it.
	var dp: Vector3 = (w.get("depot") as Node3D).global_position
	var la: Vector3 = inv * _g(spot_a)
	var ld: Vector3 = inv * dp
	var away: Vector2 = Vector2(la.x - ld.x, la.z - ld.z).normalized()
	var stand: Vector2 = spot_a + away * 1.3
	var fwd: Vector3 = _g(spot_a) - _g(stand)
	patch.place_on_sphere(_g(stand), (fwd - _g(stand).normalized() * fwd.dot(_g(stand).normalized())).normalized())
	sales.clear()
	var w0: float = _wallet()
	var t0: float = t_now
	var claimer: String = ""
	var t_claim: float = -1.0
	var t_act: float = -1.0
	var t_gone: float = -1.0
	var t_take: float = -1.0
	var take_line: String = ""
	var acted: bool = false
	var lumi_has: bool = false
	var last_cube := Vector3.ZERO
	var last_carry: Dictionary = {}
	for u: Dictionary in _haulers():
		last_carry[str(u["name"])] = (u["carry"] as Array).size()
	var sold_t: float = -1.0
	var stage: int = 0  # carry / race: 1 picked, 2 moved, 3 dropped / on the scale
	var stage_t: float = 0.0
	var notes: Array[String] = []
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	while t_now - t0 < 150.0:
		await tree.physics_frame
		t_now += dt
		var r: Dictionary = _rec(id)
		var cube: JunkCube = crew.bale_view.cube_of(id) if crew.bale_view else null
		if cube != null and not cube.carried:
			last_cube = cube.global_position
		elif not r.is_empty() and cube == null:
			last_cube = crew.surface.ground(r.get("dir", Vector3.ZERO))
		if r.is_empty() and t_gone < 0.0:
			t_gone = t_now - t0
		if not r.is_empty() and str(r["claimed"]) != "" and claimer == "":
			claimer = str(r["claimed"])
			t_claim = t_now - t0
		elif not r.is_empty() and claimer != "" and str(r["claimed"]) != claimer:
			notes.append("claim changed %s -> '%s' at %.2f s" % [claimer, str(r["claimed"]), t_now - t0])
			claimer = str(r["claimed"])
		# Takes: a hauler's load grew.
		for u: Dictionary in _haulers():
			var n: int = (u["carry"] as Array).size()
			var nm: String = str(u["name"])
			if n > int(last_carry.get(nm, 0)):
				var d: float = _flat(_unit_pos(u), last_cube) if last_cube != Vector3.ZERO else -1.0
				t_take = t_now - t0
				var holds: bool = cube != null and cube.carried or patch.carried.any(func(c: JunkCube) -> bool: return is_instance_valid(c) and absf(c.value.to_float() - value) < 0.01)
				take_line += "%s took a bale (load %s) at %.2f s, hauler at %s, %.2f m from the bale's last spot %s%s; " % [nm, str(u["carry"]), t_take, _v2(_unit_pos(u)), d, _v2(last_cube),
					", while Lumi HOLDS it" if holds else ""]
				if kind == "control" and take_d0 < 0.0:
					take_d0 = d
				if d > 3.0:
					faults.append("%s #%d: %s took the bale %.2f m from where it lay (%s)" % [kind, n_trial, nm, d, _v2(last_cube)])
			last_carry[nm] = n
		# The act, on the claimer's final approach.
		if not acted and claimer != "" and cube != null and not cube.carried:
			var cu: Dictionary = {}
			for u: Dictionary in _haulers():
				if str(u["name"]) == claimer:
					cu = u
			if not cu.is_empty() and str(cu["mode"]) == "to_bale":
				var d2: float = _flat(_unit_pos(cu), cube.global_position)
				if d2 < trig:
					acted = true
					t_act = t_now - t0
					match kind:
						"control":
							pass
						"nudge":
							var side: Vector2 = Vector2(-away.y, away.x)
							cube.global_position = _g(spot_a + side * 1.5) + _g(spot_a).normalized() * cube.size * 0.5
						"shove":
							cube.global_position = _g(spot_b) + _g(spot_b).normalized() * cube.size * 0.5
						"carry", "race":
							await _press("interact")
							t_now += dt * 2.0
							lumi_has = patch.carried.has(cube)
							stage = 1
							stage_t = t_now
					notes.append("act '%s' at %.2f s, claimer %.2f m from the cube%s" % [kind, t_act, d2, (", Lumi holds it: %s" % str(lumi_has)) if kind in ["carry", "race"] else ""])
		if kind == "carry" and stage == 1 and t_now - stage_t > 0.2:
			var pb: Vector3 = _g(spot_b + Vector2(0.0, 1.2))
			patch.place_on_sphere(pb, (_g(spot_b) - pb).normalized())
			stage = 2
			stage_t = t_now
		elif kind == "carry" and stage == 2 and t_now - stage_t > 0.5:
			await _press("drop")
			t_now += dt * 2.0
			stage = 3
			notes.append("dropped across the street at %.2f s (Lumi carries %d)" % [t_now - t0, patch.carried.size()])
		elif kind == "race" and stage == 1 and t_now - stage_t > 1.0:
			patch.place_on_sphere(dp + dp.normalized() * 0.3, (w.get("depot") as Node3D).global_basis.x)
			stage = 3
			notes.append("Lumi put on the depot's scale at %.2f s holding %d" % [t_now - t0, patch.carried.size()])
		if not sales.is_empty() and sold_t < 0.0:
			sold_t = t_now
		if sold_t > 0.0 and t_now - sold_t > 6.0 and _settled():
			break
	var dw: float = _wallet() - w0
	var n_s: int = sales.size()
	var left: int = 0
	for n: Node in tree.get_nodes_in_group("junk_cube"):
		var c: JunkCube = n
		if is_instance_valid(c) and absf(c.value.to_float() - value) < 0.01 and not c.claimed:
			left += 1
	print("%s trial #%d %s (trigger %.2f m): value %.0f, claimed by %s at %.2f s, record gone at %.2f s; %s sales %d %s, wallet %+.2f, bales of this value left lying %d%s" % [TAG, n_trial, kind, trig, value, claimer if claimer != "" else "nobody", t_claim, t_gone,
		take_line if take_line != "" else "no hauler took it; ", n_s, str(sales.map(func(s: Array) -> String: return "%s %.2f" % [s[0], s[1]])), dw, left, (" | " + "; ".join(notes)) if not notes.is_empty() else ""])
	if n_s > 1:
		faults.append("%s #%d (trigger %.2f m): one bale sold %d times %s, wallet %+.2f for a bale worth %.0f" % [kind, n_trial, trig, n_s, str(sales.map(func(s: Array) -> String: return "%s %.2f" % [s[0], s[1]])), dw, value])
	elif n_s == 0 and left == 0:
		faults.append("%s #%d: the bale was lost (no sale, nothing lying)" % [kind, n_trial])
	elif n_s == 0:
		notes.append("unsold, still lying")
		print("%s   trial #%d: not sold within 150 s, %d left lying" % [TAG, n_trial, left])
