extends Control
## [ext/opening] Loading screen concept (docs/ext/opening_storyboard.md section 5). A standalone scene that shows
## the intended look and timing for ui/loading_screen.gd: a still painting of the world, a hairline progress line
## and one short line of text. Nothing in the game uses this scene; the loading-screen track adopts what it wants.
##   godot --path . res://ext/opening/loading_concept.tscn                 (watch it; it loops through the paintings)
##   ... -- --concept-art=1 --concept-frames=/abs/dir --concept-quit=9     (save every 3rd frame, quit after 9 s)
## It fakes a load: progress in uneven steps with a stall, like a real build (the bar eases; it never sits at 100%).

const ART: Array[String] = [
	"res://ext/opening/media/loading_quay_dusk.jpg",
	"res://ext/opening/media/loading_pod_night.jpg",
	"res://ext/opening/media/loading_horizon.jpg",
]
## Where the quiet area of each painting is, as the bar's centre in 0..1 of the screen (from each image's README).
const BAR_AT: Array[Vector2] = [Vector2(0.5, 0.86), Vector2(0.5, 0.86), Vector2(0.5, 0.80)]
const CREAM := Color(0.914, 0.886, 0.831)  # #e9e2d4
const BAR_W: float = 560.0
const BAR_H: float = 2.0
const FADE_IN_S: float = 0.4
const FADE_OUT_S: float = 0.6
const DRIFT: float = 0.02  # the painting grows 2% over one load: the only motion
const LOAD_S: float = 7.0  # length of one fake load
const HOLD_S: float = 0.8  # black between two loads

var _art: TextureRect
var _track: ColorRect
var _fill: ColorRect
var _text: Label
var _black: ColorRect
var _pick: int = 0
var _t: float = 0.0
var _shown: float = 0.0
var _frames_dir: String = ""
var _frame: int = 0
var _quit_at: float = -1.0
var _clock: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--concept-art="):
			_pick = clampi(int(a.get_slice("=", 1)), 0, ART.size() - 1)
		elif a.begins_with("--concept-frames="):
			_frames_dir = a.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(_frames_dir)
		elif a.begins_with("--concept-quit="):
			_quit_at = float(a.get_slice("=", 1))
	var bg := ColorRect.new()
	bg.color = Color(0.018, 0.022, 0.032)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_art = TextureRect.new()
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_art)
	_track = ColorRect.new()
	_track.color = Color(CREAM, 0.35)
	add_child(_track)
	_fill = ColorRect.new()
	_fill.color = Color(CREAM, 0.9)
	add_child(_fill)
	_text = Label.new()
	_text.add_theme_font_override("font", UITheme.font())
	_text.add_theme_font_size_override("font_size", 15)
	_text.add_theme_color_override("font_color", Color(CREAM, 0.75))
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_text)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_black)
	_start(_pick)


func _start(i: int) -> void:
	_pick = i
	_art.texture = load(ART[i]) as Texture2D
	_t = 0.0
	_shown = 0.0


## Fake progress: uneven steps with one long stall at 60%, like a district build.
func _target(t: float) -> float:
	var k: float = clampf(t / (LOAD_S - FADE_OUT_S - 0.6), 0.0, 1.0)
	var p: float = k * 0.55 if k < 0.45 else (0.6 if k < 0.7 else 0.6 + (k - 0.7) / 0.3 * 0.4)
	return snappedf(p, 0.05)


func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)  # no jumps after a stall, as the real loader does
	_clock += delta
	_t += delta
	var vp: Vector2 = get_viewport_rect().size
	# The painting: a slow 2% growth about the centre over the whole load.
	var s: float = 1.0 + DRIFT * clampf(_t / LOAD_S, 0.0, 1.0)
	_art.pivot_offset = vp * 0.5
	_art.scale = Vector2(s, s)
	# The bar eases toward its target; the last 5% always eases out so it never sits full.
	_shown = lerpf(_shown, _target(_t), 1.0 - exp(-delta * 4.0))
	var at: Vector2 = BAR_AT[_pick] * vp
	var w: float = minf(BAR_W, vp.x * 0.5)
	_track.position = Vector2(at.x - w * 0.5, at.y)
	_track.size = Vector2(w, BAR_H)
	_fill.position = _track.position
	_fill.size = Vector2(w * clampf(_shown, 0.0, 0.995), BAR_H)
	_text.text = _status_text(0 if _shown < 0.4 else (1 if _shown < 0.85 else 2))
	_text.size = Vector2(w, 24)
	_text.position = Vector2(at.x - w * 0.5, at.y - 34)
	# Fades: in from black, out to black at the end of the load, then the next painting.
	var a: float = 1.0 - clampf(_t / FADE_IN_S, 0.0, 1.0)
	var out_from: float = LOAD_S - FADE_OUT_S
	if _t > out_from:
		a = clampf((_t - out_from) / FADE_OUT_S, 0.0, 1.0)
	_black.color.a = smoothstep(0.0, 1.0, a)
	if _t > LOAD_S + HOLD_S:
		_start((_pick + 1) % ART.size())
	if _frames_dir != "":
		if _frame % 3 == 0:
			get_viewport().get_texture().get_image().save_jpg(_frames_dir.path_join("f%05d.jpg" % _frame), 0.9)
		_frame += 1
	if _quit_at > 0.0 and _clock >= _quit_at:
		get_tree().quit()


## The real loading screen's own status lines (already translated), so this concept adds no player text.
func _status_text(stage: int) -> String:
	var loader: Node = get_node_or_null("/root/Loader")
	if loader != null and loader.has_method("_status_text"):
		return str(loader.call("_status_text", stage))
	return ""
