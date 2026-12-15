class_name HUD
extends CanvasLayer
## In-game HUD. Sleek and sparse: thin type, hairlines, soft glass, no heavy boxes.
##   top-left      main currency (Cubes) with a count-up and rate; other currencies as brief chips
##                 (ui/currency_cluster.gd)
##   top-right     district line (fades when unchanged) and the compact goal tracker with the
##                 restart checklist (ui/goals_panel.gd; G / L3 expands)
##   bottom-centre hotbar with the Lumi Level bar above and the hopper gauge below (ui/hotbar.gd);
##                 above it the interact prompt and a contextual readout (hex %, part signal,
##                 carried bales) that only shows while relevant
##   bottom-left   one notification stack for toasts, achievements and story lines (ui/notify_stack.gd)
##   bottom-right  key hints in a readable pill (ui/key_hints.gd): the first minutes, Full mode, or
##                 while Tab is held away from the workbench [onboard]
## Settings.hud_mode: FULL (no auto-fade), MINIMAL (default: extras fade after a few seconds without
## change), HIDDEN (only prompts and notifications).
## [hudpro] Every corner keeps HudReadable.SAFE from the screen edge and, on screens wider than
## 16:9, sits inside a centred 16:9 frame (_safe); sizes come from HudReadable's type scale.
## Public API kept for callers: show_toast(text, kind), visible, patch, world. New: notify(),
## set_core_charge(f) (Bloom Core ring by the level bar), hotbar, goals.

const FADE_AFTER_S: float = 6.0
# At 720p, leave 39 px for one location row and 2 px for the divider.
# The row's own minimum height is unreliable before its first layout.
const TASK_H_WITH_LOCATION := 124.0
const CONTEXT_HOLD_S: float = 3.0
const CONTEXT_COLOR := Color(0.8, 0.82, 0.8)  # [onboard] brighter than UITheme.MUTED

var _planet_t: float = 0.0  # [orbE] planet % refresh timer
var _planet_frac: float = 0.0
var _base_lines := {}
var _base_site := -1
var _base_locale := ""
var patch: Patch
var world: Node

var now_playing := preload("res://ui/now_playing.gd").new()
var hotbar: Hotbar
var goals: GoalsPanel
var lumi: LumiLevel

var _root: Control
var _currency: CurrencyCluster
var _district: VBoxContainer
var _district_card: PanelContainer  # [v7look] the glass card around the base / planet lines
var _field_label: Label
var _field_bar: Control
var _field_frac: float = 0.0
var _planet_label: Label
var _relay_label: Label  # [onboard] the Signal Tower's relay signal: how well WREN can reach Lumi
var _prompt: WorldPrompt
var _prompt_lift: float = 0.0  # [v9d] px the prompt rises to clear the subtitle bar
var _lift_laid: float = 0.0  # [hud2] the lift the prompt's rect shows now (its margin is laid out a frame later)
var _home_fade: bool = false  # [hudpro] the lifted prompt is fading out to step home past the line
## [v9d] dev / audit: shown as the interact prompt while non-empty. [hudpro] Shown at once (not
## on the HUD's next frame), so a subtitle line started in the same frame already sees it.
var prompt_override: String = "":
	set(v):
		prompt_override = v
		_refresh_prompt()
var _context: Label
var _finder: Control
var _find_ink := Color.WHITE
var _find_fill := 0.0
var _find_digging := false
var _notify: NotifyStack
var _hints: KeyHints  # [onboard] was a 12 px muted label
var _goals_panel: GoalsPanel  # legacy name (same node as `goals`)
var _district_sig: String = ""
var _district_idle: float = 0.0
var _context_sig: String = ""
var _context_idle: float = 99.0
var _signal_text: String = ""
var _signal_color: Color = Color.WHITE
var _signal_strength: float = 0.0
var _tracked_part: int = -1
var _tracking_s: float = 0.0
var _bearing := Vector2.ZERO
var _top_left: MarginContainer
var _top_right: MarginContainer
var _hints_give: float = 1.0  # [v7look] 0 while WREN's bar overlaps the key-hint pill
var _prompt_mc: MarginContainer  # [v8bot] the interact prompt and hex readout (hidden in the Command view)
var _hints_mc: MarginContainer  # [v7look] lifted over the hotbar's readouts on narrow screens
var _hold_corner_s: float = 0.0
var _hold_all := false
var _renewal := false
var _bottom: Control
var _scrims: Control
var _safe: Control  # [hudpro] the corners' frame: the full screen, or a centred 16:9 part of an ultrawide one
var _field_value: Label  # [hudpro] the base card's rows as name / value columns
var _planet_value: Label
var _relay_value: Label
var _field_shown: float = 0.0  # the bar eases to _field_frac


func _ready() -> void:
	layer = 5
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = HudReadable.theme()  # [onboard] heavier halo + font so HUD text reads over busy scenes
	add_child(_root)
	_safe = Control.new()
	_safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_safe)
	_build_scrims()
	lumi = (world.get("lumi_level") as LumiLevel) if world else null
	_build_top_left()
	var coins := CoinFlight.new()  # [first] sale cubes fly into the counter
	coins.cluster = _currency
	_root.add_child(coins)  # full screen (it draws in viewport coordinates), not inside _safe
	if world:
		coins.watch_crew(world.get("fleet") as SphereFleet)
	_build_top_right()
	_build_bottom()
	_build_notify()
	_build_hints()
	EventBus.compartment_changed.connect(_on_compartment)
	EventBus.toast.connect(show_toast)
	if lumi:
		lumi.leveled.connect(func(lv: int, rw: String) -> void:
			notify(tr("Lumi reached level %d%s") % [lv, ("  ·  " + rw) if rw != "" else ""], "level"))
	Settings.changed.connect(_apply_mode)
	_apply_mode()
	# [g7] No HUD under an open screen: the cube count, the goal card and a toast showed through
	# the pause menu, Settings, the Codex, Glim's panel and the rocket list as ghost text behind
	# their text. `_root` and not `visible`: films and views switch `visible` themselves.
	EventBus.ui_modal_changed.connect(_on_modal)
	EventBus.robot_built.connect(_on_hire)


func _on_modal(open: bool) -> void:
	# The Bay can close between process frames. Refresh before bringing the
	# old interaction back on screen, including on that very first frame.
	if not open:
		_refresh_prompt()
	_root.visible = not open


