class_name JunoHub
extends CanvasLayer
## Juno's one button (J, View on a controller): the way into the robots' orders, the goals, the
## music, the Codex and Juno's upgrades. The map (Tab) and the goals (G) have a key of their own
## as well. The button opens the page used last; a bar
## of tabs along the top changes page (click, a number key, or LT / RT) and the button closes them all.
## Each page is its own screen, in its own file. This only opens, swaps and closes them, and keeps
## the bar over them. A screen opened at its machine (the radio, the Locker) comes without the bar.
## A scan, the lens, photo mode and Garden Mode need the whole screen: their tabs start them and
## the bar goes. The button also ends the lens view. "Call vehicle" brings the hover-sled to Lumi, and
## "Show me the way" answers a player who is lost (GlimDirector.ask_way).
## "Finish this for me" does the puzzle of the current step (systems/puzzle_help.gd, Settings > Accessibility).
## One screen for the player: every page keeps to page_rect(), and the bar's cross, the button and
## Esc / B close whichever page is up.

const ACTION: String = "open_juno"
const GOALS: String = "open_goals"
# l10n:begin
const PAGES: Array[Array] = [
	["robots", "Robots"], ["goals", "Goals"], ["music", "Music"], ["codex", "Codex"],
	["upgrades", "Upgrades"], ["map", "Map"], ["vehicle", "Call vehicle"], ["scan", "Scan"], ["lens", "Lens"],
	["photo", "Photo"], ["garden", "Garden"],
	["way", "Show me the way"], ["finish", "Finish this for me"],  # last: the others keep their number keys
]
## What the two long ones are called when the row has no room for all of it.
const SHORT: Dictionary = {"way": "The way", "finish": "Finish"}  # l10n
# l10n:end
## Tabs that hand the screen over; never the page the button comes back to.
const MODES: Array[String] = ["vehicle", "scan", "lens", "photo", "garden", "way", "finish"]
const BAR_TOP: float = 12.0
const BAR_H: float = 44.0
## A hint that names a page ("press J for my upgrades") leads there for this long.
const ASK_MS: int = 90000

## The pages' shared frame at scale 1 (what the music page is drawn on).
const PAGE := Vector2(1240, 682)

## Room the bar takes from the top of the screen now (0 while it is away). The pages lay out below it.
static var inset: float = 0.0
static var _asked: String = ""
static var _asked_ms: int = 0

var world: Node
var is_open: bool = false
var page: String = ""
var _bar: PanelContainer
var _title: Label
var _keys: Array[Control] = []  # LT, RT and the close key: badges
var _confirm: PromptLabel
var _close: Button
var _tabs: Dictionary[String, Button] = {}
var _shade: CanvasLayer
var _axis_down: Dictionary[int, bool] = {}
var _goals_page: GoalsPage
## A mode selected by stepping through tabs waits for the menu's confirm button.
var _pick: String = ""


## The next press of Juno's button opens this page. Returns the button's action name.
static func ask(id: String) -> String:
	_asked = id
	_asked_ms = Time.get_ticks_msec()
	return ACTION


static func of(w: Node) -> JunoHub:
	return w.get_node_or_null("JunoHub") as JunoHub if is_instance_valid(w) else null


## Where a page of his goes: under the bar, in the middle, never stretched on a wide screen.
static func page_rect(view: Vector2) -> Rect2:
	var k := page_scale(view)
	return Rect2(((view - PAGE * k + Vector2(0, inset)) * 0.5).round(), PAGE * k)


static func page_scale(view: Vector2) -> float:
	return maxf(0.1, minf((view.x - 28.0) / PAGE.x, (view.y - 24.0 - inset) / PAGE.y))


