class_name CurrencyCluster
extends VBoxContainer
## Keep the Parts balance visible beside the cube counter. Finds briefly
## replace the plain balance with a receipt showing the same balance and gain.

const FIRST_BALE_BONUS := "first_crew_notes"
const CHIP_LIFE: float = 3.5
const ORDER_HOLD := 1.5
## Large enough to tell the cube's plates and the gear's teeth apart.
const CUBE_PX := 40.0
const PARTS_PX := 30.0
## Smaller digits beside the artwork (Lucas, 22 Dec).
const COUNT_PX := 22
const PARTS_COUNT_PX := 17
## [money] Chips only for these (cubes are the big readout).
const CHIP_IDS: Array[String] = ["parts"]  # [v13goals] no seeds

var _count: Label
var _rate: Label
var _icon: Control
var _parts_frame: PanelContainer
var _parts_icon: CurrencyIcon
var _parts_count: Label
var _chips: VBoxContainer
var _chip_map: Dictionary = {}  # id -> {node, icon, label, delta_label, delta, left, age, turn}
var _prev: Dictionary = {}
var _shown: float = 0.0
var _from: float = 0.0  # [hudpro] the count-up: from -> _to over _dur
var _to: float = 0.0
var _u: float = 1.0
var _dur: float = 0.5
var _bump: float = 0.0
var _since_cash: float = 99.0
var _source_label: String = ""
var _warm: float = 1.5
## [first] Cubes still flying into the counter (ui/coin_flight.gd); the readout counts up as they land.
var in_flight: float = 0.0
## Found Parts still flying in. They are in the wallet already; only the readout waits for them.
var parts_in_flight: float = 0.0
var _bump_before := -1.0  # the glow before this frame's gain, for a gain that turns out to fly in


## Keep the two token centres on the same axis even though the gear is smaller.
static func _wallet_frame(icon_width: float) -> PanelContainer:
	var bezel := PanelContainer.new()
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ObjectiveCard.quiet_frame(bezel)
	var pad := bezel.get_theme_stylebox("panel")
	pad.content_margin_top = 2
	pad.content_margin_bottom = 2
	pad.content_margin_left = 26.0 - icon_width * 0.5
	return bezel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon = Control.new()
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.custom_minimum_size = Vector2(CUBE_PX, CUBE_PX)
	var bezel := _wallet_frame(_icon.custom_minimum_size.x)
	add_child(bezel)
	bezel.add_child(row)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.draw.connect(_draw_icon)
	row.add_child(_icon)
	_count = UITheme.label("0", COUNT_PX, UITheme.CREAM)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_count)
	_rate = UITheme.label("", HudReadable.PX_BODY, gain_color())
	_rate.add_theme_font_override("font", UITheme.face("semibold"))
	# [hudpro] The rate sits on the counter's baseline (it floated at its middle like a superscript).
	var rate_box := MarginContainer.new()
	rate_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rate_box.size_flags_vertical = Control.SIZE_SHRINK_END
	var hf: Font = HudReadable.font()
	rate_box.add_theme_constant_override("margin_bottom", maxi(0, int(round(hf.get_descent(COUNT_PX) - hf.get_descent(HudReadable.PX_BODY)))))
	rate_box.add_child(_rate)
	row.add_child(rate_box)
	_parts_frame = _wallet_frame(PARTS_PX)
	add_child(_parts_frame)
	var parts := HBoxContainer.new()
	parts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parts.add_theme_constant_override("separation", 6)
	_parts_frame.add_child(parts)
	_parts_icon = CurrencyIcon.new(Currencies.PARTS, PARTS_PX)
	parts.add_child(_parts_icon)
	_parts_count = UITheme.label("", PARTS_COUNT_PX, UITheme.CREAM)
	parts.add_child(_parts_count)
	_refresh_parts()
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
	EventBus.crew_bale_bonus.connect(_on_bale_bonus)
	EventBus.fabricator_order_paid.connect(_order_paid)
	EventBus.fabricator_order_refunded.connect(_order_paid.bind(true))
	EventBus.cube_cashed.connect(func(_v: BigNum, _p: Vector3) -> void:
		_source_label = ""
		_since_cash = 0.0)


## Keep the local hue on both the receipt and the wallet, with enough
## white in the digits for them to read over the yard.
static func gain_color(id: String = Currencies.CUBES) -> Color:
	return CurrencyIcon.tint(id).lerp(Color.WHITE, 0.25 if id == Currencies.PARTS else 0.45)


