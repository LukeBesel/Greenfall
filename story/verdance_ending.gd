class_name VerdanceEnding
extends Node3D
## [g8film] The ending of this release: Verdance is awake, and the Cradle comes home to it.
## The opening film ends on WREN losing Lumi ("I will find you"); this is her finding him. A short
## letterboxed film in the live world (the robots keep working behind it), five shots:
##   1. look    behind Lumi on the pad: WREN asks him to look up;
##   2. light   a long lens on the sky: one light among the stars is moving;
##   3. descent wide, from the side: the ark comes down over the town, Lumi small in front of it;
##   4. face    close on Lumi, the ark's light on him;
##   5. home    high and wide: the ark at rest over the town; the title on a plate; fade to black.
## Then the credits roll once and the game carries on (the ark stays over the town, also on later
## loads: on_world_ready). Space / A pauses (StoryPause), Esc / B skips to the end. Nothing here
## names another planet.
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
const PARK := Vector3(-10.0, 44.0, -90.0)
## Low over the far horizon: it crosses the sky toward the town, it does not drop from overhead.
const FAR := Vector3(-520.0, 190.0, -900.0)
## The film is lit by the hour before sunset wherever the planet's clock stands (0.5 = noon,
## 0.75 = sunset); the clock goes back to where it was under the fade to black.
const FILM_HOUR: float = 0.728  # was 0.71: on a clean planet (no haze) that still read as midday
const ARK_SCALE: float = 1.6
## The ark flies toward its own -Z. It comes in nose toward the town and swings broadside to Lumi
## as it stops (yaw round the local up, in the film's frame).
const YAW_FLY: float = -2.58
const YAW_REST: float = -1.75
## The ark starts down at this second and is at rest at this one.
const DESCENT := Vector2(7.0, 33.0)

# l10n:begin
## WREN's lines: [second, text, seconds on screen].
const LINES: Array[Array] = [
	[1.2, "Lumi. Put the scoop down a moment. Look up.", 4.2],
	[8.0, "That is me, Lumi. The engines took a long time to mend.", 4.8],
	[14.0, "There is green down there now. Enough to come home to.", 4.6],
	[19.4, "For three hundred years nothing grew. Then you fell.", 4.8],
	[26.0, "The Settlers are waking. They will see what you did.", 4.8],
	[33.4, "Welcome home, Lumi.", 3.6],
]
const AFTER_TOAST := "The Cradle is home. You can keep cleaning Verdance for as long as you like."
# l10n:end

## The shots: [id, start second, camera from, camera to, look from, look to, fov from, fov to].
## Camera offsets are from Lumi in the film's frame (-z = toward where the ark comes to rest).
## A look of "ark" follows the ship; "mid" looks half way between Lumi and the ship, "low" a
## third of the way (Lumi stays in the bottom of the frame).
const SHOTS: Array[Array] = [
	["look", 0.0, Vector3(1.3, 1.25, 4.6), Vector3(1.0, 1.15, 3.9), Vector3(0, 1.3, -8), Vector3(-2, 4.0, -20), 46.0, 42.0],
	["light", 6.5, Vector3(0.7, 7.0, 2.6), Vector3(0.7, 7.0, 2.6), "ark", "ark", 22.0, 20.0],  # from over the yard's signs and lamps
	["descent", 13.0, Vector3(6.0, 1.2, 7.0), Vector3(5.0, 1.1, 6.0), "low", "low", 60.0, 58.0],
	["face", 24.0, Vector3(-0.35, 0.95, -2.3), Vector3(-0.25, 0.98, -1.9), Vector3(0, 0.98, 0), Vector3(0, 1.0, 0), 34.0, 31.0],
	["home", 31.0, Vector3(5.0, 4.5, 13.0), Vector3(6.0, 6.0, 16.0), "mid", "mid", 58.0, 56.0],
]
## The title comes up on a plate over the last shot (the real town, the ark at rest) once WREN has
## said her last line, and goes out with the picture. (It stood on black after the fade; the
## integrator and the art director asked for it over the frame, on the screens' plate: ui/inst.gd.)
const TITLE_AT: float = 37.4
const FADE_AT: float = 41.8
const TOTAL: float = 45.0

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
var _title: Control
var _line_i: int = 0
var _restored: bool = false
var _skipped: bool = false
var _key_light: OmniLight3D
var _hidden: Array[Array] = []  # [node, was visible, its process mode]
var _sky: SkyDirector
var _sky_spin: float = 0.0
var _sky_frozen: bool = false
var _pauser: StoryPause  # [GF-040] Space / A holds the film, as in the opening
var _hint: Label
var rewatching: bool = false  # GF-040: a Codex rewatch (writes nothing)


