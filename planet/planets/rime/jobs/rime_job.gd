extends Node3D
## One Rime base's own job (rime_jobs.gd): what all of them share. A job extends this and overrides the
## parts under "For the job". Its numbers and texts stand in its step in data/planets/rime/planet.json:
##   {"do": "job", "id", "count", "text": "...: %d / %d", "done", ..and whatever the job itself needs}
## The card counts `count` pieces of work; call finish(k) once for each. Everything else it must remember
## goes into state() (plain numbers, strings, arrays, dictionaries; whole numbers come back from a save as
## floats, so read them with int()). Nothing is timed and nothing can be lost or spoiled for good.
##
## This node sits at the planet's middle without a turn: place things by their global transforms, or put
## them under a node made with pitch_xf() / stand(), whose own y is up and whose z looks at the rocket pad.
## It also runs on the picture stage (jobs_stage.gd), where field, lumi's script and the hexes are missing:
## use the functions here instead of reaching for them.

var jobs: Node  # rime_jobs.gd, or the picture stage
var world: Node
var step: Dictionary
var _job_planet: String


func setup(from: Node, p_world: Node, of: Dictionary) -> void:
	jobs = from
	world = p_world
	step = of
	_job_planet = PlanetCfg.current


# --- For the job ------------------------------------------------------------------------------------

## Where things go, looked for once and saved: [[x, y, z, hex], ..]. Not fewer than the job needs. If the
## job counts more or less than there are spots, keep them in state() instead and return `count` of them:
## the card's total is never larger than the number of spots.
func plan() -> Array:
	return await spread_spots()


## The spots are known: build what stands there, as state() says (new, half done after a loaded save, or
## all done). May await frames. Called again each time Lumi comes back to the base.
func lay_out() -> void:
	pass


## The card's marker and its line: {"pos": Vector3, "text": String}. It leads to the next sensible place,
## but never gives a puzzle's answer away before a hint is due. {} when there is nothing left.
## Clearing trash first: return clear_first(..).
func focus() -> Dictionary:
	return {}


## The test player stands at focus()["pos"] (within about 2 m): do the next RIGHT thing there, the same way
## a player's keys would (call the same functions). It must finish the job when called again and again.
func use_focus() -> void:
	pass


## Pictures for the stage: [{"name", "set": Callable run before it (may be left out), "eye", "look": global
## Vector3, "night": bool, "wait": seconds}].
func stage_shots() -> Array:
	return []


# --- What a job uses -----------------------------------------------------------------------------------

func state() -> Dictionary:
	return jobs.call("_state")


func spots() -> Array:
	return state().get("spots", [])


func spot_at(k: int) -> Vector3:
	var v: Array = spots()[k]
	return Vector3(v[0], v[1], v[2])


func spot_hex(k: int) -> int:
	return int(spots()[k][3])


## The base's chain has come to this job. Before that its things are scenery and E does nothing.
func due() -> bool:
	return jobs.call("_is_due")


## A base woken before it had its job (an older save) counts as done.
func done(k: int) -> bool:
	return jobs.call("_is_done", k)


func done_count() -> int:
	var n: int = 0
	for k: int in int(step["count"]):
		n += 1 if done(k) else 0
	return n


func all_done() -> bool:
	return done_count() >= int(step["count"])


func finish(k: int) -> void:
	jobs.call("count_done", k)


## The step's line with its count filled in: says(step["text"]).
func says(text: String) -> String:
	return jobs.call("_counted", text)


## Lumi in the game, a stand-in without his script on the stage.
func lumi() -> Node3D:
	return world.get("patch") as Node3D


func on_stage() -> bool:
	return world.get("field") == null


## The base's buildings (null while they are not up). Its own space is plain metres round the middle of
## the yard: global = base().to_global(Vector3(x, base().ground_y(x, z), z)); what stands where:
## rime_bases.gd, rime_more_bases.gd (their L() and G() turn the layout for the site's variant).
func base() -> RimeHubSite:
	return jobs.call("_base") if jobs.has_method("_base") else _base_in(jobs.get("_purpose").sm.prefab(jobs.get("_site")))


