extends "res://tools/fable/f071/mode_replay.gd"
## F072 harness: the F071 replay with Continue in the middle. reload() is what a save
## and load does to the crew (SphereCrew.to_dict, JSON, from_dict); the ground stays.

var reloads := 0


func reload() -> void:
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	reloads += 1


## `seconds` of play with a Continue every `every` seconds (0: none).
func run_resumed(seconds: float, every: float) -> void:
	if every <= 0.0:
		run(seconds)
		return
	var left := seconds
	while left > 0.001:
		run(minf(every, left))
		left -= every
		if left > 0.001:
			reload()


func pressed_by_log() -> float:
	var n := 0.0
	for u: Dictionary in crew.units:
		n += float(u["log"]["bales"])
	return n
