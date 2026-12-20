class_name O086VarBaler
extends AutoBaler
## O086 test double: the real AutoBaler with its station config swappable mid-cycle
## (variable bale capacity, press time, value multiplier). Never used by the game.

var cfg_over: Dictionary = {}
static var _base: Dictionary = {}


func cfg() -> Dictionary:
	if _base.is_empty():
		_base = Economy.read_json("res://data/stations.json").get("auto_baler", {})
	var d: Dictionary = _base.duplicate()
	d.merge(cfg_over, true)
	return d
