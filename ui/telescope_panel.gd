class_name TelescopePanel
extends VBoxContainer
## [scope] The Telescope's detail body (automation/telescope.gd): the workbench Build tab's
## "Telescope" row (ui/bench_lists.gd, Machines) once it stands; before that it is built from the
## Build list itself. [machines2] MachineKit detail skeleton (docs/MACHINE_SCREENS.md): one plain
## sentence, a BUILT tag and how to use it once it stands; before that the cost and one amber
## Build button that says why it can't be pressed. No disabled "Telescope built" button.

var _label: Label
var _state: Label
var _cost: BenchKit.CostRow
var _btn: Button


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label = MachineKit.text("", 15, MachineKit.CREAM)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = 160
	add_child(_label)
	_state = MachineKit.text("", 15, MachineKit.MUTED)
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state.custom_minimum_size.x = 160
	add_child(_state)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	_cost = BenchKit.CostRow.new(20, 18)
	_cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_cost)
	_btn = Button.new()
	_btn.custom_minimum_size = Vector2(220, 46)
	_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MachineKit.primary(_btn)
	_btn.pressed.connect(func() -> void:
		var t: Telescope = Telescope.of(self)
		if t and t.build():
			EventBus.ui_modal_changed.emit(false)
		else:
			Audio.play("buzz", 1.2, -8.0)
			Refuse.say("")  # [v9d] say why
		refresh())
	row.add_child(_btn)
	refresh()


func refresh() -> void:
	var t: Telescope = Telescope.of(self)
	if t == null:
		visible = false
		return
	visible = true
	var d: Dictionary = t.data
	_label.text = StationsPanel.first_sentence(tr(str(d.get("desc", ""))))
	_label.visible = _label.text != ""
	if t.built():
		_state.text = Objectives.glyphs(tr("Built. Walk up to it and press {interact}."))
		_state.add_theme_color_override("font_color", MachineKit.OLIVE)
		_state.visible = true
		(_btn.get_parent() as Control).visible = false
		return
	(_btn.get_parent() as Control).visible = true
	var reason: String = t.block_reason()
	var short: bool = reason == tr("Not enough materials.")
	_state.text = "" if reason == "" or short else reason
	_state.add_theme_color_override("font_color", MachineKit.MUTED)
	_state.visible = _state.text != ""
	_cost.set_cost(Telescope.cost(), tr("Free"))
	_btn.text = ListDetail.need_text(Telescope.cost()) if short else tr("Build")
	_btn.disabled = reason != ""
