extends Node3D
## What a planet's film at 100% still has to compile when it starts, and its slowest frames, without playing the
## planet:
##   godot --path . --rendering-driver vulkan res://tools/film_start.tscn -- --film=anvil [--no-rehearsal] --quality=0
## Runs what the game does from 95% on (ShaderPreheat.film; --no-rehearsal: only the shaders), then builds the
## film's set again, draws it at once as the film does, and goes through its shots. Use a new user folder
## (XDG_DATA_HOME) for each run: the graphics cache there makes a second one fast. The counts are the engine's own
## and hold on any computer; the seconds only on one with a real graphics chip.

const KINDS: Dictionary = {"mesh": Performance.PIPELINE_COMPILATIONS_MESH, "surface": Performance.PIPELINE_COMPILATIONS_SURFACE,
	"draw": Performance.PIPELINE_COMPILATIONS_DRAW, "special": Performance.PIPELINE_COMPILATIONS_SPECIALIZATION}

var _on: bool = false
var _last: int = 0
var _slow: Array[int] = []
var _was: Dictionary = {}
var _most: Dictionary = {}


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	if _on:
		if now - _last > 100:
			_slow.append(now - _last)
			if now - _last > 400:
				var made: PackedStringArray = []
				for k: String in KINDS:
					made.append("%s %d" % [k, int(Performance.get_monitor(KINDS[k])) - int(_was.get(k, 0))])
				print("[film-start] a frame of %d ms (its own work %d ms; %s): %s" % [now - _last, int(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0), ", ".join(made), FinishAhead.at])
		for k: String in KINDS:
			var n: int = int(Performance.get_monitor(KINDS[k]))
			_most[k] = maxi(int(_most.get(k, 0)), n - int(_was.get(k, n)))
			_was[k] = n
	_last = now


func _ready() -> void:
	var id: String = DevHooks.get_s("film", "anvil")
	PlanetCfg.use_planet(id)
	add_child(Camera3D.new())  # the game's own view goes on beside the rehearsal
	for i: int in 30:
		await get_tree().process_frame
	if DevHooks.has("no-rehearsal"):
		PlanetHooks.scripts[id] = null
	await _part("before the film", func() -> void: await ShaderPreheat._make_film(id))
	PlanetHooks.scripts.erase(id)
	get_viewport().disable_3d = true  # as the film does
	var show: Node = PlanetHooks.run(id, "rehearsal", self, {"planet": id})
	await _part("the set built", func() -> void:
		while show.call("raise_piece"):
			await get_tree().process_frame)
	await _part("its shots", func() -> void:
		for vp: SubViewport in show.call("views"):
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		# The whole film, at other moments than FinishAhead drew.
		var s: float = 0.0
		while s < float(show.call("length")):
			FinishAhead.at = "second %.1f" % s
			show.call("seek", s)
			await get_tree().process_frame
			await get_tree().process_frame
			s += 0.17)
	show.free()
	get_tree().quit()


func _part(what: String, work: Callable) -> void:
	_slow = []
	_most = {}
	var from: Dictionary = {}
	for k: String in KINDS:
		from[k] = int(Performance.get_monitor(KINDS[k]))
	_was = from.duplicate()
	var t0: int = Time.get_ticks_msec()
	_on = true
	await work.call()
	await get_tree().process_frame
	_on = false
	var said: PackedStringArray = []
	for k: String in KINDS:
		said.append("%s %d (most in a frame %d)" % [k, int(Performance.get_monitor(KINDS[k])) - int(from[k]), int(_most.get(k, 0))])
	_slow.sort()
	print("[film-start] %s: %.1f s, compiled %s; frames over 100 ms: %d, longest %d" % [what, (Time.get_ticks_msec() - t0) * 0.001, ", ".join(said),
		_slow.size(), 0 if _slow.is_empty() else _slow[-1]])
