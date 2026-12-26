class_name HUD
extends CanvasLayer
## In-game HUD. Sleek and sparse: thin type, hairlines, soft glass, no heavy boxes.
##   top-left      main currency (Cubes) with a count-up and rate; other currencies as brief chips
##                 (ui/currency_cluster.gd)
##   top-right     district line (fades when unchanged) and the compact goal tracker with the
##                 restart checklist (ui/goals_panel.gd; Juno's Goals page expands it)
##   bottom-centre hotbar with the Lumi Level bar above and the hopper gauge below (ui/hotbar.gd);
##                 above it the interact prompt and a contextual readout (hex %, part signal,
##                 carried bales) that only shows while relevant
##   bottom-left   one notification stack for toasts, achievements and story lines (ui/notify_stack.gd)
##   bottom-right  key hints in a readable pill (ui/key_hints.gd): the first minutes or Full mode [onboard]
## Settings.hud_mode: FULL (no auto-fade), MINIMAL (default: extras fade after a few seconds without
## change), HIDDEN (only prompts and notifications).
## [hudpro] Every corner keeps HudReadable.SAFE from the screen edge and, on screens wider than
## 16:9, sits inside a centred 16:9 frame (_safe); sizes come from HudReadable's type scale.
## Public API kept for callers: show_toast(text, kind), visible, patch, world. New: notify(),
## set_core_charge(f) (Bloom Core ring by the level bar), hotbar, goals.

const FADE_AFTER_S: float = 6.0
# At 720p, leave 39 px for one location row and 2 px for the divider.
# The row's own minimum height is unreliable before its first layout.
const TASK_H_WITH_LOCATION := 130.0
const CONTEXT_HOLD_S: float = 3.0
const NOTIFY_LIFT: int = 250
## Over the safe margin: the prompt above the dock (168 px from the bottom), and key hints without room beside it.
const PROMPT_OVER_DOCK: float = 144.0
const HINTS_OVER_DOCK: float = 150.0
const BASE_NAME_S: float = 5.0  # how long the base's name stands under Lumi after he comes home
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
var _plate_skin := ""
var _plate_style: Variant
var _currency: CurrencyCluster
var _district: VBoxContainer
const PinnedGoal := preload("res://ui/pinned_goal.gd")
var _pinned: PanelContainer  # the goal the player pinned at a bench
var _district_card: PanelContainer  # [v7look] the glass card around the base / planet lines
var _field_label: Label
var _field_bar: Control
var _field_frac: float = 0.0
var _planet_label: Label
var _relay_label: Label  # [onboard] the Signal Tower's relay signal: how well WREN can reach Lumi
var _prompt: WorldPrompt
var _prompt_plate: Control
var _plate_box: StyleBoxFlat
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
var _notify: NotifyStack
var _hints: KeyHints  # [onboard] was a 12 px muted label
var _goals_panel: GoalsPanel  # legacy name (same node as `goals`)
var _district_sig: String = ""
var _district_idle: float = 0.0
var _context_sig: String = ""
var _context_idle: float = 99.0
var _top_left: MarginContainer
var _top_right: MarginContainer
var _hints_give: float = 1.0  # [v7look] 0 while WREN's bar overlaps the key-hint pill
var _prompt_mc: MarginContainer  # [v8bot] the interact prompt and hex readout (hidden in the Command view)
var _hints_mc: MarginContainer  # [v7look] lifted over the hotbar's readouts on narrow screens
var _hold_corner_s: float = 0.0
var _hold_all := false
var _card_s: float = 0.0  # the goal card was asked for: it shows for this long with the HUD hidden too
var _renewal := false
var _bottom: Control
var _scrims: Control
var _safe: Control  # [hudpro] the corners' frame: the full screen, or a centred 16:9 part of an ultrawide one
var _field_value: Label  # [hudpro] the base card's rows as name / value columns
var _planet_value: Label
var _relay_value: Label
var _field_shown: float = 0.0  # the bar eases to _field_frac
var _grow: float = 1.0  # HUD size: how much larger the corners, the prompt and the key hints are drawn
var _drawn: float = 1.0  # the same for the dock, which is drawn whole (ReadableUI.drawn())
var _goals_top: int = HudReadable.SAFE  # px from the top of the screen to the goal card
var _hints_top: float = INF  # px from the top of the screen to the key hints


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


