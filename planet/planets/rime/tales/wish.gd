extends "res://planet/planets/rime/tales/tale.gd"
## Things they wished for: Rime's last chapter, once every base is awake. The old crew left three
## drawings on the pad at Drill Camp. Lumi looks at them, builds one of them with the Ice that has
## piled up (the Ice Run, systems/late/late_works.gd) and is the first to ride it. The works stay as
## they are for every other planet: this chapter only points at them and watches what he does.
## Steps in route.json: {"trail": "wish", "part": "drawings" | "build" | "ride"}.

const WORK: String = "ice_run"
const BUILT: String = "rime_wish_run"
const RIDDEN: String = "rime_wish_ride"

var _riding: bool = false


func _tend() -> void:
	if LateWorks.stage(WORK) >= 1:
		count(BUILT, 1)
	var ride: Node3D = _ride()
	if ride != null and bool(ride.call("busy")):
		_riding = true
	elif _riding:
		_riding = false
		count(RIDDEN, 1)


func _works() -> LateWorks:
	return LateWorks.of(world)


## The run's own ride, null while the run does not stand.
func _ride() -> Node3D:
	var late: LateWorks = _works()
	if late == null or not late.works.has(WORK):
		return null
	var ride: Variant = late.works[WORK]["ride"]
	return ride if is_instance_valid(ride) else null


func _mark(def: Dictionary) -> Variant:
	var late: LateWorks = _works()
	if late == null or not late.works.has(WORK):
		return null
	match str(def.get("part")):
		"drawings":
			return late.first_board()
		"build":
			return late.desk(WORK).origin
	var ride: Node3D = _ride()
	return ride.call("foot") if ride != null else late.desk(WORK).origin


## It waits at the board until the Ice is there, and while the film or the ride runs.
func trail_bot(def: Dictionary) -> Dictionary:
	var out: Dictionary = super(def)
	match str(def.get("part")):
		"drawings":
			out["press"] = false
		"build":
			out["press"] = GameState.can_afford_all(LateWorks.cost(WORK))
	return out
