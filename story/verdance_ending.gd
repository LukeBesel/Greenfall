class_name VerdanceEnding
extends Node3D
## [g8film] The ending of this release: Verdance is awake, and the Cradle comes home to it.
## The opening film ends on WREN losing Lumi ("I will find you"); this is her finding him. A short
## letterboxed film in the live world (the robots keep working behind it), five shots:
##   1. look    behind Lumi on the pad: WREN asks him to look up;
##   2. light   a long lens on the sky: one light among the stars is moving;
##   3. descent wide, from the side: the ark comes down over the town, Lumi small in front of it;
##   4. face    close on Lumi, the ark's light on him;
##   5. home    high and wide: the ark at rest over the town; the title; fade out.
## Then the credits roll once and the game carries on (the ark stays over the town, also on later
## loads: on_world_ready). Esc / B skips to the end. Nothing here names another planet.
##
## Hook for the travel track: `VerdanceEnding.play(world)` where the "to be continued" card used
## to open; `VerdanceEnding.playing` while it owns the screen; `finished` when the game has the
## controls back; `VerdanceEnding.seen()` afterwards. Dev: --verdance-ending[=S] plays it S seconds
## after the world is up (add --intro-frames=DIR --fixed-fps 10 in a rendered run to save frames).

signal finished

## True while the ending owns the screen.
static var playing: bool = false

const FLAG := "verdance_ending_seen"
## Where Lumi stood when it played ([x, y, z]): the ark is parked over that spot on later loads.
const FLAG_AT := "verdance_ending_at"
## Where the ark comes to rest, from Lumi (x right, y up, -z ahead), and where it comes from.
const PARK := Vector3(-10.0, 58.0, -84.0)
const FAR := Vector3(-260.0, 520.0, -700.0)
const ARK_SCALE: float = 1.6
## The ark starts down at this second and is at rest at this one.
const DESCENT := Vector2(7.0, 33.0)

# l10n:begin
## WREN's lines: [second, text, seconds on screen].
const LINES: Array[Array] = [
	[1.2, "Lumi. Put the scoop down a moment. Look up.", 4.2],
	[8.0, "That light is me. The engines took a long time to mend.", 4.8],
	[14.0, "There is green down there now. Enough to come home to.", 4.6],
	[19.4, "Three hundred years I saw nothing grow. Then you fell with one tray of seedlings.", 5.6],
	[26.0, "The Settlers are waking. The first thing they will see is what you did.", 5.2],
	[33.4, "Welcome home, Lumi.", 3.6],
]
const AFTER_TOAST := "The Cradle is home. Verdance is yours to keep cleaning for as long as you like."
# l10n:end

## The shots: [id, start second, camera from, camera to, look from, look to, fov from, fov to].
## Camera offsets are from Lumi in the film's frame (-z = toward where the ark comes to rest).
## A look of "ark" follows the ship; "mid" looks between Lumi and the ship.
const SHOTS: Array[Array] = [
	["look", 0.0, Vector3(1.3, 1.25, 4.6), Vector3(1.0, 1.15, 3.9), Vector3(0, 1.3, -8), Vector3(0, 5.0, -20), 46.0, 42.0],
	["light", 6.5, Vector3(0.7, 0.9, 2.6), Vector3(0.7, 0.9, 2.6), "ark", "ark", 22.0, 17.0],
	["descent", 13.0, Vector3(9.5, 1.5, 6.5), Vector3(8.0, 1.4, 5.5), "mid", "mid", 58.0, 54.0],
	["face", 24.0, Vector3(-0.35, 0.95, -2.3), Vector3(-0.25, 0.98, -1.9), Vector3(0, 0.98, 0), Vector3(0, 1.0, 0), 34.0, 31.0],
	["home", 31.0, Vector3(15.0, 13.0, 24.0), Vector3(18.0, 17.0, 30.0), "mid", "mid", 52.0, 50.0],
]
const TITLE_AT: float = 36.5
const FADE_AT: float = 40.5
const TOTAL: float = 43.0

var world: Node
var _t: float = 0.0
var _fb := Basis()
var _c := Vector3.ZERO
var _cam: Camera3D
var _prev_cam: Camera3D
var _ark: CradleShip
var _park := Vector3.ZERO
var _layer: CanvasLayer
var _bars: Array[ColorRect] = []
var _fade: ColorRect
var _title: Label
var _line_i: int = 0
var _restored: bool = false
var _skipped: bool = false
var _key_light: OmniLight3D


static func seen() -> bool:
	return bool(GameState.flags.get(FLAG, false))


## Plays the ending in `w` (the round world's scene). Returns the node, or null if one is playing.
static func play(w: Node) -> VerdanceEnding:
	if playing or w == null:
		return null
	var e := VerdanceEnding.new()
	e.name = "VerdanceEnding"
	e.world = w
	w.add_child(e)
	return e


