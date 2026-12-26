class_name OchreMoment
extends Node3D
## One side moment of Ochre. A moment's script overrides what it needs of the first block; the rest are
## its tools. OchreMoments owns it, builds it when Lumi comes near and takes it down when he leaves.
## Things put into the moment's own node are freed by clear().

var id: String = ""
var all: OchreMoments
var planned: bool = false
var built: bool = false

var _used: Array[Node3D] = []  # what has a prompt


# --- What a moment says about itself -------------------------------------------------------------

## The base it stands at (0 depot, 1 Fallen Wheel, 2 Spring Terraces, 3 Bench Cut, 4 Mirror Field,
## 5 Truck Stop OH-7, 6 Slag Dunes, 7 Sun-Glass Flats).
func base() -> int:
	return 0


## How many parts it has. count() against this is what the card's goal shows.
func parts() -> int:
	return 1


## Once, before any trash is laid near it: keep its ground free with keep_free().
func plan() -> void:
	pass


## Lumi is near: put everything there as the save has it.
func build() -> void:
	pass


## Three or four times a second while it stands.
func tend(_lumi: Vector3) -> void:
	pass


## Where the card's marker goes: the next thing to do, null when there is none.
func target() -> Variant:
	return null


## Whether E is wanted at target() (for the test player).
func wants_press() -> bool:
	return true


## The state in which everything is done, for pictures and checks (--ochre-moment-done).
func finish_all() -> void:
	set_count(parts())


# --- Tools: where ----------------------------------------------------------------------------------

func distance_m(pos: Vector3) -> float:
	return (all.land.hub_dirs[base()] * all.land.terrain.R).distance_to(pos)


## The base's own buildings stand (their colliders and its ground patch with them).
func can_build() -> bool:
	var p: SitePrefab = all.sites().sm.prefab(base())
	return p != null and p.is_built and p.is_inside_tree()


## The base's frame: x, z along the ground, y up, its middle at the origin. As planet/planets/ochre/hubs.gd uses it.
func site_xf(site: int = -1) -> Transform3D:
	return all.sites().sm.sites[base() if site < 0 else site]["transform"]


## A place in the base's frame, on the ground, turned by `yaw` radians.
func on_ground(x: float, z: float, yaw: float = 0.0, site: int = -1) -> Transform3D:
	var s: Transform3D = site_xf(site)
	return ground_xf((s * Vector3(x, 0.0, z)).normalized(), s.basis.rotated(s.basis.y.normalized(), yaw).z)


## A frame on the ground in this direction from the planet's middle, +Z towards `front`.
## Near a base its own ground patch lies over the terrain: the higher of the two counts.
func ground_xf(dir: Vector3, front: Vector3) -> Transform3D:
	var up: Vector3 = dir.normalized()
	var z: Vector3 = front.slide(up).normalized()
	var at: Vector3 = all.land.mesh_ground(up)
	var patch: Variant = patch_ground(up)
	if patch is Vector3 and (patch as Vector3).length() > at.length():
		at = patch
	return Transform3D(Basis(up.cross(z).normalized(), up, z).orthonormalized(), at)


## The solid ground a ray from above meets there (null: none, or its colliders are not there yet).
func patch_ground(up: Vector3) -> Variant:
	if not is_inside_tree():
		return null
	var foot: Vector3 = all.land.terrain.ground(up)
	var q := PhysicsRayQueryParameters3D.create(foot + up * 14.0, foot - up * 3.0, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return hit.get("position") if not hit.is_empty() and (hit["normal"] as Vector3).dot(up) > 0.8 else null


## No trash and no props are laid on this ground. `half`: metres to each side of xf's middle. From plan() only.
## Trash round the depot is laid before the land is planned: what lies there already moves off.
func keep_free(key: String, xf: Transform3D, half: Vector2) -> void:
	all.land.keep_out.add_world("ochre_moment_%s_%s" % [id, key], [[xf, Rect2(-half, half * 2.0)]], true)
	var sites: OrbitSites = OrbitSites.of(all.world)
	if sites != null and sites.sm != null:
		sites.sweep_ground(xf.origin, half.length() + 12.0)


# --- Tools: what the save keeps --------------------------------------------------------------------

## This moment's own dictionary. Whole numbers come back from a save as 3.0: read them with int().
func state() -> Dictionary:
	var every: Dictionary = GameState.flags.get(OchreMoments.STATE, {})
	if not every.has(id):
		every[id] = {}
		GameState.flags[OchreMoments.STATE] = every
	return every[id]


func stat() -> String:
	return "ochre_m_" + id


func count() -> int:
	return int(GameState.stats.get(stat(), 0))


func set_count(n: int) -> void:
	GameState.stats[stat()] = clampi(n, 0, parts())


func is_done() -> bool:
	return count() >= parts()


# --- Tools: things in it ---------------------------------------------------------------------------

func put(n: Node3D, xf: Transform3D) -> Node3D:
	if n.get_parent() == null:
		add_child(n)
	n.global_transform = xf
	return n


## A place to press E at. `words`: a tr() text with one %s for the key, or a Callable that gives it ("" = no prompt).
func use_at(xf: Transform3D, words: Variant, on_use: Callable, radius: float = 3.2) -> Node3D:
	var n := Node3D.new()
	put(n, xf)
	var use: Interactables = all.world.get("interactables") as Interactables
	if use != null:
		var text: Variant = words if words is Callable else (words as String) % "E"
		use.mark_build(use.register(n, radius, text, on_use), true)
		_used.append(n)
	return n


func drop_use(n: Node3D) -> void:
	_used.erase(n)
	var use: Interactables = all.world.get("interactables") as Interactables
	if use != null:
		use.unregister(n)


## A solid box in xf's frame, its foot on the ground.
func solid(xf: Transform3D, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.PROP
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position.y = size.y * 0.5
	b.add_child(cs)
	put(b, xf)
	return b


## A prop built with the art kit, one mesh per material. The build Callable gets a KitMesh.Builder.
static func kit(seed_v: int, make: Callable, clean: bool = true) -> MeshInstance3D:
	var b := KitMesh.Builder.new(5200 + seed_v, OchreSites.KIT_PALETTE, "repaired" if clean else "ruined")
	make.call(b)
	return KitMesh.instance(b, "repaired" if clean else "ruined", false)


## WREN says it (the caller gives tr("...")).
func say(text: String) -> void:
	var w: Wren = all.world.get("wren") as Wren
	if w != null and w.awake():
		w.speak(text, w.stage())


## A part is done: a small chime that climbs with the count. The last one is a fanfare and `last` as a toast.
func did_part(n: int, at: Vector3, last: String) -> void:
	set_count(n)
	Vfx.burst("sparkle", at, OchreLampLine.WARM, 0.9)
	if n >= parts():
		Audio.play("fanfare", 1.0, -8.0)
		EventBus.toast.emit(last, "reward")
	else:
		Audio.play("chime", 0.8 + 0.4 * float(n) / parts(), -8.0)


## Lumi has gone: everything it put up is freed. Its save stays.
func clear() -> void:
	for n: Node3D in _used.duplicate():
		drop_use(n)
	for c: Node in get_children():
		c.queue_free()
