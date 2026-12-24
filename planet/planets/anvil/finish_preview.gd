extends Node3D
## [anvil-finish] Plays Anvil's finish moment (finish_scene.gd) on its own, without the game world.
##   gf render --path . res://planet/planets/anvil/finish_preview.tscn -- --no-intro --quality=1 [flags]
## Flags:
##   --finish-shots=/abs/PREFIX --finish-at=3,9,14,20,26,31   one still per listed second
##                              (PREFIX_02.0.png ...), each set with seek(); then quits
##   --finish-frames=/abs/DIR [--finish-every=N]   plays it once and saves every Nth frame as
##                              DIR/f_SSSSSS.jpg (hundredths of a second, tools/intro_sheet.py's
##                              names); run with --fixed-fps 10 so film time does not depend on
##                              the machine; then quits
##   --finish-from=S            start S seconds in (frames run); --finish-loop: play again at the end
##   --finish-no-cast / --finish-no-caption        without Lumi and Juno / without the line
##   --finish-worlds=V,O,T,R    how green the other four worlds are, 0..1 (default: this save's own)
##   --finish-build-times       prints how long each piece of the set takes to build
##   --finish-settle=N          frames to draw before each still (default 6)
##   --finish-cam="x,y,z,lx,ly,lz,fov;..."  look-dev: the stills are taken from these cameras
##                              (site metres, one per listed second) instead of the film's own
## With no flags it plays once and holds the last frame. Esc / B skips to the end, Space plays again.

var _scene: AnvilFinish
var _frames_dir: String = ""
var _every: int = 1
var _n: int = 0


func _ready() -> void:
	var opts: Dictionary = {"cast": not DevHooks.has("finish-no-cast"), "caption": not DevHooks.has("finish-no-caption")}
	if DevHooks.has("time"):
		opts["hour"] = DevHooks.get_f("time", 0.4)
	if DevHooks.has("finish-worlds"):
		var said: PackedFloat64Array = DevHooks.get_s("finish-worlds", "").split_floats(",")
		var worlds: Dictionary = {}
		for i: int in mini(said.size(), 4):
			worlds[["verdance", "ochre", "tidewell", "rime"][i]] = said[i]
		opts["worlds"] = worlds
	_scene = AnvilFinish.build(self, opts)
	_scene.cue.connect(func(id: String, at: float) -> void: print("[anvil-finish] cue %.1f %s" % [at, id]))
	_scene.finished.connect(_on_finished)
	if DevHooks.has("finish-shots"):
		_stills.call_deferred()
		return
	_frames_dir = DevHooks.get_s("finish-frames", "")
	_every = maxi(1, int(DevHooks.get_f("finish-every", 1.0)))
	if _frames_dir != "":
		DirAccess.make_dir_recursive_absolute(_frames_dir)
	_scene.play()
	if DevHooks.has("finish-from"):
		_scene.seek(DevHooks.get_f("finish-from", 0.0))
	print("[anvil-finish] preview playing, %.0f s" % _scene.duration_s)


func _stills() -> void:
	var prefix: String = DevHooks.get_s("finish-shots", "screenshots/anvil_finish")
	var settle: int = int(DevHooks.get_f("finish-settle", 6.0))
	_scene.camera.current = true
	var cams: PackedStringArray = DevHooks.get_s("finish-cam", "").split(";", false)
	var n: int = 0
	for s: String in DevHooks.get_s("finish-at", "3,9,14,20,26,31,36,44.5").split(","):
		var at: float = float(s)
		_scene.seek(at)
		for i: int in settle:
			await get_tree().process_frame
			if n < cams.size():
				var c: PackedFloat64Array = cams[n].split_floats(",")
				if c.size() >= 7:
					_scene.view(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]), c[6])
		n += 1
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_%04.1f.png" % [prefix, at])
	print("[anvil-finish] stills done")
	get_tree().quit()


func _process(_delta: float) -> void:
	if _frames_dir == "" or not _scene.playing:
		return
	_n += 1
	if _n < 3 or _n % _every != 0:  # the first frames are drawn before the set is up
		return
	var img: Image = get_viewport().get_texture().get_image()
	img.save_jpg("%s/f_%06d.jpg" % [_frames_dir, int(round(_scene.t * 100.0))], 0.9)


func _on_finished() -> void:
	print("[anvil-finish] finished at %.1f s" % _scene.t)
	if _frames_dir != "":
		get_tree().quit()
	elif DevHooks.has("finish-loop"):
		_scene.play.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if Settings.just_pressed(event, "ui_cancel"):
		_scene.skip()
	elif Settings.just_pressed(event, "ui_accept"):
		_scene.play()
