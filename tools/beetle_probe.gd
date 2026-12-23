extends SceneTree
## Dev: how often a player on foot meets a scrap beetle (planet/sites/scrap_beetles.gd), and pictures of one.
##   -s tools/beetle_probe.gd --fixed-fps 60 -- --fresh --orbit --no-intro --seed=4471 [options]
##   --beetle-places=8    Lumi walks in from 150 m to that many places that pass the plain ground rules,
##                        with the real move input and his own speed; prints whether a beetle shows
##   --beetle-roam=6      then walks on for that many minutes across dirty land and counts new beetles
##   --beetle-shots=DIR   (rendered) saves pictures of a beetle noticing, chasing and bumping
##   --beetle-clip=DIR    (rendered, with --fixed-fps 12) saves every frame of one meeting as the player
##                        sees it: the tell, the chase, the bump, two tins, the reward
## Duck-typed on purpose: a -s script is parsed before the game's classes and autoloads exist.

const BACK_M := 150.0
const APART_M := 120.0
const TOWN_M := 220.0
const CLIP_FPS := 12.0  # run with --fixed-fps 12

var _budget: Script
var _seen := false
var _wait := 0
var _done := false
var _places := 8
var _roam_min := 0.0
var _shots := ""
var _clip := ""
var _clip_n := 0
var _so: Node
var _lumi: Node3D
var _bugs: Node3D
var _globe: Node3D
var _stick: RefCounted


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--beetle-places="):
			_places = int(a.get_slice("=", 1))
		elif a.begins_with("--beetle-roam="):
			_roam_min = float(a.get_slice("=", 1))
		elif a.begins_with("--beetle-shots="):
			_shots = a.get_slice("=", 1)
		elif a.begins_with("--beetle-clip="):
			_clip = a.get_slice("=", 1)
	change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))


func _process(_delta: float) -> bool:
	if _wait < 0:
		return _done
	if _budget == null:
		_budget = load("res://systems/build_budget.gd")
	if _budget.get("current") != null:
		_seen = true
		_wait = 0
	elif _seen:
		_wait += 1
		if _wait > 240:  # the loader is gone: let the first seconds of play settle
			_wait = -1
			_run()
	return false


func _run() -> void:
	var w := current_scene
	_so = w.get("orbit")
	_lumi = w.get("patch")
	_globe = _so.get("globe")
	_bugs = _so.get("sites").get_node_or_null("ScrapBeetles")
	if _bugs == null:
		print("[beetle] FAIL no ScrapBeetles node")
		_done = true
		return
	if _clip != "":
		await _take_clip()
	elif _shots != "":
		await _take_shots()
	else:
		_stick = load("res://planet/sphere/sphere_auto_input.gd").new()
		_stick.set("body", _lumi)
		_lumi.set("input", _stick)
		await _measure()
	_done = true


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _ground(dir: Vector3) -> Vector3:
	return _globe.get("terrain").ground(dir.normalized())


func _centre(id: int) -> Vector3:
	return _ground(_globe.get("grid").centers[id])


func _stand(at: Vector3, to: Vector3) -> void:
	var face := (to - at).slide(at.normalized()).normalized()
	_lumi.place_on_sphere(at, face)
	_so.get("cam").reset_frame(face)


## The rules that need no loaded area: id hash, dirty, off the road, away from bases, level and dry.
## The same list before and after a change to the beetles, so the two runs can be compared.
func _pick_places() -> Array[int]:
	var cells: RefCounted = _globe.get("cells")
	var grid: RefCounted = _globe.get("grid")
	var terrain: RefCounted = _globe.get("terrain")
	var centers: PackedVector3Array = grid.centers
	var here := _lumi.global_position.normalized()
	var ids: Array[int] = []
	for id: int in centers.size():
		if hash(id) % 43 != 0 or not cells.is_dirty(id):
			continue
		var pt := _centre(id)
		if terrain.on_service_road(pt) or _near_town(pt, TOWN_M):
			continue
		var ok := true
		for k: int in 4:
			var side := pt.normalized().cross(Vector3.UP).normalized().rotated(pt.normalized(), k * PI * 0.5)
			var g := _ground(pt + side * 5.0)
			ok = ok and cells.state[grid.cell_at(g.normalized())] != 5 and absf(g.length() - pt.length()) < 1.2
		if ok:
			ids.append(id)
	ids.sort_custom(func(a: int, b: int) -> bool: return centers[a].distance_squared_to(here) < centers[b].distance_squared_to(here))
	var out: Array[int] = []
	for id: int in ids:
		if out.all(func(o: int) -> bool: return centers[id].angle_to(centers[o]) * terrain.R > APART_M):
			out.append(id)
		if out.size() >= _places:
			break
	print("[beetle] %d cells pass the plain rules; visiting %d" % [ids.size(), out.size()])
	return out


