extends Node3D
## [tw-finish] Dev: Tidewell's finish set (planet/planets/tidewell/finish_set.gd) on its own, without the
## globe: stills in about a minute.
##   godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/tw_finish_stills.tscn -- \
##       --no-intro --quality=1 --tw-shots=/abs/PREFIX --tw-at=3,9,14,20,28,36,44
##   --tw-frames=/abs/DIR --tw-step=0.25 [--tw-from=S --tw-to=S]   the film as pictures, a step apart
##   --tw-cam="x,y,z,lx,ly,lz,fov"   look about: this camera in place of the film's own

const FilmSet := preload("res://planet/planets/tidewell/finish_set.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var t0: int = Time.get_ticks_msec()
	var made: Dictionary = FilmSet.make_data(Settings.quality <= Settings.Quality.LOW)
	print("[tw-finish] the set's numbers: %d ms" % (Time.get_ticks_msec() - t0))
	var film: Node3D = FilmSet.new()
	add_child(film)
	var slow: Array[int] = [Time.get_ticks_msec()]
	await film.build(made, func() -> void:
		print("[tw-finish]   step %d ms" % (Time.get_ticks_msec() - slow[0]))
		await get_tree().process_frame
		slow[0] = Time.get_ticks_msec())
	(film.get("camera") as Camera3D).current = true
	var times: PackedFloat64Array = DevHooks.get_s("tw-at", "3").split_floats(",")
	var dir: String = DevHooks.get_s("tw-frames", "")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
		times = PackedFloat64Array()
		var at: float = DevHooks.get_f("tw-from", 0.0)
		while at < DevHooks.get_f("tw-to", 46.5):
			times.append(at)
			at += DevHooks.get_f("tw-step", 0.25)
	for i: int in times.size():
		film.call("seek", times[i])
		var c: PackedFloat64Array = DevHooks.get_s("tw-cam", "").split_floats(",", false)
		if c.size() >= 7:
			var cam: Camera3D = film.get("camera")
			cam.look_at_from_position(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]), Vector3.UP)
			cam.fov = c[6]
		for k: int in (3 if dir == "" else 1):
			await get_tree().process_frame
		if DisplayServer.get_name() == "headless":  # only that it all runs
			continue
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		if dir != "":
			img.save_jpg("%s/f_%06d.jpg" % [dir, int(round(times[i] * 100.0))], 0.92)
		else:
			img.save_png("%s_%04.1f.png" % [DevHooks.get_s("tw-shots", "/tmp/tw/s"), times[i]])
	print("[tw-finish] stills done, %d ms" % (Time.get_ticks_msec() - t0))
	get_tree().quit()