func _margin(preset: Control.LayoutPreset, m: int = HudReadable.SAFE) -> MarginContainer:
	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(preset)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_RIGHT]:
		mc.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	elif preset in [Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER_TOP, Control.PRESET_CENTER]:
		mc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM]:
		mc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	elif preset in [Control.PRESET_CENTER_LEFT, Control.PRESET_CENTER_RIGHT, Control.PRESET_CENTER]:
		mc.grow_vertical = Control.GROW_DIRECTION_BOTH
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(side, m)
	_safe.add_child(mc)
	return mc


## Soft dark radial scrims behind the corners and the hotbar (no boxes) so thin text and lines
## read over bright litter and sky.
func _build_scrims() -> void:
	_scrims = Control.new()
	_scrims.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrims.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(_scrims)
	var spec: Array = [
		# [anchor, size, gradient centre (UV), gradient edge (UV)]
		[Control.PRESET_TOP_LEFT, Vector2(460, 220), Vector2(0, 0), Vector2(1, 0)],
		[Control.PRESET_TOP_RIGHT, Vector2(560, 380), Vector2(1, 0), Vector2(0, 0)],  # [onboard] taller: objective card
		[Control.PRESET_CENTER_BOTTOM, Vector2(760, 380), Vector2(0.5, 1), Vector2(1, 1)],
	]
	for e: Array in spec:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.42))
		g.set_color(1, Color(0, 0, 0, 0.0))
		g.add_point(0.5, Color(0, 0, 0, 0.2))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = e[2]
		gt.fill_to = e[3]
		gt.width = 128
		gt.height = 64
		var tr_ := TextureRect.new()
		tr_.texture = gt
		tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_.stretch_mode = TextureRect.STRETCH_SCALE
		tr_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr_.set_anchors_preset(e[0])
		var sz: Vector2 = e[1]
		match e[0]:
			Control.PRESET_TOP_LEFT:
				tr_.offset_right = sz.x
				tr_.offset_bottom = sz.y
			Control.PRESET_TOP_RIGHT:
				tr_.offset_left = -sz.x
				tr_.offset_bottom = sz.y
			_:
				tr_.offset_left = -sz.x * 0.5
				tr_.offset_right = sz.x * 0.5
				tr_.offset_top = -sz.y
		_scrims.add_child(tr_)


func _build_top_left() -> void:
	_top_left = _margin(Control.PRESET_TOP_LEFT)
	_currency = CurrencyCluster.new()
	_top_left.add_child(_currency)


func _build_top_right() -> void:
	_top_right = _margin(Control.PRESET_TOP_RIGHT)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_right.add_child(vb)
	_district_card = PanelContainer.new()
	ObjectiveCard.frame(_district_card, true)
	_district_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_district_card.custom_minimum_size = Vector2(ChecklistCard.W, 0)
	_district_card.size_flags_horizontal = Control.SIZE_SHRINK_END
	_district = VBoxContainer.new()
	_district.add_theme_constant_override("separation", 4)
	_district.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_district_card.add_child(_district)
	# [hudpro] Name / value columns ("LANDING YARD ..... 0% CLEAN"), the base line in body size and
	# the lines under it as quiet captions: this card is the second thing in the corner, not a rival
	# to the objective card above it.
	var r1: Array = _kv_row(HudReadable.PX_BODY, ObjectiveCard.PAPER, ObjectiveCard.ICE)
	_field_label = r1[1]
	_field_value = r1[2]
	_set_row(_field_label, _field_value, tr("OLD TOWN   0%"))
	_field_bar = Control.new()
	_field_bar.custom_minimum_size = Vector2(0, 3)
	_field_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field_bar.draw.connect(func() -> void:
		var w: float = _field_bar.size.x
		_field_bar.draw_rect(Rect2(0, 0, w, 3), Color(ObjectiveCard.ICE, 0.2))
		if _field_shown > 0.002:
			_field_bar.draw_rect(Rect2(0, 0, maxf(w * _field_shown, 3.0), 3), ObjectiveCard.ICE))
	_district.add_child(_field_bar)
	var r2: Array = _kv_row(HudReadable.PX_CAPTION, ObjectiveCard.SECONDARY, ObjectiveCard.SECONDARY)
	_planet_label = r2[1]
	_planet_value = r2[2]
	var r3: Array = _kv_row(HudReadable.PX_CAPTION, ObjectiveCard.SECONDARY, ObjectiveCard.SECONDARY)
	_relay_label = r3[1]
	_relay_value = r3[2]
	goals = GoalsPanel.new()
	goals.hud = self
	vb.add_child(goals)
	_goals_panel = goals
	# [v7look] under the goal stack: what to do comes first, and when the card fades (minimal HUD)
	# it leaves no hole above the goal card
	vb.add_child(_district_card)


## [hudpro] One row of the base card: [HBox, name label, value label (right-aligned)].
func _kv_row(px: int, name_col: Color, value_col: Color) -> Array:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UITheme.label("", px, name_col)
	ObjectiveCard.lettering(l, "semibold", 1)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	var v := UITheme.label("", px, value_col)
	ObjectiveCard.lettering(v, "semibold", 1)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(v)
	_district.add_child(hb)
	return [hb, l, v]


## [hudpro] "LANDING YARD   0% CLEAN" -> name "LANDING YARD", value "0% CLEAN" (the lines use three
## spaces between the two in every language); a line without them is all name.
static func split_line(text: String) -> PackedStringArray:
	var k: int = text.find("   ")
	if k <= 0:
		return PackedStringArray([text, ""])
	return PackedStringArray([text.left(k), text.substr(k).strip_edges()])


func _set_row(name_l: Label, value_l: Label, text: String) -> void:
	var p: PackedStringArray = split_line(text)
	name_l.text = p[0]
	value_l.text = p[1]


## Leave the task on its own during dialogue. Expanding the goals restores
## the wider campaign totals alongside the full directions.
func _area_details(brief: bool) -> void:
	var details := goals.expanded and not brief
	_planet_label.get_parent().visible = details and _planet_label.visible
	_relay_label.get_parent().visible = details and _relay_label.visible
	# Long directions use the location's space. Keep all of their text and
	# allow the player to reveal the location by expanding goals.
	_district_card.visible = not brief and (details or not goals.visible or goals.get_combined_minimum_size().y <= TASK_H_WITH_LOCATION)


