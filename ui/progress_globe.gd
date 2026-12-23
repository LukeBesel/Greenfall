class_name ProgressGlobe
extends PanelContainer
## Lucas, 22 Dec: "tab should show your progress": Juno's globe, small and turning, on the left of
## the screen while play goes on, with the % of the area Lumi is in and the % of the planet. Lit
## ground is clean, dark ground is not. The numbers are the map's own (GlobeView.reading()).
## A tap of Tab (Y on a pad) opens or shuts it; held, it shows until the key is let go. At the
## workbench the key still opens the workbench. Costs nothing while shut.

const HOLD_S: float = 0.4  # longer than this is a look, not a tap
const TURN: float = 0.24  # rad/s: once round in about 26 s
const TILT_MAX: float = 0.5
const WIDTH: float = 212.0
const GLOBE_MAX: float = 184.0
const GLOBE_MIN: float = 84.0
const SIDE_MAX: float = 124.0  # the globe when the numbers stand beside it
const TALL: float = 1.14
const GAP: float = 12.0
const REFRESH_S: float = 0.5

var hud: HUD
var is_open: bool = false
var sheet: ProgressSheet

var _box: BoxContainer
var _globe: ColorRect
var _mat: ShaderMaterial
var _text: VBoxContainer
var _rows: Array[Dictionary] = []  # {root, name, value, bar, frac, shown}
var _legend: HBoxContainer
var _yaw: float = 0.0
var _tilt: float = 0.3
var _t: float = 0.0
var _held: float = -1.0  # seconds the opening press has been down, -1 once let go
var _ready_shown: float = 0.0


func _ready() -> void:
	name = "ProgressGlobe"
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	modulate.a = 0.0
	ObjectiveCard.frame(self)
	_box = BoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_box)
	_globe = ColorRect.new()
	_globe.mouse_filter = MOUSE_FILTER_IGNORE
	_globe.size_flags_horizontal = SIZE_SHRINK_CENTER
	_globe.size_flags_vertical = SIZE_SHRINK_CENTER
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://ui/progress_globe.gdshader")
	_mat.set_shader_parameter("tall", TALL)
	_mat.set_shader_parameter("index_size", Vector2(ProgressSheet.INDEX))
	_mat.set_shader_parameter("share_w", SphereShell.TEX_W)
	_globe.material = _mat
	_box.add_child(_globe)
	_text = VBoxContainer.new()
	_text.add_theme_constant_override("separation", 1)
	_text.mouse_filter = MOUSE_FILTER_IGNORE
	_text.size_flags_horizontal = SIZE_EXPAND_FILL
	_text.size_flags_vertical = SIZE_SHRINK_CENTER
	_box.add_child(_text)
	_rows = [_row(), _row()]
	_legend = HBoxContainer.new()
	_legend.add_theme_constant_override("separation", 12)
	_legend.mouse_filter = MOUSE_FILTER_IGNORE
	_text.add_child(_legend)
	for key: Array in [[ObjectiveCard.ICE, "Clean"], [Color(0.37, 0.49, 0.55), "Trash"]]:  # both are in the catalog (the map's key)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 5)
		hb.mouse_filter = MOUSE_FILTER_IGNORE
		var dot := ColorRect.new()
		dot.color = key[0]
		dot.custom_minimum_size = Vector2(9, 9)
		dot.size_flags_vertical = SIZE_SHRINK_CENTER
		dot.mouse_filter = MOUSE_FILTER_IGNORE
		hb.add_child(dot)
		var l := UITheme.label(str(key[1]), HudReadable.PX_CAPTION, ObjectiveCard.SECONDARY)
		ObjectiveCard.lettering(l)
		hb.add_child(l)
		_legend.add_child(hb)
	set_process(false)
	if DevHooks.has("progress-globe"):  # dev: open it after S seconds, for pictures
		get_tree().create_timer(DevHooks.get_f("progress-globe", 5.0)).timeout.connect(func() -> void:
			open()
			_held = -1.0)


func _row() -> Dictionary:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	root.mouse_filter = MOUSE_FILTER_IGNORE
	_text.add_child(root)
	var nm := UITheme.label("", HudReadable.PX_CAPTION, ObjectiveCard.SECONDARY)
	ObjectiveCard.lettering(nm, "semibold", 1)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(nm)
	var value := UITheme.label("", 20, ObjectiveCard.PAPER)
	ObjectiveCard.lettering(value)
	root.add_child(value)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 9)
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	root.add_child(bar)
	var row := {"root": root, "name": nm, "value": value, "bar": bar, "frac": 0.0}
	bar.draw.connect(func() -> void:
		var w := bar.size.x
		bar.draw_rect(Rect2(0, 2, w, 3), Color(ObjectiveCard.ICE, 0.2))
		if float(row.frac) > 0.0:
			bar.draw_rect(Rect2(0, 2, maxf(w * float(row.frac), 3.0), 3), ObjectiveCard.ICE))
	return row


func _map() -> GlobeView:
	return hud.world.get("globe") as GlobeView if hud and hud.world else null


func _exit_tree() -> void:
	if sheet:
		sheet.close()


## Tab was pressed. Returns whether the panel is open now.
func press() -> bool:
	if is_open:
		shut()
	else:
		open()
	return is_open


