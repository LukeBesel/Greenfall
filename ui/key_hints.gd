class_name KeyHints
extends PanelContainer
## [onboard] The key-hint strip: a soft dark pill with key caps ("M  map   B  command ..."), large
## enough to read over any scene. In the HUD (bottom-right) it shows for the first minutes of play,
## while the restart checklist runs, in Full HUD mode, and on demand: hold Tab away from the
## workbench for the full list. The pause menu shows the full list too (mode PAUSE).
## [prompts] The caps are PromptGlyphs, the same badges as every other prompt (keycaps, the mouse,
## the pad family's buttons; the goals on a pad are "hold View" with a fill). An action with no
## binding on the device in use is left out (photo mode on a pad: it is in the pause menu). It
## rebuilds at once on a device switch or a rebind, and fades in and out, never pops.

enum Mode { HUD, PAUSE }

## Shown for this much play time in the Minimal HUD (seconds).
const FIRST_S: float = 600.0
const NAME_COLOR := Color(0.93, 0.93, 0.9)
const NAME_PX: int = 14
const KEY_PX: int = 13

# l10n:begin
# [v8bot] The first-minutes strip leaves out B (command): robots work on their own and the game
# does not push the Command view (owner); it stays in the full list (Tab, pause menu).
const SHORT: Array = [["open_globe", "map"], ["lens_view", "lens"], ["toggle_goals", "goals"]]
const FULL: Array = [
	["scoop", "scoop"], ["cube", "press bale"], ["interact", "use"], ["drop", "drop"], ["jump", "jump"],
	["tool_scoop", "tools"], ["open_upgrades", "workbench"], ["open_globe", "map"],
	["open_command", "command"], ["lens_view", "lens"], ["toggle_goals", "goals"], ["photo_mode", "photo"],
]
# l10n:end


## [v5text] One-word lowercase names look like ids to tools/extract_strings.py and were skipped,
## so the HUD key strip stayed English. Naming them in tr() calls puts them in the catalog.
func _catalog_names() -> Array:
	return [tr("map"), tr("command"), tr("lens"), tr("goals"), tr("scoop"), tr("use"), tr("drop"),
		tr("workbench"), tr("photo"), tr("jump")]

var mode: int = Mode.HUD
var world: Node
var _flow: HFlowContainer
var _sig: String = ""
var _alpha: float = 0.0
var _peek: float = 0.0
var _full: bool = false
var _sig_t: float = 0.0
## [v7look] The HUD strip is always ONE row. When it is wider than `cap_w` (the room beside the
## hotbar's right readouts on a small screen) it first gets smaller text and tighter gaps, then
## drops the words and keeps the key caps (`compact` 0 / 1 / 2). The HUD sets cap_w every frame.
var cap_w: float = 380.0:
	set(v):
		if absf(v - cap_w) > 0.5:
			cap_w = v
			_pick_compact()
var compact: int = 0
## Per compact level: [key px, name px, gap between items, show names].
const COMPACT: Array = [[13, 14, 12, true], [11, 12, 8, true], [12, 0, 6, false]]
## [hud2] The pause strip wraps at `wrap_w` (at most PAUSE_W): the pause menu sets the room it has
## on screen, so the strip never runs off a narrow screen (UI scale 1.5).
const PAUSE_W: float = 1180.0
var wrap_w: float = PAUSE_W:
	set(v):
		v = minf(v, PAUSE_W)
		if absf(v - wrap_w) > 0.5:
			wrap_w = v
			if is_inside_tree() and _flow:
				_fit()


func _init(p_mode: int = Mode.HUD) -> void:
	mode = p_mode


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = HudReadable.theme()
	add_theme_stylebox_override("panel", HudReadable.pill(0.82))  # [g7] was 0.62 in play: the strip was too dim to read over bright ground
	_flow = HFlowContainer.new()
	_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flow.add_theme_constant_override("h_separation", 12)
	_flow.add_theme_constant_override("v_separation", 6)
	_flow.alignment = FlowContainer.ALIGNMENT_CENTER if mode == Mode.PAUSE else FlowContainer.ALIGNMENT_END
	add_child(_flow)
	_full = mode == Mode.PAUSE
	_rebuild()
	Settings.input_device_changed.connect(_on_device)  # [prompts] the other device's keys at once
	Settings.changed.connect(_on_settings)
	if mode == Mode.HUD:
		modulate.a = 0.0
		visible = false


