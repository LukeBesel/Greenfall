class_name LumiDance
extends Node
## Left alone while a song is playing, Lumi dances to it: slow songs make him sway, waltzes find him a
## partner, and the loud ones end in air guitar on a piece of trash. data/lumi_dances.json gives each
## song its style and says where its beat is; the steps are in player/lumi_moves.gd.
##
## Patch owns one and calls tick_patch() after the idle life. He starts after `after_s` without a key,
## the mouse or a stick (LumiDance watches those itself and never takes one), nods along for a phrase,
## then turns to the camera. Any input ends it on the spot: the pose lets go within OUT_S while he
## already does what was asked. Only the model moves; the body Patch steers stands still.
## Not in films, menus, races, storms, or with a beetle about, nor with Reduced motion.
## Dev: --dance-watch prints what he does; --dance-song=ID plays that song's dance without sound.

const PATH := "res://data/lumi_dances.json"
const IN_S := 0.8
const OUT_S := 0.22
const END_S := 0.9          ## when the song is over and nobody is waiting
const BLEND := 0.7          ## beats from one step into the next
const NOD := "nod"
const LEAD_S := 0.03        ## the picture is this much behind the sound
const MOUSE_PX := 14.0      ## a bumped desk is not somebody coming back
const STICK := 0.3
const IDLE_CAP := 20.0      ## his idle clock while he dances: he must not doze off
const FACE_S := 1.1
const QUIET := 0.2          ## how much of the CD player must still reach him

static var _cfg: Dictionary = {}

var song: String = ""       ## what he is dancing to ("" = he is not)
var step: String = ""
var beat: float = 0.0       ## of the song, whole numbers are beats
var weight: float = 0.0
var untouched: float = 0.0  ## s since the last input
var rng := RandomNumberGenerator.new()

var _style: Dictionary = {}
var _from: float = 0.0      # beat the current step began on
var _last: String = ""
var _phrases: int = 0
var _queue: Array[String] = []
var _pose := PackedFloat32Array()
var _out: float = OUT_S
var _face: float = 0.0
var _face_to: float = 0.0
var _clock: float = 0.0     # s into the song
var _lag: float = 0.0
var _lag_wait: float = 0.0
var _mouse: float = 0.0
var _model: PatchModel
var _lumi: Patch
var _dev_song: String = ""


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _cfg


static func entry(id: String) -> Dictionary:
	return (cfg()["songs"] as Dictionary).get(id, {})


## A song without a line of its own dances by its tempo.
static func style_of(id: String) -> String:
	var s := str(entry(id).get("style", ""))
	if (cfg()["styles"] as Dictionary).has(s):
		return s
	for row: Array in cfg()["by_tempo"]:
		if Tunes.bpm_of(id) < float(row[0]):
			return str(row[1])
	return "groove"


static func bpm_of(id: String) -> float:
	var marks: Array = entry(id).get("every16", [])
	if marks.size() > 1:
		return 960.0 * (marks.size() - 1) / (float(marks[-1]) - float(marks[0]))
	return maxf(30.0, float(entry(id).get("bpm", Tunes.bpm_of(id))))


## Beats since the song's first bar at second `t` of the recording.
static func beat_at(id: String, t: float) -> float:
	var marks: Array = entry(id).get("every16", [])
	if marks.size() > 1:
		var i := 0
		while i < marks.size() - 2 and t >= float(marks[i + 1]):
			i += 1
		return 16.0 * (i + (t - float(marks[i])) / (float(marks[i + 1]) - float(marks[i])))
	return (t - float(entry(id).get("beat", 0.1))) * bpm_of(id) / 60.0


## Lumi is dancing in this world (Juno bobs along then).
static func of(world: Node) -> LumiDance:
	var p: Patch = world.get("patch") as Patch if world else null
	return p.dance if p and p.dance and p.dance.song != "" else null


func _init() -> void:
	name = "Dance"
	_pose = LumiMoves.still()


func _ready() -> void:
	_dev_song = DevHooks.get_s("dance-song", "")
	DevHooks.seed_rng(rng, "dance")


## Before any screen or the game itself reads it; it is never marked as handled.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse += (event as InputEventMouseMotion).screen_relative.length()
		if _mouse < MOUSE_PX:
			return
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) < STICK:
			return
	touch()


func touch() -> void:
	untouched = 0.0
	_mouse = 0.0
	if song != "":
		stop(OUT_S)


## The pose stays as it is and lets go of him. What he was asked to do already happens.
func stop(over: float) -> void:
	_say("stops (%s)" % step)
	song = ""
	step = ""
	_out = over
	if _model:
		_model.dance_prop("")


func start(id: String, now: float) -> void:
	_say("dances to %s: %s, %.2f bpm" % [id, style_of(id), bpm_of(id)])
	song = id
	_style = cfg()["styles"][style_of(id)]
	_clock = now
	beat = beat_at(id, now)
	_queue.clear()
	_phrases = 0
	_last = ""
	step = NOD
	_from = floorf(beat / _bar()) * _bar()


func _bar() -> float:
	return 3.0 if int(_style.get("phrase", 8)) % 3 == 0 else 4.0


