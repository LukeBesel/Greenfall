class_name GlimPanel
extends CanvasLayer
## Juno's upgrade tracks, a page of Juno's button (ui/juno_hub.gd). Pauses the game while open.
## Esc / B closes.

var world: Node
var director: GlimDirector
var is_open: bool = false
var _root: Control
var _tracks: VBoxContainer
var _balances: Dictionary[String, Label] = {}
var _first: Control
var _gear: Button


func _ready() -> void:
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var dim := ColorRect.new()  # the same soft world behind it as Juno's music
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/receiver_glass.gdshader")
	dim.material = mat
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_root.add_child(_hero)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Inst.panel(20))
	_root.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	pc.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	vb.add_child(head)
	var title := Inst.header(tr("Upgrades"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Settings.bind_text(title.get_child(1) as Label, func() -> String: return tr("Upgrades").to_upper())
	head.add_child(title)
	for cur: String in Currencies.IDS:
		var gap := Control.new()
		gap.custom_minimum_size.x = 8
		head.add_child(gap)
		head.add_child(CurrencyIcon.new(cur, 24.0))
		var balance := Inst.text("", 18, UITheme.CREAM, UITheme.face("semibold"))
		balance.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		balance.mouse_filter = Control.MOUSE_FILTER_PASS
		head.add_child(balance)
		_balances[cur] = balance
	_tracks = VBoxContainer.new()
	_tracks.add_theme_constant_override("separation", 6)
	_tracks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# [v6screens] The upgrade list scrolls on a short screen (UI scale 1.25 / 1.5) instead of
	# running off the bottom (tools/ui_audit.gd).
	_track_scroll = ScrollContainer.new()
	_track_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_track_scroll.follow_focus = true
	var beside_bar := MarginContainer.new()
	beside_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside_bar.add_theme_constant_override("margin_right", 12)
	beside_bar.add_child(_tracks)
	_track_scroll.add_child(beside_bar)
	vb.add_child(_track_scroll)
	_panel_box = pc
	_root.resized.connect(_fit)
	_tracks.minimum_size_changed.connect(func() -> void: _fit.call_deferred())  # the lines wrap a frame later
	# Only without Juno's bar, which has the Music tab and the cross.
	_foot = HBoxContainer.new()
	vb.add_child(_foot)
	_gear = Button.new()
	_gear.text = tr("Music")
	_gear.pressed.connect(_open_settings)
	_gear.custom_minimum_size = Vector2(160, 40)
	_foot.add_child(_gear)
	var gap_ := Control.new()
	gap_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_foot.add_child(gap_)
	_foot.add_child(PromptLabel.new(tr("{ui_cancel}  close"), 14))
	_root.visible = false


const WIDE: float = 640.0
## Where Juno's face ends on the music page, on JunoHub.PAGE: the panel leaves him that room.
const FACE: float = 530.0
var _track_scroll: ScrollContainer
var _panel_box: PanelContainer
var _foot: HBoxContainer
var _hero := preload("res://ui/receiver_avatar.gd").new()
var _shoulder: GlimBot
var _awake: bool = false


func _under_bar() -> bool:
	var juno := JunoHub.of(world)
	return juno != null and juno.is_open


## The panel stands at the right of Juno's page with his face beside it, in the same place as on the
## music page. Without that room (a large interface) it takes the middle.
func _fit() -> void:  # [v6screens]
	var vs: Vector2 = _root.size
	if vs.y <= 0.0:
		return
	var page := JunoHub.page_rect(vs)
	var k := JunoHub.page_scale(vs)
	var w := minf(WIDE, vs.x - 24.0)
	_hero.position = page.position + Vector2(24, 0) * k
	_hero.size = Vector2(672, 460) * k
	_hero.visible = Glim.is_found() and page.end.x - w >= page.position.x + FACE * k
	_panel_box.custom_minimum_size.x = w
	var rest := _panel_box.get_combined_minimum_size().y - _track_scroll.custom_minimum_size.y
	_track_scroll.custom_minimum_size.y = minf(_tracks.get_combined_minimum_size().y, maxf(160.0, page.size.y - rest))
	_panel_box.reset_size()
	if is_open:
		_wake_hero()
	_panel_box.position = Vector2(page.end.x - w if _hero.visible else roundf((vs.x - w) * 0.5), page.position.y)


func open_panel() -> void:
	if is_open:
		return
	is_open = true
	_rebuild()
	_fit()
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.15)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)
	Audio.play("click", 1.2, -6.0)