func _on_device(_pad: bool) -> void:
	_on_settings()


func _on_settings() -> void:
	_pick_compact()
	if _signature() != _sig:
		_rebuild()


## Show the full list for a few seconds (Tab tapped away from the workbench).
func peek(seconds: float = 3.0) -> void:
	_peek = maxf(_peek, seconds)


## Pure: should the HUD strip show?
static func want_shown(hud_mode: int, played_s: float, tutorial_on: bool, peeking: bool) -> bool:
	if peeking:
		return true
	match hud_mode:
		Settings.HudMode.FULL:
			return true
		Settings.HudMode.HIDDEN:
			return false
	return tutorial_on or played_s < FIRST_S


func _items() -> Array:
	var pad: bool = Settings.last_input_pad
	return items_for(_full, Pace.baler_unlocked()).filter(func(it: Array) -> bool:
		return PromptGlyph.has_binding(str(it[0]), pad))


## [onboard2] QA P2: "press bale" only once Lumi has the Baler.
static func items_for(full: bool, baler: bool) -> Array:
	if not full:
		return SHORT
	return FULL.filter(func(it: Array) -> bool: return (baler or str(it[0]) != "cube") and (str(it[0]) != "photo_mode" or CameraBot.available()))  # [camp3]


func _signature() -> String:
	var s: String = str(_full) + str(Pace.baler_unlocked()) + str(CameraBot.available()) + TranslationServer.get_locale()
	s += str(Settings.last_input_pad)
	for it: Array in _items():
		s += str(it[0]) + ","
	return s


## The badges of one entry: the tool keys show as one D-pad on a pad, three keys on a keyboard.
func _glyph_actions(action: String) -> Array[String]:
	if action == "tool_scoop":
		if Settings.last_input_pad:
			return ["@dpad"]
		return ["tool_scoop", "tool_plant", "tool_water"]
	return [action]


func _name_of(it: Array) -> String:
	var label := tr("tools") if str(it[0]) == "tool_scoop" else tr(str(it[1]))
	# Map and Goals share one button on a pad. Make the distinction
	# legible before the player presses it, including in the pause menu.
	if it[0] == PadHold.LONG_ACTION and Settings.last_input_pad:
		return "%s (%s)" % [label, tr("Hold").to_lower()]
	return label


func _level() -> Array:
	return COMPACT[compact] if mode == Mode.HUD else COMPACT[0]


## Text size the badges are sized to (the names' size; with no names, the compact key size).
static func glyph_px(lv: Array) -> int:
	return maxi(Settings.MIN_FONT_PX, int(lv[1]) if bool(lv[3]) else int(lv[0]))


func _rebuild() -> void:
	_sig = _signature()
	for c: Node in _flow.get_children():
		_flow.remove_child(c)
		c.queue_free()
	_flow.custom_minimum_size.x = 400.0  # a flow box needs a width or it stacks; _fit() sets the real one
	var lv: Array = _level()
	for it: Array in _items():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var caps := HBoxContainer.new()
		caps.add_theme_constant_override("separation", 3)
		caps.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for a: String in _glyph_actions(str(it[0])):
			caps.add_child(PromptGlyph.new(a, glyph_px(lv)))  # [prompts] the one badge style (cream caps)
		row.add_child(caps)
		var l: Label = UITheme.label(_name_of(it), int(lv[1]) if bool(lv[3]) else NAME_PX, NAME_COLOR)
		if compact == 1:
			l.add_theme_font_override("font", UITheme.face("cond_semibold"))
		l.visible = bool(lv[3])
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		_flow.add_child(row)
	_fit.call_deferred()


