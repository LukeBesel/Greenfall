extends Node3D
## The end of Tidewell's story: Lumi answers the harbour radio from the home base's signal tower.
## The card's last step (route.json tw_answer, a flag step with "at": "tower") puts the marker on the
## tower. This node gives the tower one more thing to do with E while that step is on the card. The
## reply goes up the mast in rings of light, then WREN says story.json "answer".

const STEP: String = "tw_answer"
const FLAG: String = "tw_harbour_answered"
const PULSES: int = 4
const PULSE_S: float = 0.7

var _wait: float = 0.0
var _tower: SignalTower


func _init() -> void:
	name = "HarbourAnswer"


## The tower is built after the land and can be replaced with the yard, so look again now and then.
func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0
	if GameState.flags.get(FLAG, false):
		set_process(false)
		return
	if is_instance_valid(_tower):
		return
	var world: Node = get_parent()
	var tower: SignalTower = world.get_node_or_null("SignalTower") as SignalTower
	var use: Interactables = world.get("interactables") as Interactables
	if tower != null and use != null:
		_tower = tower
		use.register(tower, 2.2, _prompt, answer, open)


## Whether the story has come to the reply. The saved step decides, not what the card shows: a trip
## home or a side base can hold the card for a while.
func open() -> bool:
	if GameState.flags.get(FLAG, false):
		return false
	var steps: Objectives = get_parent().get("objectives") as Objectives
	return steps != null and steps.step < steps.chain.size() and steps.chain[steps.step].get("id") == STEP


func _prompt() -> String:
	return tr("%s   answer the harbour radio") % "E"


func answer() -> void:
	if GameState.flags.get(FLAG, false):
		return
	GameState.flags[FLAG] = true
	var story: Dictionary = StoryArc.block(Homeward.planet_index("tidewell"))
	var wren: Wren = get_parent().get("wren") as Wren
	if wren != null:
		for line: String in story.get("answer", []):
			wren.speak(tr(line), wren.stage())
	Audio.play("beep", 0.8, -6.0)
	for i: int in PULSES:
		if not is_instance_valid(_tower) or not _tower.is_inside_tree():
			break
		var up: Vector3 = _tower.global_basis.y.normalized()
		Vfx.ring(_tower.global_position + up * 0.2, 4.0 + i * 5.0, SignalTower.GLOW, 1.2)
		Vfx.burst("sparkle", _tower.global_position + up * (1.5 + i * 1.6), SignalTower.GLOW)
		Audio.play("chime", 0.8 + i * 0.12, -6.0)
		await get_tree().create_timer(PULSE_S).timeout
	Audio.play("fanfare", 1.0, -8.0)
	EventBus.toast.emit(tr(str(story.get("answer_toast", ""))), "reward")
