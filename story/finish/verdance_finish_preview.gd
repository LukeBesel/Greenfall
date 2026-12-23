extends Node3D
## [verdance-finish] Verdance's film at 100% without the game round it: stills and frames.
##   render.sh --small 500 res://story/finish/verdance_finish_preview.tscn -- --no-intro --quality=1 [flags]
## Flags:
##   --vf-shots=/abs/PREFIX --vf-at=2,8,14   one still per second listed (PREFIX_02.0.png), then quits
##   --vf-cam="x,y,z,lx,ly,lz,fov;..."       look-dev: those cameras for the stills, in turn
##   --vf-settle=N                           frames drawn before each still (default 4)
##   --vf-frames=/abs/DIR [--vf-every=N] [--vf-from=S] [--vf-to=S]   plays the show itself, lines and
##        dissolve too, and saves every Nth frame as DIR/f_SSSSSS.jpg (run with --fixed-fps 10)
## With no flags it plays the show once.


## What the show asks of a world (story/cine.gd): nothing is there, so nothing is handed back.
class Stage extends Node3D:
	var hud := CanvasLayer.new()
	var music: Node = null

	func _init() -> void:
		add_child(hud)


var _dir: String = ""
var _n: int = 0
var _show: VerdanceFinish
var _set: VerdanceFinishSet


func _ready() -> void:
	if DevHooks.has("vf-shots"):
		_stills.call_deferred()
		return
	_dir = DevHooks.get_s("vf-frames", "")
	if _dir != "":
		DirAccess.make_dir_recursive_absolute(_dir)
	var stage := Stage.new()
	add_child(stage)
	var subs := Subtitles.new()
	subs.world = stage
	stage.add_child(subs)
	_show = VerdanceFinish.hook(stage, {"lumi": stage}) as VerdanceFinish
	_show.finished.connect(func() -> void: get_tree().quit())


func _stills() -> void:
	_set = VerdanceFinishSet.new()
	add_child(_set)
	var t0: int = Time.get_ticks_msec()
	await _set.build(get_tree().process_frame)
	print("[verdance-finish] set up in %d ms" % (Time.get_ticks_msec() - t0))
	var cams: PackedStringArray = DevHooks.get_s("vf-cam", "").split(";", false)
	var n: int = 0
	for s: String in DevHooks.get_s("vf-at", "2,8,14,20,25,29,34,45").split(","):
		for i: int in int(DevHooks.get_f("vf-settle", 4.0)):
			_set.apply(float(s))
			if n < cams.size():
				var c: PackedFloat64Array = cams[n].split_floats(",")
				_set.view(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]), c[6])
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_%d_%04.1f.png" % [DevHooks.get_s("vf-shots", "/tmp/vf"), n, float(s)])
		n += 1
	get_tree().quit()


func _process(_delta: float) -> void:
	if _dir == "" or not is_instance_valid(_show) or _show.film == null or not _show.film.ready_to_show:
		return
	if DevHooks.has("vf-from") and _show.t < DevHooks.get_f("vf-from", 0.0) - 1.0:
		_show.t = DevHooks.get_f("vf-from", 0.0) - 1.0
	_n += 1
	if _show.t > DevHooks.get_f("vf-to", 99.0):
		get_tree().quit()
	elif _n % maxi(1, int(DevHooks.get_f("vf-every", 1.0))) == 0:
		get_viewport().get_texture().get_image().save_jpg("%s/f_%06d.jpg" % [_dir, _n], 0.92)
