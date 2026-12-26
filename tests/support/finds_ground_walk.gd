extends "res://tools/find_proof.gd"
## Run with bash tests/run_finds_ground.sh. The ordinary find walk does the hops, checks
## TargetReach and tries the actual interaction. Here we also measure the loaded floor
## and fetch the crew's finds, which have no fixed base for that walk to visit.

const CONTACT_M: float = 0.05
const CENTRE := &"finds_ground"
var _measured: Dictionary = {}


func _ready() -> void:
	# A child of the slice, ready before its parent decides whether to load a game.
	DevHooks.args["fresh"] = "1"
	SaveManager.enabled = false
	Settings.no_write = true
	super._ready()


## Measure against the collision triangles, including the lowered beach and the site's
## own floor. Repeating terrain.ground() alone would just reproduce the placement.
static func ground_fault(f: SphereField, item: Node3D) -> String:
	var at := item.global_position
	if not at.is_finite() or at.is_zero_approx():
		return "invalid position"
	var up := at.normalized()
	var g := f.terrain.ground(up)
	var space := item.get_world_3d().direct_space_state
	var own: Array[RID] = []
	for body: StaticBody3D in item.find_children("*", "StaticBody3D", true, false):
		own.append(body.get_rid())
	# The same ceiling as Lumi's placement ray. Never rest a find on its own box,
	# on another prop or on a pile that disappears when this hex is cleaned.
	var ray := PhysicsRayQueryParameters3D.create(g + up * SiteReach.FLOOR_UP_M,
			g - up * (f.terrain.water_drop + SiteReach.STEP_UP_M), PhysLayers.WORLD, own)
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return "no floor"
	var p: Vector3 = hit["position"]
	var gap := (at - p).dot(up)
	if absf(gap) > CONTACT_M:
		return "%.3f m %s the floor" % [absf(gap), "above" if gap > 0 else "under"]
	if f.is_water(f.hex_at_exact(at)) and (p - g).dot(up) <= 0.0:
		return "in water"
	var reach := TargetReach.for_field(f, space, item)
	if own.is_empty() and reach.buried(g, 0.0):
		return "under a drift or a deck"
	if (p - g).dot(up) > SiteReach.STEP_UP_M and not (hit["collider"] as Node).is_in_group("ground"):
		if reach.on_deck(g).distance_to(p) > CONTACT_M:
			return "a ledge without room for Lumi"
	return ""


func _find(kind: String, id: String, n: Node3D, hid: int, kept: Callable, listed: Callable, shelf: Array, picture: String, trigger: String = "") -> void:
	# A base can lay its finds 300 m away, well outside Lumi's collision ring.
	var stream := _so.globe.streamer
	var cell := _f.grid.cell_at_exact(n.global_position)
	var chunk := _f.grid.cell_chunk[cell]
	stream.set_centre(CENTRE, n.global_position, SphereStreamer.BODY, 0.0)
	var loaded: bool = await _until(func() -> bool: return stream.has_collision(chunk), 30.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	stream.remove_centre(CENTRE)
	if not is_instance_valid(n) or not n.is_inside_tree():
		_line(false, kind, id + " vanished while its ground loaded")
		return
	var reason := ground_fault(_f, n) if loaded else "floor did not load"
	_line(reason == "", "ground", "%s %s, hex %d%s" % [kind, id, cell, "" if reason == "" else ": " + reason])
	if kind in ["keepsake", "CD", "crew"]:
		_measured[id] = true
	await super._find(kind, id, n, hid, kept, listed, shelf, picture, trigger)


## The ordinary walk finishes all the land first. A crew can then turn up a late
## find on any nearby clean hex, the same fallback as CrewFinds._look().
func _crews_finish(sm: SiteManager) -> void:
	await super._crews_finish(sm)
	if Treasures.crew(_planet).is_empty():
		return
	var pad := sm.pad_xf(_base)
	_lumi.place_on_sphere(pad.origin + pad.basis.y * 0.3, pad.basis.z)
	_so.hub_frame.check_now()
	var crew := _so.hub_frame.node("CrewFinds") as CrewFinds
	if crew == null:
		_line(false, "crew", "no CrewFinds host")
		return
	for d: Dictionary in Treasures.crew(_planet):
		var id: String = d["id"]
		var entry: Dictionary = {}
		for e: Dictionary in crew.placed:
			if e["id"] == id:
				entry = e
		if entry.is_empty():
			var cells := crew._near_cells(crew.frame_cells)
			if CrewFinds._spots().has(id) or cells.is_empty() or not crew.uncover(d, cells):
				_line(false, "crew", id + " has no place here")
				continue
			entry = crew.placed[-1]
		var before := Treasures.crew_tally(_planet).x
		var kept := func() -> bool: return Treasures.is_found(id)
		var listed := func() -> bool: return Treasures.crew_tally(_planet).x == before + 1
		await _find("crew", id, entry["node"], int(entry["hex"]), kept, listed, [], "")


func _done() -> void:
	for d: Dictionary in Treasures.all(_planet) + Treasures.cds(_planet):
		var id: String = d["id"]
		if not _measured.has(id):
			_line(false, "ground", id + " was never checked")
	print("[finds-ground] %s: %d named finds and hidden CDs checked, %d failures" % [_planet, _measured.size(), _fails.size()])
	super._done()
