class_name CrewScenes
extends Node
## Small scenes among the robots near Lumi, so that a big crew looks alive (robots/sphere/scenes/).
## At most MAX_ON at a time, whatever the size of the crew, and only among robots with a body: a
## planet of thousands costs the same as a yard of ten. It never changes what the crew does.
##
## A new scene: a script that extends CrewScene in robots/sphere/scenes/, and its name in SCENES.
## Runs after BotLife (process_priority), so what a scene sets on a RobotVisual in a frame wins.

const SCENES: Array[String] = ["welcome", "helping_hand", "after_you", "night_rest", "play"]
const DIR: String = "res://robots/sphere/scenes/%s.gd"
const LOOK_S: float = 0.7           # how often a new scene is looked for
const AGAIN_S: float = 12.0         # after one that was cut short before there was anything to see
const MAX_ON: int = 3
const SEEN_M: float = 45.0          # further from Lumi nobody would see it

var crew: SphereCrew
var on: Array[CrewScene] = []
var clock: float = 0.0              # seconds this stage has run
var memory: Dictionary = {}         # what a kind of scene keeps between its scenes (CrewScene.watch)

var _kinds: Array[GDScript] = []
var _wait: PackedFloat32Array = []  # by kind: seconds before it may be cast again
var _next: int = 0
var _t: float = 0.0


func _init(p_crew: SphereCrew = null) -> void:
	crew = p_crew
	name = "Scenes"
	process_priority = 10
	for s: String in SCENES:
		if ResourceLoader.exists(DIR % s):
			_kinds.append(load(DIR % s))
			_wait.append(6.0 + 5.0 * _kinds.size())


## Nothing to do, and nowhere on its way to.
static func spare(u: Dictionary) -> bool:
	return u.get("bot") != null and is_instance_valid(u["bot"]) and str(u["mode"]) == "idle" and int(u["job"]) < 0 \
		and int(u["bale"]) < 0 and (u["carry"] as Array).is_empty()


func in_scene(u: Dictionary) -> bool:
	return on.any(func(s: CrewScene) -> bool: return s.who.any(func(w: Dictionary) -> bool: return is_same(w, u)))


func _process(delta: float) -> void:
	clock += delta
	for i: int in range(on.size() - 1, -1, -1):
		var s: CrewScene = on[i]
		s.t += delta
		if not s.who.all(_still.bind(s)) or not s.step(delta):
			s.end()
			on.remove_at(i)
			var k: int = _kinds.find(s.get_script())
			if k >= 0 and not s.came_off():
				_wait[k] = minf(_wait[k], AGAIN_S)
	for k: int in _wait.size():
		_wait[k] = maxf(0.0, _wait[k] - delta)
	_t -= delta
	if _t > 0.0 or _kinds.is_empty() or crew == null or not is_instance_valid(crew.focus):
		return
	_t = LOOK_S
	for kind: GDScript in _kinds:
		kind.call("watch", self)
	if on.size() >= MAX_ON:
		return
	_next = (_next + 1) % _kinds.size()  # one kind a look, so a look costs little
	if _wait[_next] <= 0.0:
		_cast(_next)


func _still(u: Dictionary, s: CrewScene) -> bool:
	return u.get("bot") != null and is_instance_valid(u["bot"]) and s.holds(u)


func _cast(k: int) -> void:
	var lumi: Vector3 = crew.focus.global_position
	var near: Array[Dictionary] = []
	for u: Dictionary in crew.near_units():
		var b: SphereBot = u["bot"] as SphereBot
		if b != null and b.visual is RobotVisual and b.global_position.distance_to(lumi) < SEEN_M and not in_scene(u):
			near.append(u)
	if near.is_empty():
		return
	var s: CrewScene = _kinds[k].new()
	s.stage = self
	s.who = s.cast(near, lumi)
	if s.who.is_empty():
		return
	_wait[k] = s.pause_s()
	on.append(s)
	s.begin()


func _exit_tree() -> void:
	for s: CrewScene in on:
		s.end()
	on.clear()
