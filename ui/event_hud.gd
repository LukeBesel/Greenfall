class_name EventHUD
extends CanvasLayer
## World-event and streak overlay (owned by WorldEvents):
##   below wallet during navigation    event banner: name, what to do, live progress, time left; or a "contract ready" nudge
##   on screen     a diamond marker over the event (clamped to the screen edge with an arrow when off-screen)
##   bottom right  cleaning streak meter: tier pips, fill bar, bale bonus
##   full screen   camera flash (wildlife photos) and a soft cool tint while it rains
## [hudpro] The HUD's type scale and glass card; the event's colour only keys the small diamond to
## its marker in the world; nothing bobs, pulses or pops; the banner keeps clear of the corner
## cards on narrow screens; the streak sits in the hotbar's right column (ui/hotbar.gd).

const BANNER_W: float = 320.0
const STREAK_W := 140.0
## Off-screen arrows run along a frame this far in from the screen edges...
const EDGE_INSET: float = 64.0
## ...except across the bottom-centre band (hotbar, level bar, prompt): an arrow that would land
## there sits beside the band instead, this high above the bottom, still pointing the true way.
const BAND_ARROW_Y: float = 120.0
const BAND_TOP: float = 210.0
const NUDGE_S: float = 12.0  # "REQUEST READY" shows this long after the count goes up (always in Full)

var events: WorldEvents

var _root: Control
const SHOWER_NOTICE_S := 8.0
var _shower_elapsed := 0.0
## A visitor or a robot with the hiccups waits for minutes. After this long, only the name and time
## stay on the card until Lumi is near or little time is left. The marker in the world stays.
const TASK_NOTICE_S := 14.0
const TASK_NEAR_M := 14.0
const TASK_LAST_S := 20.0
const OVER_PX := 16.0  # between a sign in the world and the diamond's middle
var _task_elapsed := 0.0
var _banner: PanelContainer
var _b_icon: Control
var _b_col: Color = UITheme.GOLD
var _b_title: Label
var _b_hint: Label
var _b_prog: Label
var _b_time: Label
var _nudge: Label
var _nudge_n: int = 0
var _nudge_t: float = 0.0
var _banner_box: VBoxContainer
var _marker: Control
var _streak: PanelContainer
var _s_caption: Label
var _s_tier: Label
var _s_bonus: Label
var _s_bar: ProgressBar
var _s_chain: HBoxContainer
var _s_pips: Array[ColorRect] = []
var _flash: ColorRect
var _rain: ColorRect
var _shown_id: String = ""
var _banner_fade: Tween
var _reason_left := 0.0
var _reason_at := Vector3.INF
var _screen_up: bool = false
var _pulse: float = 0.0  # a one-off brighten of the tier on a tier-up
var _t: float = 0.0


func _ready() -> void:
	layer = 6
	# At once and not in the next frame: a screen that stops the game left the banner behind it.
	EventBus.ui_modal_changed.connect(func(open: bool) -> void:
		_screen_up = open
		if open and _root:  # the pause menu stops _process in the same moment, which hides it otherwise
			_root.visible = false
		if open:
			_root.visible = false)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = HudReadable.theme()  # [hudpro] the HUD's font and halo
	add_child(_root)
	# Rain tint sits below the main HUD (layer 5) so text stays crisp.
	var tint := CanvasLayer.new()
	tint.layer = 2
	add_child(tint)
	_rain = ColorRect.new()
	_rain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rain.color = Color(0.22, 0.3, 0.42, 0.0)
	_rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.add_child(_rain)
	_marker = Control.new()
	_marker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.draw.connect(_draw_marker)
	_root.add_child(_marker)
	_build_banner()
	_build_streak()
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)
	if events:
		events.streak_tier_up.connect(func(_t2: int) -> void: _pulse = 1.0)


## HUD size and Text size, applied when they change. The banner and the meter are Labels in boxes (HUD
## size); the meter also keeps beside the dock, which is drawn larger by both.
var _dock_grow: float = 1.0
var _grow: float = 1.0


