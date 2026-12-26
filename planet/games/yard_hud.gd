extends "res://planet/races/race_hud.gd"
## What a yard game shows: the points, what is left, the result (yard_games.gd). The same plate as a race.


func show_points(points: int, left: String, aim: String) -> void:
	_middle = false
	_clock.text = str(points)
	_gate.text = left
	_gap.text = aim
	_gap.add_theme_color_override("font_color", UITheme.CREAM)


func show_result(points: int, words: String, more: String = "") -> void:
	_middle = true
	_note_t = 0.0
	_panel.reset_size()
	_panel.visible = true
	_clock.text = tr("Score: %d") % points
	_gate.text = words
	_gap.text = more
	_gap.add_theme_color_override("font_color", UITheme.GREEN)
	_big.text = ""


func show_line(words: String) -> void:
	_middle = true
	_panel.reset_size()
	_clock.text = ""
	_gate.text = words
	_gap.text = ""
