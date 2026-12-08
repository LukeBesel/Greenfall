class_name CrewSounds
extends Node
## The globe's robots at work, heard. The crew (robots/sphere/sphere_crew.gd) moves its units and
## keeps their books but never played a sound: a Scoopie took junk, pressed a bale and a Haul Bug
## loaded and tipped it in silence (the flat world's Robot had these sounds; the globe's never
## got them). This node watches the units that have a body near Lumi and plays what they do, at
## the robot's place (Audio.play_at: full level close by, softer with distance, nothing past
## far_m), all with the "robot" tag so data/sound.json trims them (sound_db "robot:<sound>").
## One shared clock per action (data/sound.json "crew"): twelve robots are no louder or busier
## to the ear than three.
##
## MusicHooks adds it. Nothing here changes the game: it only reads the crew.

## The crew's own pacing (data/sound.json "crew"). A busy crew takes a piece every second or two;
## with only a shortest gap between two ticks the first version ticked like a metronome (a tick
## every 2.2 s, 26 a minute, 62 robot sounds a minute in all: tools/check_audio.py --repeat failed
## it). Each action now waits a random time from its range after it has been heard, so the yard
## has an irregular, sparse patter: a tick here, a knock there.
const POLL_S: float = 0.2
const WAITS: Dictionary = {"scoop": [4.0, 11.0], "press": [3.0, 8.0], "load": [3.0, 8.0], "tip": [3.0, 8.0], "hello": [2.0, 4.0]}

var world: Node
var _crew: Node
var _seen: Dictionary = {}  # unit name -> {hopper, carry, bales, mode}
var _t: float = 0.0
var _find_t: float = 0.0
var counts: Dictionary = {}  # what was played, by action (tests, --sound-log reading)
var _next: Dictionary = {}  # action -> game second from which it may be heard again
var _rng := RandomNumberGenerator.new()


func _cfg(key: String, fallback: Variant) -> Variant:
	return SoundCfg._d("crew").get(key, fallback)


func _process(delta: float) -> void:
	_t += delta
	if _t < POLL_S:
		return
	_t = 0.0
	if _crew == null or not is_instance_valid(_crew):
		_crew = world.get_node_or_null("SphereCrew") if world else null
		_seen.clear()
		if _crew == null:
			return
	poll()


## Compares every unit with what it was at the last poll and plays what changed.
func poll() -> void:
	var units: Array = _crew.call("robots")
	for u: Dictionary in units:
		var id: String = str(u["name"])
		var now: Dictionary = {"hopper": float(u["hopper"]), "carry": (u["carry"] as Array).size(),
			"bales": float((u["log"] as Dictionary).get("bales", 0.0)), "mode": str(u["mode"])}
		var was: Dictionary = _seen.get(id, {})
		_seen[id] = now
		var bot: Node3D = u.get("bot") as Node3D
		if was.is_empty() or bot == null or not bot.is_inside_tree():
			continue  # first sight, or working far away as numbers only
		var at: Vector3 = bot.global_position
		if float(now["bales"]) > float(was["bales"]):
			_say("press", at)
		elif float(now["hopper"]) > float(was["hopper"]) + 0.0001:
			_say("scoop", at)
		if int(now["carry"]) > int(was["carry"]):
			_say("load", at)
		elif int(now["carry"]) < int(was["carry"]):
			_say("tip", at)
		if str(now["mode"]) == "hello" and str(was["mode"]) != "hello":
			_say("hello", at)


func _say(action: String, at: Vector3) -> void:
	var now: float = Audio.game_t
	var far: float = float(_cfg("far_m", 42.0))   # past this a robot is not heard at all
	if now < float(_next.get(action, -1.0)) or Audio.listener_distance(at) > far:
		return  # (a robot out of earshot does not use up the crew's turn)
	var w: Array = (_cfg("wait_s", {}) as Dictionary).get(action, WAITS[action])
	_next[action] = now + _rng.randf_range(float(w[0]), float(w[1]))
	counts[action] = int(counts.get(action, 0)) + 1
	var near: float = float(_cfg("near_m", 9.0))  # full level within this of the camera
	match action:
		"scoop":  # a piece into the hopper: a small metal tick, now and then the arm
			Audio.play_at("clink", at, _rng.randf_range(0.8, 1.1), -15.0, 0.05, "robot", near, far)
			if _rng.randf() < float(_cfg("servo_chance", 0.35)):
				Audio.play_at("servo", at, _rng.randf_range(1.3, 1.7), -19.0, 0.05, "robot", near, far)
		"press":  # the hopper is full: the robot presses a bale and sets it down
			Audio.play_at("crunch", at, _rng.randf_range(1.2, 1.4), -13.0, 0.05, "robot", near, far)
			Audio.play_at("clunk", at, _rng.randf_range(1.1, 1.3), -12.0, 0.05, "robot", near, far)
		"load":  # a hauler takes a bale aboard
			Audio.play_at("clunk", at, _rng.randf_range(0.9, 1.05), -13.0, 0.05, "robot", near, far)
		"tip":  # a hauler tips its bales at the bin
			Audio.play_at("thud", at, _rng.randf_range(0.95, 1.15), -12.0, 0.05, "robot", near, far)
		"hello":  # a robot rolls out to greet Lumi
			Audio.play_at("robot_start", at, _rng.randf_range(1.05, 1.2), -10.0, 0.03, "robot", near, far)
