class_name ObjectiveCard
extends PanelContainer
## [onboard] The current story objective (story/objectives.gd) as a compact HUD card, top-right.
## [v9d] Owner, 13 Nov: "It all needs to be visual and easy to understand". Picture first, few words:
##   picture   a large drawing of the thing the step is about (ui/step_icons.gd)
##   title     what to do, big (a step's "short" text when it has one)
##   progress  ONE element: pips for a small count ("2 / 3"), else a bar with its number
##   costs     while the step's price is short: an icon chip per currency, "240 / 600", filling as
##             you earn, green when met (no "Need 600 more cubes..." sentence)
##   hint      the one thing blocking the step. Directions hold briefly. A completed action clears.
##   why       keep the instruction until a more specific hint takes its place.
##             Expanded goals show both with the full title.
## A finished objective ticks green for a beat, then the next one slides in.
## [chapters] Expanded goals show the chapter above the title.

const Asides := preload("res://story/asides.gd")
const W: float = 284.0
const PIC: float = 34.0
const ACCENT := Color("#ffbf57")
const ICE := Color("#79e9f7")
const PAPER := Color("#f4fbff")
const SECONDARY := Color("#b3cdd8")
const WHY := Color("#d3dfe4")
const OPEN := Color(0.475, 0.914, 0.969, 0.36)  ## a mark still to be earned: seen at a glance over any street
const HINT := Color(1.0, 0.82, 0.45)  # [v3clear] a situation hint (amber)
const WHY_S: float = 8.0
const CHAPTER := ICE  # [chapters] the accent, quieter
const CHAPTER_FADE_S: float = 1.6
const HINT_HOLD_S: float = 3.5
const PIPS_MAX: int = 8
## The saved goal IDs predate the current departure thresholds.
const DEPARTURE_POINTS := {"pct_17": Vector2i(0, 10), "pct_21": Vector2i(10, 13), "pct_25": Vector2i(13, 15)}

var objectives: Objectives
var _cap: Label
var _chapter: Label  # [chapters]
var _chapter_locale: String = ""
var _aside: Label  # one optional thing to do beside a long cleaning goal (story/asides.gd)
var _asides := Asides.new()
var _way: Label  # both parts of a later planet's way onward (Objectives.way_label)
var _pic: StepIcons.Picture
var _count: Label
var _title: Label
var _why: Label
var _reward_row: HBoxContainer
var _reward: Dictionary = {}
var _key_chip: PanelContainer
var _key_label: Label
var _hint: Label
var scale_hint: Label
var _hint_row: HBoxContainer
var _hint_pic: StepIcons.Picture
var _bar: Control
var _pips: Control
var _chips: HFlowContainer
var _chip_sig: String = ""
var _shown: float = 0.0
var _progress: float = -1.0
var _flash: float = 0.0
var _busy: bool = false
var _index: int = -1
var _step_t: float = 0.0
var _hint_now: String = ""
var _parts_hint: bool = false
var _hint_t: float = 0.0
var _hint_clear_t: float = 0.0
var _price: Dictionary = {}
var _bank_slots: int = 0
var _bank_done: int = 0
var _bank_work := 0.0
var _pip_n: int = 0
var _pip_have: int = 0
var _plabel: String = ""  # the progress number, also while chips stand in for it
## [v2guide] Owner playtest 2 #33: one card. A sub-step (the restart checklist's "Empty your chest
## into the trash bin", the first seed's "water it") replaces the card's text while it lasts.
var substep: String = ""
var substep_progress: Array = [-1.0, ""]
## [v10ui] Critic 14: the sub-step's own picture (the bench step showed the bin of "Fill the bin").
var substep_pic: String = ""


## The active instruction and location read as two halves of one instrument.
## Keep each panel independent so the location can still fade in minimal mode.
static func frame(panel: PanelContainer, location: bool = false) -> void:
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = 14 if location else 12
	pad.content_margin_right = 14 if location else 12
	pad.content_margin_top = 4 if location else 7
	pad.content_margin_bottom = 6 if location else 7
	panel.add_theme_stylebox_override("panel", pad)
	panel.draw.connect(func() -> void:
		var w := panel.size.x
		var h := panel.size.y
		if w < 16.0 or h < 16.0:
			return
		var cut := 0.0 if location else 11.0
		var end := 11.0 if location else 0.0
		var path := PackedVector2Array([Vector2(cut, 0), Vector2(w, 0), Vector2(w, h - end),
				Vector2(w - end, h), Vector2(0, h), Vector2(0, cut)])
		path.remove_at(5 if location else 3)  # remove the duplicate vertex at the square corner
		var ink := Color("#091926de") if location else Color("#081521eb")
		panel.draw_colored_polygon(path, ink)
		path.append(path[0])
		panel.draw_polyline(path, Color(ICE, 0.32), 1.0, true)
		if location:
			panel.draw_polyline(PackedVector2Array([Vector2(w - 34, h), Vector2(w - end, h),
					Vector2(w, h - end)]), ICE, 2.0, true)
		else:
			panel.draw_polyline(PackedVector2Array([Vector2(0, 25), Vector2(0, cut),
					Vector2(cut, 0), Vector2(52, 0)]), ACCENT, 2.0, true))


## The plate behind everything that stays on the play screen: the wallet, the goals
## card and the base line under it. The world shows through, so the text carries its
## own dark edge (the theme reaches every label inside). Menus keep the solid frame.
const QUIET := &"quiet_plate"
const PLATE := Color("#091926")
const PLATE_ALPHA := 0.5
static var _edge_theme: Theme


static func quiet_frame(panel: PanelContainer) -> void:
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = 11
	pad.content_margin_right = 12
	pad.content_margin_top = 4
	pad.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", pad)
	if _edge_theme == null:
		_edge_theme = Theme.new()
		for type: String in ["Label", "RichTextLabel"]:
			_edge_theme.set_constant("outline_size", type, 5)
			_edge_theme.set_color("font_outline_color", type, Color(PLATE, 0.85))
	panel.theme = _edge_theme
	panel.add_to_group(QUIET)
	panel.draw.connect(func() -> void:
		var w := panel.size.x
		var h := panel.size.y
		if w < 16.0 or h < 16.0:
			return
		plate(panel, Rect2(0, 0, w, h), PLATE_ALPHA))


