class_name LookBack
extends CanvasLayer
## [look-back] After a planet's finish film: the whole planet from space as it was found and, behind a
## soft edge that runs from pole to pole, as it is now; beside it what this save did there, one number
## after another; then how many of the five worlds are green, the new one lit last.
## Called by systems/homeward_director.gd _finish_over, and again from the pause menu (watch_again).
##
## The game stands still under it (as under ui/ending_stats.gd) and is not drawn. It reads the save
## and writes nothing. Continue: Enter / A / a click / Esc / B. A press before everything is there
## brings the rest at once; the next one closes it.
## Seconds, colours and light: data/look_back.json. Dev: --look-back[=S] in the game,
## tools/look_back_preview.tscn for its picture of any planet.

signal finished

# l10n:begin
const FOUND := "The day you landed"
const TODAY := "Today"
const HEXES := "Hexes cleaned"
const BASES := "Bases awake"
const ROBOTS := "Robots working here"
const FINDS := "Things found here"
const PLANTS := "Plants grown"
const TIME := "Time spent here"
# TRANSLATORS: {kg} is a weight with its unit ("812 kg", "14.2 t").
const OWN_TRASH := "You picked up {kg} of trash yourself."
# TRANSLATORS: {name} is a robot's own name, {kind} what it is ("Scoopie").
const OWN_ROBOT := "Your busiest robot was {name} ({kind})."
# TRANSLATORS: {n} is a number from 1 to 4, {total} is 5.
const GREEN_ONE := "The first of {total} worlds is green again."
const GREEN_SOME := "{n} of {total} worlds are green again."
const GREEN_ALL := "All {total} worlds are green again."
const AGAIN := "See {planet} restored again"
# l10n:end

const CONFIG := "res://data/look_back.json"
const SHADER := preload("res://story/finish/look_back.gdshader")
const READ_S: float = 0.6  ## a key still held from the film does nothing before this
const COLUMN_W: float = 456.0
const EDGE: float = 48.0
const FOV: float = 30.0
const DIST: float = 6.6  ## globe radii from the camera: the picture's square holds a ring too
const BALL: float = 0.355  ## the globe's radius on screen, in screen heights
const COUNT_S: float = 0.9
const MIN_ROBOT_HEXES: int = 10
## A film that lays something in the world for good cannot be shown again without moving it.
const FILM_ONCE: Array[String] = ["rime"]

static var _cfg: Dictionary = {}

var world: Node
var index: int = 0
var pid: String = ""
## Tests and pictures: the clock is theirs (show_at) and nothing closes it by itself.
var manual: bool = false

var _data: Dictionary = {}
var _t: float = 0.0
var _ready_to_run: bool = false
var _over: bool = false
var _took: bool = false
var _prev: Dictionary = {}
var _root: Control
var _sky: ColorRect
var _mat: ShaderMaterial
var _views: Array[SubViewport] = []
var _globes: Array[PlanetGlobe] = []
var _caption: Array[Label] = []
var _column: VBoxContainer
var _rows: Array[Dictionary] = []  # {node, at, label, value, format}
var _own: Control
var _worlds_box: Control
var _worlds_line: Label
var _small_view: SubViewport
var _small: Array[PlanetGlobe] = []
var _small_names: Array[Label] = []
var _lit: float = -1.0
var _button: Button
var _black: ColorRect
var _own_at: float = 0.0
var _worlds_at: float = 0.0
var _end_at: float = 0.0


# --- Opening ------------------------------------------------------------------------------------

## Null when there is nothing to show (then the game goes straight on): no round world stands, or
## planet k is not the one Lumi is on.
static func play(p_world: Node, k: int) -> LookBack:
	var sites := OrbitSites.of(p_world) if is_instance_valid(p_world) and p_world.is_inside_tree() else null
	if sites == null or sites.sm == null or k < 0 or k != Homeward.current_planet():
		return null
	if sites.sm.planet_id != str(Homeward.planet_def(k).get("id", "")):
		return null
	var data: Dictionary = gather(p_world, k)
	print("[look-back] %s %s" % [str(Homeward.planet_def(k).get("id", "")), JSON.stringify(data)])
	return open(p_world, k, data)


