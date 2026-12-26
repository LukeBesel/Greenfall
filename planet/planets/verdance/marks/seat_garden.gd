extends CleanMark
## Along the old bus route, something with a hole in it gets a second use.
## Each stop has one ticket reader, even when two more pots arrive. The cat
## can still sit on the seat and the street keeps exactly its old footprint.
const Pots := preload("res://planet/planets/verdance/marks/salvage.gd")
const LANES := [-0.52, 0.52, 0.0]
const BASE := Vector3(0, 0.601, -0.55)

var _seat: Transform3D
var _found := false
var _rail := false
var _rack: Node3D
var _heads: MultiMeshInstance3D
var _tag: MeshInstance3D
var _reader: Node3D
var _built_frame := -1
var _rise: Tween
var _turn: Tween


## Use the nearest whole seat. All stops choose independently of the order
## in which the marks loaded. A missing middle seat slat leaves the back intact.
static func stop(furniture: StreetFurniture) -> Dictionary:
	var seats := furniture.benches.duplicate()
	if seats.is_empty():
		for list: Array in furniture._missing.values():
			for slat: Dictionary in list:
				var at: Transform3D = slat["xf"]
				seats.append(at.translated_local(Vector3(0, -0.45, 0.02)))
	if not seats.is_empty():
		var closest: Transform3D = seats[0]
		for at: Transform3D in seats:
			if at.origin.length_squared() < closest.origin.length_squared():
				closest = at
		return {"xf": closest, "rail": false}
	# A seed without seats can still hang its rail on the side of a signal.
	if not furniture.lights.is_empty():
		var pole: Transform3D = furniture.lights[0]["xf"]
		return {"xf": pole.translated_local(Vector3(0, 0.48, 0.19)), "rail": true}
	return {}


## The furniture is not present during the first planning pass. Its bench
## already reserves the ground. No keep-out on top of a walk or litter cell.
func plan() -> void:
	var towns := sites()
	if towns == null or towns.sm == null:
		return
	var yard := towns.sm.prefab(site())
	if not yard or not yard.is_built or not yard.content:
		return
	for n: Node in yard.content.get_children():
		if n is VerdanceSite:
			var street: StreetFurniture = (n as VerdanceSite).furniture
			if not street:
				return
			var pick := stop(street)
			if not pick.is_empty():
				_seat = street.global_transform * (pick["xf"] as Transform3D)
				_found = true
				_rail = bool(pick["rail"])
			return


func stand_point() -> Variant:
	if not _found:
		plan()
	return _seat.origin if _found else site_xf().origin


func stand() -> void:
	if not _found:
		return
	var slot := int(def["slot"])
	var low := Settings.quality == Settings.Quality.LOW
	if slot == 0:
		if _rail:
			var bracket := KitMesh.Builder.new(91)
			bracket.box(Pots.ASH, Vector3(1.62, 0.11, 0.035), KitMesh.xf(Vector3(0, 0.78, -0.3), Vector3(-12, 0, 0)), 0.009)
			bracket.box(Pots.RAIL, Vector3(0.12, 0.07, 0.052), KitMesh.xf(Vector3(0, 0.78, -0.277)), 0.004)
			put(KitMesh.instance(bracket), _seat)
		_reader = use_at(_seat.translated_local(Vector3(0, 0.62, 0.25)), _ticket_prompt, _read, 2.15)
	var hook := Vector3(0, 0.25, Pots.BOARD)
	_rack = put(Node3D.new(), _seat.translated_local(BASE + hook + Vector3.RIGHT * float(LANES[slot])))
	var pot := Node3D.new()
	_rack.add_child(pot)
	pot.position = -hook
	pot.add_child(Pots.body(def, low))
	_heads = Pots.flowers(def, low)
	pot.add_child(_heads)
	var soil := 0.23 if str(def["pot"]) in ["wheel", "flue", "reel"] else Pots.SOIL
	_heads.position.y = soil - 0.006
	_tag = Pots.ticket(def, low)
	pot.add_child(_tag)
	_tag.position = Vector3(0, soil, 0.082)
	_tag.rotation.x = 0.19
	_built_frame = Engine.get_process_frames()


## Unfold around the lip. The roots stay in the soil. No physics bodies,
## camera takeover, light sources, new clocks or waits on a player's input.
func play() -> void:
	if not _found or Settings.reduced_motion:
		return
	# If he approached a bench that was already there, never shrink it.
	if _built_frame != Engine.get_process_frames():
		_lift()
		if _turn and _turn.is_running():
			await _turn.finished
		return
	_rack.scale = Vector3.ONE * 0.025
	_heads.scale = Vector3.ONE * 0.05
	_tag.rotation.x = 1.12
	_rise = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_rise.tween_property(_rack, "scale", Vector3.ONE, 0.48)
	_rise.tween_property(_heads, "scale", Vector3.ONE, 1.1)
	_rise.parallel().tween_property(_tag, "rotation:x", 0.19, 0.65).set_delay(0.35)
	await _rise.finished


## Each child supplies the line on its own ticket, translated when read.
func ticket() -> String:
	return ""


## Only an actual visit to Ochre counts. Keep the backs available on a
## finished save too, after StoryArc.can_revisit_verdance() has closed.
func _back_waits() -> bool:
	if not def.has("ticket_back") or Homeward.world_of(1) < 0 or Homeward.current_planet() != 0:
		return false
	var history: Variant = GameState.flags.get(CleanMarks.STATE)
	var own: Variant = history.get("own") if history is Dictionary else null
	var saved: Variant = own.get(id) if own is Dictionary else null
	return saved is Dictionary and saved.get("last") == id and saved.get("back_read") != true


func _ticket_prompt() -> String:
	# Same prompt marker as CleanMarks.use_at. The HUD substitutes the binding.
	var words := tr("%s   turn the seed ticket over") if _back_waits() else tr("%s   read the seed tickets")
	return words % "E"


func _read() -> void:
	# An extra press after the first pot's front. Leave both cursors alone,
	# including when another pot has arrived since the last visit.
	if _back_waits():
		state()["back_read"] = true
		_lift()
		tell(tr(str(def["ticket_back"]["text"])))
		return
	var stops: Array[CleanMark] = []
	for m: CleanMark in marks.marks.values():
		if m.standing and m.site() == site() and m.def.has("pot") and m.has_method("ticket"):
			stops.append(m)
	if stops.is_empty():
		return
	# Start with the most recent arrival. The next press reads an older
	# ticket. Store an id so that a return flight resumes at the same bench.
	var saved := state()
	var current := str(saved.get("newest", ""))
	var newest: CleanMark = stops.back()
	var pick := stops.size() - 1
	if current == newest.id:
		for i: int in stops.size():
			if stops[i].id == str(saved.get("last", "")):
				pick = posmod(i - 1, stops.size())
				break
	var chosen := stops[pick]
	saved["newest"] = newest.id
	saved["last"] = chosen.id
	chosen.call("_lift")
	tell(str(chosen.call("ticket")))


func _lift() -> void:
	if not _tag or Settings.reduced_motion or (_rise and _rise.is_running()):
		return
	if _turn and _turn.is_running():
		return
	_turn = create_tween().set_trans(Tween.TRANS_SINE)
	_turn.tween_property(_tag, "rotation:x", -0.37, 0.32)
	_turn.tween_property(_tag, "rotation:x", 0.19, 0.58).set_delay(1.1)


func _exit_tree() -> void:
	if is_instance_valid(_reader) and is_instance_valid(marks) and is_instance_valid(world):
		drop_use(_reader)
