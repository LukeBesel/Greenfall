class_name VerdanceEnding
extends Node3D
## [g8film] The ending of this release: Verdance is awake, and the Cradle comes home to it.
## The opening film ends on WREN losing Lumi ("I will find you"); this is WREN finding him. A short
## letterboxed film in the live world (the robots keep working behind it), five shots:
##   1. look    behind Lumi on the pad: WREN asks him to look up;
##   2. light   a long lens on the sky: one light among the stars is moving;
##   3. descent wide, from the side: the ark comes down over the town, Lumi small in front of it;
##   4. face    close on Lumi, the ark's light on him;
##   5. home    high and wide: the ark at rest over the town; the title on a plate; fade to black.
## Then the numbers of this save (ui/ending_stats.gd), the credits, and the game carries on (the
## ark stays over the town, also on later loads: on_world_ready). Nothing here names another planet.
##
## [ending] With the other planets open (the game as it is now, Homeward.ends_here() false) the
## Cradle only comes home after all five worlds (story/homecoming.gd), so Verdance ends on its own
## film, the "onward" cut: Lumi looks up from the work; the yard as it was when the pod fell, wiped
## away by the yard as it is now, from the same spot; Verdance from the Cradle, brown turning green;
## Lumi again and the title. Then the numbers, the credits and a card that points at Ochre
## (ui/to_be_continued.gd open_next). story/ending_watch.gd starts it once 15% is clean and WREN has
## said her exit lines, at Landing Yard. How far it got is in the save (STEP): a game closed in the
## middle goes on from the same place on the next load, and nothing is shown twice.
##
## `VerdanceEnding.play(world)`; `playing` while the film owns the screen; `finished` when the game
## has the controls back; `seen()` after the Cradle's film, `onward_done()` after the onward one.
## Space / A pauses, Esc / B skips to the numbers. Dev: --verdance-ending[=S] plays it S seconds
## after the world is up (--close-planets for the Cradle's film); --ending-shots=PREFIX saves a
## picture of every step and quits; --ending-still=PREFIX renders the "before" picture's views.

signal finished

## True while the ending owns the screen.
static var playing: bool = false

const FLAG := "verdance_ending_seen"
## Where Lumi stood when it played ([x, y, z]): the ark is parked over that spot on later loads.
const FLAG_AT := "verdance_ending_at"
## [ending] What the save has behind it: "" nothing, then each of STEPS as it is finished.
const STEP := "verdance_end_step"
const STEPS: Array[String] = ["film", "stats", "credits", "done"]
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
## [ending] The onward cut: [part (its place in PARTS), second in that part, text, seconds].
const ONWARD_LINES: Array[Array] = [
	[0, 1.2, "Put the scoop down a moment, Lumi. Look around.", 4.4],
	[1, 0.8, "This is how the yard looked when you fell.", 4.2],
	[2, 1.0, "And this is what you made of it.", 3.6],
	[2, 6.4, "The seeds were only sleeping. You let the light in.", 4.6],
	[3, 0.8, "Every night we looked down and found no green.", 4.4],
	[3, 7.0, "Look at Verdance tonight.", 3.4],
	[4, 0.8, "Rest a little, Lumi. The next garden can wait.", 4.4],
]
const ONWARD_TITLE := "Verdance is growing again"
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
const ARK_SOUND_AT: float = 12.0  ## the ark's engines come in just before the wide shot of it
const TOTAL: float = 45.0

## [ending] The parts of the onward cut: [id, seconds, only at Landing Yard].
const PARTS: Array[Array] = [
	["look", 6.4, false],
	["before", 5.6, true],
	["now", 11.6, true],
	["space", 11.8, false],
	["rest", 11.0, false],
]
const WIPE_S: float = 3.4  ## the old yard is wiped away in the first seconds of "now"
const STILL := "res://ui/pictures/ending_before.png"
## The camera both yards are seen from, in the home pad's own metres: where it stands, what it
## looks at, and where it drifts to once the old yard is gone. The picture was rendered from here.
const YARD_CAM := Vector3(17.0, 7.5, 17.0)
const YARD_LOOK := Vector3(-6.0, 3.0, -8.0)
const YARD_RISE := Vector3(10.0, 14.0, 26.0)  # off the corner: the lamp mast there stood in the middle of the picture
const YARD_FOV: float = 58.0
## The first shot: the camera behind Lumi, in his own frame, and where it ends.
const LOOK_FROM := Vector3(1.3, 1.25, 4.6)
const LOOK_TO := Vector3(1.0, 1.15, 3.9)
const HOME_R: float = 45.0  ## Lumi counts as in the yard within this many metres of the pad

