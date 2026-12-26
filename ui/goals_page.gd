class_name GoalsPage
extends CanvasLayer
## Juno's Goals page (G, or Juno > Goals): the goal Lumi is on with its reason and progress, the
## steps of this chapter with the finished ones ticked, and how the base and the planet are doing.
## It only reads what the goal card (story/objectives.gd, story/goals.gd) and the map already know.
## Steps still to come are counted, never named. The small card on the HUD is ui/objective_card.gd.
## The game waits behind it, as behind the Codex and Juno's upgrades: a radio line goes on afterwards.

const FavourGuide := preload("res://ui/favour_guide.gd")
const REFRESH_S: float = 0.4
## Finished steps listed where a planet has no chapters.
const PAST: int = 8
const SCROLL_PX: int = 64
const TWO_COLUMNS_W: float = 720.0

var hub: JunoHub
var is_open: bool = false
var _root: Control
var _panel: PanelContainer
var _name: Label
var _chapter: Label
var _map: Button
var _scroll: ScrollContainer
var _columns: BoxContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _pic: StepIcons.Picture
var _title: Label
var _key: PanelContainer  # the key a first step ends in
var _why: Label
var _hint: Label
var _progress: HBoxContainer
var _bar: ProgressBar
var _count: Label
var _chips: HFlowContainer
var _guide := FavourGuide.new()
var _favours_panel: PanelContainer
var _favours: VBoxContainer
var _favours_head: Label
var _shown_favours: Array[Dictionary] = []
var _steps_name: Label
var _steps: VBoxContainer
var _base: VBoxContainer
var _base_head: Label
var _planet_head: Label
var _base_name: Label
var _base_pct: Label
var _base_bar: ProgressBar
var _base_note: Label
var _planet_name: Label
var _planet_pct: Label
var _planet_bar: ProgressBar
var _planet_note: Label
var _rows: VBoxContainer
var _way: Label
var _t: float = 0.0
var _steps_sig: String = ""
var _rows_sig: String = ""
var _chips_sig: String = ""
var _hud_root: Control
var _under: Array[CanvasLayer] = []


func _init(p_hub: JunoHub = null) -> void:
	hub = p_hub


func _ready() -> void:
	name = "GoalsPage"
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	_root.visible = false
	add_child(_root)
	_root.add_child(HoloFrame.vignette())
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Inst.panel(18))
	_root.add_child(_panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	_panel.add_child(page)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	page.add_child(head)
	var title := Inst.header("")
	_name = title.get_child(1) as Label
	head.add_child(title)
	_chapter = _text(16, UITheme.ICE)
	_chapter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_chapter)
	_map = Button.new()
	_map.name = "OpenMap"
	_map.custom_minimum_size = Vector2(0, 38)
	_map.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_map.pressed.connect(func() -> void: hub.go("map"))
	head.add_child(_map)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.focus_mode = Control.FOCUS_NONE
	page.add_child(_scroll)
	_columns = BoxContainer.new()
	_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override("separation", 16)
	var edge := MarginContainer.new()
	edge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edge.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(edge)
	edge.add_child(_columns)
	var bar := _scroll.get_v_scroll_bar()
	bar.visibility_changed.connect(func() -> void: edge.add_theme_constant_override("margin_right", 10 if bar.visible else 0))
	_left = _column(1.55)
	_right = _column(1.0)
	_build_now()
	var repairs := _box(_left)
	_favours_panel = repairs.get_parent() as PanelContainer
	_favours_panel.visible = false
	_favours_head = _caption(repairs)
	_favours = VBoxContainer.new()
	_favours.add_theme_constant_override("separation", 10)
	repairs.add_child(_favours)
	var steps := _box(_left)
	steps.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	_steps_name = _caption(steps)
	_steps = VBoxContainer.new()
	_steps.add_theme_constant_override("separation", 8)
	steps.add_child(_steps)
	_build_state()
	_root.resized.connect(_fit)
	Settings.changed.connect(func() -> void: _steps_sig = "")


