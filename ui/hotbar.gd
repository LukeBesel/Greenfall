class_name Hotbar
extends Control
## Bottom-centre hotbar (Minecraft-style, Greenfall look) with the Lumi Level bar above it and the
## hopper gauge folded in underneath:
##   level   "LEVEL 7" centred over a thin XP bar; a tiny Bloom Core ring at its left end
##           (set_core_charge); "+XP" ticks; on level-up the bar fills, the readout brightens and
##           eases back, the reward line fades in above it, and a chime
##   slots   one rounded glass slot per tool (Scoop / Plant / Water): icon, key (1-3 or a D-pad
##           glyph on a pad), counter (seeds, water); the selected slot is raised with a thin glow;
##           locked tools are dim with a small lock
##   hopper  a slim fill bar under the slots with the Perfect band and the fill line
## Input: number keys (Patch's tool_* actions), mouse wheel (Ctrl+wheel still zooms) and the pad
## bumpers cycle tools once more than one is unlocked; holding a bumper zooms the camera.
## Everything is drawn in _draw with hairlines, so it stays crisp at any UI scale.
## [hudpro] The level bar, the slot row's frame and the hopper share one width and one centre line;
## Lumi's own things (the selected tool, her level) are cyan; nothing breathes, bobs or shakes.
## [a11y] Reduced motion (Calm): the selected slot stands raised at once, a level-up neither
## brightens nor slides (the reward line fades). Drawn text follows Text size (DrawnText).

const SLOT: float = 52.0
const GAP: float = 10.0
const RAISE: float = 4.0
## [hudpro] The level bar and the hopper are one width (they were 300 and 260 around a 176 px row).
const LEVEL_W: float = 236.0
const HOPPER_W: float = LEVEL_W
## [hudpro] Space under the hopper line inside the control, and the control's lift off the screen's
## bottom: together the lowest ink keeps HudReadable.SAFE (it sat 18 px from the edge).
const BOTTOM_PAD: float = 18.0
## [hudpro] Half the width of the band with its side readouts (STREAK, the hopper's numbers), from
## the centre: the key-hint pill keeps right of it (ui/hud.gd).
const BAND_HALF_W: float = 250.0
const HOLD_ZOOM_S: float = 0.3
const CYAN := Color(0.55, 0.9, 1.0)
const XP_COL := Color(0.55, 0.88, 1.0)  # [hudpro] Lumi's level reads as hers: cyan (was a mint green)
const CORE_COL := Color(0.45, 1.0, 0.6)
const LVL_S: float = 3.6  # the level-up moment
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
var _sb_slot: StyleBoxFlat
var _sb_sel: StyleBoxFlat
var _sb_locked: StyleBoxFlat
var _sel_anim: Array[float] = [1.0, 0.0, 0.0]
var _shown_xp: float = 0.0
var _shown_level: int = 1
var _xp_tick: int = 0
var _xp_tick_t: float = 0.0
var _lvl_t: float = 0.0  # level-up celebration time left
var _lvl_text: String = ""
var _lvl_num: int = 0
var _core: float = -1.0
var _core_t: float = 0.0
var _hopper: float = 0.0
var _hopper_flash: float = 0.0  # [hudpro] a brief brighten when a full chest takes more (was a shake)
var _tool_name_t: float = 0.0
var _bumper: int = 0  # -1 LB held, 1 RB held, 0 none
var _bumper_t: float = 0.0
var _t: float = 0.0
var _dev_done: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = HudReadable.font()  # [hudpro] the HUD labels' weight (the thin menu font vanished at 12 px)
	_sb_slot = UITheme.box(Color(0.03, 0.04, 0.05, 0.5), Color(0.9, 0.9, 0.85, 0.22), 1, 11, 0)
	_sb_sel = UITheme.box(Color(0.05, 0.09, 0.11, 0.62), Color(CYAN, 0.9), 1, 11, 0)
	_sb_sel.shadow_color = Color(CYAN, 0.18)
	_sb_sel.shadow_size = 6
	_sb_locked = UITheme.box(Color(0.03, 0.04, 0.05, 0.28), Color(1, 1, 1, 0.08), 1, 11, 0)
	custom_minimum_size = Vector2(LEVEL_W + 120.0, 150.0)
	if lumi:
		lumi.leveled.connect(_on_leveled)
		lumi.xp_gained.connect(_on_xp)
	var st: Dictionary = LumiLevel.state()
	_shown_level = int(st.get("level", 1))
	_shown_xp = LumiLevel.progress()
	EventBus.tool_changed.connect(func(_t2: int) -> void: _tool_name_t = 1.6)