## With numbers of the caller's own (play, the preview, the tests).
static func open(p_world: Node, k: int, data: Dictionary, p_manual: bool = false) -> LookBack:
	var b := LookBack.new()
	b.name = "LookBack"
	b.world = p_world
	b.index = k
	b.pid = str(Homeward.planet_def(k).get("id", ""))
	b.manual = p_manual
	b._data = data
	p_world.add_child(b)
	return b


static func config() -> Dictionary:
	if _cfg.is_empty():
		var d: Variant = Economy.read_json(CONFIG)
		_cfg = d if d is Dictionary else {}
	return _cfg


static func _s(key: String, fallback: float) -> float:
	return float(config().get(key, fallback))


## Nobody is there to read it: a run without a screen, or a tool that plays by itself.
static func alone() -> bool:
	return DisplayServer.get_name() == "headless" or DevHooks.has("autoplay") \
		or DevHooks.args.keys().any(func(a: Variant) -> bool: return str(a).begins_with("walk-"))


# --- Watch again (pause menu) ---------------------------------------------------------------------

static func again_text() -> String:
	return TranslationServer.translate(AGAIN).format({"planet": Homeward.planet_name(maxi(Homeward.current_planet(), 0))})


## The planet Lumi is on has had its moment, and nothing else is on screen or owed.
static func can_watch_again(w: Node) -> bool:
	var k: int = Homeward.current_planet()
	var d: HomewardDirector = HomewardDirector.of(w)
	if d == null or k < 0 or not Homeward.restored(k) or OrbitSites.of(w) == null or StoryScene.busy(w):
		return false
	var given: String = Homeward.GREEN_SHOWN if k == 0 else "%s_restored" % str(Homeward.planet_def(k).get("id", ""))
	return Homeward.beat_done(given) and not bool(d.get("_busy"))


## The film (if it leaves nothing behind) and the look back once more. The save stays as it is: no
## toast, relic or letter follows.
static func watch_again(w: Node) -> void:
	if not can_watch_again(w):
		return
	var k: int = Homeward.current_planet()
	var id: String = str(Homeward.planet_def(k).get("id", ""))
	var d: HomewardDirector = HomewardDirector.of(w)
	d.set("_busy", true)  # no story beat starts in between
	var step: Array[int] = [0]
	var done := func() -> void:
		if is_instance_valid(d):
			d.set("_busy", false)
	var look := func() -> void:
		if step[0] > 0 or not is_instance_valid(w):
			return
		step[0] = 1
		var back: LookBack = play(w, k)
		if back == null:
			done.call()
		else:
			back.finished.connect(done, CONNECT_ONE_SHOT)
	var sites := OrbitSites.of(w)
	var film: Node = null if id in FILM_ONCE else PlanetHooks.run(id, "finish", w, {"planet": id, "index": k,
		"lumi": w.get("patch"), "site": sites.sm.nearest if sites.sm else 0, "again": true})
	if film == null or not film.has_signal("finished"):
		look.call()
		return
	film.connect("finished", look, CONNECT_ONE_SHOT)
	w.get_tree().create_timer(HomewardDirector.FINISH_MAX_S).timeout.connect(look)


# --- What this save did here ------------------------------------------------------------------------

## {rows: [[id, label, value, format]], own: [line]} for the planet Lumi is on. Each planet is a world
## save of its own, so GameState holds this planet's counts alone. Some of its lists travel with Lumi
## (treasures, shards, trinkets, songs) and are asked per planet or left out.
static func gather(w: Node, k: int) -> Dictionary:
	var id: String = str(Homeward.planet_def(k).get("id", ""))
	var sites := OrbitSites.of(w)
	var clean: int = sites.sm.live_counts().x if sites and sites.sm else 0
	var units: Array = []
	var orb: SliceOrbit = w.get("orbit") as SliceOrbit
	if orb and is_instance_valid(orb.crews) and orb.crews.crew:
		units = orb.crews.crew.robots()
	return numbers(id, clean, units)