var world: Node
var onward: bool = false
var _look_b := Basis()  # the first shot's own heading (_look_side), unset until it is drawn
var _parts: Array[Array] = []  # [id, start, end]
var _lines: Array[Array] = LINES
var _title_at: float = TITLE_AT
var _fade_at: float = FADE_AT
var _total: float = TOTAL
var _pace: float = 1.0  # over 1: the whole film runs slower (pace_for)
var _stage: SpaceStage
var _stage_layer: CanvasLayer
var _globe: PlanetGlobe
var _still: TextureRect
var _hint: Label
var _pauser: StoryPause
var _wrapping: bool = false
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


static func seen() -> bool:
	return bool(GameState.flags.get(FLAG, false))


## The film has played, whichever ending this save got: the one that flies on to Ochre only leaves
## STEP behind, the closing one FLAG too. `flags` = a save's, else the running game's.
static func over(flags: Dictionary = GameState.flags) -> bool:
	return bool(flags.get(FLAG, false)) or str(flags.get(STEP, "")) != ""


## Plays the ending in `w` (the round world's scene). Returns the node, or null if one is playing.
static func play(w: Node) -> VerdanceEnding:
	if playing or w == null or other_story_busy(w):
		return null
	var e := VerdanceEnding.new()
	e.name = "VerdanceEnding"
	e.world = w
	e.onward = not Homeward.ends_here()
	w.add_child(e)
	return e


## [ending] The save's place in the ending ("" before the film is over).
static func step() -> String:
	return str(GameState.flags.get(STEP, ""))


static func onward_done() -> bool:
	return step() == STEPS[-1]


## The film is behind the player and something after it is still owed (the game was closed there).
static func owes_rest() -> bool:
	return step() in STEPS and not onward_done()


## Goes on after the film where a closed game left off: numbers, credits, card.
static func resume(w: Node) -> VerdanceEnding:
	if playing or w == null or not owes_rest() or other_story_busy(w):
		return null
	var e := VerdanceEnding.new()
	e.name = "VerdanceEnding"
	e.world = w
	e.onward = not Homeward.ends_here()
	e._restored = true  # no film: nothing to hand back
	w.add_child(e)
	return e


## How much slower the film runs so that every line is read before the next one and before the fade
## (`end`), when the player's lines stay longer (`stay` over 1). 1 as it was made.
static func pace_for(lines: Array[Array], end: float, stay: float) -> float:
	var pace: float = 1.0
	if stay <= 1.0:
		return pace
	for i: int in lines.size():
		var until: float = float(lines[i + 1][0]) if i + 1 < lines.size() else end
		var need: float = Subtitles.total_time(TranslationServer.translate(str(lines[i][1])), stay)
		pace = maxf(pace, need / maxf(until - float(lines[i][0]), 0.5))
	return pace


## [ending] The onward cut's timeline: parts [id, start, end], lines [second, text, seconds], and when it
## ends. Away from Landing Yard the two yard parts are left out.
static func onward_cut(at_yard: bool) -> Dictionary:
	var parts: Array[Array] = []
	var lines: Array[Array] = []
	var t: float = 0.0
	for i: int in PARTS.size():
		if bool(PARTS[i][2]) and not at_yard:
			continue
		for l: Array in ONWARD_LINES:
			if int(l[0]) == i:
				lines.append([t + float(l[1]), l[2], l[3]])
		parts.append([PARTS[i][0], t, t + float(PARTS[i][1])])
		t += float(PARTS[i][1])
	return {"parts": parts, "lines": lines, "total": t}


