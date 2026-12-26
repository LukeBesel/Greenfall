extends "res://planet/planets/rime/tales/tale.gd"
## Things they wished for: Rime's last chapter, once every base is awake. The old crew left three
## drawings on the pad at Drill Camp. Lumi looks at them, builds one of them with the Ice that has
## piled up (the Ice Run, systems/late/late_works.gd) and is the first to ride it. The works stay as
## they are for every other planet: this chapter only points at them and watches what he does.
## Steps in route.json: {"trail": "wish", "part": "drawings" | "build" | "ride"}.

const WORK: String = "ice_run"
const BUILT: String = "rime_wish_run"
const RIDDEN: String = "rime_wish_ride"


## All bases can be awake before the 9% card. A ride taken then still counts.
func _poll() -> void:
	super()
	if _asleep and is_instance_valid(world) and not GameState.flags.has(_flag()):
		_watch_ride()


func _tend() -> void:
	if counted(BUILT) == 0 and LateWorks.stage(WORK) >= 1:
		count(BUILT, 1)
	_watch_ride()


func _watch_ride() -> void:
	if counted(RIDDEN) > 0:
		return
	var ride: Node3D = _ride()
	if ride == null or not bool(ride.call("busy")):
		return
	var landed := _landed.bind(ride)
	if not ride.is_connected(&"ended", landed):
		ride.connect(&"ended", landed, CONNECT_ONE_SHOT)


## LateRide emits ended after setting Lumi down. A skip puts him on the landing too, but a
## disappearing ride returns him to the lift. Record the landing before another save can happen.
func _landed(ride: Node3D) -> void:
	if not is_inside_tree() or not is_instance_valid(world) or ride != _ride() or not ride.is_visible_in_tree():
		return
	var rider: Node3D = lumi()
	var run := ride.get_parent() as Node3D
	if not is_instance_valid(rider) or not rider.is_inside_tree() or run == null or not run.has_method("ride_path"):
		return
	var line: Curve3D = run.call("ride_path")
	if line == null:
		return
	var offset: Vector3 = run.to_local(rider.global_position) - line.sample_baked(line.get_baked_length())
	if Vector2(offset.x, offset.z).length() <= 3.0:  # he steps 1 m past the end, at the height of the deck
		count(RIDDEN, 1)


func _works() -> LateWorks:
	return LateWorks.of(world)


## The run's own ride, null while the run does not stand.
func _ride() -> Node3D:
	var late: LateWorks = _works()
	if late == null or not late.works.has(WORK):
		return null
	var ride: Variant = late.works[WORK].get("ride")
	return ride if is_instance_valid(ride) else null


func _mark(def: Dictionary) -> Variant:
	var late: LateWorks = _works()
	if late == null or not late.works.has(WORK):
		return null
	match str(def.get("part")):
		"drawings":
			return late.first_board()
		"build":
			return late.desk(WORK).origin if LateWorks.stage(WORK) == 0 else null
	var ride: Node3D = _ride()
	return ride.call("foot") if ride != null else null


## It waits at the board until the Ice is there, and while the film or the ride runs.
func trail_bot(def: Dictionary) -> Dictionary:
	var late: LateWorks = _works()
	if late == null or late.filming:
		return {}
	var ride: Node3D = _ride()
	if ride != null and bool(ride.call("busy")):
		return {}
	var out: Dictionary = super(def)
	if out.is_empty():
		return {}
	match str(def.get("part")):
		"drawings":
			out["press"] = false
		"build":
			out["press"] = GameState.can_afford_all(LateWorks.cost(WORK))
	return out