func _ready() -> void:
	name = "JunoHub"
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	inset = 0.0
	_bar = PanelContainer.new()
	_bar.theme = UITheme.get_theme()
	_bar.add_theme_stylebox_override("panel", HoloFrame.glass(0.86, 0.5, 5))
	_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.offset_top = BAR_TOP
	_bar.visible = false
	add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_bar.add_child(row)
	_title = Inst.text("", 18, HoloFrame.EDGE, Inst.stencil())
	row.add_child(_title)
	row.add_child(_key_badge(PromptGlyph.new("juno_tab_prev", 14)))
	for p: Array in PAGES:
		var b := Button.new()
		b.name = "Tab_" + str(p[0])
		b.focus_mode = Control.FOCUS_NONE  # the pages keep the controller's focus
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(go.bind(str(p[0])))
		row.add_child(b)
		_tabs[str(p[0])] = b
	row.add_child(_key_badge(PromptGlyph.new("juno_tab_next", 14)))
	_confirm = PromptLabel.new("{ui_accept}  confirm", 14, UITheme.CREAM)
	_confirm.template = tr("{ui_accept}  confirm")
	row.add_child(_confirm)
	row.add_child(_key_badge(PromptGlyph.new(ACTION, 14)))
	_close = Button.new()
	_close.name = "CloseJuno"
	_close.focus_mode = Control.FOCUS_NONE
	_close.custom_minimum_size = Vector2(36, BAR_H - 10.0)
	_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close.pressed.connect(close)
	_close.draw.connect(cross.bind(_close))
	_style(_close, false)
	row.add_child(_close)
	_goals_page = GoalsPage.new(self)
	add_child(_goals_page)
	get_viewport().size_changed.connect(_refresh)
	Settings.changed.connect(_refresh)
	Settings.input_device_changed.connect(func(_pad: bool) -> void: _refresh())
	if DevHooks.get_s("juno-page", "") != "":  # dev (shots): --juno-page=music opens it before --shot
		_dev_open.call_deferred()


func _dev_open() -> void:
	await DevHooks.wait_wall(maxf(1.0, DevHooks.get_f("shot-delay", 6.0) - 6.0))
	open(DevHooks.get_s("juno-page", ""))


func _exit_tree() -> void:
	inset = 0.0


func _key_badge(glyph: PromptGlyph) -> Control:
	var room := MarginContainer.new()
	for side: String in ["margin_left", "margin_right"]:
		room.add_theme_constant_override(side, 6)
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.add_child(glyph)
	_keys.append(room)
	return room


## The cross of a close button, the same on every page.
static func cross(b: Button) -> void:
	var c := b.size * 0.5
	for s: float in [-1.0, 1.0]:
		b.draw_line(c + Vector2(-6, -s * 6), c + Vector2(6, s * 6), Color.WHITE if b.is_hovered() else UITheme.CREAM, 1.8, true)


func _so() -> SliceOrbit:
	return world.get("orbit") as SliceOrbit if is_instance_valid(world) else null


func _goals() -> GoalsPanel:
	var hud: Node = world.get("hud") if is_instance_valid(world) else null
	return hud.get("goals") as GoalsPanel if hud else null


func _music() -> TunesPicker:
	return world.get_node_or_null("TunesPicker") as TunesPicker if is_instance_valid(world) else null


func _upgrades() -> GlimPanel:
	var guide := GlimDirector.of(world)
	return guide.panel if guide else null


# --- Which pages there are ----------------------------------------------------------------------

## The tabs shown now. The goals, the Codex and the map are there from the start; the others come
## with what they are for.
func pages() -> Array[String]:
	var out: Array[String] = []
	for p: Array in PAGES:
		if _has(str(p[0])):
			out.append(str(p[0]))
	return out


func _has(id: String) -> bool:
	match id:
		"robots":
			return Glim.is_found() or int(GameState.stats.get("robots_built", 0)) > 0 or id == page
		"goals":
			return _goals() != null
		"music":
			return _music() != null and _music().has_music()
		"upgrades":
			return Glim.is_found() and _upgrades() != null
		"way":  # also before Juno is up (GlimDirector.ask_way)
			var story := world.get("objectives") as Objectives if is_instance_valid(world) else null
			return story != null and GlimDirector.of(world) != null and not story.guide_off() and not StoryScene.busy(world)
		"scan":
			return Glim.is_found() and GlimDirector.of(world) != null
		"lens":  # not behind an old TV's picture or WREN's telescope (the old key did nothing there either)
			return not StoryScene.busy(world)
		"vehicle":  # only while a hover-sled is owned and was left behind (player/sled_call.gd)
			return SledCall.usable(world)
		"photo":
			return CameraBot.available() and not StoryScene.busy(world)
		"garden":
			return Decor.unlocked()
		"finish":
			return PuzzleHelp.offers_skip(world)
	return true


## The page the button opens: the one a hint just named, else the last one used, else the
## first.
func _first_page() -> String:
	var id := _asked if Time.get_ticks_msec() - _asked_ms < ASK_MS else ""
	_asked = ""
	if id == "":
		id = str(GameState.flags.get("juno_page", ""))
		if id not in pages() or id in MODES:  # an older save can remember one: J would start it every time, and Juno never open
			id = pages()[0]
	return id


# --- Opening, swapping, closing -------------------------------------------------------------------

## Nothing else has the screen, and Lumi is not in the air.
func can_open() -> bool:
	var so := _so()
	if is_open or so == null or so.layers == null or so.any_screen_open() or world.get("launching") == true:
		return false
	var late := LateDirector.of(world)
	if late and late.placer and late.placer.is_open:
		return false
	return not (so.sites and so.sites.hop and so.sites.hop.flying)