func _column(share: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = share
	v.add_theme_constant_override("separation", 12)
	_columns.add_child(v)
	return v


func _box(into: Control) -> VBoxContainer:
	var pc := PanelContainer.new()
	var look := UITheme.row_box()
	look.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", look)
	into.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	return v


## Text that wraps inside its column.
static func _text(px: int, color: Color, weight: String = "") -> Label:
	var l := Inst.text("", px, color, UITheme.face(weight) if weight != "" else null)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func _caption(into: Control) -> Label:
	var l := Inst.text("", 14, UITheme.ICE, UITheme.face("semibold", 1))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	into.add_child(l)
	return l


static func _meter(into: Control, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	b.custom_minimum_size = Vector2(60, 8)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	GlobeView._meter(b, color)
	into.add_child(b)
	return b


func _build_now() -> void:
	var now := _box(_left)
	((now.get_parent() as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat).border_color = Color(UITheme.GOLD, 0.45)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	now.add_child(row)
	_pic = StepIcons.Picture.new("star", 56.0, UITheme.ICE)
	row.add_child(_pic)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 6)
	row.add_child(words)
	_title = _text(24, UITheme.CREAM, "semibold")
	words.add_child(_title)
	_key = PanelContainer.new()
	_key.add_theme_stylebox_override("panel", ObjectiveCard.key_style())
	_key.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_key.add_child(Inst.text("", 16, UITheme.GOLD, UITheme.face("bold")))
	words.add_child(_key)
	_why = _text(16, UITheme.CREAM)
	words.add_child(_why)
	_hint = _text(16, UITheme.GOLD)
	words.add_child(_hint)
	_progress = HBoxContainer.new()
	_progress.add_theme_constant_override("separation", 12)
	words.add_child(_progress)
	_bar = _meter(_progress, UITheme.GOLD)
	_count = Inst.text("", 16, UITheme.CREAM, UITheme.face("semibold"))
	_progress.add_child(_count)
	_chips = HFlowContainer.new()
	_chips.add_theme_constant_override("h_separation", 20)
	words.add_child(_chips)


func _build_state() -> void:
	_base = _box(_right)
	_base_head = _caption(_base)
	var b := _state(_base)
	_base_name = b[0]
	_base_pct = b[1]
	_base_bar = b[2]
	_base_note = b[3]
	var world_box := _box(_right)
	world_box.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	_planet_head = _caption(world_box)
	var p := _state(world_box)
	_planet_name = p[0]
	_planet_pct = p[1]
	_planet_bar = p[2]
	_planet_note = p[3]
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	world_box.add_child(_rows)
	_way = _text(15, UITheme.CREAM)
	world_box.add_child(_way)


## A place: its name and share, a bar, a line. [name, share, bar, line]
func _state(into: Control) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	into.add_child(row)
	var who := _text(19, UITheme.CREAM, "semibold")
	row.add_child(who)
	var share := Inst.text("", 19, UITheme.CREAM, UITheme.face("semibold"))
	row.add_child(share)
	var bar := _meter(into, UITheme.ICE)
	var note := _text(15, UITheme.MUTED)
	into.add_child(note)
	return [who, share, bar, note]


# --- Open and shut ----------------------------------------------------------------------------------

func open() -> void:
	if is_open:
		return
	is_open = true
	_steps_sig = ""
	_rows_sig = ""
	_chips_sig = ""
	_name.text = tr("Goals").to_upper()  # here, so that another language shows at once
	_map.text = tr("Open the map")
	_base_head.text = tr("This base").to_upper()
	_planet_head.text = tr("Base areas").to_upper()
	_hide_play()
	_fit()
	refresh()
	_scroll.scroll_vertical = 0
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.15)
	_map.grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	get_tree().paused = false
	HoloFrame.show_hud(_under)
	if is_instance_valid(_hud_root):
		EventBus.ui_modal_changed.emit(false)
	_hud_root = null


## Nothing of the HUD shows through. What another screen had already put away stays away afterwards.
func _hide_play() -> void:
	_under = HoloFrame.hide_hud(get_tree(), layer)
	get_tree().paused = true
	var hud := hub.world.get("hud") as HUD
	if hud and hud._root.visible:
		_hud_root = hud._root
		EventBus.ui_modal_changed.emit(true)


## In the frame of Juno's other pages. Large screens enlarge it; a small one keeps the text's size
## and the page scrolls.
func _fit() -> void:
	var view := _root.size
	if view.y <= 0.0:
		return
	var at := JunoHub.page_rect(view)
	var k := maxf(1.0, JunoHub.page_scale(view))
	var wide := minf(view.x - 28.0, JunoHub.PAGE.x * k)
	_panel.scale = Vector2.ONE * k
	_panel.position = Vector2(roundf((view.x - wide) * 0.5), at.position.y)
	_panel.size = Vector2(wide, at.size.y) / k
	_columns.vertical = _panel.size.x < TWO_COLUMNS_W


# --- What it says -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_open:
		return
	_t += delta
	if _t >= REFRESH_S:
		refresh()


func refresh() -> void:
	_t = 0.0
	var story := hub.world.get("objectives") as Objectives
	_show_now(story)
	_show_favours()
	_show_steps(story)
	_show_state()


## Above the chapter history so this stays visible even before the survey
## map opens. No new focus target. The page already scrolls on keyboard and pad.
func _show_favours() -> void:
	var rows := _guide.rows(PlanetSteps.planet(), GameState.flags)
	if is_same(rows, _shown_favours):
		return
	_shown_favours = rows
	_favours_panel.visible = not rows.is_empty()
	for old: Node in _favours.get_children():
		_favours.remove_child(old)
		old.queue_free()
	_favours_head.text = tr("Favours in progress").to_upper()
	for row: Dictionary in rows:
		var line := VBoxContainer.new()
		line.add_theme_constant_override("separation", 2)
		_favours.add_child(line)
		var title := _text(16, UITheme.CREAM, "semibold")
		title.text = tr("%s  ·  %s") % [row["place"], row["title"]]
		line.add_child(title)
		var what := _text(16, UITheme.ICE)
		what.text = row["action"]
		line.add_child(what)


func _show_now(story: Objectives) -> void:
	var def: Dictionary = story.current() if story else {}
	var card := hub._goals()
	var first: Array[String] = ["", ""]
	if card:
		first = ObjectiveCard.split_key(ChecklistCard._strip_bb(card._sub), ObjectiveCard.key_of(card._sub))
	var small := first[0]
	(_key.get_child(0) as Label).text = first[1]
	_key.visible = first[1] != ""
	_chapter.text = story.chapter_label() if story else ""
	_chips.visible = false
	_progress.visible = false
	_hint.text = ""
	if def.is_empty():
		_pic.set_kind("check" if small == "" else "star")
		if small != "":
			_title.text = small
			_why.text = ""
		elif story == null or not story.revealed:
			_title.text = tr("Follow the prompts on screen to get started.")
			_why.text = ""
		else:
			_title.text = tr("Every goal here is done.")
			_why.text = tr("Open the Codex to see what you've found.")
	else:
		var said := Objectives.texts(def)
		_pic.set_kind(ObjectiveCard.picture_of(def))
		_title.text = said[0].replace("Mk ", "Mk\u00a0")
		_why.text = said[1]
		if small != "":
			_hint.text = small + ("   " + first[1] if first[1] != "" else "")
			_key.visible = false
		elif not story.situation_price:
			var hint := ObjectiveCard.one_direction(def, story.situation, story.situation_kind)
			_hint.text = "" if hint in said[1] else hint
		var pr := story.progress(true, def)
		_progress.visible = float(pr[0]) >= 0.0 or str(pr[1]) != ""
		_bar.visible = float(pr[0]) >= 0.0
		_bar.value = clampf(float(pr[0]), 0.0, 1.0)
		_count.text = str(pr[1])
		_show_price(story.step_price(def))
	_why.visible = _why.text != ""
	_hint.visible = _hint.text != ""


## What the goal costs, while it can't be paid yet.
func _show_price(price: Dictionary) -> void:
	if price.is_empty() or GameState.can_afford_all(price):
		return
	var due := Currencies.fold(price)
	var sig := str(due.keys())
	if sig != _chips_sig:
		_chips_sig = sig
		for c: Node in _chips.get_children():
			_chips.remove_child(c)
			c.queue_free()
		for id: String in Currencies.IDS:
			if float(due.get(id, 0.0)) > 0.0:
				_chips.add_child(ObjectiveCard.CostChip.new(id))
	for c: Node in _chips.get_children():
		var chip := c as ObjectiveCard.CostChip
		chip.set_need(float(due[chip.currency]))
	_chips.visible = _chips.get_child_count() > 0
	_progress.visible = _progress.visible and not _chips.visible


## The chapter's steps: {done: titles, now: title, later: how many}. `later` never says which.
static func steps_of(story: Objectives) -> Dictionary:
	var out := {"done": [], "now": "", "later": 0}
	if story == null:
		return out
	var ids := story._chain_ids()
	var here := story.chapter()
	var goal := story._goal_index()
	var all := story.chain.duplicate()
	var g := story.goals()
	var known := Chapters.goal_ids()
	if g:
		all.append_array(g.chain)
	for i: int in all.size():
		var def: Dictionary = all[i]
		var gi := i - story.chain.size()
		var now := i == story.step if gi < 0 else gi == goal
		if not now and here >= 0:
			var id := str(def.get("id", ""))
			# The card passes over what was left behind before the main route (Goals.verdance_card_index).
			if gi >= 0 and (id not in known or gi < g._route_start):
				continue
			if (Chapters.of_step(i, ids) if gi < 0 else Chapters.of_goal(id, ids)) != here:
				continue
		if now:
			out.now = Objectives.task_title(def)
		elif i < story.step if gi < 0 else g.is_done(gi):
			out.done.append(Objectives.task_title(def))
		else:
			out.later += 1
	if here < 0:
		out.done = out.done.slice(-PAST)
		out.later = 0
	return out


func _show_steps(story: Objectives) -> void:
	var g := story.goals() if story else null
	var learning := story != null and not story.revealed  # the first keys: the card is about those
	var sig := "%s|%s|%s|%s|%s|%s" % [learning, story.step if story else -1, story._goal_index() if story else -1,
		g.done_count() if g else 0, story.chapter() if story else -1, TranslationServer.get_locale()]
	if sig == _steps_sig:
		return
	_steps_sig = sig
	for c: Node in _steps.get_children():
		_steps.remove_child(c)
		c.queue_free()
	var steps := steps_of(story)
	if learning and steps.now != "":  # the list would name another job as the one to do
		steps.now = ""
		steps.later += 1
	for t: String in steps.done:
		_step_row("done", t)
	if steps.now != "":
		_step_row("now", steps.now)
	if steps.later > 0:
		_step_row("later", tr_n("%d more step in this chapter", "%d more steps in this chapter", steps.later) % steps.later)
	_steps_name.get_parent().get_parent().visible = _steps.get_child_count() > 0
	_steps_name.text = (tr("This chapter") if story and story.chapter() >= 0 else tr("Goals")).to_upper()


func _step_row(state: String, words: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_steps.add_child(row)
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(20, 22)
	mark.draw.connect(_draw_mark.bind(mark, state))
	row.add_child(mark)
	var l := _text(16, UITheme.CREAM if state == "now" else UITheme.MUTED, "semibold" if state == "now" else "")
	l.text = words
	row.add_child(l)


## A tick for a finished step, a filled ring for this one, an open ring for what is still to come.
static func _draw_mark(on: Control, state: String) -> void:
	var c := Vector2(10, 11)
	match state:
		"done":
			on.draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-2, 5), c + Vector2(7, -5)]), UITheme.GREEN, 2.2, true)
		"now":
			on.draw_arc(c, 7.0, 0.0, TAU, 28, UITheme.GOLD, 1.8, true)
			on.draw_circle(c, 3.5, UITheme.GOLD, true, -1.0, true)
		_:
			on.draw_arc(c, 6.0, 0.0, TAU, 28, Color(UITheme.MUTED, 0.7), 1.5, true)


