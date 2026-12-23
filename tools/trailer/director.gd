extends SceneTree
## Films the real game for the trailer and the store pictures: one start, then a list of takes, each with
## its own state of the ground, crew, Lumi's walk and a moving camera. Writes every frame as a picture, so a
## slow computer gives the same film as a fast one. How to run and the take format: docs/steam/RECORDING.md
##   godot --path . --resolution 1920x1080 --fixed-fps 60 -s tools/trailer/director.gd -- --orbit --no-intro \
##     --fresh --quality=3 --trailer=/abs/takes.json --trailer-out=/abs/dir
##   --trailer-only=a,b     only these takes, in the file's order
##   --trailer-stills=N     N pictures a take instead of all of them (the game still plays in between)
##   --trailer-edit=FILE    only the seconds that cut uses of each take (tools/trailer/edit.json)
##   --trailer-fps=60       must equal --fixed-fps
## No game class names in this file: a -s script compiles before the autoloads exist.

var _hooks: Node
var _so: Node
var _crew: Node
var _lumi: Node3D
var _eye: Camera3D
var _sky: Object
var _hand: Object
var _whole: Script
var _fps := 60.0
var _hud := false
var _site := 0
var _hidden: Array[Node] = []

const HAND := """extends InputSource
var world_space := true
var move := Vector3.ZERO
var scoop := false
var boost := false
var jump := false
var use := 0
var press := 0
func get_world_move(_y: float) -> Vector3:
	return move
func scoop_held() -> bool:
	return scoop
func boost_held() -> bool:
	return boost
func jump_pressed() -> bool:
	return jump
func jump_held() -> bool:
	return jump
func interact_pressed() -> bool:
	if use > 0:
		use = 0
		return true
	return false
func cube_pressed() -> bool:
	if press > 0:
		press = 0
		return true
	return false
"""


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


## take -> its first and last second that the cut shows
var _used_s: Dictionary = {}


func _run() -> void:
	for k: int in 3:
		await process_frame
	_hooks = root.get_node("DevHooks")
	var file := _arg("trailer", "")
	var list: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not list is Dictionary:
		push_error("[trailer] cannot read the takes in '%s'" % file)
		quit(1)
		return
	_fps = float(_arg("trailer-fps", "60"))
	while _so == null or _so.get("sites") == null or _so.sites.sm == null or _so.w.get("patch") == null or _so.get("crews") == null or _so.crews.get("crew") == null or _so.sites.sm.prefab(0) == null or not _so.sites.sm.prefab(0).is_built:
		await process_frame
		if _so == null:
			_so = _find(root, "/slice_orbit.gd")
	var loader: Object = root.get_node_or_null("Loader")
	while loader and loader.get("active"):
		await process_frame
	paused = false
	_crew = _so.crews.crew
	_lumi = _so.w.get("patch")
	_sky = _so.w.get("sky_director")
	_whole = load("res://tools/whole_game.gd")
	_eye = Camera3D.new()
	_eye.far = 9000.0
	_eye.near = 0.05
	_eye.process_priority = 1000
	_so.w.add_child(_eye)
	var g := GDScript.new()
	g.source_code = HAND
	g.reload()
	_hand = g.new()
	RenderingServer.frame_pre_draw.connect(_layers)  # after every node's own frame, or a "skip" hint shows itself again
	print("[trailer] the world stands, %.0f s" % (Time.get_ticks_msec() / 1000.0))
	await _skip(float(list.get("warm", 4.0)))
	var only := _arg("trailer-only", "").split(",", false)
	if _hooks.call("has", "trailer-edit"):
		var cut: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_arg("trailer-edit", "")))
		for c: Dictionary in cut["shots"]:
			var a := float(c.get("in", 0.0))
			var b := a + (float(c["until"]) - float(c["at"])) * float(c.get("speed", 1.0)) + 0.1
			var had: Vector2 = _used_s.get(str(c["take"]), Vector2(a, b))
			_used_s[str(c["take"])] = Vector2(minf(a, had.x), maxf(b, had.y))
	for t: Dictionary in list["takes"]:
		if only.is_empty() or str(t["id"]) in only:
			await _take(t)
	print("[trailer] done")
	quit(0)
	await create_timer(2.0).timeout
	OS.kill(OS.get_process_id())