func _near_town(pt: Vector3, r: float) -> bool:
	for s: Dictionary in _so.get("sites").get("sm").sites:
		if pt.distance_to((s["transform"] as Transform3D).origin) < r:
			return true
	return false


## A dry, open start BACK_M away on the side with the least water in between.
func _start_for(goal: Vector3) -> Vector3:
	var up := goal.normalized()
	var best := goal
	var best_wet := 999
	for k: int in 8:
		var dir := up.cross(Vector3.UP).normalized().rotated(up, k * TAU / 8.0)
		var wet := 0
		for m: int in range(10, int(BACK_M) + 1, 10):
			var cell: int = _globe.get("grid").cell_at((goal + dir * m).normalized())
			wet += 1 if _globe.get("cells").state[cell] == 5 else 0
		if wet < best_wet:
			best_wet = wet
			best = _ground(goal + dir * BACK_M)
	return best


func _measure() -> void:
	var met := 0
	var same := 0
	var places := _pick_places()
	for id: int in places:
		var goal := _centre(id)
		var from := _start_for(goal)
		_stick.set("active", false)
		_stand(from, goal)
		if _bugs.has_method("skip_wait"):
			_bugs.call("skip_wait")  # each walk-in stands for its own outing
		await _frames(120)
		_stick.set("active", true)
		var first := -1
		var first_m := -1.0
		var near_m := 999.0
		var ticks := 0
		while _lumi.global_position.distance_to(goal) > 8.0 and ticks < 60 * 75:
			ticks += 1
			if ticks % 30 == 0 and int(_stick.get("_phase")) == 0:
				_so.get("cam").reset_frame((goal - _lumi.global_position).slide(_lumi.global_position.normalized()).normalized())
			await physics_frame
			if int(_bugs.get("cell")) >= 0 and _bugs.visible:
				var d := _lumi.global_position.distance_to(_bugs.global_position)
				near_m = minf(near_m, d)
				if first < 0:
					first = int(_bugs.get("cell"))
					first_m = d
		met += 1 if first >= 0 else 0
		same += 1 if first == id else 0
		print("[beetle] place %d: walked %.0f s to %.0f m, beetle cell %d first seen at %.0f m, nearest %.0f m" % [id, ticks / 60.0, _lumi.global_position.distance_to(goal), first, first_m, near_m])
	print("[beetle] WALK-IN %d of %d met a beetle (%d on that very cell)" % [met, places.size(), same])
	if _roam_min > 0.0 and not places.is_empty():
		await _roam(places[0])


## A long walk through dirty land, turning away from water and towns, as a player who explores.
func _roam(id: int) -> void:
	var at := _centre(id)
	var dir := at.normalized().cross(Vector3.UP).normalized()
	_stand(at, at + dir * 10.0)
	var last := -1
	var seen := 0
	var close := 0
	var was_close := false
	var walked := 0.0
	var prev := _lumi.global_position
	for t: int in int(_roam_min * 3600.0):
		if t % 60 == 0:
			dir = dir.slide(_lumi.global_position.normalized()).normalized()
			for turn: int in 12:
				var ahead := _lumi.global_position + dir * 40.0
				if _globe.get("cells").state[_globe.get("grid").cell_at(ahead.normalized())] != 5 and not _near_town(ahead, TOWN_M):
					break
				dir = dir.rotated(_lumi.global_position.normalized(), PI / 6.0)
			if int(_stick.get("_phase")) == 0:
				_so.get("cam").reset_frame(dir)
		await physics_frame
		walked += prev.distance_to(_lumi.global_position)
		prev = _lumi.global_position
		var c := int(_bugs.get("cell"))
		if c != last:
			last = c
			was_close = false
			if c >= 0:
				seen += 1
				print("[beetle] roam %.0f s: beetle %d at %.0f m" % [t / 60.0, c, _lumi.global_position.distance_to(_bugs.global_position)])
		if c >= 0 and not was_close and _lumi.global_position.distance_to(_bugs.global_position) < 18.0:
			was_close = true
			close += 1
	print("[beetle] ROAM %.1f min, %.0f m walked: %d beetles showed, %d came within 18 m" % [_roam_min, walked, seen, close])


