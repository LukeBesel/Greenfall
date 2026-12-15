extends RefCounted
## Q12 (issue #98): the home yard of the planet being played, at night, from the play camera, at
## its key E spots (workbench, bin, rocket pad), first as the game is at the start (no Glim: Lumi's
## own lamp, OrbitDay.add_lamp), then with Glim found at his first lantern tier (the game removes
## Lumi's lamp then), then with the lantern at its top tier. A day frame of each spot is the
## reference. Each frame is listed with where the spot lands on screen ([q12] shot lines) so
## tools/claude/q12_stats.py can measure the spot against its surround.
##   --q12-out=/abs/prefix   frames: PREFIX_<spot>_<variant>.png
##   --q12-list              list the stations round the home pad and quit (headless is fine)
##   --q12-stage=0|2         0: the yard as landed (default); 2: shack, generator and lamps built
##   --q12-settle=S          wall seconds before each frame (default 4)

const TAG: String = "[q12]"
const PLAY_DIST: float = 6.2  # SphereCam.distance default
const PLAY_PITCH: float = -0.32  # SphereCam.pitch default
## Lumi walks up to the spot: STAND_M short of it, turned YAW_OFF off it, so the spot stands
## beside him in the frame rather than behind his body (straight on, he hides most of it).
const STAND_M: float = 4.5
const YAW_OFF: float = 0.6  # radians (34 degrees)

var tree: SceneTree
var so: SliceOrbit
var w: Node
var args: Dictionary = {}


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for k: int in 900:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	if so == null:
		print("%s FAIL no SliceOrbit" % TAG)
		tree.quit(2)
		return
	w = so.w
	for k: int in 900:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active() and not Loader.active:
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(6.0).timeout
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var sm: SiteManager = so.sites.sm
	print("%s planet %s, glim found %s, lamp %s, paused %s" % [TAG, sm.planet_id, str(Glim.is_found()), str(so.day.lamp != null), str(tree.paused)])
	if tree.paused and args.has("q12-unpause"):  # --planet-start: something holds the tree paused (see q12.md)
		_who_paused()
		tree.paused = false
	var sky0: SkyDirector = w.get("sky_director") as SkyDirector
	print("%s look: night_dark %.2f, WorldLook %s, grade %s" % [TAG, sky0.night_dark if sky0 else -1.0, str(WorldLook.current().get("type", "-")), str(sky0.grade.keys()) if sky0 else "-"])
	var wlv: Node = (w as Node).get_node_or_null("WorldLookView")
	if wlv:
		print("%s WorldLookView look night_dark %s, grade keys %s" % [TAG, str((wlv.get("look") as Dictionary).get("night_dark", "-")), str(((wlv.get("look") as Dictionary).get("grade", {}) as Dictionary).keys())])
	# --q12-look: hand the world look's night_dark (Long Nights) to SkyDirector, as WorldLookView._setup
	# meant to (on the globe it runs before OrbitLayers makes the SkyDirector and finds none; q12.md).
	# The grade is left alone: the planets' env scripts set their own.
	if args.has("q12-look") and wlv and sky0:
		sky0.night_dark = float((wlv.get("look") as Dictionary).get("night_dark", 0.0))
		print("%s look applied: night_dark %.2f" % [TAG, sky0.night_dark])
	var st: Array[Dictionary] = _stations()
	for s: Dictionary in st:
		print("%s station %s '%s' at pad-local %s r %.1f" % [TAG, s["name"], s["what"], str(_local(s["pos"]).snapped(Vector3.ONE * 0.1)), float(s["r"])])
	if args.has("q12-list"):
		var sky: SkyDirector = w.get("sky_director") as SkyDirector
		var t0: float = sky.time_of_day if sky else -1.0
		await tree.create_timer(3.0).timeout
		print("%s list: time_scale %.2f, slices %d, sky %s t %.4f -> %.4f, sky processing %s, w processing %s" % [TAG, Engine.time_scale,
			tree.root.find_children("*", "SliceOrbit", true, false).size(), str(sky), t0, sky.time_of_day if sky else -1.0,
			str(sky.can_process()) if sky else "-", str((w as Node).can_process())])
		tree.quit(0)
		return
	if int(args.get("q12-stage", "0")) >= 2:
		for id: String in ["shack", "generator", "lamps"]:
			if not YardBuilds.built(id):
				YardBuilds.mark_built(id)
				YardBuilds.events.built.emit(id)
		for r: Node in w.get_children():
			if r is MachineReveal:
				r.queue_free()
		await tree.create_timer(4.0).timeout
	var spots: Array[Dictionary] = _key_spots(st)
	var prefix: String = str(args.get("q12-out", "/tmp/q12/x"))
	DirAccess.make_dir_recursive_absolute(prefix.get_base_dir())
	# Variant 1: day reference, 2: night as at the start (no Glim), 3: Glim tier 0, 4: Glim top tier.
	_time(0.5)
	await _shoot_all(spots, prefix, "day")
	_time(0.0)
	await _shoot_all(spots, prefix, "night_noglim")
	# --q12-lamp=E: Lumi's lamp at energy E (OrbitDay.add_lamp's night value is 2.2, but OrbitDay's
	# _process, which set it, is switched off once SkyDirector runs: the lamp stays at Godot's 1.0).
	if args.has("q12-lamp") and so.day.lamp:
		so.day.lamp.light_energy = float(args["q12-lamp"])
		await _shoot_all(spots, prefix, "night_lamp")
	if not Glim.is_found():
		Glim.set_found(true)
	var gd: GlimDirector = GlimDirector.of(w)
	if gd:
		(Glim.st()["tiers"] as Dictionary)["light"] = 0
		gd.call("_spawn", false)
		gd.refresh()
	await tree.create_timer(2.0).timeout
	_lights("glim t0")
	await _shoot_all(spots, prefix, "night_glim0")
	(Glim.st()["tiers"] as Dictionary)["light"] = Glim.max_tier("light")
	if gd:
		gd.refresh()
	await _shoot_all(spots, prefix, "night_glim3")
	print("%s DONE" % TAG)
	tree.quit(0)


