extends Node
## Dev, --fun-log: prints everything that happens to the player with its game minute, so a stretch where
## nothing does can be read from the log. "[fun] 12.3 toast ...". Quiet stretches: tools/fun_gaps.py.

var world: Node

var _last_step: String = ""
var _hooked: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.toast.connect(func(t: String, k: String) -> void: note("toast:" + k, t))
	EventBus.easter_egg_found.connect(func(id: String) -> void: note("egg", id))
	EventBus.part_found.connect(func(t: int, r: int) -> void: note("part", "%d r%d" % [t, r]))
	EventBus.robot_built.connect(func(n: String) -> void: note("robot", n))
	EventBus.upgrade_bought.connect(func(id: String, l: int) -> void: note("upgrade", "%s %d" % [id, l]))
	EventBus.milestone_reached.connect(func(id: String) -> void: note("milestone", id))
	EventBus.achievement_unlocked.connect(func(id: String) -> void: note("achievement", id))
	EventBus.codex_unlocked.connect(func(id: String) -> void: note("codex", id))
	EventBus.research_completed.connect(func(id: String) -> void: note("research", id))


static func minute() -> float:
	return float(GameState.stats.get("time_played", 0.0)) / 60.0


static func note(kind: String, text: String) -> void:
	print("[fun] %.2f %s | %s" % [minute(), kind, text.replace("\n", " ")])


func _process(_dt: float) -> void:
	if world == null:
		return
	if not _hooked and world.get("wren") != null and world.get("events") != null:
		_hooked = true
		(world.get("wren") as Wren).line_out.connect(func(t: String, _s: int) -> void: note("wren", t))
		var ev := world.get("events") as WorldEvents
		ev.event_started.connect(func(id: String) -> void: note("event", id))
		ev.event_ended.connect(func(id: String, ok: bool) -> void: note("event_end", "%s %s" % [id, ok]))
	var ob := world.get("objectives") as Objectives
	if ob != null:
		var id: String = str(ob.current().get("id", ""))
		if id != _last_step:
			_last_step = id
			note("step", id)
