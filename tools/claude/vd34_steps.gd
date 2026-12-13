extends RefCounted
## VD34 (issue #98): Lumi stands still against a bale, a second bale off to one side. A driver
## (a Haul Bug) takes the blocking bale. How long until Juno's guide light (the projected steps,
## systems/glim/glim_projection.gd + glim_route.gd) shows its first CLEAR step (a step not routed
## round a bale) again? The camera is never moved by the probe (no look input, no camera calls).
## Juno's projected steps are in 56b6e46e only; on c11b84d9 the probe says so and stops.
## Trials:
##   driver   one Haul Bug (spawned by the probe, FORCED) fetches the blocking bale, made a crew
##            bale with SphereBales.adopt (FORCED); the side bale stays Lumi's own loose bale.
##   hold=H   the blocking bale is taken away (FORCED teleport 40 m off) after Lumi has stood H s
##            (the light shows for SHOW_S 2.65 s and repeats every REPEAT_S 6.8 s, its age paused
##            while the first step is out of view).
## Logged per trial: the detour seen before the take (first step's angle off the clear heading),
## the take time, the first frame the light is on with a clear first step, and the delay.
## FORCED: tutorial done, Juno found (--glim), bales made by the probe, Lumi placed.
## Lines: [vd34] ...

const TAG: String = "[vd34]"

var tree: SceneTree
var args: Dictionary = {}
var so: SliceOrbit
var w: Node
var p: Patch
var sp: SitePrefab
var inv: Transform3D
var proj: MeshInstance3D
var route: RefCounted
var crew: SphereCrew
var faults: Array[String] = []
var results: Array[String] = []
var clear_dir := Vector3.ZERO
var stand := Vector2(6.0, -5.0)


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	print("%s revision %s" % [TAG, _rev()])
	if not ResourceLoader.exists("res://systems/glim/glim_projection.gd"):
		print("%s NOT IN SNAPSHOT: no Juno guide light (systems/glim/glim_projection.gd) and no bale-aware route (glim_route.gd) in this revision; nothing to time" % TAG)
		tree.quit(0)
		return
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
	sp = so.sites.sm.prefab(0)
	inv = sp.global_transform.affine_inverse()
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	Glim.set_found(true)
	var cr: Variant = so.get("crews")
	crew = (cr as Object).get("crew") as SphereCrew if cr != null else null
	for k: int in 40:
		proj = _find_proj(w)
		if proj:
			break
		await tree.create_timer(0.5).timeout
	if proj == null:
		print("%s FAIL no guide light node (Juno not spawned?)" % TAG)
		tree.quit(1)
		return
	route = proj.get("_route")
	var ob: Objectives = w.get("objectives")
	if not ob.revealed:
		ob.call("_reveal")  # FORCED: the brief's end, as its 30 s timer does
		await tree.create_timer(2.0).timeout
	if not ob.guide_target() is Vector3:
		p.compartment.add("metal", p.capacity())  # FORCED: a full chest, so the card's step points at the bin
		await tree.create_timer(2.0).timeout
		print("%s FORCED: chest filled (%.1f / %.1f) for a guide target" % [TAG, p.compartment.fill, p.capacity()])
	var tut: Variant = w.get("tutorial")
	if tut:
		(tut as Object).set("step", Tutorial.STEPS.size())  # FORCED: the restart checklist done
	print("%s guide gates: guide_off %s revealed %s hold %s found %s modal %s tut_done %s value %s/%s waypoint %s target_hex %d step_target %s" % [TAG, str(ob.guide_off()), str(ob.revealed), str(ob.get("_hold")), str(Glim.is_found()),
		str(w.call("any_modal_open")), str((tut as Object).call("done")) if tut else "-", str(ob.value_of(ob.current())), str(ob.target_of(ob.current())), _v2(ob.waypoint_target()), ob.target_hex, str(ob.step_target(ob.current()))])
	print("%s guide light found; step %s, guide target %s, SHOW_S %.2f REPEAT_S %.2f CHECK_S %.2f, Route.STEP_M %.2f" % [TAG, str(ob.current().get("id", "-")), _v2(ob.guide_target()),
		float(proj.get("SHOW_S")), float(proj.get("REPEAT_S")), float(proj.get("CHECK_S")), float(route.get("STEP_M"))])
	# The clear heading: Lumi on the spot, no bales, one gesture.
	await _stand_here()
	var first: Variant = await _wait_first(9.0)
	if not first is Vector3:
		print("%s FAIL no guide step shown with no bales (target %s, visible %s, marks %d, covered %s)" % [TAG, _v2(ob.guide_target()), str(proj.visible), (proj.get("_marks") as Array).size(), str(proj.call("_covered"))])
		tree.quit(1)
		return
	clear_dir = _flatdir(first - p.global_position)
	print("%s clear heading with no bales: first step %s, %.2f m from Lumi at %s" % [TAG, _v2(first), _flat(first, p.global_position), _v2(p.global_position)])
	var only: String = str(args.get("vd34-only", "driver,hold"))
	# Hold trials first: once a Haul Bug works here it adopts loose bales near Lumi by itself.
	if only.contains("hold"):
		for a: float in [0.5, 2.0, 4.0, 7.0, 10.0]:
			await _trial("hold", a)
	if only.contains("driver"):
		await _trial("driver", -1.0)
	print("%s ---- %d trials" % [TAG, results.size()])
	for r: String in results:
		print("%s RESULT %s" % [TAG, r])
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


