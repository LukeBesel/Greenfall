extends Node
## [tw-finish] Tidewell at 100% clean: the film shown over the running game. Six pictures, no words
## (WREN's three lines come after it: sea_lines.gd): the north quay as it was found; the same view as the
## clean tide comes in and the mangroves grow up; the reef under it taking its colour back; a turtle and a
## longback; the lighthouse and the towns answering each other across the sea at dusk; Lumi on the quay
## under the grown mangroves. What is in them: finish_set.gd. When: finish.json.
##
## Called by planet/planets/tidewell/hooks.gd:
##   static func finish(world: Node, ctx: Dictionary) -> Node:
##       return load("res://planet/planets/tidewell/finish_film.gd").play(world, ctx)
## The set's numbers are worked out on a worker while the game plays on; then the picture goes to black
## (story/cine.gd: letterbox, pause with Space / A, skip with Esc / B; HUD, controls, camera and music are
## held and handed back), the set is raised under the black in a world of its own, and the film plays
## full screen. The game's own world is not drawn meanwhile, and nothing in it is changed or saved.
## `finished` is emitted once, when the game has its screen back: played through, skipped, or at once
## when there is nothing to play in. It is not emitted when the tree goes away under the film; the
## director then plays it again on the next load.
## Dev: tools/tw_finish_stills.gd (the set alone), tools/tw_finish_preview.gd (--tw-finish, in the game).

signal finished

const DIR := "res://planet/planets/tidewell/"
const FilmSet := preload("res://planet/planets/tidewell/finish_set.gd")
const BUSY_WAIT_S: float = 7.0  ## how long the film waits for another story picture to end
## Over everything the world puts up itself, under the menus and the letterbox (anvil/finish_show.gd).
const STAGE_LAYER: int = 15

## True while the film owns the screen.
static var playing: bool = false
## The film that is being made ready or is playing (else null).
static var current: Node = null

var world: Node
var ctx: Dictionary = {}
## "prep" the game plays on, "film" on screen, "after" handing back, "done".
var stage: String = "prep"
var skipped: bool = false
var emitted: int = 0  ## how often `finished` went out (never more than once)
var film_set: FilmSet

var _t: float = 0.0
var _d: Dictionary = {}
var _task: int = -1
var _data: Dictionary = {}
var _cine: Cine
var _layer: CanvasLayer
var _view: Viewport
var _duck_t: float = 0.0


## Plays the film in `w` (the round world's scene). Always returns a node with `finished`: the one
## already playing if there is one.
static func play(w: Node, p_ctx: Dictionary = {}) -> Node:
	if current != null and is_instance_valid(current) and not current.is_queued_for_deletion() and str(current.get("stage")) in ["prep", "film"]:
		return current
	var f: Node = (load(DIR + "finish_film.gd") as GDScript).new()
	f.name = "TidewellFinish"
	f.set("world", w)
	f.set("ctx", p_ctx)
	current = f
	var host: Node = w if is_instance_valid(w) and w.is_inside_tree() else (Engine.get_main_loop() as SceneTree).root
	host.add_child(f)
	return f


## The film's numbers (planet/planets/tidewell/finish.json).
static func data() -> Dictionary:
	return FilmSet.read()


func _ready() -> void:
	_d = data()
	if not is_instance_valid(world) or not world.is_inside_tree() or (_d.get("shots", []) as Array).is_empty():
		print("[tw-finish] nothing to play in: finished")
		_finish_empty.call_deferred()
		return
	print("[tw-finish] prepare")
	var low: bool = Settings.quality <= Settings.Quality.LOW
	_task = WorkerThreadPool.add_task(func() -> void: _data = FilmSet.make_data(low))


func _finish_empty() -> void:
	stage = "done"
	_emit()
	queue_free()


func _emit() -> void:
	if emitted == 0:
		emitted += 1
		finished.emit()


## True until the game has the screen back (tools/intro_capture.gd asks).
func busy() -> bool:
	return stage in ["prep", "film"]


var _waited: float = 0.0
var _dip: ColorRect


func _process(delta: float) -> void:
	if stage == "prep":
		if _task >= 0:
			if not WorkerThreadPool.is_task_completed(_task):
				return
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
		_waited += delta
		if not StoryScene.busy(world) or _waited >= BUSY_WAIT_S:
			_run()
	elif stage == "film":
		_duck_t -= delta
		if _duck_t <= 0.0:  # the music stays down for as long as the film is up
			_duck_t = 2.0
			Audio.duck(4.0, self)


