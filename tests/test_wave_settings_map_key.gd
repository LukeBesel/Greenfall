extends GutTest
## The colour-blind colours can be switched while a planet is loaded. The globe on the map is then
## painted in the new colours, so the card beside it (bar, key, base rows) must show the same ones.

var _mode: int


func before_each() -> void:
	_mode = Settings.colorblind_mode
	_set_mode(ColorblindPalette.Mode.OFF)


func after_each() -> void:
	_set_mode(_mode)


## As the Settings screen does it, without a file.
func _set_mode(mode: int) -> void:
	Settings.colorblind_mode = mode
	Settings.changed.emit()


func _map() -> GlobeView:
	var g := GlobeView.new()
	g.areas_fn = func() -> Array: return [{"name": "Old Town", "ok": 37, "n": 120, "kind": "home", "here": true}]
	g.planet = PlanetData.new()
	add_child_autofree(g)
	g._refresh_text()
	return g


func _dot(row: Node) -> Color:
	return ((row.get_child(0) as Panel).get_theme_stylebox("panel") as StyleBoxFlat).bg_color


func _fill(bar: ProgressBar) -> Color:
	return (bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color


func _on_globe(state: int) -> Color:
	return UITheme.globe_state_color(state, GlobeView.COLORS[state])


func _check(g: GlobeView, when: String) -> void:
	assert_eq(_dot(g._legend.get_child(0)), _on_globe(PlanetData.State.JUNK), when + ": Trash")
	assert_eq(_dot(g._legend.get_child(1)), _on_globe(PlanetData.State.CLEAN), when + ": Clean")
	assert_eq(_dot(g._legend.get_child(2)), _on_globe(PlanetData.State.RESTORED), when + ": Green")
	assert_eq(_dot(g._rows.get_node("growing")), _on_globe(PlanetData.State.GROWING), when + ": Growing")
	assert_eq(_fill(g._bar), _on_globe(PlanetData.State.CLEAN), when + ": the bar")
	var bars: Array[Node] = g._area_rows.get_child(0).find_children("*", "ProgressBar", true, false)
	assert_eq(_fill(bars[0] as ProgressBar), _on_globe(PlanetData.State.CLEAN), when + ": the base's bar")


func test_the_key_follows_the_colour_blind_mode() -> void:
	var g := _map()
	var plain: Color = _on_globe(PlanetData.State.JUNK)
	_check(g, "as built")
	_set_mode(ColorblindPalette.Mode.DEUTERANOPIA)
	g._refresh_text()  # what opening the map does
	assert_ne(_on_globe(PlanetData.State.JUNK), plain, "the globe has other colours now")
	_check(g, "switched on")
	_set_mode(ColorblindPalette.Mode.OFF)
	g._refresh_text()
	_check(g, "switched off")