## The screen that still lies over the game although another one just said it closed (a screen opened
## from it, or one that opened before the first had gone). The HUD waits for it too.
var _cover: Variant = null


func _on_modal(open: bool) -> void:
	_cover = null if open else open_screen(get_tree())
	var on: bool = not open and _cover == null
	# The Bay can close between process frames. Refresh before bringing the
	# old interaction back on screen, including on that very first frame.
	if on:
		_refresh_prompt()
	_root.visible = on
	# The compass and the goal marker are drawn on layers of their own (story/waypoint.gd). They go and
	# come back with the HUD: under Juno's pages, the telescope and the map they stayed.
	for g: Node in get_tree().get_nodes_in_group("guide_3d"):
		for c: Node in g.get_children():
			if c is CanvasLayer:
				(c as CanvasLayer).visible = on


## True while a full screen lies over the game: nothing of the HUD shows.
func covered() -> bool:
	return is_node_ready() and not _root.visible


## A full screen that is open now, or null. Juno's bar is none: his goals page is the HUD's own card.
static func open_screen(tree: SceneTree) -> CanvasLayer:
	for n: Node in tree.root.find_children("*", "CanvasLayer", true, false):
		if n is CanvasLayer and not n is JunoHub and _is_up(n):
			return n
	return null


static func _is_up(n: Node) -> bool:
	if n.is_queued_for_deletion():
		return false
	return n.get("is_open") == true or (n.has_meta("shut") and not n.has_meta("closing"))  # the Locker (LockerPanel.open_overlay)


## Closed without a word (the globe after a flight, the Locker one line later): the HUD comes back.
func _check_cover() -> void:
	if typeof(_cover) == TYPE_NIL:
		return
	if not is_instance_valid(_cover) or not _is_up(_cover as Node):
		EventBus.ui_modal_changed.emit(false)  # and the message bar and the event card with it


## `c` is drawn larger from this point of its own box (0..1 each way): the corner of the screen it
## stands in. UIAudit.rect_of counts a scale set this way (a button's focus swell is left out).
static func grow_from(c: Control, at: Vector2) -> void:
	c.set_meta(&"hud_scaled", true)
	c.pivot_offset = c.size * at
	c.resized.connect(func() -> void: c.pivot_offset = c.size * at)


## Draws a corner `s` times larger. Its margins are inside it, so they are divided by the same.
static func _size_corner(mc: MarginContainer, s: float, top: float = HudReadable.SAFE, bottom: float = HudReadable.SAFE) -> void:
	mc.scale = Vector2.ONE * s
	var px: Dictionary = {"margin_left": HudReadable.SAFE, "margin_right": HudReadable.SAFE, "margin_top": top, "margin_bottom": bottom}
	for side: String in px:
		var m: int = roundi(float(px[side]) / s)
		if mc.get_theme_constant(side) != m:
			mc.add_theme_constant_override(side, m)


## HUD size, applied when it (or the text size or interface scale it is held against) changes.
func _fit_scale() -> void:
	var s: float = Settings.hud_factor()
	var g: float = ReadableUI.drawn()
	if s == _grow and g == _drawn:
		return
	_grow = s
	_drawn = g
	_size_corner(_top_left, s)
	_size_corner(_top_right, s, _goals_top)
	_size_corner(_notify.get_parent() as MarginContainer, s, HudReadable.SAFE, NOTIFY_LIFT * s)
	_prompt_mc.scale = Vector2.ONE * s
	_prompt_mc.add_theme_constant_override("margin_bottom", _prompt_rest() + int(round(_prompt_lift)))
	hotbar.scale = Vector2.ONE * g
	for scrim: Control in _scrims.get_children():
		scrim.scale = Vector2.ONE * s


## The prompt's place over the dock, in its own px.
func _prompt_rest() -> int:
	return roundi((HudReadable.SAFE + PROMPT_OVER_DOCK * _drawn) / _grow)