func _find_proj(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D and n.name == "GuideLight" and n.get("_route") != null:
		return n
	for c: Node in n.get_children():
		var r: MeshInstance3D = _find_proj(c)
		if r:
			return r
	return null


func _g(v: Vector2) -> Vector3:
	return so.globe.terrain.ground((sp.global_transform * Vector3(v.x, 0.0, v.y)).normalized())


func _v2(pv: Variant) -> String:
	if not pv is Vector3:
		return "none"
	var l: Vector3 = inv * (pv as Vector3)
	return "(%.2f, %.2f)" % [l.x, l.z]


func _flat(a: Vector3, b: Vector3) -> float:
	return (a - b).slide(b.normalized()).length()


func _flatdir(v: Vector3) -> Vector3:
	return v.slide(p.global_position.normalized()).normalized()


func _stand_here() -> void:
	var at: Vector3 = _g(stand)
	var ob: Objectives = w.get("objectives")
	var tgt: Variant = ob.guide_target()
	var look: Vector3 = (tgt as Vector3) if tgt is Vector3 else _g(stand + Vector2(0, 3))
	var up: Vector3 = at.normalized()
	var fwd: Vector3 = (look - at).slide(up).normalized()
	p.place_on_sphere(at, fwd)
	for k: int in 30:
		await tree.physics_frame


## The light's first step while the light is on (null if none within `secs`).
func _wait_first(secs: float) -> Variant:
	var t0: int = Time.get_ticks_msec()
	var last: String = ""
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		await tree.process_frame
		var marks: Array = proj.get("_marks")
		if args.has("vd34-trace"):
			var st: String = "vis %s marks %d hit %s turning %s blocked %s" % [str(proj.visible), marks.size(), str(proj.get("_hit") != null), str(proj.get("_turning")), str(route.get("_blocked_from") != Vector3.INF)]
			if st != last:
				last = st
				print("%s   trace %.2f s age %.2f: %s%s" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0, float(proj.get("_age")), st, (" first %s %.0f deg" % [_v2((marks[0] as Transform3D).origin), _angle((marks[0] as Transform3D).origin)]) if not marks.is_empty() and clear_dir != Vector3.ZERO else ""])
		if proj.visible and not marks.is_empty():
			return (marks[0] as Transform3D).origin
	return null


func _angle(first: Vector3) -> float:
	return rad_to_deg(clear_dir.signed_angle_to(_flatdir(first - p.global_position), p.global_position.normalized()))


func _bale(at: Vector3, value: float) -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(value), SphereBales.bale_info(10.0))
	w.call("add_cube", c)
	c.global_position = at + at.normalized() * (c.size * 0.5 + 0.02)
	return c