# A yard can be rebuilt while this job is looking for snow or putting down props.
# Keep the original base. A new base at the same site needs a fresh layout.
func _same_base(home: Variant) -> bool:
	if _job_planet != PlanetCfg.current or not SiteReach._alive(self) or not SiteReach._alive(home) \
			or not SiteReach._alive(jobs) or not SiteReach._alive(world):
		return false
	if jobs.has_method("_base"):  # picture stage
		return base() == home
	var purpose := jobs.get("_purpose") as HubPurpose
	if not is_instance_valid(purpose) or not SiteReach._alive(purpose.sm) or purpose.site != jobs.get("_site"):
		return false
	var p: SitePrefab = purpose.sm.prefab(purpose.site)
	return SiteReach._alive(p) and p.is_built and _base_in(p) == home


func _base_frame() -> bool:
	var home: RimeHubSite = base()
	await get_tree().process_frame
	return _same_base(home)


static func _base_in(n: Node) -> RimeHubSite:
	if n == null or n is RimeHubSite:
		return n as RimeHubSite
	for c: Node in n.get_children():
		var found: RimeHubSite = _base_in(c)
		if found != null:
			return found
	return null


## A point of the base's own space, on its ground, in the world.
func base_point(x: float, z: float) -> Vector3:
	return base().to_global(Vector3(x, base().ground_y(x, z), z))


func pad() -> Vector3:
	return jobs.call("_pad") if jobs.has_method("_pad") else jobs.get("_purpose").sm.pad_xf(jobs.get("_site")).origin


## The centre of the planet means the landmark isn't up. No surface point is there.
func landmark_foot() -> Vector3:
	if jobs.has_method("_foot"):
		return jobs.call("_foot")
	var purpose := jobs.get("_purpose") as HubPurpose
	if not is_instance_valid(purpose) or not is_instance_valid(purpose.sm) or purpose.site != jobs.get("_site"):
		return Vector3.ZERO
	var mark: Dictionary = purpose.landmark(purpose.site)
	return mark.get("pos", Vector3.ZERO)


func _terrain() -> SphereTerrain:
	return jobs.get("terrain") if on_stage() else (world.get("field") as SphereField).terrain


## The planet's snow under (or over) a point. On the base's own patch use base_point().
func ground(at: Vector3) -> Vector3:
	return _terrain().ground(at.normalized())


## What Lumi would stand on there: the highest ground, deck or floor within 2 m above and below.
func floor_under(at: Vector3) -> Vector3:
	var up: Vector3 = at.normalized()
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + up * 2.0, at - up * 2.0, PhysLayers.WORLD))
	return hit["position"] if not hit.is_empty() else ground(at)


## Upright at `at`, z toward `toward` (the pad when left out).
func stand(at: Vector3, toward: Variant = null) -> Transform3D:
	var to: Vector3 = toward if toward is Vector3 else pad()
	var up: Vector3 = at.normalized()
	var ahead: Vector3 = (to - at).slide(up)
	ahead = ahead.normalized() if ahead.length() > 0.1 else SphereGrid.frame(up).z
	return Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), at)


## `count` spots on different free hexes, step "near" to "far" metres from the pad, "gap" metres apart,
## each one reachable on foot ("in_order": each leads to the next).
func spread_spots() -> Array:
	return await jobs.call("_plan_spots")


