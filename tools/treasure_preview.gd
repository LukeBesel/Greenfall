extends Control
## [treasures] The Treasures shelf alone, no globe (about 20 s rendered): one picture per world with
## a sample of finds, to look at the models and the layout.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     res://tools/treasure_preview.tscn -- --out=/abs/prefix [--found=2] [--planets=verdance,ochre] [--select=mitten]
## Writes PREFIX_<planet>.png. It changes GameState.flags in memory only (no save).

var _out: String = "user://treasure_preview"


func _ready() -> void:
	_out = DevHooks.get_s("out", _out)
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.1, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	GameState.flags = {}
	var n_found: int = int(DevHooks.get_f("found", 2.0))
	var pids: Array = DevHooks.get_s("planets", ",".join(Treasures.planets())).split(",", false)
	for pid: String in pids:
		for d: Dictionary in Treasures.list(pid).slice(0, n_found):
			Treasures.keep(str(d["id"]))
	for pid: String in pids:
		await _shot(pid)
	get_tree().quit()


func _shot(pid: String) -> void:
	for c: Node in get_children():
		if c is PanelContainer:
			c.queue_free()
	var pc := PanelContainer.new()
	pc.position = Vector2(150, 90)
	pc.custom_minimum_size = Vector2(980, 540)
	pc.add_theme_stylebox_override("panel", UITheme.box(Color(0.06, 0.065, 0.07, 0.96), Color(1, 1, 1, 0.1), 1, 10, 20))
	add_child(pc)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	pc.add_child(body)
	TreasureShelf.shown = pid
	TreasureShelf.selected = str(Treasures.list(pid)[0]["id"])
	for want: String in DevHooks.get_s("select", "").split(",", false):  # --select=mitten: that card in the detail column
		if Treasures.planet_of(want) == pid:
			TreasureShelf.selected = want
	TreasureShelf.build(self, body, func(_b: Control) -> void: pass, func() -> void: pass)
	for i: int in 40:
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png("%s_%s.png" % [_out, pid])
	print("[treasure-preview] %s_%s.png" % [_out, pid])