static func seen() -> bool:
	return bool(GameState.flags.get(FLAG, false))


## Plays the ending in `w` (the round world's scene). Returns the node, or null if one is playing.
static func play(w: Node) -> VerdanceEnding:
	if playing or w == null or other_story_busy(w):
		return null
	var e := VerdanceEnding.new()
	e.name = "VerdanceEnding"
	e.world = w
	w.add_child(e)
	return e


## GF-040: watch the ending again (Codex) once it has played. The same film at Lumi's spot, but
## it writes nothing: no flag, no credits, no toast, and the ark goes back where the first
## showing left it.
static func rewatch(w: Node) -> VerdanceEnding:
	if not seen() or playing or w == null or other_story_busy(w):
		return null
	var e := VerdanceEnding.new()
	e.name = "VerdanceEnding"
	e.world = w
	e.rewatching = true
	w.add_child(e)
	return e


## True while another story scene owns the screen (the ending never starts over one).
static func other_story_busy(w: Node) -> bool:
	if BloomFinale.playing or CradleAnswers.playing or Homecoming.playing:
		return true
	var cc: Node = w.get_node_or_null("CoreCharge")
	if cc != null and bool(cc.get("_busy")):
		return true
	var film: Variant = w.get("intro")
	return film is Intro and (film as Intro).running


## Call once when the world is up: the ark stands over the town again in a save that has seen the
## ending, and the dev flag starts the film.
static func on_world_ready(w: Node) -> void:
	if w == null:
		return
	var at: Variant = GameState.flags.get(FLAG_AT, null)
	if seen() and at is Array and (at as Array).size() == 3 and w.get_node_or_null("CradleParked") == null:
		park_ark(w, Vector3(float(at[0]), float(at[1]), float(at[2])))
	if DevHooks.has("verdance-ending"):
		_dev_start(w, maxf(0.5, DevHooks.get_f("verdance-ending", 3.0)))


static func _dev_start(w: Node, after_s: float) -> void:
	while is_instance_valid(w) and Loader.busy():
		await w.get_tree().process_frame
	if not is_instance_valid(w):
		return
	await w.get_tree().create_timer(after_s).timeout
	while is_instance_valid(w) and other_story_busy(w):  # e.g. a memory scene a dev flag set off
		await w.get_tree().create_timer(1.0).timeout
	if is_instance_valid(w):
		play(w)


## The ark at rest over the town.
static func park_ark(w: Node, c: Vector3) -> CradleShip:
	var old: Node = w.get_node_or_null("CradleParked")
	if old:
		old.free()
	var ark := CradleShip.new()
	ark.name = "CradleParked"
	w.add_child(ark)
	var fb: Basis = BloomFinale.frame_at(w, c)
	ark.global_transform = Transform3D(fb * Basis(Vector3.UP, YAW_REST) * Basis().scaled(Vector3.ONE * ARK_SCALE), c + fb * PARK)
	ark.thrust = 0.25
	return ark