func _trial(kind: String, age: float) -> void:
	var label: String = kind if age < 0.0 else "hold=%.1fs" % age
	await _stand_here()
	var lumi: Vector3 = p.global_position
	var up: Vector3 = lumi.normalized()
	var side: Vector3 = up.cross(clear_dir).normalized()
	var r: float = Patch.BODY_R
	var block_at: Vector3 = so.globe.terrain.ground((lumi + clear_dir * (r + 0.42)).normalized())
	var side_at: Vector3 = so.globe.terrain.ground((lumi + side * 1.6 + clear_dir * 0.4).normalized())
	var bval: float = 900.0 + results.size()
	var blocker: JunkCube = _bale(block_at, bval)
	var other: JunkCube = _bale(side_at, 800.0 + results.size())
	for k: int in 20:
		await tree.physics_frame
	# Make the light start a fresh gesture with the bales in place (as guide_spoke does).
	proj.set("_age", 0.0)
	proj.set("_check", 0.0)
	(proj.get("_marks") as Array).clear()
	var first: Variant = await _wait_first(8.0)
	var detour: String = "no light within 8 s (now: visible %s, marks %d, hit %s, turning %s, age %.2f, blocked_from set %s, covered %s)" % [str(proj.visible), (proj.get("_marks") as Array).size(), str(proj.get("_hit")), str(proj.get("_turning")), float(proj.get("_age")), str(route.get("_blocked_from") != Vector3.INF), str(proj.call("_covered"))]
	if first is Vector3:
		detour = "first step %.0f deg off the clear heading, %.2f m out, route blocked_from set %s" % [_angle(first), _flat(first, lumi), str(route.get("_blocked_from") != Vector3.INF)]
	print("%s [%s] Lumi still at %s against bale %.0f (%.2f m centre to centre), side bale %.0f at %.2f m; before the take: %s" % [TAG, label, _v2(lumi), bval, _flat(block_at, lumi), other.value.to_float(), _flat(side_at, lumi), detour])
	var id: int = -1
	var hauler: Dictionary = {}
	if kind == "driver":
		id = crew.bale_view.adopt(blocker)
		for u: Dictionary in crew.units:
			if str(u.get("role", "")) == "haul":
				hauler = u
		var fresh: bool = hauler.is_empty()
		if fresh:
			hauler = crew.spawn("haulbug", 1, crew.depot_of(crew.hub_cell), crew.hub_cell)
		print("%s [%s] FORCED: bale %.0f made a crew bale (id %d); Haul Bug %s %s" % [TAG, label, bval, id, str(hauler.get("name", "?")), "spawned at the home depot" if fresh else "(the one already working)"])
	else:
		await tree.create_timer(age).timeout
	# Wait for the take.
	var t_take: int = -1
	var t0: int = Time.get_ticks_msec()
	var took: String = ""
	if kind == "hold":
		blocker.global_position = _g(stand + Vector2(0, 40))
		t_take = Time.get_ticks_msec()
		took = "FORCED move 40 m after %.1f s standing (light vis %s, gesture age %.2f s, turning %s)" % [age, str(proj.visible), float(proj.get("_age")), str(proj.get("_turning"))]
	else:
		var lastst: String = ""
		var t_col: int = -1
		while Time.get_ticks_msec() - t0 < 120000:
			await tree.process_frame
			var rec: Dictionary = {}
			for b: Dictionary in crew.bales:
				if int(b["id"]) == id:
					rec = b
			var cube: JunkCube = crew.bale_view.cube_of(id) if crew.bale_view else null
			var hd: float = _flat(_unit_pos(hauler), block_at)
			var col: bool = _collider_at(block_at)
			if not col and t_col < 0:
				t_col = Time.get_ticks_msec()
			var stt: String = "record %s claimed '%s', cube %s, collider at the spot %s, hauler %s" % [str(not rec.is_empty()), str(rec.get("claimed", "")), "none" if cube == null else ("carried" if cube.carried else "lying"), str(col), str(hauler.get("mode", "?"))]
			if stt != lastst:
				lastst = stt
				print("%s   [%s] %.2f s: %s, hauler %.2f m away, light vis %s marks %d" % [TAG, label, (Time.get_ticks_msec() - t0) / 1000.0, stt, hd, str(proj.visible), (proj.get("_marks") as Array).size()])
			if rec.is_empty() or not col:
				t_take = Time.get_ticks_msec()
				took = "%s %.1f s after the hand-over (hauler %.2f m from the spot), gesture age %.2f s, Lumi moved %.2f m" % ["record gone (taken)" if rec.is_empty() else "collider gone while the record stays", (t_take - t0) / 1000.0, hd, float(proj.get("_age")), _flat(p.global_position, lumi)]
				break
		if t_take < 0:
			faults.append("%s: no driver took the blocking bale in 120 s" % label)
	if t_take < 0:
		results.append("%s: not taken" % label)
		await _clean([other])
		return
	# First frame with the light on and a clear first step.
	var t_clear: int = -1
	var ang: float = 0.0
	var how: String = ""
	var ages: Array[String] = []
	while Time.get_ticks_msec() - t_take < 15000:
		await tree.process_frame
		var marks: Array = proj.get("_marks")
		if proj.visible and not marks.is_empty():
			var f: Vector3 = (marks[0] as Transform3D).origin
			var a2: float = _angle(f)
			if route.get("_blocked_from") == Vector3.INF and absf(a2) < 20.0:
				t_clear = Time.get_ticks_msec()
				ang = a2
				how = "gesture age %.2f s" % float(proj.get("_age"))
				break
	var dt: float = (t_clear - t_take) / 1000.0 if t_clear > 0 else -1.0
	var moved: float = _flat(p.global_position, lumi)
	var line: String = "%s: %s; first clear step %s (%s, %.0f deg off the clear heading); Lumi moved %.2f m in all" % [label, took,
		("%.2f s after the take" % dt) if dt >= 0.0 else "NOT within 15 s", how, ang, moved]
	print("%s [%s] %s" % [TAG, label, line])
	results.append(line)
	if dt < 0.0:
		faults.append("%s: no clear first step within 15 s of the take" % label)
	await _clean([blocker, other])


func _clean(list: Array) -> void:
	for c: Variant in list:
		if is_instance_valid(c) and c is JunkCube and not (c as JunkCube).carried:
			(c as JunkCube).queue_free()
	for k: int in 30:
		await tree.physics_frame


func _unit_pos(u: Dictionary) -> Vector3:
	if u.get("bot") != null and is_instance_valid(u["bot"]):
		return (u["bot"] as Node3D).global_position
	return crew.surface.ground(crew.unit_dir(u))


func _collider_at(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.25
	q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, at + at.normalized() * 0.35)
	q.collision_mask = PhysLayers.CUBE
	return not p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
