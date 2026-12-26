class_name RocketPicker
extends CanvasLayer
## [v2map] The rocket's destination list (owner note 40: travel only at the rocket, never in the
## map). E at the parked rocket on a hub's pad (planet/sites/orbit_sites.gd) opens it: the other
## hubs on this globe (nearest first, each with a Fly button), then "Other planets" once the
## system is open (the solar-system map in travel mode, ui/system_map.gd) and "Launch home" when
## the Homeward rocket is ready. Esc / B closes. Pad: prefer the first climb when offered.

signal closed
signal picked(site: int)
signal picked_with_robot(site: int, passenger: Dictionary)

var is_open: bool = false
## Rows to offer: [{"site": int, "name": String, "km": float}], in the order shown. [v6hubs]
## Optional per row: "town", "offer", "state", "robots", "tag" (HOME / NEXT STOP), "locked" (why it
## can't be flown to yet; its Fly button is off), "preferred" (initial Fly focus), "fare" (cubes
## for the flight, shown under Fly; 0 reads Free).
var entries_fn: Callable = func() -> Array: return []
## "" when the rocket can fly now, else why not (shown instead of the buttons).
var blocker_fn: Callable = func() -> String: return ""
## Optional: the solar-system map in travel mode (hidden when invalid or the system is not open).
var open_planets: Callable = Callable()
var planets_open: Callable = func() -> bool: return false
var launch_home: Callable = Callable()
var home_ready: Callable = func() -> bool: return false
## [v6hubs] Optional line beside the title ("Bases restored: 2 of 6"); "" hides it. A second line
## (after a line break) stands under the question.
var planet_line_fn: Callable = func() -> String: return ""
var _planet_line: Label
var _question: Label
var _note: Label  # under the question: what a second line of planet_line_fn says
var _scroll: ScrollContainer
## [v9c] Below the scrolling hub list: with every station and the extras listed, the list runs past
## the screen and "Other planets" (the way to the drive) sat at its very bottom, out of sight.
var _foot: VBoxContainer

var _root: Control
var _list: VBoxContainer
var _first: Button
var _hint: PromptLabel

var _taps := TapGuard.new()

const INK := UITheme.MUTED
const CREAM := UITheme.CREAM
const ICE := UITheme.ICE
const W: float = 640.0
const TEXT_W: float = 280.0


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.04, 0.07, 0.6)  # the yard behind goes quiet
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Inst.panel(20))
	# Leave room for the crew rate beside Fly, even with no passengers.
	pc.custom_minimum_size = Vector2(minf(W, get_viewport().get_visible_rect().size.x - 40.0), 0)
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pc.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pc.add_child(vb)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 12)
	var heading := Inst.header(tr("ROCKET"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(heading)
	_planet_line = Inst.text("", 15, CREAM)
	_planet_line.visible = false
	title.add_child(_planet_line)
	vb.add_child(title)
	_question = Inst.text(tr("Where to?"), 15, INK)
	_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_question)
	_note = Inst.text("", 14, INK)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.visible = false
	vb.add_child(_note)
	_scroll = ScrollContainer.new()  # [v6hubs] every restored hub is listed: the list scrolls when it is long
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	vb.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_foot = VBoxContainer.new()  # [v9c] Launch home and Other planets stay in view under the list
	_foot.add_theme_constant_override("separation", 8)
	vb.add_child(_foot)
	_hint = PromptLabel.new(tr("{ui_cancel}  close"), 13)
	_hint.align_center = true
	vb.add_child(_hint)
	MouseClose.inline(vb, tr("Close"), close)
	get_viewport().size_changed.connect(func() -> void:  # the window or the interface scale changed under the open list
		if is_open:
			_fit.call_deferred())


func open(prefer_planets: bool = false) -> void:
	if is_open:
		return
	is_open = true
	_taps.opened()
	var initial := _rebuild(prefer_planets)
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.18)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)
	if Subtitles.current:
		Subtitles.current.hush(3600.0)  # a spoken line waits behind the list and plays on after
	Audio.play("blip", 1.0, -8.0, 0.04, "menu")
	if initial:
		initial.call_deferred("grab_focus")


func _input(event: InputEvent) -> void:
	if is_open and _taps.takes(event):
		get_viewport().set_input_as_handled()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	EventBus.ui_modal_changed.emit(false)
	if Subtitles.current:
		Subtitles.current.hush(0.0)
	closed.emit()


## Hub rows shown right now (site indices), for tests and the dev hook.
func offered_sites() -> Array:
	var out: Array = []
	for e: Dictionary in entries_fn.call():
		out.append(int(e["site"]))
	return out


