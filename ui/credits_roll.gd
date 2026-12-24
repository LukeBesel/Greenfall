class_name CreditsRoll
extends CanvasLayer
## [beat] The last picture of an ending: the green planet among the stars, and from behind it the game's
## title and slogan sink slowly until they rest below. No names (Lucas, 23 Dec 2026); the notices the game
## has to carry are in Settings > Gameplay > Licenses (ui/licenses_page.gd). About 20 s, then it fades back
## into the game. Any key, click or pad button skips it; the game is paused underneath.
## Played by story/homecoming.gd, story/verdance_ending.gd and story/bloom_finale.gd, once per save.
## Dev: --credits[=S] plays it S seconds after the district loads; --credits-hold[=S] stops its clock S
## seconds in (screenshots).

signal finished

const FADE_S: float = 1.2
const SLOGAN := "One small robot. One very big cleanup."  # l10n
## Seconds from the first sight of the planet.
const FALL_FROM: float = 1.2
const FALL_S: float = 11.0
## The slogan comes up once it is clear of the planet, not in pieces round it.
const SLOGAN_AT: float = 8.4
const END_S: float = 17.0
const PLANET_R: float = 10.0
const PLANET_FOV: float = 26.0
## The planet's middle and radius, and where the title comes to rest, as shares of the screen's height.
const PLANET_Y: float = 0.4
const PLANET_SHARE: float = 0.27
const REST_Y: float = 0.74
const TITLE_INK := Color(1.0, 0.95, 0.86)
const SLOGAN_INK := Color(0.92, 0.88, 0.8)
## Hides the words where the planet is in front of them.
const BEHIND_CODE := """
shader_type canvas_item;
render_mode unshaded;
uniform vec2 middle;
uniform float radius = 1.0;
varying vec2 at;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	COLOR.a *= smoothstep(radius, radius * 1.05, distance(at, middle));
}
"""

var _bg: ColorRect
var _veil: ColorRect
var _stage: SpaceStage
var _globe: PlanetGlobe
var _words: VBoxContainer
var _title: Label
var _slogan: Label
var _behind: ShaderMaterial
var _hint: Label
var _t: float = 0.0  ## real seconds since it opened
var _show_t: float = -1.0  ## seconds since the planet came into view, -1 before
var _warm: int = 0
var _done: bool = false
var _over: bool = false  ## the game has everything back
var _from_black: bool = false
var _was_paused: bool = false
var _was_3d_off: bool = false
var _world_hidden: bool = false
var _had_sound: bool = false
var _said_title: bool = false
var _said_close: bool = false


## Rolls in the scene now. Objectives.guide_off asks every frame, and reads the world's children only then.
static var playing: int = 0


func _enter_tree() -> void:
	playing += 1


## Plays it over the current scene. Returns the node (await its `finished`). from_black: the film before it
## left the screen black, so it starts black too and nothing of the game shows in between.
static func play(parent: Node, from_black: bool = false) -> CreditsRoll:
	var c := CreditsRoll.new()
	c._from_black = from_black
	parent.add_child(c)
	return c


## How green the planet is: all of it once the five worlds are done, else as Verdance's own film shows it.
static func green() -> float:
	return 1.0 if Homeward.all_restored() else VerdanceEnding.globe_green()


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	_had_sound = Audio.film_plays
	Audio.film_plays = true  # the ending's music plays on though the game is stopped
	get_tree().paused = true
	_bg = _black(1.0 if _from_black else 0.0)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage = SpaceStage.new()
	_stage.only = "planet"
	_stage.in_pieces = true
	_stage.visible = false
	add_child(_stage)
	_stage.set_live(false)
	_stage.raise()  # the stars are painted while the screen fades to black
	_veil = _black(1.0)
	_veil.visible = false
	if _from_black:
		_hide_world()
	_build_words()
	_hint = UITheme.label("", 13, UITheme.MUTED)
	Settings.bind_text(_hint, func() -> String:
		return tr("%s  Skip") % Settings.glyph("ui_cancel") if Settings.last_input_pad else tr("Esc  Skip"))
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -140
	_hint.offset_top = -40
	_hint.offset_right = -24
	_hint.offset_bottom = -16
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.modulate.a = 0.0
	add_child(_hint)
	print("[credits] title and slogan")


func _black(a: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, a)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _build_words() -> void:
	var sh := Shader.new()
	sh.code = BEHIND_CODE
	_behind = ShaderMaterial.new()
	_behind.shader = sh
	_words = VBoxContainer.new()
	_words.add_theme_constant_override("separation", 4)
	_words.modulate.a = 0.0
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_words)
	_title = UITheme.label("GREENFALL", 72, TITLE_INK)
	_title.add_theme_font_override("font", UITheme.face("semibold", 22))
	_words.add_child(_title)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.material = _behind
	_slogan = UITheme.label(tr(SLOGAN), 22, SLOGAN_INK)
	_slogan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slogan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slogan.modulate.a = 0.0
	_words.add_child(_slogan)


