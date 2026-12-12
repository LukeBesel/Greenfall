class_name CurrencyCluster
extends VBoxContainer
## Top-left currency readout: the main currency (Cubes, or the planet's own money) with its thin
## icon, a smooth count-up and its income rate in small muted text. [money] The only other currencies, Parts and Seeds
## (core/currencies.gd), appear only when they change, as a small chip that fades in and out.
## No panel: text with a soft shadow, hairline icons.
## [hudpro] The counter eases to each new amount over a fixed short time (0.3-0.8 s, longer for
## bigger jumps) instead of a long exponential tail; HUD type scale; chip deltas are cream, not
## green (green is for clean ground and plants).

const CHIP_LIFE: float = 3.5
## [money] Chips only for these (cubes are the big readout).
const CHIP_IDS: Array[String] = ["parts"]  # [v13goals] no seeds

var _count: Label
var _rate: Label
var _icon: Control
var _chips: VBoxContainer
var _chip_map: Dictionary = {}  # id -> {node, label, delta_label, delta, left, age}
var _prev: Dictionary = {}
var _shown: float = 0.0
var _from: float = 0.0  # [hudpro] the count-up: from -> _to over _dur
var _to: float = 0.0
var _u: float = 1.0
var _dur: float = 0.5
var _bump: float = 0.0
var _since_cash: float = 99.0
var _warm: float = 1.5
## [first] Cubes still flying into the counter (ui/coin_flight.gd); the readout counts up as they land.
var in_flight: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_icon = Control.new()
	_icon.custom_minimum_size = Vector2(24, 24)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.draw.connect(_draw_icon)
	row.add_child(_icon)
	_count = UITheme.label("0", HudReadable.PX_DISPLAY, UITheme.CREAM)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_count)
	_rate = UITheme.label("", HudReadable.PX_CAPTION, UITheme.MUTED)
	# [hudpro] The rate sits on the counter's baseline (it floated at its middle like a superscript).
	var rate_box := MarginContainer.new()
	rate_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rate_box.size_flags_vertical = Control.SIZE_SHRINK_END
	var hf: Font = HudReadable.font()
	rate_box.add_theme_constant_override("margin_bottom", maxi(0, int(round(hf.get_descent(HudReadable.PX_DISPLAY) - hf.get_descent(HudReadable.PX_CAPTION)))))
	rate_box.add_child(_rate)
	row.add_child(rate_box)
	_chips = VBoxContainer.new()
	_chips.add_theme_constant_override("separation", 3)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chips)
	for id: Variant in GameState.currencies:
		_prev[str(id)] = (GameState.currencies[id] as BigNum).to_float()
	_shown = GameState.get_currency("cubes").to_float()
	_from = _shown
	_to = _shown
	EventBus.currency_changed.connect(_on_currency)
	EventBus.cube_cashed.connect(func(_v: BigNum, _p: Vector3) -> void:
		_bump = 1.0
		_since_cash = 0.0)


## [planets-money] The main readout's glyph is the planet's money (Currencies.local_icon): Verdance
## keeps its cream-and-gold cube; another planet's money rests in its own colour. A cash-in flashes
## gold on every planet.
func _draw_icon() -> void:
	var rest: Color = UITheme.CREAM.lerp(UITheme.GOLD, 0.35) if Currencies.local_is_cubes() else Currencies.local_color()
	HudIcons.draw(_icon, Currencies.local_icon(), _icon.size * 0.5, 11.0, rest.lerp(UITheme.GOLD, _bump), 1.5)


func _on_currency(id: String, amount: BigNum) -> void:
	var v: float = amount.to_float()
	var before: float = float(_prev.get(id, 0.0))
	_prev[id] = v
	if not (id in CHIP_IDS) or _warm > 0.0:
		return
	var d: float = v - before
	if absf(d) < 0.001 or (id == "seeds" and d < 0.0):  # planting: the hotbar's Plant slot counts seeds
		return
	_chip(id, Currencies.have_text(v), d)


