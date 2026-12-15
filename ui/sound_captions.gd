class_name SoundCaptions
extends CanvasLayer
## [a11y] Sound captions (Settings.sound_captions, Accessibility > Subtitles; off by default):
## a short note for a sound that matters, "[locator ping · left]", so a player who can't hear it
## still gets what it says. ChatGPT's accessibility review (PR 83): "Add an optional caption layer
## with a source and direction where needed, especially for the buried-part locator, machinery
## ready cues, and sound-only events."
## Fed from Audio.play (one line there): only the sounds in CAPTIONS are captioned, each no more
## often than its gap, so footsteps, clicks and reward chimes (which always come with something on
## screen) never fill the corner. A sound from a place in the world (Audio.play_at) names the side
## it comes from. At most ROWS notes at once, each fading after HOLD_S, at the left edge in the
## lower half of the screen: never on the message bar, the prompt or the corner cards.

const ROWS: int = 3
const HOLD_S: float = 3.2
const FADE_S: float = 0.4
## A placed sound farther than this from the camera is not captioned (too far to matter).
const NEAR_M: float = 30.0

## sound -> [caption (tr), gap s, placed only]. "placed only": captioned only when it comes from a
## place in the world (a machine's clunk is a machine; the same clunk in a menu is not).
# l10n:begin
const CAPTIONS: Dictionary = {
	"detector": ["locator ping", 2.0, false],
	"bench_on": ["workbench hums awake", 4.0, false],
	"robot_start": ["robot starts up", 4.0, false],
	"roar": ["engines roar", 6.0, false],
	"siren": ["siren", 6.0, false],
	"phone_ring": ["phone ringing", 6.0, false],
	"tv_static": ["TV static", 8.0, false],
	"charge": ["Juno charging", 4.0, false],
	"error": ["error tone", 3.0, false],
	"buzz": ["buzz", 3.0, false],
	"groan": ["metal groans", 6.0, true],
	"bird": ["birds singing", 20.0, true],
	"chirp": ["birds singing", 20.0, true],
	"quack": ["duck quacks", 12.0, true],
	"mew": ["cat mews", 12.0, true],
	"clunk": ["machine working", 12.0, true],
	"thud": ["machine working", 12.0, true],
	"servo": ["machine working", 12.0, true],
	"hydraulic": ["machine working", 12.0, true],
	"steam": ["machine working", 12.0, true],
	"crunch": ["machine working", 12.0, true],
}
# l10n:end

static var _node: SoundCaptions
## caption -> last time shown (s).
static var _last: Dictionary = {}
## Every caption shown, newest last (tests, tools/clarity_log.gd).
static var said: Array[String] = []

var _box: VBoxContainer


## A sound just played (Audio.play). `at`: where it comes from, or INF.
static func heard(sound: String, _tag: String = "", at: Vector3 = Vector3.INF) -> void:
	var c: Variant = CAPTIONS.get(sound)
	if c == null:
		return
	var placed: bool = at != Vector3.INF
	if bool(c[2]) and not placed:
		return
	var side: String = ""
	if placed:
		var cam: Camera3D = _camera()
		if cam == null or cam.global_position.distance_to(at) > NEAR_M:
			return
		side = side_of(cam.global_transform, at)
	var cap: String = str(c[0])
	var now: float = Time.get_ticks_msec() * 0.001
	if now - float(_last.get(cap, -1000.0)) < float(c[1]):
		return
	_last[cap] = now
	show_caption(text_for(cap, side))


## "[locator ping · left]". Pure apart from tr.
static func text_for(cap: String, side: String) -> String:
	var t: String = TranslationServer.translate(cap)
	if side != "":
		t += " · " + TranslationServer.translate(side)
	return "[%s]" % t


## "left", "right", "behind", "ahead" or "" (right on top of the camera). Pure.
static func side_of(cam: Transform3D, at: Vector3) -> String:
	var local: Vector3 = cam.affine_inverse() * at
	var flat := Vector2(local.x, local.z)
	if flat.length() < 2.0:
		return ""
	if absf(flat.x) > absf(flat.y) * 0.7:
		return "right" if flat.x > 0.0 else "left"  # l10n
	return "behind" if flat.y > 0.0 else "ahead"  # l10n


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
		_node._pending.append(text)
		return
	_node._add(text)


static func _camera() -> Camera3D:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_viewport().get_camera_3d()


var _pending: PackedStringArray = []


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	add_child(root)
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 4)
	_box.anchor_top = 0.56
	_box.anchor_bottom = 0.56
	_box.offset_left = HudReadable.SAFE
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_box)
	for t: String in _pending:
		_add(t)
	_pending.clear()


func _add(text: String) -> void:
	if _box == null:
		_pending.append(text)
		return
	var l := UITheme.label(text, roundi(15 * Settings.text_scale), UITheme.CREAM)
	Subtitles.style_text(l, Settings.subtitle_backing)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(l)
	while _box.get_child_count() > ROWS:
		var old := _box.get_child(0)
		_box.remove_child(old)
		old.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(HOLD_S)
	tw.tween_property(l, "modulate:a", 0.0, FADE_S)
	tw.tween_callback(l.queue_free)


## Captions on screen now (tests, audits).
static func shown() -> PackedStringArray:
	var out: PackedStringArray = []
	if is_instance_valid(_node) and _node._box:
		for l: Node in _node._box.get_children():
			if l is Label and not l.is_queued_for_deletion():
				out.append((l as Label).text)
	return out