func _fit_scale() -> void:
	var s: float = Settings.hud_factor()
	var g: float = ReadableUI.drawn()
	if s == _grow and g == _dock_grow:
		return
	_grow = s
	_dock_grow = g
	_banner_box.scale = Vector2.ONE * s
	_streak.scale = Vector2.ONE * s
	_streak.offset_left = (Hotbar.LEVEL_W * 0.5 + 10.0) * g
	_streak.offset_right = _streak.offset_left + STREAK_W * g / s
	_fit_streak()


func _build_banner() -> void:
	# [hudpro] A card like the goal cards: diamond, name and time left on a caption line; what to
	# do in body size; the live progress as a quiet caption under it (they ran together on one line).
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	vb.add_theme_constant_override("separation", 6)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(vb)
	_banner_box = vb
	HUD.grow_from(vb, Vector2.ZERO)
	_banner = PanelContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.custom_minimum_size = Vector2(BANNER_W, 0)
	ObjectiveCard.quiet_frame(_banner)  # the goal card's plate
	var sb: StyleBox = _banner.get_theme_stylebox("panel")
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 9
	vb.add_child(_banner)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 3)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(tv)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(top)
	_b_icon = Control.new()
	_b_icon.custom_minimum_size = Vector2(10, 10)
	_b_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_b_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_b_icon.draw.connect(func() -> void:
		var c: Vector2 = _b_icon.size * 0.5
		var r: float = 4.5
		_b_icon.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), _b_col))
	top.add_child(_b_icon)
	_b_title = UITheme.label("", HudReadable.PX_CAPTION, UITheme.CREAM)
	_b_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_b_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_b_title)
	_b_time = UITheme.label("", HudReadable.PX_CAPTION, UITheme.MUTED)
	_b_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_b_time)
	_b_time.theme_changed.connect(_reserve_clock)
	_reserve_clock()
	_b_hint = UITheme.label("", HudReadable.PX_BODY, UITheme.CREAM)
	_b_hint.custom_minimum_size = Vector2(BANNER_W - 28.0, 0)
	_b_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_b_hint.max_lines_visible = 2
	_b_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(_b_hint)
	_b_prog = UITheme.label("", HudReadable.PX_BODY, UITheme.CREAM)
	_b_prog.custom_minimum_size = Vector2(BANNER_W - 28.0, 0)
	_b_prog.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_b_prog.max_lines_visible = 2
	_b_prog.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(_b_prog)
	_banner.visible = false
	_nudge = UITheme.label("", HudReadable.PX_CAPTION, Color(UITheme.GOLD, 0.95))  # [hudpro] something to claim: amber (was green)
	_nudge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nudge.custom_minimum_size.x = BANNER_W
	_nudge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_nudge.add_theme_stylebox_override("normal", Inst.panel(8))  # bare gold text was lost over the street
	_nudge.modulate.a = 0.0
	vb.add_child(_nudge)