## One row when it fits (the HUD's short list), else wrap at the cap.
## [v7look] The widest row of each compact level, measured with the theme font (for _pick_compact).
func row_width(level: int) -> float:
	var f: Font = get_theme_default_font() if is_inside_tree() else ThemeDB.fallback_font
	if level == 1:
		f = UITheme.face("cond_semibold")
	var lv: Array = COMPACT[level]
	var w: float = 0.0
	var items: Array = _items()
	for it: Array in items:
		var acts: Array[String] = _glyph_actions(str(it[0]))
		for a: String in acts:
			w += PromptGlyph.badge_w(PromptGlyph.spec_for(a, Settings.last_input_pad), glyph_px(lv))
		w += 3.0 * maxf(0.0, acts.size() - 1)
		if bool(lv[3]):
			w += 7.0 + f.get_string_size(_name_of(it), HORIZONTAL_ALIGNMENT_LEFT, -1, int(lv[1])).x
	return w + float(lv[2]) * maxf(0.0, items.size() - 1) + 22.0  # + the pill's padding


func _pick_compact() -> void:
	if mode != Mode.HUD:
		return
	var want: int = 2
	for lvl: int in 3:
		if row_width(lvl) <= cap_w:
			want = lvl
			break
	if want != compact:
		compact = want
		if is_inside_tree():
			_rebuild()


func _fit() -> void:
	var w: float = 0.0
	var rows: Array[Node] = _flow.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
	for c: Node in rows:
		w += (c as Control).get_combined_minimum_size().x
	var spacing := float(COMPACT[compact][2]) if mode == Mode.HUD else 12.0
	w += spacing * maxf(0.0, rows.size() - 1) + 2.0
	if mode == Mode.HUD:  # [v7look] one row, never wrapped
		_flow.add_theme_constant_override("h_separation", int(COMPACT[compact][2]))
		_flow.custom_minimum_size.x = w + 2.0
		return
	_flow.custom_minimum_size.x = minf(w, wrap_w)  # [hud2] was a fixed 1180


## [hud2] The entries on the strip now.
func item_count() -> int:
	return _flow.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion()).size() if _flow else 0


## [hud2] The pill's height when its entries wrap at `w` (the flow's width), worked out from the
## entries' sizes, so a parent knows it before the next layout (the pause menu shows the strip only
## where it clears the menu).
func height_at(w: float) -> float:
	if _flow == null:
		return 0.0
	var hs: float = float(_flow.get_theme_constant("h_separation"))
	var vs: float = float(_flow.get_theme_constant("v_separation"))
	var rows: int = 0
	var row_w: float = 0.0
	var row_h: float = 0.0
	var total: float = 0.0
	for c: Node in _flow.get_children():
		if c.is_queued_for_deletion() or not (c as Control).visible:
			continue
		var s: Vector2 = (c as Control).get_combined_minimum_size()
		if rows == 0 or row_w + hs + s.x > w + 0.5:
			if rows > 0:
				total += row_h + vs
			rows += 1
			row_w = s.x
			row_h = s.y
		else:
			row_w += hs + s.x
			row_h = maxf(row_h, s.y)
	total += row_h
	var sb: StyleBox = get_theme_stylebox("panel")
	return total + (sb.get_minimum_size().y if sb else 0.0)


func _process(delta: float) -> void:
	_sig_t -= delta
	if _sig_t <= 0.0:
		_sig_t = 0.5
		if _signature() != _sig:
			_on_settings()
	if mode == Mode.PAUSE:
		return
	if get_tree().paused:  # [ui5] the pause menu has its own legend: never both on screen
		_alpha = 0.0
		visible = false
		return
	_peek = maxf(0.0, _peek - delta)
	if DevHooks.has("hints-full"):  # dev: the held-Tab list (shots)
		_peek = 1.0
	if Input.is_action_pressed("open_upgrades") and not _bench_or_modal():
		_peek = maxf(_peek, 0.3)
	var peeking: bool = _peek > 0.0
	if peeking != _full:
		_full = peeking
		_rebuild()
	var tutorial_on: bool = int(GameState.flags.get("tutorial_step", 0)) < Tutorial.STEPS.size()
	var want: bool = want_shown(Settings.hud_mode, float(GameState.stats.get("time_played", 0.0)), tutorial_on, peeking)
	_alpha = move_toward(_alpha, 1.0 if want else 0.0, delta * (5.0 if want else 1.5))
	modulate.a = _alpha
	visible = _alpha > 0.0


## [ui5] Hidden at once when the game pauses (also when this node itself stops processing).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and mode == Mode.HUD:
		_alpha = 0.0
		visible = false


func _bench_or_modal() -> bool:
	if world == null:
		return true
	if world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return true
	return world.has_method("near_bench") and bool(world.call("near_bench"))