## The plate itself, for boxes that are drawn and not Controls (Juno's Robots view, an arrival title).
## `light` is the underline; Lumi's own colour when it is left out.
static func plate(on: CanvasItem, r: Rect2, alpha: float, light: Color = Color.TRANSPARENT) -> void:
	if light.a <= 0.0:
		light = LumiStyle.hud_light()
	var end := 9.0
	var a := r.position
	var b := r.end
	var path := PackedVector2Array([a, Vector2(b.x, a.y), Vector2(b.x, b.y - end), Vector2(b.x - end, b.y), Vector2(a.x, b.y)])
	on.draw_colored_polygon(path, Color(PLATE, alpha))
	path.append(path[0])
	on.draw_polyline(path, Color(light, 0.3 * maxf(alpha, PLATE_ALPHA)), 1.0, true)
	on.draw_polyline(PackedVector2Array([Vector2(b.x - 30, b.y), Vector2(b.x - end, b.y), Vector2(b.x, b.y - end)]), light, 2.0, true)


static func lettering(label: Label, weight: String = "semibold", tracking: int = 0) -> void:
	label.add_theme_font_override("font", UITheme.face(weight, tracking))
	label.add_theme_constant_override("line_spacing", 0)
	label.add_theme_constant_override("shadow_outline_size", 0)
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)


static func key_style() -> StyleBoxFlat:
	var kb := UITheme.box(Color("#493824"), ACCENT, 1, 3, 0)
	kb.content_margin_left = 7
	kb.content_margin_right = 7
	kb.content_margin_top = 2
	kb.content_margin_bottom = 2
	return kb


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, 0)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	quiet_frame(self)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_pic = StepIcons.Picture.new("star", PIC, ACCENT)
	row.add_child(_pic)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(vb)
	var tw: float = W - 23.0 - PIC - 9.0
	_chapter = UITheme.label("", 12, CHAPTER)  # [chapters]
	lettering(_chapter, "semibold", 1)
	_chapter.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chapter.custom_minimum_size = Vector2(tw, 0)
	_chapter.visible = false
	vb.add_child(_chapter)
	_title = UITheme.label("", 17, PAPER)
	lettering(_title, "cond_semibold")
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size = Vector2(tw, 0)
	# [v10ui] Never cut with "…" (owner: "press E at the what?"): the title wraps and the card grows.
	vb.add_child(_title)
	_key_chip = PanelContainer.new()  # [guide] the key of a checklist line, as a chip under the title
	_key_chip.add_theme_stylebox_override("panel", key_style())
	_key_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_key_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_label = UITheme.label("", 15, ACCENT)
	lettering(_key_label, "bold")
	_key_chip.add_child(_key_label)
	_key_chip.visible = false
	vb.add_child(_key_chip)
	var prow := HBoxContainer.new()  # the one progress element and its number
	prow.add_theme_constant_override("separation", 8)
	prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(prow)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 14)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	prow.add_child(_bar)
	_pips = Control.new()
	_pips.custom_minimum_size = Vector2(0, 16)
	_pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.draw.connect(_draw_pips)
	_pips.visible = false
	prow.add_child(_pips)
	_count = UITheme.label("", 15, UITheme.CREAM)
	lettering(_count)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prow.add_child(_count)
	_chips = HFlowContainer.new()  # the step's price, one chip per currency
	_chips.add_theme_constant_override("h_separation", 8)
	_chips.add_theme_constant_override("v_separation", 4)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.visible = false
	vb.add_child(_chips)
	_hint = UITheme.label("", 15, HINT)  # [v6story] the situation line
	lettering(_hint, "semibold")
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(tw, 0)
	_hint.visible = false
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.custom_minimum_size.x = tw - 26.0
	_hint_row = HBoxContainer.new()  # [v9d] a small picture by the hint (lock = too heavy, chest, bale...)
	_hint_row.add_theme_constant_override("separation", 6)
	_hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_pic = StepIcons.Picture.new("star", 20.0, HINT)
	_hint_row.add_child(_hint_pic)
	_hint_row.add_child(_hint)
	vb.add_child(_hint_row)
	_why = UITheme.label("", 15, WHY)
	lettering(_why, "semibold")
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_why.visible_characters_behavior = TextServer.VC_CHARS_BEFORE_SHAPING
	_why.custom_minimum_size = Vector2(tw, 0)
	vb.add_child(_why)
	_way = UITheme.label("", 13, CHAPTER)
	lettering(_way, "semibold")
	_way.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_way.custom_minimum_size = Vector2(tw, 0)
	_way.visible = false
	vb.add_child(_way)
	_aside = UITheme.label("", 13, SECONDARY)
	lettering(_aside, "semibold")
	_aside.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aside.custom_minimum_size = Vector2(tw, 0)
	_aside.visible = false
	vb.add_child(_aside)
	_reward_row = HBoxContainer.new()
	_reward_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_row.add_theme_constant_override("separation", 4)
	_reward_row.visible = false
	vb.add_child(_reward_row)
	scale_hint = UITheme.label("", 14, ICE)
	lettering(scale_hint)
	scale_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scale_hint.custom_minimum_size.x = tw
	scale_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scale_hint.visible = false
	vb.add_child(scale_hint)
	_cap = _why  # (the old "OBJECTIVE" caption is gone: the picture says it)
	visible = false
	modulate.a = 0.0


func show_scale_hint(eligible: bool) -> void:
	scale_hint.visible = eligible and not _busy and substep.is_empty()
	if scale_hint.visible:
		scale_hint.text = tr("Optional 9/10 · Carry one bale to the scale. Haul Bugs don’t count.")


func bind(o: Objectives) -> void:
	objectives = o
	o.changed.connect(func(_i: int) -> void: refresh(true))
	o.completed.connect(_on_completed)
	o.nudged.connect(unfold_why)  # [clarity]
	refresh(false)


## Shows the current objective (fading it in), or fades the card out when there is none.
var _displayed_step: String = ""


func refresh(animate: bool) -> void:
	_looked_at = []
	if objectives == null or _busy:
		return
	var def: Dictionary = objectives.current()
	if def.is_empty():
		_index = -1
		if visible:
			var tw := create_tween().set_ignore_time_scale(true)
			tw.tween_property(self, "modulate:a", 0.0, 0.6)
			tw.tween_callback(func() -> void:
				if _index < 0:
					visible = false)
		return
	if objectives.position() == _index and visible and str(def.get("id", "")) == _displayed_step:  # [v1guide] goal steps keep step: use the timeline position
		return
	_displayed_step = str(def.get("id", ""))
	_index = objectives.position()
	_flash = 0.0
	_step_t = 0.0
	_hint_now = ""
	_hint_t = 0.0
	_title.add_theme_color_override("font_color", PAPER)
	_set_texts(def)
	_set_chapter(animate)
	_shown = maxf(0.0, float(objectives.progress(false, def)[0]))
	visible = true
	if animate:
		modulate.a = 0.0
	create_tween().set_ignore_time_scale(true).tween_property(self, "modulate:a", 1.0, 0.45)


## A nudge resets the current reading interval.
func unfold_why() -> void:
	_step_t = 0.0


