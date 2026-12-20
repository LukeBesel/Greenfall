## O211 engine probe (Godot 4.7.2): when does a Button armed by a confirm press fire on a later release?
## Run in an empty project folder (it only needs a SceneTree): godot --headless --path <empty dir with project.godot> -s button_arm_probe.gd
extends SceneTree
var count := 0
var X: Button
var Y: Button
var layer: CanvasLayer
func _initialize() -> void:
	call_deferred("_run")
func _ev(dev, down):
	if dev == "joy":
		var e := InputEventJoypadButton.new(); e.button_index = JOY_BUTTON_A; e.pressed = down; return e
	var k := InputEventKey.new(); k.keycode = KEY_ENTER; k.physical_keycode = KEY_ENTER; k.pressed = down; return k
func _send(e):
	Input.parse_input_event(e); Input.flush_buffered_events()
	await process_frame
func _fresh():
	for c in root.get_children():
		if c is CanvasLayer: c.free()
	layer = CanvasLayer.new(); layer.layer = 10; root.add_child(layer)
	X = Button.new(); X.text = "Buy"; layer.add_child(X); X.position = Vector2(10,10)
	var l2 := CanvasLayer.new(); l2.layer = 11; root.add_child(l2)
	Y = Button.new(); Y.text = "Other"; l2.add_child(Y); Y.position = Vector2(300,10)
	count = 0
	X.pressed.connect(func(): count += 1)
	await process_frame
	X.grab_focus()
func _run() -> void:
	InputMap.action_add_event("ui_accept", _ev("joy", true))
	for dev in ["key", "joy"]:
		var cases := ["plain", "hide_show", "focus_away_back", "reparent", "layer_hide_show", "pause_release_unpause", "disable_enable", "pause_then_orphan_release"]
		for c in cases:
			await _fresh()
			await _send(_ev(dev, true))
			match c:
				"hide_show":
					X.hide(); await process_frame; X.show(); X.grab_focus()
				"focus_away_back":
					Y.grab_focus(); await process_frame; X.grab_focus()
				"reparent":
					layer.remove_child(X); await process_frame; layer.add_child(X); X.grab_focus()
				"layer_hide_show":
					layer.visible = false; await process_frame; layer.visible = true; X.grab_focus()
				"disable_enable":
					X.disabled = true; await process_frame; X.disabled = false
				"pause_release_unpause":
					paused = true; await process_frame
				"pause_then_orphan_release":
					paused = true; await process_frame
			await _send(_ev(dev, false))
			if c == "pause_release_unpause" or c == "pause_then_orphan_release":
				paused = false; await process_frame
			var mid := count
			if c == "pause_then_orphan_release":
				# a later lone release (e.g. of a press that opened this screen)
				await _send(_ev(dev, false))
			print(dev, " ", c, ": fired=", count, " (after first release=", mid, ")  has_focus=", X.has_focus())
	quit()