func open(id: String = "") -> bool:
	if not can_open():
		return false
	_set_bar(true)
	if go(id if id != "" else _first_page()):
		Audio.play("ui_open")
		return true
	_set_bar(false)
	return false


## Shows another page, or starts a mode. False when that page can't open now (the one before is then back).
func go(id: String) -> bool:
	if not is_open or id == page:
		return false
	_pick = ""
	var before := page
	_close_page(before)
	if id in MODES:
		_set_bar(false)
		_start_mode(id)
		return true
	page = id
	_open_page(id)
	if not _showing(id):
		page = before
		if before == "":
			return false
		_open_page(before)
		if not _showing(before):
			_set_bar(false)
		return false
	if id not in ["map", "goals"]:  # they have a key of their own: Juno's button comes back to what only he has
		GameState.flags["juno_page"] = id
	_refresh()
	return true


## The map, zoomed in as far as it goes, goes on into the live view from above, at the height where
## the ground is about as large. Zooming back out there leads to the map again.
const DIVE_M: float = 260.0
const RISE_M: float = 340.0
var _dived: bool = false


func dive() -> void:
	var so := _so()
	if so == null or not _showing("map") or not so.layers.survey.can_leave():
		return
	if not is_open:  # the map was opened with its own key
		_set_bar(true)
		page = "map"
	if go("robots"):
		so.cam.command_height = DIVE_M
		so.cam.snap()
		_dived = true


func close() -> void:
	if not is_open:
		return
	var last := page
	_asked = ""
	_set_bar(false)
	_close_page(last)
	Audio.play("ui_close")


func _set_bar(on: bool) -> void:
	is_open = on
	page = ""
	_pick = ""
	inset = BAR_TOP + BAR_H + 8.0 if on else 0.0
	_bar.visible = on
	if on:
		_refresh()


func _open_page(id: String) -> void:
	var so := _so()
	match id:
		"map":
			so.layers.open_survey()
		"robots":
			so.set_command_view(true)
		"goals":
			var story := world.get("objectives") as Objectives
			if story:
				story.show_now()
			so.set_input(false)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_goals().set_expanded(true)
			_goals_page.open()
		"music":
			_music().open()
		"codex":
			so.open_codex()
		"upgrades":
			_upgrades().open_panel()


func _close_page(id: String) -> void:
	var so := _so()
	if so == null or not _showing(id):
		return
	match id:
		"map":
			so.layers.survey.close_view()
		"robots":
			so.set_command_view(false)
			so.cam.snap()  # at once: the next page may pause the game, with the yard from above behind it
			var command := world.get_node_or_null("SphereCommand") as SphereCommand
			if command and command.overlay:
				command.overlay.hide()
		"goals":
			_goals().set_expanded(false)
			_goals_page.close()
			so.on_modal_closed()
		"music":
			_music().close()
		"codex":
			(world.get("codex") as CodexScreen).close_screen()
		"upgrades":
			_upgrades().close_panel()


func _showing(id: String) -> bool:
	var so := _so()
	if so == null:
		return false
	match id:
		"map":
			return so.layers.survey.is_open
		"robots":
			return so.cam.view == "command"
		"goals":
			return _goals() != null and _goals().expanded
		"music":
			return _music() != null and _music().is_open
		"codex":
			return (world.get("codex") as CodexScreen).is_open
		"upgrades":
			return _upgrades() != null and _upgrades().is_open
	return false


func _start_mode(id: String) -> void:
	match id:
		"vehicle":
			if SledCall.call_here(world):
				EventBus.toast.emit(tr("Juno called the hover-sled."), "info")
		"way":
			GlimDirector.of(world).ask_way()
		"scan":
			GlimDirector.of(world).ask_scan()
		"lens":
			_so().cam.lens_view = true
		"photo":
			(world.get("photo") as PhotoMode).try_open()
		"garden":
			LateDirector.of(world).open_garden()
		"finish":
			_ask_finish()


## Says what is finished and asks once; the game stands still meanwhile.
func _ask_finish() -> void:
	var at := PuzzleHelp.current(world)
	if at.is_empty():
		return
	var box := ChoiceBox.ask(tr("Finish this for me"), "%s\n\n%s" % [at["text"], tr("It counts as done, and you keep every reward.")],
		[tr("Not now"), tr("Finish it")], true)
	# The choice box lives under the root, so it can outlast this page.
	box.chosen.connect(_finish_chosen.bind(world.get_instance_id(), GameState.flags, PlanetCfg.current))