## `clean`: clean hexes of the planet's survey (the HUD's %). `units`: the crew's roster.
static func numbers(id: String, clean: int, units: Array) -> Dictionary:
	var st: Dictionary = GameState.stats
	var rows: Array[Array] = []
	# The counter pays Lumi's and the robots' hexes as they happen, but not those the crews clean while
	# Lumi is on another planet. The survey has them all, but not the land outside the base areas.
	_row(rows, "hexes", HEXES, maxf(EndingStats._num(st, "hexes_cleaned"), clean), "int")
	_row(rows, "bases", BASES, 1.0 + HubPlan.woken_count(id) if HubPlan.has_plan(id) else 0.0, "int")
	_row(rows, "robots", ROBOTS, units.size(), "int")
	_row(rows, "plants", PLANTS, EndingStats._num(st, "plants_sprouted"), "int")
	_row(rows, "finds", FINDS, EasterEggs.found_count() + Treasures.found_on(id), "int")
	_row(rows, "time", TIME, EndingStats._num(st, "time_played"), "time")
	return {"rows": rows, "own": own_lines(units)}


## A number the save does not hold, or that is nothing to be proud of, is left out.
static func _row(rows: Array[Array], id: String, label: String, value: float, format: String) -> void:
	if value >= 1.0 and is_finite(value):
		rows.append([id, TranslationServer.translate(label), value, format])


static func own_lines(units: Array) -> Array[String]:
	var out: Array[String] = []
	# On the round world only Lumi's own scoop counts here (player/patch.gd). A save begun on the flat
	# ground has its robots' trash in the same count.
	var flat: Variant = GameState.flat_world
	var mixed: bool = GameState.world.has("field") or (flat is Dictionary and (flat as Dictionary).has("field"))
	var kg: float = Codex.junk_kg("*")
	if kg >= 1.0 and not mixed:
		out.append(TranslationServer.translate(OWN_TRASH).format({"kg": CodexScreen._kg(kg)}))
	var best: Dictionary = {}
	var most: int = MIN_ROBOT_HEXES - 1
	for u: Dictionary in units:
		var n: int = int((u.get("log", {}) as Dictionary).get("cells", 0))
		if n > most:
			most = n
			best = u
	if not best.is_empty():
		var kind: String = str(best.get("type", ""))
		out.append(TranslationServer.translate(OWN_ROBOT).format({"name": str(best.get("name", "")),
			"kind": TranslationServer.translate(str(Economy.robots.get(kind, {}).get("name", kind)))}))
	return out


## The line under the five worlds.
static func worlds_line() -> String:
	var total: int = Homeward.planets().size()
	var n: int = 0
	for k: int in total:
		n += int(Homeward.restored(k))
	var s: String = GREEN_ALL if n >= total else (GREEN_ONE if n == 1 else GREEN_SOME)
	return TranslationServer.translate(s).format({"n": n, "total": total})


# --- Building ---------------------------------------------------------------------------------------

func _ready() -> void:
	layer = 36
	process_mode = Node.PROCESS_MODE_ALWAYS
	_take()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_click)
	add_child(_root)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_black)
	_build()


## In pieces, under black: a globe's first picture makes its shaders.
func _build() -> void:
	if not manual:
		var tw := create_tween()
		tw.tween_property(_black, "color:a", 1.0, 0.5)
		await tw.finished
	_black.color.a = 1.0
	_hide_world()
	_build_sky()
	_build_column()
	_root.move_child(_black, -1)
	var img: Array[Image] = []
	if DisplayServer.get_name() != "headless":
		var task: int = BuildBudget.add_task(SpaceStage._paint_stars.bind(img), "stars")
		while BuildBudget.running(task):
			await get_tree().process_frame
		_mat.set_shader_parameter("stars", ImageTexture.create_from_image(img[0]))
	for i: int in 2:
		_build_globe(float(i))
		await get_tree().process_frame
	_build_small()
	for i: int in 2:
		await get_tree().process_frame
	_layout()
	_root.resized.connect(_layout)
	_ready_to_run = true
	show_at(_t)
	Audio.play("chime", 0.9, -10.0)