func _ready() -> void:
	playing = true
	# Every other story beat (memories, the Cradle's answers, WREN's queue) already waits while the
	# ark finale plays: the ending is that finale now, so it holds them off the same way. Found by a
	# rendered run: a memory scene started over the film and gave the screen back in the middle of it.
	BloomFinale.playing = true
	Subtitles.film_hold(true)  # toasts waiting or earned in these seconds are shown after the film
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
	# Out of the picture: the objective's beam and outlines (the HUD is hidden, they are 3D).
	# They show themselves again every frame, so they are stopped as well as hidden.
	for n: Node in get_tree().get_nodes_in_group("guide_3d") + get_tree().get_nodes_in_group("film_hide"):
		if n is Node3D:
			_hidden.append([n, (n as Node3D).visible, n.process_mode])
			n.process_mode = Node.PROCESS_MODE_DISABLED
			(n as Node3D).visible = false
			if n is Waypoint:  # stopped at full strength it came back over the credits for a second (beam audit): it fades in afresh
				n.set("_alpha", 0.0)
			var edge: Variant = n.get("arrow")  # the guide's arrow on the screen edge
			if edge is CanvasItem:
				(edge as CanvasItem).visible = false
	if patch.get("cine_hold") != null:  # Lumi stands still and does not doze off
		patch.set("cine_hold", true)
	var sd: Variant = world.get("sky_director")
	if sd is SkyDirector and (sd as SkyDirector).sphere:
		_sky = sd
		_sky_spin = _sky.spin
		_sky_frozen = _sky.frozen
		_sky.frozen = true
		_sky.spin = _sky.phase_for(FILM_HOUR, _c)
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
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)
	# [GF-040] The same corner hint and pause card as the opening film and the memories (Cine).
	var hint := UITheme.label("", 12, Color(1, 1, 1, 0.45))
	Settings.bind_text(hint, func() -> String: return StoryPause.hint())
	hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hint.offset_left = -260
	hint.offset_top = 24
	_layer.add_child(hint)
	_hint = hint
	_pauser = StoryPause.new()
	add_child(_pauser)
	# The title plate, lower left, above the bottom bar: graphite, one orange band, stencil caps.
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", Inst.panel(14))
	plate.anchor_top = 1.0
	plate.anchor_bottom = 1.0
	plate.offset_left = 56.0
	plate.offset_top = -70.0 - 48.0 - 64.0
	plate.offset_bottom = -70.0 - 48.0
	plate.grow_horizontal = Control.GROW_DIRECTION_END
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	plate.add_child(row)
	var band := ColorRect.new()
	band.color = Inst.ORANGE
	band.custom_minimum_size = Vector2(10, 36)
	row.add_child(band)
	row.add_child(Inst.text("GREENFALL", 36, Inst.CREAM, Inst.stencil()))
	plate.modulate.a = 0.0
	_title = plate
	_layer.add_child(plate)
	_layer.move_child(_fade, -1)  # the fade to black takes the plate with it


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
	return lumi_head.lerp(_ark.global_position, 0.35 if str(v) == "low" else 0.5)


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
	_ark.global_transform = Transform3D(_fb * Basis(Vector3.UP, lerpf(YAW_FLY, YAW_REST, smoothstep(0.3, 1.0, k))) * Basis().scaled(Vector3.ONE * ARK_SCALE), (_c + _fb * FAR).lerp(_park, k))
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
	_title.modulate.a = smoothstep(TITLE_AT, TITLE_AT + 1.2, t)
	_fade.color.a = smoothstep(FADE_AT, FADE_AT + 1.8, t)


func _process(delta: float) -> void:
	if _restored:
		return
	_t += delta
	while _line_i < LINES.size() and _t >= float(LINES[_line_i][0]):
		_subs().queue_line(tr(str(LINES[_line_i][1])), "wren")
		_line_i += 1
	_frame(minf(_t, TOTAL))
	if _t >= TOTAL:
		_end()


## The game's subtitle bar (straight to it, as the opening film does: WREN's own signal gate would
## drop the lines in a save with no signal tower), or one of the film's own.
func _subs() -> Subtitles:
	if Subtitles.current and is_instance_valid(Subtitles.current):
		return Subtitles.current
	var sub := Subtitles.new()
	sub.world = world
	add_child(sub)
	return sub


func _unhandled_input(event: InputEvent) -> void:
	if _restored:
		return
	if StoryPause.is_pause_event(event):
		get_viewport().set_input_as_handled()
		_pauser.toggle()
		return
	if _t < 1.0:
		return
	if StoryPause.is_skip_event(event):
		_pauser.set_paused(false)
		_skipped = true
		get_viewport().set_input_as_handled()
		_end()


func _end() -> void:
	if _restored:
		return
	_fade.color.a = 1.0  # the hour goes back under black
	_restore()
	if rewatching:
		var at: Variant = GameState.flags.get(FLAG_AT, null)
		if at is Array and (at as Array).size() == 3:
			park_ark(world, Vector3(float(at[0]), float(at[1]), float(at[2])))
		print("[ending] rewatch done")
		create_tween().tween_property(_fade, "color:a", 0.0, 1.2)
		finished.emit()
		await get_tree().create_timer(1.4).timeout
		queue_free()
		return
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
	if _pauser and is_instance_valid(_pauser):
		_pauser.set_paused(false)
	playing = false
	BloomFinale.playing = false
	Subtitles.film_hold(false)
	_ark.global_transform = Transform3D(_fb * Basis(Vector3.UP, YAW_REST) * Basis().scaled(Vector3.ONE * ARK_SCALE), _park)
	_ark.thrust = 0.25
	for r: ColorRect in _bars:
		r.visible = false
	_title.visible = false
	_hint.visible = false
	for h: Array in _hidden:
		if is_instance_valid(h[0]):
			(h[0] as Node).process_mode = h[2]
			(h[0] as Node3D).visible = h[1]
	_hidden.clear()
	if _sky and is_instance_valid(_sky):  # the planet's clock goes on from where it stood
		_sky.spin = _sky_spin
		_sky.frozen = _sky_frozen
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
	if patch and patch.get("cine_hold") != null:
		patch.set("cine_hold", false)
	if world.get("music") != null:
		world.music.set_cinematic(false)


func _exit_tree() -> void:
	if playing and not _restored:
		_restore()
