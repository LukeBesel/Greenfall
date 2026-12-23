extends SceneTree
## Dev, rendered: a film strip of each robot at its real job on the real globe, a few pictures a second,
## for judging how it drives, digs, carries and stands. Also measures each strip: how high every wheel
## hangs over (or cuts into) the drawn ground, sideways sliding and the turn rate.
##   godot --path . --resolution 1920x1080 --fixed-fps 30 -s tools/robot_film.gd -- --fresh --quality=2 \
##     --orbit --no-intro --no-hud --film-out=/abs/dir/a "--film=scoopie:0:work;haulbug:1:haul;skimmer:0:work"
##   --film=TYPE:TIER:WHAT[:ROLE];...   WHAT: drive, work, plant, water, haul (from the first bale on), unload, idle,
##                      or sled (Lumi rides: TYPE sled, TIER 1 to 3)
##   --film-shots=12    pictures a strip (4 across)
##   --film-every=0.3   game seconds between them
##   --film-cam=3.2:1.5:35   metres back, metres up, degrees round from the robot's nose
##   --film-extra=N     other robots of the same kind working beside it (default 0)
##   --film-hour=0.42   time of day
##   --film-crew        also prints how far the save's own robots get in ten seconds
##   --film-under       also names every mesh within reach of the robot at the end of a strip
## Use --planet-start=X --orbit-planet=X for the later planets. One PREFIX_TYPE_TIER_WHAT.png each.
## No game class names in this file: a -s script compiles before the autoloads exist.

const TILE := Vector2i(480, 400)
var _hooks: Node
var _so: Node
var _crew: Node
var _lumi: Node3D
var _eye: Camera3D


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_run()


func _arg(k: String, d: String) -> String:
	return str(_hooks.call("get_s", k, d)) if _hooks.call("has", k) else d


func _find(n: Node, file: String) -> Node:
	if n.get_script() != null and str((n.get_script() as Script).resource_path).ends_with(file):
		return n
	for c: Node in n.get_children():
		var r: Node = _find(c, file)
		if r:
			return r
	return null


func _game(s: float) -> void:
	await create_timer(s, false).timeout


func _run() -> void:
	for k: int in 3:
		await process_frame
	_hooks = root.get_node("DevHooks")
	while _so == null or _so.get("sites") == null or _so.sites.sm == null or _so.w.get("patch") == null or _so.get("crews") == null or _so.crews.get("crew") == null or _so.sites.sm.prefab(0) == null or not _so.sites.sm.prefab(0).is_built:
		await process_frame
		if _so == null:
			_so = _find(root, "/slice_orbit.gd")
	var loader: Object = root.get_node_or_null("Loader")
	while loader and loader.get("active"):
		await process_frame
	_crew = _so.crews.crew
	_lumi = _so.w.get("patch")
	print("[film] the world stands")
	paused = false
	await _game(8.0)
	print("[film] ready, %d robots here" % (_crew.units as Array).size())
	_eye = Camera3D.new()
	_eye.fov = 42.0
	_eye.far = 6000.0
	_eye.process_priority = 1000
	_so.w.add_child(_eye)
	var sky: Object = _so.w.get("sky_director")
	if sky:
		var hour := float(_arg("film-hour", "0.42"))
		sky.set("time_of_day", hour)
		sky.set("spin", sky.call("phase_for", hour, _lumi.global_position))
		sky.set("frozen", true)
	if _hooks.call("has", "film-crew"):  # the crew the save has: who gets along and who only spins his wheels
		var at: Dictionary = {}
		for k: int in 7:
			var line: PackedStringArray = []
			for u: Dictionary in _crew.units:
				var d: Vector3 = _crew.call("unit_dir", u)
				if at.has(u["name"]):
					line.append("%s %s %.0f m" % [u["type"], u["mode"], (at[u["name"]] as Vector3).angle_to(d) * float(_crew.surface.radius)])
				at[u["name"]] = d
			print("[film] own crew, last 10 s: ", ", ".join(line))
			await _game(10.0)
	for spec: String in _arg("film", "scoopie:0:work").split(";", false):
		await _strip(spec.split(":"))
	print("[film] done")
	quit(0)
	await create_timer(2.0).timeout
	OS.kill(OS.get_process_id())