func _build_sky() -> void:
	_sky = ColorRect.new()
	_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("dist", DIST)
	_mat.set_shader_parameter("half_tan", tan(deg_to_rad(FOV * 0.5)))
	_mat.set_shader_parameter("plain", Settings.reduced_motion)
	var look: Dictionary = (config().get("planets", {}) as Dictionary).get(pid, {})
	for when: String in ["was", "now"]:
		var g: Dictionary = look.get(when, {})
		for key: String in g:
			var v: Variant = g[key]
			if v is Array:
				v = Vector3(v[0], v[1], v[2]) if (v as Array).size() == 3 else Vector4(v[0], v[1], v[2], v[3])
			_mat.set_shader_parameter("%s_%s" % [when, key], v)
	for key: String in ["life", "water", "lights", "life_share", "water_share", "patch_scale"]:
		if look.get(key) is Array:
			var l: Array = look[key]
			_mat.set_shader_parameter(key, Vector4(l[0], l[1], l[2], l[3]))
		elif look.has(key):
			_mat.set_shader_parameter(key, float(look[key]))
	_sky.material = _mat
	_root.add_child(_sky)
	for s: String in [FOUND, TODAY]:
		var c: Label = Inst.text(tr(s), 22, Inst.CREAM, Inst.strong())
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var sb: StyleBoxFlat = Inst.panel(8)  # a planet's ring can run behind it
		sb.content_margin_left = 18.0
		sb.content_margin_right = 18.0
		sb.border_color.a *= 0.4
		c.add_theme_stylebox_override("normal", sb)
		c.modulate.a = 0.0
		_root.add_child(c)
		_caption.append(c)


static func _view(size: Vector2i) -> SubViewport:
	var v := SubViewport.new()
	v.world_3d = World3D.new()
	v.size = size
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.handle_input_locally = false
	v.gui_disable_input = true
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.set_meta("own_look", true)
	var we := WorldEnvironment.new()
	we.environment = e
	v.add_child(we)
	return v


func _build_globe(share: float) -> void:
	var v := _view(Vector2i(64, 64))
	if Settings.quality <= Settings.Quality.LOW:
		v.scaling_3d_scale = 0.75
	add_child(v)
	var cam := Camera3D.new()
	cam.fov = FOV
	cam.position.z = DIST
	v.add_child(cam)
	cam.current = true
	var g := PlanetGlobe.new()
	g.lod_fixed = 1 if Settings.quality <= Settings.Quality.LOW else 2
	g.spin_scale = 0.0 if Settings.reduced_motion else 1.0
	g.rotation.x = 0.22  # a little of the north pole: the change starts there
	v.add_child(g)
	g.setup(pid, share)
	var look: Dictionary = (config().get("planets", {}) as Dictionary).get(pid, {})
	var s: Array = look.get("sun", [-0.62, 0.34, 0.71])
	var suns: Dictionary = SolarSystem.suns_for(pid, Vector3(s[0], s[1], s[2]).normalized())
	g.set_sun_dirs(suns["a"]["dir"], suns["b"]["dir"])
	_mat.set_shader_parameter("sun_dir", suns["a"]["dir"])
	_mat.set_shader_parameter("was" if _views.is_empty() else "now", v.get_texture())
	_views.append(v)
	_globes.append(g)


func _build_column() -> void:
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 14)
	_column.custom_minimum_size.x = COLUMN_W
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_column)
	var head: Control = Inst.header(Homeward.planet_name(index))
	head.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_column.add_child(head)
	var at: float = _s("rows_at", 6.0)
	var step: float = _s("row_s", 1.3)
	var rows: Array = _data.get("rows", [])
	var own: Array = _data.get("own", [])
	if not rows.is_empty() or not own.is_empty():
		# Each number on glass of its own: one panel for all stood there empty until they came.
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		_column.add_child(vb)
		for r: Array in rows:
			_add_row(vb, r, at)
			at += step
		if not own.is_empty():
			_own = _glass()
			_own.modulate.a = 0.0
			vb.add_child(_own)
			var said: Label = Inst.text("\n".join(PackedStringArray(own)), 18, BenchKit.HOLO)
			said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			said.custom_minimum_size.x = COLUMN_W - 40.0
			_own.add_child(said)
			_own_at = at + 0.3
			at = _own_at + _s("own_s", 2.0)
	_worlds_at = maxf(at, _s("hold_s", 3.6) + _s("change_s", 9.0))
	_end_at = _worlds_at + _s("worlds_s", 1.8) + _s("light_s", 1.6) + _s("end_s", 1.0)
	_add_worlds()
	_button = Button.new()
	_button.text = tr("Continue")
	_button.custom_minimum_size = Vector2(240, 46)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_button.add_theme_font_size_override("font_size", 20)
	Inst.primary(_button)
	_button.focus_mode = Control.FOCUS_NONE  # Enter and A are read in _input
	_button.pressed.connect(press)
	_button.modulate.a = 0.0
	_column.add_child(_button)


