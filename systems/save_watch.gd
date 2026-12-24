class_name SaveWatch
extends RefCounted
## Nothing is saved during a flight, a load or the speed test (SaveManager.save_game returns false without
## a word: half of that state is no game to come back to). Each lasts seconds or a few minutes. Should one
## of them never end (a flight that stopped part way, an error in the speed test), every autosave after it
## was skipped too, and hours of play went with the window. This counts how long saving has been held.

## Seconds of running play each may last, far over the longest there is.
const LIMIT_S: Dictionary = {"flight": 180.0, "loading": 600.0, "bench": 1200.0}
const REPEAT_S: float = 300.0

var held_s: float = 0.0
var _what: String = ""
var _tell_at: float = 0.0


## What holds saving right now, "" when a save would go through.
static func holding() -> String:
	if SaveManager.loading():
		return "loading"
	if PerfBench.active:
		return "bench"
	var sc: Node = SaveManager.get_tree().current_scene
	if (sc and sc.get("launching") == true) or SaveManager.in_flight():
		return "flight"
	return ""


func tick(delta: float) -> void:
	if not (SaveManager.enabled or SaveManager.dev_dir != ""):  # the title: nothing to save
		held_s = 0.0
		return
	var what := holding()
	if what != _what or what == "":
		_what = what
		held_s = 0.0
		_tell_at = float(LIMIT_S.get(what, 0.0))
	if what == "" or SaveManager.get_tree().paused:
		return
	held_s += minf(delta, 1.0)  # a computer that slept through a flight is not a stuck flight
	if held_s < _tell_at:
		return
	_tell_at = held_s + REPEAT_S
	if what == "flight" and on_foot():
		push_error("[save] a flight that is over still held every save: let go")
		_let_go()
		SaveManager.save_game(true, true)
		return
	push_error("[save] nothing was saved for %d s: %s" % [int(held_s), what])
	EventBus.toast.emit(tr("The game has not been able to save for a while. Please quit and start it again."), "warn")


## Lumi walks under the player's hand: whatever the flags say, no rocket is in the air. During a flight he
## is hidden and stopped (HubHop._board, Rocket's cinematic turns his keys off).
static func on_foot() -> bool:
	var sc: Node = SaveManager.get_tree().current_scene
	var lumi: Node3D = sc.get("patch") as Node3D if sc else null
	if lumi == null or not lumi.is_visible_in_tree() or not lumi.can_process():
		return false
	var input: Variant = lumi.get("input")
	return input is Object and (input as Object).get("enabled") == true


## The flag stops more than saves (the depot, crews, objectives): it goes back to what is true.
static func _let_go() -> void:
	var sc: Node = SaveManager.get_tree().current_scene
	if sc and sc.get("launching") == true:
		sc.set("launching", false)
	for n: Node in SaveManager.get_tree().get_nodes_in_group(&"hub_hop"):
		if n.get("flying") == true:
			n.set("flying", false)