func _wanted(u: Dictionary, what: String) -> bool:
	var b: Node3D = u["bot"]
	if b == null:
		return false
	match what:
		"drive":
			return float(b.get("moving_speed")) > 0.5 and str(u["mode"]) != "work"
		"work":
			return str(u["mode"]) == "work" and bool(b.get("working"))
		"plant", "water":
			return str(u["mode"]) == "work" and str(_crew.call("task", u)) == what
		"haul":
			return str(u["mode"]) == "to_bale" and b.get_node_or_null("Cargo") == null and _to_goal(b) < 2.6
		"unload":
			return str(u["mode"]) == "to_depot" and _to_goal(b) < 5.0
	return true


func _to_goal(b: Node3D) -> float:
	return float(b.call("distance_to_goal"))


func _strip(a: PackedStringArray) -> void:
	var type := a[0]
	var tier := int(a[1])
	var what := a[2]
	var cam := _arg("film-cam", "3.2:1.5:35").split(":")
	var subject: Node3D
	var u: Dictionary = {}
	_of = null
	if type == "sled":
		subject = await _sled(tier)
	else:
		for old: Dictionary in (_crew.units as Array).duplicate():
			if str(old["name"]).begins_with("Film"):
				if old["bot"] != null:
					_crew.call("_drop_job", old)
					(old["bot"] as Node).queue_free()
					_crew.call("_demote", old)
				(_crew.units as Array).erase(old)
		var hub := int(_crew.hub_cell)
		var around: PackedInt32Array = _crew.grid.cells_around(hub, 2)
		if type in ["skimmer", "dredger"]:
			around = _wet(hub)
		if what in ["plant", "water"]:  # the land round the base swept bare, or planted and dry
			for c: int in _crew.grid.cells_around(hub, 3):
				if int(_crew.cells.state[c]) < 4 and c != hub:
					_crew.call("work_cell", c, 0.0)
					_crew.cells.call("set_level", c, 1)
					if what == "water":
						_crew.tending.tended[c] = 4
		for k: int in 1 + int(_arg("film-extra", "0")):
			var n: Dictionary = _crew.call("spawn", type, tier, around[(7 + k * 3) % around.size()], hub, "Film-%s-%d-%d" % [type, tier, k], a[3] if a.size() > 3 else "")
			if k == 0:
				u = n
		if what in ["haul", "unload"]:
			_scatter_bales(u, hub)
	var waited := 0.0
	while type != "sled":
		if fmod(waited, 20.0) < 0.03:
			print("[film] %s waits: %s, idle '%s', body %s" % [type, u["mode"], u.get("idle", ""), u["bot"] != null])
		if u["bot"] != null:
			subject = u["bot"]
			_place(subject, cam)
			_watch(subject)
			if _wanted(u, what):
				break
		else:
			_watch_dir(_crew.call("unit_dir", u))
		await process_frame
		waited += 1.0 / 30.0
		if waited > 150.0:
			print("[film] %s %s: never seen to %s (mode %s, idle '%s')" % [type, tier, what, u["mode"], u.get("idle", "")])
			return
	_of = null
	if what == "work":
		await _game(1.2)
	var n_shots := int(_arg("film-shots", "12"))
	var every := float(_arg("film-every", "0.3"))
	var steps := maxi(1, roundi(every * 30.0))
	var sheet := Image.create(TILE.x * 4, TILE.y * ceili(n_shots / 4.0), false, Image.FORMAT_RGB8)
	var low := INF
	var high := -INF
	var spin := 0.0
	var prev_f := Vector3.ZERO
	var prev_at := Vector3.ZERO
	var said: PackedStringArray = []
	for i: int in n_shots:
		for s: int in steps:
			await process_frame
			if not is_instance_valid(subject):
				print("[film] %s: its body went away" % type)
				return
			_place(subject, cam)
			_watch(subject)
			var f: Vector3 = -subject.global_basis.z
			if prev_f != Vector3.ZERO:
				spin = maxf(spin, prev_f.angle_to(f) * 30.0)
			prev_f = f
		for l: Node in root.find_children("*", "CanvasLayer", true, false):
			(l as CanvasLayer).visible = false
		if type == "sled":  # where his hands are, in the sled's own metres (the bar's grips: +-0.43, 0.40, -0.41)
			var ride: Node3D = _find(root, "/vehicle.gd")
			var hands: PackedStringArray = []
			for h: String in ["hand_l", "hand_r"]:
				for n: Node in _lumi.find_children(h, "Node3D", true, false):
					hands.append("%.2v" % ride.to_local((n as Node3D).global_position))
			print("[film] hands ", " ".join(hands))
		var gaps := _gaps(subject)
		for g: float in gaps:
			low = minf(low, g)
			high = maxf(high, g)
		var gone := subject.global_position.distance_to(prev_at) if prev_at != Vector3.ZERO else 0.0
		prev_at = subject.global_position
		var body_v: Object = subject.get("visual") if "visual" in subject else null
		said.append("%.1f m on, %s%.1f %s [%s]" % [gone, "" if body_v == null else "up %.2f of %.2f, " % [float(body_v.get("_floor_up")), float(body_v.get("_floor_to"))], float(subject.get("moving_speed")) if type != "sled" else (_lumi.get("sphere_motor").get("hv") as Vector3).length(), u.get("mode", ""), ", ".join(gaps.map(func(g: float) -> String: return "%.0f" % (g * 100.0)))])
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var h := img.get_height()
			var w := h * TILE.x / TILE.y
			var cut := img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, h))
			cut.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(cut, Rect2i(Vector2i.ZERO, TILE), Vector2i(i % 4, i / 4) * TILE)
	if _hooks.call("has", "film-under"):
		_under(subject)
	var out := "%s_%s_%d_%s.png" % [_arg("film-out", "screenshots/film/a"), type, tier, what]
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	if DisplayServer.get_name() != "headless":
		sheet.save_png(out)
	print("[film] %s tier %d %s: wheels %.0f to %.0f cm over the ground, turns up to %.1f rad/s, waited %.0f s" % [type, tier, what, low * 100.0, high * 100.0, spin, waited])
	print("[film]    speed mode [wheel gaps cm]: %s" % " | ".join(said))