## The player asked for the way: the card fades in once more, with its instruction read from the start.
func show_again() -> void:
	unfold_why()
	if not visible or _busy:
		return
	modulate.a = 0.0
	create_tween().set_ignore_time_scale(true).tween_property(self, "modulate:a", 1.0, 0.45)


## [clarity] A step that starts while a menu is open (the Baler is bought AT the bench) used up its
## why line's WHY_S behind the menu: the player came back to a bare title. The clock waits.
func _menu_open() -> bool:
	var w: Node = objectives.world if objectives else null
	return w != null and w.has_method("any_modal_open") and bool(w.call("any_modal_open"))


## [guide] One card, one direction. A travel step ("Fly to the next base") sends Lumi to the rocket;
## the "head home" line under it read as a second place to go (seen at minute 32 of a first play).
## The beam already stands on the way; the line goes.
const TRAVEL_KEYS: Array[String] = ["hubs_seen"]
static func one_direction(def: Dictionary, hint: String, kind: String) -> String:
	return "" if kind == "house" and str(def.get("key", "")) in TRAVEL_KEYS else hint


## [guide] True when the step's price is short of Parts only (the cubes are there, or none are asked).
static func parts_short(price: Dictionary) -> bool:
	if price.is_empty():
		return false
	var fp: Dictionary = Currencies.fold(price)
	var need_parts: float = float(fp.get("parts", 0.0))
	if need_parts <= 0.0 or GameState.get_currency("parts").to_float() >= need_parts:
		return false
	var need_cubes: float = float(fp.get("cubes", 0.0))
	return need_cubes <= 0.0 or GameState.get_currency("cubes").to_float() >= need_cubes


## [guide] A step that was already met when its card came up ("Clean 20 hexes 20 / 20") is not a
## moment: no green DONE beat for it. MET_S: how long a card must have been up for its end to count.
const MET_S: float = 1.5


## [guide] Keep authored directions as well as dynamic prompts. A far base has its own step
## ("Clean hexes round this base. Then wake its Windpump.", Objectives._far_step): it is what to do
## here, not a reason, so it does not fold away. (Rendered on arrival at Garden Row: "Wake base 2 of
## 6", two price chips, and nothing on screen said what to do first.)
static func why_stays(ob: Objectives, def: Dictionary) -> bool:
	if not str(def.get("desc", "")).is_empty():
		return true
	if def.has("_hire_gap") or def.has("_scoopie_offer") or def.has("far_pad"):
		return true
	if def.has("_tool_trip"):
		return true  # The rocket tab and destination are the whole route.
	if def.has("_launch_work") or def.has("_partner") or def.has("_haul_offer") or def.get("id") in ["bench2", "robot"]:
		return true
	if def.get("_bay_action") == "sell" or (def.get("id") == "robot2" and def.has("_bay_action")):
		return true
	if ob == null or str(def.get("key", "")) != "hubs_woken":
		return false
	return not (ob.call("_far_step", def) as Dictionary).is_empty()


## [chapters] The chapter label. A new chapter (not the first show) fades in slowly, after the card.
func _set_chapter(animate: bool) -> void:
	_chapter_locale = TranslationServer.get_locale()
	var t: String = objectives.chapter_label() if objectives else ""
	var was: String = _chapter.text
	_chapter.text = t
	_chapter.visible = t != "" and expanded() and not Hotbar.radio_active()
	if animate and t != "" and was != "" and t != was:
		_chapter.modulate.a = 0.0
		create_tween().set_ignore_time_scale(true).tween_property(_chapter, "modulate:a", 1.0, CHAPTER_FADE_S).set_delay(0.5)


## [chapters] The label as shown ("" when none): tools and tests.
func chapter_text() -> String:
	return _chapter.text if _chapter.visible else ""


## Juno's Goals page unfolds the card (the why and the full title).
func expanded() -> bool:
	var gp: Node = get_parent()
	return gp != null and gp.get("expanded") == true


## The card's title for a step: its "short" text (at most ~5 words) when it has one.
static func title_of(def: Dictionary, full: bool = false) -> String:
	return Objectives.task_title(def, full)


## [v10ui] The title in full, always: it wraps and the card grows. A long line (two key presses
## in one instruction, a long language) drops to a smaller size so it still reads at a glance.
const TITLE_PX: int = 20
const TITLE_SMALL_PX: int = 16
const TITLE_LINES: int = 2


func set_title(t: String) -> void:
	t = t.replace("Mk ", "Mk\u00a0")  # "Mk V" never breaks over two lines
	if t != _title.text:
		_title.text = t
		_fit_key = ""
	_fit_title()


var _fit_key: String = ""


func _fit_title() -> void:
	if _title.size.x < 1.0:
		return  # not laid out yet: _process fits it
	var key: String = "%s|%d" % [_title.text, int(_title.size.x)]
	if key == _fit_key:
		return
	_fit_key = key
	_title.add_theme_font_size_override("font_size", TITLE_PX)
	if _title.get_line_count() > TITLE_LINES:
		_title.add_theme_font_size_override("font_size", TITLE_SMALL_PX)


## The big workbench bills can take several minutes. Only name a scale
## while this yard can actually take a bale. Parts have their own prompt.
func _yard_sale_hint() -> String:
	if not Pace.baler_unlocked() or Currencies.missing("cubes", float(_price.get("cubes", 0))) <= 0.0:
		return ""
	var yard := FarYard.of(objectives.world)
	var site := yard.site() if yard else -1
	var scale := yard.depot(site) if site > 0 else null
	if not is_instance_valid(scale) or not scale.is_visible_in_tree() or not scale.is_physics_processing():
		return ""
	if Currencies.missing("parts", float(_price.get("parts", 0))) > 0.0 and HexSalvage.per_hex() > 0.0:
		return tr("Clean new hexes for Parts. Burn bales for cubes.") if Currencies.local_is_cubes() \
			else tr("Clean new hexes for Parts.") + " " + Objectives.sell_tip()
	return Objectives.sell_tip()


## The first crew can reach the bridge controls while Lumi is saving for
## the Workshop. Read the same measured blocks as the controls themselves.
func _bridge_preview() -> String:
	if not Bellford.active() or Bellford.bridge_fixed() or Hub.rocket_built():
		return ""
	var town := Bellford.inst
	if not objectives or not objectives.world or town.so != objectives.world.get("orbit"):
		return ""
	var sites := OrbitSites.of(objectives.world)
	if sites and sites.rocket_unlocked():
		return ""
	var crossing := town.crossing_task()
	match crossing.get("id"):
		"wend_approach":
			return tr("Next · Wend Bridge (%d / %d west bank hexes)") % [crossing.have, crossing.need]
		"wend_repair":
			return tr("Next · Wend Bridge repair (%s)") % Outposts.cost_text(town.cost())
	return ""


