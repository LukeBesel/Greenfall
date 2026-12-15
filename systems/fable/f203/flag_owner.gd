extends RefCounted
## [F203] Who owns the one map flag: the player or a clue. Domain code only: a plain Dictionary
## that goes through the save's JSON as it is. Nothing uses it in the game.
##
## The live build keeps one point per planet (Waypoint.set_personal) and a second record that
## says which clue put it there (usb_clues.gd PIN). Ownership is then decided by comparing the
## two points. This keeps the owner beside the point instead, so nothing has to be compared:
##   {"owner": "" | "player" | "clue:<id>", "at": [x, y, z], "waiting": [id, ...]}
## Rules:
## - The player's flag is only ever changed by the player.
## - A clue takes the flag only when it is free. A clue read while the flag is taken waits
##   (at most MAX_WAITING, oldest first) and gets the flag when it next becomes free.
## - A clue may move or clear the flag only while it is the owner, and only for its own id.
## - A collected clue never holds or regains the flag.

const MAX_WAITING := 8


static func fresh() -> Dictionary:
	return {"owner": "", "at": [], "waiting": []}


static func _v(a: Variant) -> Vector3:
	if a is Array and (a as Array).size() == 3:
		for x: Variant in a:
			if not (x is float or x is int) or not is_finite(float(x)):
				return Vector3.ZERO
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


## A loaded value made safe. Anything malformed becomes "no flag"; a good state is unchanged.
static func clean(raw: Variant) -> Dictionary:
	var out := fresh()
	if not (raw is Dictionary):
		return out
	var owner := str((raw as Dictionary).get("owner", ""))
	var at := _v((raw as Dictionary).get("at"))
	if at != Vector3.ZERO and (owner == "player" or (owner.begins_with("clue:") and owner.length() > 5)):
		out.owner = owner
		out.at = [at.x, at.y, at.z]
	var w: Variant = (raw as Dictionary).get("waiting")
	if w is Array:
		for id: Variant in w:
			if id is String and id != "" and not (id in out.waiting) and "clue:" + id != out.owner and out.waiting.size() < MAX_WAITING:
				out.waiting.append(id)
	return out


static func point(st: Dictionary) -> Vector3:
	return _v(st.at) if st.owner != "" else Vector3.ZERO


static func clue_id(st: Dictionary) -> String:
	return str(st.owner).trim_prefix("clue:") if str(st.owner).begins_with("clue:") else ""


static func _put(st: Dictionary, owner: String, p: Vector3) -> void:
	st.owner = owner
	st.at = [p.x, p.y, p.z]


## The player plants his flag. A clue that held the flag goes back to waiting, first in line.
static func player_set(st: Dictionary, p: Vector3) -> void:
	if not p.is_finite() or p == Vector3.ZERO:
		return
	var was := clue_id(st)
	if was != "" and not (was in st.waiting):
		st.waiting.push_front(was)
		st.waiting = st.waiting.slice(0, MAX_WAITING)
	_put(st, "player", p)


## The player takes the flag down, whoever owned it. A clue's flag taken down by the player is
## dismissed, not queued: he said no to it. `where` gives the next waiting clue its point.
static func player_clear(st: Dictionary, where: Callable = Callable()) -> void:
	st.owner = ""
	st.at = []
	_promote(st, where)


## A clue was read. Returns true when it holds the flag now.
static func clue_read(st: Dictionary, id: String, p: Vector3) -> bool:
	if id == "" or not p.is_finite() or p == Vector3.ZERO:
		return false
	if st.owner == "":
		st.waiting.erase(id)
		_put(st, "clue:" + id, p)
		return true
	if clue_id(st) != id and not (id in st.waiting) and st.waiting.size() < MAX_WAITING:
		st.waiting.append(id)
	return clue_id(st) == id


## The clue's thing has a better known place (the exact spot once its ground is loaded).
static func clue_moved(st: Dictionary, id: String, p: Vector3) -> void:
	if clue_id(st) == id and p.is_finite() and p != Vector3.ZERO:
		_put(st, "clue:" + id, p)


## The clue's thing was collected, by any route.
static func clue_done(st: Dictionary, id: String, where: Callable = Callable()) -> void:
	st.waiting.erase(id)
	if clue_id(st) != id:
		return
	st.owner = ""
	st.at = []
	_promote(st, where)


## where: Callable(id) -> Vector3, ZERO when that clue has nothing to point at any more.
static func _promote(st: Dictionary, where: Callable) -> void:
	while st.owner == "" and not st.waiting.is_empty():
		var id: String = st.waiting.pop_front()
		var p: Vector3 = where.call(id) if where.is_valid() else Vector3.ZERO
		if p.is_finite() and p != Vector3.ZERO:
			_put(st, "clue:" + id, p)