## Call once when the world is up: the ark stands over the town again in a save that has seen the
## ending, and the dev flag starts the film.
static func on_world_ready(w: Node) -> void:
	if w == null:
		return
	var at: Variant = GameState.flags.get(FLAG_AT, null)
	if seen() and at is Array and (at as Array).size() == 3 and w.get_node_or_null("CradleParked") == null:
		park_ark(w, Vector3(float(at[0]), float(at[1]), float(at[2])))
	if DevHooks.has("verdance-ending"):
		w.get_tree().create_timer(maxf(0.5, DevHooks.get_f("verdance-ending", 3.0))).timeout.connect(func() -> void:
			if is_instance_valid(w):
				play(w))


## The ark at rest over the town.
static func park_ark(w: Node, c: Vector3) -> CradleShip:
	var old: Node = w.get_node_or_null("CradleParked")
	if old:
		old.free()
	var ark := CradleShip.new()
	ark.name = "CradleParked"
	w.add_child(ark)
	var fb: Basis = BloomFinale.frame_at(w, c)
	ark.global_transform = Transform3D(fb * Basis(Vector3.UP, 0.5) * Basis().scaled(Vector3.ONE * ARK_SCALE), c + fb * PARK)
	ark.thrust = 0.25
	return ark


func _ready() -> void:
	playing = true
	process_mode = Node.PROCESS_MODE_PAUSABLE
	print("[ending] Verdance: the Cradle comes home")
	var patch: Node3D = world.get("patch") as Node3D
	_c = patch.global_position
	_fb = BloomFinale.frame_at(world, _c)
	_build_screen()
	if world.get("music") != null:
		world.music.set_cinematic(true)
	if world.get("hud"):
		world.hud.visible = false
	if world.get("cam"):
		world.cam.input_enabled = false
	if patch.get("input") is PlayerInput:
		(patch.get("input") as PlayerInput).enabled = false
	_ark = park_ark(world, _c)
	_park = _ark.global_position
	_ark.global_position = _c + _fb * FAR
	_ark.thrust = 1.4
	# The ship's own light on the pad as it comes over: a soft warm key from where it will rest.
	_key_light = OmniLight3D.new()
	_key_light.light_color = Color(1.0, 0.93, 0.82)
	_key_light.light_energy = 0.0
	_key_light.omni_range = 60.0
	_key_light.shadow_enabled = false
	add_child(_key_light)
	_key_light.global_position = _c + _fb * Vector3(-3.0, 14.0, -12.0)
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.far = 4000.0
	_cam.near = 0.08
	world.add_child(_cam)
	_cam.current = true
	_frame(0.0)
	Audio.music_sting("first_sprout")
	if DevHooks.has("intro-frames"):  # dev: the film as a frame sequence (tools/intro_capture.gd)
		var cap := IntroCapture.new()
		cap.intro = self
		add_child(cap)


## True until the game has the screen back (tools/intro_capture.gd asks).
func busy() -> bool:
	return not _restored


func _build_screen() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 25
	add_child(_layer)
	for top: bool in [true, false]:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.anchor_right = 1.0
		r.anchor_top = 0.0 if top else 1.0
		r.anchor_bottom = 0.0 if top else 1.0
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(r)
		_bars.append(r)
		create_tween().tween_property(r, "offset_bottom" if top else "offset_top", 70.0 if top else -70.0, 0.8)
	_title = UITheme.label("GREENFALL", 44, Color(0.96, 0.95, 0.9))
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.offset_bottom = -150.0
	_title.modulate.a = 0.0
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_title)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)


## Second `t` of the film: where the ark is (0 far .. 1 at rest).
static func descent_k(t: float) -> float:
	var k: float = clampf((t - DESCENT.x) / (DESCENT.y - DESCENT.x), 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 2.6)  # fast while far, settling slowly


## The shot playing at second `t` (its index in SHOTS).
static func shot_at(t: float) -> int:
	var i: int = 0
	for k: int in SHOTS.size():
		if t >= float(SHOTS[k][1]):
			i = k
	return i


func _look_point(v: Variant, lumi_head: Vector3) -> Vector3:
	if v is Vector3:
		return _c + _fb * (v as Vector3)
	if str(v) == "ark":
		return _ark.global_position
	return lumi_head.lerp(_ark.global_position, 0.5)


