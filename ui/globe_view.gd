class_name GlobeView
extends CanvasLayer
## Holographic survey map of the whole planet. Every hex is drawn colored by its surveyed state:
## junk, clean, planted, growing, restored, water; cities outlined, hubs and Patch marked.
## The map is a snapshot: it shows when it was surveyed and can be refreshed for a fee
## (later: survey drone upgrades for periodic updates, then a live layer).

signal closed
## Zoomed in past the near end, over Lumi's part of the planet (ui/juno_hub.gd goes on from there).
signal dived

## [v2map] Owner note 40: our own look, a warm seed-keeper's hologram. Restoration reads as junk
## grey turning to leaf green as hexes are cleaned and planted; water a deep teal.
const COLORS: Dictionary = {
	PlanetData.State.JUNK: Color(0.55, 0.45, 0.36),
	PlanetData.State.CLEAN: Color(0.93, 0.86, 0.6),
	PlanetData.State.PLANTED: Color(0.66, 0.84, 0.4),
	PlanetData.State.GROWING: Color(0.46, 0.8, 0.33),
	PlanetData.State.RESTORED: Color(0.27, 0.72, 0.27),
	PlanetData.State.WATER: Color(0.1, 0.25, 0.33),  # [light] the art direction's water: a cold grey-green toward blue-grey teal (it was a saturated teal); as dark as before so the glyphs read
}

var planet: PlanetData
## [orbE] Round planet (--orbit): the survey reads SphereCells (same ids as `planet`) and draws the
## far shell's big hexes; sphere_grid places the "you are here" marker; Lumi holds it on local up.
var cells: SphereCells
var shell: SphereShell
var sphere_grid: SphereGrid
var _shell_snap: Image
var _survey_globe: SurveyGlobe
var patch_cell_provider: Callable = func() -> int: return -1
var is_open: bool = false
var _blind: bool = false  # the palette the legend and the globe were painted with

var _snapshot := PackedByteArray()
var _snapshot_time: float = -1.0
var _root: Control
var _vp: SubViewport
var _pivot: Node3D
var _globe: MeshInstance3D
var _marker: MeshInstance3D
var _cam: Camera3D
var _age: Label
var _ark: Label
var _resurvey: Button
var _drag: bool = false
var _yaw: float = 0.0
var _pitch: float = 0.3
var _zoom: float = 3.2
## [v10ui] Owner, 20 Nov: "on map view it looks great but I should be able to manipulate globe with
## mouse". The drag was written long ago but never arrived: the map's full-screen root Control took
## every mouse press before _unhandled_input saw it. The root now reads the mouse itself (so the
## cards and buttons on top of it keep their clicks), the ground under the cursor follows the
## cursor, a let-go globe coasts a little, the wheel / two-finger scroll / pinch zoom smoothly, and
## "Find Lumi" (button, key, double-click) turns back to where he stands.
## Lucas, 26 Dec: "I hardly could zoom in". 1.4 left the hand-held globe's camera a globe and a half
## away. Now the ground fills the screen at the near end (about 450 m of Verdance from top to bottom),
## and zooming on from there goes down to the live view from above (`dived`).
const ZOOM_MIN: float = 1.1
const ZOOM_NEAR: float = 2.0  # closer than this each step is a share of the height over the ground
const DIVE_PUSH: float = 0.3  # how much further in (log of the zoom asked for) starts the way down
const ZOOM_MAX: float = 6.0
const ZOOM_HOME: float = 3.2
const FULL_BACK: float = 1.15  # full screen, the camera stands this much further off, so the globe clears the plate
const FULL_GLYPH: float = 0.45  # and the glyphs and names are this much smaller: that globe is over twice as big on screen
const PITCH_MAX: float = 1.4
const SPIN_MAX: float = 4.0  # rad/s a flick can leave the globe with
const SPIN_FADE: float = 4.5  # per second: the coast is over in about a second
var _zoom_to: float = ZOOM_HOME  # what the wheel asks for; _zoom glides to it
var _spin := Vector2.ZERO  # coasting speed after a drag (yaw, pitch), rad/s
var _drag_step := Vector2.ZERO  # what the drag turned this frame
var _drag_still: float = 0.0  # seconds since the dragging mouse last moved
var _home_yaw: float = 0.0  # the view that looks at Lumi
var _home_pitch: float = 0.3
var _homing: bool = false
var _find_btn: Button
var _first_hint: PromptLabel
var _hub_list: VBoxContainer
var _pct: Label
var _pct_sub: Label
var _bar: ProgressBar
var _rows: VBoxContainer
var _big: Label
var _grid_lines: MeshInstance3D
## Hand-held mode: Patch raises a claw and projects the globe into the real world.
var holder: Node3D  # Patch (has .model: PatchModel)
var world_root: Node3D
var _dim: ColorRect
var _svc: SubViewportContainer
var _anchor: Node3D
var _beam: MeshInstance3D
var _world_cam: Camera3D
var _prev_cam: Camera3D
var _handheld: bool = false
var _holo_mat: ShaderMaterial
var rocket_ready: Callable = func() -> bool: return false
## Why the rocket can't launch right now (shown in the hub list while rocket_ready is false).
var rocket_lock_text: Callable = func() -> String: return "Locked."
var launch_to: Callable = func(_hub: int) -> void: pass
## [orbD] Which hubs the launch list offers (indices into planet.hubs); unset: the flat game's
## base hubs. On a walkable globe: the hub sites (planet/sites/orbit_sites.gd).
var hub_order: Callable = Callable()
var current_hub: int = 0
var _fly_t: float = -1.0
var _fly_from := Vector3.ZERO
var _fly_to := Vector3.ZERO
var _fly_dur: float = 5.0
## Set by fly(): the rocket flight hologram can't be dismissed (the scene reloads after it).
var _flight_locked: bool = false
## [home] Opens the solar-system map (set by systems/homeward_director.gd); the button hides without it.
var open_system: Callable = Callable()
var _system_btn: Button
## [v2map] Owner note 40: on the round game the map is only a map; the rocket's destination list
## (ui/rocket_picker.gd, E at the rocket) does the travel. false hides the Rocket card.
var travel_in_map: bool = true
var _rocket_card: Control
var _hint: PromptLabel
## [v2map] How many bases the legend counts (the round globe has its hub sites, not planet.hubs).
var hub_count: Callable = Callable()
## [v10ui] Owner, playtest 3 #109: "see how many sections you have left on the planet and what %
## you have done". With this set (the round game) the map is the planet's progress view: always
## live and free, a whole-number "N% clean" over the base areas, "X of Y bases clean" and one row
## per area (picture, name, bar, %, green when clean). Bases not found yet share one line, a lock each.
## Returns [{name, ok, n, kind: home|awake|asleep|locked, here}], in the order of the base path.
var areas_fn: Callable = Callable()
## The live survey also counts ground outside the main route's rows.
## Returns {counts: Vector2i, local?: Dictionary, side_areas?: Array}.
var survey_fn: Callable = Callable()
var _areas_lbl: Label
## Lucas, 22 Dec: the map "should also show entire world percentage and count of hexes left".
var _world_row: HBoxContainer
var _world_name: Label
var _world_pct: Label
var _world_left: Label
var _card_title: Label
var _card_glyph: TextureRect  # the state of the base the card is about
var _card_sub: Label
var _area_rows: VBoxContainer
var _area_sig: String = ""
var _legend: VBoxContainer
var _legend_line: Control
var _state_keys: Dictionary[String, TextureRect] = {}
var _point_key := false
var _bar_full: bool = false
var _world_line: Control
var _shown_bases: int = 0  # bases the card shows: a row each, or a lock each for the ones not found yet
var _controls: BoxContainer  # the key line and Find Lumi: side by side where there is room


## Whole percent for thresholds and the planet summary.
static func whole_pct(ok: int, n: int) -> int:
	return floori(100.0 * float(ok) / maxf(1.0, float(n)) + 1e-8) if n > 0 else 0


static func _area_done(a: Dictionary) -> bool:
	var n := int(a.get("n", 0))
	return n > 0 and a.get("kind", "locked") != "locked" and a.get("counted", true) and int(a.get("ok", 0)) >= n


