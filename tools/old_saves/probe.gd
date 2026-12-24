extends Node
## Dev: opens saves written by older builds in today's game, one after the other the way the title's
## Continue does, plays each with the test player, and writes down what became of them.
##   godot --headless --path . res://tools/old_saves/probe.tscn -- --orbit --no-intro --no-steam --save-dir=probe
##     --autoplay --time-scale=8 --probe-cases=v5_a,v7_b --probe-min=4
## Case v5_a is the old build's save folder, in the user folder as saves_v5_a_round (before 11 November:
## saves_v5_a). Writes user://probe_v5_a_loaded.save right after the load and .._played.save after --probe-min
## minutes of play, and prints the story step at both.

const SLICE: String = "res://scenes/slice.tscn"

var _cases: PackedStringArray
var _case: String = ""
var _until: float = -1.0
var _wait: float = 0.0
var _world: Node


func _ready() -> void:
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cases = DevHooks.get_s("probe-cases", "").split(",", false)
	_next.call_deferred()


func _next() -> void:
	if _cases.is_empty():
		SaveManager.enabled = false
		SaveManager.dev_dir = "probe"
		print("[probe] all done")
		get_tree().quit()
		return
	_world = get_tree().current_scene
	_case = _cases[0]
	_cases.remove_at(0)
	print("[probe] === ", _case)
	SaveManager.finish_write()
	SaveManager.dev_dir = _case
	SaveManager.migrate_to_profiles(SaveManager.root_dir())
	SaveManager.import_flat_tree(SaveManager.old_flat_root(), SaveManager.root_dir())
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	if not CradleMode.select_world(CradleMode.current_index()):
		print("[probe] %s: Continue refused this save" % _case)
		_next()
		return
	_until = -1.0
	_wait = 0.0
	Loader.goto(SLICE)


func _played() -> float:
	return float(GameState.stats.get("time_played", 0.0)) / 60.0


func _process(delta: float) -> void:
	var w: Node = get_tree().current_scene
	if _case == "" or w == null or w == _world or w.get("orbit") == null or w.get("objectives") == null or SaveManager.loading():
		return
	_wait += delta
	if _until < 0.0:
		if _wait < 1.0:
			return  # the first refresh of the card
		_until = _played() + DevHooks.get_f("probe-min", 4.0)
		_note(w, "loaded")
	elif _played() >= _until:
		_note(w, "played")
		_case = ""
		_next()


func _note(w: Node, what: String) -> void:
	get_tree().call_group("persist", "persist_save")
	SaveManager.write_dict("user://probe_%s_%s.save" % [_case, what], GameState.to_dict())
	var o: Objectives = w.get("objectives")
	var at: Dictionary = o.chain[o.step] if o.step < o.chain.size() else {}
	print("[probe] %s %s planet=%s step=%d/%d id=%s value=%s target=%s card=%s robots=%s" % [_case, what, PlanetSteps.planet(), o.step, o.chain.size(),
		at.get("id", "(story done)"), o.value_of(at) if not at.is_empty() else 0.0, o.target_of(at) if not at.is_empty() else 0.0, o.current().get("text", ""),
		w.get("fleet").call("robot_total")])