func _build_bottom() -> void:
	_bottom = Control.new()
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(_bottom)
	now_playing.world = world
	_bottom.add_child(now_playing)
	hotbar = Hotbar.new()
	hotbar.patch = patch
	hotbar.world = world
	hotbar.lumi = lumi
	hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	var sz := Vector2(Hotbar.LEVEL_W + 260.0, 150.0)
	hotbar.offset_left = -sz.x * 0.5
	hotbar.offset_right = sz.x * 0.5
	hotbar.offset_top = -sz.y - Hotbar.BOTTOM_PAD
	hotbar.offset_bottom = -Hotbar.BOTTOM_PAD  # [hudpro] its lowest line (the hopper) keeps the safe margin
	_bottom.add_child(hotbar)
	# Prompt and contextual readout, just above the level bar.
	var mc: MarginContainer = _margin(Control.PRESET_CENTER_BOTTOM, 0)
	_prompt_mc = mc  # [v8bot]
	mc.add_theme_constant_override("margin_bottom", 168)  # [v3clear] above the level bar (the hex line sat on it)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_child(vb)
	_prompt = WorldPrompt.make(HudReadable.PX_TITLE, UITheme.CREAM)  # [prompts] key badge + words, fades (ui/world_prompt.gd)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_prompt)
	hotbar.press_prompt = _prompt
	_context = UITheme.label("", HudReadable.PX_BODY, CONTEXT_COLOR)  # [onboard] 13 px muted was hard to read
	_context.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_context.custom_minimum_size = Vector2(360, 32)
	_context.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_context.clip_text = true  # [vqa] one short phrase; never wider than the hotbar area
	_context.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_context.modulate.a = 0.0
	vb.add_child(_context)
	_finder = Control.new()
	_finder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finder.show_behind_parent = true
	_finder.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_finder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_finder.draw.connect(_draw_finder)
	_finder.hide()
	_context.add_child(_finder)


func _build_notify() -> void:
	var mc: MarginContainer = _margin(Control.PRESET_BOTTOM_LEFT)
	# [vqa] Sits above the hotbar / level-bar band (bottom 150 px), never beside it.
	mc.add_theme_constant_override("margin_bottom", 250)  # [onboard] above WREN's subtitle band too: no overlap
	_notify = NotifyStack.new()
	mc.add_child(_notify)


func _build_hints() -> void:
	var mc: MarginContainer = _margin(Control.PRESET_BOTTOM_RIGHT)
	_hints_mc = mc
	_hints = KeyHints.new()  # [onboard] readable pill; shows itself when it should (KeyHints.want_shown)
	_hints.world = world
	mc.add_child(_hints)


## [v7look] Fades the top-right cards (base line, goal stack) out for `s` seconds and then back, so a
## big centred moment (a base's arrival title) has the top of the screen to itself. 0 releases now.
## With `all`, the hotbar band and the key hints step aside too (an arrival title: nothing else on screen).
func hold_corner(s: float, all: bool = false, renewed: bool = false) -> void:
	_hold_corner_s = s  # the cards fade in 0.25 s, about as fast as the title fades in
	_hold_all = all and s > 0.0
	_renewal = _hold_all and renewed


## [todo-hud] GF-166 "The HUD always shows the hex % or the base name": what of them is readable now
## ("" for none): the line under Lumi, the dock's hex caption, or the base card top right.
func where_shown(with_card: bool = true) -> String:
	if _context and _context.is_visible_in_tree() and _context.modulate.a > 0.1 and _context.text.strip_edges() != "" and not _finder.visible:
		return "line: " + _context.text
	if hotbar and hotbar.is_visible_in_tree() and hotbar.modulate.a > 0.1 and hotbar.ground_status != "" and not Hotbar.radio_active():
		return "dock: " + hotbar.ground_status
	if with_card and _district_card and _district_card.is_visible_in_tree() and _district_card.modulate.a > 0.1 and _top_right.modulate.a > 0.1:
		return "card: " + _field_label.text
	return ""


## [todo-hud] GF-151 "Only one message line on screen at a time, anywhere": the messages readable now
## (the radio / message bar, notification rows, the dock's reward or level strip, the event nudge,
## and with `world_text` reward text floating in the world). tools/clarity_log.gd faults on two
## screen messages for a while; floating text sits on the thing it is about (a sale's "+122" over
## the scale, a hex's new level) and is feedback in the world, not a message line, so it is left out.
func messages_shown(world_text: bool = false) -> PackedStringArray:
	var out: PackedStringArray = []
	var bar: Subtitles = Subtitles.current if is_instance_valid(Subtitles.current) else null
	if bar and bar.pill() and bar.pill().is_visible_in_tree() and bar.pill().modulate.a > 0.3 and not bar.hushed() and bar.current_text() != "":
		out.append("bar: " + bar.current_text())
	if _notify and _notify.is_visible_in_tree():
		for r: Dictionary in _notify.get("_rows"):
			var n: Variant = r.get("node")
			if n is CanvasItem and is_instance_valid(n) and (n as CanvasItem).modulate.a > 0.3:
				out.append("row: " + str(r.get("text", "")))
	if hotbar and hotbar.is_visible_in_tree() and hotbar.celebrating() and not Hotbar.radio_active():
		out.append("dock strip: " + str(hotbar.get("_lvl_text")))
	var ev: WorldEvents = world.get("events") as WorldEvents if world else null
	if ev and is_instance_valid(ev.hud) and ev.hud._nudge.is_visible_in_tree() and ev.hud._nudge.modulate.a > 0.3 and ev.hud._nudge.text != "":
		out.append("nudge: " + ev.hud._nudge.text)
	var fx: Node = get_node_or_null("/root/Vfx") if world_text else null
	if fx:
		for l: Label3D in fx.get("_texts"):
			if is_instance_valid(l) and l.is_visible_in_tree() and l.modulate.a > 0.3:
				out.append("floating: " + l.text)
	return out