## The screens and cards standing open when the tree is found paused. A campaign arrival
## (--planet-start) opens the planet's story document (DocumentView): with --q12-unpause it is closed.
func _who_paused() -> void:
	for d: Node in tree.root.find_children("*", "", true, false):
		if not d is DocumentView or not bool(d.get("is_open")):
			continue
		print("%s   paused with document %s open" % [TAG, str(d.get_path()).right(90)])
		if args.has("q12-unpause") and d.has_method("close_doc"):
			d.call("close_doc")
	for n: Node in tree.root.find_children("*", "CanvasItem", true, false):
		var c: CanvasItem = n
		if c.is_visible_in_tree() and (c.process_mode == Node.PROCESS_MODE_ALWAYS or c.process_mode == Node.PROCESS_MODE_WHEN_PAUSED) and c.get_parent() is CanvasLayer:
			print("%s   paused with %s open" % [TAG, str(c.get_path()).right(90)])


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _local(p: Vector3) -> Vector3:
	return so.sites.sm.prefab(0).global_transform.affine_inverse() * p if so.sites.sm.prefab(0) else p


## Every station round the home pad: the Interactables registry and the workbench.
func _stations() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pad: Vector3 = so.sites.sm.pad_xf(0).origin
	var ia: Interactables = w.get("interactables") as Interactables
	for e: Dictionary in ia._items:
		var nv: Variant = e["node"]
		if not is_instance_valid(nv):
			continue
		var n: Node3D = nv
		if not n.is_inside_tree() or n.global_position.distance_to(pad) > 45.0:
			continue
		var pr: Variant = e["prompt"]
		var what: String = (str((pr as Callable).call()) if pr is Callable else str(pr)).strip_edges()
		var nm: String = (str(n.get_parent().name) + "/" if n.get_parent() else "") + str(n.name)
		out.append({"pos": n.global_position, "r": float(e["r"]), "name": nm, "what": what, "vis": n.is_visible_in_tree()})
	if so.has_method("bench_position"):
		out.append({"pos": so.bench_position(), "r": SliceOrbit.BENCH_RANGE, "name": "Workbench", "what": "workbench", "vis": true})
	out.append({"pos": so.sites.sm.pad_xf(0).origin, "r": 0.0, "name": "PadCentre", "what": "pad", "vis": true})
	return out