func open() -> void:
	var map := _map()
	var orb := hud.world.get("orbit") as SliceOrbit if hud and hud.world else null
	if is_open or map == null or map.shell == null or orb == null or orb.globe.site_manager == null:
		return
	is_open = true
	_held = 0.0
	if sheet == null:
		sheet = ProgressSheet.new()
		sheet.setup(map.shell, orb.globe.site_manager.regions)
	sheet.start(-1)
	var at := map.sphere_grid.centers[int(map.patch_cell_provider.call())]
	var view := GlobeView.view_of(at)  # it opens on Lumi's side of the planet
	_yaw = view.x
	_tilt = clampf(view.y, -TILT_MAX, TILT_MAX)
	_refresh()
	visible = true
	set_process(true)
	_place(1.0)
	Audio.play("whoosh", 1.0, -16.0)


func shut() -> void:
	if not is_open:
		return
	is_open = false
	_held = -1.0
	sheet.stop()


func _process(delta: float) -> void:
	if is_open and _away():
		shut()
	if is_open and _held >= 0.0:
		_held += delta
		if not Input.is_action_pressed("open_upgrades"):
			if _held > HOLD_S:
				shut()
			_held = -1.0
	var want := 1.0 if is_open and not hud.all_held() else 0.0
	modulate.a = want if Settings.reduced_motion else move_toward(modulate.a, want, delta * 6.0)
	if not is_open and modulate.a <= 0.0:
		visible = false
		set_process(false)
		return
	_t -= delta
	if _t <= 0.0 and is_open:
		_refresh()
	if not Settings.reduced_motion:
		_yaw = wrapf(_yaw - TURN * delta, -PI, PI)
	_place(delta)
	_aim(delta)


## The Command view has its own card and its own use for the key.
func _away() -> bool:
	var orb := hud.world.get("orbit") as SliceOrbit
	return orb == null or orb.cam == null or orb.cam.view == "command"


func _refresh() -> void:
	_t = REFRESH_S
	var r := _map().reading()
	var area: Dictionary = r.area
	(_rows[0].root as Control).visible = not area.is_empty()
	if not area.is_empty():
		_fill(_rows[0], str(area.name), str(area.pct), float(area.frac))
	_fill(_rows[1], str(r.planet.name), str(r.planet.pct), float(r.planet.frac))
	sheet.set_area(int(area.get("site", -1)))


func _fill(row: Dictionary, title: String, pct: String, frac: float) -> void:
	(row.name as Label).text = title.to_upper()
	(row.value as Label).text = tr("%s%% clean") % pct
	if float(row.frac) != frac:
		row.frac = frac
		(row.bar as Control).queue_redraw()


func _aim(delta: float) -> void:
	if sheet.sync() and _ready_shown < 1.0:
		_mat.set_shader_parameter("index_tex", sheet.index())
		_mat.set_shader_parameter("share_tex", sheet.share)
		_ready_shown = 1.0 if Settings.reduced_motion else minf(1.0, _ready_shown + delta * 4.0)
		_mat.set_shader_parameter("ready", _ready_shown)
	var turn := GlobeView.turn_basis(_yaw, _tilt)
	_mat.set_shader_parameter("to_planet", turn.transposed())
	var map := _map()
	var cell := int(map.patch_cell_provider.call())
	if cell >= 0:
		_mat.set_shader_parameter("lumi", turn * map.sphere_grid.centers[cell])


## Under the counter, over the music player, and clear of the bottom bar on narrow screens. With
## little height the numbers move beside the globe.
func _place(delta: float) -> void:
	var frame := get_parent() as Control
	var origin := frame.global_position
	var left := float(HudReadable.SAFE)
	var top := maxf(left, hud.top_left_rect().end.y - origin.y + GAP)
	var beside := WIDTH * Settings.text_factor() + SIDE_MAX + 40.0
	var floor_y := frame.size.y - left
	for r: Rect2 in hud.bottom_panels():
		var x := r.position.x - origin.x
		if r.has_area() and x < left + beside and r.position.y - origin.y > top + GLOBE_MIN:
			floor_y = minf(floor_y, r.position.y - origin.y - GAP)
	var room := floor_y - top
	var words := _text.get_combined_minimum_size().y
	var pad := get_theme_stylebox("panel").get_minimum_size()
	var stack := (room - words - pad.y - 8.0) / TALL
	var tall := stack >= 110.0
	_box.vertical = tall
	_legend.visible = tall or room > 150.0
	var d := floorf(minf(stack, GLOBE_MAX) if tall else clampf((room - pad.y) / TALL, GLOBE_MIN, SIDE_MAX))
	_globe.custom_minimum_size = Vector2(d, floorf(d * TALL))
	_mat.set_shader_parameter("px", 2.0 * 1.12 / maxf(d * get_viewport().get_screen_transform().get_scale().x, 1.0))
	_text.custom_minimum_size.x = (WIDTH if tall else WIDTH - 40.0) * Settings.text_factor()
	size = get_combined_minimum_size()
	var y := top
	if visible and modulate.a > 0.0 and not Settings.reduced_motion:
		y = lerpf(position.y, top, clampf(delta * 10.0, 0.0, 1.0))
	position = Vector2(left, y)