# --- API -----------------------------------------------------------------------------------

## Bloom Core charge 0..1 (story code). The tiny ring appears once this is called.
func set_core_charge(f: float) -> void:
	var v: float = clampf(f, 0.0, 1.0)
	if _core < 0.0 or absf(v - _core) >= 0.01:
		_core_t = 3.0
	_core = v


func set_hopper(fill: float, cap: float) -> void:
	var r: float = fill / maxf(cap, 0.01)
	if r >= 1.0 and _hopper >= 1.0 and r > _hopper + 0.0001:
		_hopper_flash = Calm.flash(0.4)  # [a11y] none under Reduced motion
	_hopper = r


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

func _can_take_input() -> bool:
	if patch == null or not (patch.input is PlayerInput) or not (patch.input as PlayerInput).enabled:
		return false
	if world and world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return false
	var hud: Variant = world.get("hud") if world else null
	if hud is CanvasLayer and not (hud as CanvasLayer).visible:
		return false
	return unlocked_count() >= 2


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if not mb.pressed or mb.ctrl_pressed or mb.shift_pressed or mb.alt_pressed:
			return
		if mb.button_index != MOUSE_BUTTON_WHEEL_UP and mb.button_index != MOUSE_BUTTON_WHEEL_DOWN:
			return
		if not _can_take_input():
			return
		cycle(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event
		if jb.button_index != JOY_BUTTON_LEFT_SHOULDER and jb.button_index != JOY_BUTTON_RIGHT_SHOULDER:
			return
		var dir: int = -1 if jb.button_index == JOY_BUTTON_LEFT_SHOULDER else 1
		if jb.pressed:
			if not _can_take_input():
				return
			_bumper = dir
			_bumper_t = 0.0
			get_viewport().set_input_as_handled()
		elif _bumper == dir:
			# A tap cycles; a hold was a zoom.
			if _bumper_t < HOLD_ZOOM_S:
				cycle(dir)
			_bumper = 0
			get_viewport().set_input_as_handled()


# --- Events ----------------------------------------------------------------------------------

func _on_xp(amount: int, _source: String) -> void:
	_xp_tick += amount
	_xp_tick_t = 1.4


func _on_leveled(lv: int, reward_text: String) -> void:
	_lvl_num = lv
	_lvl_text = reward_text
	_lvl_t = LVL_S
	_shown_level = lv
	_shown_xp = 0.0
	Audio.play("chime", 1.32, -7.0, 0.0)
	Audio.play("sparkle", 1.25, -14.0)


# --- Frame -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if not _dev_done and _t > 1.0:
		_dev_done = true
		_apply_dev()
	if patch:
		for i: int in TOOLS.size():
			var want: float = 1.0 if patch.tool == i else 0.0
			_sel_anim[i] = want if Calm.still() else move_toward(_sel_anim[i], want, delta * 7.0)  # [a11y] no rise
	if _lvl_t > 0.0 and not DevHooks.has("lumi-levelup"):
		_lvl_t = maxf(0.0, _lvl_t - delta)
	elif _lvl_t > 0.0:
		_lvl_t = maxf(2.9, _lvl_t - delta)  # dev: hold the moment for the screenshot
	var st: Dictionary = LumiLevel.state()
	if _lvl_t <= 2.6:
		_shown_level = int(st.get("level", 1))
		_shown_xp = lerpf(_shown_xp, LumiLevel.progress(), clampf(delta * 6.0, 0.0, 1.0))
	_xp_tick_t = maxf(0.0, _xp_tick_t - delta)
	if _xp_tick_t <= 0.0:
		_xp_tick = 0
	_core_t = maxf(0.0, _core_t - delta)
	_tool_name_t = maxf(0.0, _tool_name_t - delta)
	_hopper_flash = maxf(0.0, _hopper_flash - delta)
	if _bumper != 0:
		_bumper_t += delta
	# Duck-typed Bloom Core (story/core_charge.gd exposes `shown`), so no hard dependency.
	var cc: Variant = world.get("core_charge") if world else null
	if cc is Object and (cc as Object).get("shown") != null:
		set_core_charge(float((cc as Object).get("shown")))
	queue_redraw()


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
	return TOOLS.size() * SLOT + (TOOLS.size() - 1) * GAP


## [a11y] Width of `s` as _text draws it (the size `sz` asked for, after the floor and Text size).
func _tw(s: String, sz: int) -> float:
	return _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, DrawnText.px(sz)).x