func _draw_icon() -> void:
	var rest := _icon.size.x * 0.47
	var radius := rest + (0.0 if Settings.reduced_motion else 2.0 * _bump * _bump)
	var tint := Currencies.local_color().lerp(gain_color(), _bump)
	CurrencyIcon.draw_token(_icon, Currencies.CUBES, _icon.size * 0.5, radius, tint)
	CurrencyIcon.gain_sparks(_icon, _icon.size * 0.5, rest, _bump, Color("#77efff"))


func _parts_shown() -> float:
	return maxf(0.0, GameState.get_currency(Currencies.PARTS).to_float() - parts_in_flight)


func _refresh_parts() -> void:
	_parts_count.text = Currencies.have_text(_parts_shown())  # the gear says what it counts, as the cube does
	_parts_frame.accessibility_name = "%s  %s" % [Currencies.short_name(Currencies.PARTS), _parts_count.text]


func _on_currency(id: String, amount: BigNum) -> void:
	var v: float = amount.to_float()
	var before: float = float(_prev.get(id, 0.0))
	_prev[id] = v
	if id == Currencies.CUBES and _warm <= 0 and in_flight <= 0 and Currencies.have_units(v) > Currencies.have_units(before):
		_bump_before = _bump
		_bump = 1.0
	var landed := 0.0
	if id == Currencies.PARTS:
		if v < before:  # a purchase counts everything found so far, also what is still in the air
			landed = parts_in_flight
			parts_in_flight = 0.0
		_refresh_parts()
	if not (id in CHIP_IDS) or (_warm > 0.0 and not _chip_map.has(id)):
		return
	var d := Currencies.have_units(v) - Currencies.have_units(before) + landed
	if d == 0.0:
		return
	_chip(id, Currencies.have_text(_parts_shown() if id == Currencies.PARTS else v), d)


func _chip(id: String, amount_text: String, delta: float, note: String = "") -> void:
	var c: Dictionary = _chip_map.get(id, {})
	if c.is_empty() or not is_instance_valid(c["node"]):
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := CurrencyIcon.new(id, PARTS_PX)
		hb.add_child(ic)
		var l := UITheme.label("", PARTS_COUNT_PX, UITheme.CREAM)
		hb.add_child(l)
		var dl := UITheme.label("", HudReadable.PX_BODY, Color(UITheme.CREAM, 0.7))
		ObjectiveCard.lettering(dl)
		hb.add_child(dl)
		var frame := _wallet_frame(ic.custom_minimum_size.x)
		_parts_frame.hide()
		frame.add_child(hb)
		_chips.add_child(frame)
		c = {"node": frame, "icon": ic, "label": l, "delta_label": dl, "delta": 0.0, "left": CHIP_LIFE, "age": 0.0}
		_chip_map[id] = c
	if c.has("order") and c.age >= c.order_until:
		_finish_order(c)
	var dv := float(c["delta"]) + delta
	# A pickup must never flash a loss left over from a purchase. Keep
	# exact cancellations and the net gain from the Bot Bay's starter kit.
	if delta > 0.0 and dv < 0.0:
		dv = delta
	c["delta"] = dv
	c["left"] = CHIP_LIFE
	c["turn"] = 1.0 if delta > 0.0 and not Settings.reduced_motion else 0.0
	_write_chip(id, c, amount_text, note)


func _write_chip(id: String, c: Dictionary, amount_text: String, note: String = "") -> void:
	var dv: float = c["delta"]
	c.amount_text = amount_text
	(c["label"] as Label).text = amount_text
	(c["node"] as Control).accessibility_name = "%s  %s" % [Currencies.short_name(id), amount_text]
	var dl2: Label = c["delta_label"]
	dl2.text = ("%s%s" % ["+" if dv > 0.0 else "-", Currencies.have_text(absf(dv))]) if dv != 0.0 else ""
	if note != "":
		dl2.text += "  " + note
	dl2.add_theme_color_override("font_color", gain_color(id) if dv > 0.0 else UITheme.MUTED)


## The Parts chip can live through a language change while a distant
## crew keeps unloading. Relabel the existing amount without replaying it.
func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or not is_node_ready():
		return
	_refresh_parts()
	for id: String in _chip_map:
		var chip: Dictionary = _chip_map[id]
		if is_instance_valid(chip.label):
			chip.node.accessibility_name = "%s  %s" % [Currencies.short_name(id), chip.amount_text]


func _finish_order(chip: Dictionary) -> void:
	var slip: Control = chip.order
	slip.hide()
	slip.queue_free()
	chip.erase("order")
	chip.erase("order_until")
	_parts_frame.hide()
	chip.icon.get_parent().show()
	chip.turn = 1.0 if chip.delta > 0.0 and not Settings.reduced_motion else 0.0