func _show_state() -> void:
	var so := hub._so()
	var map: GlobeView = so.layers.survey if so and so.layers else null
	if map == null or not map.progress_mode():
		_right.visible = false
		return
	_right.visible = true
	var pr := map.survey_progress()
	var local: Dictionary = pr.local
	_base.get_parent().visible = not local.is_empty() and int(local.get("n", 0)) > 0
	if _base.get_parent().visible:
		_base_name.text = str(local.get("name", ""))
		_fill(_base_pct, _base_bar, int(local.ok), int(local.n))
		_base_note.text = _base_line(so)
		_base_note.visible = _base_note.text != ""
	_planet_name.text = tr(str(Economy.planet.get("name", "Verdance")))
	_fill(_planet_pct, _planet_bar, int(pr.ok), int(pr.n))
	_planet_note.text = tr("%d of %d bases clean") % [int(pr.done), int(pr.total)]
	_way.text = Objectives.way_label()
	_way.visible = _way.text != ""
	var sig := TranslationServer.get_locale()
	for a: Dictionary in pr.rows:
		sig += "|%s:%s:%s:%s" % [a.get("name", ""), GlobeView._area_pct(a), a.get("kind", ""), a.get("here", false)]
	if sig == _rows_sig:
		return
	_rows_sig = sig
	for c: Node in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var hidden := 0
	for a: Dictionary in pr.rows:
		if str(a.get("kind", "locked")) == "locked":
			hidden += 1
		else:
			_rows.add_child(map._area_row(a))
	if hidden > 0:
		_rows.add_child(map._hidden_row(hidden))