## Leave room for the warning before it appears. The HUD uses tabular digits,
## so this covers every second, including the change from 0:20 to ! 0:20.
func _reserve_clock() -> void:
	var face := _b_time.get_theme_font("font")
	var px := _b_time.get_theme_font_size("font_size")
	_b_time.custom_minimum_size.x = ceilf(face.get_string_size("! 0:20", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)


## Reserve the compass before placing transient cards. Using the previous
## frame's visible compass makes the two compete when a banner fades in.
static func event_slot(view: Vector2, wallet: Rect2, goal: Rect2, width: float, pin: bool) -> Vector2:
	var nav := Waypoint.Badge.Navigator.slot(Rect2(Vector2.ZERO, view), [wallet, goal], pin)
	var x := wallet.position.x if wallet.has_area() else float(HudReadable.SAFE)
	var y := maxf(16.0, wallet.end.y + 12.0)
	if nav.has_area() and x + width + 8.0 > nav.position.x:
		y = maxf(y, nav.end.y + 8.0)
	if goal.has_area() and x + width + 8.0 > goal.position.x:
		y = maxf(y, goal.end.y + 8.0)
	return Vector2(x, y)


## Keep the original centred layout for modes without a compass.
func _place_banner() -> void:
	var vs: Vector2 = _root.size
	_banner_box.size = _banner_box.get_combined_minimum_size()
	if _reason_left > 0.0 and _reason_at.is_finite() and _banner_box.is_visible_in_tree():
		var spot := _reason_spot(vs)
		if spot.is_finite():
			_banner_box.position = spot
			return
		# Once it leaves the view, keep it in the ordinary event slot.
		# Turning back and forth should not make the words jump about.
		_reason_at = Vector3.INF
	var w: float = _banner_box.size.x * _grow
	var x: float = floorf((vs.x - w) * 0.5)
	var y: float = 16.0
	var hud: Node = events.world.get("hud") if events and events.world else null
	if hud and hud.has_method("corner_rect") and hud.has_method("top_left_rect"):
		var cr: Rect2 = hud.call("corner_rect")
		var tl: Rect2 = hud.call("top_left_rect")
		var orbit := events.world.get("orbit") as SliceOrbit
		if orbit and orbit.cam and orbit.cam.view == "follow":
			_banner_box.position = event_slot(vs, tl, cr, w, Waypoint.personal_point() != Vector3.ZERO)
			return
		var right: float = cr.position.x - 12.0 if cr.size.x > 0.0 else vs.x - float(HudReadable.SAFE)
		var left: float = tl.end.x + 12.0 if tl.size.x > 0.0 else float(HudReadable.SAFE)
		if x + w > right:
			x = right - w
		if x < left:
			x = tl.position.x if tl.size.x > 0.0 else float(HudReadable.SAFE)
			y = (tl.end.y if tl.size.y > 0.0 else 16.0) + 12.0
	_banner_box.position = Vector2(x, y)


## Replace the marker nearby. Keep text still in reduced motion, and use
## the regular banner slot when there isn't clear space above the prop.
func _reason_spot(view: Vector2) -> Vector2:
	var cam := _root.get_viewport().get_camera_3d()
	var w := events.world
	var lumi := w.get("patch") as Node3D if w else null
	if Settings.reduced_motion or not cam or not lumi or lumi.global_position.distance_to(_reason_at) > TASK_NEAR_M:
		return Vector2.INF
	var anchor := _reason_at + OrbitUp.up(_reason_at) * 2.2
	if not cam.is_position_in_frustum(anchor):
		return Vector2.INF
	var avoid: Array[Rect2] = []
	var hud := w.get("hud") as HUD
	if hud:
		avoid = hud.guide_panels()
		avoid.erase(_banner.get_global_rect())  # we're moving the existing card
	return reason_slot(view, cam.unproject_position(anchor), _banner_box.size * _grow, avoid)


static func reason_slot(view: Vector2, point: Vector2, size: Vector2, avoid: Array[Rect2]) -> Vector2:
	var box := Rect2((point - Vector2(size.x * 0.5, size.y + 8.0)).round(), size)
	var room := Rect2(0.0, EDGE_INSET, view.x, view.y - EDGE_INSET - BAND_TOP)
	if not room.grow(-HudReadable.SAFE).encloses(box) or box.grow(28.0).has_point(view * 0.5):
		return Vector2.INF
	for panel: Rect2 in avoid:
		if panel.has_area() and box.grow(8.0).intersects(panel):
			return Vector2.INF
	return box.position


func _build_streak() -> void:
	# Keep the end of the bonus strip on the hopper baseline. The strip
	# grows up from there only when the live chain has a value to show.
	_streak = PanelContainer.new()
	_streak.add_theme_stylebox_override("panel", UITheme.box(Hotbar.PANEL, Hotbar.EDGE, 1, 3, 4))
	_streak.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streak.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_streak.offset_left = Hotbar.LEVEL_W * 0.5 + 10.0
	_streak.offset_right = _streak.offset_left + STREAK_W
	_streak.offset_bottom = -Hotbar.BOTTOM_PAD - 6.0
	_streak.offset_top = _streak.offset_bottom - 30.0
	_root.add_child(_streak)
	HUD.grow_from(_streak, Vector2(0, 1))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streak.add_child(vb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)
	# Give the tier and bonus priority over a long translated caption. The
	# entire row stays in the 140 px reserved by Hotbar.BAND_HALF_W.
	_s_caption = UITheme.label(tr("STREAK"), HudReadable.PX_CAPTION, UITheme.MUTED)
	_s_caption.add_theme_font_override("font", UITheme.face("cond_semibold"))
	_s_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_s_caption.clip_text = true
	_s_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(_s_caption)
	_s_tier = UITheme.label("", HudReadable.PX_BODY, UITheme.CREAM)
	top.add_child(_s_tier)
	_s_bonus = UITheme.label("", HudReadable.PX_CAPTION, UITheme.CREAM)
	top.add_child(_s_bonus)
	_s_chain = HBoxContainer.new()
	_s_chain.add_theme_constant_override("separation", 3)
	_s_chain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_s_chain)
	var n: int = events.streak.max_tier if events else 5
	for i: int in n:
		var p := ColorRect.new()
		p.custom_minimum_size = Vector2(18, 2)
		p.color = Color(1, 1, 1, 0.12)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_s_chain.add_child(p)
		_s_pips.append(p)
	_s_bar = ProgressBar.new()
	_s_bar.show_percentage = false
	_s_bar.add_theme_stylebox_override("background", UITheme.box(Color(1, 1, 1, 0.16), Color.TRANSPARENT, 0, 0, 0))
	_s_bar.add_theme_stylebox_override("fill", UITheme.box(Color.WHITE, Color.TRANSPARENT, 0, 0, 0))
	_s_bar.max_value = 1.0
	_s_bar.custom_minimum_size = Vector2(0, 2)
	_s_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_s_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_s_bar)
	_streak.modulate.a = 0.0
	_streak.minimum_size_changed.connect(_fit_streak)