func _ink_why(color: Color) -> void:
	if _why.get_theme_color("font_color") != color:  # setting it lays the text out and draws it again
		_why.add_theme_color_override("font_color", color)


func _set_texts(def: Dictionary, quoted: Variant = null) -> void:
	var brief := Hotbar.radio_active()
	var raw: String = objectives.situation if objectives else ""
	var was_saving := not _price.is_empty()
	_price = {}
	if substep != "":  # [v2guide]
		# [v9b] A one-off instruction (water the seed) is the one thing on the card: the step's own
		# price line ("Need 292 more cubes") has nothing to do with it, so it stays off.
		if raw != "" and objectives and (objectives.situation_price or raw == ListDetail.short_text(objectives.call("_step_price"))):
			raw = ""
		set_title(substep)
		_pic.set_kind(substep_pic if substep_pic != "" else picture_of(def))
		_set_why(raw)
		_ink_why(HINT)
		_why.visible = not brief and expanded() and raw != ""
		_hint.visible = false
		_hint_row.visible = false
		_chips.visible = false
		return
	_ink_why(WHY)
	var t: Array[String] = Objectives.texts(def)
	var big: bool = not brief and expanded()
	# Use the same quote for the chips and the opening instruction. Earning
	# the last cube changes the action without advancing the story step.
	var pr: Dictionary = quoted if quoted is Dictionary else (objectives.step_price(def) if objectives else {})
	if not pr.is_empty() and not GameState.can_afford_all(pr):
		var fp: Dictionary = Currencies.fold(pr)
		for cid: String in Currencies.IDS:
			if float(fp.get(cid, 0.0)) > 0.0:
				_price[cid] = float(fp[cid])
	var title := title_of(def, big)
	var selling_here: bool = def.get("_bay_action") == "sell"
	var ready_to_buy: bool = not pr.is_empty() and _price.is_empty() and def.get("id") in ["baler", "tower", "glim"]
	var offer := str(def.get("_yard_offer", "")) if not big and not pr.is_empty() and _price.is_empty() else ""
	if not big and def.has("far_pad") and not pr.is_empty() and _price.is_empty():
		offer = tr("Launch pad")
	if selling_here:
		# A crew sale can fund the entire purchase while Lumi still carries a bale.
		offer = ""
	elif not offer.is_empty():
		# Keep the action and its actual charge together. Goals retains
		# the full instruction about the marked spot or local robot.
		t[1] = offer + "  ·  " + Currencies.cost_text(pr, 1.0, true)
	elif def.get("id") == "power":
		var tools := Objectives.sale_tools(def)
		if objectives and def.get("key") == "cubes_cashed" and objectives.value_of(def) >= objectives.target_of(def):
			# The deposit can precede the completion flash by one poll.
			# Leave 3/3 in place without asking for a fourth bale.
			t[1] = ""
			_hint_now = ""
		elif not tools.is_empty():
			# Share the existing instruction. No new toast or marker.
			if big:
				var options := PackedStringArray()
				for id: String in tools:
					options.append(tr(str(Economy.upgrade_defs[id].name)))
				t[1] += "\n" + tr("Workbench") + "  ·  " + " / ".join(options)
			else:
				t[1] += "\n" + tr("Optional bench upgrades")
	elif ready_to_buy and def.get("id") == "baler":
		title = tr("Buy the Baler")
		t[1] = tr("Workbench") + "  ·  " + tr("Upgrades")
	elif not big and def.get("id") in ["tower", "glim"] and not _price.is_empty() and Pace.baler_unlocked():
		var pilot := objectives._patch()
		if pilot and not pilot.carried.is_empty():
			t[1] = objectives.home_delivery(pilot.carried.size())
		elif Currencies.missing("parts", float(_price.get("parts", 0))) > 0.0:
			t[1] = tr("Scoop electronics and metal to find Parts.")
		else:
			t[1] = tr("Carry bales to the scale by the bin for cubes.")
	elif def.get("id") in ["base2", "wend_repair"] and not pr.is_empty() and _price.is_empty():
		# Both are one payment. Retain the actual cost when the last
		# sale arrives, even on a long walk to the breaker. Let the
		# direction fold away and the radio temporarily take the line.
		if def.id == "base2" and not big:
			title = tr("Build %s") % tr("Workshop")
			t[1] = tr("Workbench") + "  ·  " + tr("Upgrades")
		offer = tr("Cost")
		t[1] += "\n" + offer + "  ·  " + Currencies.cost_text(pr, 1.0, true)
		if was_saving:
			_step_t = 0.0
	elif big and def.get("id") == "base2" and not _price.is_empty():
		var preview := _bridge_preview()
		if not preview.is_empty():
			t[1] += "\n" + preview
	elif (def.get("id") in ["base_4", "rocket_tier_3", "base_5"] and def.has("_goal") and PlanetSteps.planet() == "verdance") or Objectives.base_bill(def):
		if not big and not _price.is_empty():
			var sale := _yard_sale_hint()
			if sale != "" or not def.has("_planet"):  # another planet's step keeps its own line at home
				t[1] = sale
		elif not big and not pr.is_empty():
			# A funded route upgrade used to show the reward where the
			# player had just been reading the price. Keep the two separate.
			offer = tr("Workbench")
			var directions := t[1].get_slice("\n", 0) + "\n" if t[1].contains("\n") or (def.has("_planet") and t[1] != "") else ""
			t[1] = directions + offer + "  ·  " + Currencies.cost_text(pr, 1.0, true)
			if was_saving:
				_step_t = 0.0  # Crew income can finish the bill during a transmission.
	# A survey upgrade is optional. Keep the marker on cleanup and
	# the survey reward in Goals. Give its row to the offer in play.
	var job: Dictionary = def.get("_launch_work", {})
	if not big and not _price.is_empty() and job.has("price") and job.has("why"):
		# Keep just the active bill on screen while saving for the drive.
		t[1] = Objectives.glyphs(job.why)
	elif not big and not brief and def.get("id") == "home_drive_5" and not pr.is_empty() and _price.is_empty():
		# Carry the flight bill through the walk to the rocket. Expanded
		# Goals still shows the completion bonus.
		offer = tr("Cost")
		var meanwhile := str(def.get("_meanwhile", ""))
		t[1] = t[1].get_slice("\n", 0) + ("\n" + Objectives.glyphs(meanwhile) if meanwhile != "" else "") \
			+ "\n" + offer + "  ·  " + Currencies.cost_text(pr, 1.0, true)
	elif not big and not brief and pr.is_empty() and job.has("upgrade_cost"):
		pr = job.upgrade_cost
		offer = tr("Cost")
		t[1] = job.why + "\n" + offer + "  ·  " + Currencies.cost_text(pr, 1.0, true)
	# Speech folds the price row. Keep the action on the marked spot
	# instead of reverting to the name of the town for those seconds.
	if brief and def.has("_yard_offer") and not offer.is_empty():
		set_title(offer)
		_pic.set_kind(picture_of(def))
	elif not big and def.has("_yard_clean"):
		# Keep the action and counter steady through radio chatter.
		# The second line can still point out a partially cleared hex.
		var town := HubPlan.hub_name(PlanetSteps.planet(), int(def.get("_yard_site", -1)))
		set_title(tr("Clean near %s") % town if town != "" and def._yard_clean.y > 1 else t[1])
		_pic.set_kind("hex")
		t[1] = title
		if not brief and objectives and objectives.finishing_yard_hex() >= 0:
			t[1] = tr("Finish the marked hex near %s.") % town if town != "" else tr("Finish the marked hex.")
	elif brief and def.get("_bay_action") == "unlock":
		set_title(t[1])
		_pic.set_kind("tower" if SignalTower.tier() == 0 else "hex")
	else:
		set_title(title)
		_pic.set_kind(picture_of(def))
	# A sale can change the number on every trip. Restart reading time
	# only if the action changes, e.g. from selling to gathering Parts.
	var same_tip := def.has("_hire_gap") and t[1].get_slice("\n", 0) == _why.text.get_slice("\n", 0)
	if not same_tip and t[1] != _why.text and _why.text != "" and (_step_t >= WHY_S or ready_to_buy or def.get("id") == "power"):
		_step_t = 0.0  # [clarity] a new action can arrive without a change of goal
	if not offer.is_empty():
		_set_why(t[1], pr, offer)
	elif def.has("_hire_gap"):
		_set_why(t[1], def._hire_gap, def._hire_name, true)
	else:
		_set_why(t[1], def.get("reward", {}) if def.has("_goal") else {})
	# A live instruction takes priority over the explanation. Expanded goals
	# can show both, so the player can always look up the reason for a step.
	# Radio can hide optional detail, but never the one actionable line.
	# Yard and unlock cards already move their action into the title during speech.
	var in_title: bool = brief and (def.has("_yard_clean") or def.get("_bay_action") == "unlock" or (def.has("_yard_offer") and not offer.is_empty()))
	var show_why: bool = not in_title and _why.text != "" and (big or _hint_now == "" or Settings.guide_level == Access.Guide.STRONG)  # strong: a hint never folds it away
	_reward_row.visible = show_why and _why.visible_characters >= 0 and not brief
	_why.visible = show_why and _why.visible_characters != 0
	_hint.text = _hint_now
	_hint.visible = _hint.text != "" and not in_title
	_hint_row.visible = _hint.visible