func _same_visit(visit: int, flags: Dictionary, planet: String) -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(world) \
		and world.get_instance_id() == visit and world.is_inside_tree() and not world.is_queued_for_deletion() \
		and is_same(GameState.flags, flags) and PlanetCfg.current == planet


func _finish_chosen(i: int, visit: int, flags: Dictionary, planet: String) -> void:
	if not _same_visit(visit, flags, planet):
		return
	var lumi := world.get("patch") as Patch
	if lumi and lumi.input is PlayerInput:
		(lumi.input as PlayerInput).swallow()  # the B that says no is also Drop
	if i == 1 and PuzzleHelp.skip_current(world):
		_say_finished()


func _say_finished() -> void:
	var letter := world.get("doc_view") as DocumentView
	if letter and letter.is_open:  # some puzzles end with something to read
		var visit: int = world.get_instance_id()
		var flags: Dictionary = GameState.flags
		var planet: String = PlanetCfg.current
		await letter.closed
		if not _same_visit(visit, flags, planet) or world.get("doc_view") != letter:
			return
	if Glim.is_found():
		Subtitles.say(tr("There, that one is done. On to the next."), "glim")


## The goals page is this script's own, so the world asks here whether it is up.
func holds_play() -> bool:
	return is_open and page == "goals"


# --- Input ------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_open:
		if _over_map(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			return  # typing and submitting belong to the editor on the open page
	if _opener(event, ACTION) and not event.is_echo():
		close()
	elif _opener(event, "open_globe") and not event.is_echo() and not Settings.is_pad_event(event) \
			and page not in ["map", "robots"]:  # the robots' page has Tab for the job
		go("map")
	elif _opener(event, GOALS) and not event.is_echo():
		if page == "goals":
			close()
		else:
			go("goals")
	elif page == "goals" and (Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause")):
		close()
	elif _pick != "" and (event is InputEventKey or Settings.is_pad_event(event)) and event.is_action("ui_accept"):
		if Settings.just_pressed(event, "ui_accept"):
			go(_pick)
	elif event.is_action("juno_tab_next") or event.is_action("juno_tab_prev"):  # one page per pull of a trigger
		if Settings.just_pressed(event, "juno_tab_next"):
			step(1)
		elif Settings.just_pressed(event, "juno_tab_prev"):
			step(-1)
	elif event is InputEventKey and event.is_pressed() and not event.is_echo() and _digit(event as InputEventKey) >= 0:
		var shown := pages()
		var i := _digit(event as InputEventKey)
		if i < shown.size():
			go(shown[i])
	else:
		return
	get_viewport().set_input_as_handled()


## The robots' page is the yard from above: there are no rows there for the button to walk instead.
func _opener(event: InputEvent, action: StringName) -> bool:
	return Settings.just_pressed(event, action) if page == "robots" else MenuNav.opener(event, action)


## The map is up on its own key: Juno's button and the goals' go straight on from it.
func _over_map(event: InputEvent) -> bool:
	var juno := MenuNav.opener(event, ACTION)
	if event.is_echo() or not (juno or MenuNav.opener(event, GOALS)):
		return false
	var so := _so()
	if so == null or so.layers == null or so.layers.survey == null or not so.layers.survey.can_leave() \
			or (so.layers.system_map and so.layers.system_map.is_open) or StoryScene.busy(world) \
			or get_tree().paused:  # only the star map's own base map stops the game, and closing it opens the star map again
		return false
	var id := _first_page() if juno else "goals"
	_set_bar(true)
	page = "map"
	if id == "map":
		_refresh()
	else:
		go(id)
	return true


func _digit(k: InputEventKey) -> int:
	if k.ctrl_pressed or k.meta_pressed or k.alt_pressed:
		return -1
	var code := KeyNames.code_of(k)
	return code - KEY_1 if code >= KEY_1 and code <= KEY_9 else -1


## The next or previous tab. A mode stays marked over the open page until confirmed.
## This also reaches tabs past the ninth keyboard shortcut.
func step(by: int) -> void:
	var shown := pages()
	var id := shown[wrapi(shown.find(_pick if _pick != "" else page) + by, 0, shown.size())]
	if id in MODES:
		_pick = id
		_refresh()
	elif id == page:
		_pick = ""
		_refresh()
	else:
		go(id)


func _unhandled_input(event: InputEvent) -> void:
	if is_open or event.is_echo():
		return
	var so := _so()
	if Settings.just_pressed(event, GOALS):
		if not open("goals"):
			return
	elif not Settings.just_pressed(event, ACTION):
		return
	elif so and so.cam and so.cam.lens_view and not so.any_screen_open():
		so.cam.lens_view = false
	elif so and so.cam and so.cam.view == "command" and not so.any_screen_open():
		so.set_command_view(false)
	elif not open():
		return
	get_viewport().set_input_as_handled()


## Esc, a page's own close button, or a film that starts from a page: the bar goes with the page.
func _process(_delta: float) -> void:
	if is_open and page == "robots" and _showing("map"):  # the map's own key, over the robots' map
		_so().cam.view = "follow"
		page = "map"
		_refresh()
	if page != "robots":
		_dived = false
	elif _dived and is_open and _showing(page) and _so().cam.command_height > RISE_M:
		_so().cam.command_height = DIVE_M
		go("map")
	if is_open and not _showing(page):
		var gone := page
		_set_bar(false)
		if gone == "goals":
			_goals_page.close()


# --- The bar ------------------------------------------------------------------------------------------

func _refresh() -> void:
	if not is_open or not is_inside_tree():
		return
	var pad := Settings.last_input_pad
	_title.text = "  %s  " % (tr("Juno") if Glim.is_found() else tr("Lumi")).to_upper()
	_keys[0].visible = pad
	_keys[1].visible = pad
	var shut := _keys[2].get_child(0) as PromptGlyph
	shut.action = ACTION if page == "robots" else MenuNav.close_key(ACTION)
	shut.refresh()
	_confirm.visible = _pick != ""
	_confirm.set_template(tr("{ui_accept}  confirm"))
	_close.tooltip_text = tr("Close")
	_close.accessibility_name = tr("Close")
	var shown := pages()
	for i: int in PAGES.size():
		var id := str(PAGES[i][0])
		var b := _tabs[id]
		b.visible = id in shown
		b.text = tr(str(PAGES[i][1]))
		_style(b, id == (_pick if _pick != "" else page))
	_fit()


func _style(b: Button, on: bool, pad_x: int = 8) -> void:
	var ink: Color = HoloFrame.EDGE
	var normal := UITheme.box(Color(ink, 0.13) if on else Color.TRANSPARENT, ink, 0, 3, pad_x)
	normal.border_width_bottom = 2 if on else 0
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", UITheme.box(Color(ink, 0.2), Color(ink, 0.5), 1, 3, pad_x))
	b.add_theme_stylebox_override("pressed", UITheme.box(Color(ink, 0.28), ink, 1, 3, pad_x))
	b.add_theme_color_override("font_color", ink if on else UITheme.CREAM)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_font_override("font", UITheme.face("semibold"))


## Smaller type first, then without the name and the key's badge, then the long names short, then
## closer together: the tabs always fit in one row, and the cross stays for the mouse.
func _fit(room: float = _bar.get_viewport_rect().size.x - 24.0) -> void:
	_gaps(4, 6)
	for step_: Array in [[16, false], [15, false], [14, false], [16, true], [15, true], [14, true], [13, true]]:
		var px: int = step_[0]
		for p: Array in PAGES:
			if SHORT.has(p[0]):
				_tabs[str(p[0])].text = tr(str(SHORT[p[0]] if step_[1] else p[1]))
		for bare: bool in [false, true]:
			_title.visible = not bare
			_keys[2].visible = not bare
			for b: Button in _tabs.values():
				b.add_theme_font_size_override("font_size", px)
				b.custom_minimum_size = Vector2(0, BAR_H - 10.0)
			if _bar.get_combined_minimum_size().x <= room and (not bare or px <= 14):
				_centre()
				return
	for px: int in [13, 12, 12]:
		if _tabs["map"].get_theme_font_size("font_size") == 12:
			_gaps(1, 2)  # the last thing to give
		for id: String in _tabs:
			_style(_tabs[id], id == (_pick if _pick != "" else page), 3)
			_tabs[id].add_theme_font_size_override("font_size", px)
		if _bar.get_combined_minimum_size().x <= room:
			break
	if _confirm.visible and _bar.get_combined_minimum_size().x > room:  # the button alone, without the word
		_confirm.set_template("{ui_accept}")
	_centre()


## Room between the tabs, and beside the badges of the keys.
func _gaps(between: int, beside: int) -> void:
	_title.get_parent().add_theme_constant_override("separation", between)
	for room: Control in _keys:
		for side: String in ["margin_left", "margin_right"]:
			room.add_theme_constant_override(side, beside)


func _centre() -> void:
	var half := _bar.get_combined_minimum_size().x * 0.5
	_bar.offset_left = -half
	_bar.offset_right = half
	_bar.offset_bottom = BAR_TOP + BAR_H