## bench, bin, pad: the first station whose name matches each (override: --q12-bin=Name etc.).
func _key_spots(st: Array[Dictionary]) -> Array[Dictionary]:
	var want: Dictionary = {
		"bench": str(args.get("q12-bench", "Workbench")),
		"bin": str(args.get("q12-bin", "Depot|Bin|Scale")),
		"pad": str(args.get("q12-pad", "RocketSpot|PadCentre")),
	}
	var out: Array[Dictionary] = []
	for key: String in ["bench", "bin", "pad"]:
		var found: Dictionary = {}
		for pat: String in str(want[key]).split("|"):
			for s: Dictionary in st:
				if str(s["name"]).containsn(pat):
					found = s
					break
			if not found.is_empty():
				break
		if found.is_empty():
			print("%s no %s spot found" % [TAG, key])
			continue
		var d: Dictionary = found.duplicate()
		d["key"] = key
		out.append(d)
		print("%s spot %s = %s at pad-local %s" % [TAG, key, d["name"], str(_local(d["pos"]).snapped(Vector3.ONE * 0.1))])
	return out


func _time(t: float) -> void:
	var sky: SkyDirector = w.get("sky_director") as SkyDirector
	var patch: Patch = w.get("patch")
	if sky:
		sky.time_of_day = t
		sky.spin = SkyDirector.spin_for_local_time(t, patch.global_position)
		sky.frozen = true


## Lumi STAND_M from the spot on the side toward the yard's middle (the pad; for the pad itself,
## toward the bench), facing YAW_OFF to one side of it; the play camera at its default arm and pitch.
## If the eye ends inside a collider or something solid stands between the eye and the spot, the
## next approach is tried (the other side, then the approach line turned 60 / 120 degrees).
func _stand(spot: Dictionary, spots: Array[Dictionary]) -> bool:
	var target: Vector3 = spot["pos"]
	var from: Vector3 = so.sites.sm.pad_xf(0).origin
	if str(spot["key"]) == "pad":
		for s: Dictionary in spots:
			if str(s["key"]) == "bench":
				from = s["pos"]
	var up: Vector3 = target.normalized()
	var dir: Vector3 = from - target
	dir = dir - up * dir.dot(up)
	if dir.length() < 0.5:
		dir = so.sites.sm.pad_xf(0).basis.z
		dir = dir - up * dir.dot(up)
	dir = dir.normalized()
	var tries: Array = [[0.0, 1.0], [0.0, -1.0], [1.05, 1.0], [-1.05, -1.0], [2.1, 1.0], [-2.1, -1.0], [PI, 1.0]]
	var why: String = ""
	for i: int in range(int(spot.get("try", 0)), tries.size()):
		var t: Array = tries[i]
		why = await _try_stand(spot, target, up, dir.rotated(up, float(t[0])), float(t[1]))
		if why == "":
			spot["try"] = i  # every variant of this spot is shot from the same approach
			if i > 0:
				print("%s %s: approach turned %.0f deg, side %+.0f" % [TAG, spot["key"], rad_to_deg(float(t[0])), float(t[1])])
			return true
		print("%s %s: approach %.0f deg side %+.0f rejected: %s" % [TAG, spot["key"], rad_to_deg(float(t[0])), float(t[1]), why])
	print("%s %s: no clear approach, last one kept" % [TAG, spot["key"]])
	return false


