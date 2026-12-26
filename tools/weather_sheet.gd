extends Node
## Dev: many weather pictures from one start of tools/sky_preview.tscn.
##   --weather-sheet="SPELL@CLEAN@TIME;SPELL@CLEAN@TIME;..." --sheet-out=/abs/prefix [--sheet-settle=2.5]
## Each item holds a spell ("-" for none; SPELL,0.5 for half strength) on a planet this healed (0..1)
## at this local time (0.5 noon, 0.75 sunset, 0.0 midnight) and writes prefix_0.png, prefix_1.png...
## --sheet-frames=N writes N frames in a row of each item (prefix_0_000.png...) for a clip.

var sky: SkyDirector
var weather: PlanetWeather


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = DevHooks.get_s("sheet-out", "user://sheet")
	var n: int = 0
	for item: String in DevHooks.get_s("weather-sheet", "").split(";", false):
		var a: PackedStringArray = item.split("@")
		var clean: float = float(a[1]) if a.size() > 1 else 0.0
		var share: float = 0.6 * pow(clean, 1.0 / 0.7)  # the share that gives this clarity
		sky.clean_fn = func() -> float: return share
		sky.local_clean_fn = func() -> float: return clean
		sky._clean = share
		sky.clarity = clean
		sky.haze = LocalAir.haze_target(share, 0.0, 0.0, clean)
		sky.time_of_day = float(a[2]) if a.size() > 2 else 0.5
		sky.spin = sky.phase_for(sky.time_of_day, sky.player_fn.call())
		weather.hold(a[0], clean)
		var until: float = Time.get_ticks_msec() + DevHooks.get_f("sheet-settle", 1.5) * 1000.0
		var frames: int = 0
		while Time.get_ticks_msec() < until or frames < 8:
			await get_tree().process_frame
			frames += 1
		var many: int = int(DevHooks.get_f("sheet-frames", 0.0))
		for f: int in maxi(1, many):
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if many > 0:
				img.save_png("%s_%d_%03d.png" % [out, n, f])
			else:
				img.save_png("%s_%d.png" % [out, n])
				print("[sheet] %d %s" % [n, item])
			await get_tree().process_frame
		n += 1
	get_tree().quit()