func close_panel() -> void:
	if not is_open:
		return
	is_open = false
	_restore_shoulder()
	_hero.sleep()
	_awake = false
	_root.visible = false
	get_tree().paused = false
	EventBus.ui_modal_changed.emit(false)
	if world and world.has_method("_on_modal_closed"):
		world._on_modal_closed()


## One Juno at a time: the close-up here, or the one at Lumi's shoulder.
func _wake_hero() -> void:
	if not _hero.visible or _awake:
		return
	_awake = true
	_hero.show_bot(true)
	if director and is_instance_valid(director.bot) and director.bot.visible:
		_shoulder = director.bot
		_shoulder.set_in_receiver(true)


func _restore_shoulder() -> void:
	if is_instance_valid(_shoulder):
		_shoulder.set_in_receiver(false)
	_shoulder = null


func _exit_tree() -> void:
	_restore_shoulder()


func _rebuild(bought: String = "") -> void:
	_foot.visible = not _under_bar()
	# Don't send a controller to a dead end before Juno is found or outside a live game.
	_gear.visible = _settings_player() != null and not _under_bar()
	_gear.focus_mode = Control.FOCUS_ALL if _gear.visible else Control.FOCUS_NONE
	for c: Node in _tracks.get_children():
		_tracks.remove_child(c)
		c.queue_free()
	_first = null
	# The panel pauses the HUD. Read the spendable balance even during a sale count-up.
	for cur: String in Currencies.IDS:
		_balances[cur].text = Currencies.exact_text(GameState.get_currency(cur).to_float())
		_balances[cur].tooltip_text = Currencies.have_amount_text(cur, true)
	for t: Variant in Glim.tracks():
		_tracks.add_child(_track_row(t as Dictionary))
	# [hud2] The focus starts on the first thing that can be bought; with nothing to buy yet (a fresh
	# game), on the first row: every locked button says why in its tip (TipPanel), so the d-pad
	# stops on each (MenuNav) and a pad player reads every reason, as the mouse does by pointing.
	# Godot's spatial search can skip the last row when it's clipped by the scroll.
	# Keep the order stable on short screens and on the first frame after a purchase.
	var stops := _tracks.find_children("Buy_*", "Button", true, false)
	if _gear.visible:
		stops.append(_gear)
	for i: int in stops.size():
		var button := stops[i] as Button
		button.focus_neighbor_top = button.get_path_to(stops[i - 1]) if i > 0 else NodePath(".")
		button.focus_neighbor_bottom = button.get_path_to(stops[i + 1]) if i + 1 < stops.size() else NodePath(".")
	if _first == null and not stops.is_empty():
		_first = stops[0] as Button
	# A purchase keeps the focus on its own row. It jumped to the first row that could be paid, and a
	# second press of A or Enter bought that upgrade as well.
	for stop: Node in stops:
		if bought != "" and stop.name == "Buy_" + bought:
			_first = stop as Button
	if _first:
		_first.call_deferred("grab_focus")
	_fit.call_deferred()