func _fit_streak() -> void:
	# A free-standing panel grows for the live meter but needs to be
	# fitted again when that meter vanishes or the text scale falls.
	_streak.offset_top = _streak.offset_bottom - maxf(30.0, _streak.get_combined_minimum_size().y)


## [hudpro] Neutral cream that warms to amber at the top tier (it ran cyan to amber: cyan is Lumi's).
static func tier_color(tier: int, max_tier: int) -> Color:
	var f: float = float(tier) / maxf(float(max_tier), 1.0)
	return UITheme.CREAM.lerp(UITheme.GOLD, 0.15 + 0.6 * f * f)


func flash() -> void:
	if Settings.reduced_motion:  # [a11y] no full-screen flash
		return
	_flash.color.a = 0.85
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_rain(on: bool) -> void:
	var tw := create_tween()
	tw.tween_property(_rain, "color:a", 0.14 if on else 0.0, 3.0)


func _modal() -> bool:
	var w: Node = events.world if events else null
	return w != null and w.has_method("any_modal_open") and bool(w.call("any_modal_open"))


func _process(delta: float) -> void:
	if events == null:
		return
	_t += delta
	_fit_scale()
	# [g7] A base's arrival title is shown top centre, where the banner is: the banner waits out
	# the title like the goal card and the hotbar do.
	var hud: HUD = events.world.get("hud") as HUD if events.world else null
	_root.visible = not _screen_up and not (hud is HUD and (hud as HUD).covered()) and not _modal() and not SphereCommand.open_in(events.world) and not (hud != null and hud.has_method("all_held") and hud.all_held())  # [v8bot] the Command view's hint sits where the banner does
	# On a narrow canvas the event banner and radio both use the space below
	# currency. Wait to present event text until the channel is clear.
	# Crew work continues through dialogue and films. The streak belongs
	# beside the hopper, never by itself in the middle of a transmission.
	var clear := Settings.hud_mode != Settings.HudMode.HIDDEN and not Hotbar.radio_active() and (hud == null or hud.visible)
	_banner_box.visible = clear
	var dock := hud.hotbar if hud else null
	var room := _root.size.x * 0.5 >= Hotbar.band_half_w() + HudReadable.SAFE
	_streak.visible = clear and room and (not dock or (dock.is_visible_in_tree() and dock.modulate.a > 0.1 and not dock.celebrating()))
	_update_banner(delta)
	_update_streak(delta)
	if _banner_box.visible:
		_place_banner()
	var marked: bool = _banner_box.visible and events.marker_pos() is Vector3
	if marked or _marked:  # once more to wipe it
		_marker.queue_redraw()
	_marked = marked


var _marked: bool = false


