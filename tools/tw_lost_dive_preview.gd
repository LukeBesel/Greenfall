extends Node
## Dev: plays the dive at the lost ferry (planet/planets/tidewell/lost_dive.gd) by itself, without the
## globe. It presses what want() asks for, prints how long each thing took and quits, 1 after a FAIL.
##   godot --headless --path . --fixed-fps 30 tools/tw_lost_dive_preview.tscn -- --fresh
##   ... --dive-shots=/abs/dir   with a display: saves pictures of the moments that matter
##   ... --dive-stop=01_first     quits after that picture
##   ... --dive-done=net,bell    starts with these up;  --dive-calm = reduced motion
##   ... --dive-slow             a player who never minds the swell, just holds

const Dive := preload("res://planet/planets/tidewell/lost_dive.gd")
const LIMIT_S: float = 420.0

var _dive: CanvasLayer
var _shots: String = ""
var _taken: Dictionary = {}
var _up: Array[String] = []
var _clock: float = 0.0
var _last: float = 0.0
var _fails: int = 0
var _shut: bool = false
var _triangles: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _arg(key: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a == "--" + key:
			return "1"
		if a.begins_with("--" + key + "="):
			return a.get_slice("=", 1)
	return ""


func _run() -> void:
	_shots = _arg("dive-shots")
	Settings.reduced_motion = _arg("dive-calm") != ""
	var done: Array = Array(_arg("dive-done").split(",", false))
	var before: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_dive = Dive.new()
	_dive.connect("raised", func(id: String) -> void:
		print("[dive] %s is up after %.1f s" % [id, _clock - _last])
		_last = _clock
		_up.append(id))
	_dive.connect("closed", func() -> void: _shut = true)
	_dive.call("open", self, done)
	_say("the tree is paused", get_tree().paused)
	var slowest: int = 0
	var at: int = Time.get_ticks_usec()
	while _dive.get("_silt") == null:
		await get_tree().process_frame
		slowest = maxi(slowest, Time.get_ticks_usec() - at)
		at = Time.get_ticks_usec()
	print("[dive] slowest frame while building: %d ms" % int(slowest / 1000.0))
	await get_tree().process_frame
	_triangles = _count(_dive.get("_port"))
	_say("%d triangles" % _triangles, _triangles < 120000)
	var port: SubViewport = _dive.get("_port")
	while not _shut and _clock < LIMIT_S:
		if _shots != "":
			port.render_target_update_mode = SubViewport.UPDATE_DISABLED
			await _maybe_shoot(port)
		if _shut:
			break
		_play(_dive.call("want"))
		await get_tree().process_frame
		_clock += get_process_delta_time()
	_press("interact", 0.0)
	_say("it closed by itself after %.1f s" % _clock, _shut)
	_say("everything came up in order: %s" % ", ".join(_up), done + _up == ["net", "bell", "box"])
	_say("the tree runs again", not get_tree().paused)
	await get_tree().process_frame
	await get_tree().process_frame
	_dive.queue_free()
	await get_tree().process_frame
	_say("nothing is left behind", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) <= before)
	await _leave_and_return()
	get_tree().quit(1 if _fails > 0 else 0)


## Leaves in the middle with the cancel action and opens the same node again.
func _leave_and_return() -> void:
	_shut = false
	_dive = Dive.new()
	_dive.connect("closed", func() -> void: _shut = true)
	_dive.call("open", self, ["net"])
	for k: int in 90:
		await get_tree().process_frame
	_tap("ui_cancel")
	for k: int in 60:
		await get_tree().process_frame
	_say("the cancel action closes it", _shut and not get_tree().paused)
	_dive.call("open", self, ["net", "bell"])
	for k: int in 90:
		await get_tree().process_frame
	_say("it opens again at the next thing", str((_dive.call("progress") as Dictionary)["id"]) == "box")
	_dive.queue_free()
	await get_tree().process_frame
	_say("freed while open it gives the game back", not get_tree().paused)


func _play(want: Dictionary) -> void:
	var move: Vector2 = want["move"]
	_press("move_right", maxf(move.x, 0.0))
	_press("move_left", maxf(-move.x, 0.0))
	_press("move_forward", maxf(move.y, 0.0))
	_press("move_back", maxf(-move.y, 0.0))
	var hold: bool = want["hold"]
	if _arg("dive-slow") != "" and bool((_dive.call("progress") as Dictionary)["hauling"]):
		hold = true
	_press("interact", 1.0 if hold else 0.0)


func _press(action: String, strength: float) -> void:
	if strength > 0.02:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _tap(action: String) -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)


func _maybe_shoot(port: SubViewport) -> void:
	var p: Dictionary = _dive.call("progress")
	var id: String = str(p["id"])
	var won: float = p["won"]
	var state: int = _dive.get("_state")
	var in_state: float = _dive.get("_in_state")
	var name_: String = ""
	if state == Dive.DIP and in_state > 0.85 and not _taken.has("00_dip"):
		name_ = "00_dip"
	elif state == Dive.DIP and in_state > 1.5:
		name_ = "01_first"
	elif state == Dive.AIM and in_state > 2.6 and not _taken.has(id + "_1_over"):
		name_ = id + "_1_over"
	elif state == Dive.HAUL and won > 0.22 and not _taken.has(id + "_2_haul"):
		name_ = id + "_2_haul"
	elif state == Dive.HAUL and won > 0.6:
		name_ = id + "_3_high"
	elif state == Dive.REST and in_state > 5.8:
		name_ = "99_last"
	if name_ == "" or _taken.has(name_):
		return
	_taken[name_] = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for k: int in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_shots, name_])
	if _arg("dive-stop") == name_:
		get_tree().quit()


func _count(root: Node) -> int:
	var n: int = 0
	for mi: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if mi is MeshInstance3D and (mi as MeshInstance3D).mesh:
			n += _faces((mi as MeshInstance3D).mesh)
		elif mi is MultiMeshInstance3D:
			n += _faces((mi as MultiMeshInstance3D).multimesh.mesh) * (mi as MultiMeshInstance3D).multimesh.instance_count
	return n


func _faces(mesh: Mesh) -> int:
	return int(mesh.get_faces().size() / 3.0)


func _say(what: String, ok: bool) -> void:
	if not ok:
		_fails += 1
	print("[dive] %s %s" % ["ok  " if ok else "FAIL", what])