func _run() -> void:
	stage = "film"
	playing = true
	var total: float = float(_d["total_s"])
	var fade: Dictionary = _d["fade"]
	_cine = Cine.new()
	_cine.world = world
	add_child(_cine)
	_cine.begin()
	StoryScene.stand_still(world)
	_cine.fade_to(1.0, 0.35)
	if not await _cine.hold(0.4):
		_open()
		await film_set.build(_data, func() -> void: await _cine.frame)
		_data = {}
		(film_set.get_parent() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
		film_set.camera.current = true
		for i: int in 3:  # its first pictures are drawn under the black
			await _cine.frame
		if DevHooks.has("intro-frames"):  # dev: the film as pictures (tools/intro_capture.gd)
			var cap: Node = DevHooks.tool("intro_capture").new()
			cap.intro = self
			add_child(cap)
		print("[tw-finish] film: %d shots, %.1f s%s" % [(_d["shots"] as Array).size(), total, ", Low" if Settings.quality <= Settings.Quality.LOW else ""])
		_cine.fade_to(0.0, float(fade["in_s"]))
		_beats(-1.0, 0.0)
		while _t < total and not _cine.skipped:
			await _cine.frame
			var before: float = _t
			_t = minf(_t + get_process_delta_time(), total)
			if _t > before and not _cine.skipped:
				_beats(before, _t)
				film_set.seek(_t)
				_dip.color.a = dip_at(_d, _t)
		skipped = _cine.skipped
		if skipped:
			_cine.fade_to(1.0, 0.4)
			await _wait(0.45)
		_close()
	skipped = _cine.skipped
	Audio.end_duck(self)
	stage = "after"
	await _cine.end()  # hands the camera, HUD and controls back and fades the game in
	print("[tw-finish] film done%s" % (" (skipped)" if skipped else ""))
	print("[tw-finish] finished")
	stage = "done"
	playing = false
	if current == self:
		current = null
	_emit()
	queue_free()


## Seconds under a black screen, on the film's own frames: a wait on the tree would wake a film that is gone.
func _wait(s: float) -> void:
	var w: float = 0.0
	while w < s:
		await _cine.frame
		w += get_process_delta_time()


## What falls between two seconds: the sounds, and the last fade.
func _beats(before: float, now: float) -> void:
	var fade: Dictionary = _d["fade"]
	for s: Array in _d["shots"]:
		var at: float = float(s[1])
		if _crossed(before, now, at):
			print("[tw-finish] %5.1f s  %s" % [at, str(s[0])])
	if _crossed(before, now, float(_d["total_s"]) - float(fade["out_s"])):
		_cine.fade_to(1.0, float(fade["out_s"]) * 0.95)
	var snd: Dictionary = _d["sound"]
	for c: Array in snd["cues"]:
		if _crossed(before, now, float(c[0])) and Audio.has_sound(str(c[1])):
			Audio.film_cue(str(c[1]), 1.0, 0.0)
	if _crossed(before, now, float(snd["sting_s"])) and str(snd["sting"]) != "":
		Audio.music_sting(str(snd["sting"]))


## How black second `at` is: a dip where time or place jumps. Read off the clock, not started as a fade, so
## one long frame over a cut cannot leave the screen dark.
static func dip_at(d: Dictionary, at: float) -> float:
	var cut: float = float(d["fade"]["cut_s"])
	var k: float = 0.0
	for s: Array in d["shots"]:
		if str(s[0]) in (d["dips"] as Array):
			var by: float = at - float(s[1])
			k = maxf(k, smoothstep(-cut, -cut * 0.1, by) if by < 0.0 else 1.0 - smoothstep(0.0, cut * 1.8, by))
	return k


static func _crossed(before: float, now: float, at: float) -> bool:
	return before < at and now >= at


## The film's own view and world, full screen under the letterbox.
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
	_dip = ColorRect.new()
	_dip.color = Color(0, 0, 0, 0)
	_dip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_dip)
	_view = get_viewport()
	var vp := SubViewport.new()
	vp.world_3d = World3D.new()
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED  # until the set stands (_run)
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	vp.scaling_3d_scale = _view.scaling_3d_scale
	vp.screen_space_aa = _view.screen_space_aa
	box.add_child(vp)
	film_set = FilmSet.new()
	film_set.name = "FinishSet"
	vp.add_child(film_set)
	_view.disable_3d = true  # the world behind is not drawn (it keeps running)


func _close() -> void:
	if is_instance_valid(_view):
		_view.disable_3d = false
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	film_set = null


## The world was left in the middle (a quit, a flight): give the screen back. Cine does the rest.
func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if stage in ["film", "after"]:
		playing = false
		Audio.end_duck(self)
		Audio.stop_film_cues()
		if is_instance_valid(_view):
			_view.disable_3d = false
	if current == self:
		current = null
