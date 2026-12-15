class_name BenchKit
extends RefCounted
## [ui2] Shared pieces for the workbench tabs so every tab reads the same: one card style, one
## title / body size, a big primary button, a cost row with the currency icons (muted when short),
## and "spot" pips (crew spots, Mk steps, hub levels).

## [machines] The painted-hardware look (ui/machine_kit.gd, docs/MACHINE_SCREENS.md): the old
## holo names stay so every screen built on them changes with it. HOLO is plain cream ink now (cyan
## is Lumi's alone), OK is the olive "done / yours", SHORT the red "can't".
const HOLO: Color = MachineKit.CREAM
const GLASS: Color = MachineKit.STEEL_DOWN
const OK: Color = MachineKit.OLIVE
const TITLE_SIZE: int = 24
const BODY_SIZE: int = 17
const SMALL_SIZE: int = 15
const BTN_SIZE: int = 19
const BTN_H: float = 50.0
const CARD_BG: Color = MachineKit.STEEL_DOWN
const SHORT: Color = Color("#ee8f7a")  # [machines] MachineKit.RED, lifted so it reads on the HUD halo too (test_contrast)
const CYAN: Color = MachineKit.MUTED


## A flat painted field with a hairline (was a glass panel with a glow): `border` keeps its hue at
## a quiet strength, `glow` is ignored (nothing glows on a machine screen).
static func holo(border: Color = Color(HOLO, 0.32), bg: Color = CARD_BG, _glow: float = 0.5, radius: int = 10, pad: int = 14) -> StyleBoxFlat:
	var edge := Color(border, minf(border.a, 0.35)) if border.a > 0.0 else Color(0, 0, 0, 0)
	return MachineKit.fill(bg, mini(radius, MachineKit.RADIUS), pad, edge)


## A card: [PanelContainer, VBoxContainer body]. `accent` tints the hairline.
static func card(accent: Color = MachineKit.SEAM, min_w: float = 0.0) -> Array:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", holo(accent, CARD_BG, 0.0, 4, 14))
	pc.custom_minimum_size = Vector2(min_w, 0)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	return [pc, vb]


static func set_accent(pc: PanelContainer, accent: Color, bg: Color = CARD_BG) -> void:
	pc.add_theme_stylebox_override("panel", holo(accent, bg, 0.0, 4, 14))


static func title(text: String, col: Color = MachineKit.CREAM) -> Label:
	return MachineKit.heading(text, TITLE_SIZE, col)


