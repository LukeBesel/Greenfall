extends Node
## [F236] Continue on a save another build wrote: its facts on disk against the facts of the
## save this build writes once the world is up, and again after 20 s of play.
## systems/fable/f236/save_semantics.gd. docs/fable/F236.md.

const Sem := preload("res://systems/fable/f236/save_semantics.gd")
## Facts that move by playing, not by loading.
const LIVE: PackedStringArray = ["stat/time_played", "robot_load", "bales", "bale_value", "crew_cashed", "wallet/cubes", "stat/cubes_earned_total"]

var done: bool = false
var out: Dictionary = {}
var _args: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f236-"):
			_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()


func _gather() -> Dictionary:
	get_tree().call_group("persist", "persist_save")
	return JSON.parse_string(JSON.stringify(GameState.to_dict()))


func _run() -> void:
	var before: Dictionary = SaveManager.read_dict(str(_args.get("--f236-before", "")))
	out["before_readable"] = not before.is_empty()
	out["before_version"] = before.get("version", -1)
	var fb: Dictionary = Sem.facts(before)
	var up: Dictionary = _gather()
	var fu: Dictionary = Sem.facts(up)
	out["planet"] = Homeward.current_planet()
	out["facts"] = fb.size()
	out["drift_on_load"] = Sem.drift(fb, fu, [])
	out["drift_on_load_but_live"] = Sem.drift(fb, fu, LIVE)
	await get_tree().create_timer(20.0).timeout
	var later: Dictionary = Sem.facts(_gather())
	out["drift_after_20s"] = Sem.drift(fb, later, LIVE)
	out["robots"] = (fb.get("robots", []) as Array).size()
	out["before"] = fb
	print("[f236] %d facts, drift on load %d (%d apart from live play), after 20 s %d" % [fb.size(), (out["drift_on_load"] as Array).size(), (out["drift_on_load_but_live"] as Array).size(), (out["drift_after_20s"] as Array).size()])
	if _args.has("--f236-out"):
		var fa := FileAccess.open(str(_args["--f236-out"]), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(out, "\t"))
	SaveManager.finish_write()
	done = true