## The room for the top-right cards above the key hints.
func _corner_room() -> float:
	return minf(_hints_top - 10.0, _safe.size.y - HudReadable.SAFE) - _goals_top


## Large HUD: a tall stack (Juno's Goals page) is drawn only as large as fits above the key hints.
func _fit_corner() -> void:
	if _grow <= 1.0:
		return
	var tall: float = (_top_right.get_child(0) as Control).get_combined_minimum_size().y
	var s: float = _grow
	if tall * s > _corner_room():
		s = maxf(1.0, floorf(_corner_room() / tall * 100.0) / 100.0)
	_size_corner(_top_right, s, _goals_top)


## Too tall even at its normal size (large text): the location card gives its place up.
func _corner_full() -> bool:
	if _drawn <= 1.0:
		return false
	var tall: float = goals.get_combined_minimum_size().y + _district_card.get_combined_minimum_size().y + 4.0
	if _pinned.visible:
		tall += _pinned.get_combined_minimum_size().y
	return tall > _corner_room()


## The key hints beside the dock (or just over it where there is no room): the pill is one row, and is
## drawn no larger than the room there.
func _fit_hints() -> void:
	var vw: float = _safe.size.x
	var hb_right: float = vw * 0.5 + Hotbar.band_half_w()  # the STREAK / hex readouts end about here
	var room: float = vw - HudReadable.SAFE - hb_right - 8.0  # beside the hotbar's right readouts
	_hints.cap_w = maxf(room / _grow, 90.0)  # one row: smaller, then key caps only, to fit (KeyHints.compact)
	var s: float = clampf(room / maxf(_hints.size.x, 1.0), 1.0, _grow)
	var lifted: bool = vw - HudReadable.SAFE - _hints.size.x * s < hb_right  # still too wide (a very narrow screen): over the band
	if lifted:
		s = _grow
	var up: float = HudReadable.SAFE + (HINTS_OVER_DOCK * _drawn if lifted else 0.0)  # just over the hotbar band
	_size_corner(_hints_mc, s, HudReadable.SAFE, up)
	_hints_top = _safe.size.y - up - _hints.size.y * s if Settings.show_control_hints else INF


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
	grow_from(mc, Vector2(mc.anchor_left, mc.anchor_top))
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
		grow_from(tr_, Vector2(tr_.anchor_left, tr_.anchor_top))
		_scrims.add_child(tr_)


func _build_top_left() -> void:
	_top_left = _margin(Control.PRESET_TOP_LEFT)
	_currency = CurrencyCluster.new()
	_top_left.add_child(_currency)


## The goal card moves down by `px`, under Juno's tabs.
func lower_goals(px: float) -> void:
	_goals_top = maxi(HudReadable.SAFE, int(px))
	_size_corner(_top_right, _top_right.scale.x, _goals_top)


func _build_top_right() -> void:
	_top_right = _margin(Control.PRESET_TOP_RIGHT)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_right.add_child(vb)
	_district_card = PanelContainer.new()
	ObjectiveCard.quiet_frame(_district_card)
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
	_pinned = PinnedGoal.new()
	_pinned.set("world", world)
	vb.add_child(_pinned)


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
	_district_card.visible = not brief and (details or not goals.visible or goals.get_combined_minimum_size().y <= TASK_H_WITH_LOCATION) \
		and not (details and _corner_full())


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
	hotbar.set_meta(&"hud_scaled", true)
	hotbar.pivot_offset = Vector2(sz.x * 0.5, sz.y - 6.0)  # the middle of its lowest line
	# Prompt and contextual readout, just above the level bar.
	var mc: MarginContainer = _margin(Control.PRESET_CENTER_BOTTOM, 0)
	_prompt_mc = mc  # [v8bot]
	mc.add_theme_constant_override("margin_bottom", _prompt_rest())  # [v3clear] above the level bar (the hex line sat on it)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_child(vb)
	_prompt = WorldPrompt.make(HudReadable.PX_TITLE, UITheme.CREAM)  # [prompts] key badge + words, fades (ui/world_prompt.gd)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_prompt)
	# [h4] "Open the workbench" lies across the scale's glowing border at every visit, "set bale down"
	# across the orange bin: a quiet dark strip behind the words, drawn again only when they are.
	_prompt_plate = Control.new()
	_prompt_plate.show_behind_parent = true
	_prompt_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_plate.draw.connect(_draw_prompt_plate)
	_prompt.add_child(_prompt_plate)
	_prompt.draw.connect(_prompt_plate.queue_redraw)
	hotbar.press_prompt = _prompt
	_context = UITheme.label("", HudReadable.PX_BODY, CONTEXT_COLOR)  # [onboard] 13 px muted was hard to read
	_context.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_context.custom_minimum_size = Vector2(360, 32)
	_context.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_context.clip_text = true  # [vqa] one short phrase; never wider than the hotbar area
	_context.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_context.modulate.a = 0.0
	vb.add_child(_context)


