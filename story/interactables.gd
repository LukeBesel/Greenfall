class_name Interactables
extends Node
## Small generic registry of things Patch can walk up to and press E on (easter eggs,
## the bin, ...). Each entry: a Node3D anchor, a reach radius, a prompt ("E   ..."), a callback and
## an optional `enabled` Callable. The slice scene asks it first in try_interact/interact_prompt.

var _items: Array[Dictionary] = []
var _builds: Array[Dictionary] = []  # the entries marked as builds (mark_build)


## Registers an interactable (prompt: String or Callable -> String). Returns the entry so the caller can tweak/remove it later.
func register(anchor: Node3D, radius: float, prompt_: Variant, on_use: Callable, enabled: Callable = Callable(), price: Callable = Callable()) -> Dictionary:
	var e: Dictionary = {"node": anchor, "r": radius, "prompt": prompt_, "use": on_use, "enabled": enabled}
	if price.is_valid():
		e.price = price
	_items.append(e)
	return e


## Marks an entry as a build paid for with E at its own spot (a far base's marked build spots).
## While it can be paid, its spot keeps E whatever Lumi carries or has at his feet (at_build); it
## needs a `price`, or `free` (the trash bin). `keep_m`: how near it keeps E when that is less than its
## reach (a landmark's prompt shows from 11 m). `ready`: only while this holds (its base's work is done).
func mark_build(e: Dictionary, free: bool = false, keep_m: float = INF, ready: Callable = Callable()) -> void:
	e["build"] = true
	e["free"] = free
	e["keep"] = minf(keep_m, float(e["r"]))
	if ready.is_valid():
		e["ready"] = ready
	_builds.append(e)


## Whether Lumi stands at a build spot he can pay for now, and that spot is what E would use:
## anywhere its "Build here" prompt shows, not only in the middle. A bale beside the spot took E:
## pick up, put down, pick up, and the build was never bought (as at the outposts, QA-007).
func at_build(pos: Vector3, up: Vector3) -> bool:
	var close := false
	for i: int in range(_builds.size() - 1, -1, -1):
		var nv: Variant = _builds[i]["node"]
		if not is_instance_valid(nv):
			_builds.remove_at(i)
		elif (nv as Node3D).is_inside_tree() and ((nv as Node3D).global_position - pos).slide(up).length() < float(_builds[i]["keep"]):
			close = true
	if not close:
		return false
	var e: Dictionary = nearest(pos)
	if not bool(e.get("build", false)) or ((e["node"] as Node3D).global_position - pos).slide(up).length() >= float(e["keep"]):
		return false
	if e.has("ready") and not bool((e["ready"] as Callable).call()):
		return false
	if bool(e.get("free", false)):
		return true
	if not e.has("price"):
		return false
	var bill: Dictionary = (e["price"] as Callable).call()
	return not bill.is_empty() and GameState.can_afford_all(bill)


func unregister(anchor: Node3D) -> void:
	for i: int in range(_items.size() - 1, -1, -1):
		if _items[i]["node"] == anchor:
			_items.remove_at(i)


## Whether something to use with E stands within `metres` of a place, usable at the moment or not.
func crowds(pos: Vector3, metres: float) -> bool:
	return _items.any(func(e: Dictionary) -> bool:
		var n: Variant = e["node"]
		return is_instance_valid(n) and (n as Node3D).is_inside_tree() and (n as Node3D).global_position.distance_to(pos) < metres)


func count() -> int:
	return _items.size()


## Closest usable entry in reach of a position (or empty).
func nearest(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = INF
	var best_rank: int = 3
	for i: int in range(_items.size() - 1, -1, -1):
		var e: Dictionary = _items[i]
		var nv: Variant = e["node"]
		if not is_instance_valid(nv):  # [orbB] check before the typed assignment (a freed anchor errors there)
			_items.remove_at(i)
			continue
		var n: Node3D = nv
		if not n.is_inside_tree() or not n.is_visible_in_tree():  # [camp] hidden parents (unbuilt yard builds) too
			continue
		var d: float = Vector2(n.global_position.x - pos.x, n.global_position.z - pos.z).length()
		if JunkCube.planet_radius > 0.0:  # [orbB] round planet: distance along the ground
			var dv: Vector3 = n.global_position - pos
			var u: Vector3 = pos.normalized()
			d = (dv - u * dv.dot(u)).length()
		if d >= float(e["r"]):
			continue
		var en: Callable = e["enabled"]  # after the distance: some of them count a whole base's hexes
		if en.is_valid() and not bool(en.call()):
			continue
		var words := _entry_prompt(e)
		# Nothing on the screen, so no E either (the trash bin with no upgrade to buy). A marked build keeps
		# its spot while it says nothing for a moment (a crane with its load in the air): no bale gets E there.
		if words == "" and not bool(e.get("build", false)):
			continue
		# An entry marked "low" (an animal to pet) never takes E from a thing of the job in reach:
		# a cat sitting by the rocket had the prompt and the key, and the rocket's list did not open.
		# A line to read ("~ ") has nothing to use and comes last. Distance counts only within a rank.
		var rank: int = 2 if words.begins_with("~ ") else (1 if bool(e.get("low", false)) else 0)
		if rank < best_rank or (rank == best_rank and d < best_d):
			best_d = d
			best = e
			best_rank = rank
	return best


## Keep the price tied to this exact interaction. A nearby station can take
## focus from a build spot between physics ticks.
func prompt(pos: Vector3, bill: Dictionary = {}) -> String:
	bill.clear()
	var e: Dictionary = nearest(pos)
	if e.is_empty():
		return ""
	if e.has("price"):
		bill.merge(e.price.call())
	return _entry_prompt(e)


static func _entry_prompt(e: Dictionary) -> String:
	var p: Variant = e["prompt"]
	return str((p as Callable).call()) if p is Callable else str(p)


## A job may keep its spot even when the prompt disappears or only shows a note (HUD._prompt_text).
static func wants_e(e: Dictionary) -> bool:
	var line := _entry_prompt(e)
	return not line.is_empty() and not line.begins_with("~ ")


## Uses the nearest entry; returns true if something was used.
func try_use(pos: Vector3) -> bool:
	var e: Dictionary = nearest(pos)
	if e.is_empty():
		return false
	(e["use"] as Callable).call()
	return true
