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


func test_a_robot_far_away_costs_nothing_and_comes_into_view_quietly() -> void:
	var near: Dictionary = _unit("Bolt-0", true)
	var far: Dictionary = _unit("Bolt-1", false)
	_snd.poll()
	assert_eq(_snd._seen.keys(), ["Bolt-0"], "only robots with a body are compared")
	far["hopper"] = 5.0
	far["bot"] = near["bot"]
	_snd.poll()
	assert_eq(_snd.counts, {}, "what it did out of sight is not played when it drives into view")
	far["hopper"] = 6.0
	_snd.poll()
	assert_eq(int(_snd.counts.get("scoop", 0)), 1)
	far["bot"] = null
	_snd.poll()
	assert_eq(_snd._seen.keys(), ["Bolt-0"], "and out of view it is forgotten")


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


class FakeBot:
	extends Node3D
	var moving_speed: float = 0.0


func _kind_unit(nm: String, kind: String) -> Dictionary:
	var u: Dictionary = _unit(nm, true)
	u["type"] = kind
	return u


## Each robot kind is its own machine to the ear: a Scoopie's light plastic hopper, a Haul Bug's
## steel bed, a Multibot's metal hopper, a Skimmer's net. The kind picks the sound and the pitch;
## an unknown kind (or a unit with no type) keeps the crew's old sounds.
func test_each_robot_kind_has_its_own_voice() -> void:
	var want: Dictionary = {"scoopie": "crew_pick", "multibot": "clink", "skimmer": "crew_net", "": "clink", "nosuchbot": "clink"}
	for kind: String in want:
		var layers: Array = CrewSounds.voice(kind)["scoop"]
		assert_eq(str(layers[0][0]), str(want[kind]), "%s takes a piece with %s" % [kind, want[kind]])
	assert_eq(str(CrewSounds.voice("haulbug")["load"][0][0]), "crew_bed", "a Haul Bug loads onto its steel bed")
	assert_eq(str(CrewSounds.voice("haulbug")["tip"][0][0]), "crew_tip", "a Haul Bug tips its bed")
	assert_false(CrewSounds.voice("scoopie").has("roll"), "only a Haul Bug is heard driving by")
	# a Haul Bug sounds lower than a Scoopie, a Multibot in between, every time (no overlap)
	var hb: Array = CrewSounds.voice("haulbug")["hello"][0]
	var mb: Array = CrewSounds.voice("multibot")["hello"][0]
	var sc: Array = CrewSounds.voice("scoopie")["hello"][0]
	assert_lt(float(hb[2]), float(mb[1]), "a Haul Bug greets lower than a Multibot")
	assert_lt(float(mb[2]), float(sc[1]), "a Multibot greets lower than a Scoopie")
	assert_lt(float(CrewSounds.voice("multibot")["scoop"][1][2]), float(CrewSounds.voice("scoopie")["scoop"][1][1]), "a Scoopie's little arm whirs higher")
	# no kind is louder than the crew's old sound for the same action, nor plays more layers
	var old: Dictionary = CrewSounds.VOICES["_default"]
	for kind: String in CrewSounds.VOICES:
		var v: Dictionary = CrewSounds.voice(kind)
		for action: String in old:
			assert_lte((v[action] as Array).size(), (old[action] as Array).size(), "%s %s: no extra layers" % [kind, action])
		for action: String in v:
			for layer: Array in v[action]:
				var s: String = str(layer[0])
				assert_true(Audio.has_sound(s), "%s %s: %s is a built-in sound" % [kind, action, s])
				assert_gte(Audio.streams_of(s).size(), 3, "%s has takes to vary" % s)
				assert_gte(SoundCfg.min_gap(s, "robot"), 2.0, "robot:%s has a shortest gap" % s)
				assert_lte(float(layer[3]), -10.0, "%s %s: %s played no louder than the greeting" % [kind, action, s])


## The scoop plays the kind's sound, on the one shared clock: a mixed crew takes no more turns.
func test_a_mixed_crew_keeps_one_clock() -> void:
	var units: Array[Dictionary] = [_kind_unit("S-0", "scoopie"), _kind_unit("M-0", "multibot"), _kind_unit("K-0", "skimmer")]
	_snd.poll()
	var t0: float = Audio.game_t
	for i: int in 600:  # 10 game minutes, every robot a piece every second
		Audio.game_t = t0 + float(i)
		for u: Dictionary in units:
			u["hopper"] = float(u["hopper"]) + 1.0
		_snd.poll()
	Audio.game_t = t0
	var n: int = int(_snd.counts.get("scoop", 0))
	assert_between(n, 50, 140, "still 5 to 14 scoop sounds a minute for the whole crew (%d in 10 min)" % n)
	var by_sound: int = int(_snd.sounds.get("crew_pick", 0)) + int(_snd.sounds.get("clink", 0)) + int(_snd.sounds.get("crew_net", 0))
	assert_eq(by_sound, n, "one piece sound per turn, whichever robot took it")
	assert_gt(int(_snd.sounds.get("crew_pick", 0)), 0, "the Scoopie is heard as a Scoopie")
	assert_gt(int(_snd.sounds.get("crew_net", 0)), 0, "the Skimmer is heard as a Skimmer")


## A Haul Bug driving by close is heard once as it passes, not while it stands or sits there, and
## no Scoopie rolls; the whole crew shares one roll clock.
func test_a_haul_bug_passing_close_is_heard_once() -> void:
	var bot := FakeBot.new()
	_crew.add_child(bot)
	var hb: Dictionary = {"name": "Hauler-0", "type": "haulbug", "hopper": 0.0, "carry": [], "mode": "idle", "log": {"bales": 0.0}, "bot": bot}
	_crew.units.append(hb)
	var sbot := FakeBot.new()
	_crew.add_child(sbot)
	_crew.units.append({"name": "S-1", "type": "scoopie", "hopper": 0.0, "carry": [], "mode": "idle", "log": {"bales": 0.0}, "bot": sbot})
	sbot.moving_speed = 3.0
	var t0: float = Audio.game_t
	_snd.poll()
	_snd.poll()
	assert_eq(int(_snd.counts.get("roll", 0)), 0, "standing still (and a Scoopie driving): no pass-by")
	bot.moving_speed = 3.0
	for i: int in 50:  # 100 game seconds next to the camera, driving
		Audio.game_t = t0 + float(i) * 2.0
		_snd.poll()
	Audio.game_t = t0
	assert_eq(int(_snd.counts.get("roll", 0)), 1, "one pass is heard once, however long it stays close")
	assert_eq(int(_snd.sounds.get("crew_roll", 0)), 1, "as the Haul Bug's tyres")