## Lumi stands still near a beetle: resting, the tell, the walk, the bump, backing off, then two tins.
func _take_shots() -> void:
	var hold: RefCounted = load("res://planet/sphere/sphere_auto_input.gd").new(Vector3.ZERO)
	_lumi.set("input", hold)
	for id: int in _pick_places():
		var goal := _centre(id)
		var side := goal.normalized().cross(Vector3.UP).normalized()
		_stand(_ground(goal + side * 28.0), goal)
		await _frames(150)
		_bugs.call("skip_wait")
		await _frames(120)
		if int(_bugs.get("cell")) >= 0:
			break
	if int(_bugs.get("cell")) < 0:
		print("[beetle] FAIL no beetle to photograph")
		return
	var at: Vector3 = _bugs.global_position
	var way := (_lumi.global_position - at).normalized()
	_stand(_ground(at + way * 18.0), at)  # the camera is about 7 m behind Lumi: the light mesh at 25 m
	await _frames(60)
	await _shoot("0_far")
	_stand(_ground(at + way * 16.0), at)
	_lumi.get("compartment").add("metal", 8.0)
	await _frames(60)
	await _shoot("1_rest")
	_stand(_ground(at + way * 11.0), at)
	await _until(1)
	await _frames(28)
	await _shoot("2_notice")
	await _until(2)
	await _frames(50)
	await _shoot("3_chase_a")
	await _frames(40)
	await _shoot("3_chase_b")
	await _until(3)
	await _frames(4)
	await _shoot("4_bump_a")
	await _frames(14)
	await _shoot("4_bump_b")
	await _frames(70)
	await _shoot("5_backs_off")
	hold.set("scoop", true)
	for i: int in 240:
		await physics_frame
		if float(_bugs.get("_flight")) > 0.5:
			break
	await _shoot("6_toss")
	for i: int in 600:
		if int(_bugs.get("cell")) < 0:
			break
		await physics_frame
	await _frames(6)
	await _shoot("7_paid")
	print("[beetle] shots saved, beetle gone: %s" % str(int(_bugs.get("cell")) < 0))


## Lumi stands near a beetle with some junk in the chest and waits for it, then throws twice.
func _take_clip() -> void:
	var hold: RefCounted = load("res://planet/sphere/sphere_auto_input.gd").new(Vector3.ZERO)
	_lumi.set("input", hold)
	if not await _call_beetle():
		print("[beetle] FAIL no beetle to film")
		return
	var at: Vector3 = _bugs.global_position
	var way := (_lumi.global_position - at).normalized()
	_stand(_ground(at + way * 17.0), at)
	_lumi.get("compartment").add("metal", 8.0)
	await _frames(90)
	await _film(1.0)
	_stand(_ground(at + way * 12.5), at)
	await _film_until(func() -> bool: return int(_bugs.get("bumps")) > 0, 20.0)
	await _film(3.0)
	hold.set("scoop", true)
	await _film_until(func() -> bool: return int(_bugs.get("cell")) < 0, 12.0)
	hold.set("scoop", false)
	await _film(2.0)
	print("[beetle] clip saved: %d frames, beetle gone: %s" % [_clip_n, str(int(_bugs.get("cell")) < 0)])


## Lumi near a place where one may live, and the wait skipped. True when one turned up.
func _call_beetle() -> bool:
	for id: int in _pick_places():
		var goal := _centre(id)
		var side := goal.normalized().cross(Vector3.UP).normalized()
		_stand(_ground(goal + side * 28.0), goal)
		await _frames(150)
		_bugs.call("skip_wait")
		await _frames(120)
		if int(_bugs.get("cell")) >= 0:
			return true
	return false


func _film(secs: float) -> void:
	await _film_until(func() -> bool: return false, secs)


func _film_until(done: Callable, most_s: float) -> void:
	for i: int in int(most_s * CLIP_FPS):
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(_clip.path_join("f%04d.jpg" % _clip_n), 0.9)
		_clip_n += 1
		if done.call():
			return


func _until(mood: int) -> void:
	for i: int in 900:
		if int(_bugs.get("mood")) == mood:
			return
		await physics_frame
	print("[beetle] mood %d never came (it is %d)" % [mood, int(_bugs.get("mood"))])


## Two pictures of one instant: the player's view, and one from beside the beetle.
func _shoot(shot: String) -> void:
	paused = true
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_shots.path_join(shot + ".png"))
	var game_cam := root.get_camera_3d()
	var cam := Camera3D.new()
	root.add_child(cam)
	var up := _bugs.global_position.normalized()
	var out := (_bugs.global_position - _lumi.global_position).slide(up).normalized()
	var mid := _bugs.global_position + up * 0.7 - out * minf(1.0, _bugs.global_position.distance_to(_lumi.global_position) * 0.3)
	cam.global_position = mid + out.cross(up) * 4.2 - out * 2.2 + up * 1.3
	cam.look_at(mid, up)
	cam.current = true
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_shots.path_join(shot + "_side.png"))
	game_cam.current = true
	cam.queue_free()
	paused = false
