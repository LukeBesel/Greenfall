extends Node
## Dev: the end credits (ui/credits_roll.gd) alone, as pictures, in about a minute without the globe:
##   godot --path . --fixed-fps 10 res://tools/credits_preview.tscn -- --credits-frames=/abs/DIR
##       [--credits-every=K]  every K-th frame (10)      [--credits-green=G]  how clean Verdance is, 0..1 (1)
##       [--credits-langs=de,fr,..]  instead: one picture of the last seconds in each language
## File names are seconds since the planet came into view, in hundredths.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dir: String = DevHooks.get_s("credits-frames", "user://credits")
	DirAccess.make_dir_recursive_absolute(dir)
	var every: int = maxi(1, int(DevHooks.get_f("credits-every", 10.0)))
	var roll: CreditsRoll = CreditsRoll.play(self)
	var over: Array[bool] = [false]
	roll.finished.connect(func() -> void: over[0] = true)
	if DevHooks.has("credits-langs"):
		while roll._show_t < 0.0:
			await get_tree().process_frame
		for id: String in DevHooks.get_s("credits-langs", "en").split(","):
			Settings.locale_override = id
			Settings.apply_language()
			roll._slogan.text = tr(CreditsRoll.SLOGAN)
			roll._show_t = CreditsRoll.END_S - 2.0
			for i: int in 3:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.92)
		get_tree().quit()
		return
	var n: int = 0
	var painted: bool = false
	while not over[0]:
		await RenderingServer.frame_post_draw
		if not is_instance_valid(roll):
			break
		if roll._globe != null and not painted:
			painted = true
			roll._globe.set_restoration(DevHooks.get_f("credits-green", 1.0))
		if roll._show_t >= 0.0:
			if n % every == 0:
				get_viewport().get_texture().get_image().save_jpg("%s/%05d_%04d.jpg" % [dir, n, roundi(roll._show_t * 100.0)], 0.92)
			n += 1
		await get_tree().process_frame
	print("[credits-preview] %d frames in %s" % [n, dir])
	get_tree().quit()