## The planet in front of the stars, once the stage stands (the screen is black).
func _raise_planet() -> void:
	_globe = PlanetGlobe.new()
	_globe.radius = PLANET_R
	_globe.lod_fixed = 2
	_globe.spin_scale = 0.0 if Settings.reduced_motion else 0.6
	_stage.root_of("planet").add_child(_globe)
	_globe.setup("verdance", green())
	var suns: Dictionary = SolarSystem.suns_for("verdance", _stage.sun.global_basis.z)
	_globe.set_sun_dirs(suns["a"]["dir"], suns["b"]["dir"])
	# Far enough back for its radius to fill PLANET_SHARE of the height; the camera looks below its middle.
	var half: float = tan(deg_to_rad(PLANET_FOV * 0.5))
	var away: float = PLANET_R / (PLANET_SHARE * 2.0 * half)
	_stage.set_cam(Transform3D(Basis(), Vector3(0.0, -(0.5 - PLANET_Y) * 2.0 * half * away, away)), PLANET_FOV)
	_veil.visible = true
	_stage.visible = true
	_stage.set_live(true)


## Share of the way down at second `t`: it starts and settles gently.
static func fall(t: float) -> float:
	return smoothstep(0.0, 1.0, clampf((t - FALL_FROM) / FALL_S, 0.0, 1.0))


func _place_words() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_words.size = Vector2(vp.x - 32.0, 0.0)
	var from: float = vp.y * PLANET_Y - _title.size.y * 0.5  # hidden behind the planet's middle
	var k: float = 1.0 if Settings.reduced_motion else fall(_show_t)
	_words.position = Vector2(16.0, lerpf(from, vp.y * REST_Y, k))
	_words.modulate.a = smoothstep(FALL_FROM, FALL_FROM + 2.0, _show_t)
	_slogan.modulate.a = smoothstep(SLOGAN_AT, SLOGAN_AT + 1.8, _show_t)
	_behind.set_shader_parameter("middle", Vector2(vp.x * 0.5, vp.y * PLANET_Y))
	_behind.set_shader_parameter("radius", vp.y * PLANET_SHARE)


func _process(delta: float) -> void:
	if _done:
		return
	var dt: float = delta / maxf(Engine.time_scale, 0.001)  # real seconds, even in fast autoplay runs
	_t += dt
	var k: float = clampf(_t / FADE_S, 0.0, 1.0)
	_bg.color.a = 1.0 if _from_black else k
	_hint.modulate.a = 0.8 * k
	if k >= 1.0:
		_hide_world()
	if _show_t < 0.0:
		if _globe == null:
			if _bg.color.a >= 1.0 and _stage.has_set("planet"):
				_raise_planet()
			return
		_warm += 1  # its first frames are slow: they are drawn under the black
		if _warm < 4:
			return
		_show_t = 0.0
		dt = 0.0
	_show_t += dt * (6.0 if DevHooks.has("autoplay") else 1.0)
	if DevHooks.has("credits-hold"):
		_show_t = minf(_show_t, DevHooks.get_f("credits-hold", 0.0))
	_veil.color.a = 1.0 - smoothstep(0.0, 1.8, _show_t)
	_place_words()
	Audio.loop("ending_drift", smoothstep(0.0, 3.0, _show_t) * (1.0 - smoothstep(END_S - 2.0, END_S, _show_t)))
	if _show_t >= FALL_FROM and not _said_title:
		_said_title = true
		Audio.film_cue("ending_title", 1.0, 0.0)
	if _show_t >= END_S - 1.0:
		_say_close()
	if _show_t >= END_S:
		skip()


func _input(event: InputEvent) -> void:
	if _done or _t < 0.6:
		return
	var press: bool = (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo) \
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
		or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed)
	if press:
		get_viewport().set_input_as_handled()
		skip()


func _say_close() -> void:
	if _said_close:
		return
	_said_close = true
	Audio.play("ending_close", 1.0, 0.0, 0.0, "film")


## Fades to black, then gives the game back.
func skip() -> void:
	if _done:
		return
	_done = true
	Audio.loop("ending_drift", 0.0)
	if _show_t >= 0.0:
		_say_close()
	_veil.visible = true
	if _globe == null:  # still on the way to black: straight back
		_veil.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0 if _globe else 0.0, 0.8)
	tw.parallel().tween_property(_words, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(_hint, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func() -> void:
		_bg.color.a = 1.0 if _globe else _bg.color.a
		_veil.visible = false
		_stage.queue_free()
		_show_world())
	tw.tween_property(_bg, "color:a", 0.0, FADE_S)
	tw.tween_callback(func() -> void:
		Audio.film_plays = _had_sound
		get_tree().paused = _was_paused
		_over = true
		print("[credits] done")
		finished.emit()
		queue_free())


## Nothing of the game is drawn while the screen is covered: an old Mac's graphics hung on it once.
func _hide_world() -> void:
	if not _world_hidden:
		_world_hidden = true
		_was_3d_off = get_viewport().disable_3d
		get_viewport().disable_3d = true


func _show_world() -> void:
	if _world_hidden:
		_world_hidden = false
		get_viewport().disable_3d = _was_3d_off


func _exit_tree() -> void:
	playing -= 1
	_show_world()
	if not _over:
		Audio.film_plays = _had_sound
	if not _over and get_tree():
		get_tree().paused = _was_paused
