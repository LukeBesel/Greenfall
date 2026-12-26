class_name Hotbar
extends Control
## The tool dock. Level and Bloom Core flank the active tool, with a single
## cargo gauge below. A short upper caption is reserved for feedback.
const SLOT: float = 52.0
const GAP: float = 10.0
const RAISE: float = 4.0
const LEVEL_W: float = 300.0  # also places the streak counter beside the dock
const HOPPER_W: float = LEVEL_W - 104.0
const READOUT_W := 100.0  # 7 px clearance to both the tool and the outer edge
const BOTTOM_PAD: float = 18.0
const BAND_HALF_W: float = LEVEL_W * 0.5 + 150.0  # includes streak and clearance


## The two widths above as the dock is on screen (HUD size, Text size): what stands beside it asks these.
static func level_w() -> float:
	return LEVEL_W * ReadableUI.drawn()


static func band_half_w() -> float:
	return BAND_HALF_W * ReadableUI.drawn()


const PANEL := Color(0.018, 0.058, 0.093, 0.90)
const EDGE := Color(0.55, 0.88, 1.0, 0.42)
const HOLD_ZOOM_S: float = 0.3
const CYAN := Color(0.55, 0.9, 1.0)
const XP_COL := Color(0.55, 0.88, 1.0)  # [hudpro] Lumi's level reads as hers: cyan (was a mint green)
const CORE_COL := Color(0.45, 1.0, 0.6)
const LVL_S: float = 3.6  # the level-up moment
const XP_GAIN_S := 1.4
const XP_REST_S := 1.2
# l10n:begin
const TOOLS: Array[Dictionary] = [
	{"id": "scoop", "name": "SCOOP", "action": "tool_scoop", "icon": "scoop"},
	{"id": "plant", "name": "PLANT", "action": "tool_plant", "icon": "plant"},
	{"id": "water", "name": "WATER", "action": "tool_water", "icon": "water"},
]
# l10n:end

var patch: Patch
var world: Node
var lumi: LumiLevel

var _font: Font
var _sel_anim: Array[float] = [1.0, 0.0, 0.0]
var _shown_xp: float = 0.0
var _shown_level: int = 1
var ground_status := ""
var ground_clean := false
var _xp_tick: int = 0
var _xp_tick_t: float = 0.0
var _lvl_t: float = 0.0  # level-up celebration time left
var _lvl_text: String = ""
var _reward: Array[Dictionary] = []
var _paid: Dictionary = {}  # the amounts in _reward (LumiLevel.last_reward)
var _lvl_num: int = 0
var _core: float = -1.0
var _core_t: float = 0.0
var _restore_delay := 0.0
var _hopper: float = 0.0
var _hopper_capacity: float = 0.0
var _hopper_flash: float = 0.0  # [hudpro] a brief brighten when a full chest takes more (was a shake)
var _perfect_age := 0.0
# Allow a 520 ms reaction plus two input frames at 30 Hz. This only
# affects a newly offered key, never the grade or the next scoop.
# Once visible, let the countdown run right down to the next bite.
const PRESS_LEAD_S := 0.60
const PRESS_RADIUS := 14.0
var _press_visible := false
var _offered_fill := -1.0
var press_prompt: WorldPrompt
var prompt_available := false
var _using_prompt := false
var _tool_name_t: float = 0.0
var _bumper: int = 0  # -1 LB held, 1 RB held, 0 none
var _bumper_t: float = 0.0
var _t: float = 0.0
var _dev_done: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UITheme.face("semibold", 1)
	custom_minimum_size = Vector2(LEVEL_W + 120.0, 150.0)
	if lumi:
		lumi.leveled.connect(_on_leveled)
		lumi.xp_gained.connect(_on_xp)
	var st: Dictionary = LumiLevel.state()
	_shown_level = int(st.get("level", 1))
	_shown_xp = LumiLevel.progress()
	EventBus.tool_changed.connect(func(_t2: int) -> void: _tool_name_t = 1.6)


# --- API -----------------------------------------------------------------------------------

## Bloom Core charge 0..1 (story code). The charge gauge appears once this is called.
func set_core_charge(f: float) -> void:
	var v: float = clampf(f, 0.0, 1.0)
	if _core < 0.0 or absf(v - _core) >= 0.01:
		_core_t = 3.0
	_core = v


func set_hopper(fill: float, cap: float) -> void:
	var r: float = fill / maxf(cap, 0.01)
	if r >= 1.0 and _hopper >= 1.0 and r > _hopper + 0.0001:
		_hopper_flash = 0.4
	_hopper = r
	_hopper_capacity = cap


func unlocked(i: int) -> bool:
	if i == 0:
		return true
	return world != null and world.get("garden") != null and world.garden.unlocked()


func unlocked_count() -> int:
	var n: int = 0
	for i: int in TOOLS.size():
		if unlocked(i):
			n += 1
	return n


## True during the level-up moment (the HUD hides the context line over it).
func celebrating() -> bool:
	return _lvl_t > 0.0


## Selects the next/previous unlocked tool (wraps).
func cycle(dir: int) -> void:
	if patch == null or unlocked_count() < 2:
		return
	var i: int = patch.tool
	for _k: int in TOOLS.size():
		i = wrapi(i + dir, 0, TOOLS.size())
		if unlocked(i):
			patch.set_tool(i)
			return


# --- Input -----------------------------------------------------------------------------------