## [todo-hud] What hides each place line now (tools/clarity_log.gd prints it with a "where" fault).
func where_debug() -> String:
	return "line '%s' a=%.2f vis=%s finder=%s; dock '%s' vis=%s a=%.2f radio=%s; card vis=%s a=%.2f corner a=%.2f" % [
		_context.text, _context.modulate.a, _context.is_visible_in_tree(), _finder.visible,
		hotbar.ground_status, hotbar.is_visible_in_tree(), hotbar.modulate.a, Hotbar.radio_active(),
		_district_card.is_visible_in_tree(), _district_card.modulate.a, _top_right.modulate.a]


## [g7] True while everything steps aside for a base's arrival title (the event banner asks).
func all_held() -> bool:
	return _hold_all and _hold_corner_s > 0.0


## [v7look] The top-right cards' rect while they show (alpha over 0.1), else an empty rect (tools/ui_audit_run.gd).
func corner_rect() -> Rect2:
	if not _top_right.is_visible_in_tree() or _top_right.modulate.a <= 0.1:
		return Rect2()
	var r := Rect2()
	for c: Control in [_district_card, goals]:
		if c and c.is_visible_in_tree() and c.modulate.a > 0.1:
			r = c.get_global_rect() if r.size == Vector2.ZERO else r.merge(c.get_global_rect())
	return r


## [hudpro] The top-left counter's rect (the cube line and any Parts / Seeds chips under it), for
## the event banner (ui/event_hud.gd) to keep clear of.
func top_left_rect() -> Rect2:
	if _currency == null or not _currency.is_visible_in_tree():
		return Rect2()
	return _currency.get_global_rect()


## Reserve the live rectangles, including the radio when it moves above the
## controls on a small screen. The tool control includes its feedback strip.
func guide_panels() -> Array[Rect2]:
	if not is_node_ready():
		return []
	var panels: Array[Rect2] = [top_left_rect(), corner_rect()]
	var controls: Array[Control] = [hotbar, _hints, _context, now_playing]
	# During radio the timed press draws its key and check without label text.
	if _prompt.text != "" or _prompt.press_painter.is_valid():
		controls.append(_prompt)
	var radio := Subtitles.current
	if is_instance_valid(radio) and not radio.hushed():
		controls.append(radio.pill())
	var events: WorldEvents = world.get("events") as WorldEvents if world else null
	if events and is_instance_valid(events.hud):
		controls.append(events.hud._streak)
		controls.append(events.hud._banner)
		controls.append(events.hud._nudge)
	for control: Control in controls:
		if control and control.is_visible_in_tree() and control.modulate.a > 0.02:
			panels.append(control.get_global_rect())
	return panels


## [onboard] Tab away from the workbench: the full key list for a few seconds (scenes/slice.gd).
func peek_hints() -> void:
	_hints.peek(3.0)


func _apply_mode() -> void:
	var hidden: bool = Settings.hud_mode == Settings.HudMode.HIDDEN
	_top_left.visible = not hidden
	_scrims.visible = not hidden
	_top_right.visible = not hidden
	hotbar.visible = not hidden
	_context.visible = not hidden


func _on_compartment(fill: float, cap: float) -> void:
	hotbar.set_hopper(patch.compartment.reserved_fill() if patch else fill, cap)


# --- Public API ----------------------------------------------------------------------------

## [onboard2] One message line: toasts go to the subtitle bar's queue (ui/subtitles.gd), one at a
## time with reading time. The old bottom-left stack is only a fallback where there is no bar.
func show_toast(text: String, kind: String = "info") -> void:
	if Subtitles.cut(text, kind):  # [v4calm] item 49: reward chatter never shows
		return
	# [keys] The message line draws "{interact}" keys as badges of the device in use (ui/subtitles.gd,
	# ui/key_label.gd); the fallback stack names them ([v9d] {interact} -> [E] / [A]).
	if Subtitles.post(text, kind):
		return
	if "{" in text:
		text = Objectives.glyphs(tr(text))
	_notify.push(text, kind)


func notify(text: String, kind: String = "info") -> void:
	show_toast(text, kind)


## Bloom Core charge 0..1, drawn as a tiny ring at the left end of the level bar.
func set_core_charge(f: float) -> void:
	hotbar.set_core_charge(f)


# --- Frame ---------------------------------------------------------------------------------

## [hudpro] Wider than 16:9 (2560x1080): the corners move in to a centred 16:9 frame.
func _fit_safe() -> void:
	var vs: Vector2 = _root.size
	var inset: float = floorf(maxf(0.0, (vs.x - vs.y * HudReadable.MAX_ASPECT) * 0.5))
	if _safe.offset_left != inset:
		_safe.offset_left = inset
		_safe.offset_right = -inset


## Query only the location that will be displayed. A survey can walk
## thousands of cells. Resample promptly on landing or a language change.
func _sample_area(orb: SliceOrbit, delta: float) -> void:
	var hp: HubPurpose = orb.sites.purpose if orb and orb.sites else null
	var site := hp.hud_site() if hp and hp.is_processing() else -1
	var language := TranslationServer.get_locale()
	_planet_t -= delta
	if _planet_t > 0.0 and site == _base_site and language == _base_locale:
		return
	_planet_t = 0.25
	_base_site = site
	_base_locale = language
	var ht := Hitch.t()
	_base_lines = hp.hud_lines() if site >= 0 else {}
	if not _base_lines.is_empty():
		Hitch.mark("hud base lines", ht)
		return
	if orb and orb.sites:
		_planet_frac = orb.sites.planet_fraction()
	elif world.has_method("planet_fraction"):
		_planet_frac = world.planet_fraction()
	else:
		var pl := world.get("planet") as PlanetData
		_planet_frac = pl.restored_fraction() if pl else 0.0
	Hitch.mark("hud planet %", ht)