func _rebuild(prefer_planets: bool = false) -> Button:
	# The departure pad changed. Remove the old rows from layout before
	# focus scrolls to Fly, or their height leaves it above the viewport.
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for c: Node in _foot.get_children():
		_foot.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	_first = null
	_question.text = tr("Where to?")
	var pl_t: String = str(planet_line_fn.call())
	_planet_line.text = pl_t.get_slice("\n", 0)
	_planet_line.visible = pl_t != ""
	_note.text = pl_t.get_slice("\n", 1) if pl_t.contains("\n") else ""
	_note.visible = _note.text != ""
	var why: String = str(blocker_fn.call())
	if why != "":
		var l := UITheme.label(why, 15, CREAM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(l)
	var entries: Array = entries_fn.call()
	var previous: Button
	var preferred: Button
	if entries.is_empty():
		_list.add_child(UITheme.label(tr("No other bases found yet."), 15, UITheme.MUTED))
	for e: Dictionary in entries:
		var row := PanelContainer.new()
		var marked: bool = not e.get("home", false) and str(e.get("tag", "")) != ""
		var plate: StyleBoxFlat = Inst.row(marked)["normal"]
		plate.set_content_margin_all(12)
		row.add_theme_stylebox_override("panel", plate)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 2)
		# [v6hubs] Why go: name (+ HOME / NEXT STOP), town and distance, what it offers, its state.
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		head.add_child(Inst.text(str(e["name"]), 17, CREAM, UITheme.face("semibold")))
		if str(e.get("tag", "")) != "":
			head.add_child(Inst.text(str(e["tag"]), 12, ICE if marked else INK, UITheme.face("semibold", 1)))
		tv.add_child(head)
		var sub_t: String = tr("%.1f km") % float(e["km"])
		if str(e.get("town", "")) != "":
			sub_t = "%s  ·  %s" % [str(e["town"]), sub_t]
		var detail := HBoxContainer.new()
		detail.add_theme_constant_override("separation", 6)
		var where := Inst.text(sub_t, 13, INK)
		where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(where)
		# A plus distinguishes the one-time landmark gift from a fare.
		var gift: Dictionary = e.get("gift", {})
		for cur: String in ["cubes", "parts"]:
			var value := float(gift.get(cur, 0.0))
			if value <= 0.0:
				continue
			detail.add_child(CurrencyIcon.new(cur, 19.0))
			detail.add_child(Inst.text("+" + BigNum.from_float(value).format(), 14, CurrencyIcon.tint(cur).lerp(Color.WHITE, 0.35), UITheme.face("semibold")))
		tv.add_child(detail)
		if str(e.get("offer", "")) != "":
			var ol := Inst.text(str(e["offer"]), 15, CREAM)
			ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ol.custom_minimum_size = Vector2(TEXT_W, 0)
			tv.add_child(ol)
		var st_t: String = str(e.get("state", ""))
		if st_t == tr("New"):
			st_t = tr("Not visited yet")  # "New" alone did not say what was new
		if str(e.get("robots", "")) != "":
			st_t = "%s  ·  %s" % [st_t, str(e["robots"])] if st_t != "" else str(e["robots"])
		if st_t != "":
			var status := Inst.text(st_t, 13, INK)
			status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			status.custom_minimum_size.x = TEXT_W
			tv.add_child(status)
		if str(e.get("locked", "")) != "":
			tv.add_child(UITheme.label(str(e["locked"]), 14, CREAM))
		hb.add_child(tv)
		var b := _button(tr("Fly"), marked)
		b.disabled = why != "" or str(e.get("locked", "")) != ""
		var site: int = int(e["site"])
		b.pressed.connect(func() -> void:
			if is_open:
				close()
				picked.emit(site))
		# The price stands before its button. With passengers to pick, over it: the row is full.
		var riders := not b.disabled and not (e.get("rides", []) as Array).is_empty()
		var fly := BoxContainer.new()
		fly.vertical = riders
		fly.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fly.add_theme_constant_override("separation", 4 if riders else 12)
		if e.has("fare") and str(e.get("locked", "")) == "":
			fly.add_child(_fare(float(e["fare"])))
		fly.add_child(b)
		hb.add_child(fly)
		_list.add_child(row)
		if b.disabled:
			continue
		if _first == null:
			_first = b
		if e.get("preferred", false):
			preferred = b
		# Up and Down always browse destinations. Right is an explicit
		# choice to bring a worker, never a side effect of selecting Fly.
		if previous:
			previous.focus_neighbor_bottom = previous.get_path_to(b)
			b.focus_neighbor_top = b.get_path_to(previous)
		previous = b
		if not (e.get("rides", []) as Array).is_empty():
			_passengers(hb, b, site, e["rides"])
	if launch_home.is_valid() and bool(home_ready.call()):
		var hb2 := _button(tr("Launch home"))
		hb2.disabled = why != ""
		hb2.pressed.connect(func() -> void:
			close()
			launch_home.call())
		_foot.add_child(hb2)
		if _first == null and not hb2.disabled:
			_first = hb2
	if open_planets.is_valid() and bool(planets_open.call()):
		var pb := _button(tr("Other planets"))
		pb.pressed.connect(func() -> void:
			close()
			open_planets.call())
		_foot.add_child(pb)
		if prefer_planets:
			preferred = pb
		if _first == null:
			_first = pb
		else:
			# A full yard can list nine destinations. Up from the first
			# available flight reaches the fixed footer in a single press.
			_first.focus_neighbor_top = _first.get_path_to(pb)
			pb.focus_neighbor_bottom = pb.get_path_to(_first)
	# E toggles the list. Confirm is a separate key on a keyboard.
	var confirm := tr("{ui_accept}  confirm") + "     " if _first else ""
	_hint.set_template(confirm + tr("{ui_cancel}  close"))
	_fit.call_deferred()
	# Keep the footer shortcut on the first row even when opening elsewhere.
	return preferred if preferred else _first