static func _fill(share: Label, bar: ProgressBar, ok: int, n: int) -> void:
	var part := float(ok) / maxf(1.0, n)
	share.text = TranslationServer.translate("%s%% clean") % HUD.fmt_area_pct(part)
	share.add_theme_color_override("font_color", UITheme.GREEN if ok >= n else UITheme.CREAM)
	GlobeView._meter(bar, UITheme.GREEN if ok >= n else UITheme.ICE)
	bar.value = part


## The base's level or its next local job, and its crew.
func _base_line(so: SliceOrbit) -> String:
	var post: HubPurpose = so.sites.purpose if so.sites else null
	if post == null:
		return ""
	var i := post.hud_site()
	var parts: Array[String] = []
	if HubPlan.is_home(post.planet, i):
		parts.append(tr("Base level %d") % int(GameState.world.get("hub_level", 1)))
	elif HubPlan.seen(i) and not HubPlan.woken(i):
		parts.append(post.status_text(i))
	var crew := post.crew_line(i)
	if crew != "":
		parts.append(crew)
	return "\n".join(parts)


# --- Input ------------------------------------------------------------------------------------------

## Nothing but the map's button to choose here, so up and down (and the d-pad, the stick) move the page.
func _input(event: InputEvent) -> void:
	if not is_open:
		return
	for way: Array in [[&"ui_up", -1], [&"ui_down", 1]]:
		if MenuNav.pressed(event, way[0]) or (event.is_echo() and event.is_action(way[0])):
			_scroll.scroll_vertical += int(way[1]) * SCROLL_PX
			get_viewport().set_input_as_handled()