## The event is already over. Only the card survives, with no marker,
## key prompt, countdown or reference to the old event's nodes.
func explain_end(a: Dictionary, reason: String) -> void:
	if _banner_fade and _banner_fade.is_valid():
		_banner_fade.kill()
	_shown_id = ""
	_reason_left = maxf(6.0, Subtitles.total_time(reason, Subtitles.hold_now()))
	_reason_at = a["pos"] if a.get("pos") is Vector3 else Vector3.INF
	_nudge.modulate.a = 0.0
	_nudge.text = ""
	_b_col = a.get("color", UITheme.GOLD)
	_b_icon.queue_redraw()
	_b_title.text = str(a.get("name", "")).to_upper()
	_b_time.text = ""
	_b_time.hide()
	_b_prog.text = ""
	_b_prog.hide()
	_b_hint.text = reason
	# Without a line limit, a label that may be trimmed asks for no height at all: the card stood there
	# with its name and no reason.
	_b_hint.max_lines_visible = -1
	_b_hint.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_b_hint.show()
	_banner.modulate.a = 1.0
	_banner.show()


func _update_banner(delta: float) -> void:
	var a: Dictionary = events.active
	if _reason_left > 0.0:
		if a.is_empty():
			if _banner_box.is_visible_in_tree():
				_reason_left = maxf(0.0, _reason_left - delta)
				_banner.modulate.a = minf(1.0, _reason_left / 0.4)
			if _reason_left > 0.0:
				return
		_reason_left = 0.0
		_reason_at = Vector3.INF
		_b_hint.max_lines_visible = 2
		_b_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_banner.hide()
	var shower := str(a.get("id", "")) == "rain_shower"
	if _shown_id == "" or _shown_id != str(a.get("id", "")):
		_task_elapsed = 0.0
	elif _banner_box.is_visible_in_tree():
		_task_elapsed += delta
	if not shower:
		_shower_elapsed = 0.0
	elif _banner_box.is_visible_in_tree():
		_shower_elapsed += delta
	# Short, passive bonuses give way to ready jobs. Full HUD keeps the clock.
	var quiet := shower and _shower_elapsed >= SHOWER_NOTICE_S and Settings.hud_mode != Settings.HudMode.FULL
	if a.is_empty() or quiet:
		if _banner.visible and _shown_id != "":
			if _banner_fade and _banner_fade.is_valid():
				_banner_fade.kill()
			_banner_fade = create_tween()
			_banner_fade.tween_property(_banner, "modulate:a", 0.0, 0.4)
			_banner_fade.tween_callback(_banner.hide)
		_shown_id = ""
		var ready_n: int = Contracts.count_state("done")
		if ready_n > _nudge_n:
			_nudge_t = NUDGE_S  # [hudpro] a new one to claim: say so for a while, then leave it to the workbench
		_nudge_n = ready_n
		if _banner_box.visible:
			_nudge_t = maxf(0.0, _nudge_t - delta)
		_nudge.text = (tr("REQUEST READY  ·  claim it at the workbench") if ready_n == 1 else tr("%d REQUESTS READY  ·  claim them at the workbench") % ready_n) if ready_n > 0 else ""
		var want: float = 1.0 if ready_n > 0 and (_nudge_t > 0.0 or Settings.hud_mode == Settings.HudMode.FULL) else 0.0
		_nudge.modulate.a = move_toward(_nudge.modulate.a, want, delta * (3.0 if want > 0.0 else 0.8))
		return
	_nudge.text = ""
	_nudge.modulate.a = 0.0
	_b_col = a.get("color", UITheme.GOLD)
	if _shown_id != str(a["id"]):
		_shown_id = str(a["id"])
		_b_time.show()
		_banner.visible = true
		_banner.modulate.a = 0.0
		if _banner_fade and _banner_fade.is_valid():
			_banner_fade.kill()
		_banner_fade = create_tween()
		_banner_fade.tween_property(_banner, "modulate:a", 1.0, 0.35)
		Audio.play("blip", 1.5, -10.0, 0.04, "menu")
		_b_icon.queue_redraw()
	_b_title.text = tr(str(a.get("name", ""))).to_upper()
	if shower:
		_b_title.text = (tr("Rain  ·  %s× growth") % String.num(WorldEvents.RAIN_GROW, 1)).to_upper() if AutoGrow.on() else tr("Every plant is drinking").to_upper()
	var left: float = maxf(float(a.get("left", 0.0)), 0.0)
	var short := not shower and _task_is_short(left)
	_b_hint.text = "" if shower else tr(str(a.get("hint", "")))
	_b_hint.visible = _b_hint.text != "" and not short
	_b_prog.text = "" if shower else str(a.get("progress", ""))
	_b_prog.visible = _b_prog.text != "" and not short
	var urgent := left <= TASK_LAST_S
	@warning_ignore("integer_division")
	var clock := "%d:%02d" % [int(left) / 60, int(left) % 60]
	_b_time.text = ("! " if urgent and Settings.show_shapes() else "") + clock
	_ink(_b_time, Color(1.0, 0.55, 0.35) if urgent else UITheme.MUTED)