func _build_notify() -> void:
	var mc: MarginContainer = _margin(Control.PRESET_BOTTOM_LEFT)
	# [vqa] Sits above the hotbar / level-bar band (bottom 150 px), never beside it.
	mc.add_theme_constant_override("margin_bottom", NOTIFY_LIFT)  # [onboard] above WREN's subtitle band too: no overlap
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


## "Show me the way": the goal card fades in again. With HUD: Hidden it stays for `s` seconds.
func show_goal_card(s: float) -> void:
	_card_s = s
	_apply_mode()
	if goals and goals.objective:
		goals.objective.show_again()


## [g7] True while everything steps aside for a base's arrival title (the event banner asks).
func all_held() -> bool:
	return _hold_all and _hold_corner_s > 0.0


## [v7look] The top-right cards' rect while they show (alpha over 0.1), else an empty rect (tools/ui_audit_run.gd).
func corner_rect() -> Rect2:
	if not _top_right.is_visible_in_tree() or _top_right.modulate.a <= 0.1:
		return Rect2()
	var r := Rect2()
	for c: Control in [_district_card, goals, _pinned]:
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
	if JunoHub.inset > 0.0:  # Juno's tabs have the top: the heading tape rests
		panels.append(Rect2(0.0, 0.0, _root.size.x, JunoHub.inset))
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
	# [home-badge] The home badge (story/waypoint.gd) is a guide panel too, so receipts and cues keep off it.
	var ob: Variant = world.get("objectives") if world else null
	if ob is Objectives and is_instance_valid((ob as Objectives).waypoint):
		var route: Rect2 = (ob as Objectives).waypoint.route_rect()
		if route.has_area():
			panels.append(route)
		var home: Rect2 = (ob as Objectives).waypoint.home_rect()
		if home.has_area():
			panels.append(home)
	return panels


func _apply_mode() -> void:
	_fit_scale()
	var hidden: bool = Settings.hud_mode == Settings.HudMode.HIDDEN
	_top_left.visible = not hidden
	_scrims.visible = not hidden
	_top_right.visible = not hidden or _card_s > 0.0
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
	if "{" in text:  # [v9d] key names follow the player's binding ({interact} -> [E] / [A])
		text = Objectives.glyphs(_bare_keys(tr(text)))
	if not Subtitles.post(text, kind):
		_notify.push(text, kind)


## A key stands in its own brackets, so a line that also puts it in parentheses, "({open_juno})",
## read "([K])". Drops the parentheses, in every language.
static func _bare_keys(text: String) -> String:
	return RegEx.create_from_string("[(（](\\{[a-z0-9_]+\\})[)）]").sub(text, "$1", true)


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
		if site == 0 and orb.globe and patch and patch.is_inside_tree() and Bellford.active():
			var cell := orb.globe.grid.cell_at(patch.global_position.normalized())
			var bank := Bellford.progress_at(orb.globe.grid, cell)
			if not bank.is_empty():
				var parts := split_line(_base_lines.field)
				_base_lines.frac = bank.frac
				_base_lines.field = tr("%s   %s%% CLEAN") % [parts[0] + "\n" + str(bank.name).to_upper(), fmt_area_pct(bank.frac)]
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


## The plates' underline is Lumi's own light: draw it again when the player changes the look.
func _match_look() -> void:
	var style: Variant = GameState.flags.get("lumi_style")
	var skin := Designs.current()
	if skin != _plate_skin or not is_same(style, _plate_style):
		_plate_skin = skin
		_plate_style = style
		get_tree().call_group(ObjectiveCard.QUIET, "queue_redraw")