## The rows track local progress. Only the planet survey can count
## overlapping regions once and include the optional land as well.
static func progress_of(areas: Array, counts: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	var ok: int = 0
	var n: int = 0
	var done: int = 0
	for a: Dictionary in areas:
		if a.get("counted", true):
			ok += int(a.get("ok", 0))
			n += int(a.get("n", 0))
		if _area_done(a):
			done += 1
	if counts.y >= 0:
		ok = counts.x
		n = counts.y
	return {"pct": whole_pct(ok, n), "frac": float(ok) / maxf(1.0, float(n)), "done": done, "total": areas.size(), "ok": ok, "n": n}


func progress_mode() -> bool:
	return areas_fn.is_valid()


func survey_progress() -> Dictionary:
	var areas: Array = areas_fn.call() if progress_mode() else []
	var live: Dictionary = survey_fn.call() if survey_fn.is_valid() else {}
	var pr := progress_of(areas + live.get("side_areas", []), live.get("counts", Vector2i(-1, -1)))
	pr["rows"] = areas
	pr["side_areas"] = live.get("side_areas", [])
	pr["local"] = live.get("local", here_area(areas))
	pr["destination"] = live.get("destination", "")
	return pr


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.035, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	_dim = dim
	var svc := SubViewportContainer.new()
	_svc = svc
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(svc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	svc.add_child(_vp)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	_globe = MeshInstance3D.new()
	_pivot.add_child(_globe)
	_marker = MeshInstance3D.new()
	_marker.mesh = ProcMesh.sphere(0.03, 10, 5)
	_marker.material_override = Mats.lamp(Color(1.0, 0.95, 0.6), 2.0)
	_pivot.add_child(_marker)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_vp.add_child(_cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	# Left: survey card (big percentage + counts), then the show-on-map card.
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	left.position = Vector2(28, 28)
	_root.add_child(left)
	var c1: Array = _holo_card(tr("Map"), 300, tr("Verdance"))
	left.add_child(c1[0])
	var b1: VBoxContainer = c1[1]
	_card_title = b1.get_child(0).get_child(1).get_child(0) as Label
	_card_glyph = b1.get_child(0).get_node("Glyph") as TextureRect
	_card_sub = b1.get_child(0).get_child(1).get_child(1) as Label
	var lead := HFlowContainer.new()  # "12% clean   114 of 946 hexes": one line where it fits
	lead.add_theme_constant_override("h_separation", 12)
	lead.add_theme_constant_override("v_separation", 0)
	b1.add_child(lead)
	_pct = UITheme.label("0.0 %", 24, CREAM)
	_pct.add_theme_font_override("font", UITheme.face("semibold"))
	lead.add_child(_pct)
	_pct_sub = UITheme.label("", 14, UITheme.MUTED)
	_pct_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lead.add_child(_pct_sub)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 8)
	_meter(_bar, UITheme.ICE)
	b1.add_child(_bar)
	_world_line = _hairline()
	_world_line.visible = false
	b1.add_child(_world_line)
	_world_row = HBoxContainer.new()
	_world_row.visible = false
	b1.add_child(_world_row)
	_world_name = UITheme.label("", 16, CREAM)
	_world_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_row.add_child(_world_name)
	_world_pct = UITheme.label("", 16, CREAM)
	_world_row.add_child(_world_pct)
	_world_left = UITheme.label("", 14, UITheme.MUTED)
	_world_left.visible = false
	b1.add_child(_world_left)
	_areas_lbl = UITheme.label("", 14, CREAM)  # [v10ui] "2 of 6 bases clean"; [v15qa] small: the planet's % under this base's
	_areas_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_areas_lbl.visible = false
	b1.add_child(_areas_lbl)
	_area_rows = VBoxContainer.new()
	_area_rows.add_theme_constant_override("separation", 2)
	_area_rows.visible = false
	b1.add_child(_area_rows)
	_legend_line = _hairline()
	_legend_line.visible = false
	b1.add_child(_legend_line)
	_legend = VBoxContainer.new()  # what the globe shows: the ground's colours, then a base's picture
	_legend.add_theme_constant_override("separation", 4)
	_legend.visible = false
	var ground := _legend_row()
	for lg: Array in [[PlanetData.State.JUNK, tr("Trash")], [PlanetData.State.CLEAN, tr("Clean")], [PlanetData.State.RESTORED, tr("Green")]]:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", UITheme.box(_legend_col(lg[0]), Color(0, 0, 0, 0), 0, 4, 0))
		var entry := _legend_entry(dot, lg[1])
		ground.add_child(entry)
		if lg[0] == PlanetData.State.JUNK:
			RoleMark.Swatch.on(entry)  # trash is hatched on the globe too
	var states := _legend_row()
	for key: Array in [["dirty", tr("Dirty")], ["progress", tr("In progress")], ["sprout", tr("Restored")]]:
		var pic := _glyph_rect(key[0], 16.0)
		_state_keys[key[0]] = pic
		states.add_child(_legend_entry(pic, key[1]))
	_sync_point_key(nearness(_zoom))
	b1.add_child(_legend)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	b1.add_child(_rows)
	for k: Array in [["junk", _legend_col(PlanetData.State.JUNK), tr("Not cleaned yet")], ["clean", _legend_col(PlanetData.State.CLEAN), tr("Cleaned")],
			["planted", _legend_col(PlanetData.State.PLANTED), tr("Greening") if AutoGrow.on() else tr("Planted")], ["growing", _legend_col(PlanetData.State.GROWING), tr("Growing")],  # [v13goals] it greens by itself
			["restored", _legend_col(PlanetData.State.RESTORED), tr("Restored")], ["cities", CREAM, tr("Cities")],
			["hubs", MapGlyphs.LEAF, tr("Bases")]]:
		var r: HBoxContainer = UITheme.stat_row(k[1], k[2])
		r.name = k[0]
		_rows.add_child(r)
		if k[0] == "junk":
			RoleMark.Swatch.on(r)
	_blind = UITheme.colorblind()
	Settings.changed.connect(_follow_palette)
	_age = UITheme.label("", 14, UITheme.MUTED)
	b1.add_child(_age)
	_ark = UITheme.label("", 14, MapGlyphs.LEAF)  # [bloom] Seed Ark / Verdance Bloom line
	b1.add_child(_ark)
	_resurvey = Button.new()
	_resurvey.custom_minimum_size = Vector2(0, 38)
	_holo_button(_resurvey)
	_resurvey.pressed.connect(_on_resurvey)
	b1.add_child(_resurvey)
	_system_btn = Button.new()  # [home] zoom out to the solar-system map (ui/system_map.gd)
	_system_btn.custom_minimum_size = Vector2(0, 38)
	_system_btn.text = tr("Solar system")
	_holo_button(_system_btn)
	_system_btn.pressed.connect(func() -> void:
		if open_system.is_valid() and not _flight_locked:
			close_view()
			open_system.call())
	b1.add_child(_system_btn)
	# Right: rocket destinations.
	var right := VBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.offset_right = -28
	right.offset_top = 28
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_root.add_child(right)
	_rocket_card = right
	var c2: Array = _holo_card(tr("Rocket"), 320, tr("Travel between bases"))
	right.add_child(c2[0])
	_hub_list = VBoxContainer.new()
	_hub_list.add_theme_constant_override("separation", 6)
	(c2[1] as VBoxContainer).add_child(_hub_list)
	# [v2map] Top centre: big readout and the controls on one soft plate (at the bottom the
	# subtitles covered them, and bare text over the daylit world was hard to read).
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", Inst.panel(10))  # [v10ui] solid enough that world text behind (a town sign) never reads through
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 18
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	top.add_child(tv)
	_big = UITheme.label("", 24, CREAM)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(_big)
	_first_hint = PromptLabel.new("", 16, CREAM)
	_first_hint.name = "FirstHint"
	_first_hint.align_center = true
	_first_hint.visible = false
	tv.add_child(_first_hint)
	var hint := PromptLabel.new(tr("[k]Drag to spin   ·   Scroll to zoom   ·   [/k][p]{@look}  spin     {zoom_out}{zoom_in}  zoom     {@dpad}  launch list     [/p]{open_globe}  close"), 14)  # [deck]
	hint.align_center = true
	_controls = BoxContainer.new()
	_controls.alignment = BoxContainer.ALIGNMENT_CENTER
	_controls.add_theme_constant_override("separation", 6)
	tv.add_child(_controls)
	_controls.add_child(hint)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hint = hint
	_find_btn = Button.new()  # [v10ui] the obvious way back after turning the globe
	_find_btn.name = "FindLumi"
	_find_btn.custom_minimum_size = Vector2(150, 34)
	_find_btn.text = tr("Find Lumi")
	_find_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_find_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_holo_button(_find_btn)
	_find_btn.pressed.connect(find_lumi)
	_controls.add_child(_find_btn)
	MouseClose.inline(_controls, tr("Close"), func() -> void: MouseClose.send(self, "open_globe"))
	_top_plate = top
	_left_card = left
	left.minimum_size_changed.connect(_fit_survey)
	_root.resized.connect(_fit_top)  # [v6screens]
	_root.gui_input.connect(_on_root_input)  # [v10ui] the mouse on the globe (not on a card)
	_root.visible = false


## [v6screens] On a narrow screen (big interface scale) the top plate would sit on the side cards:
## it moves under the rocket card on the right, and its big count (the left card has the same
## numbers) goes.
var _top_plate: PanelContainer
var _left_card: Control


## Let translated yard names use a little more width on short screens.
## Reflow again after wrapping so Solar system stays within reach.
func _fit_survey() -> void:
	if not progress_mode() or _root.size.y <= 0.0:
		return
	_left_card.reset_size()
	var available := _root.size.y - 2.0 * _left_card.position.y + JunoHub.inset
	_left_card.scale = Vector2.ONE * clampf(available / maxf(_left_card.size.y, 1.0), 0.1, 1.0)


func _fit_top() -> void:
	if _top_plate == null or _left_card == null:
		return
	var w: float = _root.size.x
	var right_w: float = _rocket_card.get_combined_minimum_size().x + 28.0 if _rocket_card and _rocket_card.visible else 0.0
	# Key line and button side by side while the plate stays clear of the card, else one under the other.
	var row_w: float = _hint.get_combined_minimum_size().x + 16.0 + _find_btn.get_combined_minimum_size().x
	var side_by_side: bool = progress_mode() and w * 0.5 - row_w * 0.5 - 12.0 > 28.0 + 300.0 + 12.0
	_controls.vertical = not side_by_side
	_controls.add_theme_constant_override("separation", 16 if side_by_side else 6)
	var plate_w: float = maxf(0.0 if progress_mode() else _big.get_minimum_size().x, maxf(row_w if side_by_side else _hint.get_combined_minimum_size().x, _first_hint.get_combined_minimum_size().x if _first_hint.visible else 0.0)) + 24.0  # the same whether _big shows or not
	if progress_mode():
		var compact := _root.size.y < 640.0
		_left_card.position = (Vector2(14, 12) if compact else Vector2(28, 28)) + Vector2(0, JunoHub.inset)
		_left_card.custom_minimum_size.x = clampf(w - plate_w - 56.0, 300.0, 360.0) if compact else 300.0
		_fit_survey()
	var left_end: float = _left_card.position.x + _left_card.get_combined_minimum_size().x
	var narrow: bool = w * 0.5 - plate_w * 0.5 < left_end + 12.0 or (right_w > 0.0 and w * 0.5 + plate_w * 0.5 > w - right_w - 12.0)
	_big.visible = not narrow and not progress_mode()  # [v15qa] the card says it; the plate keeps to the controls
	if narrow:  # under the rocket card on the right (the survey card fills the left)
		var below: float = 28.0 + JunoHub.inset + (_rocket_card.get_combined_minimum_size().y + 12.0 if _rocket_card and _rocket_card.visible else 0.0)
		_top_plate.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_top_plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_top_plate.offset_left = 0.0
		_top_plate.offset_right = -28.0
		_top_plate.offset_top = below
		_top_plate.offset_bottom = below
	else:
		_top_plate.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_top_plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_top_plate.offset_left = 0.0
		_top_plate.offset_right = 0.0
		_top_plate.offset_top = 18.0 + JunoHub.inset
		_top_plate.offset_bottom = 18.0 + JunoHub.inset
	_top_plate.grow_vertical = Control.GROW_DIRECTION_END


const GLOBE_TINT := Color(0.47, 0.86, 0.78)  # the hologram globe keeps its own tint
const CREAM := UITheme.CREAM


static func _hairline() -> ColorRect:
	var line := ColorRect.new()
	line.color = Inst.LINE
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func _meter(bar: ProgressBar, col: Color) -> void:
	bar.add_theme_stylebox_override("fill", UITheme.box(col, Color(0, 0, 0, 0), 0, 4, 0))
	bar.add_theme_stylebox_override("background", UITheme.box(Color(UITheme.ICE, 0.14), Color(0, 0, 0, 0), 0, 4, 0))


func _legend_row() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 2)
	_legend.add_child(row)
	return row


static func _legend_entry(mark: Control, text: String) -> HBoxContainer:
	var entry := HBoxContainer.new()
	entry.add_theme_constant_override("separation", 6)
	entry.add_child(mark)
	entry.add_child(UITheme.label(text, 14, UITheme.MUTED))
	return entry


## A plate with a picture, a name, a small second line and a hairline under them.
func _holo_card(title: String, width: float, subtitle: String) -> Array:
	var pc := PanelContainer.new()
	var sb := Inst.panel(16)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(width, 0)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	pc.add_child(body)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	body.add_child(head)
	var glyph := TextureRect.new()
	glyph.texture = MapGlyphs.texture("sprout")
	glyph.custom_minimum_size = Vector2(30, 30)
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.name = "Glyph"
	head.add_child(glyph)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	head.add_child(tv)
	tv.add_child(UITheme.label(title, 20, CREAM))
	tv.add_child(UITheme.label(subtitle, 14, UITheme.MUTED))
	body.add_child(_hairline())
	return [pc, body]


func _holo_button(b: Button) -> void:
	Inst.secondary(b)
	b.add_theme_font_size_override("font_size", 16)


func _exit_tree() -> void:
	if _survey_globe:
		_survey_globe.finish()


func survey_cost() -> BigNum:
	return BigNum.from_float(40.0 + 3.0 * float(planet.restored_count()))


## Takes a fresh snapshot of the planet state (free on first use).
func survey() -> void:
	var ht: int = Hitch.t()
	if cells and shell:  # [orbE]
		shell.update(1000.0)  # flush pending big-hex aggregates first
		_shell_snap = SphereMapMesh.snapshot(shell)
	_snapshot = cells.state.duplicate() if cells else planet.state.duplicate()
	_snapshot_time = float(GameState.stats.get("time_played", 0.0))
	_build_mesh()
	Hitch.mark("map globe", ht)


func open_view() -> void:
	_fit_top.call_deferred()  # [v6screens]
	if DevHooks.has("survey-zoom"):  # [v5text] dev: open the survey at a zoom (1.4 near .. 6.0 far)
		_zoom = clampf(DevHooks.get_f("survey-zoom", ZOOM_HOME), ZOOM_MIN, ZOOM_MAX)
	_zoom_to = _zoom
	_spin = Vector2.ZERO
	_drag = false
	_homing = false
	if planet == null:
		return
	if _snapshot.is_empty() or progress_mode():  # [v10ui] the progress view is always live and free
		survey()
	if progress_mode():
		GameState.flags["map_seen"] = true  # the "Look at the map" step
	is_open = true
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)
	Audio.play("whoosh", 0.7, -8.0, 0.04, "menu")
	var ht: int = Hitch.t()
	_set_handheld(holder != null and world_root != null)
	if not _handheld:
		_show_hud(false)
	Hitch.mark("map place", ht)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.25)
	ht = Hitch.t()
	_refresh_text()
	Hitch.mark("map text", ht)
	if sphere_grid and int(patch_cell_provider.call()) >= 0:  # [v2map] open on Lumi's side of the globe
		focus_on(int(patch_cell_provider.call()))
	_rocket_card.visible = travel_in_map  # [v2map]
	if travel_in_map:
		_refresh_hubs()
	# [v10ui] Until the player has turned the globe once: one plain line that says how.
	_first_hint.visible = not bool(GameState.flags.get("map_turned", false))
	_first_hint.modulate.a = 1.0
	_sync_hint()
	_focus_first.call_deferred()  # [deck] pad players need a focused control for the D-pad


## [deck] Whether the action's controller button is held (the wheel keeps its own step zoom).
func _pad_held(action: String) -> bool:
	var ev: InputEvent = Settings.binding(action, true)
	if ev is InputEventJoypadButton:
		return Input.is_joy_button_pressed(Settings.last_pad_device, (ev as InputEventJoypadButton).button_index)
	if ev is InputEventJoypadMotion:
		return Input.get_joy_axis(Settings.last_pad_device, (ev as InputEventJoypadMotion).axis) * signf((ev as InputEventJoypadMotion).axis_value) > 0.5
	return false


## [deck] First enabled Launch button, else Re-survey (the hub list was just rebuilt).
func _focus_first() -> void:
	if not is_open:
		return
	for row: Node in _hub_list.get_children():
		if row.is_queued_for_deletion():
			continue
		for b: Node in row.find_children("*", "Button", true, false):
			if not (b as Button).disabled:
				(b as Button).grab_focus()
				return
	if _resurvey and _resurvey.visible and not _resurvey.disabled:
		_resurvey.grab_focus()
		return
	if _find_btn and _find_btn.is_visible_in_tree():  # [v10ui] pad: A turns back to Lumi
		_find_btn.grab_focus()


