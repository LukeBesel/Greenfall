extends Node
## Dev: opens a save written by an older build in today's game and writes down what became of it.
##   godot --headless --path . res://tools/old_saves/probe.tscn -- --orbit --no-intro --save-dir=NAME --autoplay
##     --time-scale=8 --probe-min=4
## Put the old build's save folder in the user folder as saves_NAME (before 11 November: saves_NAME, later
## saves_NAME_round). It boots as Continue does, writes user://probe_loaded.save right after the load and
## user://probe_played.save after --probe-min minutes of play, prints the story step at both, and leaves.

var _until: float = -1.0
var _wait: float = 0.0


func _ready() -> void:
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))


func _played() -> float:
	return float(GameState.stats.get("time_played", 0.0)) / 60.0


func _process(delta: float) -> void:
	var w: Node = get_tree().current_scene
	if w == null or w.get("orbit") == null or w.get("objectives") == null or SaveManager.loading():
		return
	_wait += delta
	if _until < 0.0:
		if _wait < 1.0:
			return  # the first refresh of the card
		_until = _played() + DevHooks.get_f("probe-min", 4.0)
		_note(w, "loaded")
	elif _played() >= _until:
		_note(w, "played")
		SaveManager.dev_dir = ""  # leave the case's own files alone on the way out
		SaveManager.enabled = false
		get_tree().quit()


func _note(w: Node, what: String) -> void:
	get_tree().call_group("persist", "persist_save")
	SaveManager.write_dict("user://probe_%s.save" % what, GameState.to_dict())
	var o: Objectives = w.get("objectives")
	var at: Dictionary = o.chain[o.step] if o.step < o.chain.size() else {}
	print("[probe] %s planet=%s step=%d/%d id=%s value=%s target=%s card=%s robots=%s" % [what, PlanetSteps.planet(), o.step, o.chain.size(),
		at.get("id", "(story done)"), o.value_of(at) if not at.is_empty() else 0.0, o.target_of(at) if not at.is_empty() else 0.0, o.current().get("text", ""),
		w.get("fleet").call("robot_total")])