## Lumi is in the home yard (hub 0), where the two pictures of it can be shown.
static func in_yard(w: Node) -> bool:
	var os_: OrbitSites = OrbitSites.of(w) if w else null
	if os_ == null or os_.purpose == null or os_.purpose.site != 0 or (os_.hop and os_.hop.flying):
		return false
	var p: Node3D = w.get("patch") as Node3D
	return p != null and p.global_position.distance_to(yard_point(w, Vector3.ZERO)) <= HOME_R


## A point of the home pad (metres from its centre, y up) in the world.
static func yard_point(w: Node, local: Vector3) -> Vector3:
	var orb: SliceOrbit = w.get("orbit") as SliceOrbit
	return orb.globe.site_point(0, local) if orb and orb.globe else local


## True while another story scene owns the screen (the ending never starts over one).
static func other_story_busy(w: Node) -> bool:
	return StoryScene.busy(w)


## Call once when the world is up: the ark stands over the town again in a save that has seen the
## ending, and the dev flag starts the film.
static func on_world_ready(w: Node) -> void:
	if w == null:
		return
	var at: Variant = GameState.flags.get(FLAG_AT, null)
	if seen() and at is Array and (at as Array).size() == 3 and w.get_node_or_null("CradleParked") == null:
		park_ark(w, Vector3(float(at[0]), float(at[1]), float(at[2])))
	EndingWatch.attach(w)
	MuseumGuide.attach(w)
	WorldParcels.attach(w)
	LateWorks.attach(w)  # [late works] big things to buy late (systems/late/late_works.gd)
	if ["ending-still", "ending-shots", "ending-stage", "ending-close"].any(DevHooks.has):
		w.add_child((load("res://tools/ending_shots.gd") as GDScript).new())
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


## Every mark the game draws for the player that has no place in a picture: guides, target outlines,
## the frames of building spots and of the recycler's plate.
static func guide_marks(w: Node) -> Array[Node]:
	var out: Array[Node] = w.get_tree().get_nodes_in_group("guide_3d") + w.get_tree().get_nodes_in_group("film_hide")
	for n: Node in w.find_children("*", "Node3D", true, false):
		if n is BuildSpot or n.name == "DepositBorder" or n is CdFinds or n is PickupFx:  # the CD notice, the pickup ring
			out.append(n)
	return out