func _refresh_hubs() -> void:
	for c: Node in _hub_list.get_children():
		c.queue_free()
	var ready_: bool = rocket_ready.call()
	if not ready_:
		var l := UITheme.label(str(rocket_lock_text.call()), 14, UITheme.MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hub_list.add_child(l)
	var here: Vector3 = planet.grid.centers[planet.hubs[current_hub]]
	var order: Array = range(planet.base_hub_count if planet.base_hub_count > 0 else planet.hubs.size())  # [biomes] frontiers launch from the Rockets tab
	if hub_order.is_valid():  # [orbD]
		order = hub_order.call()
	order.sort_custom(func(a: int, b: int) -> bool:
		return here.angle_to(planet.grid.centers[planet.hubs[a]]) < here.angle_to(planet.grid.centers[planet.hubs[b]]))
	for i: int in order.filter(func(x: int) -> bool: return x != current_hub).slice(0, 5):  # [biomes]
		var cell: int = planet.hubs[i]
		var nm: String = tr(str(planet.cities[planet.city[cell]]["name"])) if planet.city[cell] >= 0 else tr("%s site") % PlanetData.biome_name(planet.biome[cell])
		var km: float = here.angle_to(planet.grid.centers[cell]) * planet.radius_m / 1000.0
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.row_box())
		var hb := HBoxContainer.new()
		row.add_child(hb)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 0)
		vb.add_child(UITheme.label(nm, 15, Color.WHITE))
		vb.add_child(UITheme.label(tr("%d sectors away") % int(km * 1000.0 / 17.3), 14, UITheme.MUTED))
		hb.add_child(vb)
		var b := Button.new()
		b.text = tr("Launch")
		b.disabled = not ready_
		_holo_button(b)
		b.pressed.connect(func() -> void:
			close_view()
			launch_to.call(i))
		hb.add_child(b)
		_hub_list.add_child(row)


## Rocket flight: a glowing marker arcs from one hub to another while the globe turns to follow.
func fly(from_hub: int, to_hub: int, duration: float) -> void:
	if _snapshot.is_empty():
		survey()
	_fly_from = planet.grid.centers[planet.hubs[from_hub]]
	_fly_to = planet.grid.centers[planet.hubs[to_hub]]
	_fly_dur = duration
	_fly_t = 0.0
	_flight_locked = true
	is_open = true
	_root.visible = true
	_zoom = 2.6
	_zoom_to = _zoom
	_drag = false
	_spin = Vector2.ZERO
	_homing = false
	Audio.play("whoosh", 0.5, -14.0)


## Open, and not in the middle of a flight.
func can_leave() -> bool:
	return is_open and not _flight_locked and _fly_t < 0.0


func close_view() -> void:
	if not is_open or _flight_locked:
		return
	is_open = false
	_root.visible = false
	_set_handheld(false)
	_show_hud(true)
	Audio.play("whoosh", 1.1, -12.0, 0.04, "menu")  # the hologram folds away (opening had a sound, closing had none)
	EventBus.ui_modal_changed.emit(false)
	closed.emit()


func _show_hud(on: bool) -> void:
	if world_root and world_root.get("hud") != null:
		world_root.hud.visible = on


