class_name CrewSounds
extends Node
## The globe's robots at work, heard. The crew (robots/sphere/sphere_crew.gd) moves its units and
## keeps their books but never played a sound: a Scoopie took junk, pressed a bale and a Haul Bug
## loaded and tipped it in silence (the flat world's Robot had these sounds; the globe's never
## got them). This node watches the units that have a body near Lumi and plays what they do, at
## the robot's place (Audio.play_at: full level close by, softer with distance, nothing past
## FAR_M), all with the "robot" tag so data/sound.json paces and trims them
## (min_gap_s "robot:<sound>", sound_db "robot:<sound>"). One shared clock per sound: twelve
## robots are no louder or busier to the ear than three.
##
## MusicHooks adds it. Nothing here changes the game: it only reads the crew.

const POLL_S: float = 0.2
const NEAR_M: float = 9.0   # full level within this of the camera
const FAR_M: float = 42.0   # past this a robot is not heard at all

var world: Node
var _crew: Node
var _seen: Dictionary = {}  # unit name -> {hopper, carry, bales, mode}
var _t: float = 0.0
var _find_t: float = 0.0
var counts: Dictionary = {}  # what was played, by action (tests, --sound-log reading)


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
	counts[action] = int(counts.get(action, 0)) + 1
	match action:
		"scoop":  # a piece into the hopper: a small metal tick, now and then the arm
			Audio.play_at("clink", at, randf_range(0.8, 1.1), -15.0, 0.05, "robot", NEAR_M, FAR_M)
			Audio.play_at("servo", at, randf_range(1.3, 1.7), -19.0, 0.05, "robot", NEAR_M, FAR_M)
		"press":  # the hopper is full: the robot presses a bale and sets it down
			Audio.play_at("crunch", at, randf_range(1.2, 1.4), -13.0, 0.05, "robot", NEAR_M, FAR_M)
			Audio.play_at("clunk", at, randf_range(1.1, 1.3), -12.0, 0.05, "robot", NEAR_M, FAR_M)
		"load":  # a hauler takes a bale aboard
			Audio.play_at("clunk", at, randf_range(0.9, 1.05), -13.0, 0.05, "robot", NEAR_M, FAR_M)
			Audio.play_at("servo", at, randf_range(0.8, 1.0), -18.0, 0.05, "robot", NEAR_M, FAR_M)
		"tip":  # a hauler tips its bales at the bin
			Audio.play_at("thud", at, randf_range(0.95, 1.15), -12.0, 0.05, "robot", NEAR_M, FAR_M)
		"hello":  # a robot rolls out to greet Lumi
			Audio.play_at("robot_start", at, randf_range(1.05, 1.2), -10.0, 0.03, "robot", NEAR_M, FAR_M)
