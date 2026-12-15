extends SphereCrew
## F154 candidate, not wired into the game: each near robot keeps its own junk-ring centre in the
## streamer. Today the centre is keyed by the robot's name, so two robots with one name share a
## centre and the idle one removes the working one's. Nothing shown to the player changes, and
## nothing in the save changes.

var _centre_ids := 0


func _centre_key(u: Dictionary) -> String:
	if not u.has("centre_id"):
		_centre_ids += 1
		u["centre_id"] = _centre_ids
	return "bot#%d" % int(u["centre_id"])


func _demote(u: Dictionary) -> void:
	var was_near: bool = u["bot"] != null
	super(u)
	if streamer and was_near:
		streamer.remove_centre(_centre_key(u))


func _update_centre(u: Dictionary) -> void:
	if streamer == null:
		return
	if u["mode"] == "work" or u["mode"] == "go":
		streamer.set_centre(_centre_key(u), (u["bot"] as SphereBot).global_position, SphereStreamer.BODY, RING_M)
	else:
		streamer.remove_centre(_centre_key(u))