func _try_stand(spot: Dictionary, target: Vector3, up: Vector3, dir: Vector3, side: float) -> String:
	var globe: OrbitPlanet = so.get("globe")
	var patch: Patch = w.get("patch")
	var cam: SphereCam = so.get("cam")
	var at: Vector3 = globe.terrain.ground((target + dir * (STAND_M if str(spot["key"]) != "pad" else STAND_M + 1.5)).normalized())
	var look: Vector3 = target - at
	look = (look - up * look.dot(up)).normalized().rotated(up, YAW_OFF * side)
	patch.place_on_sphere(at, look)
	cam.distance = PLAY_DIST
	cam.pitch = PLAY_PITCH
	cam.reset_frame(look)
	cam.snap()
	for k: int in 6:
		await tree.physics_frame
	cam.snap()
	await tree.process_frame
	var eye: Vector3 = cam.camera.global_position
	var space: PhysicsDirectSpaceState3D = (w as Node3D).get_world_3d().direct_space_state
	var pq := PhysicsPointQueryParameters3D.new()
	pq.position = eye
	pq.collision_mask = PhysLayers.WORLD | PhysLayers.PROP | PhysLayers.MOUND
	var inside: Array = space.intersect_point(pq, 4)
	if not inside.is_empty():
		return "eye inside %s" % str((inside[0]["collider"] as Node).name)
	# The ground and buildings are one-sided trimeshes (a point query never finds the eye inside them):
	# a ray from Lumi's head out to the eye shows an eye that went through something.
	var head: Vector3 = patch.global_position + up * 1.0
	var bq := PhysicsRayQueryParameters3D.create(head, eye, PhysLayers.WORLD | PhysLayers.PROP | PhysLayers.MOUND, [patch.get_rid()])
	bq.hit_back_faces = true
	var hb: Dictionary = space.intersect_ray(bq)
	if not hb.is_empty():
		return "%s between Lumi and the eye" % str((hb["collider"] as Node).name)
	var centre: Vector3 = target + up * (0.1 if str(spot["key"]) == "pad" else 0.7)
	var rq := PhysicsRayQueryParameters3D.create(eye, centre, PhysLayers.WORLD | PhysLayers.PROP | PhysLayers.MOUND, [patch.get_rid()])
	var hit: Dictionary = space.intersect_ray(rq)
	if not hit.is_empty() and (hit["position"] as Vector3).distance_to(centre) > 1.6:
		return "%s between eye and spot (%.1f m short of it)" % [str((hit["collider"] as Node).name), (hit["position"] as Vector3).distance_to(centre)]
	if cam.camera.is_position_behind(centre):
		return "spot behind the camera"
	# A thin sheet with no collider (yard dressing) can put the eye against its face: a small mesh
	# whose box holds the eye rejects the approach too.
	for n: Node in tree.root.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n
		if not g.is_visible_in_tree() or patch.is_ancestor_of(g) or str(g.get_path()).contains("Glim"):
			continue
		var bx: AABB = g.global_transform * g.get_aabb()
		if bx.get_longest_axis_size() < 12.0 and bx.grow(0.3).has_point(eye):
			return "eye against %s (no collider, box %s)" % [str(g.get_path()).right(70), str(g.get_aabb().size.snapped(Vector3.ONE * 0.1))]
	if args.has("q12-eye-debug"):
		print("%s %s eye at pad-local %s, Lumi at %s" % [TAG, spot["key"], str(_local(eye).snapped(Vector3.ONE * 0.1)), str(_local(at).snapped(Vector3.ONE * 0.1))])
		for n: Node in tree.root.find_children("*", "GeometryInstance3D", true, false):
			var gi: GeometryInstance3D = n
			if gi.is_visible_in_tree() and (gi.global_transform * gi.get_aabb()).grow(0.2).has_point(eye):
				print("%s   eye inside the box of %s (%s)" % [TAG, str(gi.get_path()).right(90), str(gi.get_aabb().size.snapped(Vector3.ONE * 0.1))])
	return ""


