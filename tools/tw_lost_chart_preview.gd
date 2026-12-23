extends Node
## Dev: the sea chart of "The lost ferry" and its small card, without the globe. Plays the chart
## with parsed input events, checks what it answers and saves a picture of each state:
##   xvfb-run ... godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##       res://tools/tw_lost_chart_preview.tscn -- --mask=/abs/mask.png --out=/abs/prefix [--scale=1.5] [--stills] [--calm]
## The mask is a square coast picture, bright = land, north up.

const Chart := preload("res://planet/planets/tidewell/lost_chart.gd")
const Card := preload("res://planet/planets/tidewell/lost_chart_card.gd")

var _out: String = "/tmp/lost_chart"
var _chart: Chart
var _marked: int = 0
var _closed: int = 0
var _bad: int = 0


func _ready() -> void:
	var mask := ""
	var stills: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mask="):
			mask = a.trim_prefix("--mask=")
		elif a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--scale="):
			get_tree().root.content_scale_factor = float(a.trim_prefix("--scale="))
		elif a == "--stills":
			stills = true
		elif a == "--calm":
			Settings.reduced_motion = true
	_chart = Chart.new()
	add_child(_chart)
	_chart.marked.connect(func() -> void: _marked += 1)
	_chart.closed.connect(func() -> void: _closed += 1)
	var t0: int = Time.get_ticks_usec()
	_chart.setup(_data(_baked(mask)))
	print("CHART setup %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	await get_tree().create_timer(1.0).timeout
	t0 = Time.get_ticks_usec()
	_chart._wait_for_print()
	print("CHART names and depths %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	if stills:
		await _stills()
	else:
		await _play()
		await _cards()
	print("CHART checks failed: %d" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


func _baked(path: String) -> Image:
	var src := Image.load_from_file(path)
	var n: int = src.get_width()
	var asked: Array[int] = [0]
	var img: Image = Chart.bake(func(at: Vector2) -> bool:
		asked[0] += 1
		return src.get_pixel(clampi(int((at.x + 1.0) * 0.5 * n), 0, n - 1), clampi(int((1.0 - at.y) * 0.5 * n), 0, n - 1)).r > 0.5, n)
	print("CHART bake asked %d of %d" % [asked[0], n * n])
	return img


func _data(img: Image) -> Dictionary:
	return {"image": img, "half_m": 2100.0, "cross": Vector2(-29.06, -254.72), "tolerance_m": 60.0, "posts": [
		{"at": Vector2(1288.2, 110.6), "name": "Red Cape", "deg": 254.5},
		{"at": Vector2(-2.7, -723.8), "name": "Long Neck", "deg": 356.78},
		{"at": Vector2(-351.2, 204.2), "name": "Gull Head", "deg": 144.93}]}


func _check(ok: bool, what: String) -> void:
	print("CHART %s  %s" % ["ok  " if ok else "FAIL", what])
	_bad += 0 if ok else 1


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func _shot(tag: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_out, tag])


func _key(code: Key, down: bool = true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _tap(code: Key) -> void:
	_key(code)
	await get_tree().process_frame
	_key(code, false)
	await get_tree().process_frame
	await get_tree().process_frame


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame


func _stick(v: Vector2) -> void:
	for axis: int in 2:
		var e := InputEventJoypadMotion.new()
		e.axis = (JOY_AXIS_LEFT_X if axis == 0 else JOY_AXIS_LEFT_Y) as JoyAxis
		e.axis_value = v[axis]
		Input.parse_input_event(e)


func _mouse(by: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = by
	Input.parse_input_event(e)
	await get_tree().process_frame


## Steers with the stick until the dividers are within `m` metres of `to`.
func _steer(to: Vector2, m: float) -> bool:
	var until: int = Time.get_ticks_msec() + 40000
	while _chart.pin_at().distance_to(to) > m and Time.get_ticks_msec() < until:
		var d: Vector2 = to - _chart.pin_at()
		var s: Vector2 = d.normalized() * clampf(d.length() / 300.0, 0.32, 1.0)
		_stick(Vector2(s.x, -s.y))
		await get_tree().process_frame
	_stick(Vector2.ZERO)
	await get_tree().process_frame
	return _chart.pin_at().distance_to(to) <= m * 1.5


func _play() -> void:
	var cross := Vector2(-29.06, -254.72)
	_chart.open(0, false, false)
	_check(_chart.is_open and get_tree().paused, "open pauses the tree")
	await _wait(0.6)
	await _shot("1_empty")
	await _tap(KEY_E)
	_check(not _chart.is_open and not get_tree().paused and _closed == 1, "interact closes and unpauses")
	_chart.open(1, false, false)
	await get_tree().process_frame
	await _tap(KEY_ESCAPE)
	_check(not _chart.is_open and _closed == 2, "Esc closes")
	_chart.open(1, false, false)
	await get_tree().process_frame
	await _pad(JOY_BUTTON_START)
	_check(not _chart.is_open and _closed == 3, "Start closes")
	_chart.open(2, true, false)
	await get_tree().process_frame
	await _tap(KEY_E)
	_check(_chart.is_open, "interact while the line is drawn only skips")
	await _shot("2_two_lines")
	await _tap(KEY_E)
	_check(not _chart.is_open and _closed == 4, "then it closes")
	_chart.open(3, true, true)
	for f: Array in [["3_ruler_in", 0.3], ["4_ruling", 1.0], ["5_ruler_out", 1.75]]:
		while _chart._t < float(f[1]) and _chart._state == Chart.INKING:
			await get_tree().process_frame
		await _shot(str(f[0]))
	while _chart._state == Chart.INKING:
		await get_tree().process_frame
	await _wait(0.8)
	var from: Vector2 = _chart.pin_at()
	await _mouse(Vector2(12.0, 0.0))
	var by: Vector2 = _chart.pin_at() - from
	_check(by.x > 5.0 and by.x < 200.0 and absf(by.y) < 0.01, "the mouse moves the dividers gently (%.0f m for 12 px)" % by.x)
	from = _chart.pin_at()
	_key(KEY_D)
	await get_tree().process_frame
	await get_tree().process_frame
	_key(KEY_D, false)
	await get_tree().process_frame
	by = _chart.pin_at() - from
	_check(by.x > 0.0 and by.x < 60.0, "a tap on a key is a small step (%.0f m)" % by.x)
	await _shot("6_marking")
	await _pad(JOY_BUTTON_A)
	_check(_chart.is_open and _marked == 0 and _chart._state == Chart.MARKING, "a wrong mark costs nothing")
	await _shot("7_wrong")
	_check(await _steer(cross + Vector2(20.0, 20.0), 25.0), "the stick reaches the crossing")
	await _shot("8_on_the_crossing")
	await _pad(JOY_BUTTON_A)
	while _chart._state == Chart.SETTLING:
		await get_tree().process_frame
	while _chart._state == Chart.RINGING and _chart._t < 1.1:
		await get_tree().process_frame
	await _shot("9_ringing")
	while _chart._state == Chart.RINGING:
		await get_tree().process_frame
	_check(_marked == 1 and _chart.is_open and _chart.pin_at().is_equal_approx(cross), "a right mark is taken, on the crossing")
	await _wait(0.5)
	await _shot("10_marked")
	var until: int = Time.get_ticks_msec() + 15000
	while _chart.is_open and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	_check(not _chart.is_open and _closed == 5 and _marked == 1 and not get_tree().paused, "it closes by itself")
	_chart.open(3, false, true)
	await get_tree().process_frame
	await _tap(KEY_ESCAPE)
	_check(not _chart.is_open and _marked == 1 and _closed == 6, "leaving without a mark")


func _stills() -> void:
	_chart.open(3, false, true)
	await _wait(1.0)
	_chart._try_mark()
	await _shot("marking")
	_chart._ring_done()
	await _wait(0.5)
	await _shot("marked")


func _cards() -> void:
	var back := ColorRect.new()
	back.color = Color(0.20, 0.36, 0.42)
	back.size = get_viewport().get_visible_rect().size
	add_child(back)
	var casts: Array = [[Vector2(60, 70), 12, 0.15], [Vector2(-70, 40), 9, 0.0], [Vector2(20, -40), 21, 0.55],
		[Vector2(-30, -70), 24, 0.75], [Vector2(-55, -28), 27, 0.9], [Vector2(-12, -8), 18, 0.35]]
	for i: int in 3:
		var card := Card.new()
		card.setup(150.0)
		card.position = Vector2(60.0 + i * 300.0, 60.0)
		card.caption = ["Drop the lead inside the ring", "3 casts. Getting deeper.", "6 casts. She must be close now."][i]
		card.show_at([Vector2(-400, 60), Vector2(20, -40), Vector2(-12, -60)][i], [80.0, 200.0, 310.0][i], casts.slice(0, i * 3))
		add_child(card)
	await get_tree().process_frame
	await _shot("card")
