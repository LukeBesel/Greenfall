extends Node
## Dev: the progress globe (Tab, ui/progress_globe.gd) in the real game, without drawing the 3D world,
## so a software renderer takes seconds. Checks its place at every size and saves pictures.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 res://tools/progress_preview.tscn \
##     -- --fresh --orbit --no-intro --out=/abs/prefix [--orbit-planet=ochre] [--clean=40] [--locale=de] [--sizes=1280x720,1920x1080] [--texts=1.0,1.3]
## Prints `[progress]` lines, exit 1 when the panel touches another panel or leaves the screen.

var _bad: int = 0


func _ready() -> void:
	var world := (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	get_viewport().disable_3d = true
	add_child(world)
	var orb: SliceOrbit = null
	while orb == null or orb.layers == null or world.get("codex") == null or world.get("hud") == null:
		await get_tree().process_frame
		orb = world.get("orbit") as SliceOrbit
	await get_tree().create_timer(6.0).timeout
	var pilot := world.get("patch") as Patch
	if DevHooks.has("clean"):
		LifeDev.clean_cells(orb, orb.globe.grid.cells_around(orb.globe.cell_at(pilot.global_position), int(DevHooks.get_f("clean", 40.0))), 1)
	var hud := world.get("hud") as HUD
	var panel := hud.progress
	panel.open()
	panel._held = -1.0
	while not panel.sheet.ready():
		await get_tree().process_frame
	var map := world.get("globe") as GlobeView
	print("[progress] %s: %s, full count %.0f ms on its thread" % [orb.globe.site_manager.planet_id, map.reading(), panel.sheet.last_us / 1000.0])
	var t0 := Time.get_ticks_usec()
	for i: int in 20:
		panel._refresh()
	print("[progress] a refresh of the numbers takes %.2f ms" % ((Time.get_ticks_usec() - t0) / 20000.0))
	t0 = Time.get_ticks_usec()
	for i: int in 200:
		panel._place(0.016)
		panel._aim(0.016)
	print("[progress] a frame takes %.3f ms" % ((Time.get_ticks_usec() - t0) / 200000.0))
	for size: String in DevHooks.get_s("sizes", "1280x720").split(","):
		var wh := size.split("x")
		get_window().size = Vector2i(int(wh[0]), int(wh[1]))
		for ui: String in DevHooks.get_s("scales", "1.0").split(","):
			for text: String in DevHooks.get_s("texts", "1.0").split(","):
				Settings.ui_scale = float(ui)
				Settings.text_scale = float(text)
				Settings.apply_accessibility()
				Settings.changed.emit()
				get_window().content_scale_factor = float(ui)
				await get_tree().create_timer(1.2).timeout
				_check(hud, panel, "%s ui %s text %s" % [size, ui, text])
				if DevHooks.has("out"):
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s_%s_%s_%s.png" % [DevHooks.get_s("out", ""), size, ui, text])
	print("[progress] %s" % ("PASS" if _bad == 0 else "FAIL %d" % _bad))
	get_tree().quit(mini(_bad, 1))


func _check(hud: HUD, panel: ProgressGlobe, where: String) -> void:
	var r := panel.get_global_rect()
	var faults := PackedStringArray()
	if not panel.is_visible_in_tree() or not get_viewport().get_visible_rect().encloses(r):
		faults.append("hidden or off the screen")
	var others: Array[Rect2] = [hud.corner_rect(), hud.top_left_rect()]
	others.append_array(hud.bottom_panels())
	for o: Rect2 in others:
		if o.has_area() and o.intersects(r):
			faults.append("touches %s" % o)
	_bad += faults.size()
	print("[progress] %s: %s globe %d %s" % [where, r, int(panel._globe.size.x), "ok" if faults.is_empty() else "FAULT " + ", ".join(faults)])
