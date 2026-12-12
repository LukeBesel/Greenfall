extends Control
## [focus] Dev: a still of the menu feel without building the globe (rendered, quick).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     res://tools/focus_shot.tscn -- --focus-shot=pause --out=/abs/pause.png [--backdrop=/abs/play.png]
## pause: the pause menu driven by keys, the focus ring on Quit and its tooltip.
## bench: a workbench list (made-up rows) with the mouse on a price square that can't be paid yet.
## bench_keys: the same list driven by keys, the focus ring on the second row.
## Headless it prints where the ring and the tooltip are ([focus-shot] lines) and saves nothing.

var _feel: UIFeel


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bd: String = DevHooks.get_s("backdrop", "")
	if bd != "" and FileAccess.file_exists(bd):
		var tr_ := TextureRect.new()
		tr_.texture = ImageTexture.create_from_image(Image.load_from_file(bd))
		tr_.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(tr_)
	else:
		var cr := ColorRect.new()
		cr.color = Color(0.09, 0.11, 0.12)
		cr.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(cr)
	_run.call_deferred()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _run() -> void:
	await _wait(0.5)
	_feel = UIFeel.get_feel()
	match DevHooks.get_s("focus-shot", "pause"):
		"bench":
			await _bench(false)
		"bench_keys":
			await _bench(true)
		_:
			await _pause()
	var ring: Control = _feel.ring.target()
	var tip: Control = _feel.tip.showing()
	print("[focus-shot] ring on %s, tip for %s at %s: %s" % [ring, tip, _feel.tip.panel_rect(), " | ".join(_feel.tip.tip_lines())])
	var out: String = DevHooks.get_s("out", "")
	if out != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport(out)
	get_tree().quit()


func _pause() -> void:
	var pm := PauseMenu.new()
	add_child(pm)
	await get_tree().process_frame
	pm.open_menu()
	await _wait(0.3)
	_feel.pointer = false
	var quit: Button = null
	for b: Node in pm.find_children("*", "Button", true, false):
		if (b as Button).text == tr("Quit"):
			quit = b as Button
	if quit:
		quit.grab_focus()
	await _wait(1.0)


func _bench(keys: bool) -> void:
	var cl := CanvasLayer.new()
	cl.layer = 20
	add_child(cl)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	mc.theme = UITheme.get_theme()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(side, 70)
	cl.add_child(mc)
	var ld := ListDetail.new()
	ld.modules = true
	ld.categories = [["lumi", "Lumi"], ["base", "Base"]]
	ld.provider = func() -> Array: return _rows()
	mc.add_child(ld)
	await _wait(0.6)
	var row: Button = ld.first_button()
	if keys:
		_feel.pointer = false
		if row:
			row.grab_focus()
		await _wait(0.2)
		var e := InputEventAction.new()
		e.action = "ui_down"
		e.pressed = true
		Input.parse_input_event(e)
		await _wait(0.8)
		return
	if row:
		row.grab_focus(true)
	# The mouse on the third row's price square (one the cubes can't pay yet).
	var tags: Array[Node] = ld.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return (n as Control).tooltip_text != "" and (n as Control).mouse_filter == Control.MOUSE_FILTER_STOP)
	if tags.size() >= 3:
		var t: Control = tags[2] as Control
		var at: Vector2 = t.get_global_transform_with_canvas() * (t.size * 0.5)
		for i: int in 2:
			var mm := InputEventMouseMotion.new()
			mm.position = at + Vector2(i * 4, 0)
			mm.global_position = mm.position
			mm.relative = Vector2(4, 0)
			get_viewport().push_input(mm, true)
			await get_tree().process_frame
	await _wait(1.0)


static func _rows() -> Array:
	var have: float = GameState.get_currency("cubes").to_float()
	var out: Array = []
	var defs: Array = [
		["scoop", "Lumi", "Scoop size", "Carry more junk on every trip.", 2, 5, 40.0, "lumi"],
		["speed", "Lumi", "Hover speed", "Glide faster between heaps.", 1, 5, 65.0, "lumi"],
		["magnet", "Lumi", "Cube magnet", "Cubes fly to you from further away.", 0, 3, 900.0, "lumi"],
		["hopper", "Lumi", "Bigger hopper", "Hold more junk before you press it.", 0, 5, 1400.0, "lumi"],
		["bench", "Base", "Workbench lamp", "Work after dark.", 0, 1, 30.0, "base"],
	]
	for d: Array in defs:
		var price: float = float(d[6])
		out.append({"id": d[0], "cat": d[7], "icon": ["scoop", "star", "cube", "cube", "star"][out.size()], "icon_set": "hud",
			"name": d[2], "desc": d[3], "lv": d[4], "max": d[5], "price": {"cubes": price},
			"state": "ready" if have >= price else "short", "action": TranslationServer.translate("Upgrade"),
			"table": [], "requires": "", "act": func() -> bool: return false})
	return out