func _player_has_control() -> bool:
	if patch == null or not (patch.input is PlayerInput) or not (patch.input as PlayerInput).enabled:
		return false
	if world and world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return false
	var hud: Variant = world.get("hud") if world else null
	if hud is CanvasLayer and not (hud as CanvasLayer).visible:
		return false
	return true


func _can_take_input() -> bool:
	return _player_has_control() and unlocked_count() >= 2


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if not mb.pressed or mb.ctrl_pressed or mb.shift_pressed or mb.alt_pressed:
			return
		if mb.button_index != MOUSE_BUTTON_WHEEL_UP and mb.button_index != MOUSE_BUTTON_WHEEL_DOWN:
			return
		if Settings.mouse_only or not _can_take_input():  # there the wheel hops and opens the bar, which has the tools
			return
		cycle(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()
	elif Settings.is_pad_event(event):  # the zoom buttons (LB and RB, or what the player chose)
		var act: String = "zoom_out" if event.is_action("zoom_out") else "zoom_in"
		if not event.is_action(act):
			return
		var dir: int = -1 if act == "zoom_out" else 1
		if Settings.just_pressed(event, act):
			if not _can_take_input():
				return
			_bumper = dir
			_bumper_t = 0.0
			get_viewport().set_input_as_handled()
		elif _bumper == dir and event.is_action_released(act):
			# A tap cycles; a hold was a zoom.
			if _bumper_t < HOLD_ZOOM_S:
				cycle(dir)
			_bumper = 0
			get_viewport().set_input_as_handled()


## A bumper held zooms (RB closer, LB farther, as their zoom_in / zoom_out taps). The hotbar takes
## the bumper press for the tool, so the camera never saw it: once a second tool was found, a
## controller had no zoom at all.
func _hold_zoom(delta: float) -> void:
	var c: Camera3D = get_viewport().get_camera_3d()
	var sc: SphereCam = c.get_parent() as SphereCam if c else null
	if sc and sc.input_enabled and _can_take_input():
		sc.zoom_by(exp(-1.0 * delta * float(_bumper)))


# --- Events ----------------------------------------------------------------------------------

func _on_xp(amount: int, _source: String) -> void:
	# Group a sweep in one place. More pickups must not hide the level
	# indefinitely. During the rest the gauge continues to show progress.
	if amount <= 0 or _lvl_t > 0.0 or radio_active() or _restore_delay > 0.0:
		return
	if _xp_tick_t <= 0.0:
		_xp_tick_t = XP_GAIN_S + XP_REST_S
	if _xp_tick_t <= XP_REST_S:
		return
	_xp_tick += amount


func _on_leveled(lv: int, reward_text: String) -> void:
	_xp_tick = 0
	_xp_tick_t = 0.0
	_lvl_num = lv
	var paid: Dictionary = lumi.last_reward.duplicate() if lumi else {}
	if _lvl_t > 0.0 and _stands_aside():
		# Several levels in one flight, or behind the map: one receipt for all of them.
		for id: String in Currencies.IDS:
			paid[id] = float(_paid.get(id, 0.0)) + float(paid.get(id, 0.0))
		paid["extra"] = (str(_paid.get("extra", "")) + "  " + str(paid.get("extra", ""))).strip_edges()
		reward_text = (_lvl_text + "  " + reward_text).strip_edges()
	_paid = paid
	_lvl_text = reward_text
	_reward = reward_items(paid)
	_lvl_t = LVL_S
	_shown_level = lv
	_shown_xp = 0.0
	Audio.play("chime", 1.32, -7.0, 0.0)
	Audio.play("sparkle", 1.25, -14.0)


# --- Frame -----------------------------------------------------------------------------------

## Keep secondary text out of the radio's reading time. The XP gauge still
## advances. A level reward gets its full display time after the transmission.
static func radio_active() -> bool:
	var sub := Subtitles.current
	return is_instance_valid(sub) and sub.pill() != null and sub.pill().is_visible_in_tree() and (sub.current_text() != "" or sub.has_continuation()) and not sub.hushed()


func _process(delta: float) -> void:
	_t += delta
	if not _dev_done and _t > 1.0:
		_dev_done = true
		_apply_dev()
	if patch:
		if patch.compartment.pending > 0.0:
			set_hopper(patch.compartment.reserved_fill(), patch.capacity())
		# A station prompt can own the whole interaction line
		# during speech. Only spend the key's second while it was visible.
		if not _in_band() or patch._cubing > 0.0:
			_perfect_age = 0.0
		elif _press_visible:
			_perfect_age += delta
		for i: int in TOOLS.size():
			_sel_anim[i] = move_toward(_sel_anim[i], 1.0 if patch.tool == i else 0.0, delta * 7.0)
	# Make room for the message before its first fade-in. A small hold joins
	# the pages of a transmission so the dock cannot flash between sentences.
	if radio_active():
		_restore_delay = 0.18
		_xp_tick = 0
		_xp_tick_t = 0.0
		modulate.a = 0.0
	else:
		_restore_delay = maxf(0.0, _restore_delay - delta)
		if _restore_delay <= 0.0:
			modulate.a = 1.0 if Settings.reduced_motion else move_toward(modulate.a,1.0,delta*6.0)
	# During speech, keep the timing check on the one interaction line.
	# Don't draw the dock, XP, controls or an additional prompt.
	var offer := visible and _press_cue()
	var borrowed := offer and modulate.a < 0.5 and _can_borrow_prompt()
	if (borrowed or _using_prompt) and is_instance_valid(press_prompt):
		press_prompt.press_painter = _draw_short_press if borrowed else Callable()
		press_prompt.queue_redraw()
	_using_prompt = borrowed
	_press_visible = offer and (modulate.a >= 0.5 or borrowed)
	_offered_fill = patch.compartment.reserved_fill() if _press_visible else -1.0
	if _press_visible and is_inside_tree():
		_verify_press_offer.call_deferred()
	if _lvl_t > 0.0 and _restore_delay <= 0.0 and not _stands_aside():
		var floor_s := 2.9 if DevHooks.has("lumi-levelup") else 0.0
		_lvl_t = maxf(floor_s, _lvl_t - delta)
	var st: Dictionary = LumiLevel.state()
	if _lvl_t <= 2.6:
		_shown_level = int(st.get("level", 1))
		_shown_xp = lerpf(_shown_xp, LumiLevel.progress(), clampf(delta * 6.0, 0.0, 1.0))
	_xp_tick_t = maxf(0.0, _xp_tick_t - delta)
	if _xp_tick_t <= XP_REST_S:
		_xp_tick = 0
	_core_t = maxf(0.0, _core_t - delta)
	_tool_name_t = maxf(0.0, _tool_name_t - delta)
	_hopper_flash = maxf(0.0, _hopper_flash - delta)
	if _bumper != 0:
		_bumper_t += delta
		if _bumper_t >= HOLD_ZOOM_S:
			_hold_zoom(delta)
	# Duck-typed Bloom Core (story/core_charge.gd exposes `shown`), so no hard dependency.
	var cc: Variant = world.get("core_charge") if world else null
	if cc is Object and (cc as Object).get("shown") != null:
		set_core_charge(float((cc as Object).get("shown")))
	_drawn_s += delta
	var now: Array = _draws()
	if now != _drawn or _drawn_s >= REDRAW_S:
		_drawn = now
		_drawn_s = 0.0
		queue_redraw()


## The dock is off the screen for now: the map, a flight or a film has hidden the HUD, or it steps
## aside for a base's title or the Command view. This is the only place that says what a level paid,
## so its few seconds wait. (Switched off in the Settings it is not coming back: they run out.)
func _stands_aside() -> bool:
	if not is_inside_tree():
		return false
	var hud := get_canvas_layer_node() as HUD
	return (visible and not is_visible_in_tree()) or (hud != null and hud.all_held()) or SphereCommand.open_in(world)


## The bar is drawn again when something on it changes, not in every picture: its soft-edged lines are
## the most work of the whole HUD. REDRAW_S catches what _draws() does not list (settings, language).
const REDRAW_S: float = 0.25
var _drawn: Array = []
var _drawn_s: float = 0.0


## Everything the bar shows. A running clock in it (a flash, the press check) redraws every picture.
func _draws() -> Array:
	var out: Array = [size, radio_active(), _sel_anim.duplicate(), _hopper, _hopper_capacity, _hopper_flash, _core, _core_t,
		_shown_level, snappedf(_shown_xp, 0.001), _xp_tick, _lvl_t, _tool_name_t > 0.0, ground_status, ground_clean, _using_prompt, Settings.show_shapes()]
	if patch:
		var thermo = patch.thermal
		var boost: BoostCharge = patch.boost_charge
		out.append_array([patch.tool, patch.compartment.fill, patch.compartment.pending, patch.water,
			thermo.needs_gauge(), thermo.load_fraction, thermo.reset_left > 0.0, boost.needs_gauge(), boost.charge, boost.dry])
		if _in_band():
			out.append(_t)
	var hud := get_canvas_layer_node() as HUD
	if hud and hud.now_playing.is_visible_in_tree():
		out.append(hud.now_playing.get_rect())
	return out


## Dev hooks for screenshots: --tool=plant|water, --hud-pad (pad glyphs), --hud-mode=full|minimal|hidden.
func _apply_dev() -> void:
	if DevHooks.has("tool") and patch:
		var want: int = ["scoop", "plant", "water"].find(DevHooks.get_s("tool", "scoop"))
		if want >= 0 and unlocked(want):
			patch.set_tool(want)
	if DevHooks.has("hud-pad"):
		Settings.last_input_pad = true
	if DevHooks.has("hud-mode"):
		Settings.hud_mode = maxi(0, ["full", "minimal", "hidden"].find(DevHooks.get_s("hud-mode", "minimal")))
		Settings.changed.emit()


# --- Drawing ---------------------------------------------------------------------------------

func _row_w() -> float:
	return _shown() * SLOT + (_shown() - 1) * GAP


## [v13goals] Slots drawn: only the scoop while nobody plants by hand (no locked seed or can slots).
func _shown() -> int:
	return 1 if AutoGrow.on() else TOOLS.size()


func _text(pos: Vector2, s: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, outline: bool = true) -> void:
	var w: float = _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var x: float = pos.x - (w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	if outline:  # [hudpro] the labels' halo (HudReadable), a pixel low
		draw_string_outline(_font, Vector2(x, pos.y + 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, HudReadable.HALO_PX, Color(HudReadable.HALO, HudReadable.HALO.a * col.a))
	draw_string(_font, Vector2(x, pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


## Draw the short diagonal cuts with the same geometry for the dock, the
## selected tool and the feedback plate. Coordinates are in logical pixels.
static func draw_plate(canvas: Control, r: Rect2, cut: float, fill: Color, edge: Color) -> void:
	var a := r.position
	var b := r.end
	var corners := PackedVector2Array([
		a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(0, cut),
		b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)
	])
	canvas.draw_colored_polygon(corners, fill)
	corners.append(corners[0])
	canvas.draw_polyline(corners, edge, 1.0, true)


func _draw() -> void:
	if radio_active():
		return
	var cx := roundf(size.x * 0.5)
	var base := size.y - 6.0
	var single := _shown() == 1
	# When the three-tool layout is enabled, move telemetry above the tools.
	var top := base - (88.0 if single else 120.0)
	var left := cx - LEVEL_W * 0.5
	draw_plate(self, Rect2(left, top, LEVEL_W, base - top), 12.0, PANEL, EDGE)
	draw_line(Vector2(left + 14, top), Vector2(left + 46, top), CYAN, 2.0)
	draw_line(Vector2(cx + LEVEL_W * 0.5 - 46, base), Vector2(cx + LEVEL_W * 0.5 - 14, base), CYAN, 2.0)
	_draw_slots(cx, base - 76.0)
	_draw_level(cx, top + (30.0 if single else 19.0), top)
	_draw_hopper(cx, base - 16.0)


## Ten cells, with a fractional last cell so even a low charge is visible.
func _gauge(x: float, y: float, fraction: float, tint: Color) -> void:
	for i: int in 10:
		var rect := Rect2(x + i * 10.0, y, 8.0, 4.0)
		draw_rect(rect, Color(tint, 0.23))
		rect.size.x *= clampf(fraction * 10.0 - i, 0.0, 1.0)
		if rect.size.x > 0.0:
			draw_rect(rect, tint)


## Use the condensed face for long translations, keeping the percentage or
## level number intact. Never allow one instrument to write into the next.
static func readout_face(text: String, px: int) -> Font:
	var face := UITheme.face("semibold", 1)
	if face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > READOUT_W:
		face = UITheme.face("cond_semibold")
	return face


func _readout(x: float, y: float, text: String, px: int, color: Color) -> void:
	var face := readout_face(text, px)
	draw_string(face, Vector2(x - READOUT_W * 0.5, y), text, HORIZONTAL_ALIGNMENT_CENTER, READOUT_W, px, color)


func _level_readout() -> String:
	if _xp_tick > 0 and _lvl_t <= 0.0:
		return tr("+%d XP") % _xp_tick
	return "%s %d" % [tr("Level").to_upper(), _shown_level]


func _draw_level(cx: float, y: float, top: float) -> void:
	var since := LVL_S - _lvl_t if _lvl_t > 0.0 else 99.0
	var flash := 1.0 - clampf(since / 1.2, 0.0, 1.0)
	var level_x := cx - 83.0
	_readout(level_x, y, _level_readout(), 15, CYAN if _xp_tick > 0 else Color.WHITE.lerp(CYAN, flash))
	_gauge(level_x - 49.0, y + 9.0, 1.0 if since < 1.0 else _shown_xp, XP_COL.lerp(Color.WHITE, flash))
	if patch and patch.thermal.needs_gauge():
		var thermo = patch.thermal
		var tint := Color("8cdcff") if thermo.cold else Color("ffbb5b")
		if thermo.reset_left > 0.0:
			tint = Color("ff8871")
		_readout(cx + 83.0, y, thermo.readout(), 14, tint)
		_gauge(cx + 34.0, y + 9.0, thermo.load_fraction, tint)
	elif patch and patch.boost_charge.needs_gauge():
		# The boost charge, only while it is in use or refilling (same slot as heat and the Core).
		var bc: BoostCharge = patch.boost_charge
		var btint := Color("ff8871") if bc.dry else CYAN
		_readout(cx + 83.0, y, tr("BOOST %d%%") % int(floor(bc.charge * 100.0 + 0.001)), 14, btint)
		_gauge(cx + 34.0, y + 9.0, bc.charge, btint)
	elif _core >= 0.0:
		var charge := tr("CORE %d%%") % int(floor(_core * 100.0 + 0.001))
		var col := CORE_COL.lerp(Color.WHITE, 0.45 * clampf(_core_t / 3.0, 0.0, 1.0))
		_readout(cx + 83.0, y, charge, 14, col)
		_gauge(cx + 34.0, y + 9.0, _core, CORE_COL)
	else:
		var tool_id: int = patch.tool if patch else 0
		_readout(cx + 83.0, y, tr(str(TOOLS[tool_id]["name"])), 14, CYAN)
	if radio_active():
		return
	# Feedback occupies a single reserved line below the prompt.
	if _lvl_t > 0.0 and (_lvl_text != "" or not _reward.is_empty()):
		var opacity := clampf(_lvl_t / 0.6, 0.0, 1.0) * clampf(since / 0.3, 0.0, 1.0)
		if _reward.is_empty():
			_feedback(cx, top, _lvl_text, opacity)
		else:
			_draw_reward(cx, top, opacity)
	elif patch and unlocked_count() > 1 and (_tool_name_t > 0.0 or Settings.hud_mode == Settings.HudMode.FULL):
		_feedback(cx, top, tr(str(TOOLS[patch.tool]["name"])), 1.0)
	elif not ground_status.is_empty():
		_draw_ground(cx, top)


## A small tab attached to the dock. The hexagon distinguishes this local
## reading from the whole district in the corner. Clear ground gets a tick.
func _draw_ground(cx: float, top: float) -> void:
	var px := HudReadable.PX_BODY
	var face := UITheme.face("semibold", 1)
	var w := ceilf(face.get_string_size(ground_status, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var width := minf(LEVEL_W - 16.0, maxf(132.0, w + 49.0))
	var plate := _beside_music(Rect2(roundf(cx - width * 0.5), top - 26.0, width, 26.0))
	var x := plate.position.x
	width = plate.size.x
	cx = plate.get_center().x
	var col := CORE_COL if ground_clean else CYAN
	var points := PackedVector2Array([
		Vector2(x, top), Vector2(x + 8, top - 26), Vector2(x + width - 8, top - 26), Vector2(x + width, top)])
	draw_colored_polygon(points, PANEL)
	draw_polyline(points, EDGE, 1.0, true)
	var ink_w := minf(width - 47.0, w)
	var centre := Vector2(roundf(cx - ink_w * 0.5 - 5), top - 13.0)
	var hex := PackedVector2Array()
	for i in 7:
		hex.append(centre + Vector2.UP.rotated(i * PI / 3.0) * 7.5)
	draw_polyline(hex, col, 1.6, true)
	if ground_clean:
		draw_polyline(PackedVector2Array([centre + Vector2(-3.6, 0.0), centre + Vector2(-1.2, 2.6), centre + Vector2(3.7, -2.7)]), col, 1.7, true)
	var baseline := roundf(centre.y + (face.get_ascent(px) - face.get_descent(px)) * 0.5)
	draw_string(face, Vector2(centre.x + 15, baseline), ground_status, HORIZONTAL_ALIGNMENT_LEFT, ink_w + 1, px, Color.WHITE)


## At large interface scales the music player sits beside the upper
## caption. Keep its controls still, and move only an intersecting plate.
static func beside_player(plate: Rect2, player: Rect2, right: float) -> Rect2:
	if not player.has_area() or not plate.intersects(player.grow(8.0)):
		return plate
	plate.position.x = ceilf(player.end.x + 8.0)
	plate.size.x = minf(plate.size.x, maxf(0.0, right - plate.position.x))
	return plate


func _beside_music(plate: Rect2) -> Rect2:
	var hud := get_canvas_layer_node() as HUD
	if not hud or not hud.now_playing.is_visible_in_tree():
		return plate
	# The dock and the player are siblings inside the same safe area.
	# The dock may be drawn larger, so bring the player into the dock's own pixels.
	var here := get_transform().affine_inverse()
	var player := hud.now_playing
	var deck := here * Rect2(player.position, player.size * player.scale)
	return beside_player(plate, deck, (here * Vector2(get_parent_control().size.x - HudReadable.SAFE, 0.0)).x)


## Read what was paid before the next grant, even if Juno is still talking.
## Keep the keepsake name in the same strip as the wallet tokens.
static func reward_items(paid: Dictionary) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for id: String in Currencies.IDS:
		var units := Currencies.have_units(float(paid.get(id, 0)))
		if units > 0.0:
			var amount := Currencies.exact_text(units) if units < 10000000.0 else Currencies.have_text(units)
			items.append({"id": id, "text": "+" + amount})
	var extra := str(paid.get("extra", ""))
	if not extra.is_empty():
		items.append({"id": "", "text": extra})
	return items


func _reward_width(face: Font) -> float:
	var width := 0.0
	for item: Dictionary in _reward:
		if item.id != "":
			width += 21.0
		width += ceilf(face.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 12.0
	return width + 12.0  # 12 px on each end and between pairs


func _draw_reward(cx: float, top: float, alpha: float) -> void:
	var face := _font
	var w := minf(size.x, _reward_width(face))
	var plate := _beside_music(Rect2(roundf(cx - w * 0.5), top - 28.0, w, 24.0))
	if _reward_width(face) > plate.size.x:
		face = UITheme.face("cond_semibold")
	draw_plate(self, plate, 6.0, Color(PANEL, PANEL.a * alpha), Color(EDGE, EDGE.a * alpha))
	var x := plate.position.x + 12.0 + maxf(0.0, floorf((plate.size.x - _reward_width(face)) * 0.5))
	for item: Dictionary in _reward:
		var ink := UITheme.CREAM
		if item.id != "":
			ink = CurrencyIcon.tint(item.id)
			CurrencyIcon.draw_token(self, item.id, Vector2(x + 8.0, plate.get_center().y), 8.0, Color(ink, alpha))
			x += 21.0
		var room := plate.end.x - x - 8.0
		if room <= 0.0:
			break
		draw_string(face, Vector2(x, plate.position.y + 17.0), item.text, HORIZONTAL_ALIGNMENT_LEFT, room, 14, Color(ink, alpha))
		x += ceilf(face.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 12.0


func _feedback(cx: float, top: float, message: String, alpha: float) -> void:
	var w := minf(size.x, ceilf(_font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 26.0)
	var plate := _beside_music(Rect2(cx - w * 0.5, top - 28.0, w, 24.0))
	var face := _font
	if face.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16.0 > plate.size.x:
		face = UITheme.face("cond_semibold")
	draw_plate(self, plate, 6.0, Color(PANEL, PANEL.a * alpha), Color(EDGE, EDGE.a * alpha))
	draw_string(face, plate.position + Vector2(8, 17), message, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x - 16.0, 14, Color(CYAN, alpha))


func _draw_slots(cx: float, y: float) -> void:
	var rw: float = _row_w()
	var x0: float = cx - rw * 0.5
	var pad: bool = Settings.last_input_pad
	var multi: bool = unlocked_count() >= 2
	for i: int in _shown():
		var tdef: Dictionary = TOOLS[i]
		var on: bool = unlocked(i)
		var s: float = _sel_anim[i]
		var r := Rect2(x0 + i * (SLOT + GAP), y - RAISE * s, SLOT, SLOT)
		var glass := Color(0.08, 0.20, 0.27, 0.5).lerp(Color(0.055, 0.28, 0.36, 0.92), s)
		draw_plate(self, r, 8.0, glass, EDGE.lerp(CYAN, s) if on else Color(EDGE, 0.12))
		if s > 0.01:
			draw_rect(Rect2(r.position.x + 14, r.end.y - 2, 24, 2), Color(CYAN, s))
		var c: Vector2 = r.get_center() + Vector2(0, -1)
		var icol: Color = UITheme.CREAM.lerp(Color.WHITE, s) if on else Color(UITheme.MUTED, 0.45)
		if i == 0 and on:
			# Hopper fill rises inside the Scoop slot as a faint tint.
			var fh: float = (SLOT - 4.0) * gauge_fraction(_hopper)
			if fh > 0.5:
				var hc: Color = _hopper_color()
				draw_rect(Rect2(r.position.x + 2.0, r.end.y - 2.0 - fh, SLOT - 4.0, fh), Color(hc, 0.13))  # [hudpro] a tint only: its top line crossed the key number
		HudIcons.draw(self, str(tdef["icon"]), c, 15.0 if multi else 20.0, icol, 1.8)
		if _shown() == 1:
			continue  # No switch binding when the scoop is the only tool.
		if not on:
			HudIcons.draw(self, "lock", r.position + Vector2(SLOT - 11.0, 12.0), 8.0, Color(UITheme.MUTED, 0.6), 1.2)
			continue
		# Key: number on keyboard, a D-pad glyph on a pad.
		var kc: Color = Color(UITheme.CREAM, 0.55 + 0.4 * s)
		if pad:
			_draw_pad_glyph(r.position + Vector2(10.0, 10.0), str(tdef["action"]), kc)
		else:
			_text(r.position + Vector2(7.0, 15.0), Settings.glyph(str(tdef["action"])), HudReadable.PX_CAPTION, kc, HORIZONTAL_ALIGNMENT_LEFT, false)
		# Counter.
		var cnt: String = ""
		var ccol: Color = UITheme.CREAM
		if i == 1:
			cnt = Currencies.have("seeds")
			ccol = UITheme.CREAM if GameState.get_currency("seeds").to_float() >= 1.0 else Color(1.0, 0.55, 0.4)
		elif i == 2 and patch:
			cnt = str(int(patch.water))
			var wf: float = patch.water / maxf(patch.water_cap(), 1.0)
			ccol = UITheme.CREAM if wf > 0.15 else Color(1.0, 0.55, 0.4)
			# Thin water gauge along the slot's bottom edge.
			draw_line(Vector2(r.position.x + 8.0, r.end.y - 4.0), Vector2(r.end.x - 8.0, r.end.y - 4.0), Color(1, 1, 1, 0.12), 2.0)
			draw_line(Vector2(r.position.x + 8.0, r.end.y - 4.0), Vector2(r.position.x + 8.0 + (SLOT - 16.0) * wf, r.end.y - 4.0), Color(0.55, 0.8, 1.0, 0.9), 2.0)
		if cnt != "":
			_text(Vector2(r.end.x - 6.0, r.end.y - (9.0 if i == 2 else 6.0)), cnt, HudReadable.PX_CAPTION, ccol, HORIZONTAL_ALIGNMENT_RIGHT)
	# Bumper glyphs on a pad.
	if pad and multi:
		for side: Array in [["zoom_out", x0 - 22.0], ["zoom_in", x0 + rw + 22.0]]:
			var turn: InputEvent = Settings.binding(side[0], true)
			if turn:
				_pill(Vector2(side[1], y + SLOT * 0.5), PadGlyphs.event_name(turn))


func _pill(c: Vector2, s: String) -> void:
	var r := Rect2(c - Vector2(15, 9), Vector2(30, 18))
	draw_style_box(UITheme.box(Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.35), 1, 9, 0), r)
	_text(c + Vector2(0, 4.5), s, 12, Color(UITheme.CREAM, 0.85), HORIZONTAL_ALIGNMENT_CENTER, false)


## A tiny D-pad with the bound direction lit, or the button name for other bindings.
func _draw_pad_glyph(c: Vector2, action: String, col: Color) -> void:
	var ev: InputEvent = Settings.binding(action, true)
	var dir := Vector2.ZERO
	if ev is InputEventJoypadButton:
		match (ev as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_UP: dir = Vector2.UP
			JOY_BUTTON_DPAD_DOWN: dir = Vector2.DOWN
			JOY_BUTTON_DPAD_LEFT: dir = Vector2.LEFT
			JOY_BUTTON_DPAD_RIGHT: dir = Vector2.RIGHT
	if dir == Vector2.ZERO:
		_text(c + Vector2(-3, 5), Settings.event_label(ev) if ev else "?", 12, col, HORIZONTAL_ALIGNMENT_LEFT, false)
		return
	var a: float = 3.0
	var dim := Color(col, col.a * 0.35)
	draw_rect(Rect2(c - Vector2(a * 0.5, a * 1.5), Vector2(a, a * 3.0)), dim)
	draw_rect(Rect2(c - Vector2(a * 1.5, a * 0.5), Vector2(a * 3.0, a)), dim)
	draw_rect(Rect2(c + dir * a - Vector2(a * 0.5, a * 0.5), Vector2(a, a)), col)


func _hopper_color() -> Color:
	var pal: Dictionary = UITheme.meter_colors()
	if _show_perfect_check():
		return pal["good"]
	var band: Array = Economy.cube_rules.get("perfect_band", [0.9, 1.0])
	if _hopper > float(band[1]) + 0.0001 \
			and _hopper * _hopper_capacity > Economy.overfill_limit(_hopper_capacity, float(band[1])):
		return pal["over"]
	return UITheme.CREAM


## Research and local salvage can give the same chest a fractional
## capacity. Cross the displayed limit exactly when the scoop stops.
static func chest_units(fill: float, capacity: float) -> int:
	var limit := roundi(capacity)
	var units := floori(fill + 0.0001)
	if fill < capacity:
		units = mini(units, maxi(0, limit - 1))
	else:
		units = maxi(units, limit)
	return units


## Capacity is the right edge. Overfill still changes the count and warning colour.
static func gauge_fraction(ratio: float) -> float:
	return clampf(ratio, 0.0, 1.0)


static func chest_text(fill: float, capacity: float) -> String:
	return "%d / %d" % [chest_units(fill, capacity), roundi(capacity)]


## Shorten the gauge when both sides of the counter reach three digits.
static func gauge_width(count_width: float) -> float:
	return clampf(LEVEL_W - 36.0 - count_width - 10.0, 0.0, HOPPER_W)


func _in_band() -> bool:
	var band: Array = Economy.cube_rules.get("perfect_band", [0.9, 1.0])
	if _hopper < float(band[0]) or _hopper > float(band[1]) + 0.0001:
		return false
	# A scoop can reserve a second piece between the gauge update and
	# paint. Never offer a bonus on a load that has already gone over.
	if patch:
		var live := patch.compartment.reserved_ratio(patch.capacity())
		return live >= float(band[0]) and live <= float(band[1]) + 0.0001
	return true


## Auto can hit Perfect exactly. Only offer the timing check for a hand press.
func _show_perfect_check() -> bool:
	return _in_band() and not Pace.automatic_press()


## The check is a load reading. Briefly pair it with the actual press
## binding only while a tap can commit this load, even with junk in flight.
func _press_cue() -> bool:
	return _perfect_age < 1.0 and _in_band() and _player_has_control() \
		and not patch.cine_hold and patch._cubing <= 0.0 and (patch.input as PlayerInput)._fresh() \
		and Pace.baler_unlocked() and not Pace.automatic_press() \
		and not Settings.bale_bindings().is_empty() \
		and (_same_press_load() or patch._scoop_timer >= PRESS_LEAD_S \
			or not patch.compartment.can_accept(patch.capacity()) or not patch.input.scoop_held())


# A second bite can also land inside the band. It cannot inherit a
# paused offer from the first. A piece moving from flight into the
# hopper leaves the total reservation unchanged.
func _same_press_load() -> bool:
	# Releasing Scoop clears its timer. If the player holds it again,
	# the same load can take another bite immediately. Only an unbroken
	# countdown can keep the button visible past the normal lead time.
	return _press_visible and patch._scoop_timer > 0.0 and is_equal_approx(_offered_fill, patch.compartment.reserved_fill())


const PRESS_GAP := 10.0


static func _press_badges() -> Array[Dictionary]:
	var badges: Array[Dictionary] = []
	for ev: InputEvent in Settings.bale_bindings():
		var spec := PadGlyphs.badge(ev)
		spec["width"] = PromptGlyph.badge_w(spec, 15)
		badges.append(spec)
	return badges


static func _press_width(badges: Array[Dictionary]) -> float:
	var width := 0.0
	for badge: Dictionary in badges:
		width += float(badge.width) + (PRESS_GAP if width > 0.0 else 0.0)
	return width


## Only the centred controls and check need to clear the radio and music.
static func _short_press_rect(canvas: Control) -> Rect2:
	var half := Vector2(_press_width(_press_badges()) * 0.5 + 3.0 + PRESS_RADIUS, PRESS_RADIUS)
	return Rect2((canvas.size * 0.5).round() - half, half * 2.0)


func _can_borrow_prompt() -> bool:
	if not prompt_available or not is_instance_valid(press_prompt) or not press_prompt.is_visible_in_tree():
		return false
	if press_prompt.self_modulate.a < 0.8 or press_prompt.size.x < 100.0:
		return false
	if patch.prompt == "pick_up" and not patch.input.scoop_held():
		return false
	var badge: Rect2 = press_prompt.get_global_transform() * _short_press_rect(press_prompt)
	var hud := get_canvas_layer_node() as HUD
	if hud and hud.now_playing.is_visible_in_tree() and badge.grow(5).intersects(hud.now_playing.get_global_rect()):
		return false
	var speech := Subtitles.current
	return not is_instance_valid(speech) or not speech.pill() or not speech.pill().is_visible_in_tree() \
		or not badge.grow(5).intersects(speech.pill().get_global_rect())


## Speech and the interaction line can move after this bar processes.
## Only carry a countdown forward if its badge survived final placement.
func _verify_press_offer() -> void:
	if _press_visible and not press_on_screen():
		_press_visible = false
		_offered_fill = -1.0


func press_on_screen() -> bool:
	if not is_visible_in_tree() or not _press_cue():
		return false
	return _can_borrow_prompt() if _using_prompt else modulate.a >= 0.5 and not radio_active()


func _draw_short_press(canvas: Control) -> bool:
	if not _using_prompt or not press_on_screen():
		return false
	var rect := _short_press_rect(canvas)
	var a := rect.position + Vector2.ONE * PRESS_RADIUS
	var center := rect.end - Vector2.ONE * PRESS_RADIUS
	canvas.draw_line(a, center, Color(PANEL, 0.94), rect.size.y, true)
	for point in [a, center]:
		canvas.draw_circle(point, PRESS_RADIUS, Color(PANEL, 0.94), true, -1.0, true)
	_draw_check(canvas, center, UITheme.meter_colors()["good"])
	_draw_press_cue(canvas, center, 0.0)
	return true


static func _draw_check(canvas: Control, center: Vector2, ink: Color) -> void:
	canvas.draw_circle(center, 8.0, ink, true, -1, true)
	canvas.draw_polyline(PackedVector2Array([center+Vector2(-4,0),center+Vector2(-1,3),center+Vector2(4,-3)]), PANEL, 2.0, true)


func _draw_press_cue(canvas: Control, center: Vector2, left: float) -> void:
	if not _press_cue():
		return
	var badges := _press_badges()
	var w := _press_width(badges)
	if badges.size() > 1 and center.x - w - 16.0 < left:
		badges.pop_back()
		w = _press_width(badges)
	var h := float(PromptGlyph.badge_h(15))
	var pos := (center - Vector2(w + 16.0, h * 0.5)).round()
	if pos.x >= left:
		# Keep the white reservation line clear of the mouse button and key text.
		canvas.draw_rect(Rect2(pos.x - 2.0, center.y - 3.0, w + 4.0, 6.0), Color(PANEL, 1.0))
		for i: int in badges.size():
			if i > 0:
				var slash := Vector2(pos.x + PRESS_GAP * 0.5, center.y)
				canvas.draw_line(slash + Vector2(-2, 5), slash + Vector2(2, -5), Color.WHITE, 1.5, true)
				pos.x += PRESS_GAP
			var width := float(badges[i].width)
			PromptGlyph.draw_badge(canvas, Rect2(pos, Vector2(width, h)), badges[i], Color.WHITE, PromptGlyph.inner_px(15))
			pos.x += width
	# Letting go freezes the load. Only a running scoop has a next bite.
	if not Settings.reduced_motion and patch._scoop_timer > 0.0 and patch.compartment.can_accept(patch.capacity()):
		var window := PuzzleHelp.wider(float(Economy.cube_rules.get("perfect_window_s", 0.74)))
		var fraction := clampf(patch._scoop_timer / maxf(window, 0.001), 0.0, 1.0)
		canvas.draw_arc(center, 10.5, -PI * 0.5, -PI * 0.5 + TAU * fraction, 32, Color.WHITE, 2.0, true)


func _draw_hopper(cx: float, y: float) -> void:
	var count := chest_text(patch.compartment.reserved_fill(), patch.capacity()) if patch else ""
	var count_w := _font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, HudReadable.PX_BODY).x
	var width := gauge_width(count_w)
	var x0: float = cx - LEVEL_W * 0.5 + 18.0
	var band: Array = Economy.cube_rules.get("perfect_band", [0.9, 1.0])
	var pal: Dictionary = UITheme.meter_colors()
	var o := Vector2(x0, y)
	draw_rect(Rect2(o, Vector2(width, 4.0)), Color(1, 1, 1, 0.21))
	var b0: float = gauge_fraction(float(band[0])) * width
	var b1: float = gauge_fraction(float(band[1])) * width
	var scoring := patch != null and Pace.baler_unlocked()
	var perfect := scoring and _show_perfect_check()
	if scoring:
		draw_rect(Rect2(o + Vector2(b0, -2.0), Vector2(b1 - b0, 8.0)), pal["band"])
	var w: float = gauge_fraction(_hopper) * width
	if w > 0.0:
		draw_rect(Rect2(o, Vector2(w, 4.0)), _hopper_color().lerp(Color.WHITE, 0.5 * clampf(_hopper_flash / 0.4, 0.0, 1.0)))
		if patch and patch.compartment.pending > 0.0:
			# A thin highlight on the end of the fill shows what's still in flight.
			var landed := gauge_fraction(patch.compartment.ratio(patch.capacity())) * width
			if landed < w:
				draw_line(o + Vector2(landed, 0), o + Vector2(w, 0), Color.WHITE, 1.5)
	draw_line(o + Vector2(b1, -4.0), o + Vector2(b1, 8.0), Color(1, 1, 1, 0.6), 1.0)
	# A check on the actual fill band, reinforced by the matching count.
	# No extra caption. The check also works without distinguishing colours.
	if perfect:
		var center := o + Vector2((b0+b1)*0.5,2)
		_draw_check(self, center, pal["good"])
		if not _using_prompt:
			_draw_press_cue(self, center, x0)
	if patch:
		var text_ink: Color = _hopper_color() if scoring else Color.WHITE
		_text(Vector2(cx + LEVEL_W * 0.5 - 18.0, y + 6.0), count, HudReadable.PX_BODY, text_ink, HORIZONTAL_ALIGNMENT_RIGHT, false)
		if Settings.show_shapes() and _hopper_color() == pal["over"]:  # overfull, said without the red
			_text(Vector2(cx + LEVEL_W * 0.5 - 18.0 - count_w - 2.0, y + 6.0), "!", HudReadable.PX_BODY, pal["over"], HORIZONTAL_ALIGNMENT_RIGHT, false)