## Plays game seconds without drawing them.
func _skip(s: float) -> void:
	RenderingServer.render_loop_enabled = false
	for k: int in ceili(s * _fps):
		await process_frame
		_layers()
	RenderingServer.render_loop_enabled = true


# --- places: metres in the frame of a base's pad: x right, z towards the viewer, h over the ground ---

func _ground(x: float, z: float) -> Vector3:
	var xf: Transform3D = _so.sites.sm.pad_xf(_site)
	return _so.globe.terrain.ground((xf.origin + xf.basis.x.normalized() * x + xf.basis.z.normalized() * z).normalized())


## [x, h, z] from the pad, or ["lumi", right, up, back] from where Lumi is, along his first heading.
func _spot(a: Array) -> Vector3:
	if str(a[0]) == "mark":  # ["mark", right, up, back] from the base's landmark, back = towards the pad
		return _mark(float(a[1]), float(a[2]), float(a[3]))
	if a[0] is String:
		var u := _lumi.global_position.normalized()
		var f := (_start_f - u * _start_f.dot(u)).normalized()
		return _lumi.global_position + f.cross(u) * float(a[1]) + u * float(a[2]) - f * float(a[3])
	var p := _ground(float(a[0]), float(a[2]))
	return p + p.normalized() * float(a[1])


## The base's landmark: its foot, and the way from it towards the pad.
## A take with "pile": [x, z, within] uses the biggest trash pile near that place instead.
var _pile := Vector3.ZERO


func _find_pile(a: Array) -> void:
	_pile = Vector3.ZERO
	var f: Object = _so.globe.field
	var from := _ground(float(a[0]), float(a[1]))
	var best := 0.0
	for c: int in _so.globe.grid.call("cells_around", int(_so.globe.grid.call("cell_at", from)), ceili(float(a[2]) / 14.0)):
		f.call("materialize", c)
		for h: Object in f.call("piles_of", c):
			var sh: Vector4 = h.get("shape")
			var xf: Transform3D = f.call("pile_transform", c, sh)
			var big := sh.z * sh.z * sh.w
			if big > best and xf.origin.distance_to(from) < float(a[2]) and int(h.get("pids").size()) > 0:
				best = big
				_pile = xf.origin
	print("[trailer] pile: %.0f m from there, %.1f m3" % [_pile.distance_to(from), best])


func _mark(right: float, up_m: float, back: float) -> Vector3:
	var lm: Dictionary = _so.sites.purpose.landmark(_site)
	var pad: Vector3 = _so.sites.sm.pad_xf(_site).origin
	var at: Vector3 = lm["pos"] if not lm.is_empty() else pad
	if _pile != Vector3.ZERO:
		at = _pile
	var u := at.normalized()
	var way := pad - at
	way -= u * way.dot(u)
	way = way.normalized() if way.length() > 0.5 else u.cross(Vector3.UP).normalized()
	var p: Vector3 = _so.globe.terrain.ground((at + way * back + u.cross(way) * right).normalized())
	return p + p.normalized() * up_m


var _start_f := Vector3.FORWARD


func _dir(deg: float, at: Vector3) -> Vector3:
	var xf: Transform3D = _so.sites.sm.pad_xf(_site)
	var u := at.normalized()
	var f := (-xf.basis.z).rotated(xf.basis.y.normalized(), -deg_to_rad(deg))
	return (f - u * f.dot(u)).normalized()


# --- one take ---