static func _glass() -> PanelContainer:
	var pc := PanelContainer.new()
	var sb: StyleBoxFlat = Inst.panel(8)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.border_color.a *= 0.55
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc


func _add_row(parent: Control, r: Array, at: float) -> void:
	var box: PanelContainer = _glass()
	box.modulate.a = 0.0
	parent.add_child(box)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	box.add_child(hb)
	var name_: Label = Inst.text(str(r[1]), 18, Color(0.8, 0.82, 0.81))
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hb.add_child(name_)
	var number: Label = Inst.text(EndingStats.shown(float(r[2]), str(r[3])), 27, Inst.CREAM, Inst.strong())
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(number)
	_rows.append({"node": box, "at": at, "label": number, "value": float(r[2]), "format": str(r[3])})


func _add_worlds() -> void:
	var pc: PanelContainer = _glass()
	pc.modulate.a = 0.0
	_column.add_child(pc)
	_worlds_box = pc
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)
	var strip := TextureRect.new()
	strip.name = "Strip"
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.custom_minimum_size = Vector2(COLUMN_W - 30.0, (COLUMN_W - 30.0) / 5.0 * 0.8)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD  # the picture's black lets the glass through
	strip.material = add
	vb.add_child(strip)
	var names := HBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	vb.add_child(names)
	for k: int in Homeward.planets().size():
		var l: Label = Inst.text(Homeward.planet_name(k) if Homeward.discovered(k) or Homeward.restored(k) else "", 14, Inst.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 10
		l.clip_text = true
		names.add_child(l)
		_small_names.append(l)
	_worlds_line = Inst.text(worlds_line(), 19, Inst.CREAM, Inst.strong())
	_worlds_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_worlds_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_worlds_line.modulate.a = 0.0
	vb.add_child(_worlds_line)


## The five worlds in a row, one picture. Only drawn when one of them changes.
func _build_small() -> void:
	var n: int = Homeward.planets().size()
	_small_view = _view(Vector2i(200 * n, 160))
	add_child(_small_view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.6
	cam.position.z = 10.0
	_small_view.add_child(cam)
	cam.current = true
	for k: int in n:
		var id: String = str(Homeward.planet_def(k).get("id", ""))
		var g := PlanetGlobe.new()
		g.radius = 0.5
		g.position.x = (k - (n - 1) * 0.5) * 2.0
		g.lod_fixed = 1
		g.spin_scale = 0.0
		_small_view.add_child(g)
		g.set_sun_dirs(Vector3(-0.5, 0.35, 1.0), Vector3(-0.3, 0.3, 1.0))
		g.setup(id, 1.0 if Homeward.restored(k) and k != index else 0.0)
		_small.append(g)
	(_worlds_box.find_child("Strip", true, false) as TextureRect).texture = _small_view.get_texture()
	_light(0.0)


## The new world's light, 0..1. The others stand as they are: lit when green, dark when not yet.
func _light(k: float) -> void:
	if is_equal_approx(k, _lit) or _small.is_empty():
		return
	_lit = k
	for i: int in _small.size():
		var on: float = k if i == index else float(Homeward.restored(i))
		var s: Dictionary = PlanetGlobe.sun_light(_small[i].planet_id)
		var dim: float = lerpf(0.8, 1.8, on)
		# A globe that stays rust red when green again gets a greener light here (small in the data).
		var g: Array = ((config().get("planets", {}) as Dictionary).get(_small[i].planet_id, {}) as Dictionary).get("small", [1.0, 1.0, 1.0])
		var tone: Color = Color.WHITE.lerp(Color(g[0], g[1], g[2]), on)
		_small[i].set_sun_colors((s["a"] as Color) * dim * tone, (s["b"] as Color) * dim * tone)
		if i == index:
			_small[i].set_restoration(k)
		_small_names[i].add_theme_color_override("font_color", Inst.DIM.lerp(Inst.CREAM, on))
	_small_view.render_target_update_mode = SubViewport.UPDATE_ONCE


# --- The picture at second t -------------------------------------------------------------------------

func _layout() -> void:
	var size: Vector2 = _root.size
	if size.y < 1.0:
		return
	# A short or narrow screen (UI scale) shrinks the column as a whole: nothing scrolls or is cut.
	var want: Vector2 = _column.get_combined_minimum_size()
	_column.size = want
	var fit: float = minf(1.0, minf((size.y - 36.0) / want.y, size.x * 0.46 / want.x))
	_column.scale = Vector2.ONE * fit
	var edge: float = minf(EDGE, size.x * 0.04)
	_column.position = Vector2(size.x - edge - want.x * fit, (size.y - want.y * fit) * 0.5)
	var centre := Vector2(maxf(_column.position.x * 0.5, 40.0), size.y * 0.48)
	var ball: float = minf(size.y * BALL, _column.position.x * 0.44)
	# On screen a globe of radius 1 is tan(asin(1 / DIST)) / tan(FOV / 2) of half the square.
	var side: float = 2.0 * ball * tan(deg_to_rad(FOV * 0.5)) / tan(asin(1.0 / DIST))
	var at: Vector2 = centre - Vector2.ONE * side * 0.5
	_mat.set_shader_parameter("aspect", size.x / size.y)
	_mat.set_shader_parameter("box", Vector4(at.x / size.x, at.y / size.y, side / size.x, side / size.y))
	var px: int = clampi(int(side * float(get_window().size.y) / size.y), 256, 2048)
	for v: SubViewport in _views:
		v.size = Vector2i(px, px)
	for c: Label in _caption:
		c.size = c.get_combined_minimum_size()
		c.position = Vector2(centre.x - c.size.x * 0.5, minf(centre.y + ball + size.y * 0.045, size.y - c.size.y - 10.0))


## How far the change has run (0..1) at second t.
static func change_at(t: float) -> float:
	return smoothstep(0.0, 1.0, (t - _s("hold_s", 3.6)) / maxf(_s("change_s", 9.0), 0.01))


func show_at(t: float) -> void:
	_t = t
	if not _ready_to_run:
		return
	_black.color.a = 1.0 - smoothstep(0.0, _s("fade_s", 1.4), t)
	var k: float = change_at(t)
	_mat.set_shader_parameter("k", k)
	if not manual:  # one of the two pictures is enough before and after the change
		_views[0].render_target_update_mode = SubViewport.UPDATE_ALWAYS if k < 1.0 else SubViewport.UPDATE_DISABLED
		_views[1].render_target_update_mode = SubViewport.UPDATE_ALWAYS if k > 0.0 or t < 0.3 else SubViewport.UPDATE_DISABLED
	_caption[0].modulate.a = 1.0 - smoothstep(0.25, 0.45, k)
	_caption[1].modulate.a = smoothstep(0.6, 0.8, k)
	for r: Dictionary in _rows:
		var since: float = t - float(r["at"])
		(r["node"] as Control).modulate.a = smoothstep(0.0, 0.5, since)
		var up: float = 1.0 if Settings.reduced_motion else 1.0 - pow(1.0 - clampf(since / COUNT_S, 0.0, 1.0), 3.0)
		(r["label"] as Label).text = EndingStats.shown(float(r["value"]) * up, str(r["format"]))
	if _own:
		_own.modulate.a = smoothstep(0.0, 0.7, t - _own_at)
	_worlds_box.modulate.a = smoothstep(0.0, 0.7, t - _worlds_at)
	var light: float = smoothstep(0.0, 1.0, (t - _worlds_at - _s("worlds_s", 1.8)) / maxf(_s("light_s", 1.6), 0.01))
	_light(light)
	_worlds_line.modulate.a = smoothstep(0.3, 1.0, light)
	_button.modulate.a = smoothstep(0.0, 0.5, t - _end_at + 0.5)


func _turn() -> void:
	var body: Node3D = _globes[0].get_node_or_null("Tilt/Body") as Node3D
	if body:
		_mat.set_shader_parameter("to_body", (_globes[0].basis * (body.get_parent() as Node3D).basis * body.basis).orthonormalized().inverse())


func _process(delta: float) -> void:
	if not _ready_to_run or _over:
		return
	_turn()
	if manual:
		return
	var before: float = _t
	# A slow first frame does not skip the picture.
	show_at(_t + minf(delta / maxf(Engine.time_scale, 0.001), 0.1))
	var bell: float = _worlds_at + _s("worlds_s", 1.8)
	if before < bell and _t >= bell:
		Audio.play("ding", 0.9, -9.0)
	if DisplayServer.get_name() == "headless":
		if _t >= _s("headless_s", 0.4):
			close()
	elif _t >= _end_at + _s("bot_s", 3.0) and alone():
		close()


# --- Input and handing back --------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		return  # the root's own (a click anywhere is a press)
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if not event.is_echo():
			press()
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		get_viewport().set_input_as_handled()  # no other screen opens over it


func _on_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		press()


## Everything at once, then out.
func press() -> void:
	if _over or not _ready_to_run or _t < READ_S:
		return
	if _t < _end_at:
		show_at(_end_at)
	else:
		Audio.play("click", 1.0, -6.0)
		close()


func close() -> void:
	if _over:
		return
	_over = true
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.35)
	tw.tween_callback(func() -> void:
		_sky.visible = false
		_column.visible = false
		for c: Label in _caption:
			c.visible = false
		_show_world())
	tw.tween_property(_black, "color:a", 0.0, 0.5)
	tw.tween_callback(func() -> void:
		_give_back(true)
		print("[look-back] %s done" % pid)
		finished.emit()
		queue_free())


func _take() -> void:
	_took = true
	var hud: Variant = world.get("hud")
	_prev = {"paused": get_tree().paused, "sound": Audio.film_plays, "mouse": Input.mouse_mode,
		"hud": bool(hud.visible) if is_instance_valid(hud) else true}
	Audio.film_plays = true  # the music goes on though the game stands still
	get_tree().paused = true
	Subtitles.film_hold(true)
	EventBus.ui_modal_changed.emit(true)
	if is_instance_valid(hud):
		hud.visible = false
	StoryScene.set_input(world, false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _hide_world() -> void:
	if not _prev.has("no_3d"):
		_prev["no_3d"] = get_viewport().disable_3d
		get_viewport().disable_3d = true


func _show_world() -> void:
	if _prev.has("no_3d"):
		get_viewport().disable_3d = bool(_prev["no_3d"])
		_prev.erase("no_3d")


## `pointer`: the mouse goes back to the camera too; not when the world itself is going (the title
## screen wants the pointer).
func _give_back(pointer: bool) -> void:
	if not _took:
		return
	_took = false
	_show_world()
	get_tree().paused = bool(_prev["paused"])
	Audio.film_plays = bool(_prev["sound"])
	Subtitles.film_hold(false)
	if is_instance_valid(world):
		var hud: Variant = world.get("hud")
		if is_instance_valid(hud):
			hud.visible = bool(_prev["hud"])
		StoryScene.set_input(world, true)
		var orb: SliceOrbit = world.get("orbit") as SliceOrbit
		if pointer and orb and is_instance_valid(orb.crews):
			orb.on_modal_closed()
		elif pointer:
			InputGuard.give_back(_prev["mouse"] as Input.MouseMode)
	EventBus.ui_modal_changed.emit(false)


## Freed midway (a quit to the title): everything goes back, and `finished` stays unsaid, so the moment
## is still owed.
func _exit_tree() -> void:
	_give_back(false)
