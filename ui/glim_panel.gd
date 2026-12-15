class_name GlimPanel
extends CanvasLayer
## [buddy] Glim's panel (hold glim_scan): his four upgrade tracks on the left (cubes / parts /
## seeds), his looks on the right (GlimLooksEditor, also hosted by the Locker when
## CosmeticTargets exists). Pauses the game while open; Esc / B / glim_scan closes.

var world: Node
var director: GlimDirector
var is_open: bool = false
var _hidden_hud: Array[CanvasLayer] = []  # [machines3] the HUD layers this screen hides while open
var _root: Control
var _tracks: VBoxContainer
var _looks: GlimLooksEditor
var _money: Label
var _first: Control
var _bought_ms: int = -100000  # [machines3] the last Glim buy (one buy per press)
var _bought_id: String = ""  # the track just bought: the focus stays on its row


func _ready() -> void:
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	_root.add_child(MachineKit.backdrop())
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(cc)
	# [machines] Painted steel, lantern brass in the header; one column of upgrades, the looks
	# live at the Locker (docs/MACHINE_SCREENS.md).
	var pc: PanelContainer = MachineKit.panel(18)
	pc.custom_minimum_size = Vector2(PANEL_W, 0)
	cc.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	pc.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	vb.add_child(head)
	var title: HBoxContainer = MachineKit.header(tr("GLIM"), tr("lantern robot").capitalize(), "glim")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_money = MachineKit.text("", 15, MachineKit.CREAM, MachineKit.head_font())
	_money.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_money)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	vb.add_child(body)
	_tracks = VBoxContainer.new()
	_tracks.add_theme_constant_override("separation", 4)
	_tracks.custom_minimum_size = Vector2(PANEL_W - 36.0, 0)
	# [v6screens] The upgrade list scrolls on a short screen (UI scale 1.25 / 1.5) instead of
	# running off the bottom (tools/ui_audit.gd).
	_track_scroll = ScrollContainer.new()
	_track_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_track_scroll.follow_focus = true
	ExtrasCdList.style_scroll(_track_scroll)
	_track_scroll.add_child(_tracks)
	body.add_child(_track_scroll)
	_panel_box = pc
	_root.resized.connect(_fit)
	_looks = GlimLooksEditor.new()
	_looks.director = director
	_looks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_looks.visible = false  # [ui7] all cosmetics live at the Locker (yard build); it hosts GlimLooksEditor
	body.add_child(_looks)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	vb.add_child(foot)
	var to_locker: Label = MachineKit.text(tr("Change Glim's looks at the Locker in the yard."), 14, MachineKit.MUTED)
	to_locker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	to_locker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(to_locker)
	var hint: Label = MachineKit.text("", 13, MachineKit.MUTED, MachineKit.head_font())
	Settings.bind_text(hint, func() -> String: return tr("%s  close") % Settings.glyph("pause"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_child(hint)
	_root.visible = false


const PANEL_W: float = 660.0
var _track_scroll: ScrollContainer
var _panel_box: PanelContainer


func _fit() -> void:  # [v6screens]
	var vs: Vector2 = _root.size
	if vs.y <= 0.0:
		return
	_panel_box.custom_minimum_size.x = minf(PANEL_W, vs.x - 24.0)
	_tracks.custom_minimum_size.x = _panel_box.custom_minimum_size.x - 36.0
	var want: float = _tracks.get_combined_minimum_size().y
	_track_scroll.custom_minimum_size = Vector2(_tracks.custom_minimum_size.x, minf(want, maxf(160.0, vs.y - 200.0)))


func open_panel() -> void:
	if is_open:
		return
	is_open = true
	_bought_id = ""
	_looks.director = director
	_rebuild()
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.15)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)
	_hidden_hud = HoloFrame.hide_hud(get_tree(), layer)  # [machines3] no HUD over the panel
	Audio.play("click", 1.2, -6.0)


func close_panel() -> void:
	if not is_open:
		return
	is_open = false
	HoloFrame.show_hud(_hidden_hud)
	_root.visible = false
	get_tree().paused = false
	EventBus.ui_modal_changed.emit(false)
	if world and world.has_method("_on_modal_closed"):
		world._on_modal_closed()


