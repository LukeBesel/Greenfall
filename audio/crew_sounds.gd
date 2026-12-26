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
## Each robot kind has its own small, steady character (VOICES: which sound, which pitch range,
## what level), so the yard reads as different machines and not as one sound in many places: a
## Scoopie is light and high (a small plastic hopper, a little arm), a Haul Bug heavy and low (a
## steel bed, a padded load, a deeper tip, a lower, slower greeting), a Multibot a mid metal
## helper, a Skimmer a wet net. The timbres the shared set had none of are in audio/crew_synth.gd.
## A kind changes what an action sounds like, never how often: the clocks stay per action.
## A Haul Bug driving past close to the camera is heard once as it passes (crew_roll), at most
## once in data/sound.json crew wait_s.roll for the whole crew, silent past roll_far_m.
##
## MusicHooks adds it. Nothing here changes the game: it only reads the crew.

## The crew's own pacing (data/sound.json "crew"). A busy crew takes a piece every second or two;
## with only a shortest gap between two ticks the first version ticked like a metronome (a tick
## every 2.2 s, 26 a minute, 62 robot sounds a minute in all: tools/check_audio.py --repeat failed
## it). Each action now waits a random time from its range after it has been heard, so the yard
## has an irregular, sparse patter: a tick here, a knock there.
const POLL_S: float = 0.2
const WAITS: Dictionary = {"scoop": [4.0, 11.0], "press": [3.0, 8.0], "load": [3.0, 8.0], "tip": [3.0, 8.0], "hello": [2.0, 4.0], "roll": [30.0, 60.0]}
## What each kind plays per action: layers of [sound, lowest pitch, highest pitch, dB, chance]
## (chance < 0: data/sound.json crew servo_chance). "_default" (and any action a kind leaves out)
## is the crew's sound before the kinds had voices. Levels: A-weighted, each at or under the sound it
## replaced (a dB above the old number where the new sound is quieter per dB: crew_bed).
const VOICES: Dictionary = {
	"_default": {
		"scoop": [["clink", 0.8, 1.1, -15.0, 1.0], ["servo", 1.3, 1.7, -19.0, -1.0]],
		"press": [["crunch", 1.2, 1.4, -13.0, 1.0], ["clunk", 1.1, 1.3, -12.0, 1.0]],
		"load": [["clunk", 0.9, 1.05, -13.0, 1.0]],
		"tip": [["thud", 0.95, 1.15, -12.0, 1.0]],
		"hello": [["robot_start", 1.05, 1.2, -10.0, 1.0]],
	},
	# a little tracked digger: a small plastic hopper, a little arm whirring high, a small bale
	"scoopie": {
		"scoop": [["crew_pick", 0.97, 1.12, -15.0, 1.0], ["servo", 1.6, 1.85, -20.0, -1.0]],
		"press": [["crunch", 1.36, 1.5, -14.0, 1.0], ["clunk", 1.28, 1.42, -13.0, 1.0]],
		"hello": [["robot_start", 1.16, 1.26, -11.0, 1.0]],
	},
	# a fork cart with a steel bed: padded loads, a deep tip, a lower and slower greeting
	"haulbug": {
		"load": [["crew_bed", 0.93, 1.03, -11.0, 1.0]],
		"tip": [["crew_tip", 0.95, 1.03, -14.0, 1.0]],
		"hello": [["robot_start", 0.84, 0.91, -11.0, 1.0]],
		"roll": [["crew_roll", 0.94, 1.04, -17.0, 1.0]],
	},
	# the general helper: Lumi's kind of metal hopper, lower; a bigger, slower arm
	"multibot": {
		"scoop": [["clink", 0.8, 0.92, -15.0, 1.0], ["servo", 1.12, 1.3, -19.0, -1.0]],
		"press": [["crunch", 1.1, 1.22, -13.0, 1.0], ["clunk", 1.0, 1.12, -12.0, 1.0]],
		"hello": [["robot_start", 0.97, 1.04, -10.0, 1.0]],
	},
	# a hover pontoon with a net arm: the net comes up dripping; a wet bale on the shore
	"skimmer": {
		"scoop": [["crew_net", 0.92, 1.06, -19.0, 1.0]],
		"press": [["crunch", 1.14, 1.26, -14.0, 1.0], ["clunk", 1.04, 1.16, -13.0, 1.0]],
		"hello": [["robot_start", 1.02, 1.1, -11.0, 1.0]],
	},
	"seedling": {"hello": [["robot_start", 1.2, 1.3, -12.0, 1.0]]},  # a nimble walker
	"drip": {"hello": [["robot_start", 0.98, 1.06, -11.0, 1.0]]},  # a hover tank
}