## Keep the full text for read() and for languages that need more space.
## The same slot shows a reward, a funded yard price or a hire shortfall.
func _set_why(text: String, amounts: Dictionary = {}, action: String = "", shortfall: bool = false) -> void:
	if text == _why.text and amounts == _reward:
		return
	_reward = amounts
	_why.text = text
	_why.visible_characters = -1
	_reward_row.visible = false
	for child in _reward_row.get_children():
		child.free()
	if amounts.is_empty():
		return
	for id: String in amounts:
		if id not in Currencies.IDS:
			return
	var prefix := tr("Reward")
	var line: String
	if action.is_empty():
		line = tr("Reward: %s") % GoalsPanel.reward_text(amounts, 1.0)
	elif not shortfall:
		prefix = action
		line = action + "  ·  " + Currencies.cost_text(amounts, 1.0, true)
	else:
		var need := tr("need %s")
		if not need.ends_with("%s"):
			return
		prefix = action + "  ·  " + need.trim_suffix("%s").strip_edges()
		line = action + "  ·  " + need % Currencies.cost_text(amounts, 1.0, true)
	if text != line and not text.ends_with("\n" + line):
		return
	var caption := UITheme.label(prefix, 14, WHY)
	lettering(caption)
	_reward_row.add_child(caption)
	for id: String in Currencies.IDS:
		var amount := roundf(float(amounts.get(id, 0)))
		if amount > 0.0:
			_reward_row.add_child(CurrencyIcon.new(id, 16.0))
			var number := "+" + Currencies.have_text(amount) if action.is_empty() else Currencies.exact_text(amount)
			var value := UITheme.label(number, 14, CurrencyIcon.tint(id))
			lettering(value, "bold")
			_reward_row.add_child(value)
	if _reward_row.get_combined_minimum_size().x <= _why.custom_minimum_size.x:
		_why.visible_characters = maxi(0, text.length() - line.length() - 1)


## The objective samples every quarter second. A press or sale can finish
## in the meantime. Only retire the hint if Lumi has taken that action.
func _load_done(kind: String) -> bool:
	if kind not in ["chest", "bale"]:
		return false
	var pilot := objectives._patch()
	if not pilot:
		return false
	if kind == "bale":
		return pilot.carried.is_empty()
	return pilot._cubing > 0.0 or pilot.compartment.fill <= 0.0


func _hold_hint(raw: String, delta: float, kind: String) -> void:
	if raw != "" and _load_done(kind):
		raw = ""
	if _hint_now != "" and _hint_pic.visible and _load_done(_hint_pic.kind):
		_hint_now = ""
	_hint_t += delta
	if raw == _hint_now:
		_hint_clear_t = 0.0
		return
	if raw == "":
		_hint_clear_t += delta
		if _hint_clear_t >= 1.5 and _hint_t >= HINT_HOLD_S:
			_hint_now = ""
			_hint_t = 0.0
		return
	# A device change or rebind can change the bale key mid-load.
	# Keep the same instruction's reading time while updating its key.
	if kind == "chest" and _hint_now != "" and _hint_pic.visible and _hint_pic.kind == "chest" \
			and Pace.baler_unlocked() and not Pace.dump_allowed():
		_hint_now = raw
		_hint_clear_t = 0.0
		return
	if _hint_now == "" or _hint_t >= HINT_HOLD_S:
		_hint_now = raw
		# Keep the icon with this hint until the held line clears too.
		_hint_pic.visible = not kind.is_empty()
		if _hint_pic.visible:
			_hint_pic.set_kind(kind)
		_hint_t = 0.0
		_hint_clear_t = 0.0


## What the card shows, as text (tools and tests): [title, why (even folded), hint or costs, count].
func read() -> Array[String]:
	var hint: String = _hint.text if _hint.visible else ""
	if _chips.visible:
		var cs: PackedStringArray = []
		for k: String in _price:
			cs.append("%s %s" % [k, CostChip.amount_line(Currencies.shown(k), float(_price[k]))])
		hint = (hint + "  " if hint != "" else "") + "  ".join(cs)
	return [_title.text, _why.text, hint, _count.text if _count.text != "" else _plabel]