## Lumi's own frame: z points out of the back, so a camera at +z looks where Lumi looks.
static func facing(patch: Node3D) -> Basis:
	var up: Vector3 = patch.call("up")
	var ahead: Vector3 = (patch.call("forward") as Vector3).slide(up)
	if ahead.length() < 0.1:
		return patch.global_basis.orthonormalized()
	return Basis.looking_at(ahead.normalized(), up)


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
	if _restored:  # [ending] a resumed ending: the film is behind it
		_build_screen()
		_fade.color.a = 0.0
		_after_film()
		return
	playing = true
	# Every other story beat (memories, the Cradle's answers, WREN's queue) already waits while the
	# ark finale plays: the ending is that finale now, so it holds them off the same way. Found by a
	# rendered run: a memory scene started over the film and gave the screen back in the middle of it.
	BloomFinale.playing = true
	Subtitles.film_hold(true)  # toasts waiting or earned in these seconds are shown after the film
	process_mode = Node.PROCESS_MODE_PAUSABLE
	print("[ending] Verdance: %s" % ("onward" if onward else "the Cradle comes home"))
	var patch: Node3D = world.get("patch") as Node3D
	var motor: SphereMotor = patch.get("sphere_motor") as SphereMotor
	if motor != null:
		motor.hv = Vector3.ZERO  # every shot looks at this spot: from the boost or the sled he slid 8 to 100 m past it
	_c = patch.global_position
	_fb = BloomFinale.frame_at(world, _c)
	if onward:
		_fb = facing(patch)
		var cut: Dictionary = onward_cut(in_yard(world) and ResourceLoader.exists(STILL))
		_parts = cut["parts"]
		_lines = cut["lines"]
		_total = cut["total"]
		_title_at = _total - 5.8
		_fade_at = _total - 1.9
	_pace = pace_for(_lines, _fade_at, Subtitles.hold_now())
	_build_screen()
	if world.get("music") != null:
		world.music.set_cinematic(true)
	if world.get("hud"):
		world.hud.visible = false
	StoryScene.set_input(world, false)
	# Out of the picture: the objective's beam and outlines (the HUD is hidden, they are 3D).
	# They show themselves again every frame, so they are stopped as well as hidden.
	for n: Node in guide_marks(world):
		if n is Node3D:
			_hidden.append([n, (n as Node3D).visible, n.process_mode])
			n.process_mode = Node.PROCESS_MODE_DISABLED
			(n as Node3D).visible = false
			if n is Waypoint:  # stopped at full strength it came back over the credits for a second (beam audit): it fades in afresh
				n.set("_alpha", 0.0)
			var edge: Variant = n.get("arrow")  # the guide's arrow on the screen edge
			if edge is CanvasItem:
				(edge as CanvasItem).visible = false
			# Its badge is drawn on a layer of its own: it hung in the middle of every shot.
			for l: Node in n.get_children():
				if l is CanvasLayer:
					_hidden.append([l, (l as CanvasLayer).visible, l.process_mode])
					(l as CanvasLayer).visible = false
	if patch.get("cine_hold") != null:  # Lumi stands still and does not doze off
		patch.set("cine_hold", true)
	var sd: Variant = world.get("sky_director")
	if sd is SkyDirector and (sd as SkyDirector).sphere:
		_sky = sd
		_sky_spin = _sky.spin
		_sky_frozen = _sky.frozen
		_sky.frozen = true
		_sky.spin = _sky.phase_for(FILM_HOUR, _c)
	if onward:
		_build_onward()
	else:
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
		var cap: Node = DevHooks.tool("intro_capture").new()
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
	row.add_child(Inst.text(tr(ONWARD_TITLE).to_upper() if onward else "GREENFALL", 30 if onward else 36, Inst.CREAM, Inst.stencil()))
	plate.modulate.a = 0.0
	_title = plate
	_layer.add_child(plate)
	_layer.move_child(_fade, -1)  # the fade to black takes the plate with it
	_hint = UITheme.label("", 12, Color(1, 1, 1, 0.55))
	Settings.bind_text(_hint, func() -> String: return StoryPause.hint())
	_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hint.offset_left = -320
	_hint.offset_right = -24
	_hint.offset_top = 24
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	StoryPause.dress(_hint, 0.55)
	_hint.visible = not _restored
	_layer.add_child(_hint)
	_pauser = StoryPause.new()
	add_child(_pauser)


## [ending] The onward cut's own pictures: the old yard over the live one, and Verdance from space.
func _build_onward() -> void:
	if _parts.any(func(p: Array) -> bool: return p[0] == "before"):
		_still = TextureRect.new()
		_still.texture = load(STILL) as Texture2D
		_still.set_anchors_preset(Control.PRESET_FULL_RECT)
		_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = WIPE_CODE
		var m := ShaderMaterial.new()
		m.shader = sh
		_still.material = m
		_still.visible = false
		_layer.add_child(_still)
		_layer.move_child(_still, 0)  # under the bars
	_stage_layer = CanvasLayer.new()
	_stage_layer.layer = 2
	_stage_layer.visible = false
	add_child(_stage_layer)
	_stage = SpaceStage.new()
	_stage.orbit_only = true
	_stage_layer.add_child(_stage)
	_stage.set_live(false)
	_stage.planet.visible = false  # the whole globe instead of its limb
	_globe = PlanetGlobe.new()
	_globe.radius = 30.0
	_globe.position = Vector3(0, -8, -78)
	_globe.lod_fixed = 2
	_globe.spin_scale = 0.0 if Settings.reduced_motion else 0.4
	_stage.root_of("space").add_child(_globe)
	_globe.setup("verdance", 0.0)
	var suns: Dictionary = SolarSystem.suns_for("verdance", _stage.sun.global_basis.z)
	_globe.set_sun_dirs(suns["a"]["dir"], suns["b"]["dir"])
	_stage.ark.position = Vector3(27, 15, -62)
	_stage.ark.rotation = Vector3(0.05, -2.2, 0.0)
	_stage.ark.thrust = 0.2