## Switch between the hand-held hologram in the world and the full-screen view (rocket flight).
func _set_handheld(on: bool) -> void:
	var model: PatchModel = holder.get("model") if holder else null
	if on:
		if _anchor == null:
			_anchor = Node3D.new()
			_anchor.name = "SurveyHologram"
			world_root.add_child(_anchor)
			_beam = MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.9
			cone.bottom_radius = 0.04
			cone.height = 1.0
			cone.cap_top = false
			cone.cap_bottom = false
			_beam.mesh = cone
			var bm := StandardMaterial3D.new()
			bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			bm.cull_mode = BaseMaterial3D.CULL_DISABLED
			bm.albedo_color = Color(0.25, 0.7, 1.0) * 0.18
			_beam.material_override = bm
			_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world_root.add_child(_beam)
			_world_cam = Camera3D.new()
			_world_cam.fov = 55.0
			_world_cam.near = 0.05
			world_root.add_child(_world_cam)
			# [v15qa] Play-test: "the globe is small with the busy world showing behind it". A dark,
			# see-through shell round the globe, seen from inside: whatever lies further than
			# SHADE_R from the globe is dimmed, Lumi and the ground at his feet keep their light.
			_shade = MeshInstance3D.new()
			_shade.name = "MapShade"
			var shell := SphereMesh.new()
			shell.radius = SHADE_R
			shell.height = SHADE_R * 2.0
			shell.radial_segments = 24
			shell.rings = 12
			_shade.mesh = shell
			_shade_mat = StandardMaterial3D.new()
			_shade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_shade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_shade_mat.cull_mode = BaseMaterial3D.CULL_FRONT
			_shade_mat.albedo_color = Color(SHADE_COL, 0.0)
			_shade_mat.render_priority = -1  # before the hologram and its glyphs
			_shade.material_override = _shade_mat
			_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world_root.add_child(_shade)
		_pivot.reparent(_anchor, false)
		_pivot.position = Vector3.ZERO
		_anchor.visible = true
		_beam.visible = true
		_shade.visible = true
		_shade_mat.albedo_color.a = 0.0
		create_tween().tween_property(_shade_mat, "albedo_color:a", SHADE_A, 0.5)
		_prev_cam = get_viewport().get_camera_3d()
		_pick_hand_side()  # [v15qa] a side with a clear view, chosen anew at every opening
		_world_cam.global_transform = _prev_cam.global_transform if _prev_cam else Transform3D.IDENTITY
		_world_cam.current = true
		_dim.visible = false
		_svc.visible = false
		_anchor.scale = Vector3.ONE * 0.01
		create_tween().tween_property(_anchor, "scale", Vector3.ONE * HAND_R, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Audio.play("sparkle", 0.6, -10.0)
		if world_root.get("hud") != null:
			world_root.hud.visible = false
		if model:
			model.holding = true
			model.set_happy(0.7)
		_show_carried(false)
	else:
		_show_carried(true)
		if _anchor and _pivot.get_parent() == _anchor:
			_pivot.reparent(_vp, false)
			_pivot.position = Vector3.ZERO
			_pivot.scale = Vector3.ONE
		if _anchor:
			_anchor.visible = false
			_beam.visible = false
			_shade.visible = false
		if _prev_cam and is_instance_valid(_prev_cam) and _handheld:
			_prev_cam.current = true
		_dim.visible = true
		_svc.visible = true
		if world_root and world_root.get("hud") != null:
			world_root.hud.visible = true
		if model:
			model.holding = false
	_handheld = on


func _on_resurvey() -> void:
	if not GameState.spend("cubes", survey_cost()):
		Audio.play("buzz", 1.2, -8.0)
		EventBus.toast.emit(tr("Not enough %s") % Currencies.local_unit(), "info")  # [v9d] a refused survey said nothing; [planets-money]
		return
	survey()
	Audio.play("sparkle", 0.8, -6.0)
	_refresh_text()


func _refresh_text() -> void:
	if progress_mode():
		_refresh_progress()
		return
	var counts: Dictionary = {}
	var land: int = 0
	# [v5text] Hub ground (the yards and the ground under town buildings) is nobody's work: the HUD's
	# planet % leaves it out, so the rows here do too (a new game no longer shows "386 hexes clean").
	var hub_ground: bool = cells != null and cells.flags.size() == _snapshot.size()
	for i: int in _snapshot.size():
		var st: int = _snapshot[i]
		if hub_ground and st != PlanetData.State.WATER and (cells.flags[i] & SphereCells.F_HUB) != 0:
			continue
		counts[st] = int(counts.get(st, 0)) + 1
		if st != PlanetData.State.WATER:
			land += 1
	var junk: int = int(counts.get(PlanetData.State.JUNK, 0))
	var cleaned: int = land - junk
	var head: Array = headline(cleaned, land)  # [v5text]
	_pct.text = str(head[0])
	_pct_sub.text = str(head[1])
	_bar.value = float(head[2]) * 100.0
	var vals: Dictionary = {"junk": junk, "clean": counts.get(PlanetData.State.CLEAN, 0), "planted": counts.get(PlanetData.State.PLANTED, 0),
		"growing": counts.get(PlanetData.State.GROWING, 0), "restored": counts.get(PlanetData.State.RESTORED, 0),
		"cities": planet.cities.size(), "hubs": int(hub_count.call()) if hub_count.is_valid() else planet.hubs.size()}
	for k: String in vals:
		((_rows.get_node(k) as HBoxContainer).get_node("Value") as Label).text = _num(int(vals[k]))
	_big.text = tr("%s HEXES CLEAN") % _num(cleaned)
	var age: float = float(GameState.stats.get("time_played", 0.0)) - _snapshot_time
	_age.text = tr("Map made %s ago%s") % [_fmt_age(age), tr("   ·   OUTDATED") if age > 600.0 else ""]
	_resurvey.text = tr("New map      %s") % Currencies.local_amount(survey_cost().to_float())  # [planets-money]
	if _system_btn:  # [home]
		_system_btn.visible = open_system.is_valid() and Homeward.system_open()  # [pace2] partial progress opens the system
	_ark.text = Bloom.globe_line()
	_ark.visible = _ark.text != ""


## At a tool limit, clearing the neighbourhood and restoring the planet
## become different achievements. The live totals include optional yards.
func _restoration_note(pr: Dictionary) -> String:
	var k := Homeward.current_planet()
	if k < 0 or int(pr.n) <= 0 or OnePlanet.on():
		return ""
	var cap := Homeward.cap_for(k)
	var earned := Homeward.stored_pct(k)
	if cap >= 1.0 or earned >= 1.0 or maxf(float(pr.frac), earned) < cap - Homeward.SHARE_EPS:
		return ""
	var goal := StoryArc.verdance_trip_hint(float(pr.frac)) if k == 0 else StoryArc.tool_goal(Homeward.blocking_tech(k))
	if goal.is_empty():
		return ""
	# Older saves can have more restoration than the present limit.
	var credit := floori(maxf(cap, earned) * 100.0 + 1e-8)
	var label := tr("Land %d%% clean  ·  %s %d%% restored") % [int(pr.pct), Homeward.planet_name(k), credit]
	return label + "\n" + goal


## On the first job after a tool unlocks, show what it opened at home.
## The named flight and any later limit still have priority.
func _survey_tool() -> String:
	var k := Homeward.current_planet()
	if k != 0:
		return StoryArc.local_tool_goal(k)
	var job: Dictionary = GameState.flags.get("verdance_return_job", {})
	var id := str(job.get("id", ""))
	if id.is_empty() or id in GameState.flags.get("goals_done", []) or Homeward.techs().is_empty():
		return ""
	return StoryArc.verdance_return_hint()


## Keep the local rows in whole percentages. The planet uses the same precision as the HUD.
func _refresh_progress() -> void:
	# The first visit can be long before WREN names the next yard.
	var by_base: Array = left_fn.call() if left_fn.is_valid() else []
	if _glyphs and ((hub_names.is_valid() and _placed_names != hub_names.call()) or _placed_left != by_base):
		_place_glyphs()
	_place_spots()
	var pr := survey_progress()
	var areas: Array = pr["rows"]
	# [v15qa] Play-test: a new player's first look said "0% clean, 1 of 4,955 hexes" after he had
	# cleaned ten. The card leads with the base Lumi is at (home when he is between bases): its
	# name, its own %, its own hexes, numbers that move in the first minutes. The planet's
	# total and the bases done stay, small, under it.
	var here: Dictionary = pr["local"]
	var planet_name: String = tr(str(Economy.planet.get("name", "Verdance")))
	var planet_pct := HUD.fmt_small_pct(float(pr["frac"]) * 100.0)
	var left := int(pr["n"]) - int(pr["ok"])
	_world_row.visible = not here.is_empty()  # else the big number is already the planet's
	_world_line.visible = _world_row.visible
	_world_left.visible = true
	_world_name.text = planet_name
	_world_pct.text = tr("%s%% clean") % planet_pct
	_world_left.text = tr_n("%s hex left", "%s hexes left", left) % _num(left)
	_world_left.tooltip_text = tr("%s of %s hexes around the bases") % [_num(int(pr["ok"])), _num(int(pr["n"]))]
	_world_left.mouse_filter = Control.MOUSE_FILTER_PASS
	if not here.is_empty():
		var bank := {}
		if here.get("kind", "") == "home" and sphere_grid and patch_cell_provider.is_valid():
			bank = Bellford.progress_at(sphere_grid, int(patch_cell_provider.call()))
		var local := here if bank.is_empty() else bank
		var hn: int = int(local.get("n", 0))
		var hok: int = int(local.get("ok", 0))
		_pct.text = tr("%s%% clean") % _area_pct(local)
		_pct_sub.text = tr("%s of %s hexes") % [_num(hok), _num(hn)]
		_bar.value = 100.0 * hok / maxf(hn, 1.0)
		if _card_title:
			_card_title.text = str(here.get("name", ""))
			_card_glyph.texture = MapGlyphs.texture(state_glyph(area_state(here)))
			_card_sub.text = str(bank.name) if not bank.is_empty() else tr("This base")
		# The route stays below the headline, even when a side town is selected.
		_areas_lbl.text = ""
	else:
		_pct.text = tr("%s%% clean") % planet_pct
		_pct_sub.text = tr("%s of %s hexes around the bases") % [_num(int(pr["ok"])), _num(int(pr["n"]))]
		_bar.value = float(pr["frac"]) * 100.0
		if _card_title:
			_card_title.text = planet_name
			_card_glyph.texture = MapGlyphs.texture("sprout")
			_card_sub.text = tr("Base areas")
		_areas_lbl.text = tr("%d of %d bases clean") % [int(pr["done"]), int(pr["total"])]
	var full := _bar.value >= 100.0
	if full != _bar_full:
		_bar_full = full
		_meter(_bar, UITheme.GREEN if full else UITheme.ICE)
	var note := _restoration_note(pr)
	if not str(pr.destination).is_empty():
		_areas_lbl.text = (_areas_lbl.text + "  →  " + str(pr.destination)).strip_edges()
	elif not note.is_empty():
		_areas_lbl.text = note
	else:
		var tool := _survey_tool()
		if not tool.is_empty():
			_areas_lbl.text = (_areas_lbl.text + "\n" + tool).strip_edges()
		else:
			var signal_text := SignalTower.signal_label()
			if not signal_text.is_empty():
				_areas_lbl.text += ("   ·   " if _areas_lbl.text != "" else "") + signal_text
	_areas_lbl.visible = _areas_lbl.text != ""
	_area_rows.visible = true
	_legend.visible = true
	_legend_line.visible = true
	_rows.visible = false
	_age.visible = false
	_resurvey.visible = false
	_big.text = tr("%s   %d%% CLEAN") % [tr(str(Economy.planet.get("name", "Verdance"))).to_upper(), int(pr["pct"])]
	if _system_btn:
		_system_btn.visible = open_system.is_valid() and Homeward.system_open()
	_ark.text = Bloom.globe_line() if PlanetCfg.current_or("verdance") == "verdance" else ""
	_ark.visible = _ark.text != ""
	var small := _root.size.y < 640.0
	var sig: String = TranslationServer.get_locale() + str(small)
	for a: Dictionary in areas:
		sig += "|%s:%s:%s:%s:%s" % [str(a.get("name", "")), _area_pct(a), str(a.get("kind", "")), str(a.get("here", false)), str(_area_done(a))]
	for a: Dictionary in pr["side_areas"] + [here]:  # a side town has no row, only its picture on the globe: that stayed as first drawn
		sig += "|%s:%s" % [str(a.get("name", "")), area_state(a)]
	if sig == _area_sig:
		return
	_area_sig = sig
	for c: Node in _area_rows.get_children():
		_area_rows.remove_child(c)
		c.queue_free()
	_shown_bases = areas.size()
	var hidden := 0
	for a: Dictionary in areas:
		if str(a.get("kind", "locked")) == "locked":
			hidden += 1
		else:
			_area_rows.add_child(_area_row(a, small))
	if hidden > 0:
		_area_rows.add_child(_hidden_row(hidden))
	if _marks:  # the globe shows the same states
		_place_glyphs()


## [last-tenth] Near the end of a planet the odd dirty tile is a few pixels on the globe, in the same
## brown as the land outside the bases. Each base's name says how many hexes it has left, and a bright
## dot sits on every patch (FreePlay.last_spots), to zoom in on.
var spots_fn: Callable = Callable()  # -> [{"dir": unit vector, "n": hexes}]
var left_fn: Callable = Callable()  # -> hexes left by site, in hub_dirs' order ([] before the last tenth)
var _spots: Array = []
var _spot_marks: Node3D = null
var _placed_left: Array = []
const SPOT_PX: float = 0.00135


func _place_spots() -> void:
	var now: Array = spots_fn.call() if spots_fn.is_valid() and progress_mode() else []
	if now == _spots and (_spot_marks != null or now.is_empty()):
		return
	_spots = now.duplicate()
	if _spot_marks:
		_spot_marks.queue_free()
		_spot_marks = null
	if now.is_empty() or _pivot == null:
		return
	_spot_marks = Node3D.new()
	_spot_marks.name = "LastSpots"
	_pivot.add_child(_spot_marks)
	for s: Dictionary in now:
		var g: Sprite3D = MapGlyphs.sprite("spot", SPOT_PX, false)
		g.offset = Vector2.ZERO
		g.render_priority = 4  # over the base's own glyph
		g.position = (s["dir"] as Vector3) * 1.006
		_spot_marks.add_child(g)


## [v15qa] The area the card leads with: where Lumi is, else home; {} if neither has ground.
static func here_area(areas: Array) -> Dictionary:
	var home: Dictionary = {}
	for a: Dictionary in areas:
		if int(a.get("n", 0)) <= 0 or str(a.get("kind", "")) == "locked":
			if a.get("here", false):
				return {}
			continue
		if bool(a.get("here", false)):
			return a
		if str(a.get("kind", "")) == "home":
			home = a
	return home


## [v10ui] What the progress card shows, as text (walks and tests): {pct (the planet's), done, total,
## big (the card's big number: this base's), here_pct, planet (the small planet line), rows:
## [{name, pct, kind, done, here}]}.
func read_progress() -> Dictionary:
	var pr := survey_progress()
	var rows: Array = []
	for a: Dictionary in pr["rows"]:
		var p: int = whole_pct(int(a.get("ok", 0)), int(a.get("n", 0)))
		rows.append({"name": str(a.get("name", "")), "pct": p, "kind": str(a.get("kind", "")), "done": _area_done(a), "here": bool(a.get("here", false))})
	var ha: Dictionary = pr["local"]
	return {"pct": int(pr["pct"]), "done": int(pr["done"]), "total": int(pr["total"]), "big": _pct.text,
		"here_pct": whole_pct(int(ha.get("ok", 0)), int(ha.get("n", 0))) if not ha.is_empty() else int(pr["pct"]), "here": str(ha.get("name", "")), "planet": "%s %s\n%s" % [_world_name.text, _world_pct.text, _areas_lbl.text], "left": _world_left.text, "title": _card_title.text if _card_title else "", "sub": _pct_sub.text, "ok": int(pr["ok"]), "n": int(pr["n"]), "areas": _areas_lbl.text, "rows": rows, "shown_rows": _shown_bases}


## A base's state, on the globe, in its row and in the key: the same four pictures.
static func area_state(a: Dictionary) -> String:
	if str(a.get("kind", "locked")) == "locked":
		return "locked"
	if _area_done(a):
		return "restored"
	return "progress" if int(a.get("ok", 0)) > 0 else "dirty"


static func state_glyph(state: String) -> String:
	return "sprout" if state == "restored" else state


static func _glyph_rect(kind: String, px: float) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = LumiMark.face() if kind == "lumi" else MapGlyphs.texture(kind)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(px, px)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


## The state of the base with this name on the map ("" = not found yet, so locked).
func _named_state(label: String) -> String:
	if label == "":
		return "locked"
	var survey: Dictionary = survey_fn.call() if survey_fn.is_valid() else {}
	var areas: Array = (areas_fn.call() if areas_fn.is_valid() else []) + survey.get("side_areas", []) + [survey.get("local", {})]
	for a: Dictionary in areas:
		if str(a.get("name", "")) == label:
			return area_state(a)
	return "dirty"


static func _area_pct(a: Dictionary) -> String:
	return HUD.fmt_area_pct(float(a.get("ok", 0)) / maxf(1.0, float(a.get("n", 0))))


## The bases Lumi has not found: a lock for each and one line, not a row of "Locked" each.
func _hidden_row(n: int) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	var locks := HBoxContainer.new()
	locks.add_theme_constant_override("separation", 0)
	for i: int in n:
		locks.add_child(_glyph_rect("locked", 16.0))
	hb.add_child(locks)
	var l := UITheme.label(tr_n("%d more base to find", "%d more bases to find", n) % n, 14, UITheme.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	return hb


func _area_row(a: Dictionary, small: bool = false) -> Control:
	var done := _area_done(a)
	var here := bool(a.get("here", false))
	var col: Color = UITheme.GREEN if done else CREAM
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.add_child(_glyph_rect("lumi" if here else state_glyph(area_state(a)), 20.0))
	var nm := UITheme.label(str(a.get("name", "")), 14 if small else 16, col)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(96, 0)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(nm)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(56, 6)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.value = 100.0 * float(a.get("ok", 0)) / maxf(1.0, float(a.get("n", 0)))
	_meter(bar, UITheme.GREEN if done else UITheme.ICE)
	hb.add_child(bar)
	var pl := UITheme.label("%s%%" % _area_pct(a), 14, col)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pl.custom_minimum_size = Vector2(40, 0)
	hb.add_child(pl)
	return hb


## [v5text] The card's big number: [text, what it means, fraction 0..1]. On the round game it is
## the HUD's planet % (same value, same digits); the flat survey keeps its whole-planet count.
func headline(cleaned: int, land: int) -> Array:
	if planet_fraction_fn.is_valid():
		var f: float = clampf(float(planet_fraction_fn.call()), 0.0, 1.0)
		return ["%s %%" % HUD.fmt_small_pct(100.0 * f), tr("of the ground around your bases is clean"), f]
	var frac: float = float(cleaned) / maxf(land, 1)
	return ["%.3f %%" % (100.0 * frac), tr("of the planet is clean  ·  %s of %s land hexes") % [_num(cleaned), _num(land)], frac]


static func _num(n: int) -> String:
	var s: String = str(n)
	# A comma is a decimal point in most of the other languages.
	var sep: String = "," if TranslationServer.get_locale().begins_with("en") else "\u00a0"
	var out: String = ""
	while s.length() > 3:
		out = sep + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func _fmt_age(s: float) -> String:
	if s < 60.0:
		return "%d s" % int(s)
	if s < 3600.0:
		return tr("%d min") % int(s / 60.0)
	return "%.1f h" % (s / 3600.0)


func _build_mesh() -> void:
	if shell and _shell_snap:  # [orbE] the big hexes of the far shell, coloured from the snapshot
		if _survey_globe == null:
			_survey_globe = SurveyGlobe.new(shell.coarse)
		_globe.mesh = _survey_globe.mesh(_shell_snap)
		if _holo_mat == null:
			_holo_mat = _hologram_material()
		_globe.mesh.surface_set_material(0, _holo_mat)
		if _grid_lines == null:
			_grid_lines = MeshInstance3D.new()
			_grid_lines.mesh = _lat_long_mesh()
			_pivot.add_child(_grid_lines)
		return
	var g: GeoSphere = planet.grid
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	for i: int in g.cell_count():
		var st: int = _snapshot[i]
		var col: Color = UITheme.globe_state_color(st, COLORS.get(st, Color.WHITE))
		if planet.city[i] >= 0 and st != PlanetData.State.WATER:
			col = col.lerp(Color(1.0, 0.85, 0.6), 0.3)
		if st == PlanetData.State.JUNK:
			col = col.darkened(0.25 * planet.junk[i])
			col.a = 1.0 - clampf(planet.junk[i], 0.0, 1.0)  # not drawn: the hologram's hatch reads it
		col = col.srgb_to_linear()
		var c: Vector3 = g.centers[i] * (1.0 + (0.004 if st != PlanetData.State.WATER else -0.002))
		var corners: PackedVector3Array = g.corners(i)
		for k: int in corners.size():
			var a: Vector3 = corners[k] * (1.0 + (0.004 if st != PlanetData.State.WATER else -0.002))
			var b: Vector3 = corners[(k + 1) % corners.size()] * (1.0 + (0.004 if st != PlanetData.State.WATER else -0.002))
			# Slightly shrink toward the center so cell edges read as a grid.
			verts.append(c)
			verts.append(c.lerp(b, 0.9))
			verts.append(c.lerp(a, 0.9))
			cols.append(col)
			cols.append(col.darkened(0.25))
			cols.append(col.darkened(0.25))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _holo_mat == null:
		_holo_mat = _hologram_material()
	m.surface_set_material(0, _holo_mat)
	_globe.mesh = m
	if _grid_lines == null:
		_grid_lines = MeshInstance3D.new()
		_grid_lines.mesh = _lat_long_mesh()
		_pivot.add_child(_grid_lines)


## The shader reads vertex colours as light, so callers hand them over linear: sRGB values drawn as
## they were came out pale, and land, water and clean ground ran together. A thinner rim and a more
## solid globe keep the edge and the bright world behind from washing it out again.
static func _hologram_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/hologram.gdshader")
	m.set_shader_parameter("alpha", 0.97)
	m.set_shader_parameter("rim_color", Color(0.3, 0.6, 0.55))
	return m


## Thin latitude/longitude lines just above the surface, like a holo projection grid.
func _lat_long_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var r: float = 1.012
	for lat_i: int in range(-60, 90, 30):  # [v2map] a light hand: every 30 degrees
		var lat: float = deg_to_rad(float(lat_i))
		for k: int in 96:
			var a0: float = TAU * k / 96.0
			var a1: float = TAU * (k + 1) / 96.0
			v.append(Vector3(cos(lat) * cos(a0), sin(lat), cos(lat) * sin(a0)) * r)
			v.append(Vector3(cos(lat) * cos(a1), sin(lat), cos(lat) * sin(a1)) * r)
	for lon_i: int in range(0, 360, 30):
		var lon: float = deg_to_rad(float(lon_i))
		for k: int in 48:
			var b0: float = -PI * 0.5 + PI * k / 48.0
			var b1: float = -PI * 0.5 + PI * (k + 1) / 48.0
			v.append(Vector3(cos(b0) * cos(lon), sin(b0), cos(b0) * sin(lon)) * r)
			v.append(Vector3(cos(b1) * cos(lon), sin(b1), cos(b1) * sin(lon)) * r)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(GLOBE_TINT.r, GLOBE_TINT.g, GLOBE_TINT.b, 1.0) * 0.3
	mat.disable_fog = true  # [v2map] glitch pass: the world fog greyed the hologram in hand-held mode
	mat.render_priority = 1  # after the globe (same centre: sorting flipped lines over / under it)
	m.surface_set_material(0, mat)
	return m


## The look stick on the map follows the look speed and both inverts. (Taking hold of the globe with
## the mouse does not: it goes with the hand.)
static func stick_turn(push: Vector2) -> Vector2:
	return push * SphereInput.look_signs() * Settings.stick_sensitivity


func _process(delta: float) -> void:
	if not is_open:
		if _survey_globe == null and shell and progress_mode():  # ready before the map is first opened
			_survey_globe = SurveyGlobe.new(shell.coarse)
			_survey_globe.prepare(SphereMapMesh.snapshot(shell))
		return
	var free: bool = not _flight_locked and _fly_t < 0.0
	if _drag and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):  # let go outside the window
		_end_drag()
	# [deck] Right stick spins and tilts the globe; the shoulders zoom (held, not per event).
	var look: Vector2 = stick_turn(Input.get_vector("look_left", "look_right", "look_up", "look_down"))
	if look == Vector2.ZERO and not Settings.last_input_pad:  # [v10ui] keyboard: the move keys turn it
		look = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var here: bool = not InputGuard.behind()  # a controller goes on sending behind another window
	if look != Vector2.ZERO and free and here:
		var near: float = clampf(glyph_scale(_zoom, _handheld), 0.08, 1.0)  # close by, the same push covers the same share of the screen
		_yaw += look.x * delta * 2.2 * near
		_pitch = clampf(_pitch + look.y * delta * 1.6 * near, -PITCH_MAX, PITCH_MAX)
		_spin = Vector2.ZERO
		_homing = false
		_turned()
	if here and _pad_held("zoom_in"):
		_zoom_by(1.0 - delta * 1.2)
	elif here and _pad_held("zoom_out"):
		_zoom_by(1.0 + delta * 1.2)
	if _drag:  # [v10ui] what the hand is doing now is the speed the globe keeps when let go
		_drag_still += delta
		_spin = _spin.lerp(_drag_step / maxf(delta, 0.001), 0.5).limit_length(SPIN_MAX)
		_drag_step = Vector2.ZERO
	elif _homing:
		var k: float = clampf(delta * 7.0, 0.0, 1.0)
		_yaw = lerp_angle(_yaw, _home_yaw, k)
		_pitch = lerpf(_pitch, _home_pitch, k)
		if absf(angle_difference(_yaw, _home_yaw)) < 0.002 and absf(_pitch - _home_pitch) < 0.002:
			_yaw = _home_yaw
			_pitch = _home_pitch
			_homing = false
	elif _spin != Vector2.ZERO and free:
		_yaw += _spin.x * delta
		_pitch = clampf(_pitch + _spin.y * delta, -PITCH_MAX, PITCH_MAX)
		_spin *= exp(-delta * SPIN_FADE)
		if _spin.length() < 0.02:
			_spin = Vector2.ZERO
	_zoom = lerpf(_zoom, _zoom_to, clampf(delta * 12.0, 0.0, 1.0))
	if absf(_zoom - _zoom_to) < 0.002:
		_zoom = _zoom_to
	_pivot.basis = turn_basis(_yaw, _pitch)
	_cam.position = Vector3(0, 0, _zoom)
	_cam.look_at(Vector3.ZERO)
	if progress_mode() and _fly_t < 0.0 and _root.size.y > 0.0:  # full screen: the globe stands in the space beside the card, under the plate
		_cam.position.z = _zoom * FULL_BACK
		var unit: float = _cam.position.z * tan(deg_to_rad(_cam.fov) * 0.5) / (_root.size.y * 0.5)
		_cam.h_offset = -(_left_card.position.x + _left_card.size.x * _left_card.scale.x) * 0.5 * unit
		_cam.v_offset = 28.0 * unit
	else:
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0
	if _handheld:
		_place_handheld(delta)
	if Subtitles.current and progress_mode():  # [v15qa] WREN's line waits while the map is up (it lay over the map)
		Subtitles.current.hush(0.4)
	if _fly_t >= 0.0:
		_fly_t += delta / _fly_dur
		var t: float = clampf(_fly_t, 0.0, 1.0)
		var dir: Vector3 = _fly_from.slerp(_fly_to, t).normalized()
		_marker.position = dir * (1.02 + sin(t * PI) * 0.25)
		_yaw = lerp_angle(_yaw, -atan2(dir.x, dir.z), delta * 3.0)
		_pitch = lerpf(_pitch, asin(clampf(dir.y, -1.0, 1.0)), delta * 3.0)
		_pivot.basis = turn_basis(_yaw, _pitch)
		if _fly_t >= 1.0:
			_fly_t = -1.0
		return
	var pc: int = patch_cell_provider.call()
	if pc >= 0:
		_marker.position = (sphere_grid.centers[pc] if sphere_grid else planet.grid.centers[pc]) * 1.02  # [orbE]
		if sphere_grid:  # [orbE] "you are here": a gold pin standing on Lumi's big hex
			_here_pin(sphere_grid.centers[pc])
	if Engine.get_process_frames() % 30 == 0:
		if progress_mode() and cells and _snapshot != cells.state:  # [v10ui] live: the globe follows the cleaning
			survey()
		_refresh_text()


## [v10ui] The globe's turn for a view: spun about its own axis (yaw), then tipped toward the
## viewer (pitch). The point that focus_on() asks for faces the viewer exactly, and an up-down drag
## always tips the globe toward the screen. (It was Euler(pitch, yaw): tipped first, then spun, so
## away from the zero meridian the view missed Lumi and an up-down drag rolled the globe sideways.)
static func turn_basis(yaw: float, pitch: float) -> Basis:
	return Basis(Vector3.RIGHT, pitch) * Basis(Vector3.UP, yaw)


## The yaw and pitch that bring the unit direction `c` (globe space) to face the viewer.
static func view_of(c: Vector3) -> Vector2:
	return Vector2(-atan2(c.x, c.z), clampf(asin(clampf(c.y, -1.0, 1.0)), -PITCH_MAX, PITCH_MAX))


## How far the globe turns per pixel of drag so the ground under the cursor keeps up with it:
## r = the globe's radius and d = the camera's distance from its middle (same units), fov in
## degrees (vertical), screen_h in the pixels the mouse is measured in.
static func turn_per_px(r: float, d: float, fov: float, screen_h: float) -> float:
	return clampf(maxf(d - r, 0.05) * tan(deg_to_rad(fov) * 0.5) / (maxf(r, 0.001) * maxf(screen_h, 1.0) * 0.5), 0.0001, 0.03)


func _turn_per_px() -> float:
	var h: float = _root.size.y
	if _handheld and _world_cam and _anchor:
		return turn_per_px(_anchor.scale.x, _world_cam.global_position.distance_to(_anchor.global_position), _world_cam.fov, h)
	return turn_per_px(1.0, _cam.position.z if _cam.position.z > 0.0 else _zoom, _cam.fov, h)


## Whether the point (in the root's own coordinates) is on a card, a button or the top plate.
func _on_ui(at: Vector2) -> bool:
	for c: Control in [_left_card, _rocket_card, _top_plate]:
		if c and c.is_visible_in_tree() and c.get_global_rect().has_point(_root.get_global_transform() * at):
			return true
	return false


## Mouse and trackpad on the globe. Presses on the cards never get here (they stop the mouse).
func _on_root_input(event: InputEvent) -> void:
	if not is_open:
		return
	var free: bool = not _flight_locked and _fly_t < 0.0
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and free and not _on_ui(mb.position):
				if mb.double_click:
					find_lumi()
				else:
					_drag = true
					_homing = false
					_spin = Vector2.ZERO
					_drag_step = Vector2.ZERO
					_drag_still = 0.0
			elif not mb.pressed:
				_end_drag()
			_root.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_by(pow(0.9, _wheel_step(mb)))
			_root.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_by(pow(1.1, _wheel_step(mb)))
			_root.accept_event()
	elif event is InputEventMouseMotion and _drag:
		var mm: InputEventMouseMotion = event
		var k: float = _turn_per_px()
		# Near a pole a spin about the axis moves the ground in front less: turn more to keep up.
		var d := Vector2(mm.relative.x * k / maxf(cos(_pitch), 0.35), mm.relative.y * k)
		var p0: float = _pitch
		_yaw += d.x
		_pitch = clampf(_pitch + d.y, -PITCH_MAX, PITCH_MAX)
		_drag_step += Vector2(d.x, _pitch - p0)
		_drag_still = 0.0
		if mm.relative.length() > 0.5:
			_turned()
		_root.accept_event()
	elif event is InputEventPanGesture:  # two fingers on a MacBook trackpad
		if not _gesture_twice(event, (event as InputEventPanGesture).delta):
			_zoom_by(exp(clampf((event as InputEventPanGesture).delta.y, -4.0, 4.0) * 0.08))
		_root.accept_event()
	elif event is InputEventMagnifyGesture:  # pinch
		if not _gesture_twice(event, Vector2((event as InputEventMagnifyGesture).factor, 0.0)):
			_zoom_by(1.0 / clampf((event as InputEventMagnifyGesture).factor, 0.5, 2.0))
		_root.accept_event()


## The engine hands every trackpad gesture to the window twice (seen here: two copies of one pinch
## in the same frame, each unhandled). The second copy of a pair is not counted.
var _gest_sig: Array = []
var _gest_dropped: bool = true


func _gesture_twice(event: InputEvent, amount: Vector2) -> bool:
	var sig: Array = [event.get_class(), amount, (event as InputEventGesture).position, Engine.get_process_frames()]
	var twice: bool = sig == _gest_sig and not _gest_dropped
	_gest_sig = sig
	_gest_dropped = twice
	return twice


## One notch of a wheel is 1; a smooth wheel or a trackpad sends many small steps instead.
static func _wheel_step(mb: InputEventMouseButton) -> float:
	return clampf(mb.factor, 0.05, 3.0) if mb.factor > 0.0 else 1.0


func _zoom_by(f: float) -> void:
	if f < 1.0 and _zoom_to <= ZOOM_MIN + 0.0001 and _zoom < ZOOM_MIN + 0.03:
		_push -= log(f)
		if _push > DIVE_PUSH and _over_lumi():
			_push = 0.0
			dived.emit()
	else:
		_push = 0.0
	_zoom_to = clampf(zoom_step(_zoom_to, f), ZOOM_MIN, ZOOM_MAX)
	_turned()


var _push: float = 0.0  # zooming in asked for at the near end


## The zoom after a step of the wheel, a scroll or a pinch (f under 1: closer). Near the ground a
## share of the whole distance would be most of the height left, so it is a share of the height.
static func zoom_step(zoom: float, f: float) -> float:
	var ground: float = 1.0 / FULL_BACK
	if zoom > ZOOM_NEAR or (f > 1.0 and zoom * f > ZOOM_NEAR):
		return zoom * f
	return ground + (zoom - ground) * pow(f, ZOOM_NEAR / (ZOOM_NEAR - ground))


## Whether the hand-held globe's middle is near where Lumi stands (the game's own map: the one the
## star map opens has the game stopped).
func _over_lumi() -> bool:
	return _handheld and not _flight_locked and absf(angle_difference(_yaw, _home_yaw)) * cos(_pitch) < 0.25 and absf(_pitch - _home_pitch) < 0.25


func _end_drag() -> void:
	if not _drag:
		return
	_drag = false
	if _drag_still > 0.08:  # the hand had stopped before letting go: the globe stays put
		_spin = Vector2.ZERO


## The player has turned or zoomed the globe: the first-time line has done its job.
func _turned() -> void:
	if bool(GameState.flags.get("map_turned", false)):
		return
	GameState.flags["map_turned"] = true
	if _first_hint and _first_hint.visible:
		var tw: Tween = create_tween()
		tw.tween_interval(1.5)
		tw.tween_property(_first_hint, "modulate:a", 0.0, 0.6)
		tw.tween_callback(_hide_first_hint)


func _hide_first_hint() -> void:
	_first_hint.visible = false
	_sync_hint()
	_fit_top()


## The small key line under the title. Each thing is said once (first-play review and the
## play-tester, 8 Dec: the plate said its controls two or three times): while the first-time line
## is up, the small line only says how to close; after it, drag / wheel / close; Find Lumi's key
## stands on its button, not in the line as well.
func _sync_hint() -> void:
	if _hint == null:
		return
	var keys := Settings.binding("zoom_in", false) is InputEventKey or Settings.binding("zoom_out", false) is InputEventKey
	var controls := tr("{@look}  turn the planet     {zoom_out}{zoom_in}  zoom")
	_first_hint.set_template(controls if keys else "[k]" + tr("Drag to turn the planet. Scroll to zoom.") + "[/k][p]" + controls + "[/p]")
	if travel_in_map:
		return
	# Among Juno's tabs his button closes it (on a controller the map has no button of its own).
	var by := "{%s}" % MenuNav.close_key("open_juno" if JunoHub.inset > 0.0 else "open_globe")
	var close_key := tr("%s  close") % by
	if _first_hint.visible:
		_hint.set_template(close_key)
	elif keys:
		_hint.set_template(controls + "     " + close_key)
	else:
		_hint.set_template(tr("[k]Drag to spin   ·   Scroll to zoom   ·   [/k][p]{@look}  spin     {zoom_out}{zoom_in}  zoom     [/p]{open_globe}  close").replace("{open_globe}", by))
	_find_btn.text = "%s   %s" % [tr("Find Lumi"), Settings.glyph("lens_view")] if Settings.last_input_pad else tr("Find Lumi")


## What the small key line says now (the map walk reads it).
func hint_text() -> String:
	return _hint.template if _hint != null else ""


## [v10ui] Back to the view the map opened with: Lumi in the middle, the opening zoom.
func find_lumi() -> void:
	if not is_open or _flight_locked or _fly_t >= 0.0:
		return
	var pc: int = int(patch_cell_provider.call())
	if pc >= 0:
		focus_on(pc, false)
	_homing = true
	_drag = false
	_spin = Vector2.ZERO
	_zoom_to = ZOOM_HOME
	Audio.play("sparkle", 0.5, -12.0)


## What the walk and tests read: where the globe is turned to, and what it is doing.
func view_state() -> Dictionary:
	return {"yaw": _yaw, "pitch": _pitch, "zoom": _zoom, "zoom_to": _zoom_to, "home_yaw": _home_yaw, "home_pitch": _home_pitch,
		"drag": _drag, "spin": _spin, "homing": _homing, "turn": _hand_turn_deg, "hint": _first_hint != null and _first_hint.visible and _first_hint.modulate.a > 0.5}


## The map key shuts the map here, ahead of the buttons: Tab also moves the focus between them.
func _input(event: InputEvent) -> void:
	if is_open and MenuNav.opener(event, "open_globe"):
		close_view()  # (a flight stays)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if Settings.just_pressed(event, "lens_view"):
		find_lumi()
		get_viewport().set_input_as_handled()
	elif Settings.just_pressed(event, "pause") or Settings.just_pressed(event, "ui_cancel"):
		if _flight_locked or _fly_t >= 0.0:
			get_viewport().set_input_as_handled()
			return
		close_view()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and (Settings.just_pressed(event, "zoom_in") or Settings.just_pressed(event, "zoom_out")):
		_zoom_by(0.9 if Settings.just_pressed(event, "zoom_in") else 1.1)
		get_viewport().set_input_as_handled()
	# (Controller spin / zoom: polled in _process.)


## [v15qa] QA V5: opened by a yard machine or in the Shack, the hologram stood inside the machine
## and the camera inside a wall (the walls filled the view). On opening, the globe and the camera
## are turned round Lumi (he turns with them) to the first side where nothing solid stands between
## his head and the globe, between the globe and the camera, or on the camera; where no side is
## free (a narrow room) the freest one is taken and the camera comes in to stand before the wall.
const HAND_TURNS: Array[float] = [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 120.0, -120.0, 150.0, -150.0, 180.0]
const HAND_R: float = 0.46  # the hologram's radius, m ([v15qa] was 0.38: the globe is the subject of the view)
const HAND_UP: float = 1.8  # its middle over Lumi's feet (the antenna's tip stays under it)
const HAND_CAM_MIN: float = 0.55  # the camera never comes closer to the globe's middle than this
const SHADE_R: float = 2.4  # m round the globe that keep their light
const SHADE_A: float = 0.5  # (0.62 was heavy in the art overhaul's darker light)
const NEAR_SOLID: float = 2.4  # from this zoom on the hologram turns solid
const SHADE_COL := Color(0.03, 0.07, 0.08)
var _shade: MeshInstance3D
var _shade_mat: StandardMaterial3D
var _hand_fwd := Vector3.ZERO  # the side the globe floats on (ZERO: in front of Lumi's model)
var _hand_turn_deg: float = 0.0  # what the last opening turned by (walks and logs)


## Where the hologram and its camera stand for a globe floating on the `fwd` side of Lumi.
func _hand_spots(fwd: Vector3, up: Vector3, zoom: float) -> Dictionary:
	var center: Vector3 = holder.global_position + up * HAND_UP + fwd * 0.9 + fwd.cross(up).normalized() * 0.05
	var right: Vector3 = fwd.cross(up).normalized()
	var dist: float = hand_dist(zoom)
	return {"center": center, "right": right, "dist": dist, "cam": center - fwd * dist + right * dist * 0.5 + up * dist * 0.22}


## How far back the hand-held globe's camera stands, m: a straight line to 1.4, and from there down
## to HAND_NEAR at the near end.
const HAND_NEAR: float = 0.5
const HAND_SLANT: float = 1.1376  # the camera's true distance for each metre back (_hand_spots)


static func hand_dist(zoom: float) -> float:
	if zoom >= 1.4:
		return remap(zoom, 1.4, 6.0, 1.0, 2.8)
	return remap(zoom, ZOOM_MIN, 1.4, HAND_NEAR, 1.0)


## Everything solid (ground, buildings, machines, props) in the way of the map's view when the
## globe's middle is at `center` and the camera at `cam`: one line per thing. Empty: a clear view.
func view_blockers(center: Vector3, cam: Vector3) -> PackedStringArray:
	var out := PackedStringArray()
	if holder == null or not holder.is_inside_tree():
		return out
	var space: PhysicsDirectSpaceState3D = holder.get_world_3d().direct_space_state
	if space == null:
		return out
	var up: Vector3 = (holder.call("up") as Vector3) if holder.has_method("up") else Vector3.UP
	var mask: int = PhysLayers.WORLD | PhysLayers.PROP
	var ball := SphereShape3D.new()
	for pair: Array in [["the globe stands in", center, HAND_R + 0.04], ["the camera stands in", cam, 0.14]]:
		ball.radius = float(pair[2])
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = ball
		q.transform = Transform3D(Basis(), pair[1])
		q.collision_mask = mask
		for hit: Dictionary in space.intersect_shape(q, 4):
			out.append("%s %s" % [pair[0], _solid_name(hit.get("collider"))])
	var to_cam: Vector3 = (cam - center).normalized()
	var ax: Vector3 = up.cross(to_cam).normalized()
	var ay: Vector3 = to_cam.cross(ax).normalized()
	var rays: Array = [["Lumi's head and the globe", holder.global_position + up * 1.25, center],
		["the camera and the globe", cam, center]]
	for k: int in 4:  # the globe's rim as the camera sees it
		var rim: Vector3 = center + (ax if k < 2 else ay) * HAND_R * (1.0 if k % 2 == 0 else -1.0)
		rays.append(["the camera and the globe's rim", cam, rim])
	for ray: Array in rays:
		var what: String = _seg_blocker(space, ray[1], ray[2])
		if what != "":
			var line: String = "between %s: %s" % [ray[0], what]
			if not (line in out):
				out.append(line)
	# The globe itself in something that has no collider (a roof, a sign): three lines through it.
	for axis: Vector3 in [ax, ay, to_cam]:
		var inside: String = _mesh_hit(center - axis * HAND_R, center + axis * HAND_R).get("name", "")
		if inside != "" and not (("the globe stands in %s" % inside) in out):
			out.append("the globe stands in %s" % inside)
	return out


## What stands on the line a-b: a collider (asked both ways: a ray that starts inside a solid does
## not hit it) or a mesh that is drawn there without one (the lean-to's roof). "" if nothing.
func _seg_blocker(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> String:
	var mask: int = PhysLayers.WORLD | PhysLayers.PROP
	for flip: int in 2:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(a if flip == 0 else b, b if flip == 0 else a, mask))
		if not hit.is_empty():
			return _solid_name(hit.get("collider"))
	return str(_mesh_hit(a, b).get("name", ""))


## The solid-looking meshes round Lumi, collected when the map opens: [[Mesh, later its TriangleMesh, to-local
## transform, to-world transform, name]]. Colliders do not cover everything that is drawn (the
## lean-to's roof has none, so the camera stood over it and the roof filled the view).
var _view_meshes: Array = []
const VIEW_MESH_REACH: float = 5.0  # m round Lumi's head
const VIEW_MESH_MAX: float = 40.0  # bigger meshes (ground shells, the sky, whole streets) are left to their colliders


func _collect_view_meshes() -> void:
	_view_meshes.clear()
	if world_root == null or holder == null:
		return
	var up: Vector3 = (holder.call("up") as Vector3) if holder.has_method("up") else Vector3.UP
	var head: Vector3 = holder.global_position + up * 1.7
	# The renderer knows what stands near Lumi. Asking every node of the world held the picture
	# for a moment each time the map opened.
	var near := AABB(head, Vector3.ZERO).grow(VIEW_MESH_REACH)
	for id: int in RenderingServer.instances_cull_aabb(near, holder.get_world_3d().scenario):
		var mi := instance_from_id(id) as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree() or not world_root.is_ancestor_of(mi):
			continue
		if mi == _beam or mi == _shade or holder.is_ancestor_of(mi) or _anchor.is_ancestor_of(mi):
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.get_longest_axis_size() > VIEW_MESH_MAX or not ab.grow(VIEW_MESH_REACH).has_point(head) or not _looks_solid(mi):
			continue
		_view_meshes.append([mi.mesh, mi.global_transform.affine_inverse(), mi.global_transform, _solid_name(mi)])


## Not see-through: glass, glows, beams, decals and holograms do not hide the map.
static func _looks_solid(mi: MeshInstance3D) -> bool:
	if mi.transparency > 0.5:
		return false
	var mat: Material = mi.get_active_material(0)
	if mat is BaseMaterial3D:
		var bm: BaseMaterial3D = mat
		return bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		var code: String = (mat as ShaderMaterial).shader.code
		return not (code.contains("blend_add") or code.contains("ALPHA =") or code.contains("ALPHA="))
	return true


## The first collected mesh the line a-b passes through, nearest to a: {name, pos} or {}.
func _mesh_hit(a: Vector3, b: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = INF
	for e: Array in _view_meshes:
		var inv: Transform3D = e[1]
		var from: Vector3 = inv * a
		var to: Vector3 = inv * b
		if e[0] is Mesh:  # its triangles are read back from the graphics card only if the line meets its box
			if (e[0] as Mesh).get_aabb().grow(0.01).intersects_segment(from, to) == null:
				continue
			e[0] = (e[0] as Mesh).generate_triangle_mesh()
		if e[0] == null:
			continue
		var hit: Dictionary = (e[0] as TriangleMesh).intersect_segment(from, to)
		if hit.is_empty():
			continue
		var pos: Vector3 = (e[2] as Transform3D) * (hit["position"] as Vector3)
		var d: float = pos.distance_to(a)
		if d < best_d:
			best_d = d
			best = {"name": e[3], "pos": pos}
	return best


static func _solid_name(c: Variant) -> String:
	if not (c is Node):
		return "?"
	var n: Node = c
	var names: Array[String] = [str(n.name)]
	for k: int in 2:
		n = n.get_parent()
		if n == null:
			break
		names.push_front(str(n.name))
	return "/".join(names)


## What stands in the open map's view right now (the walk's check): [] is a clear view.
func view_blocked_now() -> PackedStringArray:
	if not _handheld or _anchor == null or _world_cam == null:
		return PackedStringArray()
	return view_blockers(_anchor.global_position, _world_cam.global_position)


## Picks the side of Lumi the globe floats on (see HAND_TURNS) and turns Lumi to it.
func _pick_hand_side() -> void:
	_hand_fwd = Vector3.ZERO
	_hand_turn_deg = 0.0
	_view_meshes.clear()
	if holder == null:
		return
	var t0: int = Time.get_ticks_usec()
	_collect_view_meshes()
	if DevHooks.has("walk-map-debug"):
		print("[map] %d meshes round Lumi collected in %.1f ms" % [_view_meshes.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	if DevHooks.get_s("map-fault", "") == "old":
		return
	var model: PatchModel = holder.get("model")
	var up: Vector3 = (holder.call("up") as Vector3) if holder.has_method("up") else Vector3.UP
	var fwd0: Vector3 = -(model.global_basis.z if model else holder.global_basis.z)
	fwd0 = (fwd0 - up * fwd0.dot(up)).normalized()
	var best: float = 0.0
	var best_n: int = 1 << 30
	for deg: float in HAND_TURNS:
		var fwd: Vector3 = fwd0.rotated(up, deg_to_rad(deg))
		var sp: Dictionary = _hand_spots(fwd, up, ZOOM_HOME)
		var n: int = view_blockers(sp["center"], sp["cam"]).size()
		if n > 0:  # with the camera brought in before the wall: is that view free?
			var cam2: Vector3 = _cam_before_wall(sp["center"], sp["cam"])
			var n2: int = view_blockers(sp["center"], cam2).size()
			n = n2 * 10 + 1 if n2 > 0 else 1
		if n < best_n:
			best_n = n
			best = deg
		if n == 0:
			break
	if best == 0.0:
		return
	_hand_turn_deg = best
	_hand_fwd = fwd0.rotated(up, deg_to_rad(best))
	var motor := holder.get("sphere_motor") as SphereMotor
	if motor and holder.get("sphere") != null:
		motor.face(holder, _hand_fwd)  # Lumi faces his map, where he is: placing him anew put him on the ground under a raised floor
		motor.hv = Vector3.ZERO  # coasting on, he turned back to the way he ran, off the map


## The camera's spot pulled in along its line from the globe so that it stands before the first
## solid thing on that line (never closer than HAND_CAM_MIN).
func _cam_before_wall(center: Vector3, cam: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = holder.get_world_3d().direct_space_state if holder and holder.is_inside_tree() else null
	if space == null:
		return cam
	var dir: Vector3 = cam - center
	var len_: float = dir.length()
	dir /= maxf(len_, 0.001)
	var from: Vector3 = center + dir * (HAND_R + 0.05)
	var rq := PhysicsRayQueryParameters3D.create(from, cam + dir * 0.3, PhysLayers.WORLD | PhysLayers.PROP)
	var hit: Dictionary = space.intersect_ray(rq)
	var free: float = INF
	if not hit.is_empty():
		free = (hit["position"] as Vector3).distance_to(center)
	var mh: Dictionary = _mesh_hit(from, cam + dir * 0.3)  # (a roof, a sign: drawn, no collider)
	if not mh.is_empty():
		free = minf(free, (mh["pos"] as Vector3).distance_to(center))
	if free == INF:
		return cam
	return center + dir * clampf(free - 0.3, minf(HAND_CAM_MIN, len_), len_)


func _place_handheld(delta: float) -> void:
	var model: PatchModel = holder.get("model")
	# [orbE] Local up: on a round planet "up" is the radial direction under Lumi.
	var up: Vector3 = (holder.call("up") as Vector3) if holder.has_method("up") else Vector3.UP
	var hand: Vector3 = model.hand_point() if model else holder.global_position + up * 1.0
	var r: float = HAND_R
	var side: Vector3 = (model.global_basis.x if model else holder.global_basis.x).normalized()
	var fwd0: Vector3 = -(model.global_basis.z if model else holder.global_basis.z)
	if _hand_fwd != Vector3.ZERO:  # [v15qa] the side picked on opening
		fwd0 = _hand_fwd
	fwd0 -= up * fwd0.dot(up)
	fwd0 = fwd0.normalized()
	# [v2map] Glitch pass: the globe floats in front of Lumi at eye height and the camera looks over
	# his right shoulder at it. (It used to sit at his hand with the camera in front of him, so his
	# big head covered most of the globe.)
	# [v10ui] Critic 12: Lumi's head still filled the lower middle and the globe took a seventh of the
	# screen. The globe floats higher and a little bigger; the camera stands further to his right.
	# [v10ui] 1.55 -> 1.7: the tip of Lumi's antenna stood in front of the globe's underside.
	# [v15qa] 0.38 m -> 0.46 m, 1.7 -> 1.8 m up, the camera a little closer: the globe is the subject.
	var sp: Dictionary = _hand_spots(fwd0, up, _zoom)
	var center: Vector3 = sp["center"]
	_anchor.global_position = center
	var right: Vector3 = sp["right"]
	var dist: float = sp["dist"]
	var want: Vector3 = sp["cam"]
	if DevHooks.get_s("map-fault", "") != "old":
		want = _cam_before_wall(center, want)  # [v15qa] zoomed out in a narrow place: it stops before the wall
	# [v10ui] The globe's "front" is the side the camera sees (it was the side facing Lumi, a good
	# 28 degrees off), so the map opens with Lumi's glyph in the middle and a drag turns it squarely.
	var to_cam: Vector3 = (want - center).normalized()
	var ax: Vector3 = up.cross(to_cam).normalized()
	_anchor.global_basis = Basis(ax, to_cam.cross(ax).normalized(), to_cam).scaled(_anchor.scale)
	_shade.global_position = center
	if _holo_mat:  # close by the globe fills the screen, and the street behind showed through the ground
		_holo_mat.set_shader_parameter("alpha", lerpf(1.0, 0.97, smoothstep(1.4, NEAR_SOLID, _zoom)))
	# Beam: from the claw to the globe's underside.
	var bottom: Vector3 = center - up * r * 0.8
	var axis: Vector3 = bottom - hand
	var h: float = maxf(axis.length(), 0.01)
	var y: Vector3 = axis / h
	var x: Vector3 = y.cross(fwd0 if absf(y.dot(fwd0)) < 0.95 else side).normalized()
	var z: Vector3 = x.cross(y).normalized()
	_beam.global_transform = Transform3D(Basis(x * r * 0.9, y * h, z * r * 0.9), hand + axis * 0.5)
	_world_cam.global_position = _world_cam.global_position.lerp(want, clampf(delta * 4.0, 0.0, 1.0))
	# Aim a little left of the globe so it sits right of centre, clear of the survey card.
	_world_cam.look_at(center - right * dist * 0.2, up)


## [v10ui] Play-test: with a bale in hand the stack stood where the hologram floats and filled the
## middle of the map. What Lumi carries (the stack and its tray) is put out of sight while the map
## is up, so the map reads the same whatever he holds.
func _show_carried(on: bool) -> void:
	var stack: Node3D = holder.get_node_or_null("Stack") as Node3D if holder else null
	if stack:
		stack.visible = on


var _here_dir := Vector3.ZERO  # where Lumi stands on the globe
var _marks: Control  # Lumi's mark is drawn on the screen, over the globe and under the cards


## [v2map] "You are here". Lucas, 26 Dec: zoomed in, "a robot icon super big was there". It was a
## picture standing on the globe whose size stopped shrinking half way in; now ui/lumi_mark.gd.
func _here_pin(dir: Vector3) -> void:
	if _marks == null:
		_marks = Control.new()
		_marks.name = "YouAreHere"
		_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
		_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_marks.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_marks.draw.connect(_draw_marks)
		_root.add_child(_marks)
		_root.move_child(_marks, _svc.get_index() + 1)
		_marker.visible = false
		_place_glyphs()
	if not _pod_placed and Engine.get_process_frames() % 60 == 0:  # the start site may still be building
		_place_glyphs()
	_here_dir = dir.normalized()
	_declutter(_here_dir)
	_marks.queue_redraw()


func _draw_marks() -> void:
	var cam: Camera3D = _world_cam if _handheld and _world_cam else _cam
	if _here_dir == Vector3.ZERO or cam == null:
		return
	var grow: float = ReadableUI.drawn()
	if _glyphs:
		for g: Node in _glyphs.get_children():
			if g.get_meta(&"dot", 0.0) > 0.01:
				_draw_dot(cam.unproject_position((g as Node3D).global_position), str(g.get_meta(&"state", "")), g.get_meta(&"dot"), grow)
	_draw_names()
	var at3: Vector3 = _pivot.to_global(_here_dir * 1.004)
	if cam.is_position_behind(at3) or not _in_view(at3, cam):
		return
	var spot: Vector2 = cam.unproject_position(at3)
	var toward := Vector2.ZERO
	var motor: Object = holder.get("sphere_motor") as Object if is_instance_valid(holder) else null
	if motor:
		var ahead: Vector3 = (motor.get("fwd") as Vector3).slide(_here_dir).normalized()
		toward = cam.unproject_position(_pivot.to_global((_here_dir + ahead * 0.02).normalized() * 1.004)) - spot
	var near: float = nearness(_zoom)
	if near < 1.0 and not Settings.reduced_motion:  # small as he is out here, a slow ring says where to look
		var t: float = fposmod(Time.get_ticks_msec() / 2600.0, 1.0)
		_marks.draw_arc(spot, (LumiMark.R_FAR + 16.0 * t) * grow, 0.0, TAU, 40, Color(HoloFrame.EDGE, 0.55 * (1.0 - t) * (1.0 - near)), 1.5 * grow, true)
	LumiMark.draw(_marks, spot, toward, 1.0, grow, near)


## Lucas, 26 Dec: "Thise icons even when zoomed out are way to big." With the whole globe in view
## every place is a small point in the colour of its state; its icon comes as the player zooms in,
## its name then too, or when it is pointed at.
const POINT_AT_PX: float = 26.0  # round a place: pointing at it need not be exact
const DOT_R: float = 3.2


## 0 with the globe in view, 1 close by.
static func nearness(zoom: float) -> float:
	return 1.0 - smoothstep(1.5, 2.3, zoom)


## A locked place is already hollow. The pod keeps the solid dot.
static func _point_mark(state: String) -> Texture2D:
	if Settings.show_shapes() and state in ["dirty", "progress", "sprout"]:
		return MapGlyphs.texture("point_" + state)
	return null


## The key names the more visible of the two pictures during the zoom.
func _sync_point_key(near: float) -> void:
	var points := near < 0.5 and Settings.show_shapes()
	if points == _point_key:
		return
	_point_key = points
	for state: String in _state_keys:
		_state_keys[state].texture = _point_mark(state) if points else MapGlyphs.texture(state)


func _draw_dot(at: Vector2, state: String, alpha: float, grow: float) -> void:
	var r: float = DOT_R * grow
	_marks.draw_circle(at, r + 1.5 * grow, Color(0.0, 0.03, 0.05, 0.7 * alpha), true, -1.0, true)
	var mark := _point_mark(state)
	if mark:
		_marks.draw_texture_rect(mark, Rect2(at - Vector2.ONE * r, Vector2.ONE * (2.0 * r)), false, Color(Color.WHITE, alpha))
		return
	match state:
		"locked":
			_marks.draw_arc(at, r - 0.6 * grow, 0.0, TAU, 20, Color(MapGlyphs.LOCKED, 0.9 * alpha), 1.2 * grow, true)
		"sprout":
			_marks.draw_circle(at, r, Color(MapGlyphs.LEAF, alpha), true, -1.0, true)
		"progress":
			_marks.draw_circle(at, r, Color(MapGlyphs.TEAL, alpha), true, -1.0, true)
		"plume":
			_marks.draw_circle(at, r, Color(MapGlyphs.EMBER, alpha), true, -1.0, true)
		_:
			_marks.draw_circle(at, r, Color(MapGlyphs.CREAM, alpha), true, -1.0, true)


## The place the mouse is on, or with a controller the one nearest to the middle of the globe.
func _pointed(cam: Camera3D) -> Sprite3D:
	var grow: float = ReadableUI.drawn()
	var at: Vector2 = _marks.get_local_mouse_position()
	var reach: float = POINT_AT_PX * grow
	if Settings.last_input_pad:
		var middle: Vector3 = _pivot.global_position
		at = cam.unproject_position(middle + (cam.global_position - middle).normalized() * _pivot.global_basis.x.length())
		reach *= 2.0
	elif _drag or _on_ui(at):
		return null
	var best: Sprite3D = null
	for g: Node in _glyphs.get_children():
		var sp := g as Sprite3D
		if sp == _plume or not _in_view(sp.global_position, cam):
			continue
		var d: float = cam.unproject_position(sp.global_position).distance_to(at)
		if d < reach:
			reach = d
			best = sp
	return best


## [v5text] Lumi, the start hub's sprout and the pod's plume all stand on the start hub, and the
## fixed +-26 px nudges left them on top of each other. Now: glyphs keep about the same size on
## screen at any zoom; a glyph steps aside (a whole glyph width, not half) only while it really
## shares its spot with another one; and zoomed far out the plume, the least important of the
## three, is hidden. Priority: Lumi, then hubs, then the pod.
const PLUME_HIDE_ZOOM: float = 1.9
const PLUME_SIDE_PX: float = 66.0
const ICON_K: float = 0.8  # the icons at their largest, close by


## Glyph size factor that keeps a glyph about as big on screen as at the default zoom (3.2). The
## hand-held hologram's camera moves less per zoom step (see _place_handheld) than the full-screen one.
static func glyph_scale(zoom: float, handheld: bool = false) -> float:
	# The size on screen goes with the way from the camera to the ground in front of it. No floor:
	# with one (0.6) the marks grew over the whole globe as the player came closer.
	if handheld:
		return minf((hand_dist(zoom) * HAND_SLANT - HAND_R) / (hand_dist(ZOOM_HOME) * HAND_SLANT - HAND_R), 1.5)
	return minf((zoom * FULL_BACK - 1.0) / (ZOOM_HOME * FULL_BACK - 1.0), 1.3)


## Whether two glyph anchors (unit directions) are close enough to cover each other at this scale.
static func glyphs_touch(a: Vector3, b: Vector3, scale: float) -> bool:
	return a.angle_to(b) < MapGlyphs.SIZE * GLYPH_PX * scale * 0.8


## What stands where Lumi at `lumi`, hubs at `hubs` and the pod at `pod` (Vector3.ZERO for none) share
## a spot: Lumi keeps the place, the hub under him gives way (its name stays), and the pod's plume
## steps aside, or is hidden from further off. Returns {under: the hub under Lumi or -1, plume_px,
## plume_visible}.
static func glyph_layout(lumi: Vector3, hubs: Array, pod: Vector3, zoom: float, handheld: bool = false) -> Dictionary:
	var sc: float = glyph_scale(zoom, handheld)
	var under: int = -1
	var pod_near_hub: bool = false
	for i: int in hubs.size():
		var h: Vector3 = (hubs[i] as Vector3).normalized()
		if under < 0 and lumi != Vector3.ZERO and glyphs_touch(lumi, h, sc):
			under = i
		pod_near_hub = pod_near_hub or (pod != Vector3.ZERO and glyphs_touch(pod, h, sc))
	var crowded: bool = pod_near_hub or (lumi != Vector3.ZERO and pod != Vector3.ZERO and glyphs_touch(lumi, pod, sc))
	return {
		"under": under,
		"plume_px": PLUME_SIDE_PX if crowded else 0.0,
		"plume_visible": pod != Vector3.ZERO and (zoom <= PLUME_HIDE_ZOOM or not crowded),
	}


func _declutter(lumi_dir: Vector3) -> void:
	if _glyphs == null:
		return
	var near: float = nearness(_zoom)
	_sync_point_key(near)
	var sc: float = glyph_scale(_zoom, _handheld) * (1.0 if _handheld else FULL_GLYPH) * ICON_K
	var lay: Dictionary = glyph_layout(lumi_dir, _hub_dirs, _pod_dir, _zoom, _handheld)
	# A billboard reaches into the globe on the side toward the globe's middle, and the depth test cut
	# it away. So glyphs skip the depth test, and the far side is hidden here instead.
	var cam: Camera3D = _world_cam if _handheld and _world_cam else _cam
	var pointed: Sprite3D = _pointed(cam) if cam and _marks else null
	for i: int in _glyphs.get_child_count():
		var sp: Sprite3D = _glyphs.get_child(i) as Sprite3D
		sp.pixel_size = GLYPH_PX * sc
		sp.no_depth_test = true
		var seen: bool = cam == null or _in_view(sp.global_position, cam)
		if sp == _plume:
			sp.offset = Vector2(float(lay["plume_px"]), 34.0 if float(lay["plume_px"]) > 0.0 else 0.0)  # and up, clear of the name
			seen = seen and bool(lay["plume_visible"])
		var icon: bool = seen and i != int(lay["under"])
		# The icon goes, its name may stay: the picture alone turns clear.
		sp.visible = seen
		sp.modulate.a = near if icon else 0.0
		sp.set_meta(&"dot", 1.0 - near if icon else 0.0)
		for l: Node in sp.get_children():
			if l is Label3D:
				l.set_meta(&"wanted", near > 0.35 or sp == pointed)
	_declutter_names(cam, lumi_dir)
	if _spot_marks and is_instance_valid(_spot_marks):  # the dots on the last patches lie on the ground: larger closer by, up to a point
		for g: Node in _spot_marks.get_children():
			(g as Sprite3D).pixel_size = SPOT_PX * clampf(sqrt(glyph_scale(_zoom, _handheld)), 0.0, 1.0)


## [v15qa] Play-test: "Landing Yard" and "Garden Row" lay over each other. Names are placed in the
## order of their base's distance from Lumi; a name whose box on screen would touch one already
## placed is not drawn (its mark stays; turning or zooming the globe brings it out). They are drawn on
## the screen (_draw_names): a name standing on the globe was cut from a larger picture of itself.
func _declutter_names(cam: Camera3D, lumi_dir: Vector3) -> void:
	_names.clear()
	if _glyphs == null or cam == null:
		return
	var order: Array = []
	for g: Node in _glyphs.get_children():
		var sp: Sprite3D = g as Sprite3D
		for l: Node in sp.get_children():
			if l is Label3D and sp.visible and l.get_meta(&"wanted", true):
				order.append([(sp.position.normalized() - lumi_dir).length() if lumi_dir != Vector3.ZERO else 0.0, sp, l])
	order.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for e: Array in order:
		var box: Rect2 = name_box(cam.unproject_position((e[1] as Sprite3D).global_position), (e[2] as Label3D).text)
		var free: bool = true
		for n: Dictionary in _names:
			if (n["box"] as Rect2).intersects(box):
				free = false
		if free:
			_names.append({"box": box, "text": (e[2] as Label3D).text})


const NAME_PX: int = 14
var _names: Array[Dictionary] = []  # what is written now: {box, text}


## The screen box of a base's name, under its mark.
static func name_box(at: Vector2, text: String) -> Rect2:
	var fs: int = roundi(NAME_PX * ReadableUI.drawn())
	var size: Vector2 = UITheme.face("semibold").get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	return Rect2(at + Vector2(-size.x * 0.5, 15.0 * ReadableUI.drawn()), size).grow(3.0)


func _draw_names() -> void:
	var fs: int = roundi(NAME_PX * ReadableUI.drawn())
	var font: Font = UITheme.face("semibold")
	for n: Dictionary in _names:
		var box: Rect2 = (n["box"] as Rect2).grow(-3.0)
		var at: Vector2 = (box.position + Vector2(0, font.get_ascent(fs))).round()
		_marks.draw_multiline_string_outline(font, at, n["text"], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, fs, -1, 5, Color(0.02, 0.05, 0.06, 0.9))
		_marks.draw_multiline_string(font, at, n["text"], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, fs, -1, Color(1.0, 0.97, 0.88))


## Whether a glyph anchored at `from_centre` (from the globe's middle) is on the side the camera sees.
## `rim`: the globe's radius over the camera's distance from its middle; close by, the edge of what
## can be seen comes nearer.
static func faces_camera(from_centre: Vector3, to_cam: Vector3, rim: float = 0.0) -> bool:
	return to_cam == Vector3.ZERO or from_centre.normalized().dot(to_cam) > maxf(0.15, rim)


func _in_view(at: Vector3, cam: Camera3D) -> bool:
	var centre: Vector3 = _pivot.global_position
	var off: Vector3 = cam.global_position - centre
	return faces_camera(at - centre, off.normalized(), _pivot.global_basis.x.length() / maxf(off.length(), 0.001))


## Glyph size on a unit globe (texture px -> units): about 0.2 tall, readable hand-held.
const GLYPH_PX: float = 0.0032  # (0.0045 until 26 Dec: each mark was a tenth of the screen high)
## [v2map] Directions (from the planet centre) of the hub sites and the crashed pod (set by
## planet/orbit_layers.gd); drawn as sprout and smoke-plume glyphs.
var hub_dirs: Callable = Callable()
## [v6hubs] Optional names for those hubs, same order ("" = no label): the hubs the rocket lists.
var hub_names: Callable = Callable()
var _placed_names: Array = []
var pod_dir: Callable = Callable()
## [v5text] The planet % the HUD shows (SiteManager.planet_fraction: the clean share of the ground
## around the built hubs). When set, the survey card shows this same number, live, instead of its
## own whole-planet count, so "VERDANCE 0.26%" on the HUD and the map agree.
var planet_fraction_fn: Callable = Callable()
var _glyphs: Node3D
var _pod_placed: bool = false
var _plume: Sprite3D  # [v5text]
var _hub_dirs: Array = []
var _pod_dir: Vector3 = Vector3.ZERO


func _place_glyphs() -> void:
	if _glyphs:
		_glyphs.visible = false
		_glyphs.queue_free()
	_glyphs = Node3D.new()
	_glyphs.name = "Glyphs"
	_pivot.add_child(_glyphs)
	_plume = null
	_hub_dirs = []
	_pod_dir = Vector3.ZERO
	if hub_dirs.is_valid():
		_hub_dirs = hub_dirs.call()
		_placed_names = hub_names.call() if hub_names.is_valid() else []
		_placed_left = left_fn.call() if left_fn.is_valid() else []
		for hi: int in _hub_dirs.size():
			var d: Vector3 = _hub_dirs[hi]
			var label := str(_placed_names[hi]) if hi < _placed_names.size() else ""
			var g: Sprite3D = MapGlyphs.sprite(state_glyph(_named_state(label)) if areas_fn.is_valid() else "sprout", GLYPH_PX)
			g.position = d.normalized() * 1.006
			g.offset = Vector2.ZERO
			g.set_meta(&"state", state_glyph(_named_state(label)) if areas_fn.is_valid() else "sprout")
			_glyphs.add_child(g)
			if hi < _placed_names.size() and str(_placed_names[hi]) != "":  # [v6hubs] the hub's name under its sprout
				var l := Label3D.new()  # holds the name; _draw_names() writes it
				l.visible = false
				l.text = str(_placed_names[hi])
				var left := int(_placed_left[hi]) if hi < _placed_left.size() else 0
				if left > 0:
					l.text += "\n" + tr_n("%s hex left", "%s hexes left", left) % _num(left)
				g.add_child(l)
	if pod_dir.is_valid():
		var pd: Vector3 = pod_dir.call()
		if pd != Vector3.ZERO:
			var g: Sprite3D = MapGlyphs.sprite("plume", GLYPH_PX)
			_pod_placed = true
			_pod_dir = pd.normalized()
			_plume = g
			g.position = _pod_dir * 1.006
			g.offset = Vector2.ZERO
			g.set_meta(&"state", "plume")
			_glyphs.add_child(g)


func focus_on(cell: int, at_once: bool = true) -> void:
	var c: Vector3 = sphere_grid.centers[cell] if sphere_grid else planet.grid.centers[cell]  # [orbE]
	var v: Vector2 = view_of(c.normalized())
	_home_yaw = v.x
	_home_pitch = v.y
	if at_once:
		_yaw = v.x
		_pitch = v.y
		_spin = Vector2.ZERO
		_homing = false


## Legend / bar colour for a cell state (colour-blind palette aware).
## The map has its own colour-blind palette: its legend and its globe take it as soon as it is picked.
func _follow_palette() -> void:
	_sync_point_key(nearness(_zoom))
	if _blind == UITheme.colorblind():
		return
	_blind = UITheme.colorblind()
	var states: Dictionary = {"junk": PlanetData.State.JUNK, "clean": PlanetData.State.CLEAN, "planted": PlanetData.State.PLANTED,
		"growing": PlanetData.State.GROWING, "restored": PlanetData.State.RESTORED}
	for row: Node in _rows.get_children():
		if states.has(str(row.name)):
			_paint_swatch(row, states[str(row.name)])
	var short: Array[int] = [PlanetData.State.JUNK, PlanetData.State.CLEAN, PlanetData.State.RESTORED]
	for i: int in short.size():
		_paint_swatch(_legend.get_child(0).get_child(i), short[i], 4)  # the first row: the ground's colours
	if is_open:
		_build_mesh()


func _paint_swatch(row: Node, state: int, corner: int = 6) -> void:
	(row.get_child(0) as Panel).add_theme_stylebox_override("panel", UITheme.box(_legend_col(state), Color(0, 0, 0, 0), 0, corner, 0))


func _legend_col(state: int) -> Color:
	return UITheme.globe_state_color(state, COLORS.get(state, Color.WHITE))
