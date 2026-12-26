extends Node
## [anvil-finish] Anvil's finish moment shown over the running game (AnvilFinish.hook, called by
## systems/homeward_director.gd through planet/planets/anvil/hooks.gd once Anvil is 100% clean).
## The film (finish_scene.gd) plays in a SubViewport with a world of its own, full screen under the
## letterbox of the game's story films (story/cine.gd, as the Cradle's films use it with their
## stage): the HUD is hidden, Lumi's controls and the camera are held, the music is down, toasts
## wait, Space / A pauses and Esc / B skips, and the closing line is the game's own subtitle line.
## The game world is not drawn behind it but keeps running (robots work on). Nothing is saved or
## changed: the director marks the moment as given when `finished` arrives, so a quit in the
## middle plays it again on the next load.
##   fade to black 0.4 s -> the set is built under the black, a piece a frame, and each shot is
##   drawn there once so that no cut waits for a shader -> fade in 0.9 s -> 45 s film ->
##   the last picture holds while the line is up -> fade to black 0.6 s -> the game fades back in.
## `finished` is emitted once, when the game has its screen and controls back (or when the world
## is left: then nobody is listening any more).

signal finished

const FADE_IN_S: float = 0.9
const FADE_OUT_S: float = 0.6
## The last picture stays this long after the film's end at most, while the line is still up.
const HOLD_MAX_S: float = 1.6
## Over everything the world itself puts up (HUD 5, a base's title card 6, tooltips 12, the planet's
## arrival card 14: ui/world_banner.gd), under the menus (18 and up), the letterbox (40) and the
## subtitle line (45). The film stood on 2, and a card that was up stayed on top of it.
const STAGE_LAYER: int = 15
## The film's sound cues (AnvilFinish.CUES) -> the recorded sound each one plays (data/sound_files.json).
## No entry, no sound: the furnace's roar falls away by itself after the tap closes, and the wide
## shot and the line belong to the planet's music. A sound the game does not have is left out.
const SOUNDS: Dictionary = {
	"furnace_bed": "anvil_furnace",
	"pour_start": "anvil_pour",
	"pour_pool": "anvil_quench",
	"cooling": "anvil_cooling",
	"first_green": "anvil_shoots",
	"last_smoke": "anvil_air",
	"sky_clears": "anvil_birds",
	"ingot": "anvil_ring",
}

var world: Node
var ctx: Dictionary = {}
var film: AnvilFinish
## True from the first black frame until the game has the screen back.
var playing: bool = false
var over: bool = false

var _cine: Cine
var _layer: CanvasLayer
var _vp: SubViewport
var _duck_t: float = 0.0


func _ready() -> void:
	# Not in this frame: the director connects to `finished` after the hook has returned.
	_run.call_deferred()


func _process(delta: float) -> void:
	if not playing:
		return
	_duck_t -= delta
	if _duck_t <= 0.0:  # the music stays down for as long as the film is up
		_duck_t = 2.0
		Audio.duck(4.0, self)


func _run() -> void:
	if over or not is_inside_tree():
		return
	playing = true
	print("[anvil-finish] the moment starts (planet %s, base %s)" % [str(ctx.get("planet", "anvil")), str(ctx.get("site", "?"))])
	_cine = Cine.new()
	_cine.world = world
	add_child(_cine)
	_cine.begin()
	StoryScene.stand_still(world)
	_cine.fade_to(1.0, 0.35)
	if not await _cine.hold(0.4):
		_open()
		while not film.stands and not _cine.skipped:
			await _cine.frame
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		# The set's first pictures, one of every shot, are drawn under the black.
		# The last evening's lamps too: they come on late in its shot.
		var at: Array = AnvilFinish.SHOTS.map(func(s: Array) -> float: return float(s[1]) + 2.0)
		for t: float in at + [AnvilFinish.DURATION, float(at[0])]:
			if _cine.skipped:
				break
			film.seek(t)
			await _cine.frame
	if not _cine.skipped:
		film.line.connect(_on_line)
		film.cue.connect(_on_cue)
		film.play()
		_cine.fade_to(0.0, FADE_IN_S)
		while not film.done and not _cine.skipped:
			await _cine.frame
		if not _cine.skipped:
			var subs: Subtitles = Subtitles.current
			var held: float = 0.0
			while held < HOLD_MAX_S * Subtitles.hold_now() and not _cine.skipped and is_instance_valid(subs) and subs.is_busy():
				await _cine.frame
				held += get_process_delta_time()
		_cine.fade_to(1.0, FADE_OUT_S)
		await StoryScene.wait(self, FADE_OUT_S + 0.05)
	_close()  # also when it was skipped while the set was still being built
	Audio.end_duck(self)
	await _cine.end()  # hands the camera, HUD and controls back and fades the game in
	_cine = null
	_done()


## The film's own viewport and world, full screen under the letterbox.
func _open() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "FinishStage"
	_layer.layer = STAGE_LAYER
	add_child(_layer)
	var box := SubViewportContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(box)
	_vp = SubViewport.new()
	_vp.world_3d = World3D.new()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED  # until the set stands (_run)
	_vp.handle_input_locally = false
	_vp.gui_disable_input = true
	_vp.scaling_3d_scale = get_viewport().scaling_3d_scale
	box.add_child(_vp)
	var set_root := Node3D.new()
	set_root.name = "FinishSet"
	_vp.add_child(set_root)
	film = AnvilFinish.build(set_root, {"caption": false, "in_pieces": true})
	film.raise()
	get_viewport().disable_3d = true  # the world behind is not drawn (it keeps running)


func _close() -> void:
	if is_inside_tree():
		get_viewport().disable_3d = false
	if _layer and is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	_vp = null
	film = null


func _on_line(text: String) -> void:
	if _cine and not _cine.skipped:
		_cine.caption(text)


## A skip ends the sounds (story/cine.gd, Audio.stop_film_cues) and a pause holds them (StoryPause),
## as in every story film; the film runs on under the fade of a skip, so no new one starts then.
func _on_cue(id: String, _at_s: float) -> void:
	var sound: String = str(SOUNDS.get(id, ""))
	if sound == "" or _cine == null or _cine.skipped or not Audio.has_sound(sound):
		return
	Audio.film_cue(sound, 1.0, 0.0)


func _done() -> void:
	if over:
		return
	over = true
	playing = false
	print("[anvil-finish] the moment is over")
	finished.emit()
	queue_free()


func _exit_tree() -> void:
	# The world was left in the middle (a quit, a flight): give the screen back; the director
	# still owes the moment, so it plays again on the next load.
	if playing and not over:
		playing = false
		Audio.end_duck(self)
		if Audio.is_inside_tree():
			Audio.stop_film_cues()
		if _layer != null:
			get_viewport().disable_3d = false
