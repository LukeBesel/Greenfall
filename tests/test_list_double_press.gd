extends GutTest
## Something bought once leaves the workbench list at once, and the next row moves into its place.
## The second half of a double click, or a quick second A, then bought that one too.

const KEPT: Array[String] = ["flags", "stats", "world", "currencies"]

var _was: Dictionary = {}
var _built: Array[String] = []
var _menu: ListDetail


func before_each() -> void:
	for key: String in KEPT:
		_was[key] = GameState.get(key)
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.currencies = {"cubes": BigNum.from_float(1.0e9), "parts": BigNum.from_float(1.0e9)}
	_built.clear()


func after_each() -> void:
	for key: String in KEPT:
		GameState.set(key, _was[key])


func _show(provider: Callable) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1000  # above the test runner's own window, which would take the clicks
	add_child_autofree(layer)
	_menu = ListDetail.new()
	_menu.provider = provider
	_menu.categories = [["base", "Base"], ["glim", "Juno"]]
	_menu.size = Vector2(900, 480)
	layer.add_child(_menu)
	await wait_process_frames(4)


## Three one-time builds, gone from the list once built (as HubBuilds.listed does it).
func _builds() -> Array:
	var rows: Array = []
	for id: String in ["belt", "press", "tower"]:
		if not id in _built:
			rows.append({"id": id, "cat": "base", "name": id, "state": "ready", "action": "Build", "price": {"cubes": 10.0},
				"act": _build.bind(id)})
	return rows


func _build(id: String) -> bool:
	_built.append(id)
	return true


func _click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.position = at
		e.global_position = at
		e.pressed = down
		get_viewport().push_input(e, true)


func _price_tag(id: String) -> Vector2:
	return ((_menu._rows[id].get_meta("parts") as Array)[3] as Control).get_global_rect().get_center()


func test_a_double_click_on_a_price_builds_one_thing() -> void:
	await _show(_builds)
	var at := _price_tag("press")
	_click(at)
	await wait_process_frames(2)
	assert_eq(_built, ["press"] as Array[String])
	assert_almost_eq(_price_tag("tower"), at, Vector2(2, 2), "the next row now stands under the pointer")
	_menu._did_ms = Time.get_ticks_msec()  # however slow this machine is, the second click comes at once
	_click(at)
	await wait_process_frames(2)
	assert_eq(_built, ["press"] as Array[String], "the second half of the double click buys nothing")
	_menu._did_ms -= ListDetail.REACT_MS + 1
	_click(at)
	await wait_process_frames(2)
	assert_eq(_built, ["press", "tower"] as Array[String], "a click of its own does")


## The base's level: bought, it goes to the end of the list and stays for sale at its next price.
func _levels() -> Array:
	var rows: Array = []
	for id: String in (["locker", "level"] if "level" in _built else ["level", "locker"]):
		rows.append({"id": id, "cat": "base", "name": id, "state": "ready", "action": "Build", "price": {"cubes": 10.0},
			"act": _build.bind(id)})
	return rows


func test_a_double_click_on_a_row_that_moves_down_buys_once() -> void:
	await _show(_levels)
	var at := _price_tag("level")
	_click(at)
	await wait_process_frames(2)
	assert_almost_eq(_price_tag("locker"), at, Vector2(2, 2), "the Locker now stands under the pointer")
	_menu._did_ms = Time.get_ticks_msec()
	_click(at)
	await wait_process_frames(2)
	assert_eq(_built, ["level"] as Array[String], "the second half of the double click buys nothing")
	_menu._did_ms -= ListDetail.REACT_MS + 1
	_click(at)
	await wait_process_frames(2)
	assert_eq(_built, ["level", "locker"] as Array[String], "a click of its own does")


func test_the_row_that_moved_up_is_the_one_chosen() -> void:
	await _show(_builds)
	(_menu._rows["press"] as Button).grab_focus()
	_menu._do("press")
	await wait_process_frames(2)
	assert_eq(_menu._sel, "tower", "not back to the top of the list")
	assert_eq(get_viewport().gui_get_focus_owner(), _menu._rows["tower"])
	_menu._did_ms -= ListDetail.REACT_MS + 1
	_menu._do("tower")
	await wait_process_frames(2)
	assert_eq(_menu._sel, "belt", "the last row is gone: the one above it")
	assert_eq(get_viewport().gui_get_focus_owner(), _menu._rows["belt"])


func test_junos_last_level_does_not_buy_the_next_upgrade() -> void:
	Glim.set_found()
	(Glim.st()["tiers"] as Dictionary)["light"] = Glim.max_tier("light") - 1
	await _show(BenchLists._glim)
	_menu.select_id("glim_light")
	var before := Glim.total_tiers()
	_menu._do("glim_light")
	assert_eq(Glim.tier("light"), Glim.max_tier("light"))
	assert_false(_menu._rows.has("glim_light"), "finished: not in the list any more")
	_menu._did_ms = Time.get_ticks_msec()
	_menu._do(_menu._sel)
	assert_eq(Glim.total_tiers(), before + 1, "a double A bought %s as well" % _menu._sel)
