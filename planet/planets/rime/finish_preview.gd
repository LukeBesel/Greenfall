extends "res://planet/planets/rime/site_preview.gd"
## [rime-finish] Rime's 100% moment on its own (planet/planets/rime/rime_finish.gd), without the
## globe: a restored drill camp from site_preview.gd, Lumi in the yard, then the moment.
##   godot --path . res://planet/planets/rime/finish_preview.tscn -- --site-stage=1 --site-restore=1
##     --site-lumi=x,z --time=0..1 --finish-at=S (default 1) --finish-skip=S (Esc S seconds in)
##     --finish-free=S (frees it S seconds in, as a quit does) --finish-twice (plays it again)
##     --intro-frames=DIR --intro-every=K (frames, with --fixed-fps; tools/intro_sheet.py)
##     --rime-finish-stills=3,9.5,14 --rime-finish-out=/abs/DIR (single pictures, then the film ends)
##     --finish-after=/abs/FILE.jpg (the opened water as it stays, from --finish-cam=side,up,along)
## Prints [finish-preview] lines: how often `finished` came, and whether the camera came back.

const RimeFinish := preload("res://planet/planets/rime/rime_finish.gd")

var patch: Node3D  # the moment reads world.patch like the game's
var daylight: float = 0.0  # the moment reads it where the sky has no day amount of its own
var _moment: Node
var _count: int = 0
var _at: float = 1.0
var _started: bool = false
var _skip_at: float = -1.0
var _free_at: float = -1.0
var _again: bool = false
var _done_t: float = -1.0
var _play_cam: Camera3D


func _ready() -> void:
	super()
	patch = _lumi
	_plain()
	_at = DevHooks.get_f("finish-at", 1.0)
	_skip_at = DevHooks.get_f("finish-skip", -1.0)
	_free_at = DevHooks.get_f("finish-free", -1.0)
	_again = DevHooks.has("finish-twice")
	if DevHooks.has("finish-calm"):  # the film with Reduced motion on (not saved)
		Settings.reduced_motion = true
	_play_cam = _cam


## The level ice round the camp, as the globe has it outside the camp's own drifts.
func _plain() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(900.0, 900.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.23, 0.2)  # earth, as cleaned ground can be: the lead brings its own ice
	m.roughness = 0.85
	pm.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Plain"
	mi.mesh = pm
	mi.position = Vector3(0, -0.02, 0)
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(900.0, 1.0, 900.0)
	cs.shape = box
	cs.position = Vector3(0, -0.52, 0)
	body.add_child(cs)
	add_child(body)


func _start() -> void:
	_moment = RimeFinish.play(self, {"planet": "rime", "index": 3, "lumi": _lumi, "site": site})
	_moment.connect("finished", func() -> void:
		_count += 1
		_done_t = _t
		print("[finish-preview] finished #%d at %.1f s" % [_count, _t]))


func _process(delta: float) -> void:
	super(delta)
	if not _started and _t >= _at:
		_started = true
		_start()
	if not is_instance_valid(_moment):
		if _started and _free_at >= 0.0 and _t > _at + _free_at + 2.0:
			print("[finish-preview] freed midway: camera back=%s finished=%d" % [str(get_viewport().get_camera_3d() == _play_cam), _count])
			get_tree().quit()
		return
	var ft: float = float(_moment.get("_t"))
	if _skip_at >= 0.0 and ft >= _skip_at:
		_skip_at = -1.0
		var ev := InputEventAction.new()
		ev.action = "ui_cancel"
		ev.pressed = true
		Input.parse_input_event(ev)
		print("[finish-preview] Esc at %.1f s" % ft)
	if _free_at >= 0.0 and ft >= _free_at:
		_moment.queue_free()
		return
	if DevHooks.has("finish-after") and bool(_moment.get("done")):
		_after_picture()
		return
	if _done_t >= 0.0 and _t > _done_t + 2.0 and not DevHooks.has("intro-frames"):
		if _again:
			_again = false
			_done_t = -1.0
			_count = 0
			_start()
			return
		print("[finish-preview] end: finished=%d camera back=%s time_scale=%.1f films=%d" % [_count,
			str(get_viewport().get_camera_3d() == _play_cam), Engine.time_scale, get_tree().get_nodes_in_group(StoryScene.FILMS).size()])
		get_tree().quit()


var _after_n: int = 0


## Dev: the opened water as it stays, from the bank (--finish-cam=side,up,along,look_side,look_up).
func _after_picture() -> void:
	var c: PackedStringArray = DevHooks.get_s("finish-cam", "12,4,17,-20,1").split(",")
	var fb: Basis = _moment.get("_fb")
	var o: Vector3 = _moment.get("_o")
	var side: float = _moment.get("_side")
	_cam.current = true
	_cam.fov = 60.0
	_cam.position = o + fb * Vector3(float(c[0]) * side, float(c[1]), float(c[2]))
	_cam.look_at(o + fb * Vector3(float(c[3]) * side, float(c[4]), float(c[2])), Vector3.UP)
	_after_n += 1
	if _after_n == 40:
		get_viewport().get_texture().get_image().save_jpg(DevHooks.get_s("finish-after", "/tmp/after.jpg"), 0.92)
		get_tree().quit()