func _take(t: Dictionary) -> void:
	var t0 := Time.get_ticks_msec()
	var id := str(t["id"])
	_site = int(t.get("site", 0))
	_hud = bool(t.get("hud", false))
	var sm: Object = _so.sites.sm
	_lumi.set("input", _hand)
	for k: String in ["scoop", "boost", "jump"]:
		_hand.set(k, false)
	_hand.set("move", Vector3.ZERO)
	_pile = Vector3.ZERO
	if t.has("pile"):
		_find_pile(t["pile"])
	var l: Dictionary = t.get("lumi", {})
	var at: Array = l.get("at", [0.0, 6.0])
	if at[0] is String:  # beside the landmark: ["mark", right, 0, back]; "face" is then from there to it, plus degrees
		await _wait_hub(sm)
		var xf: Transform3D = sm.pad_xf(_site)
		var m := _mark(float(at[1]), 0.0, float(at[3])) - xf.origin
		at = [m.dot(xf.basis.x.normalized()), m.dot(xf.basis.z.normalized())]
	_start_f = _dir(float(l.get("face", 0.0)), _ground(float(at[0]), float(at[1])))
	if l.has("to"):  # facing a spot instead of a bearing
		var here := _ground(float(at[0]), float(at[1]))
		var way := _spot(l["to"]) - here
		_start_f = (way - here.normalized() * way.dot(here.normalized())).normalized()
	_lumi.call("place_on_sphere", _ground(float(at[0]), float(at[1])), _start_f)
	_lumi.visible = not bool(l.get("hide", false))
	await _wait_hub(sm)
	var ev: Variant = _so.w.get("events")
	if ev is Node and not bool(t.get("events", false)):  # no shower or crate that happens to fall into a take
		ev.call("cancel")
		(ev as Node).process_mode = Node.PROCESS_MODE_DISABLED
	if t.has("level"):
		sm.set_level(_site, int(t["level"]))
	var gs: Node = root.get_node("GameState")
	for k: String in (t.get("upgrades", {}) as Dictionary):
		gs.get("upgrades")[k] = int(t["upgrades"][k])
	for c: Array in t.get("clean", []):  # [x, z, radius m]: the ground is handed over as after a clean-up
		_clean(_ground(float(c[0]), float(c[1])), float(c[2]))
	for c: Array in t.get("clean_line", []):  # [x0, z0, x1, z1, half width]
		var n := maxi(1, ceili(Vector2(c[0], c[1]).distance_to(Vector2(c[2], c[3])) / 5.0))
		for k: int in n + 1:
			var p := Vector2(c[0], c[1]).lerp(Vector2(c[2], c[3]), float(k) / n)
			_clean(_ground(p.x, p.y), float(c[4]))
	for d: Array in t.get("drop", []):  # [x, z, junk model id, volume]: one real piece of junk on clean ground
		_drop(_ground(float(d[0]), float(d[1])), str(d[2]), float(d[3]))
	if bool(t.get("no_crew", false)):
		_send_off()
	for c: Dictionary in t.get("crew", []):
		_hire(c)
	if _sky and t.has("hour"):
		_sky.set("time_of_day", float(t["hour"]))
		_sky.set("spin", _sky.call("phase_for", float(t["hour"]), _lumi.global_position))
		_sky.set("frozen", true)
		_sky.set("weather_frozen", true)
		_sky.set("clouds", float(t.get("clouds", 0.35)))
	if l.has("fill"):  # his chest holds that share of what fits
		var room: float = float(_lumi.call("capacity")) * float(l["fill"]) - float(_lumi.get("compartment").get("fill"))
		if room > 0.0:
			_lumi.get("compartment").call("add", "metal", room * 0.5)
			_lumi.get("compartment").call("add", "plastic", room * 0.5)
	if l.has("sled"):
		gs.get("upgrades")["hover_sled"] = int(l["sled"])
		var sled := _find(root, "/vehicle.gd") as Node3D
		sled.set("_own_t", 0.0)
		await _skip(0.6)
		if not sled.get("mounted"):
			sled.call("mount")
		_lumi.call("place_on_sphere", _ground(float(at[0]), float(at[1])), _start_f)
	_own_cam = t.has("cam")
	if not _space_was.is_valid():
		_space_was = _sky.get("space_fn")
	_sky.set("space_fn", _space_was)
	if t.has("space"):  # from that many metres up the sky is black, as on the planet map and in the ending
		var from := float(t["space"])
		_sky.set("space_fn", func() -> bool: return _height(_eye.global_position) > from)
	if t.has("command"):  # the game's own Robot Command view, that many metres up
		_so.cam.set("command_height", float(t["command"]))
		_so.call("set_command_view", true)
	if _own_cam:
		_eye.current = true
	else:
		(_so.cam.get("camera") as Camera3D).current = true
	var hub: Object = load("res://ui/juno_hub.gd").call("of", _so.w)
	if t.has("screen"):  # a page of Juno's screen, open: map, robots, goals, music, codex, upgrades
		if not hub.call("open", str(t["screen"])):
			print("[trailer] %s: the screen %s does not open here" % [id, t["screen"]])
	_aim(t, 0.0)
	await _skip(float(t.get("settle", 3.0)))
	if not l.has("path") and not l.has("stay"):
		_lumi.call("place_on_sphere", _ground(float(at[0]), float(at[1])), _start_f)
	_hide_marks(t)
	var secs := float(t["secs"])
	var frames := roundi(secs * _fps)
	var stills := int(_arg("trailer-stills", "0"))
	var every := maxi(1, int(_arg("trailer-every", "1")))  # 2 = every second picture, for a quick rough cut
	var want: Dictionary = {}
	for k: int in stills:
		want[roundi((frames - 1) * (float(k) + 0.5) / stills)] = true
	var dir := _arg("trailer-out", "screenshots/trailer").path_join(id)
	DirAccess.make_dir_recursive_absolute(dir)
	_leg = 0
	_used = {}
	if t.has("fly_to"):  # the rocket takes off for that base; the camera of the take watches it go
		_so.sites.call("hop_to", int(t["fly_to"]))
	for f: int in frames:
		var keep: bool = stills == 0 or want.has(f)
		if stills == 0 and not _used_s.is_empty():
			var span: Vector2 = _used_s.get(id, Vector2(-2.0, -1.0))
			keep = f / _fps >= span.x - 0.001 and f / _fps <= span.y
			if f / _fps > span.y:
				break
			keep = keep and f % every == 0
		RenderingServer.render_loop_enabled = keep or f == 0 or want.has(f + 1) or (stills == 0 and every == 1 and f % 4 == 0)
		_drive(l, f / _fps)
		_aim(t, f / _fps)
		await process_frame
		_aim(t, f / _fps)
		_layers()
		if keep and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.save_jpg("%s/%05d.jpg" % [dir, f], 0.96)
	RenderingServer.render_loop_enabled = true
	_lumi.visible = true
	if t.has("screen"):
		hub.call("close")
	if t.has("command"):
		_so.call("set_command_view", false)
	if l.has("sled"):
		_find(root, "/vehicle.gd").call("dismount")
	print("[trailer] %s: %d frames, %.0f s to film, %d robots, %d draw calls" % [id, frames, (Time.get_ticks_msec() - t0) / 1000.0, (_crew.units as Array).size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


var _space_was := Callable()


func _height(p: Vector3) -> float:
	return p.length() - (_so.sites.sm.pad_xf(_site) as Transform3D).origin.length()


func _wait_hub(sm: Object) -> void:
	if sm.prefab(_site) == null:
		_lumi.call("place_on_sphere", _ground(0.0, 6.0), _dir(0.0, _ground(0.0, 6.0)))
		sm.build_hub(_site)
	while sm.prefab(_site) == null or not sm.prefab(_site).is_built or _so.sites.purpose.landmark(_site).is_empty():
		await process_frame


func _clean(at: Vector3, r: float) -> void:
	var grid: Object = _so.globe.grid
	var c := int(grid.call("cell_at", at))
	for k: int in grid.call("cells_around", c, ceili(r / 8.0)):
		if (grid.centers[k] as Vector3).angle_to(at.normalized()) * at.length() <= r and _so.sites.sm.cells.is_dirty(k):
			_whole.call("_hand_over", _so, k)


func _drop(at: Vector3, model: String, vol: float) -> void:
	var f: Object = _so.globe.field
	var c := int(_so.globe.grid.call("cell_at", at))
	f.call("materialize", c)
	var u := at.normalized()
	var lay := Basis(_dir(20.0, at).cross(u), u, -_dir(20.0, at)).rotated(_dir(110.0, at), PI * 0.5)
	var ask := PhysicsRayQueryParameters3D.create(at + u * 3.0, at - u * 1.0, 1)
	var hit: Dictionary = _so.w.get_world_3d().direct_space_state.intersect_ray(ask)  # paving lies above the bare ground
	var floor_h := 0.0 if hit.is_empty() else maxf(0.0, (hit["position"] as Vector3).length() - at.length())
	var lift := floor_h + float(f.call("_lifts", model)[1])
	print("[trailer] %s laid %.2f m up at %s" % [model, lift, at])
	var pid := int(f.call("_add_piece", c, u, lay, lift, 0, model, 1, vol, 1.0, 0.0))
	var here: PackedInt32Array = f.hex_pieces[c]
	here.append(pid)
	f.hex_pieces[c] = here
	var view: Object = _so.globe.junk_view
	for near: PackedInt32Array in [PackedInt32Array(), _so.globe.streamer.call("near_cells")]:  # a hex is only drawn anew when it comes back
		view.call("rebuild", near)
		view.call("flush")


func _send_off() -> void:
	for u: Dictionary in (_crew.units as Array).duplicate():
		if u["bot"] != null:
			_crew.call("_drop_job", u)
			(u["bot"] as Node).queue_free()
			_crew.call("_demote", u)
		(_crew.units as Array).erase(u)


## {"type","tier","n","at":[x,z],"spread":m,"face":deg,"go":[x,z,spread]}: real crew members, who then look for work themselves.
func _hire(c: Dictionary) -> void:
	var n := int(c.get("n", 1))
	for k: int in n:
		var a := k * 2.39996
		var r := float(c.get("spread", 6.0)) * sqrt((k + 0.5) / n)
		var p := _ground(float(c["at"][0]) + cos(a) * r, float(c["at"][1]) + sin(a) * r)
		var u: Dictionary = _crew.call("spawn", str(c["type"]), int(c.get("tier", 2)), int(_so.globe.grid.call("cell_at", p)), int(_so.sites.sm.sites[_site]["cell"]), "", str(c.get("role", "")), p.normalized())
		(u["rec"] as Dictionary)["heading"] = _dir(float(c.get("face", 0.0)), p)
		if u["bot"] != null and u["bot"].has_method("place_on_sphere"):
			u["bot"].call("place_on_sphere", p, _dir(float(c.get("face", 0.0)), p))
		if c.has("go"):  # sent there by hand, as from Robot Command: [x, z, spread]
			var to := _ground(float(c["go"][0]) + cos(a) * float(c["go"][2]) * r / maxf(0.1, float(c.get("spread", 6.0))), float(c["go"][1]) + sin(a) * float(c["go"][2]) * r / maxf(0.1, float(c.get("spread", 6.0))))
			_crew.call("order", u, int(_so.globe.grid.call("cell_at", to)))


var _leg := 0
var _used: Dictionary = {}


## "path": [[x, z], ...] walked from "go" seconds on; "scoop": [[from, to], ...] seconds; "use"/"hop"/"press": [seconds].
func _drive(l: Dictionary, s: float) -> void:
	var mv := Vector3.ZERO
	var path: Array = l.get("path", [])
	if l.has("walk"):  # straight on along his first heading from "go" to "stop"
		if s >= float(l.get("go", 0.0)) and s < float(l.get("stop", 1e9)):
			var up0 := _lumi.global_position.normalized()
			mv = (_start_f - up0 * _start_f.dot(up0)).normalized() * float(l["walk"])
	elif s >= float(l.get("go", 0.0)) and _leg < path.size() and s < float(l.get("stop", 1e9)):
		var to := _ground(float(path[_leg][0]), float(path[_leg][1])) - _lumi.global_position
		var u := _lumi.global_position.normalized()
		to -= u * to.dot(u)
		if to.length() < 0.5:
			_leg += 1
		else:
			mv = to.normalized() * float(l.get("speed", 1.0))
	_hand.set("move", mv)
	var held := false
	for r: Array in l.get("scoop", []):
		held = held or (s >= float(r[0]) and s < float(r[1]))
	_hand.set("scoop", held)
	_hand.set("boost", bool(l.get("boost", false)))
	for k: String in ["use", "hop", "press"]:
		for q: float in l.get(k, []):
			if s >= q and not _used.has("%s%s" % [k, q]):
				_used["%s%s" % [k, q]] = true
				if k != "hop":
					_hand.set(k, 1)
				else:
					_hand.set("jump", true)
	if s > 0.0 and not (l.get("hop", []) as Array).any(func(q: float) -> bool: return s >= q and s < q + 0.25):
		_hand.set("jump", false)
	var model: Object = _lumi.get("model")
	if model and l.has("happy"):
		model.call("set_happy", float(l["happy"]))


## "cam": [{"t","pos","look","fov","roll"}, ...], eased through the keys.
var _own_cam := true


func _aim(t: Dictionary, s: float) -> void:
	if not _own_cam:
		return
	var keys: Array = t["cam"]
	var i := 0
	while i < keys.size() - 2 and s >= float(keys[i + 1].get("t", 0.0)):
		i += 1
	var a: Dictionary = keys[i]
	var b: Dictionary = keys[mini(i + 1, keys.size() - 1)]
	var span := float(b.get("t", 0.0)) - float(a.get("t", 0.0))
	var k := clampf((s - float(a.get("t", 0.0))) / span, 0.0, 1.0) if span > 0.0 else 0.0
	match str(t.get("ease", "smooth")):
		"smooth":
			k = k * k * (3.0 - 2.0 * k)
		"in":
			k = k * k
		"zoom":  # even in scale when it pulls far away
			k = (pow(float(t.get("zoom", 20.0)), k) - 1.0) / (float(t.get("zoom", 20.0)) - 1.0)
	var pos := _spot(a["pos"]).lerp(_spot(b["pos"]), k)
	var look := _spot(a["look"]).lerp(_spot(b["look"]), k)
	var up := pos.normalized()
	var way := (look - pos).normalized()
	if absf(way.dot(up)) > 0.995:
		up = _dir(0.0, pos)
	_eye.global_position = pos
	_eye.look_at(look, up)
	_eye.rotate_object_local(Vector3.BACK, deg_to_rad(lerpf(float(a.get("roll", 0.0)), float(b.get("roll", 0.0)), k)))
	_eye.fov = lerpf(float(a.get("fov", 50.0)), float(b.get("fov", a.get("fov", 50.0))), k)
	if not _eye.current:
		_eye.current = true


## The guide beam and markers in the world count as HUD. "hide": ["part of a node's path", ...] takes more away
## (the parked rocket, say). "list": true prints what hangs over the pad, to find such a name.
var _gone: Array[Node3D] = []
const GUIDES := ["/waypoint.gd", "/waypoint_badge.gd", "/tutorial_marker.gd", "/bot_badge.gd"]


func _hide_marks(t: Dictionary) -> void:
	for n: Node3D in _gone:
		if is_instance_valid(n):
			n.visible = true
	_gone.clear()
	for n: Node in root.find_children("*", "Node3D", true, false):
		var sc: String = str((n.get_script() as Script).resource_path) if n.get_script() != null else ""
		var out: bool = not _hud and GUIDES.any(func(g: String) -> bool: return sc.ends_with(g))
		var where := str(n.get_path())
		for h: String in t.get("hide", []):
			out = out or where.contains(h)
		if out and (n as Node3D).visible:
			_gone.append(n)
		if bool(t.get("list", false)) and n is GeometryInstance3D and (n as Node3D).is_visible_in_tree():
			var at := (n as Node3D).global_position
			var pad: Vector3 = _so.sites.sm.pad_xf(_site).origin
			if at.distance_to(pad) < 45.0 and (at.length() - pad.length() > 5.0 or (n as GeometryInstance3D).get_aabb().size.length() > 12.0):
				print("[trailer] over the pad: %s, %.0f m up, %s" % [where, at.length() - pad.length(), (n as GeometryInstance3D).get_aabb().size.snappedf(0.1)])


func _layers() -> void:
	for n: Node3D in _gone:
		if is_instance_valid(n):
			n.visible = false
	if _hud:
		for n: Node in _hidden:
			if is_instance_valid(n):
				(n as CanvasLayer).visible = true
		_hidden.clear()
		return
	for n: Node in root.find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).visible:
			(n as CanvasLayer).visible = false
			_hidden.append(n)
