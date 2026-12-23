class_name BehindFilm
extends Node
## A first start with the opening film: what the world needs from the graphics card is made while the film's
## space scenes play (more than a minute), not behind the loading screen. They have a stage of their own and
## never draw the world. The loading screen waits only for the shaders and for what the film shows.
## The film may not cut to the world, and a skip may not show it, before `ready_now`; Intro asks hold().
## Continue, a start without the film, and a start whose pipelines are known: as before, ShaderPreheat.run().

const NOTE_S: float = 0.6  # a wait this short needs no word

## A film is coming, and the world's pipelines wait for it. From ShaderPreheat.run() to the first world shot.
static var on: bool = false

var ready_now: bool = false
var _note: Label
var _asked_s: float = -1.0
var _longest: int = 0
var _last: int = 0


## `film`: the opening film will play after this load.
static func choose(film: bool) -> void:
	on = film and not DevHooks.has("no-behind-film")


## The film's first picture is up. Null: nothing was left for it to hide.
static func begin(film: Node) -> BehindFilm:
	if not on:
		return null
	var b := BehindFilm.new()
	b.name = "BehindFilm"
	film.add_child(b)
	return b


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # also while the film is paused
	_make()


func _make() -> void:
	var t0: int = Time.get_ticks_msec()
	_last = t0
	# The rehearsal drew every scene of the film, and the engine then builds a shorter, faster shader for each
	# thing it drew. Those first: until they are there, the film is drawn with the long general ones.
	await ShaderPreheat._settled()
	var own: int = _short_ones()
	var t_own: int = Time.get_ticks_msec()
	await ShaderPreheat.make_world()
	var t1: int = Time.get_ticks_msec()
	await _ask_world()
	if DevHooks.has("load-report"):
		print("[behind-film] the film's %d short shaders after %d ms, %d more while the world's were made" % [own, t_own - t0, _short_ones() - own])
		print("[behind-film] pipelines in %d ms, the world's own in %d ms, longest gap between two pictures %d ms" % [t1 - t_own, Time.get_ticks_msec() - t1, _longest])
	on = false
	ready_now = true


static func _short_ones() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)


## What the list does not have: a view of the world that shows nothing makes the engine ask for all of it.
func _ask_world() -> void:
	var ask := SubViewport.new()
	ask.size = Vector2i(64, 64)
	ask.world_3d = get_viewport().find_world_3d()
	var cam := Camera3D.new()
	cam.cull_mask = 0
	ask.add_child(cam)
	add_child(ask)
	ask.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i: int in 2:  # a frame to ask, one to hand the work out
		await get_tree().process_frame
	await ShaderPreheat._settled()
	ask.queue_free()


## True while the film must stay where it is. After a moment it says why.
func hold(real_s: float) -> bool:
	if ready_now:
		if _note:
			_note.get_parent().queue_free()
			_note = null
		return false
	_asked_s = maxf(_asked_s, 0.0) + real_s
	if _asked_s > NOTE_S and _note == null:
		_say()
	return true


func _say() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 45
	add_child(layer)
	_note = UITheme.label(tr("The first start takes longer. After that it is quick."), 16, Color(1, 1, 1, 0.85))
	_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_note.position.y -= 90.0
	layer.add_child(_note)


func _exit_tree() -> void:
	on = false


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	_longest = maxi(_longest, now - _last)
	_last = now