func _rebuild() -> void:
	for c: Node in _tracks.get_children():
		_tracks.remove_child(c)
		c.queue_free()
	_first = null
	var bits: Array[String] = []
	for cur: String in Currencies.IDS:
		bits.append(Currencies.have_amount_text(cur))  # [v10ui] a balance rounds down (it rounded up here)
	_money.text = "   ".join(bits)
	_tracks.add_child(MachineKit.eyebrow(tr("UPGRADES")))
	for t: Variant in Glim.tracks():
		_tracks.add_child(_track_row(t as Dictionary))
	_looks.rebuild()
	# [hud2] The focus starts on the first thing that can be bought; with nothing to buy yet (a fresh
	# game), on the first row: every locked button says why in its tip (TipPanel), so the d-pad
	# stops on each (MenuNav) and a pad player reads every reason, as the mouse does by pointing.
	var kept: Node = _tracks.find_child("Buy_" + _bought_id, true, false) if _bought_id != "" else null
	if kept is Button and not (kept as Button).disabled:
		_first = kept as Control  # [machines3] after a buy the focus stays on the same track
	if _first == null:
		for c: Node in _tracks.find_children("*", "Button", true, false):
			_first = c as Button
			break
	if _first:
		_first.call_deferred("grab_focus")
	_fit.call_deferred()


