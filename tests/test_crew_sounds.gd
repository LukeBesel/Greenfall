extends GutTest
## The globe's robots are heard at work (audio/crew_sounds.gd): a robot with a body near Lumi
## that scoops, presses a bale, loads one, tips it or greets Lumi plays its sound; a robot that
## works far away as numbers only, or one seen for the first time, plays nothing.

class FakeCrew:
	extends Node
	var units: Array[Dictionary] = []

	func robots() -> Array[Dictionary]:
		return units


var _crew: FakeCrew
var _snd: CrewSounds


func before_each() -> void:
	_crew = FakeCrew.new()
	add_child_autofree(_crew)
	_snd = CrewSounds.new()
	_snd.set_process(false)
	add_child_autofree(_snd)
	_snd._crew = _crew
	_snd._next.clear()


func _unit(nm: String, with_body: bool) -> Dictionary:
	var bot: Node3D = null
	if with_body:
		bot = Node3D.new()
		_crew.add_child(bot)
	var u: Dictionary = {"name": nm, "hopper": 0.0, "carry": [], "mode": "idle", "log": {"bales": 0.0}, "bot": bot}
	_crew.units.append(u)
	return u


func test_each_robot_action_is_heard() -> void:
	var u: Dictionary = _unit("Bolt-0", true)
	_snd.poll()
	assert_eq(_snd.counts, {}, "nothing at first sight (a load, a robot driving into view)")
	u["hopper"] = 3.0
	_snd.poll()
	assert_eq(int(_snd.counts.get("scoop", 0)), 1, "a piece into the hopper")
	u["hopper"] = 0.0
	u["log"]["bales"] = 1.0
	_snd.poll()
	assert_eq(int(_snd.counts.get("press", 0)), 1, "a bale pressed")
	(u["carry"] as Array).append(7)
	_snd.poll()
	assert_eq(int(_snd.counts.get("load", 0)), 1, "a bale taken aboard")
	(u["carry"] as Array).clear()
	_snd.poll()
	assert_eq(int(_snd.counts.get("tip", 0)), 1, "bales tipped at the bin")
	u["mode"] = "hello"
	_snd.poll()
	_snd.poll()
	assert_eq(int(_snd.counts.get("hello", 0)), 1, "a greeting, once")
	_snd.poll()
	assert_eq(_snd.counts, {"scoop": 1, "press": 1, "load": 1, "tip": 1, "hello": 1}, "nothing changed: nothing more")


## A busy crew takes a piece every second or two. Heard every time (or on a fixed shortest gap)
## it is a metronome; the crew's clock waits a random 4-11 s after each tick.
func test_a_busy_crew_is_a_sparse_irregular_patter() -> void:
	var u: Dictionary = _unit("Bolt-0", true)
	_snd.poll()
	var t0: float = Audio.game_t
	var times: Array[float] = []
	for i: int in 600:  # 10 game minutes, a piece every second
		Audio.game_t = t0 + float(i)
		u["hopper"] = float(u["hopper"]) + 1.0
		var before: int = int(_snd.counts.get("scoop", 0))
		_snd.poll()
		if int(_snd.counts.get("scoop", 0)) > before:
			times.append(float(i))
	Audio.game_t = t0
	assert_between(times.size(), 50, 140, "5 to 14 ticks a minute for the whole crew (%d in 10 min)" % times.size())
	var gaps: Array[float] = []
	for i: int in range(1, times.size()):
		gaps.append(times[i] - times[i - 1])
	var mean: float = 0.0
	for g: float in gaps:
		mean += g
	mean /= gaps.size()
	var sd: float = 0.0
	for g: float in gaps:
		sd += (g - mean) * (g - mean)
	sd = sqrt(sd / gaps.size())
	assert_gt(sd / mean, 0.2, "the gaps vary (cv %.2f): not a metronome" % (sd / mean))


func test_a_robot_far_away_is_silent() -> void:
	var u: Dictionary = _unit("Dot-1", false)
	_snd.poll()
	u["hopper"] = 5.0
	u["log"]["bales"] = 2.0
	_snd.poll()
	assert_eq(_snd.counts, {}, "no body near Lumi: numbers only, no sound")


func test_robot_sounds_exist_and_are_paced_for_a_whole_crew() -> void:
	for s: String in ["clink", "servo", "crunch", "clunk", "thud", "robot_start"]:
		assert_true(Audio.has_sound(s), "%s is a built-in sound" % s)
		assert_gte(Audio.streams_of(s).size(), 3, "%s has takes to vary" % s)
		var gap: float = SoundCfg.min_gap(s, "robot")
		assert_gte(gap, 2.0, "robot:%s also has a shortest gap in data/sound.json" % s)
