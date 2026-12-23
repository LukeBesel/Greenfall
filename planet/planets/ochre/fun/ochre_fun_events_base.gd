extends Node3D
## One event of Ochre, by itself: start(at, host), then `finished`. It can be handed to any system that
## picks a place and a time (now: ochre_fun_events.gd). A script of an event gives
##   static func about() -> Dictionary   {secs, near (m from Lumi, least and most), clear (m of free
##                                        ground), day (needs both suns), robots (least number near)}
##   func play() -> void                 builds it; `at` is the ground there, +Z towards Lumi
##   func step(dt) -> void               every frame; it calls finish() when it is over
## host: an OchreFunPart (chat(), use_at(), drop_use(), ground_xf(), bots_near(), state(), tally()).
## stop() ends it early at any moment and leaves nothing behind.

signal finished

const Props: GDScript = preload("res://planet/planets/ochre/fun/ochre_fun_events_props.gd")

var host: OchreFunPart
var at: Transform3D
var id: String = ""
var turn: int = 0            # how often this event has been seen before: picks the variation
var t: float = 0.0
var over: bool = false
var joined: bool = false
var leftover: bool = false   # it lies about afterwards; the host frees it once Lumi has gone

var _use: Node3D
var _marks: Dictionary = {}  # once()


func start(p_at: Transform3D, p_host: OchreFunPart) -> void:
	host = p_host
	at = p_at
	global_transform = p_at
	call("play")


func _process(dt: float) -> void:
	if over:
		return
	t += dt
	call("step", dt)


func finish() -> void:
	if over:
		return
	over = true
	stop()
	finished.emit()


## Puts everything back that is not its own. Its own things go with the node.
func stop() -> void:
	over = true
	no_use()


# --- Tools --------------------------------------------------------------------------------------

## True the first time step() passes `when` seconds.
func once(what: String, when: float) -> bool:
	if t < when or _marks.has(what):
		return false
	_marks[what] = true
	return true


func lumi() -> Vector3:
	return host.all.land.focus.global_position


func up() -> Vector3:
	return at.basis.y


## A spot `x` to the right and `z` towards Lumi, on the ground, turned like the event.
func ground(x: float, z: float) -> Transform3D:
	return host.ground_xf((at * Vector3(x, 0.0, z)).normalized(), at.basis.z)


## E here. `words` through tr(), with one %s for the key.
func offer(xf: Transform3D, words: String, on_use: Callable, radius: float = 3.0) -> void:
	no_use()
	_use = host.use_at(xf, words, on_use, radius)


func no_use() -> void:
	if is_instance_valid(_use):
		host.drop_use(_use)
		_use.queue_free()
	_use = null


## Lumi took part: a little pay, once for each event.
func join() -> void:
	if joined:
		return
	joined = true
	host.tally("joined")
	GameState.award_scaled_cubes(WorldEvents.progress_cubes(25.0))
	Audio.play("coin", 1.0, -10.0)


## One of its lines, each only once in a save; when all are heard the event stays silent.
func say_new(lines: Array[Array]) -> void:
	var said: Dictionary = host.state().get("said", {})
	host.state()["said"] = said
	for i: int in lines.size():
		var key: String = "%s%d" % [id, i]
		if not said.has(key):
			if host.chat(lines[i]):
				said[key] = true
			return


static func sound(at_pos: Vector3, own: String, or_else: String, pitch: float = 1.0, db: float = 0.0) -> void:
	if Audio.has_sound("oc_" + own):
		Audio.play_at("oc_" + own, at_pos, 1.0, db)
	elif or_else != "":
		Audio.play_at(or_else, at_pos, pitch, db)


static func ease_io(k: float) -> float:
	return smoothstep(0.0, 1.0, k)