var world: Node
var _crew: Node
var _seen: Dictionary = {}  # unit name -> {hopper, carry, bales, mode}
var _t: float = 0.0
var _find_t: float = 0.0
var counts: Dictionary = {}  # what was played, by action (tests, --sound-log reading)
var sounds: Dictionary = {}  # what was played, by sound name (tests)
var _next: Dictionary = {}  # action -> game second from which it may be heard again
var _rng := RandomNumberGenerator.new()
static var _voice_cache: Dictionary = {}  # kind -> voice(kind)
var _passed: Dictionary = {}  # unit name -> true while a Haul Bug that was heard driving by is still close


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
		_passed.clear()
		if _crew == null:
			return
	poll()


## Compares every unit with what it was at the last poll and plays what changed.
func poll() -> void:
	var units: Array = _crew.call("robots")
	# from a random robot on: when several act in one poll, the first in the list does not always
	# take the crew's turn (a Skimmer next to three Scoopies is heard too)
	var off: int = _rng.randi_range(0, units.size() - 1) if units.size() > 1 else 0
	for k: int in units.size():
		var u: Dictionary = units[(k + off) % units.size()]
		var bot: Node3D = u.get("bot") as Node3D
		if bot == null or not bot.is_inside_tree():  # working far away as numbers only: all but 48 of a big crew
			if not _seen.is_empty():
				_seen.erase(str(u["name"]))
			continue
		var id: String = str(u["name"])
		var now: Dictionary = {"hopper": float(u["hopper"]), "carry": (u["carry"] as Array).size(),
			"bales": float((u["log"] as Dictionary).get("bales", 0.0)), "mode": str(u["mode"])}
		var was: Dictionary = _seen.get(id, {})
		_seen[id] = now
		if was.is_empty():
			continue  # first sight
		var at: Vector3 = bot.global_position
		var kind: String = str(u.get("type", ""))
		if float(now["bales"]) > float(was["bales"]):
			_say("press", at, kind)
		elif float(now["hopper"]) > float(was["hopper"]) + 0.0001:
			_say("scoop", at, kind)
		if int(now["carry"]) > int(was["carry"]):
			_say("load", at, kind)
		elif int(now["carry"]) < int(was["carry"]):
			_say("tip", at, kind)
		if str(now["mode"]) == "hello" and str(was["mode"]) != "hello":
			_say("hello", at, kind)
		if voice(kind).has("roll"):
			_pass_by(id, bot, kind)


## The layers a robot of `kind` plays for `action` (VOICES; the crew's old sound for the rest).
static func voice(kind: String) -> Dictionary:
	if not _voice_cache.has(kind):
		var v: Dictionary = (VOICES["_default"] as Dictionary).duplicate()
		v.merge(VOICES.get(kind, {}) as Dictionary, true)
		_voice_cache[kind] = v
	return _voice_cache[kind]


## A Haul Bug driving by close to the camera: one soft pass, once per pass, on the crew's roll
## clock; it is heard again only after it has been out past roll_far_m.
func _pass_by(id: String, bot: Node3D, kind: String) -> void:
	var d: float = Audio.listener_distance(bot.global_position)
	if d > float(_cfg("roll_far_m", 12.0)):
		_passed.erase(id)
		return
	var spd: Variant = bot.get("moving_speed")
	if _passed.has(id) or d > float(_cfg("roll_m", 9.0)) or spd == null or float(spd) < float(_cfg("roll_speed", 1.0)):
		return
	if _say("roll", bot.global_position, kind):
		_passed[id] = true


func _say(action: String, at: Vector3, kind: String = "") -> bool:
	var now: float = Audio.game_t
	var far: float = float(_cfg("far_m", 42.0))   # past this a robot is not heard at all
	var near: float = float(_cfg("near_m", 9.0))  # full level within this of the camera
	if action == "roll":  # a pass-by is a close sound only
		far = float(_cfg("roll_far_m", 12.0))
		near = float(_cfg("roll_near_m", 4.0))
	if now < float(_next.get(action, -1.0)) or Audio.listener_distance(at) > far:
		return false  # (a robot out of earshot does not use up the crew's turn)
	var w: Array = (_cfg("wait_s", {}) as Dictionary).get(action, WAITS[action])
	_next[action] = now + _rng.randf_range(float(w[0]), float(w[1]))
	counts[action] = int(counts.get(action, 0)) + 1
	# scoop: a piece into the hopper, now and then the arm; press: a bale pressed and set down;
	# load: a hauler takes a bale aboard; tip: it tips its bales at the bin; hello: a robot rolls
	# out to greet Lumi; roll: a hauler drives past close by
	for layer: Array in voice(kind).get(action, []):
		var chance: float = float(layer[4]) if float(layer[4]) >= 0.0 else float(_cfg("servo_chance", 0.35))
		if chance < 1.0 and _rng.randf() >= chance:
			continue
		var jit: float = 0.03 if action == "hello" else 0.05
		Audio.play_at(str(layer[0]), at, _rng.randf_range(float(layer[1]), float(layer[2])), float(layer[3]), jit, "robot", near, far)
		sounds[str(layer[0])] = int(sounds.get(str(layer[0]), 0)) + 1
	return true