## An automatic purchase happens away from the Bay. Use the same temporary
## row as the Parts debit so a worker and its two prices read as one order.
func _order_paid(model: String, price: Dictionary, refund: bool = false) -> void:
	var id := Currencies.PARTS
	# An order can start just after Continue, during the balance warmup.
	_chip(id, Currencies.have_text(GameState.get_currency(id).to_float()), 0.0)
	var chip: Dictionary = _chip_map[id]
	if chip.has("order"):
		_finish_order(chip)
	chip.delta = 0.0
	chip.turn = 0.0
	chip.order_until = chip.age + ORDER_HOLD
	_parts_frame.show()
	chip.icon.get_parent().hide()
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	var name_ := tr(str(Economy.robots[model].name))
	row.add_child(UITheme.label(tr("Refund") if refund else name_, HudReadable.PX_CAPTION, UITheme.CREAM))
	for key: String in [Currencies.CUBES, Currencies.PARTS]:
		var cost := Currencies.price_units(float(price.get(key, 0)))
		if cost > 0:
			row.add_child(CurrencyIcon.new(key, 20))
			row.add_child(UITheme.label(("+" if refund else "−") + Currencies.exact_text(cost), HudReadable.PX_CAPTION, gain_color(key)))
	var amounts := Currencies.cost_text(price, 1.0, true)
	row.accessibility_name = tr("{name} cancelled. {money} refunded.").format({"name": name_, "money": amounts}) if refund else name_ + "  " + amounts
	chip.order = row
	chip.node.add_child(row)


## The purchase has its own confirmation. Keep the remaining balance and
## let the next find show its full gain, even during the same chip.
func acknowledge_spend(id: String) -> void:
	var chip: Dictionary = _chip_map.get(id, {})
	if float(chip.get("delta", 0.0)) < 0.0:
		chip["delta"] = 0.0
		(chip["delta_label"] as Label).text = ""


var _demo_t: float = 0.0


func _process(delta: float) -> void:
	_bump_before = -1.0
	_warm = maxf(0.0, _warm - delta)
	if DevHooks.has("money-chips") and _warm <= 0.0:  # [money] screenshots: keep the Parts chip up
		_demo_t -= delta
		if _demo_t <= 0.0:
			_demo_t = 2.5
			GameState.add_currency("parts", BigNum.from_float(24))
		for c: Dictionary in _chip_map.values():  # software rendering runs at ~1 fps: keep them up
			c["left"] = CHIP_LIFE + 1.0e6  # (the first frame after loading can be a minute long)
	var cubes: BigNum = GameState.get_currency("cubes")
	var target: float = cubes.to_float()
	# A Fabricator can spend the payment before the cubes land. Delay
	# only a remaining gain, never subtract that sale from a net debit.
	if in_flight > 0.0 and target > _shown:
		target = maxf(_shown, target - in_flight)
	if target < 1.0e9:
		if target != _to:  # [hudpro] a new amount: ease to it from where the counter is now
			_from = _shown
			_to = target
			_u = 0.0
			_dur = clampf(0.3 + 0.1 * log(absf(_to - _from) + 1.0) / log(10.0), 0.3, 0.8)
			if _bump > 0.0 and _to > _from:
				_dur = 0.16  # Finish counting while the last impact is still lit.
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
		Currencies.hud_shows(_shown, parts_in_flight)
	_since_cash += delta
	if _bump > 0.0:
		_bump = maxf(0.0, _bump - delta * 2.5)
		_count.add_theme_color_override("font_color", UITheme.CREAM.lerp(gain_color(), _bump))
		_icon.queue_redraw()
	# A Scoopie makes bales. Only a paid delivery earns a sale rate.
	var rate := GameState.crew_sale_rate()
	var rate_text := ""
	if rate > 0.0:
		rate_text = "<1/s" if rate < 1.0 else "+%s/s" % Currencies.have_text(roundf(rate))
	if _source_label != "":
		if _since_cash < 3.0 and is_visible_in_tree():
			rate_text = _source_label
		else:
			_source_label = ""
	_rate.text = rate_text
	_rate.get_parent().visible = not rate_text.is_empty()
	var full: bool = Settings.hud_mode == Settings.HudMode.FULL
	var want: float = 1.0 if full or _since_cash < 6.0 else 0.0
	_rate.modulate.a = move_toward(_rate.modulate.a, want, delta * (4.0 if want > 0.0 else 0.6))
	for id: Variant in _chip_map.keys():
		var c: Dictionary = _chip_map[id]
		var n: Control = c["node"]
		if not is_instance_valid(n):
			_chip_map.erase(id)
			continue
		# The live builder can start inside the Bay. Count visible time
		# for its receipt, keeping only the newest order during a menu.
		if c.has("order") and not is_visible_in_tree():
			continue
		c["age"] = float(c["age"]) + delta
		c["left"] = float(c["left"]) - delta
		# A distant crew can earn Parts on the very same frame. Count them
		# under the receipt until it has been readable for a moment.
		if c.has("order") and c.age >= c.order_until and c.delta != 0.0:
			_finish_order(c)
		# A short turn on each find, settled before the chip fades.
		var icon: CurrencyIcon = c["icon"]
		c["turn"] = 0.0 if Settings.reduced_motion else maxf(0.0, float(c["turn"]) - delta / 0.32)
		if icon.gain != float(c["turn"]):
			icon.gain = float(c["turn"])
			icon.queue_redraw()
		icon.pivot_offset = icon.size * 0.5
		icon.rotation = -PI * 0.25 * smoothstep(0.0, 1.0, float(c["turn"]))
		c.delta_label.modulate.a = minf(clampf(float(c["age"]) / 0.25, 0.0, 1.0), clampf(float(c["left"]) / 0.7, 0.0, 1.0))
		if float(c["left"]) <= 0.0:
			_drop_chip(id)


