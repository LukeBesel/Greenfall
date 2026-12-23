class_name SoundCaptions
extends CanvasLayer
## Sound captions (Settings.sound_captions, off by default): a short note for a sound that matters,
## "[locator ping · left]", for a player who can't hear it. Fed from one line in Audio.play. Only the
## sounds in CAPTIONS get one, each no more often than its gap, so footsteps, clicks and reward
## chimes never fill the screen. A sound with a place in the world names the side it comes from.
## At most ROWS at once, small, on the free edge of the screen (spot()): never on the message bar, a
## prompt, the music player or a corner card.

const ROWS: int = 2
const HOLD_S: float = 3.2
const FADE_S: float = 0.4
const PX: int = 15
## A placed sound farther than this from the camera is not captioned (too far to matter).
const NEAR_M: float = 30.0
enum Mode { PLAY, FILM, MENU }

## "sound" or "tag:sound" (the tag wins) -> [caption (tr; "" = none), gap s, placed only]. "Placed
## only": a machine's clunk in the world is a machine; the same clunk in a menu is not.
# l10n:begin
const CAPTIONS: Dictionary = {
	"detector": ["locator ping", 2.0, false],
	"buzz": ["can't do that", 3.0, false],
	"error": ["can't do that", 3.0, false],
	"chest:buzz": ["chest full", 3.0, false],
	"spark:buzz": ["sparks", 3.0, false],
	"bench_on": ["workbench hums awake", 4.0, false],
	"robot_hello": ["robot starts up", 4.0, false],
	"charge": ["power building up", 4.0, false],
	"dig": ["digging", 8.0, false],
	"hex_done": ["ground comes clean", 12.0, false],
	"squeak": ["beetle squeaks", 4.0, true],
	"beetle:servo": ["", 0.0, true],
	"rubber_duck": ["toy duck squeaks", 4.0, false],
	"phone_ring": ["phone ringing", 6.0, false],
	"tv_static": ["TV static", 8.0, false],
	"tidewell_bell": ["bell rings", 6.0, false],
	"zap": ["electric crackle", 8.0, false],
	"roar": ["engines roar", 6.0, false],
	"siren": ["siren", 6.0, false],
	"ship_alarm": ["ship's alarm", 6.0, false],
	"lift_off": ["rocket lifts off", 6.0, false],
	"lift_off_fails": ["engine fails", 4.0, false],
	"engine_cough": ["engine coughs", 4.0, false],
	"hull_scrape": ["hull scrapes", 4.0, false],
	"hull_flex": ["hull creaks", 6.0, false],
	"bay_release": ["docking clamps", 4.0, false],
	"ark_arrive": ["huge engines overhead", 6.0, false],
	"meteor_pass": ["meteor rushes past", 3.0, false],
	"engine_blast": ["engine explodes", 3.0, false],
	"dome_break": ["glass dome breaks", 3.0, false],
	"pod_door": ["pod door shuts", 3.0, false],
	"pod_crash": ["pod crashes", 3.0, false],
	"ice_crack": ["ice cracks", 4.0, false],
	"ice_groan": ["ice groans", 6.0, false],
	"anvil_pour": ["hot metal pours", 6.0, false],
	"groan": ["metal groans", 6.0, true],
	"bird": ["birds singing", 20.0, true],
	"chirp": ["birds singing", 20.0, true],
	"song": ["birds singing", 20.0, true],
	"quack": ["duck quacks", 12.0, true],
	"mew": ["cat mews", 12.0, true],
	"frog": ["frog croaks", 20.0, true],
	"clunk": ["machine working", 12.0, true],
	"thud": ["machine working", 12.0, true],
	"servo": ["machine working", 12.0, true],
	"hydraulic": ["machine working", 12.0, true],
	"steam": ["machine working", 12.0, true],
	"crunch": ["machine working", 12.0, true],
}
## Whatever a crew robot does (audio/crew_sounds.gd).
const ROBOT: Array = ["robot at work", 30.0, true]
const SIDES: Dictionary = {-1: "left", 1: "right", -2: "behind", 2: "ahead", 0: ""}
# l10n:end

static var _node: SoundCaptions
static var _last: Dictionary = {}  # caption -> when it was last shown (s)
## The last captions shown, newest last (tests, tools).
static var said: Array[String] = []

var _box: VBoxContainer
var _pending: PackedStringArray = []
var _seen: Array = []  # what the place was chosen for: [mode, screen size, own size]


## A sound just played (Audio.play). `at`: where it comes from, or INF.
static func heard(sound: String, tag: String = "", at: Vector3 = Vector3.INF) -> void:
	var c: Array = ROBOT if tag == "robot" else CAPTIONS.get(tag + ":" + sound, CAPTIONS.get(sound, []))
	if c.is_empty() or str(c[0]) == "":
		return
	var placed: bool = at != Vector3.INF
	if bool(c[2]) and not placed:
		return
	var side: String = ""
	if placed:
		var tree := Engine.get_main_loop() as SceneTree
		var cam: Camera3D = tree.root.get_camera_3d() if tree else null
		if cam == null or cam.global_position.distance_to(at) > NEAR_M:
			return
		side = side_of(cam.global_transform, at)
	var cap: String = c[0]
	var now: float = Time.get_ticks_msec() * 0.001
	if now - float(_last.get(cap, -1000.0)) < float(c[1]):
		return
	_last[cap] = now
	show_caption(text_for(cap, side))


## "[locator ping · left]".
static func text_for(cap: String, side: String) -> String:
	var t: String = TranslationServer.translate(cap)
	if side != "":
		t += " · " + TranslationServer.translate(side)
	return "[%s]" % t