func _track_row(t: Dictionary) -> Control:
	var id: String = str(t["id"])
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", MachineKit.fill(MachineKit.STEEL_DOWN, 3, 10, MachineKit.SEAM))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	pc.add_child(hb)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	hb.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	info.add_child(top)
	top.add_child(MachineKit.heading(tr(str(t.get("name", id))), 19))
	var tier: int = Glim.tier(id)
	var mx: int = Glim.max_tier(id)
	var pips := Pips.new()
	pips.have = tier
	pips.of = mx
	top.add_child(pips)
	var desc: Label = MachineKit.text(tr(str(t.get("desc", ""))), 14, MachineKit.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(280, 0)
	info.add_child(desc)
	var b := Button.new()
	b.name = "Buy_" + id
	b.custom_minimum_size = Vector2(170, 42)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MachineKit.quiet(b)
	var why: String = Glim.block_reason(id)
	if why == "Maxed":
		b.text = tr("Maxed")
		b.disabled = true
		b.add_theme_color_override("font_disabled_color", MachineKit.OLIVE)
	elif why != "":
		var req: Dictionary = t.get("requires", {})
		var need: String = ""
		for k: String in req:
			if Glim.tier(k) < int(req[k]):
				need = tr("Needs %s %d") % [tr(str(Glim.track(k).get("name", k))), int(req[k])]
				break
		b.text = need if need != "" else TranslationServer.translate(why)
		b.disabled = true
	else:
		var cost: Dictionary = Glim.next_cost(id)
		b.text = Currencies.cost_text(cost)
		var ok: bool = GameState.can_afford_all(cost)
		b.disabled = not ok
		if not ok:
			b.text = ListDetail.need_text(cost)  # [machines3] short: the button says what is missing (it showed the price)
			b.add_theme_color_override("font_disabled_color", MachineKit.RED)
		b.pressed.connect(func() -> void:
			# [machines3] Enter / A pressed twice fast bought two levels: the rebuilt list put the
			# focus on the new buy button before the second press came. A second buy this soon is
			# the same press (ListDetail.REACT_MS).
			if Time.get_ticks_msec() - _bought_ms < ListDetail.REACT_MS:
				return
			if Glim.buy(id):
				_bought_ms = Time.get_ticks_msec()
				_bought_id = id
				Audio.play("upgrade", 1.1, -4.0)
				if director:
					director.refresh()
				_rebuild())
		if ok and _first == null:
			_first = b
			MachineKit.primary(b)  # the one amber button: the first upgrade you can buy
			b.add_theme_font_size_override("font_size", 16)
	# [hud2] A button that can't be pressed says why (the tip's last line, in soft red), so it is a
	# stop for the d-pad too (MenuNav skips only disabled buttons with nothing to say).
	if b.disabled:
		var reason: String = tr("Maxed") if why == "Maxed" else GlimBench.reason_text(id)
		b.tooltip_text = TipPanel.text(tr(str(t.get("name", id))), "", reason if reason != "" else b.text)
	hb.add_child(b)
	return pc


## Level pips: small painted squares, filled up to the level (no glow, no rings).
class Pips extends Control:
	var have: int = 0
	var of: int = 3

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _ready() -> void:
		custom_minimum_size = Vector2(maxi(of, 1) * 11.0, 8.0)

	func _draw() -> void:
		for i: int in of:
			var r := Rect2(Vector2(i * 11.0, 0.0), Vector2(8.0, 8.0))
			draw_rect(r, MachineKit.CREAM if i < have else Color(MachineKit.CREAM, 0.16))


func _input(event: InputEvent) -> void:
	if is_open and MachineKit.tab_closes(event):  # [machines3] Tab closes it, as it closes the workbench
		close_panel()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("glim_scan"):
		close_panel()
		get_viewport().set_input_as_handled()


## [buddy] Glim's looks (shell colour, glow colour, top). Locked looks show only "???" and how to
## unlock them; cost unlocks are bought here. A standalone Control: the Glim panel embeds it and
## the Locker can host it through CosmeticTargets.
class GlimLooksEditor extends VBoxContainer:
	const SLOT_NAMES: Dictionary = {"shells": "Shell", "glows": "Glow", "tops": "Top"}
	var director: GlimDirector

	func _ready() -> void:
		add_theme_constant_override("separation", 10)
		if get_child_count() == 0:
			rebuild()

	func rebuild() -> void:
		for c: Node in get_children():
			remove_child(c)
			c.queue_free()
		add_child(MachineKit.eyebrow(TranslationServer.translate("LOOKS")))
		for slot: String in Glim.SLOTS:
			add_child(UITheme.label(TranslationServer.translate(str(SLOT_NAMES[slot])), 14, UITheme.CREAM))
			var row := HFlowContainer.new()
			row.add_theme_constant_override("h_separation", 6)
			row.add_theme_constant_override("v_separation", 6)
			add_child(row)
			for l: Variant in Glim.looks(slot):
				row.add_child(_swatch(slot, l as Dictionary))

	func _swatch(slot: String, l: Dictionary) -> Button:
		var id: String = str(l["id"])
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 40)
		var open: bool = Glim.look_unlocked(slot, id)
		var worn: bool = Glim.worn(slot) == id
		var u: Dictionary = l.get("unlock", {})
		var hint: Array = Glim.unlock_hint(slot, id)
		var hint_text: String = ""
		if str(hint[0]) != "":
			hint_text = TranslationServer.translate(str(hint[0])) % [hint[1]]
		if open:
			b.text = TranslationServer.translate(str(l.get("name", id)))
			b.tooltip_text = b.text
		elif u.has("cost"):
			b.text = TranslationServer.translate("???  %s") % Currencies.cost_text(u["cost"])
			b.tooltip_text = hint_text
			b.disabled = not GameState.can_afford_all(u["cost"])
		else:
			b.text = "???"
			b.tooltip_text = hint_text
			b.disabled = true
		var col: Color = Color.html(str(l.get("color", "#2a3036"))) if open and l.has("color") else Color(0.16, 0.18, 0.2)
		var border: Color = MachineKit.CREAM if worn else MachineKit.SEAM
		b.add_theme_stylebox_override("normal", UITheme.box(col.darkened(0.25) if open else col, border, 2 if worn else 1, 6, 10))
		b.add_theme_stylebox_override("hover", UITheme.box(col.darkened(0.1) if open else col.lightened(0.1), Color(MachineKit.CREAM, 0.5), 1, 4, 10))
		b.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), MachineKit.CREAM, 2, 4, 10))
		b.add_theme_color_override("font_color", Color.WHITE if open else UITheme.MUTED)
		b.pressed.connect(func() -> void:
			if not Glim.look_unlocked(slot, id) and not Glim.buy_look(slot, id):
				return
			Glim.wear(slot, id)
			Audio.play("click", 1.3, -6.0)
			if director:
				director.refresh()
			rebuild())
		return b