## Height of each wheel's lowest point over what is drawn or solid under it.
func _gaps(subject: Node3D) -> Array:
	var out: Array = []
	var v: Node3D = subject.get("visual") if "visual" in subject else null
	if v == null:
		return out
	var up := subject.global_basis.y.normalized()
	for w: Node3D in v.get("_wheels"):
		var at := w.global_position - up * float(w.get_meta("r", 0.12))
		var q := PhysicsRayQueryParameters3D.create(at + up * 0.6, at - up * 1.5)
		q.exclude = [(_lumi as CollisionObject3D).get_rid()]
		var hit := subject.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			out.append((at - (hit["position"] as Vector3)).dot(up))
	return out


## Lumi stands well behind the camera so that the bodies near him are the full ones.
func _place(subject: Node3D, cam: PackedStringArray) -> void:
	if subject == _lumi or _lumi.is_ancestor_of(subject):
		return
	if _lumi.global_position.distance_to(subject.global_position) < 9.0 and _lumi.global_position.distance_to(subject.global_position) > 5.0:
		return
	var up := subject.global_position.normalized()
	var to: Vector3 = (_eye.global_position - subject.global_position) if _eye.current else subject.global_basis.x
	to = (to - up * to.dot(up)).normalized() * (float(cam[0]) + 3.6)
	_lumi.call("place_on_sphere", _so.globe.terrain.ground((subject.global_position + to).normalized()), -to.normalized())


## The camera keeps its bearing in the world while it goes along with the robot, so turns show.
var _bearing := Vector3.ZERO
var _of: Node3D


func _watch(subject: Node3D) -> void:
	var cam := _arg("film-cam", "3.2:1.5:35").split(":")
	var up := subject.global_position.normalized()
	if _of != subject:
		_of = subject
		_bearing = (-subject.global_basis.z).rotated(up, deg_to_rad(float(cam[2])))
	_bearing = (_bearing - up * _bearing.dot(up)).normalized()
	_eye.global_position = subject.global_position + _bearing * float(cam[0]) + up * float(cam[1])
	_eye.look_at(subject.global_position + up * 0.55, up)
	_eye.current = true


func _watch_dir(d: Vector3) -> void:
	if _lumi.global_position.angle_to(d) * _lumi.global_position.length() > 20.0:
		_lumi.call("place_on_sphere", _so.globe.terrain.ground(d), Vector3.FORWARD)