## "left", "right", "behind", "ahead", or "" right on top of the camera. Pure.
static func side_of(cam: Transform3D, at: Vector3) -> String:
	var local: Vector3 = cam.affine_inverse() * at
	var flat := Vector2(local.x, local.z)
	if flat.length() < 2.0:
		return SIDES[0]
	if absf(flat.x) > absf(flat.y) * 0.7:
		return SIDES[1] if flat.x > 0.0 else SIDES[-1]
	return SIDES[-2] if flat.y > 0.0 else SIDES[2]


static func show_caption(text: String) -> void:
	said.append(text)
	if said.size() > 50:
		said.pop_front()
	if not is_instance_valid(_node):
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null or tree.root == null:
			return
		_node = SoundCaptions.new()
		tree.root.add_child.call_deferred(_node)
	_node._add(text)


## Captions on screen now (tests, audits).
static func shown() -> PackedStringArray:
	var out: PackedStringArray = []
	if is_instance_valid(_node) and _node._box:
		for row: Node in _node._box.get_children():
			out.append((row.get_child(0) as Label).text)
	return out


## Where a `box` goes on a `view`, clear of everything in `taken`: in play the right edge, half way
## down (else the left); in a film the top bar, across from the skip hint; over a menu the bottom
## edge. From there up and down in small steps to the first free place. Pure.
static func spot(view: Vector2, box: Vector2, taken: Array[Rect2], mode: Mode) -> Vector2:
	var pad := float(HudReadable.SAFE)
	var right := view.x - pad - box.x
	var middle := (view.x - box.x) * 0.5
	var y := view.y * 0.56 - box.y
	var columns: Array[float] = [right, pad]
	if mode == Mode.FILM:
		y = 20.0
		columns = [pad, right]
	elif mode == Mode.MENU:
		y = view.y - 6.0 - box.y
		columns = [middle, right, pad]
	for x: float in columns:
		for i: int in 28:
			var step := ceilf(i * 0.5) * (20.0 if i % 2 == 0 else -20.0)
			var r := Rect2(Vector2(x, y + step), box)
			if r.position.y < 4.0 or r.end.y > view.y - 4.0:
				continue
			if not taken.any(func(t: Rect2) -> bool: return t.grow(6.0).intersects(r)):
				return r.position
	return Vector2(columns[0], y)


func _ready() -> void:
	layer = 47  # over the menus and the films' black (StoryPause is 46)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.theme = UITheme.get_theme()
	_box.add_theme_constant_override("separation", 4)
	add_child(_box)
	for t: String in _pending:
		_add(t)
	_pending.clear()


func _add(text: String) -> void:
	if _box == null:
		_pending.append(text)
		return
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_SHRINK_END
	var band := Subtitles.backing_style(Settings.subtitle_backing)
	band.content_margin_left = 10
	band.content_margin_right = 10
	band.content_margin_top = 3
	band.content_margin_bottom = 4
	row.add_theme_stylebox_override("panel", band)
	var l := UITheme.label(text, ReadableUI.size_for(PX, Settings.MIN_FONT_PX, Settings.text_factor()), UITheme.CREAM)
	l.set_meta(&"a11y_text_fixed", true)  # sized here, like the message bar
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Subtitles.style_text(l, Settings.subtitle_backing)
	row.add_child(l)
	_box.add_child(row)
	while _box.get_child_count() > ROWS:
		var old := _box.get_child(0)
		_box.remove_child(old)
		old.queue_free()
	var tw := row.create_tween()
	tw.tween_interval(HOLD_S)
	tw.tween_property(row, "modulate:a", 0.0, FADE_S)
	tw.tween_callback(row.queue_free)
	_place()


func _process(_delta: float) -> void:
	if _box.get_child_count() > 0:
		_place()


func _place() -> void:
	var scene := get_tree().current_scene
	var photo: Variant = scene.get("photo") if scene else null
	visible = not (is_instance_valid(photo) and photo is PhotoMode and (photo as PhotoMode).is_open)  # never in a picture
	var view := _box.get_viewport_rect().size
	var own := _box.get_combined_minimum_size()
	_box.size = own
	var taken := _taken()
	var now: Array = [_mode(scene), view, own]
	var here := Rect2(_box.position, own)
	if now == _seen and not taken.any(func(t: Rect2) -> bool: return t.intersects(here)):
		return  # it moves only when it has to
	_seen = now
	_box.position = spot(view, own, taken, now[0]).round()


func _mode(scene: Node) -> Mode:
	var film: Variant = scene.get("intro") if scene else null
	if is_instance_valid(film) and film is Intro and (film as Intro).busy():
		return Mode.FILM
	var orbit: Variant = scene.get("orbit") if scene else null
	if get_tree().paused or (is_instance_valid(orbit) and orbit is SliceOrbit and (orbit as SliceOrbit).any_screen_open()):
		return Mode.MENU
	return Mode.FILM if Subtitles.scene_up() else Mode.PLAY


## Everything on screen it must not cover: the HUD's own list, or in a film the message bar alone.
func _taken() -> Array[Rect2]:
	var bar := Subtitles.current
	if not is_instance_valid(bar):
		return []
	var hud := bar.world.get("hud") as HUD if is_instance_valid(bar.world) else null
	if hud and hud.visible:
		return hud.guide_panels()
	var out: Array[Rect2] = []
	if bar.pill().is_visible_in_tree():
		out.append(bar.pill().get_global_rect())
	return out