func _process(delta: float) -> void:
	_fit_safe()
	_lift_laid = _prompt_lift  # [hud2] set last frame, laid out since: the prompt's rect shows it now
	if _prompt is WorldPrompt:  # [hud2] a long prompt wraps inside the safe frame, never past it
		(_prompt as WorldPrompt).max_w = maxf(WorldPrompt.MIN_COLUMN, _safe.size.x - 2.0 * HudReadable.SAFE)
	var minimal: bool = Settings.hud_mode == Settings.HudMode.MINIMAL
	var cc: Variant = world.get("core_charge") if world else null  # [story2] Bloom Core ring by the level bar
	if cc is CoreCharge:
		set_core_charge((cc as CoreCharge).shown)
	if world and world.field:
		var orb := world.get("orbit") as SliceOrbit
		_sample_area(orb, delta)
		# [hudpro] The lines are put together first and set once (name / value columns), so the
		# labels only re-shape when a number really changes.
		var field_txt: String
		var planet_txt: String
		var planet_vis: bool = true
		if not _base_lines.is_empty():
			field_txt = _base_lines.field
			_field_frac = _base_lines.frac
			planet_txt = _base_lines.planet
		else:
			planet_txt = "%s   %s%%" % [str(Economy.planet.get("name", "Verdance")).to_upper(), _fmt_small_pct(_planet_frac * 100.0)]
			if orb:
				field_txt = planet_txt
				_field_frac = _planet_frac
				planet_vis = false
			else:
				var f: HexField = world.field
				_field_frac = float(f.cleaned_count) / maxf(f.junk_hex_count, 1)
				field_txt = "%s   %d%%" % [str(world.district_name).to_upper(), floori(_field_frac * 100.0)]
		_field_shown = _field_frac if absf(_field_shown - _field_frac) < 0.001 else lerpf(_field_shown, _field_frac, clampf(delta * 6.0, 0.0, 1.0))  # [hudpro] eases, no snap
		_field_bar.queue_redraw()
		var relay_txt: String = tr("WREN SIGNAL   %d%%") % SignalTower.signal_pct()
		_planet_label.visible = planet_vis
		_relay_label.visible = SignalTower.tier() > 0  # [v3clear] hide what isn't relevant yet: no 0% before the tower
		_set_row(_field_label, _field_value, field_txt)  # [hudpro] name / value columns
		_set_row(_planet_label, _planet_value, planet_txt)
		_set_row(_relay_label, _relay_value, relay_txt)
		var sig: String = field_txt + planet_txt + relay_txt
		if sig != _district_sig:
			_district_sig = sig
			_district_idle = 0.0
	var brief := Hotbar.radio_active()
	_area_details(brief)
	_district_idle += delta
	var dwant: float = 1.0 if goals.expanded or not minimal or _district_idle < FADE_AFTER_S else 0.0
	# [todo-hud] GF-166: the hex % or the base name is always on screen. When the line under Lumi gives
	# way (a prompt on the base's ground, a robot's line) and the dock has no hex caption, the base card
	# stays instead of fading in the Minimal HUD (autoplay at the bridge: nothing for minutes).
	if dwant < 1.0 and not brief and where_shown(false) == "":
		dwant = 1.0
	if get_viewport().get_visible_rect().size.y < 500.0 and goals and goals.objective and goals.objective.visible:
		dwant = 0.0  # [v9d] a short screen (large UI scale): the objective card has the corner to itself
		_district_card.modulate.a = 0.0
	_district_card.modulate.a = move_toward(_district_card.modulate.a, dwant, delta * (3.0 if dwant > 0.0 else 0.6))
	# [v7look] a big moment (a base's arrival title) has the screen: the top-right cards step aside
	_hold_corner_s = maxf(_hold_corner_s - delta, 0.0)
	# [v7look] On a narrow screen (960 wide, or UI 1.5) the key-hint pill ran over the hotbar's right
	# readouts (STREAK, the hex count): it wraps to two rows beside them; only if even that is too
	# wide does it sit just above the hotbar band.
	if _hints_mc and _hints and hotbar:
		var vw: float = _safe.size.x
		var hb_right: float = vw * 0.5 + Hotbar.BAND_HALF_W  # the STREAK / hex readouts end about here
		var room: float = vw - HudReadable.SAFE - hb_right - 8.0  # beside the hotbar's right readouts
		_hints.cap_w = maxf(room, 90.0)  # one row: smaller, then key caps only, to fit (KeyHints.compact)
		var lifted: bool = vw - HudReadable.SAFE - _hints.size.x < hb_right  # still too wide (a very narrow screen): over the band
		var mb: int = HudReadable.SAFE + (150 if lifted else 0)  # just over the hotbar band
		if _hints_mc.get_theme_constant("margin_bottom") != mb:
			_hints_mc.add_theme_constant_override("margin_bottom", mb)
	var orb: Variant = world.get("orbit") if world else null  # and the Command view, with its own card and hints
	var in_cmd: bool = orb is SliceOrbit and (orb as SliceOrbit).cam != null and (orb as SliceOrbit).cam.view == "command"
	_top_right.modulate.a = move_toward(_top_right.modulate.a, 0.0 if _hold_corner_s > 0.0 or in_cmd else 1.0, delta * 4.0)
	# [v8bot] Owner: the Command view showed the hotbar, the level bar, "HEX CLEAN" and "E pet
	# Pepper" over its own card. Lumi stands still there: her play HUD steps aside.
	var bottom_out := all_held() or in_cmd
	# The last block belongs to the entire crew. Give the planet its
	# moment even if a delivery comes in while Lumi is beside the ship.
	_top_left.modulate.a = move_toward(_top_left.modulate.a, 0.0 if _renewal and all_held() else 1.0, delta * 4.0)
	if _prompt_mc:
		_prompt_mc.visible = not bottom_out
	_bottom.modulate.a = move_toward(_bottom.modulate.a, 0.0 if bottom_out else 1.0, delta * 4.0)
	if _hints_mc:  # [v7look] and the key-hint pill gives way while a WREN line is up
		var sub_on: bool = false
		var sb: Subtitles = Subtitles.current
		if sb and _hints and _hints.visible and sb.pill().visible and sb.pill().modulate.a > 0.2 and not sb.hushed():
			sub_on = true  # [v7look] owner rule: no key hints while WREN talks (they come back after)
		_hints_give = 0.0 if sub_on or Hotbar.radio_active() else move_toward(_hints_give, 1.0, delta * 4.0)
		_hints_mc.modulate.a = minf(_bottom.modulate.a, _hints_give)
		_hints_mc.visible = not in_cmd  # [v8bot]
	if patch:
		if patch.detector and not patch.detector.readout_changed.is_connected(_on_signal):
			patch.detector.readout_changed.connect(_on_signal)
		hotbar.set_hopper(patch.compartment.reserved_fill(), patch.capacity())
		_refresh_prompt()
		_update_context(delta, minimal)
		# A narrow screen may lift key hints into the interaction band.
		# Only the actionable prompt gets that space while it is in use.
		if _hints_mc and _hints_mc.visible and _hints and _hints.visible:
			var hint_rect := _hints.get_global_rect().grow(8.0)
			for line: Label in [_prompt, _context]:
				if line.visible and line.modulate.a > 0.02 and line.text.strip_edges() != "" and hint_rect.intersects(line.get_global_rect()):
					_hints_mc.modulate.a = 0.0
					break