func _track_row(t: Dictionary) -> Control:
	var id: String = str(t["id"])
	var track_name := tr(str(t.get("name", id)))
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Inst.box(Color(Inst.GRAPHITE, 0.62), Color(Inst.ICE, 0.12), 1, 10))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	pc.add_child(hb)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 2)
	hb.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	info.add_child(top)
	top.add_child(Inst.text(track_name, 17, UITheme.CREAM, UITheme.face("semibold")))
	var tier: int = Glim.tier(id)
	var pips := BenchKit.Pips.new(Glim.max_tier(id), true, Inst.ICE)  # one bar a level
	pips.pip = 10.0
	pips.set_counts(tier, Glim.max_tier(id) + 1)  # (measured again at this size)
	pips.set_counts(tier, Glim.max_tier(id))
	top.add_child(pips)
	var desc: Label = Inst.text(tr(str(t.get("desc", ""))), 15, UITheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(240, 0)
	info.add_child(desc)
	var b := Button.new()
	b.custom_minimum_size = Vector2(156, 44)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.name = "Buy_" + id
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_disabled_color", UITheme.MUTED)
	var why: String = Glim.block_reason(id)
	var price_text := ""
	if why == "Maxed":
		b.text = tr("Maxed")
		b.disabled = true
		b.add_theme_color_override("font_disabled_color", UITheme.GREEN)
		b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	elif why != "":
		var req: Dictionary = t.get("requires", {})
		var need: String = ""
		for k: String in req:
			if Glim.tier(k) < int(req[k]):
				need = tr("Needs %s %d") % [tr(str(Glim.track(k).get("name", k))), int(req[k])]
				break
		b.text = need if need != "" else TranslationServer.translate(why)
		b.disabled = true
		HoloFrame.mark_locked(b)
	else:
		var cost: Dictionary = Glim.next_cost(id)
		var price := BenchKit.CostRow.new(22, 17)
		price.set_cost(cost)
		price.alignment = BoxContainer.ALIGNMENT_CENTER
		price.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		b.add_child(price)
		price.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# A Button doesn't include its children when measuring larger accessibility text.
		price.minimum_size_changed.connect(func() -> void:
			b.custom_minimum_size.x = maxf(156.0, price.get_combined_minimum_size().x + 24.0))
		price_text = Currencies.cost_text(cost, 1.0, true)
		b.accessibility_name = "%s, %s" % [track_name, price_text]
		var ok: bool = GameState.can_afford_all(cost)
		b.disabled = not ok
		if ok:  # amber: a price that can be paid
			b.add_theme_stylebox_override("normal", Inst.box(UITheme.TEAL, Color(UITheme.GOLD, 0.7), 1, 8))
			for l: Node in price.find_children("*", "Label", true, false):
				(l as Label).add_theme_color_override("font_color", UITheme.GOLD)
		else:
			info.add_child(Inst.text(Currencies.need_text(cost, true), 14, UITheme.CREAM))
		b.pressed.connect(func() -> void:
			if Glim.buy(id):
				Audio.play("upgrade", 1.1, -4.0)
				if director:
					director.refresh()
				if _hero.visible and _hero.bot:
					_hero.bot.celebrate()
				_rebuild(id))
		if ok and _first == null:
			_first = b
	# [hud2] A button that can't be pressed says why (the tip's last line, in soft red), so it is a
	# stop for the d-pad too (MenuNav skips only disabled buttons with nothing to say).
	var reason: String = GlimBench.reason_text(id) if b.disabled else ""
	b.tooltip_text = TipPanel.text(track_name, price_text, reason)
	hb.add_child(b)
	return pc


func _settings_player() -> TunesPicker:
	if not Glim.is_found() or not is_instance_valid(world):
		return null
	return world.get_node_or_null("TunesPicker") as TunesPicker


func _open_settings() -> void:
	if not is_open:
		return
	var player := _settings_player()
	var juno := JunoHub.of(world)
	if player and juno and juno.is_open:
		juno.go("music")
	elif player:
		close_panel()
		player.open.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if Settings.just_pressed(event, "pause") or Settings.just_pressed(event, "ui_cancel") or MenuNav.opener(event, JunoHub.ACTION):
		close_panel()
		get_viewport().set_input_as_handled()


## The Locker previews earned designs on its own Glim. Only Equip updates
## the live companion. Locked designs never reach the preview model.
class GlimLooksEditor extends HBoxContainer:
	const Studio := preload("res://ui/glim_studio.gd")
	var director: GlimDirector
	var _index := 0
	var _preview: GlimBot
	var _unknown: Control
	var _title: Label
	var _detail: Label
	var _counter: Label
	var _equip: Button
	var _next: Button
	var _swatches: VBoxContainer
	var _studio: Studio
	var _hat_choice := ""
	var _families := Glim.hat_families()
	var _hat_cells: Dictionary = {}
	var _tones: Dictionary = {}
	var _tone_row: HBoxContainer
	var _tone_name: Label
	var _direction_row: HBoxContainer
	var _direction_buttons: Array[Button] = []
	var _hat_wear: Button
	var _hat_remove: Button
	var _hat_count: Label
	var _hat_name: Label
	var _hat_carousel: HBoxContainer
	var _hint: Label
	var _monogram: HBoxContainer
	var _initial: LineEdit
	var _apply_letter: Button

	func _ready() -> void:
		if not Glim.can_style():
			return
		Glim.remember_designs()
		add_theme_constant_override("separation", 22)
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", 6)
		left.custom_minimum_size.x = 288
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.size_flags_stretch_ratio = 0.82
		add_child(left)
		var head := HBoxContainer.new()
		left.add_child(head)
		var back := HoloFrame.step_button(-1,tr("Previous design"),_page_design)
		head.add_child(back)
		_title = Inst.text("", 22, Color.WHITE, Inst.strong())
		_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.add_child(_title)
		_next = HoloFrame.step_button(1,tr("Next design"),_page_design)
		head.add_child(_next)
		var well := PanelContainer.new()
		well.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		well.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left.add_child(well)
		_studio = Studio.new(Vector2i(244, 171))
		HoloFrame.instrument(well)
		well.add_child(_studio)
		_unknown = Control.new()
		_unknown.custom_minimum_size = Vector2(244,171)
		_unknown.draw.connect(_shadow)
		_unknown.resized.connect(_unknown.queue_redraw)
		_unknown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		well.add_child(_unknown)
		_preview = GlimBot.new()
		_studio.present(_preview)
		left.add_child(ModelPreview.turn_hint())
		var info := HBoxContainer.new()
		left.add_child(info)
		_counter = BenchKit.caps("")
		_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(_counter)
		_make_initial(info)
		_detail = BenchKit.body("", UITheme.CREAM, 16)
		_detail.custom_minimum_size.y = 42
		left.add_child(_detail)
		_equip = BenchKit.big_button()
		_equip.name = "EquipDesign"
		_equip.custom_minimum_size = Vector2(180, 42)
		_equip.add_theme_font_size_override("font_size", 16)
		_equip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_equip.pressed.connect(_wear_design)
		left.add_child(_equip)
		var right := VBoxContainer.new()
		right.custom_minimum_size.x = 324
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.add_theme_constant_override("separation", 8)
		add_child(right)
		_hat_choice = Glim.equipped_hat()
		_make_hats(right)
		_swatches = VBoxContainer.new()
		_swatches.add_theme_constant_override("separation", 5)
		right.add_child(_swatches)
		for i: int in Glim.designs().size():
			if Glim.designs()[i]["id"] == Glim.equipped_design():
				_index = i
		rebuild()

	func _make_initial(info: HBoxContainer) -> void:
		_monogram = HBoxContainer.new()
		_monogram.add_theme_constant_override("separation", 6)
		info.add_child(_monogram)
		_monogram.add_child(UITheme.label(tr("Initial"), 15, UITheme.CREAM))
		_initial = LineEdit.new()
		_initial.name = "HatInitial"
		_initial.max_length = 1
		_initial.custom_minimum_size = Vector2(52, 36)
		_initial.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_initial.select_all_on_focus = true
		_initial.text = Glim.hat_initial()
		_initial.text_changed.connect(_try_initial)
		_initial.text_submitted.connect(func(_text: String) -> void: _save_initial())
		_monogram.add_child(_initial)
		LetterGrid.attach(_initial)
		_apply_letter = Button.new()
		_apply_letter.text = tr("Apply")
		_apply_letter.disabled = true
		Inst.secondary(_apply_letter)
		_apply_letter.pressed.connect(_save_initial)
		_monogram.add_child(_apply_letter)

	func _try_initial(value: String) -> void:
		var clean := Glim.clean_initial(value)
		var invalid := clean == "" and not value.strip_edges().is_empty()
		_apply_letter.disabled = invalid or clean == Glim.hat_initial()
		_preview.preview_initial(Glim.hat_initial() if invalid else clean)

	func _save_initial() -> void:
		if _apply_letter.disabled or not Glim.set_hat_initial(_initial.text):
			return
		_initial.text = Glim.hat_initial()
		_try_initial(_initial.text)
		_preview.celebrate()
		Audio.play("click", 1.3, -6.0)
		_initial.grab_focus()

	func _page_design(step: int) -> void:
		_index = posmod(_index + step, Glim.designs().size())
		Audio.play("click", 1.1, -8.0)
		_show_design()

	func _page_hat(step: int) -> void:
		var ids := [""]
		for item: Dictionary in Glim.hats():
			if Glim.hat_owned(item.id):
				ids.append(item.id)
		_try_hat(ids[posmod(ids.find(_hat_choice)+step,ids.size())])

	func _shadow() -> void:
		var c := _unknown.size*0.5
		var r := minf(c.x*(0.56 if _index==1 else 0.45),c.y*0.74)
		var ink := Color("02050a")
		_unknown.draw_circle(c,r,ink,true,-1,true)
		var design := str(Glim.designs()[_index].id)
		var tips: Array = {
			"bumble":[Vector2(1.54,-0.99),Vector2(1.67,-0.18)],
			"leafwing":[Vector2(1.92,-0.92),Vector2(1.55,0.36)],
			"manta":[Vector2(2.14,-0.23),Vector2(1.45,0.51)],
			"sunbird":[Vector2(2.02,-0.9),Vector2(1.87,-0.35),Vector2(1.67,0.25)],
			"moon_moth":[Vector2(1.8,-1.22),Vector2(1.62,0.37),Vector2(1.4,1.05)]
		}.get(design,[])
		for side in [-1,1]:
			for tip: Vector2 in tips:
				var start := c+Vector2(0.75*side,-0.1)*r
				var end := c+Vector2(tip.x*side,tip.y)*r
				var width := 0.29 if design in ["bumble","moon_moth"] else 0.17
				var axis := (end-start).normalized().orthogonal()*r*width
				var outline := PackedVector2Array()
				for j in 40:
					var a := j*TAU/40
					outline.append(start.lerp(end,0.5+0.5*cos(a))+axis*sin(a))
				_unknown.draw_colored_polygon(outline,ink)
		_unknown.draw_set_transform(c+Vector2(0,r*1.17),0,Vector2(1,0.2))
		_unknown.draw_circle(Vector2.ZERO,r*0.42,HoloFrame.EDGE,false,2,true)
		_unknown.draw_set_transform(Vector2.ZERO)


	func _show_design() -> void:
		var d: Dictionary = Glim.designs()[_index]
		var id := str(d["id"])
		var current := Glim.equipped_design() == id
		var unlocked := Glim.design_unlocked(id)
		_title.text = tr(str(d["name"]))
		_counter.text = tr("Design %d / %d") % [_index + 1, Glim.designs().size()]
		_detail.text = tr(str(d["desc"])) if unlocked else Glim.design_hint(id)
		_detail.modulate = Color.WHITE if unlocked else UITheme.GOLD
		_equip.text = tr("Equipped") if current else (tr("Equip") if unlocked else tr("Locked"))
		_equip.disabled = current or not unlocked
		_equip.tooltip_text = "" if unlocked else Glim.design_hint(id)
		_unknown.visible = not unlocked
		_unknown.queue_redraw()
		_studio.visible = unlocked
		_preview.visible = unlocked
		_monogram.visible = unlocked and not _hat_choice.is_empty()
		if unlocked:
			_preview.preview_design(id)
			_studio.reset_view()
		_preview.set_process(unlocked)

	func _wear_design() -> void:
		if not Glim.equip_design(str(Glim.designs()[_index]["id"])):
			return
		if director:
			director.refresh()
		Audio.play("click", 1.3, -6.0)
		if _equip.has_focus():
			_next.grab_focus()
		_show_design()
		_preview.celebrate()

	func _make_hats(right: VBoxContainer) -> void:
		var bar := HBoxContainer.new()
		right.add_child(bar)
		_hat_count = UITheme.label("", 18, UITheme.CREAM)
		_hat_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(_hat_count)
		_hat_wear = Button.new()
		_hat_wear.name = "WearHat"
		_hat_wear.text = tr("Wear hat")
		_hat_wear.custom_minimum_size = Vector2(102, 38)
		Inst.primary(_hat_wear)
		_hat_wear.pressed.connect(_change_hat.bind(false))
		bar.add_child(_hat_wear)
		_hat_remove = Button.new()
		_hat_remove.name = "RemoveHat"
		_hat_remove.text = tr("Remove hat")
		_hat_remove.custom_minimum_size = Vector2(108, 38)
		Inst.secondary(_hat_remove)
		_hat_remove.pressed.connect(_change_hat.bind(true))
		bar.add_child(_hat_remove)
		_hat_name = Label.new()
		_hat_carousel = HBoxContainer.new()
		right.add_child(_hat_carousel)
		_hat_carousel.add_child(HoloFrame.step_button(-1,tr("Previous hat"),_page_hat))
		_hat_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hat_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_hat_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_hat_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hat_carousel.add_child(_hat_name)
		_hat_carousel.add_child(HoloFrame.step_button(1,tr("Next hat"),_page_hat))
		var grid := HFlowContainer.new()
		right.add_child(grid)
		for shape: String in _families:
			var b := Button.new()
			b.name = "HatSlot" + str(_hat_cells.size())
			b.clip_text = true
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 39)
			b.add_theme_font_override("font", UITheme.face("semibold"))
			b.add_theme_font_size_override("font_size", 14)
			b.pressed.connect(_try_family.bind(shape))
			grid.add_child(b)
			_hat_cells[shape] = b
		_tone_row = HBoxContainer.new()
		_tone_row.add_theme_constant_override("separation", 7)
		right.add_child(_tone_row)
		for item: Dictionary in Glim.hats():
			if not item.has("color"):
				continue
			var id := str(item["id"])
			var b := Button.new()
			b.name = "HatTone" + str(_tones.size())
			b.custom_minimum_size = Vector2(38, 38)
			b.pressed.connect(_try_hat.bind(id))
			_tone_row.add_child(b)
			_tones[id] = b
		_tone_name = UITheme.label("", 15, UITheme.CREAM)
		_tone_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tone_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_tone_row.add_child(_tone_name)
		_direction_row = HBoxContainer.new()
		_direction_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tone_row.add_child(_direction_row)
		for title: String in [tr("Forward"), tr("Backward")]:
			var b := Button.new()
			b.text = title
			b.custom_minimum_size.y = 38
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.toggle_mode = true
			b.pressed.connect(_face_cap.bind(not _direction_buttons.is_empty()))
			Inst.secondary(b)
			b.add_theme_stylebox_override("pressed", UITheme.box(UITheme.CHOSEN, UITheme.ICE, 1, 5, 4))
			b.add_theme_color_override("font_pressed_color", UITheme.CHOSEN_INK)
			_direction_row.add_child(b)
			_direction_buttons.append(b)
		_hint = UITheme.label(tr("Find hats in the trash."), 14, UITheme.MUTED)
		right.add_child(_hint)
		right.add_child(HSeparator.new())

	func _family_name(shape: String) -> String:
		match shape:
			"cap": return tr("Baseball Cap")
			"beanie": return tr("Pom-Pom Beanie")
			"bucket": return tr("Bucket Hat")
			_: return tr(str(Glim.look("hats", shape)["name"]))

	func _face_cap(backward: bool) -> void:
		var current := Glim.look("hats", _hat_choice)
		if current.get("shape") != "cap":
			return
		for id: String in _families["cap"]:
			var item := Glim.look("hats", id)
			if item["color"] == current["color"] and item.get("backward", false) == backward:
				_try_hat(id)
				break

	func _show_tones() -> void:
		_tone_row.visible = _tones.has(_hat_choice)
		if not _tone_row.visible:
			return
		var item := Glim.look("hats", _hat_choice)
		var variants: Array = _families[item["shape"]]
		var back := bool(item.get("backward", false))
		_direction_row.visible = item["shape"] == "cap"
		_tone_name.visible = not _direction_row.visible
		_direction_buttons[0].set_pressed_no_signal(not back)
		_direction_buttons[1].set_pressed_no_signal(back)
		_tone_name.text = tr(str(item["name"]))
		for id: String in _tones:
			var b: Button = _tones[id]
			var dye := Glim.look("hats", id)
			b.visible = id in variants and dye.get("backward", false) == back
			if not b.visible:
				continue
			var color := Color.html(str(dye["color"]))
			var chosen := id == _hat_choice
			b.tooltip_text = tr(str(dye["name"]))
			b.text = "•" if chosen else ""
			b.add_theme_color_override("font_color", Inst.INK)
			b.add_theme_stylebox_override("normal", UITheme.box(color, UITheme.CREAM if chosen else Inst.INK, 3 if chosen else 1, 19, 1))
			b.add_theme_stylebox_override("hover", UITheme.box(color, UITheme.GOLD, 2, 19, 1))
			b.add_theme_stylebox_override("focus", UITheme.box(Color.TRANSPARENT, UITheme.GOLD, 2, 19, 0))

	func _show_hats() -> void:
		if not Glim.hat_owned(_hat_choice):
			_hat_choice = Glim.equipped_hat()
		var found := 0
		var worn := Glim.equipped_hat()
		for shape: String in _hat_cells:
			var variants: Array = _families[shape]
			var b: Button = _hat_cells[shape]
			var owned := Glim.hat_owned(variants.front())
			b.disabled = not owned
			b.visible = owned and variants.size() > 1
			b.custom_minimum_size.x = 110
			b.text = _family_name(shape) if owned else "???"
			b.tooltip_text = b.text if owned else _hint.text
			if not owned:
				continue
			found += 1
			var chosen := _hat_choice in variants
			Inst.tab(b, chosen)
			if worn in variants:
				b.text = "• " + b.text
				b.tooltip_text += "   " + tr("Equipped")
		_show_tones()
		_hat_count.text = tr("Hats") + "   %d / %d" % [found, _hat_cells.size()]
		_hint.visible = found == 0
		_hat_carousel.visible = found > 0
		_hat_name.text = tr("No hat") if _hat_choice.is_empty() else tr(str(Glim.look("hats",_hat_choice)["name"]))
		_hat_wear.visible = _hat_choice != "" and _hat_choice != worn
		_hat_remove.visible = worn != ""
		_monogram.visible = _preview.visible and not _hat_choice.is_empty()
		_preview.preview_hat(_hat_choice)
		_studio.reset_view()

	func _try_family(shape: String) -> void:
		var variants: Array = _families[shape]
		var worn := Glim.equipped_hat()
		if _hat_choice in variants or worn in variants:
			_try_hat(worn)
		else:
			_try_hat(variants.front())

	func _try_hat(id: String) -> void:
		if not Glim.can_style() or not Glim.hat_owned(id):
			return
		_hat_choice = id
		if not _preview.visible:
			_show_equipped_design()
		_show_hats()
		Audio.play("click", 1.1, -8.0)

	func _show_equipped_design() -> void:
		for i: int in Glim.designs().size():
			if str(Glim.designs()[i]["id"]) == Glim.equipped_design():
				_index = i
				break
		_show_design()

	func _change_hat(remove: bool) -> void:
		var last := Glim.equipped_hat() if remove else _hat_choice
		if not Glim.equip_hat("" if remove else _hat_choice):
			return
		# Wearing a preview also keeps its visible monogram. Removing the
		# hat discards unconfirmed edits without erasing the saved initial.
		if not remove and not _apply_letter.disabled:
			Glim.set_hat_initial(_initial.text)
		_initial.text = Glim.hat_initial()
		_try_initial(_initial.text)
		_hat_choice = Glim.equipped_hat()
		if not _preview.visible:
			_show_equipped_design()
		var shape := str(Glim.look("hats", last).get("shape", last))
		if _hat_cells.has(shape):
			(_hat_carousel.get_child(0) as Button).grab_focus()
		rebuild()
		_preview.celebrate()
		Audio.play("click", 1.3, -6.0)

	func rebuild() -> void:
		_show_design()
		_show_hats()
		for c: Node in _swatches.get_children():
			_swatches.remove_child(c)
			c.queue_free()
		for slot: String in Glim.SLOTS:
			var names := {"shells": tr("Shell"), "glows": tr("Glow"), "tops": tr("Top")}
			_swatches.add_child(UITheme.label(names[slot], 16, UITheme.CREAM))
			var row := HFlowContainer.new()
			row.add_theme_constant_override("h_separation", 6)
			row.add_theme_constant_override("v_separation", 6)
			_swatches.add_child(row)
			for l: Variant in Glim.looks(slot):
				row.add_child(_swatch(slot, l as Dictionary))

			if slot == "shells":
				var pair := Button.new()
				pair.text = tr("Match Lumi")
				var shell := Glim.paired_shell(str(LumiStyle.current().get("preset", Designs.current())))
				pair.disabled = not Glim.look_unlocked("shells", shell)
				pair.pressed.connect(func() -> void:
					if not pair.disabled and Glim.can_style() and Glim.wear("shells", shell):
						Glim.wear("glows", "matched")
						if director:
							director.refresh()
						rebuild())
				row.add_child(pair)

	func _swatch(slot: String, l: Dictionary) -> Button:
		var id: String = str(l["id"])
		var b := Button.new()
		b.name = slot + "_" + id
		b.custom_minimum_size = Vector2(0, 38)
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
		elif Glim.for_sale(slot, id):
			b.text = Currencies.cost_text(u["cost"])
			b.tooltip_text = hint_text
			b.disabled = not GameState.can_afford_all(u["cost"])
		else:
			b.text = ""
			b.tooltip_text = hint_text
			b.disabled = true
		if slot == "tops" and Glim.equipped_hat() != "":
			b.disabled = true
			b.tooltip_text = tr("Remove hat")
		var col: Color = Color.html(str(l.get("color", "#2a3036"))) if open and l.has("color") else Color(0.035, 0.095, 0.13)
		if open and slot == "glows":
			col = Glim.light_for(Glim.worn("shells"), id)
		var border: Color = UITheme.ICE if worn else Color(1, 1, 1, 0.12)
		b.add_theme_stylebox_override("normal", UITheme.box(col, border, 2 if worn else 1, 6, 10))
		b.add_theme_stylebox_override("hover", UITheme.box(col.lightened(0.08), UITheme.ICE, 1, 6, 10))
		b.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), UITheme.GOLD, 2, 6, 10))
		var ink := Inst.INK if col.srgb_to_linear().get_luminance() > 0.22 else Color.WHITE
		for state: String in ["font_color", "font_focus_color", "font_hover_color"]:
			b.add_theme_color_override(state, ink if open else UITheme.MUTED)
		if not open:
			HoloFrame.mark_locked(b)
			b.tooltip_text = tr("Locked") + (" · " + hint_text if hint_text != "" else "")
		b.pressed.connect(func() -> void:
			if b.disabled or not Glim.can_style():
				return
			if not Glim.look_unlocked(slot, id) and not Glim.buy_look(slot, id):
				return
			if not Glim.wear(slot, id):
				return
			if slot == "tops":
				_hat_choice = ""
			Audio.play("click", 1.3, -6.0)
			if director:
				director.refresh()
			var refocus := b.has_focus()
			rebuild()
			if refocus:
				var replacement := _swatches.find_child(slot + "_" + id, true, false) as Button
				if replacement:
					_focus_if_visible.call_deferred(replacement))
		return b

	func _focus_if_visible(b: Button) -> void:
		if is_instance_valid(b) and b.is_visible_in_tree():
			b.grab_focus()