## [v9d] The picture for a step (ui/step_icons.gd kinds): the thing it is about.
const STEP_PICS: Dictionary = {
	"dump3": "bin", "compartment": "chest", "scoop_size": "scoop", "baler": "press", "power": "bale",
	"tower": "tower", "tower2": "tower", "glim": "lantern", "bench2": "gear", "robot": "bot",
	"shuttle": "rocket", "return_yard": "rocket", "seed": "seed", "haul": "haulbug", "research1": "book", "requests": "check",
}
const KEY_PICS: Dictionary = {
	"hexes_cleaned": "hex", "junk_scooped": "scoop", "junk_dumps": "bin", "cubes_cashed": "bale",
	"robot_bales": "bale", "cubes_made": "press", "perfect_cubes": "press", "plants_planted": "seed",
	"seeds_unlocked": "seed", "plants_bloomed": "flower", "garden_stipend": "sprout", "hexes_restored": "sprout",
	"research_done": "book", "upgrades_bought": "gear", "robots_built": "bot", "shards_found": "book",
	"eggs_found": "star", "parts_found": "part", "hubs_seen": "rocket", "hubs_woken": "flag",
	"rocket_tier": "rocket", "drive_tier": "rocket", "cats_petted": "heart", "seen_deer": "heart",
	"bales_recycled": "recycle", "air_filtered": "recycle", "decor_placed": "flower", "decor_kinds": "flower",
	"decor_charm_best": "flower", "builder_parts_fitted": "bot", "builder_full_custom": "bot",
	"robots_retired": "bot", "radio_plays": "star", "water_tanks": "drop",
}
const ROBOT_PICS: Dictionary = {"haulbug": "haulbug", "seedling": "sprout", "drip": "drop", "skimmer": "wave"}
const UPGRADE_PICS: Dictionary = {"compartment_size": "chest", "baler": "press", "scoop_width": "scoop", "scoop_speed": "scoop"}


static func picture_of(def: Dictionary) -> String:
	var id: String = str(def.get("id", ""))
	var typ: String = str(def.get("type", "stat"))
	var key: String = str(def.get("_partner", def.get("key", "")))
	if STEP_PICS.has(id):
		return str(STEP_PICS[id])
	if id.begins_with("hub_fly") or id.begins_with("rocket_tier"):
		return "rocket"
	if id.begins_with("hub_wake"):
		return "flag"
	if id.begins_with("base") or typ == "hub_level":
		return "house"
	if id.begins_with("hex") and not def.has("_goal"):
		return "hex"
	match typ:
		"river":
			return "bridge" if def.get("bank") == "repair" else "hex"
		"upgrade":
			return str(UPGRADE_PICS.get(key, "gear"))
		"robot":
			return str(ROBOT_PICS.get(key, "bot"))
		"tier":
			return "bot"
		"research":
			return "book"
		"districts":
			return "rocket"
		"hex_level":
			return "sprout"
		"earned":
			return Currencies.local_icon()  # [planets-money] the planet's money (Verdance: the cube)
		"planet_pct":  # [missions] how much of the planet is clean: the map
			return "map"
	return str(KEY_PICS.get(key, "star"))


## [v9d] Kept for callers: the step's picture kind.
static func icon_of(def: Dictionary) -> String:
	return picture_of(def)


## [v2guide] Sets (or clears, with "") the sub-step shown in place of the objective; plain text.
## [guide] The key a checklist line ends in ("Fix the workbench  E"), split off the title and shown
## as a chip under it: the bare letter wrapped onto a line of its own. Returns [title, key]; key is
## "" when the line does not end in the glyph.
static func split_key(text: String, glyph: String) -> Array[String]:
	var t: String = text.strip_edges()
	if glyph == "" or not t.ends_with(glyph) or t.length() <= glyph.length():
		return [t, ""]
	var head: String = t.substr(0, t.length() - glyph.length()).strip_edges()
	if head == "" or t[t.length() - glyph.length() - 1] != " ":
		return [t, ""]  # the glyph is the tail of a word, not a key on its own
	return [head, glyph]


## [guide] The last key glyph of a checklist line as the game sends it (Tutorial.glyphs_bb colours
## each "[color=#...]E[/color]"), "" when it has none.
static func key_of(bb: String) -> String:
	var a: int = bb.rfind("[color=")
	var b: int = bb.rfind("[/color]")
	if a < 0 or b < a:
		return ""
	var open_end: int = bb.find("]", a)
	return bb.substr(open_end + 1, b - open_end - 1).strip_edges() if open_end > 0 and open_end < b else ""


func set_substep(text: String, pr: Array = [-1.0, ""], pic: String = "", key: String = "") -> void:
	substep_progress = pr
	substep_pic = pic if text != "" else ""
	var sk: Array[String] = split_key(text, key)
	text = sk[0]
	_key_chip.visible = sk[1] != "" and text != ""
	_key_label.text = sk[1]
	if text == substep:
		return
	substep = text
	if visible and not _busy:
		_title.modulate.a = 0.0
		create_tween().set_ignore_time_scale(true).tween_property(_title, "modulate:a", 1.0, 0.3)


func _on_completed(_i: int) -> void:
	scale_hint.hide()
	var bonus := objectives.press_bonus if objectives else 0
	var paid := objectives.clear_receipt if objectives else null
	var clear_paid := _displayed_step in ["hex", "hex10"] and paid != null and paid.to_float() > 0.0
	# A pending payment can arrive on the first poll after Continue.
	# Let the card finish fading in with its receipt. Unread, unpaid
	# objectives can still advance quietly.
	if bonus == 0 and not clear_paid and visible and _step_t < MET_S and modulate.a < 0.99:
		_index = -1
		visible = false
		refresh(true)
		return
	_busy = true
	_title.add_theme_color_override("font_color", UITheme.GREEN)
	_count.text = (tr("PERFECT BALE  %s") % ("+%d" % bonus)) if bonus > 0 else tr("DONE")
	if clear_paid or bonus > 0:
		# Put the payment in the existing picture slot for this flash.
		_pic.set_kind(Currencies.local_icon())
	if clear_paid:
		set_title(tr("First hex clean!") if _displayed_step == "hex" else tr("Milestone: %d hexes clean!") % int(objectives.target_of(objectives.chain[_i])))
		_count.text = "+%s %s" % [Settings.fmt(paid), Currencies.local_unit()]
	# The last action already landed. Keep the green title, progress
	# flash and reward together without telling Lumi to do it again.
	_key_chip.visible = false
	_why.visible = false
	_reward_row.visible = false
	# Confirm the goal's exact payment even when a nearby sale or a radio
	# line displaced its preview. A hidden or narrow card leaves the toast.
	if objectives and objectives.survey_payment.get("id") == _displayed_step and substep.is_empty() and is_visible_in_tree():
		var receipt := objectives.survey_payment
		var line := tr("Reward: %s") % GoalsPanel.reward_text(receipt.reward, 1.0)
		_set_why(line, receipt.reward)
		_reward_row.visible = _why.visible_characters == 0
		receipt.shown = _reward_row.visible
		if receipt.shown and not receipt.get("chapter", "").is_empty():
			set_title(receipt.chapter)
	_hint_now = ""
	_hint.text = ""
	_hint.visible = false
	_hint_row.visible = false
	_chips.visible = false
	_price = {}
	_count.visible = true
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_method(func(t: float) -> void:
		_flash = t
		_pips.queue_redraw()
		_bar.queue_redraw(), 0.0, 1.0, 0.25)
	tw.tween_interval(Objectives.NEXT_DELAY_S - 0.75)
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func() -> void:
		_busy = false
		_index = -1
		visible = false
		refresh(true))