func _fare(cubes: float) -> Control:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 5)
	if cubes <= 0.0:
		line.add_child(Inst.text(tr("Free"), 15, CREAM, UITheme.face("semibold")))
		return line
	line.add_child(CurrencyIcon.new("cubes", 20.0))
	line.add_child(Inst.text(Settings.fmt(BigNum.from_float(Currencies.display_price(cubes))), 15, CREAM, UITheme.face("semibold")))
	return line


func _passengers(hb: HBoxContainer, fly: Button, site: int, rides: Array) -> void:
	_question.text = tr("An idle robot you bring will work at the new base.")
	var choices := VBoxContainer.new()
	choices.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(choices)
	var previous: Button
	for passenger: Dictionary in rides:
		var name_ := str(passenger["name"])
		var model: Dictionary = Economy.robots.get(passenger["type"], {})
		var ride := _button("")
		ride.text = tr("Fly with %s") % tr(str(model.get("name", passenger["type"])))
		ride.tooltip_text = name_
		ride.custom_minimum_size.y = 40
		ride.add_theme_font_size_override("font_size", 14)
		ride.pressed.connect(func() -> void:
			if is_open:
				close()
				picked_with_robot.emit(site, passenger))
		choices.add_child(ride)
		ride.focus_neighbor_left = ride.get_path_to(fly)
		if previous:
			previous.focus_neighbor_bottom = previous.get_path_to(ride)
			ride.focus_neighbor_top = ride.get_path_to(previous)
		else:
			fly.focus_neighbor_right = fly.get_path_to(ride)
		previous = ride


## [v6hubs] The list takes the height it needs, up to what the screen leaves.
func _fit() -> void:
	var room: float = maxf(160.0, get_viewport().get_visible_rect().size.y - (228.0 if _note.visible else 200.0) - _foot.get_combined_minimum_size().y)
	_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y, room)
	_show_row.call_deferred()


## The whole row of the chosen flight is in view, not only its button.
func _show_row() -> void:
	await get_tree().process_frame
	var f: Control = get_viewport().gui_get_focus_owner() if is_open else null
	if f == null or not _list.is_ancestor_of(f):
		return
	for row: Node in _list.get_children():
		if row.is_ancestor_of(f):
			if row.get_index() == 0:
				_scroll.scroll_vertical = 0
			else:
				_scroll.ensure_control_visible(row as Control)


## `go`: the next stop. Its Fly is the one amber button of the list.
func _button(text: String, go: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(96, 42)
	if go:
		Inst.primary(b)
	else:
		Inst.secondary(b)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	# [v14travel] On a controller A is both "interact" (E: the key that opened the list) and
	# "ui_accept" (press the focused Fly): it closed the list before the button saw it, so a
	# controller could not fly at all. A presses the button; B or Start closes.
	var accept: bool = event.is_action("ui_accept")
	if Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause") or (Settings.just_pressed(event, "interact") and not accept):
		close()
		get_viewport().set_input_as_handled()