## The ground Lumi stands on, in a word or two: the hex's state, or on base ground the base's name.
func _ground_line() -> String:
	var h: int = patch.focus_hex()
	if h >= 0 and world and world.field.hex_hub[h] == 0:
		if not world.field.is_clean(h):
			return tr("HEX  %d%% CLEAN") % int(floor(world.field.removed_fraction(h) * 100.0))
		return _short_level(h)
	if h >= 0 and world:  # [onboard] on the hub ground: say where you are
		var bn: String = str(world.call("base_name_here")) if world.has_method("base_name_here") else ""  # [v10ui] critic 7: this base's own name
		var here := (bn if bn != "" else str(world.district_name)).to_upper()
		if _district_card.is_visible_in_tree() and _district_card.modulate.a > 0.1 and _field_label.text == here:
			return ""
		return tr("%s  BASE") % here
	return ""


## Use the card's displayed price. Rebuilding the route every frame would
## repeat the planet search and could disagree with the visible instruction.
func _needs_part(target: int) -> bool:
	var card := goals.objective if goals else null
	if not card or target < 0:
		return false
	if card.objectives and card.objectives.signal_part == target:
		return true
	var cost := float(card._price.get("parts", 0.0))
	return cost > 0.0 and Currencies.missing("parts", cost) > 0.0


## One context line. A carried bale comes first, followed by a part lead
## and the ground under the scoop. Keep cleaning progress in the dock.
func _update_context(delta: float, minimal: bool) -> void:
	var text: String = ""
	var h: int = patch.focus_hex()
	var at_base: bool = h >= 0 and world != null and world.field.hex_hub[h] != 0
	# Let the scoop, bin and bale pickup take priority over incidental leads
	# and the base name. Use actual work so toggle-scoop can still find Parts.
	var working: bool = minimal and (patch._scoop_busy > 0.0 or patch.compartment.pending > 0.0 \
		or patch._cubing > 0.0 or patch.prompt == "pick_up" or (patch.compartment.fill > 0.0 and Pace.dump_allowed()))
	var strong: bool = _signal_text != "" and (_signal_strength >= 0.5 or not minimal)
	var color := _signal_color
	var det := patch.detector
	if strong and det and not det.identified and det.digging <= 0.0 and patch.carried.is_empty():
		if _needs_part(det.target):
			color = UITheme.GOLD
		elif working:
			strong = false
	# Use the space just above the single-tool dock for local progress.
	# The world-space line stays available for a find or a carried bale.
	var docked: bool = h >= 0 and world != null and not at_base and AutoGrow.on()
	var hex_text := "" if docked or (working and at_base) else _ground_line()
	hotbar.ground_status = ""
	hotbar.ground_clean = false
	if not patch.carried.is_empty():
		text = tr("CARRYING %d/%d") % [patch.carried.size(), patch.carry_cap()]
	elif strong:
		text = _signal_text
	elif docked:
		if not world.field.is_clean(h):
			hotbar.ground_status = _ground_line()
		else:
			var hl: Variant = world.get("hex_levels")
			var stage: int = hl.level_of(h) if hl else 1
			if stage >= 0:
				hotbar.ground_clean = true
				hotbar.ground_status = hl.level_name(maxi(stage, 1)) if hl else tr("Clean")
	else:
		text = hex_text
	var sig: String = hex_text + str(patch.carried.size())
	if sig != _context_sig:
		_context_sig = sig
		_context_idle = 0.0
	_context_idle += delta
	var finding := strong and patch.carried.is_empty()
	var digging := finding and det != null and det.digging > 0.0
	var fill := det.dig_progress() if digging else _signal_strength
	if finding and (text != _context.text or color != _find_ink or _find_digging != digging or absf(fill - _find_fill) >= 0.005):
		_find_ink = color
		_find_fill = fill
		_find_digging = digging
		_finder.queue_redraw()
	_finder.visible = finding
	_context.text = text
	_context.add_theme_color_override("font_color", finder_ink(color) if finding else CONTEXT_COLOR)
	# [onboard] Always on (playtest 2: "always show the % of the hex I'm standing in"); it only
	# brightens for a few seconds after a change.
	var want: float = (1.0 if (_context_idle < CONTEXT_HOLD_S or strong or not patch.carried.is_empty()) else 0.8) if text != "" else 0.0
	if hotbar.celebrating():
		want = 0.0
	# [v10base] Play-tester item 22: by the rocket the prompt, the base's name and a WREN line sat
	# on one spot. On the base's ground the name gives way while there is something to press.
	if text == hex_text and at_base and _prompt.text.strip_edges() != "":
		want = 0.0
	# Keep the detector visible during its explanation if there's room.
	# Actual interactions always take priority over a signal.
	var bar_up: Subtitles = Subtitles.current if is_instance_valid(Subtitles.current) else null
	var showing_signal := strong and PartDetector.strong_signal(patch)
	var lane := _context.get_global_rect().grow(4.0)
	var clear_signal := showing_signal and _prompt.text.strip_edges().is_empty() \
		and (not bar_up or not bar_up.pill() or not bar_up.pill().is_visible_in_tree() or not lane.intersects(bar_up.pill().get_global_rect()))
	if bar_up and bar_up.current_text() != "" and not clear_signal:
		want = 0.0
	_context.modulate.a = move_toward(_context.modulate.a, want, delta * (4.0 if want > 0.0 else 1.2))
	# [g7] The message bar and this line share the spot under Lumi: the line fades over 0.8 s but
	# the bar is up in 0.15 s, so WREN's words lay across "LANDING YARD  BASE". It goes at once
	# while the bar is drawn (and between a line's chunks, when current_text() is briefly empty).
	if not clear_signal and bar_up and bar_up.pill() and bar_up.pill().is_visible_in_tree() and bar_up.pill().modulate.a > 0.02 and not bar_up.hushed():
		_context.modulate.a = 0.0
	if showing_signal and now_playing.is_visible_in_tree() and lane.intersects(now_playing.get_global_rect()):
		_context.modulate.a = 0.0
	# The Perfect window and a new crewmate's wave are brief. Keep time
	# already spent on this signal when it gives way to either.
	var hold_signal := strong and patch.carried.is_empty() and (hotbar.press_on_screen() or _watching_wave())
	if hold_signal:
		_context.modulate.a = 0.0
	_track_part(0.0 if hold_signal else delta, clear_signal and want > 0.0 and (hold_signal or _context.modulate.a > 0.05) and _context.is_visible_in_tree())
	# [v9d] The interact prompt is the one thing to press: it never hides under the subtitle bar.
	# It rises above the bar while they would overlap (measured where it would sit unlifted).
	var sc: float = maxf(_prompt_mc.get_global_transform().get_scale().y, 0.01)
	var base: Rect2 = _prompt.get_global_rect()
	base.position.y += _prompt_lift * sc
	var want_lift: float = 0.0
	var bar := Rect2()
	var sub: Subtitles = Subtitles.current if Subtitles.current and is_instance_valid(Subtitles.current) else null
	if sub and sub.pill() and sub.pill().is_visible_in_tree() and sub.pill().modulate.a > 0.05:
		bar = sub.pill().get_global_rect()  # the bar as drawn (the cover rect can lag its slide)
	if bar.size.y > 0.0 and _prompt.text.strip_edges() != "" and bar.grow(4.0).intersects(base):
		want_lift = (base.end.y - bar.position.y + 10.0) / sc
	var now: Rect2 = base  # where the prompt is drawn now (lifted)
	now.position.y -= _prompt_lift * sc
	if want_lift > _prompt_lift:
		_prompt_lift = want_lift
		_home_fade = false
	elif want_lift < _prompt_lift - 0.5 and bar.size.y > 0.0 and bar.grow(4.0).intersects(now):
		# [hud2] The line now sits where the lifted prompt is (a new line placed lower, or the screen
		# changed): the prompt goes home at once and fades in there, never under the line, not even
		# for the few frames a fade-out takes (the subtitle-over-prompt check was timing-dependent).
		_prompt_lift = want_lift
		_home_fade = false
		_prompt.self_modulate.a = 0.0
	elif want_lift < _prompt_lift - 0.5 and not _home_fade:
		# [hudpro] On its way back down, a prompt whose path home crosses the line (a line that rose
		# past it to sit above it) fades out, steps home and fades in: it slid down through the line.
		var up: Rect2 = base
		up.position.y -= _prompt_lift * sc
		var path := Rect2(up.position, Vector2(up.size.x, base.end.y - up.position.y))
		if bar.size.y > 0.0 and bar.intersects(path) and not bar.grow(4.0).intersects(base):
			_home_fade = true
		else:
			_prompt_lift = move_toward(_prompt_lift, want_lift, delta * 400.0)
	if _home_fade:
		_prompt.self_modulate.a = move_toward(_prompt.self_modulate.a, 0.0, delta * 8.0)
		if _prompt.self_modulate.a <= 0.01:
			_prompt_lift = want_lift
			_home_fade = false
	_prompt_mc.add_theme_constant_override("margin_bottom", 168 + int(round(_prompt_lift)))
	if not _home_fade:
		_prompt.self_modulate.a = move_toward(_prompt.self_modulate.a, 1.0, delta * 8.0)