## One open, fairly level place for a job that needs room: a spot [x, y, z, hex] with `radius` metres free
## of buildings, water and the yard, as near to the pad as it can. Free of trash heaps after make_room().
func find_pitch(radius: float, near: float = 30.0, far: float = 95.0, not_near: Array = []) -> Array:
	if on_stage():
		return jobs.call("_pitch", radius)
	var field: SphereField = world.get("field") as SphereField
	var reach: TargetReach = TargetReach.for_field(field)
	var cells: Array = jobs.call("_candidates_all", near, far)
	var best: Array = []
	var best_cost: float = INF
	for c: int in cells:
		var at: Vector3 = field.hex_center(c)
		var cost: float = at.distance_to(pad()) * 0.05
		for other: Array in not_near:
			if Vector3(other[0], other[1], other[2]).distance_to(at) < radius + float(other[4] if other.size() > 4 else 6.0) + 3.0:
				cost = INF
		var f: Basis = SphereGrid.frame(at.normalized())
		var low: float = INF
		var high: float = -INF
		for k: int in 13:
			if cost == INF:
				break
			var a: float = TAU * k / 6.0
			var p: Vector3 = at if k == 12 else at + (f.x * cos(a) + f.z * sin(a)) * radius * (0.55 if k < 6 else 1.0)
			var g: Vector3 = field.terrain.ground(p.normalized())
			low = minf(low, g.length())
			high = maxf(high, g.length())
			var up: Vector3 = g.normalized()
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g + up * 14.0, g + up * 0.5, PhysLayers.SOLID))
			if not hit.is_empty() or field.is_water(field.grid.cell_at(up)):
				cost = INF
		if cost == INF:
			continue
		cost += (high - low) * 2.0
		if cost < best_cost and reach.reach(field.terrain.ground(at.normalized())) == "":
			best_cost = cost
			var g0: Vector3 = field.terrain.ground(at.normalized())
			best = [g0.x, g0.y, g0.z, c]
		if not await _base_frame():
			return []
	if best.is_empty():
		push_warning("[rime-jobs] %s: no pitch of %.0f m" % [step["id"], radius])
	return best


## No trash heap within r metres. Call it for every place Lumi must reach or things stand on.
func make_room(at: Vector3, r: float) -> void:
	if on_stage():
		return
	var changed: PackedInt32Array = (world.get("field") as SphereField).clear_piles_near(at, r)
	var view: Object = world.get("view")
	if view != null and view.has_method("piles_changed"):
		for c: int in changed:
			view.call("piles_changed", c)


func is_clean(hex: int) -> bool:
	return on_stage() or (world.get("field") as HexField).is_clean(hex)


## The card while trash is in the way. text: why this hex.
func clear_first(hex: int, text: String) -> Dictionary:
	var field: SphereField = world.get("field") as SphereField
	return {"pos": field.terrain.ground(field.hex_center(hex).normalized()), "text": tr(text), "hex": hex,
		"have": mini(floori((field as HexField).removed_fraction(hex) * 100.0), 99), "need": 100}


## Something to press E at, before a bale that lies there. words: what E does ("turn the tap"), or a
## Callable that says it (already through tr()). can: when it can be used.
func usable(node: Node3D, reach: float, words: Variant, on_use: Callable, can: Callable) -> void:
	var use: Interactables = world.get("interactables") as Interactables
	var says_: Callable = func() -> String: return "E   " + (str((words as Callable).call()) if words is Callable else tr(str(words)))
	use.mark_build(use.register(node, reach, says_, on_use, can), true)


func unusable(node: Node3D) -> void:
	(world.get("interactables") as Interactables).unregister(node)


## A page to read (a diary, a log, a note). All texts already through tr().
func read(header: String, title: String, body: String) -> void:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer == null:
		return
	var orbit: Node = world.get("orbit") as Node
	if orbit != null and orbit.has_method("set_input"):
		orbit.call("set_input", false)
	Audio.play("sweep", 1.3, -4.0)
	viewer.show_doc({"kind": "letter", "header": header, "title": title, "body": body})


func reading() -> bool:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	return viewer != null and viewer.is_open


## A sound of the job's own (a recording may come later under that name), or `else_` until it is there.
func sound(id: String, else_: String, pitch: float = 1.0, db: float = -4.0) -> void:
	Audio.play(id if Audio.has_sound(id) else else_, pitch, db)