## The card is worked out again ten times a second, and at once when its step, its hint or the space it
## has changes or its bar is still filling. In every picture it was the HUD's largest cost on a slow
## computer, for a card that stands still nearly all the time.
const LOOK_S: float = 0.0999
var _owed_s: float = 0.0
var _looked_at: Array = []


func _process(delta: float) -> void:
	if not visible:
		_looked_at = []
		return
	_owed_s += delta
	var now: Array = [substep, substep_progress, Hotbar.radio_active(), expanded(), _busy, objectives,
		objectives.step, objectives.situation, objectives.situation_kind, objectives.situation_price] if objectives else []
	if _owed_s < LOOK_S and now == _looked_at and absf(_shown - maxf(_progress, 0.0)) < 0.001:
		return
	_looked_at = now
	var owed: float = _owed_s
	_owed_s = 0.0
	_look(owed)


func _look(delta: float) -> void:
	_fit_title()
	var brief := Hotbar.radio_active()
	_chapter.visible = not brief and expanded() and _chapter.text != ""
	_way.text = Objectives.way_label() if expanded() and not brief else ""
	_way.visible = _way.text != ""
	_aside.visible = false
	# The completion tick and fade can overlap a fresh transmission too.
	if brief and _busy:
		_why.visible = false
		_hint.visible = false
		_hint_row.visible = false
	if _busy or objectives == null:
		return
	var def: Dictionary = objectives.current()
	if def.is_empty():
		return
	if TranslationServer.get_locale() != _chapter_locale:  # [chapters] the language changed
		_set_chapter(false)
	var raw: String = objectives.situation
	if objectives.situation_price:  # [v9d] a price is shown as cost chips, never as a sentence
		raw = ""
	raw = one_direction(def, raw, str(objectives.situation_kind))
	# A context-specific Parts hint can be deliberately empty when no
	# salvage is available. Let the price chips stand on their own.
	var showing_parts := objectives.situation_kind == "part"
	var price := objectives.step_price(def) if substep.is_empty() else {}
	if raw == "" and not showing_parts and not def.has("_bay_action") and not def.has("_tool_trip") and parts_short(price):
		raw = tr("Scoop electronics and metal to find Parts.")
		showing_parts = true
	# Don't hold a stale Parts hint over a paid-up step.
	if _parts_hint and (raw.is_empty() or not showing_parts):
		_hint_now = ""
	_parts_hint = showing_parts
	# The purchase card already carries this local delivery instruction.
	# Don't hold a second copy as a hint when the stack changes size.
	var same_delivery: bool = def.get("_bay_action") == "sell" and objectives.situation_kind == "bale" and raw == def.get("desc")
	if substep != "" or same_delivery:
		# Resolve the live action again when the substep or duplicate hint ends.
		# Hidden prompts must not run out their hold time or return stale.
		_hint_now = ""
		_hint_clear_t = 0.0
	else:
		_hold_hint(raw, delta, "part" if showing_parts else objectives.situation_kind)
		if not brief and (_hint_now == "" or expanded()) and not _menu_open():
			_step_t += delta
	if substep.is_empty() and not brief:
		_aside.text = _asides.line(def, objectives.world)
		_aside.visible = _aside.text != ""
	_set_texts(def, price)  # the why can change (a wait flag), and the language
	var detail := not brief and expanded()
	var pr: Array = objectives.progress(detail, def) if substep == "" else substep_progress  # [v2guide]
	if substep.is_empty() and def.get("id") == "base2" and not price.is_empty() and _price.is_empty():
		# 1 / 2 means the base level, not how many Workshops remain.
		pr = [-1.0, ""]
	_progress = float(pr[0])
	var label: String = str(pr[1])
	_plabel = label
	_shown = lerpf(_shown, maxf(_progress, 0.0), clampf(delta * 6.0, 0.0, 1.0))
	# Costs replace the bar for purchases. A survey's optional job can
	# change while its land target stays the same.
	_chips.visible = not _price.is_empty()
	if _chips.visible:
		_fill_chips()
	# A small count is pips ("2 / 3" as two lit of three); else a bar and its number.
	_pip_n = 0
	var bank: bool = substep.is_empty() and def.get("type") == "river"
	_bank_slots = int(def.get("need", 0)) if bank else 0
	_bank_done = int(def.get("have", 0)) if bank else 0
	if substep.is_empty() and def.has("_yard_clean"):
		# The count tracks complete blocks. Show the scoop in progress
		# inside the next slot even on short jobs that normally use pips.
		bank = true
		_bank_slots = def._yard_clean.y
		_bank_done = def._yard_clean.x
	elif substep.is_empty() and def.get("id") in ["hex3", "hex10"] and def.get("key") == "hexes_cleaned":
		# The first cleanup counters also include progress on the current
		# block. Ordinary pips would hide every scoop until the clear.
		bank = true
		_bank_slots = int(objectives.target_of(def))
		_bank_done = mini(int(objectives.value_of(def)), _bank_slots)
	_bank_work = clampf(_shown * _bank_slots - _bank_done, 0.0, 1.0)
	if bank and def.has("stage"):
		_bank_segments(int(def.stage))
	var survey: bool = substep.is_empty() and def.get("type") == "planet_pct"
	if survey and DEPARTURE_POINTS.has(def.get("id", "")):
		_departure_segments(def, objectives._survey_counts)
	var m: PackedStringArray = label.split(" / ")
	if not bank and not _chips.visible and m.size() == 2 and m[0].is_valid_int() and m[1].is_valid_int() and int(m[1]) <= PIPS_MAX and int(m[1]) > 1:
		_pip_n = int(m[1])
		_pip_have = int(m[0])
	_pips.visible = _pip_n > 0
	# Keep the edge of the bar still as the number of digits changes.
	_count.custom_minimum_size.x = (162.0 if detail else 108.0) if survey else 0.0
	var show_progress: bool = not _chips.visible or survey
	# A funded repair is a single button press. Leave the space to its
	# price. Retain the clearance meter until the sign can be used.
	if not detail and def.has("_outpost") and def.has("_yard_offer"):
		show_progress = false
	# A single action with nothing to count needs no empty track.
	_bar.visible = show_progress and _pip_n == 0 and _progress >= 0.0 and (_progress > 0.0 or label != "")
	_count.text = label if show_progress else ""
	_count.visible = _count.text != ""
	var drawn: Array = [_shown, _flash, _bank_slots, _bank_done, _bank_work, _displayed_step, _pip_n, _pip_have]
	if drawn != _bar_drawn:
		_bar_drawn = drawn
		_bar.queue_redraw()
		_pips.queue_redraw()


