extends RefCounted
## Dev: draws ui/treasure_pictures.png, the small pictures of the treasures in the Codex, from the
## game's own models (story/treasure_props.gd). Run the layout audit with a window:
##   godot --path . -- --fresh --orbit --no-intro --ui-audit --ui-audit-screens=keepsakes --treasure-pictures=/abs/ui/treasure_pictures.png
## A new treasure: add its kind to TreasureShelf.PICTURES (at the end) and run this again.


static func bake(host: Node, path: String) -> void:
	var px: int = TreasureShelf.PICTURE_PX
	var n: int = TreasureShelf.PICTURES.size()
	var cols: int = TreasureShelf.PICTURE_COLS
	var sheet := Image.create(cols * px, ceili(float(n) / cols) * px, false, Image.FORMAT_RGBA8)
	for i: int in n:
		var stage: SubViewportContainer = TreasureShelf._turntable(TreasureShelf.PICTURES[i], Vector2(px, px), true, 0.0)
		(stage.get_child(0) as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
		host.add_child(stage)
		for k: int in 6:
			await host.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = (stage.get_child(0) as SubViewport).get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(px, px)
		sheet.blit_rect(img, Rect2i(0, 0, px, px), Vector2i(i % cols, i / cols) * px)
		stage.queue_free()
	print("[treasure-pictures] %s: %s" % [path, error_string(sheet.save_png(path))])