## Patch's tick. Returns its idle clock, held back while he dances.
func tick_patch(p: Patch, delta: float, idle: float) -> float:
	_lumi = p
	_model = p.model
	untouched += delta
	_mouse = maxf(0.0, _mouse - delta * MOUSE_PX)
	var id := heard()
	if song == "":
		if id != "" and weight <= 0.0 and untouched >= float(cfg()["after_s"]) and idle >= LumiIdle.ATTEND_FROM and may(p) \
				and not Audio.voice_busy() and not LumiIdle.patch_busy(p):
			start(id, _song_time(id))
	elif LumiIdle.patch_busy(p) or not may(p):
		stop(OUT_S)
	elif id == "":
		stop(END_S)
	elif id != song:
		var w := _phrases
		start(id, _song_time(id))
		_phrases = w  # the next song: he goes straight on
	return minf(idle, IDLE_CAP) if song != "" else idle


## The song that really reaches him ("" = none).
func heard() -> String:
	if _dev_song != "":
		return _dev_song
	if not Audio.music_enabled or Settings.songs_volume <= 0.0 or Settings.master_volume <= 0.0 or Audio.is_music_hushed():
		return ""
	var d := Tunes.director()
	return str(d.call("reaches", QUIET)) if d else ""


func _song_time(id: String) -> float:
	if id == _dev_song:
		return _clock
	return float(Tunes.director().call("sounding_at"))


## Nothing going on that a dance would spoil.
static func may(p: Patch) -> bool:
	if Settings.reduced_motion or p.get_tree().paused:
		return false
	if p.sphere_cam and p.sphere_cam.get("view") != "follow":
		return false
	if p.world:
		if Races.on_screen(p.world):
			return false
		var sites := OrbitSites.of(p.world)
		var pest: Node = sites.get_node_or_null("ScrapBeetles") if sites else null
		if pest and int(pest.get("cell")) >= 0:
			var body := pest.get("_beetle") as Node3D
			if body and body.is_visible_in_tree() and body.global_position.distance_to(p.global_position) < float(cfg()["danger_m"]):
				return false
	return not (is_instance_valid(WindStorm.live) and WindStorm.live.weather.is_storm())


func _process(delta: float) -> void:
	if _model == null:
		return
	if song != "":
		_follow_song(delta)
		advance()
		weight = move_toward(weight, 1.0, delta / IN_S)
		if _phrases > 0 and _lumi and _lumi.sphere_cam:
			_face_to = _toward_camera()
		_face = lerp_angle(_face, _face_to, 1.0 - exp(-delta * 3.0 / FACE_S))
		if _phrases > 0 or _last != "":
			_model.dance_prop(LumiMoves.STEPS[step])
	else:
		weight = move_toward(weight, 0.0, delta / _out)
	if weight <= 0.0:
		_face = 0.0
		_face_to = 0.0
		return
	_model.dance_pose(_pose, _face, weight * weight * (3.0 - 2.0 * weight))


## The clock runs with the pictures and leans toward the recording's own place, so neither a slow
## frame nor the sound's coarse steps can be seen in him.
func _follow_song(delta: float) -> void:
	_clock += delta
	if song != _dev_song:
		_lag_wait -= delta
		if _lag_wait <= 0.0:  # slow to ask, and it hardly changes
			_lag_wait = 5.0
			_lag = AudioServer.get_output_latency()
		var off := _song_time(song) - _lag - _clock
		_clock += off if absf(off) > 0.25 else off * minf(1.0, delta * 4.0)
	beat = beat_at(song, _clock + LEAD_S)


## The pose for this beat, and the next step when this one is done.
func advance() -> void:
	var beats := float(_style.get("phrase", 8))
	if beat - _from >= beats or beat < _from - _bar():
		_last = step
		var on_time := beat >= _from and beat - _from < beats + 2.0
		_from = _from + beats if on_time else floorf(beat / _bar()) * _bar()  # else the song jumped
		_phrases += 1
		step = _next()
		_say("beat %.1f: %s" % [beat, step])
	var b := beat - _from
	var size := float(_style.get("size", 1.0))
	_pose = LumiMoves.pose(step, b, beats)
	if _last != "" and b < BLEND:
		var old := LumiMoves.pose(_last, beats - 0.001, beats)
		var k := smoothstep(0.0, BLEND, b)
		for i: int in LumiMoves.N:
			_pose[i] = lerp_angle(old[i], _pose[i], k) if i == LumiMoves.YAW else lerpf(old[i], _pose[i], k)
	if size != 1.0:
		for i: int in LumiMoves.R0:
			_pose[i] *= size


## Every step of the style once, in a new order each round, never one twice running.
func _next() -> String:
	if _phrases % (int(_style.get("rest_every", 5)) + 1) == 0:
		return NOD
	if _queue.is_empty():
		for s: String in _style["steps"]:
			_queue.append(s)
		for i: int in range(_queue.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t := _queue[i]
			_queue[i] = _queue[j]
			_queue[j] = t
	for i: int in _queue.size():
		if _queue[i] != _last:
			return _queue.pop_at(i)
	return _queue.pop_front()


## Yaw of the model that shows the camera his face, a little to one side.
func _toward_camera() -> float:
	var cam := _lumi.get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	var l := _model.global_transform.affine_inverse() * cam.global_position
	var side := deg_to_rad(float(cfg()["turn_deg"]))
	return wrapf(atan2(-l.x, -l.z) + side, -PI, PI)


func _say(what: String) -> void:
	if DevHooks.has("dance-watch"):
		print("[dance] %s" % what)
