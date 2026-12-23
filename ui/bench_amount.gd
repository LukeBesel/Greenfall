extends VBoxContainer
## The strip under a workbench row's numbers: how many levels to buy at once (x1 / x10 / Max, only
## where levels can be bought) and "Pin goal", which keeps this row's price on the HUD
## (ui/pinned_goal.gd). Mouse: click. Keyboard and pad: the "buy_max" key steps the amount (named on
## a pad only: Shift is not one of the keys the game shows), the goals key (X on a pad) pins. ListDetail shows it as the row's `custom` control.

signal refresh_requested  # ListDetail reads the rows again

const PinnedGoal := preload("res://ui/pinned_goal.gd")
const AMOUNTS: Array[int] = [1, 10, 0]  # 0 = as many as the player can pay for

var row_id: String = ""
var tab: String = ""
var levels: bool = true  # false: a one-time purchase, so only the pin
var _amount_buttons: Dictionary = {}
var _pin: Button
var _hint: PromptLabel
var _shown: Array = []  # [amount, pinned] as drawn


static func make(p_tab: String, p_row: String, p_levels: bool) -> Control:
	var strip: VBoxContainer = load("res://ui/bench_amount.gd").new()
	strip.set("tab", p_tab)
	strip.set("row_id", p_row)
	strip.set("levels", p_levels)
	return strip


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	if levels:
		var buy := Inst.text(tr("Buy"), 14, Inst.MUTED)
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(buy)
		for n: int in AMOUNTS:
			var b := _button(tr("Max") if n == 0 else "x%d" % n, 52.0)
			b.pressed.connect(set_amount.bind(n))
			row.add_child(b)
			_amount_buttons[n] = b
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	_hint = PromptLabel.new("", 14, Inst.MUTED)
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_hint)
	_pin = _button("", 104.0)
	_pin.pressed.connect(toggle_pin)
	row.add_child(_pin)
	_style()


func _button(text: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 34)
	b.add_theme_font_size_override("font_size", 15)
	b.focus_mode = Control.FOCUS_NONE  # like the category chips: the list keeps the focus
	return b


## The amount goes back to 1 on each visit, and a purchase ends its pin: follow both.
func _process(_delta: float) -> void:
	if _shown != [BenchLists.amount, PinnedGoal.is_pinned(tab, row_id)]:
		_style()


func _style() -> void:
	for n: int in _amount_buttons:
		Inst.tab(_amount_buttons[n], n == BenchLists.amount)
	var pinned := PinnedGoal.is_pinned(tab, row_id)
	_shown = [BenchLists.amount, pinned]
	_pin.text = tr("Pinned") if pinned else tr("Pin goal")
	_pin.tooltip_text = tr("Show this price on screen while you play.")
	Inst.tab(_pin, pinned)
	_hint.set_template(("[p]{buy_max}  %s     [/p]" % tr("amount") if levels else "") + "{kbd:pin_goal}{pad:#%d}" % JOY_BUTTON_X)


func set_amount(n: int) -> void:
	if BenchLists.amount == n:
		return
	BenchLists.amount = n
	Audio.play("click", 1.2, -9.0)
	_style()
	refresh_requested.emit()


func toggle_pin() -> void:
	if PinnedGoal.is_pinned(tab, row_id):
		PinnedGoal.clear()
	else:
		PinnedGoal.pin(tab, row_id)
	Audio.play("click", 1.1, -8.0)
	_style()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.is_echo():
		return
	var pad := event as InputEventJoypadButton
	if levels and event.is_action_pressed("buy_max"):
		set_amount(AMOUNTS[(AMOUNTS.find(BenchLists.amount) + 1) % AMOUNTS.size()])
	elif (event is InputEventKey and event.is_action_pressed("pin_goal")) or (pad and pad.pressed and pad.button_index == JOY_BUTTON_X):
		toggle_pin()
	else:
		return
	get_viewport().set_input_as_handled()