static func body(text: String, col: Color = MachineKit.MUTED, size: int = BODY_SIZE) -> Label:
	var l: Label = MachineKit.text(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 120
	return l


## A small caps heading, e.g. "NEXT LEVEL".
static func caps(text: String, col: Color = MachineKit.MUTED) -> Label:
	return MachineKit.eyebrow(text, col)


## The one main action: amber paint, dark ink (MachineKit.primary); steel when it can't be pressed.
static func big_button(text: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, BTN_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	MachineKit.primary(b)
	b.add_theme_font_size_override("font_size", BTN_SIZE)
	return b


## Pass to style_action for the one amber action of a panel.
const PRIMARY: Color = MachineKit.AMBER


## Button style by meaning: the OK / amber colours are the main action, anything else is quiet.
static func style_action(b: Button, col: Color) -> void:
	if col == OK or col == PRIMARY or col == UITheme.GOLD:
		MachineKit.primary(b)
	else:
		MachineKit.quiet(b)


## A quieter secondary button (same height as big_button).
static func soft_button(text: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, BTN_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	MachineKit.quiet(b)
	b.add_theme_font_size_override("font_size", BTN_SIZE - 1)
	return b


static func spacer(h: float = 0.0, expand: bool = false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


## The rocket pad and system map quote the same exact amounts as the bench.
static func flight_price(cost: Dictionary) -> CostRow:
	var row := CostRow.new(20, 14)
	row.set_cost(cost)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.tooltip_text = Currencies.cost_text(cost, 1.0, true)
	row.accessibility_name = row.tooltip_text
	return row


## Exact price in the local currency and Parts with their icons. Amounts the player
## can't afford yet are muted. set_cost({}) shows `free_text`.
class CostRow extends HBoxContainer:
	var px: float = 22.0
	var font_size: int = 20
	var settled := false  # Past payments remain legible even after the wallet runs low.
	var show_missing: bool = false  # [g7] "35 need 35" said it twice; the line above the button says "Need 35 more cubes."
	var _sig: String = ""

	func _init(p_px: float = 22.0, p_font: int = 20) -> void:
		px = p_px
		font_size = p_font
		add_theme_constant_override("separation", 6)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## A protected reserve raises the wallet threshold without raising the price.
	func set_cost(cost: Dictionary, free_text: String = "", required: Dictionary = {}) -> void:
		var f: Dictionary = Currencies.fold(cost)
		var thresholds := f if required.is_empty() else Currencies.fold(required)
		var funded := {}
		var bits: Array[String] = []
		for id: String in Currencies.IDS:
			var v: float = float(f.get(id, 0.0))
			if v > 0.0:
				var due := float(thresholds.get(id, v))
				funded[id] = settled or GameState.can_afford(id, BigNum.from_float(due))
				var state := "ok" if funded[id] else "short"
				if not funded[id] and show_missing:
					state = str(Currencies.missing(id, due))
				bits.append("%s=%s:%s" % [id, str(v), state])
		var sig: String = ",".join(bits) + "|" + free_text
		if sig == _sig:
			return
		_sig = sig
		for c: Node in get_children():
			remove_child(c)
			c.queue_free()
		var any: bool = false
		for id: String in Currencies.IDS:
			var v: float = float(f.get(id, 0.0))
			if v <= 0.0:
				continue
			if any:
				var gap := Control.new()
				gap.custom_minimum_size = Vector2(10, 0)
				add_child(gap)
			any = true
			var ok: bool = funded[id]
			add_child(CurrencyIcon.new(id, px, CurrencyIcon.tint(id) if ok else MachineKit.MUTED))
			var l: Label = MachineKit.text(Currencies.exact_text(Currencies.price_units(v)), font_size, MachineKit.CREAM if ok else MachineKit.MUTED, MachineKit.head_font())
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			add_child(l)
			if not ok and show_missing:  # [ui2] say what's missing, not just "red"
				var ml: Label = MachineKit.text(TranslationServer.translate("need %s") % Currencies.missing_text(id, float(thresholds.get(id, v))), maxi(font_size - 4, 12), MachineKit.RED)
				ml.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				add_child(ml)
		if not any and free_text != "":
			add_child(MachineKit.text(free_text, font_size - 2, MachineKit.MUTED))


## A row of spot pips: `filled` of `total` lit in `col`, the rest hollow. Round (crew spots) or
## bar-shaped (steps).
class Pips extends Control:
	var total: int = 3
	var filled: int = 0
	var col: Color = UITheme.GOLD
	var bars: bool = false
	var pip: float = 14.0
	## [g7] One compact level readout for any ladder length: the level's number and a short bar.
	var meter: bool = false
	const METER_W: float = 22.0

	func _init(p_total: int = 3, p_bars: bool = false, p_col: Color = UITheme.GOLD) -> void:
		bars = p_bars
		col = p_col
		set_counts(0, p_total)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func set_counts(p_filled: int, p_total: int) -> void:
		if p_filled == filled and p_total == total and custom_minimum_size.x > 0.0:
			return
		filled = p_filled
		total = maxi(p_total, 0)
		var w: float = (pip * (2.2 if bars else 1.0) + 7.0) * total
		if meter:
			w = METER_W + 20.0
		custom_minimum_size = Vector2(maxf(w, 1.0), pip + 4.0)
		queue_redraw()

	func _draw() -> void:
		if meter:
			var font: Font = get_theme_default_font()
			var cy: float = size.y * 0.5
			draw_string(font, Vector2(0, cy + 5.0), str(filled), HORIZONTAL_ALIGNMENT_RIGHT, 15.0, 14, col)
			var track := Rect2(20.0, cy - 2.0, METER_W, 4.0)
			draw_rect(track, Color(col, 0.22))
			if total > 0 and filled > 0:
				draw_rect(Rect2(track.position, Vector2(METER_W * clampf(float(filled) / float(total), 0.0, 1.0), 4.0)), col)
			return
		var step: float = pip * (2.2 if bars else 1.0) + 7.0
		for i: int in total:
			var on: bool = i < filled
			var x: float = i * step
			if bars:
				var r := Rect2(x, 2.0 + pip * 0.25, pip * 2.2, pip * 0.5)
				if on:
					draw_rect(r, col)
				else:
					draw_rect(r, Color(MachineKit.FAINT, 0.9), false, 1.0)
			else:
				var c := Vector2(x + pip * 0.5, 2.0 + pip * 0.5)
				if on:
					draw_circle(c, pip * 0.5, col, true, -1.0, true)
				else:
					draw_arc(c, pip * 0.5 - 0.6, 0.0, TAU, 20, Color(MachineKit.FAINT, 0.9), 1.2, true)


## A drawn HudIcons glyph as a Control (role icons on the robot cards, etc.).
class Glyph extends Control:
	var kind: String = "cube"
	var col: Color = UITheme.GOLD
	var w: float = 1.8

	func _init(p_kind: String, p_px: float = 44.0, p_col: Color = UITheme.GOLD) -> void:
		kind = p_kind
		col = p_col
		custom_minimum_size = Vector2(p_px, p_px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:  # [machines] the bare painted glyph: no circle behind it
		var r: float = minf(size.x, size.y) * 0.5
		HudIcons.draw(self, kind, size * 0.5, r * 0.7, col, w)