func _process(delta: float) -> void:
	_check_cover()
	_fit_safe()
	_fit_scale()
	_match_look()
	_pinned.call("tick", delta)
	_lift_laid = _prompt_lift  # [hud2] set last frame, laid out since: the prompt's rect shows it now
	if _prompt is WorldPrompt:  # [hud2] a long prompt wraps inside the safe frame, never past it
		(_prompt as WorldPrompt).max_w = maxf(WorldPrompt.MIN_COLUMN, (_safe.size.x - 2.0 * HudReadable.SAFE) / _grow)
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
		var field_was: float = _field_shown
		_field_shown = _field_frac if absf(_field_shown - _field_frac) < 0.001 else lerpf(_field_shown, _field_frac, clampf(delta * 6.0, 0.0, 1.0))  # [hudpro] eases, no snap
		if _field_shown != field_was:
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
	if get_viewport().get_visible_rect().size.y < 500.0 and goals and goals.objective and goals.objective.visible:
		dwant = 0.0  # [v9d] a short screen (large UI scale): the objective card has the corner to itself
		_district_card.modulate.a = 0.0
	_district_card.modulate.a = move_toward(_district_card.modulate.a, dwant, delta * (3.0 if dwant > 0.0 else 0.6))
	# [v7look] a big moment (a base's arrival title) has the screen: the top-right cards step aside
	_hold_corner_s = maxf(_hold_corner_s - delta, 0.0)
	if _card_s > 0.0:
		_card_s -= delta
		if _card_s <= 0.0:
			_apply_mode()
	# [v7look] On a narrow screen (960 wide, or UI 1.5) the key-hint pill ran over the hotbar's right
	# readouts (STREAK, the hex count): it wraps to two rows beside them; only if even that is too
	# wide does it sit just above the hotbar band.
	if _hints_mc and _hints and hotbar:
		_fit_hints()
		_fit_corner()
	var orb: Variant = world.get("orbit") if world else null  # and the Command view, with its own card and hints
	var in_cmd: bool = orb is SliceOrbit and (orb as SliceOrbit).cam != null and (orb as SliceOrbit).cam.view == "command"
	_top_right.modulate.a = move_toward(_top_right.modulate.a, 0.0 if _hold_corner_s > 0.0 or in_cmd else 1.0, delta * 4.0)
	# [v8bot] Owner: the Command view showed the hotbar, the level bar, "HEX CLEAN" and "E pet
	# Pepper" over its own card. Lumi stands still there: her play HUD steps aside.
	var bottom_out := all_held() or in_cmd
	# The last block belongs to the entire crew. Give the planet its
	# moment even if a delivery comes in while Lumi is beside the ship.
	_top_left.modulate.a = move_toward(_top_left.modulate.a, 0.0 if _renewal and all_held() else 1.0, delta * 4.0)
	# At a large interface Juno's bar of tabs reaches the corner: it cut through the cube counter.
	var juno := JunoHub.of(world) if world else null
	_currency.visible = not (juno and juno.is_open and juno._bar.get_global_rect().intersects(_currency.get_global_rect()))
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