func _chip(id: String, amount_text: String, delta: float, note: String = "") -> void:
	var c: Dictionary = _chip_map.get(id, {})
	if c.is_empty() or not is_instance_valid(c["node"]):
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(16, 16)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kind: String = Currencies.icon(id)
		var tint: Color = CurrencyIcon.tint(id)
		ic.draw.connect(func() -> void: HudIcons.draw(ic, kind, ic.size * 0.5, 7.5, Color(tint, 0.9), 1.2))
		hb.add_child(ic)
		var l := UITheme.label("", HudReadable.PX_CAPTION, UITheme.CREAM)
		hb.add_child(l)
		var dl := UITheme.label("", HudReadable.PX_CAPTION, Color(UITheme.CREAM, 0.7))
		hb.add_child(dl)
		hb.modulate.a = 0.0
		_chips.add_child(hb)
		c = {"node": hb, "label": l, "delta_label": dl, "delta": 0.0, "left": CHIP_LIFE, "age": 0.0}
		_chip_map[id] = c
	c["delta"] = float(c["delta"]) + delta
	c["left"] = CHIP_LIFE
	(c["label"] as Label).text = "%s  %s" % [Currencies.short_name(id), amount_text]
	var dv: float = float(c["delta"])
	var dl2: Label = c["delta_label"]
	dl2.text = ("%s%s" % ["+" if dv > 0.0 else "-", Settings.fmt(BigNum.from_float(absf(dv)))]) + (("  " + note) if note != "" else "")
	dl2.add_theme_color_override("font_color", Color(UITheme.CREAM, 0.7) if dv > 0.0 else UITheme.MUTED)


var _demo_t: float = 0.0


func _process(delta: float) -> void:
	_warm = maxf(0.0, _warm - delta)
	if DevHooks.has("money-chips") and _warm <= 0.0:  # [money] screenshots: keep the Parts/Seeds chips up
		_demo_t -= delta
		if _demo_t <= 0.0:
			_demo_t = 2.5
			GameState.add_currency("parts", BigNum.from_float(24))
		for c: Dictionary in _chip_map.values():  # software rendering runs at ~1 fps: keep them up
			c["left"] = CHIP_LIFE + 1.0e6  # (the first frame after loading can be a minute long)
	var cubes: BigNum = GameState.get_currency("cubes")
	var target: float = cubes.to_float()
	if in_flight > 0.0:  # [first]
		target = maxf(_shown if _shown < target else 0.0, target - in_flight)
	if target < 1.0e9:
		if target != _to:  # [hudpro] a new amount: ease to it from where the counter is now
			_from = _shown
			_to = target
			_u = 0.0
			_dur = clampf(0.3 + 0.1 * log(absf(_to - _from) + 1.0) / log(10.0), 0.3, 0.8)
		_u = minf(1.0, _u + delta / _dur)
		var e: float = 1.0 - pow(1.0 - _u, 3.0)  # ease out
		_shown = _to if _u >= 1.0 else lerpf(_from, _to, e)
		_count.text = Currencies.have_text(_shown)  # [v10ui] floored like the card (it rounded: 24 beside 23 / 80)
	else:
		_shown = target
		_to = target
		_u = 1.0
		_count.text = Currencies.have_text(target)
	if is_visible_in_tree():
		Currencies.hud_shows(_shown)
	_bump = maxf(0.0, _bump - delta * 2.5)
	_since_cash += delta
	_count.add_theme_color_override("font_color", UITheme.CREAM.lerp(UITheme.GOLD, 0.6 * _bump))  # a warm touch as cubes land, not a flash
	_icon.queue_redraw()
	var rate: float = GameState.income_rate()
	# [g7] No "+0.43/s" before the first robot: nothing earns by itself until then (the figure was
	# an average of Lumi's own sales and read as income from minute one).
	_rate.text = ("+%s/s" % Settings.fmt(BigNum.from_float(rate))) if rate > 0.0 and float(GameState.stats.get("robots_built", 0)) > 0.0 else ""
	var full: bool = Settings.hud_mode == Settings.HudMode.FULL
	var want: float = 1.0 if full or _since_cash < 6.0 else 0.0
	_rate.modulate.a = move_toward(_rate.modulate.a, want, delta * (4.0 if want > 0.0 else 0.6))
	for id: Variant in _chip_map.keys():
		var c: Dictionary = _chip_map[id]
		var n: Control = c["node"]
		if not is_instance_valid(n):
			_chip_map.erase(id)
			continue
		c["age"] = float(c["age"]) + delta
		c["left"] = float(c["left"]) - delta
		n.modulate.a = minf(clampf(float(c["age"]) / 0.25, 0.0, 1.0), clampf(float(c["left"]) / 0.7, 0.0, 1.0))
		if float(c["left"]) <= 0.0:
			n.queue_free()
			_chip_map.erase(id)


## Number of visible chips (tests).
func chip_count() -> int:
	return _chip_map.size()


## [first] Screen point the flying coins aim at (the cube icon).
func icon_center() -> Vector2:
	return _icon.get_global_rect().get_center()


## [first] One flying coin arrived: release its share and give the icon a pop.
func land(amount: float) -> void:
	in_flight = maxf(0.0, in_flight - amount)
	_bump = 1.0
	_since_cash = 0.0