## The camera pulled in to just before the first collider between Lumi and where it wants to stand.
func _clear(want: Vector3) -> Vector3:
	var from: Vector3 = _c + _fb.y * 1.0
	var dir: Vector3 = (want - from).normalized()
	var space: PhysicsDirectSpaceState3D = _cam.get_world_3d().direct_space_state
	var near_d: float = INF
	var ex: Array[RID] = []
	var patch_n: Node = world.get("patch") as Node
	if patch_n is CollisionObject3D:
		ex.append((patch_n as CollisionObject3D).get_rid())
	for pair: Array in [[from + dir * 0.6, want], [want, from + dir * 0.6]]:
		var q := PhysicsRayQueryParameters3D.create(pair[0], pair[1])
		q.exclude = ex
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			near_d = minf(near_d, from.distance_to(hit["position"] as Vector3))
	if near_d == INF:
		return want
	return from + dir * maxf(1.6, near_d - 0.4)


func _frame(t: float) -> void:
	var k: float = descent_k(t)
	_ark.global_position = (_c + _fb * FAR).lerp(_park, k)
	_ark.thrust = lerpf(1.4, 0.25, k)
	_key_light.light_energy = 2.2 * smoothstep(0.55, 1.0, k)
	var i: int = shot_at(t)
	var s: Array = SHOTS[i]
	var t1: float = float(SHOTS[i + 1][1]) if i + 1 < SHOTS.size() else TOTAL
	var u: float = clampf((t - float(s[1])) / maxf(0.01, t1 - float(s[1])), 0.0, 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	var head: Vector3 = _c + _fb.y * 1.0
	var pos: Vector3 = _clear(_c + _fb * (s[2] as Vector3).lerp(s[3] as Vector3, e))
	var look: Vector3 = _look_point(s[4], head).lerp(_look_point(s[5], head), e)
	_cam.global_position = pos
	if not pos.is_equal_approx(look):
		_cam.look_at(look, _fb.y)
	_cam.fov = lerpf(float(s[6]), float(s[7]), e)
	var model: PatchModel = (world.get("patch") as Node).get("model") as PatchModel
	if model:
		model.look_toward(_ark.global_position if t > 2.6 else null)
		model.set_happy(lerpf(0.5, 1.0, smoothstep(20.0, 27.0, t)))
	_title.modulate.a = smoothstep(TITLE_AT, TITLE_AT + 1.6, t) * (1.0 - smoothstep(FADE_AT + 0.6, FADE_AT + 2.0, t))
	_fade.color.a = smoothstep(FADE_AT, FADE_AT + 2.0, t)


func _process(delta: float) -> void:
	if _restored:
		return
	_t += delta
	while _line_i < LINES.size() and _t >= float(LINES[_line_i][0]):
		var wr: Variant = world.get("wren")
		if wr != null and (wr as Object).has_signal("line_started"):
			(wr as Object).emit_signal("line_started", tr(str(LINES[_line_i][1])), 2)
		_line_i += 1
	_frame(minf(_t, TOTAL))
	if _t >= TOTAL:
		_end()


func _unhandled_input(event: InputEvent) -> void:
	if _restored or _t < 1.0:
		return
	if StoryPause.is_skip_event(event):
		_skipped = true
		get_viewport().set_input_as_handled()
		_end()


func _end() -> void:
	if _restored:
		return
	_restore()
	GameState.flags[FLAG] = true
	GameState.flags[FLAG_AT] = [_c.x, _c.y, _c.z]
	print("[ending] done%s" % (" (skipped)" if _skipped else ""))
	if not GameState.flags.get("credits_seen", false) and not _skipped:
		GameState.flags["credits_seen"] = true
		var roll: CreditsRoll = CreditsRoll.play(world)
		await roll.finished
	create_tween().tween_property(_fade, "color:a", 0.0, 1.2)
	EventBus.toast.emit(tr(AFTER_TOAST), "story")
	finished.emit()
	await get_tree().create_timer(1.4).timeout
	queue_free()


func _restore() -> void:
	if _restored:
		return
	_restored = true
	playing = false
	_ark.global_position = _park
	_ark.thrust = 0.25
	for r: ColorRect in _bars:
		r.visible = false
	_title.visible = false
	if _key_light and is_instance_valid(_key_light):
		_key_light.queue_free()
	var patch: Node = world.get("patch") as Node
	var model: PatchModel = patch.get("model") as PatchModel if patch else null
	if model:
		model.look_toward(null)
		model.set_happy(0.5)
	if _prev_cam and is_instance_valid(_prev_cam):
		_prev_cam.current = true
	if _cam and is_instance_valid(_cam):
		_cam.queue_free()
	_cam = null
	if world.get("hud"):
		world.hud.visible = true
	if world.get("cam"):
		world.cam.input_enabled = true
	if patch and patch.get("input") is PlayerInput:
		(patch.get("input") as PlayerInput).enabled = true
	if world.get("music") != null:
		world.music.set_cinematic(false)


func _exit_tree() -> void:
	if playing and not _restored:
		_restore()