## One context line: a carried bale first, then the ground under the scoop.
## Keep cleaning progress in the dock.
func _update_context(delta: float, minimal: bool) -> void:
	var text: String = ""
	var h: int = patch.focus_hex()
	var at_base: bool = h >= 0 and world != null and world.field.hex_hub[h] != 0
	# Let the scoop, bin and bale pickup take priority over the base name.
	var working: bool = minimal and (patch._scoop_busy > 0.0 or patch.compartment.pending > 0.0 \
		or patch._cubing > 0.0 or patch.prompt == "pick_up" or (patch.compartment.fill > 0.0 and Pace.dump_allowed()))
	# Use the space just above the single-tool dock for local progress.
	# The world-space line stays available for a carried bale.
	var docked: bool = h >= 0 and world != null and not at_base and AutoGrow.on()
	var hex_text := "" if docked or (working and at_base) else _ground_line()
	hotbar.ground_status = ""
	hotbar.ground_clean = false
	if not patch.carried.is_empty():
		text = tr("CARRYING %d/%d") % [patch.carried.size(), patch.carry_cap()]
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
	_context.text = text
	# [onboard] Always on (playtest 2: "always show the % of the hex I'm standing in"); it only
	# brightens for a few seconds after a change.
	var want: float = (1.0 if (_context_idle < CONTEXT_HOLD_S or not patch.carried.is_empty()) else 0.8) if text != "" else 0.0
	if hotbar.celebrating():
		want = 0.0
	# [v10base] Play-tester item 22: by the rocket the prompt, the base's name and a WREN line sat
	# on one spot. On the base's ground the name gives way while there is something to press.
	# [h4] And it is news only on arrival: it stood under Lumi for the whole opening, across the yard's props.
	if text == hex_text and at_base and (_prompt.text.strip_edges() != "" or _context_idle > BASE_NAME_S):
		want = 0.0
	var bar_up: Subtitles = Subtitles.current if is_instance_valid(Subtitles.current) else null
	if bar_up and bar_up.current_text() != "":
		want = 0.0
	_context.modulate.a = move_toward(_context.modulate.a, want, delta * (4.0 if want > 0.0 else 1.2))
	# [g7] The message bar and this line share the spot under Lumi: the line fades over 0.8 s but
	# the bar is up in 0.15 s, so WREN's words lay across "LANDING YARD  BASE". It goes at once
	# while the bar is drawn (and between a line's chunks, when current_text() is briefly empty).
	if bar_up and bar_up.pill() and bar_up.pill().is_visible_in_tree() and bar_up.pill().modulate.a > 0.02 and not bar_up.hushed():
		_context.modulate.a = 0.0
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
	var under: int = _prompt_rest() + int(round(_prompt_lift))
	if _prompt_mc.get_theme_constant("margin_bottom") != under:  # setting it lays the prompt out again
		_prompt_mc.add_theme_constant_override("margin_bottom", under)
	if not _home_fade:
		_prompt.self_modulate.a = move_toward(_prompt.self_modulate.a, 1.0, delta * 8.0)
	_prompt_plate.self_modulate.a = _prompt.self_modulate.a


func _draw_prompt_plate() -> void:
	if _prompt._alpha <= 0.0 or _prompt.shown.is_empty() or _prompt.press_painter.is_valid():
		return
	if _plate_box == null:
		_plate_box = StyleBoxFlat.new()
		_plate_box.set_corner_radius_all(5)
	_plate_box.bg_color = Color(0.02, 0.055, 0.075, 0.6 * _prompt._alpha)
	var wide: float = maxf(_prompt._box_w, _prompt.content_width())
	_prompt_plate.draw_style_box(_plate_box, Rect2((_prompt.size.x - wide) * 0.5, 0.0, wide, _prompt.size.y).grow_individual(9.0, 3.0, 9.0, 3.0))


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
		return "0"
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
			# The beetle tip gives its line up, as the empty one did, and so does a line that only tells something.
			hotbar.prompt_available = prompt_override == "" and (_prompt.text == "" or patch.prompt in ["", "pick_up"] or patch.prompt.begins_with("~ "))


func _on_hire(_name: String) -> void:
	if patch and _bay_rollout(world, patch.prompt):
		_currency.acknowledge_spend("parts")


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
	if kind == "" and yard:  # nothing to use: a scrap beetle in reach. Not in Patch.prompt, which would take the jump button.
		var sites := OrbitSites.of(yard)
		var beetles: Node = sites.get_node_or_null("ScrapBeetles") if sites else null
		return str(beetles.get("tip")) if beetles else ""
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
		"shard": return tr("%s   read memory shard") % g
		"seed": return tr("%s   pick up the seed tin") % g
		"place": return tr("%s   set bale down") % g
		"upgrades": return tr("%s   workbench") % g
	if kind.begins_with("E "):
		return g + kind.substr(1)
	if kind.begins_with("~ "):  # [v6crew] a line to read, no key (a robot saying what it is doing)
		return kind.substr(2)
	return ""
