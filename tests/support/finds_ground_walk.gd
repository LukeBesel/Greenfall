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


## Every sample uses the same collision mask and excludes the find's whole collision
## tree. A boot, an exhibit or a TV can have its own solid box above the actual floor.
static func _floor(f: SphereField, space: PhysicsDirectSpaceState3D, up: Vector3, own: Array[RID]) -> Dictionary:
	var g := f.terrain.ground(up)
	var top := TargetReach.BRIDGE_M if Bellford.deck_at(g) else SiteReach.FLOOR_UP_M
	var ray := PhysicsRayQueryParameters3D.create(g + up * top,
			g - up * (f.terrain.water_drop + SiteReach.STEP_UP_M), PhysLayers.WORLD, own)
	return space.intersect_ray(ray)


## A rolling planet can put deep snow above the range of the placement ray.
## As in TargetReach._roofed, a roof has an underside and space below it. A drift
## shows only its back from underneath. Check for another surface below a real roof.
static func _buried(space: PhysicsDirectSpaceState3D, p: Vector3, own: Array[RID]) -> bool:
	var up := p.normalized()
	var sky := p + up * TargetReach.SKY_M
	var down := PhysicsRayQueryParameters3D.create(sky, p + up * 0.1, PhysLayers.WORLD, own)
	if space.intersect_ray(down).is_empty():
		return false
	var above := PhysicsRayQueryParameters3D.create(p + up * 0.3, sky, PhysLayers.WORLD, own)
	above.hit_back_faces = false
	var underside := space.intersect_ray(above)
	if underside.is_empty():
		return true
	var ceiling: Vector3 = underside["position"]
	if (ceiling - p).dot(up) <= 1.9:
		return true
	down.from = ceiling - up * 0.05
	return not space.intersect_ray(down).is_empty()


## Check actual collision triangles at the four sides. Lumi can stand by an edge
## if the other three sides are level. Ignore the item's box here too.
static func _deck(f: SphereField, space: PhysicsDirectSpaceState3D, p: Vector3, own: Array[RID]) -> bool:
	var up := p.normalized()
	var g := f.terrain.ground(up)
	var h := (p - g).dot(up)
	if Bellford.deck_at(g):
		var bridge: BellfordBridge = Bellford.inst.bridge
		var local := bridge.to_local(g)
		return absf(bridge.deck_h(local.x) - local.y - h) < 0.15
	var frame := SphereGrid.frame(up)
	var level := 0
	for offset: Vector3 in [frame.x, frame.z, -frame.x, -frame.z]:
		var d := (up * f.terrain.R + offset * TargetReach.DECK_M).normalized()
		var hit := _floor(f, space, d, own)
		if hit.is_empty() or (hit["collider"] as Node).is_in_group("ground"):
			continue
		var point: Vector3 = hit["position"]
		if absf((point - f.terrain.ground(d)).dot(d) - h) < 0.15:
			level += 1
	return level >= 3


## Measure the loaded face, including a lowered beach or a site's own floor.
static func ground_fault(f: SphereField, item: Node3D) -> String:
	var at := item.global_position
	if not at.is_finite() or at.is_zero_approx():
		return "invalid position"
	var up := at.normalized()
	var g := f.terrain.ground(up)
	var space := item.get_world_3d().direct_space_state
	var own: Array[RID] = []
	if item is CollisionObject3D:
		own.append((item as CollisionObject3D).get_rid())
	for body: CollisionObject3D in item.find_children("*", "CollisionObject3D", true, false):
		own.append(body.get_rid())
	var hit := _floor(f, space, up, own)
	if hit.is_empty():
		return "no floor"
	var p: Vector3 = hit["position"]
	var gap := (at - p).dot(up)
	if absf(gap) > CONTACT_M:
		return "%.3f m %s the floor" % [absf(gap), "above" if gap > 0 else "under"]
	var height := (p - g).dot(up)
	if f.is_water(f.hex_at_exact(at)) and height <= CONTACT_M and not Bellford.deck_at(g):
		return "in water"
	if TargetReach.rolling() and _buried(space, p, own):
		return "under a drift or a deck"
	if height > SiteReach.STEP_UP_M and not (hit["collider"] as Node).is_in_group("ground"):
		if not _deck(f, space, p, own):
			return "a ledge without room for Lumi"
		# The independent floor check above has a different purpose from the walk's
		# test that the player can physically reach the item and use the prompt.
		if TargetReach.for_field(f, space, item)._solid(up, null, height):
			return "deck blocked above the floor"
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