## The old yard goes from left to right behind a soft edge.
const WIPE_CODE := """
shader_type canvas_item;
uniform float k = 0.0;
void fragment() {
	COLOR.a *= smoothstep(k - 0.14, k, SCREEN_UV.x);
}
"""


## The part playing at second `t`: [id, 0..1 through it, seconds into it].
func _part_at(t: float) -> Array:
	var p: Array = _parts[-1]
	for q: Array in _parts:
		if t >= float(q[1]) and t < float(q[2]):
			p = q
			break
	return [p[0], clampf((t - float(p[1])) / (float(p[2]) - float(p[1])), 0.0, 1.0), t - float(p[1])]


func _frame_onward(t: float) -> void:
	var now: Array = _part_at(t)
	var id: String = now[0]
	var u: float = now[1]
	var e: float = u * u * (3.0 - 2.0 * u)
	if Settings.reduced_motion:
		e = 0.5
	var in_space: bool = id == "space"
	if _stage_layer.visible != in_space:
		_stage_layer.visible = in_space
		_stage.set_live(in_space)
		get_viewport().disable_3d = in_space
	if _still:
		_still.visible = id == "before" or (id == "now" and float(now[2]) < WIPE_S)
		(_still.material as ShaderMaterial).set_shader_parameter("k", 0.0 if id == "before" else 1.14 * smoothstep(0.0, 1.0, float(now[2]) / WIPE_S))
	match id:
		"look":
			if _look_b == Basis():
				_look_b = _look_side()
			_aim(_clear(_c + _look_b * LOOK_FROM.lerp(LOOK_TO, e)), _c + _look_b * Vector3(0, 1.3, -8).lerp(Vector3(-1.0, 2.2, -14), e), _fb.y, lerpf(46.0, 42.0, e))
		"before", "now":
			var up: Vector3 = WorldUp.at(world, yard_point(world, Vector3.ZERO))
			var rise: float = 0.0
			if id == "now" and not Settings.reduced_motion:
				rise = smoothstep(WIPE_S, float(PARTS[2][1]), float(now[2]))
			_aim(yard_point(world, YARD_CAM.lerp(YARD_RISE, rise)), yard_point(world, YARD_LOOK), up, YARD_FOV)
		"space":
			_globe.set_restoration(globe_green() * smoothstep(0.38, 0.86, u))
			_stage.aim(Vector3(4, 5, 34).lerp(Vector3(2, 3.5, 25), e), Vector3(4, -2, -78).lerp(Vector3(6, 0.5, -78), e), 46.0)  # the whole ship stays inside the bars
		"rest":
			_aim(_clear(_c + _fb * Vector3(-0.35, 0.95, -2.3).lerp(Vector3(-1.2, 1.7, -4.8), e)), _c + _fb.y * lerpf(1.0, 1.25, e), _fb.y, lerpf(34.0, 44.0, e))
	var model: PatchModel = (world.get("patch") as Node).get("model") as PatchModel
	if model:
		model.set_happy(0.6 if id != "rest" else lerpf(0.6, 1.0, minf(1.0, u * 3.0)))
	# Short dips to black into and out of space, where the picture cannot match.
	var dip: float = 0.0
	for p: Array in _parts:
		if p[0] == "space":
			dip = maxf(1.0 - absf(t - float(p[1])) / 0.45, 1.0 - absf(t - float(p[2])) / 0.45)
	_title.modulate.a = smoothstep(_title_at, _title_at + 1.2, t)
	_fade.color.a = maxf(clampf(dip, 0.0, 1.0), smoothstep(_fade_at, _fade_at + 1.6, t))


## How green the globe gets: what is clean, and at least enough to see from the Cradle
## (story/homecoming.gd shows an awake world the same way).
static func globe_green() -> float:
	return clampf(maxf(Homeward.stored_pct(0), 0.4), 0.0, 1.0)