## The first sale behind Lumi briefly identifies who moved the counter.
## Use the rate slot next to the local currency icon, even in minimal mode.
func show_first_haul(gain: float) -> void:
	_show_source(tr("Haulers"), gain)


## The field notes pay for pressing a bale. Its sale is still ahead.
func _on_bale_bonus(paid: float) -> void:
	if PlanetCfg.current != "verdance" or Once.done(FIRST_BALE_BONUS) or Once.done(CoinFlight.FIRST_HAUL):
		return
	if not is_visible_in_tree() or Loader.active or Subtitles.film_holds_toasts or get_tree().paused:
		return
	var gain := Currencies.local_gain(paid)
	if gain > 0.0 and Once.take(FIRST_BALE_BONUS):
		_show_source(tr("Bale bonus"), gain)


func _show_source(source: String, gain: float) -> void:
	_source_label = source + "  +" + Currencies.have_text(gain)
	_since_cash = 0.0
	_bump = 1.0
	_rate.text = _source_label
	_rate.get_parent().show()
	_rate.modulate.a = 1.0


## Number of visible chips (tests).
func chip_count() -> int:
	return _chip_map.size()


## [first] Screen point the flying coins aim at (the cube icon).
func icon_center() -> Vector2:
	return _icon.get_global_rect().get_center()


## Screen point found gears aim at. The plain Parts row and its receipt share this spot.
func parts_center() -> Vector2:
	return _parts_icon.get_global_rect().get_center()


## Cubes just paid are flying in: the number and its glow wait for them.
func hold(amount: float) -> void:
	in_flight += amount
	if _bump_before >= 0.0:
		_bump = _bump_before
		_bump_before = -1.0


## The same for Parts, which show their gain the moment they are paid: take that back until the
## gear lands. False while the counter is still settling after a load.
func hold_parts(amount: float) -> bool:
	if _warm > 0.0:
		return false
	parts_in_flight += amount
	_refresh_parts()
	var c: Dictionary = _chip_map.get(Currencies.PARTS, {})
	if c.is_empty():
		return true
	c["delta"] = float(c["delta"]) - amount
	c["turn"] = 0.0
	if c["delta"] == 0.0 and c["age"] == 0.0 and not c.has("order"):
		_drop_chip(Currencies.PARTS)
	else:
		_write_chip(Currencies.PARTS, c, Currencies.have_text(_parts_shown()))
	return true


func land_parts(amount: float) -> void:
	amount = minf(amount, parts_in_flight)  # a purchase may have counted it already
	if amount <= 0.0:
		return
	parts_in_flight -= amount
	_refresh_parts()
	_chip(Currencies.PARTS, Currencies.have_text(_parts_shown()), amount)


func _drop_chip(id: String) -> void:
	var n: Control = _chip_map[id]["node"]
	n.hide()
	_parts_frame.show()
	n.queue_free()
	_chip_map.erase(id)


## [first] One flying coin arrived: release its share and give the icon a pop.
func land(amount: float) -> void:
	in_flight = maxf(0.0, in_flight - amount)
	_bump = 1.0
	_since_cash = 0.0