func _task_is_short(left: float) -> bool:
	if _task_elapsed < TASK_NOTICE_S or left <= TASK_LAST_S or Settings.hud_mode == Settings.HudMode.FULL:
		return false
	var at: Variant = events.marker_pos()
	var lumi: Node3D = events.world.get("patch") as Node3D if events.world else null
	return not (at is Vector3 and lumi and lumi.global_position.distance_to(at as Vector3) < TASK_NEAR_M)


## A label's colour, set only when it changes: each setting measures, places and draws the label again.
static func _ink(label: Label, color: Color) -> void:
	if not label.has_theme_color_override("font_color") or label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)


func _update_streak(delta: float) -> void:
	var s: Streak = events.streak
	var tier: int = s.tier()
	var col: Color = tier_color(tier, s.max_tier)
	# The pips always show the live chain. A load keeps its best bonus
	# even after Continue. Once pressed, only the next scoop can carry it on.
	var baling := (tier > 0 or s.bale_peak > 0) and Pace.baler_unlocked()
	var held := baling and s.bale_peak > tier
	var upcoming := baling and s.bale_peak == 0
	var want: float = 1.0 if held or tier > 0 or (s.active() and s.fill() >= 0.5) else 0.0
	_streak.modulate.a = move_toward(_streak.modulate.a, want, delta * (3.0 if want > 0.0 else 0.8))
	_pulse = maxf(0.0, _pulse - delta * 1.5)  # [hudpro] a tier-up brightens the number once; no scale pop
	_s_caption.text = tr("BALE") if held else (tr("NEXT") if upcoming else tr("STREAK"))
	_s_tier.visible = not held and not upcoming
	_s_tier.text = "%d/%d" % [tier, s.max_tier] if tier > 0 else ""
	_ink(_s_tier, col.lerp(Color.WHITE, 0.6 * _pulse) if tier > 0 else UITheme.MUTED)
	for i: int in _s_pips.size():
		_s_pips[i].color = Color(col, 0.9) if i < tier else Color(1, 1, 1, 0.14)
	_s_chain.visible = not held or tier > 0
	_s_bar.visible = _s_chain.visible
	_s_bar.value = s.fill()
	_s_bar.modulate = Color(col, 0.8)
	var bonus := s.bonus() if upcoming else s.bale_bonus()
	_s_bonus.text = ("+%d%%" % int(round(bonus * 100.0))) if baling else ""
	_ink(_s_bonus, UITheme.GOLD if held else UITheme.CREAM)