## [v9d] How far (canvas px) the interact prompt is lifted over the subtitle bar right now.
## [hud2] The lift its rect shows (a new lift is laid out a frame later): a caller adding it to the
## prompt's rect (Subtitles._prompt_top) always gets where the prompt sits unlifted, whatever order
## the HUD and the caller process in.
func prompt_lift_px() -> float:
	return _lift_laid * maxf(_prompt_mc.get_global_transform().get_scale().y, 0.01) if _prompt_mc else 0.0


## [vqa] "GROWING", "PLANTED  THIRSTY", "GROWING  SUSTAIN 60%": the hex level in a few words.
func _short_level(h: int) -> String:
	var hl: Variant = world.get("hex_levels")
	if hl == null:
		return tr("HEX  CLEAN")
	var l: int = int(hl.level_of(h))
	if l < 0:
		return ""
	var s: String = tr("HEX  %s") % str(hl.level_name(l)).to_upper()
	if not AutoGrow.on() and (l == 3 or (l == 4 and not hl.sustained_now(h))):
		if hl._ring_n.has(h) and hl.watered_ratio(h) >= float(hl.cfg.get("sustain_ratio", 0.9)):
			s += tr("  SUSTAIN %d%%") % int(hl.sustain_progress(h) * 100.0)
		elif hl._ring_n.has(h):
			s += tr("  THIRSTY")
	return s


## Help only after five seconds on the same strong signal during a Parts
## shortfall. The dig prompt takes over when Lumi reaches it.
func _track_part(delta: float, visible_signal: bool) -> void:
	var id := -1
	if visible_signal and goals and goals.objective and goals.objective.objectives:
		var det := patch.detector
		if det.target == goals.objective.objectives.signal_part and not det.can_dig():
			id = det.target
	if id != _tracked_part:
		_tracking_s = 0.0
		_tracked_part = id
	var point := Vector2.ZERO
	if id >= 0:
		_tracking_s += delta
		if _tracking_s >= 5.0:
			var cam := get_viewport().get_camera_3d()
			if cam:
				var offset := patch.detector.field.part_pos[id] - patch.global_position
				point = part_bearing(offset, patch.up(), cam.global_basis.x)
	if not point.is_equal_approx(_bearing):
		_bearing = point
		_finder.queue_redraw()


static func part_bearing(offset: Vector3, up: Vector3, camera_right: Vector3) -> Vector2:
	var right := camera_right.slide(up).normalized()
	return Vector2(offset.dot(right), offset.dot(right.cross(up))).normalized()


## Keep rarity on the gauge. Lift darker lettering off the pavement.
static func finder_ink(c: Color) -> Color:
	return c.lerp(Color.WHITE, 0.46) if c.get_luminance() < 0.62 else c