var _bar_drawn: Array = []


## Each small stretch lights one segment. The last stretch may be shorter.
func _bank_segments(stage: int) -> void:
	if stage <= 1 or _bank_slots <= 0:
		return
	var total := _bank_slots
	var done := _bank_done
	_bank_slots = ceili(float(total) / stage)
	_bank_done = floori(float(done) / stage) if done < total else _bank_slots
	var first := _bank_done * stage
	var span := mini(stage, total - first)
	_bank_work = (done - first + _bank_work) / span if span > 0 else 0.0


## The first ten segments include the land cleared before Stack Works.
## Use the same counts as the label. Consecutive points may take different
## numbers of hexes, even on the same save.
func _departure_segments(def: Dictionary, counts: Vector2i) -> void:
	var span: Vector2i = DEPARTURE_POINTS[def.id]
	var start := span.x
	var end := span.y
	if counts.y <= 0 or not is_equal_approx(float(def.get("target", 0.0)), end / 100.0):
		return
	var percent := floori(counts.x * 100.0 / counts.y)
	if percent < start:
		return  # Keep the continuous bar for older saves below this stage.
	_bank_slots = end - start
	_bank_done = mini(percent, end) - start
	if percent < end:
		var first := ceili(percent * counts.y / 100.0)
		var next := ceili((percent + 1) * counts.y / 100.0)
		_bank_work = float(counts.x - first) / (next - first)


func _fill_chips() -> void:
	var sig: String = ",".join(PackedStringArray(_price.keys()))
	if sig != _chip_sig:
		_chip_sig = sig
		for c: Node in _chips.get_children():
			c.queue_free()
		for k: String in _price:
			_chips.add_child(CostChip.new(k))
	for c: Node in _chips.get_children():
		if c is CostChip and not c.is_queued_for_deletion():
			(c as CostChip).set_need(float(_price.get((c as CostChip).currency, 0.0)))


func _draw_pips() -> void:
	var lit := ACCENT.lerp(UITheme.GREEN, _flash)
	for i: int in _pip_n:
		var col := lit if i < _pip_have or _flash > 0.0 else OPEN
		_pips.draw_rect(Rect2(20 * i, _pips.size.y * 0.5 - 3, 17, 6), col)


## The expanded survey count can leave only 48 pixels for ten segments.
## Keep three pixels of fill per segment, then fall back to a continuous bar.
func _segment_gap(width: float) -> float:
	if _bank_slots <= 0:
		return 0.0
	if width >= 5.0 * _bank_slots:
		return 2.0
	if _displayed_step == "pct_17" and width >= 4.0 * _bank_slots:
		return 1.0
	return 0.0


func _draw_bar() -> void:
	var w: float = _bar.size.x
	var y: float = _bar.size.y * 0.5 - 3.0
	# Amber marks completed blocks or percentage points. The active one glows cyan.
	var gap := _segment_gap(w)
	if gap > 0.0 and _flash <= 0.0:
		var stride := (w + gap) / _bank_slots
		for i: int in _bank_slots:
			var rect := Rect2(i * stride, y, stride - gap, 6.0)
			_bar.draw_rect(rect, ACCENT if i < _bank_done else OPEN)
			if i == _bank_done and _bank_work > 0.0:
				rect.size.x *= _bank_work
				_bar.draw_rect(rect, ICE)
		return
	_bar.draw_rect(Rect2(0, y, w, 6.0), OPEN)
	_bar.draw_rect(Rect2(0, y, w * clampf(_shown if _flash <= 0.0 else 1.0, 0.0, 1.0), 6.0), ACCENT.lerp(UITheme.GREEN, _flash))


## [v9d] One currency of a step's price: its icon, "have / need", a thin fill line; amber while
## short, green once met.
class CostChip extends HBoxContainer:
	var currency: String = "cubes"
	var need: float = 0.0
	var _l: Label
	var _line: Control
	var _set: Array = []  # what it shows now

	func _init(cur: String) -> void:
		currency = cur
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", 4)
		add_child(CurrencyIcon.new(cur, 18.0))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vb)
		_l = UITheme.label("", 15, HINT)
		vb.add_child(_l)
		_line = Control.new()
		_line.custom_minimum_size = Vector2(0, 3)
		_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_line.draw.connect(func() -> void:
			var have: float = Currencies.shown(currency)
			var f: float = clampf(have / maxf(need, 0.001), 0.0, 1.0)
			_line.draw_rect(Rect2(0, 0, _line.size.x, 3), Color(1, 1, 1, 0.16))
			_line.draw_rect(Rect2(0, 0, _line.size.x * f, 3), UITheme.GREEN if f >= 1.0 else HINT))
		vb.add_child(_line)

	## One cube short of the drive can read "1.2M / 1.2M". Show the
	## exact gap only when the compact numbers hide it.
	static func amount_line(have: float, price: float) -> String:
		var held := Currencies.have_text(minf(have, price))
		var due := Settings.fmt(BigNum.from_float(price))
		if held == due and have < price:
			var gap := Currencies.price_units(price) - Currencies.have_units(have)
			if gap > 0.0:
				return TranslationServer.translate("need %s") % Currencies.exact_text(gap)
		return "%s / %s" % [held, due]

	func set_need(n: float) -> void:
		need = n
		var have: float = Currencies.shown(currency)  # [v10ui] the HUD's number, floored the same way
		if _set == [have, need, TranslationServer.get_locale()]:
			return
		_set = [have, need, TranslationServer.get_locale()]
		_l.text = amount_line(have, need)
		_l.add_theme_color_override("font_color", UITheme.GREEN if have >= need else HINT)
		_line.queue_redraw()