## Diamond over the event, or an arrow at the screen edge pointing to it.
func _draw_marker() -> void:
	if events == null or not _banner_box.visible:
		return
	var p: Variant = events.marker_pos()
	if not (p is Vector3):
		return
	var cam: Camera3D = _marker.get_viewport().get_camera_3d()
	if cam == null:
		return
	var w: Node = events.world
	var col: Color = events.active.get("color", UITheme.GOLD)
	var over: bool = events.active.has("over_m")  # it has a sign of its own: the diamond stands clear above that
	var wp: Vector3 = (p as Vector3) + OrbitUp.up(p) * float(events.active.get("over_m", 2.2))
	var vs: Vector2 = _marker.size
	var behind: bool = cam.is_position_behind(wp)
	var sp: Vector2 = cam.unproject_position(wp)
	var dist: float = 0.0
	if w and w.get("patch") != null:
		dist = OrbitUp.ground_dist(w.patch.global_position, p)
	var g: float = ReadableUI.drawn()
	if over and not behind:
		sp += Vector2.UP * OVER_PX * g
	var avoid: Array[Rect2] = []
	var hud := w.get("hud") as HUD if w else null
	if hud:
		avoid = hud.guide_panels()
	var ob := w.get("objectives") as Objectives if w else null
	if ob and ob.waypoint and ob.waypoint._badge and ob.waypoint._badge.visible:
		avoid.append(Rect2(ob.waypoint._badge.position - Vector2(25, 22) * g, Vector2(50, 64) * g))
	var m: float = 56.0
	var on_screen: bool = not behind and sp.x > m and sp.x < vs.x - m and sp.y > m and sp.y < vs.y - m
	if on_screen:
		if dist < 4.0:
			return
		var c := Waypoint.Badge.clear_position(sp, Rect2(Vector2.ZERO, vs).grow(-m), avoid)
		if not c.is_finite():
			return
		if c.distance_to(sp) > 12.0:
			_marker.draw_line(c, sp, Color(col, 0.65), 1.5, true)
		Waypoint.Badge.draw_signal(_marker, c, col, g)
		_dist_text(c + Vector2(0, -16.0 if over else 26.0) * g, dist)
		return
	# Off screen: an arrow on the edge of the inset frame, beside the bottom-centre band (it sat on
	# the hotbar, or under the subtitle line, when the event was behind Lumi).
	var area := Rect2(Vector2(EDGE_INSET, EDGE_INSET), vs - Vector2(EDGE_INSET, EDGE_INSET) * 2.0)
	var centre: Vector2 = area.get_center()
	var dir: Vector2 = sp - centre
	if behind:
		dir = -dir
	if dir.length() < 0.001:
		dir = Vector2.DOWN
	dir = dir.normalized()
	var half: Vector2 = area.size * 0.5
	var k: float = minf(absf(half.x / dir.x) if absf(dir.x) > 0.0001 else INF, absf(half.y / dir.y) if absf(dir.y) > 0.0001 else INF)
	var at: Vector2 = centre + dir * k
	var side_x: float = Hotbar.band_half_w() + 30.0
	if at.y > vs.y - BAND_TOP * g and absf(at.x - vs.x * 0.5) < side_x:
		at = Vector2(vs.x * 0.5 + (side_x if dir.x >= 0.0 else -side_x), vs.y - BAND_ARROW_Y * g)
	# Room for the inward caption as well as the arrowhead.
	for i: int in avoid.size():
		if avoid[i].has_area():
			avoid[i] = avoid[i].grow(20.0 * g)
	at = Waypoint.Badge.clear_position(at.clamp(area.position, area.end), area, avoid)
	if not at.is_finite():
		return
	var perp := Vector2(-dir.y, dir.x)
	var tip: Vector2 = at + dir * 12.0 * g
	var tri := PackedVector2Array([tip, at + (perp * 9.0 - dir * 3.0) * g, at - (perp * 9.0 + dir * 3.0) * g])
	var sh := PackedVector2Array()
	for q: Vector2 in tri:
		sh.append(q + Vector2(0, 1.5))
	_marker.draw_colored_polygon(sh, Color(0, 0, 0, 0.4))
	_marker.draw_colored_polygon(tri, Color(col, 0.9))
	_dist_text(at + (Vector2(0, 4.0) - dir * 24.0) * g, dist)


## "12 m" centred on a point, in the HUD's caption size with its halo.
func _dist_text(at: Vector2, dist: float) -> void:
	var f: Font = HudReadable.font()
	var px: int = roundi(HudReadable.PX_CAPTION * ReadableUI.drawn())
	var t := Waypoint.Badge.distance_text(dist)
	var w: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := Vector2(at.x - w * 0.5, at.y)
	_marker.draw_string_outline(f, p + Vector2(0, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, HudReadable.HALO_PX, HudReadable.HALO)
	_marker.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UITheme.CREAM)