## Bales out on clean ground near the hub, as the Scoopies leave them.
func _scatter_bales(u: Dictionary, hub: int) -> void:
	var ring: PackedInt32Array = _crew.grid.cells_around(hub, 3)
	var fake: Dictionary = u.duplicate()
	for k: int in 6:
		var c := ring[(19 + k * 3) % ring.size()]
		_crew.call("work_cell", c, 0.0)
		fake["bot"] = null
		fake["rec"] = {"dir": _crew.grid.centers[c], "heading": Vector3.FORWARD, "cell": c}
		fake["log"] = (u["log"] as Dictionary).duplicate()
		fake["hopper"] = 100.0
		fake["carry"] = []
		_crew.call("_drop_bale", fake)


func _sled(tier: int) -> Node3D:
	var sled := _find(root, "/vehicle.gd") as Node3D
	root.get_node("GameState").get("upgrades")["hover_sled"] = tier
	sled.set("_own_t", 0.0)
	await _game(0.6)
	if not sled.get("mounted"):
		sled.call("mount")
	# A steady hand: straight on, then a turn each way, the boost held (keys do nothing to a window
	# behind others).
	var g := GDScript.new()
	g.source_code = "extends InputSource\nvar world_space := true\nvar body: Node3D\nvar t := 0.0\nvar f := Vector3.ZERO\nfunc get_world_move(_y: float) -> Vector3:\n\tvar u: Vector3 = body.global_position.normalized()\n\tt += 1.0 / 60.0\n\tif f == Vector3.ZERO:\n\t\tf = -body.global_basis.z\n\tvar s: float = 0.0 if t < 2.0 else (0.9 if fmod(t, 4.0) < 2.0 else -0.9)\n\tf = f.rotated(u, s / 60.0)\n\tf = (f - u * f.dot(u)).normalized()\n\treturn f\nfunc boost_held() -> bool:\n\treturn t > 1.0\n"
	g.reload()
	var hand: Object = g.new()
	hand.set("body", _lumi)
	_lumi.set("input", hand)
	await _game(1.2)
	return _lumi


## The nearest dirty water hexes to a hub (the hub's own ring when it has none).
func _wet(hub: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: int in _crew.grid.cells_around(hub, 30):
		if _crew.call("water_dirty", c):
			out.append(c)
			if out.size() > 20:
				break
	return out if not out.is_empty() else _crew.grid.cells_around(hub, 2)


func _under(subject: Node3D) -> void:
	var at := subject.global_position
	var seen: Dictionary = {}
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if subject.is_ancestor_of(n) or _lumi.is_ancestor_of(n) or not (n as Node3D).is_visible_in_tree():
			continue
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			for i: int in (mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count):
				var x: Transform3D = (n as Node3D).global_transform * mm.get_instance_transform(i)
				var d := x.origin.distance_to(at)
				if d < 1.6:
					seen["%s %s" % [n.get_path(), (x.basis * mm.mesh.get_aabb().size).abs().snappedf(0.01)]] = snappedf(d, 0.1)
		elif n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var box: AABB = (n as MeshInstance3D).get_aabb().grow(0.2)
			if box.has_point((n as Node3D).to_local(at)):
				# How high its top face lies over the robot's own ground, right under the robot.
				var top := ""
				var tm: TriangleMesh = (n as MeshInstance3D).mesh.generate_triangle_mesh()
				var up := subject.global_basis.y.normalized()
				var inv: Transform3D = (n as Node3D).global_transform.affine_inverse()
				var hit: Dictionary = tm.intersect_ray(inv * (at + up * 0.5), (inv.basis * -up).normalized()) if tm != null else {}
				if not hit.is_empty():
					top = " top %.0f cm" % (((n as Node3D).global_transform * (hit["position"] as Vector3) - at).dot(up) * 100.0)
				var kin: Script = n.get_parent().get_parent().get_script() if n.get_parent().get_script() == null else n.get_parent().get_script()
				seen["%s %s%s%s" % [n.get_path(), box.size.snappedf(0.1), top, " (%s)" % kin.resource_path if kin != null else ""]] = 0.0
	for k: String in seen:
		print("[film]    under: %s, %s m off" % [k, seen[k]])
