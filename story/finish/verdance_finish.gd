class_name VerdanceFinish
extends Node
## [verdance-finish] Verdance's film at 100%: the lights on the Wend. The river at Bellford as Lumi
## found it, dead and dark, with one small blue light under his pod. Then the same view now: green
## banks, clear water, and window after window coming on along both of them, out from where he
## stands, each one upside down in the river. Last the whole town from over the bridge.
## Called through planet/planets/verdance/hooks.gd by systems/homeward_director.gd. The picture is a
## set of its own (verdance_finish_set.gd) in a SubViewport with a world of its own, under the
## letterbox of the game's story films (story/cine.gd): the HUD, the controls, the camera and the
## music go down and come back, Space / A pauses, Esc / B skips. The game runs on behind it, not
## drawn. Nothing is saved or changed here: the director notes the film as seen when `finished`
## comes, so a quit in the middle plays it again.
##   fade to black 0.4 s -> the set is built under the black -> 42 s film -> fade -> the game.
## Dev, in the game: --fresh --orbit --no-intro --all-tech --planet-restore=3 (the director's own flag).
## Without the game: story/finish/verdance_finish_preview.tscn (its flags stand in its script).

signal finished

const FADE_IN_S: float = 1.2
const FADE_OUT_S: float = 0.9
const HOLD_MAX_S: float = 3.0
## The director stops waiting after 60 s (HomewardDirector.FINISH_MAX_S). A machine that draws the
## film slower than its clock ends it here, and never under the letter.
const LONGEST_S: float = 54.0
## Over the world's own cards (up to 14), under the menus (18), the letterbox (40), subtitles (45).
const STAGE_LAYER: int = 15

# l10n:begin
const LINES: Array[String] = [
	"The night you fell, there was one light on this river.",
	"Tonight I tried to count them, Lumi. I lost count.",
]
# l10n:end

var world: Node
var ctx: Dictionary = {}
var film: VerdanceFinishSet
var t: float = 0.0
## True from the first black frame until the game has its screen back.
var playing: bool = false
var over: bool = false

var _cine: Cine
var _layer: CanvasLayer
var _vp: SubViewport
var _still: TextureRect
var _duck_t: float = 0.0
var _ran_s: float = 0.0
var _cue_i: int = 0
var _line_i: int = 0


## planet_hooks "finish". Null when nobody is there to see it: the director goes straight on.
static func hook(p_world: Node, p_ctx: Dictionary) -> Node:
	if not is_instance_valid(p_ctx.get("lumi")):
		return null
	var show := VerdanceFinish.new()
	show.name = "VerdanceFinishShow"
	show.world = p_world
	show.ctx = p_ctx
	p_world.add_child(show)
	return show


func _ready() -> void:
	# Not in this frame: the director connects to `finished` after the hook has returned.
	_run.call_deferred()


func _process(delta: float) -> void:
	if not playing:
		return
	_ran_s += delta
	if film != null and film.ready_to_show and t >= float(film.cfg["music_from"]):
		if _duck_t > -900.0:  # the last shot belongs to the planet's own music
			_duck_t = -999.0
			Audio.end_duck(self)
		return
	_duck_t -= delta
	if _duck_t <= 0.0:  # the music stays down for as long as the film is up
		_duck_t = 2.0
		Audio.duck(4.0, self)


func _run() -> void:
	if over or not is_inside_tree():
		return
	playing = true
	print("[verdance-finish] the film starts")
	_cine = Cine.new()
	_cine.world = world
	add_child(_cine)
	_cine.begin()
	StoryScene.stand_still(world)
	_cine.fade_to(1.0, 0.35)
	if not await _cine.hold(0.4):
		_open()
		var t0: int = Time.get_ticks_msec()
		await film.build(_cine.frame)
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for i: int in 3:  # the first pictures are slow: they are drawn under the black
			await _cine.frame
		print("[verdance-finish] set up in %d ms" % (Time.get_ticks_msec() - t0))
		_cine.fade_to(0.0, FADE_IN_S)
		await _play()
		_cine.fade_to(1.0, FADE_OUT_S)
		await StoryScene.wait(self, FADE_OUT_S + 0.05)
		_close()
	Audio.end_duck(self)
	await _cine.end()  # gives back the camera, HUD and controls and fades the game in
	_cine = null
	_done()


func _play() -> void:
	var end: float = float(film.cfg["end"])
	var turn: float = float(film.cfg["turn"])
	t = 0.0
	while t < end and not _cine.skipped and _ran_s < LONGEST_S:
		await _cine.frame
		# A slow frame must not jump the film; get_process_delta_time is 0 while it is paused.
		var next: float = minf(t + minf(get_process_delta_time(), 0.25), end)
		if t < turn and next >= turn:
			_hold_picture()
		t = next
		film.apply(t)
		_fade_still(turn)
		_say_and_sound()
	var subs: Subtitles = Subtitles.current
	var held: float = 0.0
	while held < HOLD_MAX_S and not _cine.skipped and is_instance_valid(subs) and subs.is_busy():
		await _cine.frame
		held += get_process_delta_time()


## The dead river's last picture stays over the living one and melts away: the same camera, so
## nothing but the river changes.
func _hold_picture() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var img: Image = _vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	_still.texture = ImageTexture.create_from_image(img)
	_still.modulate.a = 1.0
	_still.visible = true


func _fade_still(turn: float) -> void:
	if not _still.visible:
		return
	var k: float = (t - turn) / float(film.cfg["dissolve_s"])
	_still.modulate.a = 1.0 - smoothstep(0.0, 1.0, k)
	if k >= 1.0:
		_still.visible = false
		_still.texture = null


func _say_and_sound() -> void:
	if _cine.skipped:
		return
	var lines: Array = film.cfg["lines"]
	while _line_i < lines.size() and t >= float(lines[_line_i][0]):
		Subtitles.say(tr(LINES[int(lines[_line_i][1])]), "wren")
		_line_i += 1
	var cues: Array = film.cfg["cues"]
	while _cue_i < cues.size() and t >= float(cues[_cue_i][0]):
		var c: Array = cues[_cue_i]
		_cue_i += 1
		var id: String = str(c[1])
		if id.begins_with("sting:"):
			Audio.music_sting(id.trim_prefix("sting:"))
		elif Audio.has_sound(id):
			Audio.film_cue(id, float(c[2]), float(c[3]))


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
	film = VerdanceFinishSet.new()
	film.name = "FinishSet"
	_vp.add_child(film)
	_still = TextureRect.new()
	_still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still.visible = false
	_layer.add_child(_still)
	get_viewport().disable_3d = true  # the world behind is not drawn (it keeps running)


func _close() -> void:
	if is_inside_tree():
		get_viewport().disable_3d = false
	if _layer and is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	_vp = null
	film = null


func _done() -> void:
	if over:
		return
	over = true
	playing = false
	print("[verdance-finish] the film is over")
	finished.emit()
	queue_free()


func _exit_tree() -> void:
	# The world was left in the middle (a quit, a flight): give the screen back. The director still
	# owes the film, so it plays on the next load.
	if playing and not over:
		playing = false
		Audio.end_duck(self)
		if Audio.is_inside_tree():
			Audio.stop_film_cues()
		if _layer != null:
			get_viewport().disable_3d = false