func _draw_finder() -> void:
	var font := _context.get_theme_font("font")
	var w := ceilf(font.get_string_size(_context.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _context.get_theme_font_size("font_size")).x)
	var width := minf(_finder.size.x, w + 68.0)
	var panel := Rect2(roundf((_finder.size.x - width) * 0.5), 1, width, _finder.size.y - 2)
	var ink := finder_ink(_find_ink)
	Hotbar.draw_plate(_finder, panel, 6.0, Hotbar.PANEL, Color(ink, 0.55))
	var y := panel.get_center().y
	# A long translated name may need the entire row. Never draw over it.
	if width >= w + 56:
		CurrencyIcon.draw_token(_finder, "parts", Vector2(panel.position.x + 16, y), 7.5, Color.WHITE)
		var at := Vector2(panel.end.x - 16, y)
		if _bearing != Vector2.ZERO:
			var base := at - _bearing * 3.0
			var side := _bearing.orthogonal() * 5.0
			_finder.draw_polyline(PackedVector2Array([base + side, at + _bearing * 4.0, base - side]), UITheme.CREAM, 2.5, true)
		elif not _find_digging:
			for i: int in 4:
				var h := 4.0 + 3.0 * i
				var lit := _find_fill > i * 0.25
				_finder.draw_rect(Rect2(at.x - 7 + i * 4, y + 6 - h, 2, h), ink if lit else Color(ink, 0.25))
	if _find_digging:
		var left := Vector2(panel.position.x + 10, panel.end.y - 1)
		_finder.draw_line(left, left + Vector2.RIGHT * (width - 20.0) * _find_fill, UITheme.GOLD, 2.5)


func _on_signal(text: String, color: Color, strength: float) -> void:
	_signal_text = text
	_signal_color = color
	_signal_strength = strength


## [v5text] Shared with the survey map (ui/globe_view.gd), so both print the planet % the same way.
## One cleared block should register even in a yard with thousands of cells.
## Keep room for the yard name and never round an unfinished street up to 100%.
static func fmt_area_pct(share: float) -> String:
	var pct := clampf(share, 0.0, 1.0) * 100.0
	if pct > 0.0 and pct < 0.01:
		return "<0.01"
	var precision := 100.0 if pct < 1.0 else (10.0 if pct < 10.0 else 1.0)
	return str(floorf(pct * precision + 1e-8) / precision).trim_suffix(".0")


static func fmt_small_pct(p: float) -> String:
	return _fmt_small_pct(p)


static func _fmt_small_pct(p: float) -> String:
	if p <= 0.0:
		return "0.0000"
	if p < 0.01:
		return "%.4f" % p
	if p < 1.0:
		return "%.3f" % p
	# Match the goal card. The survey must not say 15% one cell early.
	return "%.2f" % (floorf(p * 100.0 + 1e-8) / 100.0)


func _refresh_prompt() -> void:
	if is_instance_valid(_prompt) and is_instance_valid(patch):
		_prompt.text = _prompt_text(prompt_override if prompt_override != "" else _field_prompt(world, patch.prompt))
		_prompt.bill = patch.prompt_bill if prompt_override == "" and not _prompt.text.is_empty() else {}
		if hotbar:
			hotbar.prompt_available = prompt_override == "" and (_prompt.text == "" or patch.prompt == "pick_up")


func _on_hire(_name: String) -> void:
	if patch and _bay_rollout(world, patch.prompt):
		_currency.acknowledge_spend("parts")
		if _signal_text != "" and patch.carried.is_empty() and _watching_wave():
			_context.modulate.a = 0.0


## Stepping away or starting a real dig returns the detector immediately.
func _watching_wave() -> bool:
	return _bay_rollout(world, patch.prompt) and patch.detector != null \
		and patch.detector.digging <= 0.0 and not patch.detector.can_dig()


static func _bay_rollout(yard: Node, kind: String) -> bool:
	if not yard or GameState.stats.get("robots_built", 0) != 1 or kind != TranslationServer.translate("E   open the Bot Bay"):
		return false
	var fleet := yard.get("fleet") as SphereFleet
	return fleet != null and fleet.crew != null and fleet.crew.units.size() == 1 and fleet.crew.units[0].mode == "hello"


## A just-repaired bench is still in reach for the first few pieces.
## Keep the checklist on the scoop and bin until it asks for an upgrade.
static func _field_prompt(yard: Node, kind: String) -> String:
	if kind != "" and yard:
		if kind == TranslationServer.translate("E   Open the workbench"):
			var tut := yard.get("tutorial") as Tutorial
			if tut and tut.step_id() in ["scoop", "dump"]:
				return ""
			if Settings.hud_mode == Settings.HudMode.MINIMAL and Hotbar.radio_active() and _leaving_for_first_hex(yard):
				return ""
		# Keep the interaction itself live while the new crewmate waves.
		if _bay_rollout(yard, kind):
			return ""
	return kind


## Juno's first direction plays as Lumi rounds the bench. Only suppress
## the label on the way out. Stopping or turning back restores it at once.
static func _leaving_for_first_hex(yard: Node) -> bool:
	var ob := yard.get("objectives") as Objectives
	if not ob or ob.target_hex < 0 or ob.situation_to == "bench":
		return false
	if ob.step < 0 or ob.step >= ob.chain.size() or ob.chain[ob.step].get("id") != "hex":
		return false
	var pilot := yard.get("patch") as Patch
	if not pilot or not pilot.is_inside_tree() or not yard.has_method("bench_pos"):
		return false
	var bench: Vector3 = yard.call("bench_pos")
	var away := (pilot.global_position - bench).slide(pilot.up()).normalized()
	var speed: Vector3 = pilot.sphere_motor.hv if pilot.sphere_motor else pilot.velocity
	return speed.dot(away) > 0.25


## Prompt line; the button glyph follows the last input device ("E  interact" / "A  interact").
func _prompt_text(kind: String) -> String:
	var g: String = Settings.glyph("interact")
	match kind:
		# TRANSLATORS: %s is the interact key or pad button glyph (E / A).
		"pick_up": return tr("%s   pick up bale") % g
		"dig": return tr("%s   dig up part") % g
		"shard": return tr("%s   read memory shard") % g
		"seed": return tr("%s   pick up the seed tin") % g
		"place": return tr("%s   set bale down") % g
		"upgrades": return tr("%s   workbench") % g
	if kind.begins_with("E "):
		return g + kind.substr(1)
	if kind.begins_with("~ "):  # [v6crew] a line to read, no key (a robot saying what it is doing)
		return kind.substr(2)
	return ""