func _aim(at: Vector3, look: Vector3, up: Vector3, fov: float) -> void:
	_cam.global_position = at
	if not at.is_equal_approx(look):
		_cam.look_at(look, up)
	_cam.fov = fov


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


## The heading of the first shot: straight behind Lumi, or turned round him to the nearest side with
## room for the camera. (Where he lands in the yard the pod is right behind him: the film opened inside it.)
func _look_side() -> Basis:
	var space: PhysicsDirectSpaceState3D = _cam.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	var patch_n: Node = world.get("patch") as Node
	if patch_n is CollisionObject3D:
		q.exclude = [(patch_n as CollisionObject3D).get_rid()]
	for deg: float in [0.0, 35.0, -35.0, 70.0, -70.0, 105.0, -105.0, 140.0, -140.0, 180.0]:
		var b: Basis = Basis(_fb.y.normalized(), deg_to_rad(deg)) * _fb
		var free := true
		for k: float in [0.4, 0.6, 0.8, 1.0]:
			for end: Vector3 in [LOOK_FROM, LOOK_TO]:
				q.transform = Transform3D(Basis(), _c + b * Vector3(0, 1.2, 0).lerp(end, k))
				free = free and space.intersect_shape(q, 1).is_empty()
		if free:
			return b
	return _fb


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
	if onward:
		_frame_onward(t)
		return
	var k: float = descent_k(t)
	_ark.global_transform = Transform3D(_fb * Basis(Vector3.UP, lerpf(YAW_FLY, YAW_REST, smoothstep(0.3, 1.0, k))) * Basis().scaled(Vector3.ONE * ARK_SCALE), (_c + _fb * FAR).lerp(_park, k))
	_ark.thrust = lerpf(1.4, 0.25, k)
	_key_light.light_energy = 2.2 * smoothstep(0.55, 1.0, k)
	var i: int = shot_at(t)
	var s: Array = SHOTS[i]
	var t1: float = float(SHOTS[i + 1][1]) if i + 1 < SHOTS.size() else TOTAL
	var u: float = clampf((t - float(s[1])) / maxf(0.01, t1 - float(s[1])), 0.0, 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	if Settings.reduced_motion:
		e = 0.5  # each shot from one place, as in the film for going on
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
	delta /= _pace
	_t += delta
	if not onward and _t >= ARK_SOUND_AT and _t - delta < ARK_SOUND_AT:
		Audio.film_cue("ark_arrive", 1.0, -5.0)
	while _line_i < _lines.size() and _t >= float(_lines[_line_i][0]):
		_subs().queue_line(tr(str(_lines[_line_i][1])), "wren")
		_line_i += 1
	_frame(minf(_t, _total))
	if _t >= _total:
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


func _input(event: InputEvent) -> void:
	if _restored:
		return
	if StoryPause.is_pause_event(event):
		get_viewport().set_input_as_handled()
		_pauser.toggle()
	elif StoryPause.is_skip_event(event):
		get_viewport().set_input_as_handled()
		if _t >= 1.0:
			_pauser.set_paused(false)
			_skipped = true
			Audio.stop_film_cues()
			_end()
	elif (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		get_viewport().set_input_as_handled()  # the world's keys (Codex, map, bench) do nothing behind the film


func _end() -> void:
	if _restored:
		return
	_fade.color.a = 1.0  # the hour goes back under black
	if _skipped:
		_subs().clear()  # WREN does not talk on over the numbers
	_restore()
	if not onward:
		GameState.flags[FLAG] = true
		if not (GameState.flags.get(FLAG_AT) is Array):  # a replay leaves the ark where it first parked
			GameState.flags[FLAG_AT] = [_c.x, _c.y, _c.z]
	print("[ending] film done%s" % (" (skipped)" if _skipped else ""))
	if not onward_done():  # a dev replay on a finished save shows everything again but owes nothing
		_reach("film")
	_after_film()


## Marks a step as behind the player and writes the save, so a closed game goes on from here.
func _reach(id: String) -> void:
	GameState.flags[STEP] = id
	SaveManager.save_game()


## The numbers, the credits and (with a planet to fly to) the card, each once; then the game. The
## game stands still under them, the HUD is away, and every step is saved as it closes.
func _after_film() -> void:
	_wrapping = true
	BloomFinale.wrapping_up = true  # no other story moment or end card starts in between
	var tree: SceneTree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	Audio.film_plays = true  # the ending's music goes on under the numbers, the title and the card
	tree.paused = true
	EventBus.ui_modal_changed.emit(true)
	_set_world_input(false)
	var from: int = STEPS.find(step()) if not onward_done() else 0
	create_tween().tween_property(_fade, "color:a", 0.0, 0.8)
	if from < STEPS.find("stats"):
		var numbers: EndingStats = EndingStats.open(self)
		# Black comes up behind the fading numbers, so the yard does not show before the title.
		numbers.closing.connect(func() -> void: create_tween().tween_property(_fade, "color:a", 1.0, 0.2))
		await numbers.closed
		_fade.color.a = 1.0
		_reach("stats")
	if from < STEPS.find("credits"):
		if not onward:  # the roll at the end of all five worlds is still to come
			GameState.flags["credits_seen"] = true
		var roll: CreditsRoll = CreditsRoll.play(world, _fade.color.a >= 1.0)
		_fade.color.a = 0.0  # the title's own black is over it now
		await roll.finished
		_reach("credits")
	var to_map: bool = false
	if onward and Homeward.current_planet() == 0 and Homeward.planet_open(1) and Homeward.world_of(1) < 0:
		var card := ToBeContinued.new()
		add_child(card)
		card.open_next(1)
		to_map = await card.answered
	_reach(STEPS[-1])
	_give_back()
	print("[ending] done, the game goes on")
	if not onward:
		EventBus.toast.emit(tr(AFTER_TOAST), "story")
	finished.emit()
	if to_map:
		var d: HomewardDirector = HomewardDirector.of(world)
		if d and d.map:
			d.map.open_map()
	queue_free()


## `pointer`: the mouse goes back to the camera too. The numbers and the card show the pointer and
## nothing took it away again: it lay on the picture until a click, for good on a controller.
## Not when the world itself is going (the title screen wants the pointer).
func _give_back(pointer: bool = true) -> void:
	if not _wrapping:
		return
	_wrapping = false
	BloomFinale.wrapping_up = false
	Audio.film_plays = false
	if is_inside_tree():
		get_tree().paused = false
	_set_world_input(true, pointer)
	EventBus.ui_modal_changed.emit(false)


func _set_world_input(on: bool, pointer: bool = false) -> void:
	if not is_instance_valid(world):
		return
	if world.get("hud"):
		world.hud.visible = on
	var orb: SliceOrbit = world.get("orbit") as SliceOrbit
	if orb == null:
		return
	if on and pointer and is_instance_valid(orb.crews):
		orb.on_modal_closed()  # the controls and the pointer, as every closed screen does
	else:
		orb.set_input(on)


func _restore() -> void:
	if _restored:
		return
	_restored = true
	playing = false
	BloomFinale.playing = false
	Subtitles.film_hold(false)
	if _ark and is_instance_valid(_ark):
		_ark.global_transform = Transform3D(_fb * Basis(Vector3.UP, YAW_REST) * Basis().scaled(Vector3.ONE * ARK_SCALE), _park)
		_ark.thrust = 0.25
	if _stage_layer and is_instance_valid(_stage_layer):
		_stage_layer.queue_free()
		if is_inside_tree():
			get_viewport().disable_3d = false
	if _still:
		_still.visible = false
	_hint.visible = false
	for r: ColorRect in _bars:
		r.visible = false
	_title.visible = false
	for h: Array in _hidden:
		if is_instance_valid(h[0]):
			(h[0] as Node).process_mode = h[2]
			(h[0] as Node).set("visible", h[1])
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
	StoryScene.set_input(world, true)
	if patch and patch.get("cine_hold") != null:
		patch.set("cine_hold", false)
	if world.get("music") != null:
		world.music.set_cinematic(false)


func _exit_tree() -> void:
	if playing and not _restored:
		get_viewport().disable_3d = false
		_restore()
	_give_back(false)