## [a11y] Extra room above the slots for the captions when Text size is up (0 at 1.0).
func _grow() -> float:
	return roundf((DrawnText.k() - 1.0) * HudReadable.PX_CAPTION)


## Text at `sz` px as asked; drawn at DrawnText.px(sz) ([a11y] the floor and Text size, like every Label).
func _text(pos: Vector2, s: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, outline: bool = true) -> void:
	sz = DrawnText.px(sz)
	var w: float = _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var x: float = pos.x - (w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	if outline:  # [hudpro] the labels' halo (HudReadable), a pixel low
		draw_string_outline(_font, Vector2(x, pos.y + 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, HudReadable.HALO_PX, Color(HudReadable.HALO, HudReadable.HALO.a * col.a))
	draw_string(_font, Vector2(x, pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _draw() -> void:
	var cx: float = size.x * 0.5
	var bottom: float = size.y
	var hop_y: float = bottom - 12.0
	var slot_y: float = hop_y - 12.0 - SLOT
	var lvl_y: float = slot_y - RAISE - 18.0 - _grow()  # [a11y] the tool name keeps clear of the bar at a larger Text size
	_draw_level(cx, lvl_y)
	_draw_slots(cx, slot_y)
	_draw_hopper(cx, hop_y)


func _draw_level(cx: float, y: float) -> void:
	var x0: float = cx - LEVEL_W * 0.5
	var since: float = LVL_S - _lvl_t if _lvl_t > 0.0 else 99.0  # seconds into a level-up
	var flash: float = 0.0 if Calm.still() else 1.0 - clampf(since / 1.2, 0.0, 1.0)  # [hudpro] bright at once, eases back over 1.2 s; [a11y] none under Reduced motion
	# Track and fill: one hairline bar, no ticks or head dot.
	draw_rect(Rect2(x0 - 1.0, y - 1.0, LEVEL_W + 2.0, 5.0), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(x0, y, LEVEL_W, 3.0), Color(1, 1, 1, 0.14))
	var f: float = 1.0 if since < 1.0 else _shown_xp
	var col: Color = XP_COL.lerp(Color.WHITE, flash * 0.6)
	if f > 0.0:
		draw_rect(Rect2(x0, y, LEVEL_W * f, 3.0), col)
		if flash > 0.0:
			draw_rect(Rect2(x0, y - 1.0, LEVEL_W * f, 5.0), Color(col, 0.25 * flash))
	# "LEVEL 7": a caption and the number, centred over the bar (the number alone read as a stray digit).
	var cap: String = tr("Level").to_upper()
	var num: String = str(_shown_level)
	var wc: float = _tw(cap, HudReadable.PX_CAPTION)
	var wn: float = _tw(num, HudReadable.PX_TITLE)
	var lx: float = cx - (wc + 6.0 + wn) * 0.5
	_text(Vector2(lx, y - 8.0), cap, HudReadable.PX_CAPTION, Color(UITheme.MUTED, 0.95).lerp(Color.WHITE, flash * 0.5), HORIZONTAL_ALIGNMENT_LEFT)
	_text(Vector2(lx + wc + 6.0, y - 8.0), num, HudReadable.PX_TITLE, UITheme.CREAM.lerp(XP_COL, 0.35).lerp(Color.WHITE, flash * 0.7), HORIZONTAL_ALIGNMENT_LEFT)
	# XP tick at the right end.
	if _xp_tick > 0 and _lvl_t <= 0.0:
		var a: float = clampf(_xp_tick_t / 0.5, 0.0, 1.0)
		_text(Vector2(x0 + LEVEL_W + 10.0, y + 4.5), tr("+%d XP") % _xp_tick, HudReadable.PX_CAPTION, Color(XP_COL, 0.85 * a), HORIZONTAL_ALIGNMENT_LEFT)
	# Bloom Core ring at the left end.
	if _core >= 0.0:
		var c := Vector2(x0 - 14.0, y + 1.5)
		draw_arc(c, 6.0, 0.0, TAU, 24, Color(1, 1, 1, 0.16), 1.5, true)
		if _core > 0.001:
			draw_arc(c, 6.0, -PI * 0.5, -PI * 0.5 + TAU * _core, 24, CORE_COL, 1.6, true)
		draw_circle(c, 1.6, Color(CORE_COL, 0.4 + 0.5 * _core))
		var show_pct: float = 1.0 if Settings.hud_mode == Settings.HudMode.FULL else clampf(_core_t / 0.6, 0.0, 1.0)
		if show_pct > 0.01:
			_text(Vector2(c.x - 11.0, y + 4.5), tr("CORE %d%%") % int(floor(_core * 100.0 + 0.001)), HudReadable.PX_CAPTION, Color(CORE_COL, 0.85 * show_pct), HORIZONTAL_ALIGNMENT_RIGHT)
	# Level-up: the reward fades in on the readout's line, just right of the number (a 4 px slide),
	# holds and fades; "LEVEL 8" itself never moves. No extra line up into the subtitle's room.
	if _lvl_t > 0.0 and _lvl_text != "":
		var a2: float = clampf(_lvl_t / 0.6, 0.0, 1.0) * clampf(since / 0.3, 0.0, 1.0)
		var slide: float = 0.0 if Calm.still() else (1.0 - clampf(since / 0.4, 0.0, 1.0)) * 4.0  # [a11y] a fade alone
		_text(Vector2(lx + wc + 6.0 + wn + 12.0 - slide, y - 8.0), "·  " + _lvl_text, HudReadable.PX_CAPTION, Color(UITheme.CREAM, 0.95 * a2), HORIZONTAL_ALIGNMENT_LEFT)


func _draw_slots(cx: float, y: float) -> void:
	var rw: float = _row_w()
	var x0: float = cx - rw * 0.5
	var pad: bool = Settings.last_input_pad
	var multi: bool = unlocked_count() >= 2
	for i: int in TOOLS.size():
		var tdef: Dictionary = TOOLS[i]
		var on: bool = unlocked(i)
		var s: float = _sel_anim[i]
		var r := Rect2(x0 + i * (SLOT + GAP), y - RAISE * s, SLOT, SLOT)
		if not on:
			draw_style_box(_sb_locked, r)
		else:
			draw_style_box(_sb_slot, r)
			if s > 0.01:
				_sb_sel.border_color = Color(CYAN, 0.9 * s)
				_sb_sel.shadow_color = Color(CYAN, 0.18 * s)  # [hudpro] steady (it breathed)
				_sb_sel.bg_color = Color(0.05, 0.09, 0.11, 0.62 * s)
				draw_style_box(_sb_sel, r)
		var c: Vector2 = r.get_center() + Vector2(0, -1)
		var icol: Color = UITheme.CREAM.lerp(Color.WHITE, s) if on else Color(UITheme.MUTED, 0.45)
		if i == 0 and on:
			# Hopper fill rises inside the Scoop slot as a faint tint.
			var fh: float = (SLOT - 4.0) * clampf(_hopper / 1.15, 0.0, 1.0)
			if fh > 0.5:
				var hc: Color = _hopper_color()
				draw_rect(Rect2(r.position.x + 2.0, r.end.y - 2.0 - fh, SLOT - 4.0, fh), Color(hc, 0.13))  # [hudpro] a tint only: its top line crossed the key number
		HudIcons.draw(self, str(tdef["icon"]), c, 15.0, icol, 1.6)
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
	# Selected tool name, briefly after a switch (always in Full).
	if patch and (_tool_name_t > 0.0 or Settings.hud_mode == Settings.HudMode.FULL) and multi:
		var a: float = 1.0 if Settings.hud_mode == Settings.HudMode.FULL else clampf(_tool_name_t / 0.5, 0.0, 1.0)
		var sr := Rect2(x0 + patch.tool * (SLOT + GAP), y - RAISE, SLOT, SLOT)
		if _lvl_t <= 0.0:
			_text(Vector2(sr.get_center().x, y - RAISE - 7.0), tr(str(TOOLS[patch.tool]["name"])), HudReadable.PX_CAPTION, Color(CYAN, 0.9 * a))
	# Bumper glyphs on a pad.
	if pad and multi:
		_pill(Vector2(x0 - 22.0, y + SLOT * 0.5), "LB")
		_pill(Vector2(x0 + rw + 22.0, y + SLOT * 0.5), "RB")


func _pill(c: Vector2, s: String) -> void:
	var k: float = DrawnText.k()  # [a11y] the pill grows with its text, away from the slots
	var half := Vector2(15, 9) * k
	c.x += (half.x - 15.0) * signf(c.x - size.x * 0.5)
	var r := Rect2(c - half, half * 2.0)
	draw_style_box(UITheme.box(Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.35), 1, 9, 0), r)
	_text(c + Vector2(0, 4.5 * k), s, 12, Color(UITheme.CREAM, 0.85), HORIZONTAL_ALIGNMENT_CENTER, false)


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
	var band: Array = Economy.cube_rules.get("perfect_band", [0.9, 1.0])
	if _hopper > float(band[1]) + 0.0001:
		return pal["over"]
	if _hopper >= float(band[0]):
		return pal["good"]
	return UITheme.CREAM


func _draw_hopper(cx: float, y: float) -> void:
	var x0: float = cx - HOPPER_W * 0.5
	var scale_max: float = 1.15
	var band: Array = Economy.cube_rules.get("perfect_band", [0.9, 1.0])
	var pal: Dictionary = UITheme.meter_colors()
	var o := Vector2(x0, y)
	draw_rect(Rect2(o - Vector2(1, 1), Vector2(HOPPER_W + 2.0, 4.0)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(o, Vector2(HOPPER_W, 2.0)), Color(1, 1, 1, 0.14))
	var b0: float = float(band[0]) / scale_max * HOPPER_W
	var b1: float = float(band[1]) / scale_max * HOPPER_W
	draw_rect(Rect2(o + Vector2(b0, -2.0), Vector2(b1 - b0, 6.0)), pal["band"])
	var w: float = clampf(_hopper / scale_max, 0.0, 1.0) * HOPPER_W
	if w > 0.0:
		draw_rect(Rect2(o, Vector2(w, 2.0)), _hopper_color().lerp(Color.WHITE, 0.5 * clampf(_hopper_flash / 0.4, 0.0, 1.0)))
	draw_line(o + Vector2(b1, -4.0), o + Vector2(b1, 6.0), Color(1, 1, 1, 0.6), 1.0)
	if patch and (patch.compartment.fill > 0.0 or Settings.hud_mode == Settings.HudMode.FULL):
		_text(o + Vector2(HOPPER_W + 10.0, 4.0), "%.1f / %.0f" % [patch.compartment.fill, patch.capacity()], HudReadable.PX_CAPTION, Color(UITheme.MUTED, 0.95), HORIZONTAL_ALIGNMENT_LEFT)