func _shoot_all(spots: Array[Dictionary], prefix: String, variant: String) -> void:
	var settle: float = float(args.get("q12-settle", "4"))
	for s: Dictionary in spots:
		var cam: SphereCam = so.get("cam")
		var path: String = "%s_%s_%s.png" % [prefix, s["key"], variant]
		if tree.paused:
			print("%s %s %s: the tree is paused" % [TAG, s["key"], variant])
			_who_paused()
			if args.has("q12-unpause"):
				tree.paused = false
		while true:
			await _stand(s, spots)
			await tree.create_timer(settle).timeout
			cam.snap()
			await tree.create_timer(0.5).timeout
			if DisplayServer.get_name() == "headless":
				break
			await RenderingServer.frame_post_draw
			# A black frame: the eye is inside a mesh (the ground's underside). Try the next approach.
			var img: Image = tree.root.get_texture().get_image()
			img.resize(16, 9, Image.INTERPOLATE_BILINEAR)
			var mx: float = 0.0
			for y: int in 9:
				for x: int in 16:
					mx = maxf(mx, img.get_pixel(x, y).get_luminance())
			# Checked on the day frame only (it picks the approach every later variant keeps).
			if variant != "day" or mx > 0.15 or int(s.get("try", 0)) >= 6:
				break
			print("%s %s %s: black frame (max %.3f), next approach" % [TAG, s["key"], variant, mx])
			s["try"] = int(s.get("try", 0)) + 1
		if DisplayServer.get_name() != "headless":
			DevHooks.save_viewport(path)
		var c3: Camera3D = cam.camera
		var p: Vector3 = s["pos"]
		var up: Vector3 = p.normalized()
		var centre: Vector3 = p + up * (0.1 if str(s["key"]) == "pad" else 0.7)  # a station is about 0 .. 1.4 m tall; the pad is flat
		var sc: Vector2 = c3.unproject_position(centre)
		var edge: Vector2 = c3.unproject_position(centre + c3.global_basis.x * 0.9)
		var lumi: Vector2 = c3.unproject_position((w.get("patch") as Node3D).global_position + up * 0.6)
		var vp: Vector2 = Vector2(tree.root.get_visible_rect().size)
		var dist: float = c3.global_position.distance_to(centre)
		print("%s shot %s spot=%s variant=%s sx=%.0f sy=%.0f r=%.0f lx=%.0f ly=%.0f vw=%.0f vh=%.0f cam_d=%.1f behind=%s" % [
			TAG, path, s["key"], variant, sc.x, sc.y, (edge - sc).length(), lumi.x, lumi.y, vp.x, vp.y, dist, str(c3.is_position_behind(centre))])
		await tree.process_frame
	_lights(variant)


## The lights that reach the yard: Lumi's lamp, Glim's lantern, local lights within 20 m.
func _lights(variant: String) -> void:
	var patch: Node3D = w.get("patch")
	var near: Array[String] = []
	for l: Node in tree.root.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D:
			var dl: DirectionalLight3D = l
			if dl.is_visible_in_tree() and dl.light_energy > 0.001:
				near.append("%s(dir) e=%.2f" % [dl.name, dl.light_energy])
			continue
		var ll: Light3D = l
		if not ll.is_visible_in_tree():
			continue
		var d: float = ll.global_position.distance_to(patch.global_position)
		if d < 20.0:
			var rng: float = (ll as OmniLight3D).omni_range if ll is OmniLight3D else ((ll as SpotLight3D).spot_range if ll is SpotLight3D else 0.0)
			near.append("%s/%s e=%.2f range=%.1f d=%.1f" % [ll.get_parent().name, ll.name, ll.light_energy, rng, d])
	var env: Environment = (w as Node3D).get_world_3d().environment
	if env == null:
		var we: WorldEnvironment = tree.root.find_child("*WorldEnvironment*", true, false) as WorldEnvironment
		env = we.environment if we else null
	var amb: String = "amb=%.2f exp=%.2f" % [env.ambient_light_energy, env.tonemap_exposure] if env else "no env"
	print("%s lights %s: %s; %s" % [TAG, variant, amb, ", ".join(near)])
