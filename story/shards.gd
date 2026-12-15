class_name ShardSystem
extends Node3D
## Places Memory Shards in hexes; a shard surfaces (a small glowing recorder) when its hex is
## cleaned. Walk up and press E to read it. Found shards persist and also restore WREN's memory.

var world: Node
var docs: Array = []
var _placed: Dictionary = {}  # hex id -> shard index
var _visible: Dictionary = {}  # hex id -> Node3D
var _globe: bool = false  # [orbB] on the walkable globe: the start hub's region (slice_orbit.gd)


func setup() -> void:
	docs = Economy.read_json("res://data/shards.json").get("shards", [])
	var rng := RandomNumberGenerator.new()
	rng.seed = world.field.seed_value + 77
	var candidates: Array[int] = []
	var so: Node = world.get("orbit")
	_globe = so != null  # [orbB] the globe: the start hub's region, nearest the hub first
	var cells: Variant = (so.get("globe") as OrbitPlanet).grid.cells_around((so.get("globe") as OrbitPlanet).start_cell(), SiteManager.REGION_RINGS) if _globe else range(world.field.hex_count())
	var f: HexField = world.field
	for id: int in cells:
		if f.hex_hub[id] == 0 and not f.is_water(id) and not (_globe and (f as SphereField).cells.has_flag(id, SphereCells.F_SITE)):
			candidates.append(id)
	var hub_c: Vector3 = (so.get("globe") as OrbitPlanet).field.hex_center((so.get("globe") as OrbitPlanet).start_cell()) if _globe else Vector3.ZERO
	# Act 1 shards near the hub first; deterministic shuffle by distance + noise.
	candidates.sort_custom(func(a: int, b: int) -> bool:
		return f.hex_center(a).distance_to(hub_c) + rng.randf() * 0.0 < f.hex_center(b).distance_to(hub_c))
	var k: int = 0  # the start region's shards (no "hub") keep their places: the same draws in the same order
	for i: int in docs.size():
		if hub_of(docs[i]) != "":
			continue
		var pick: int = mini(1 + k * 3 + rng.randi_range(0, 2), candidates.size() - 1)
		k += 1
		_placed[candidates[pick]] = i
	if _globe:
		_place_hub_shards(so.get("globe"), k)
	EventBus.hex_cleaned.connect(func(hid: int, _p: Vector3, _b: BigNum) -> void: _reveal(hid, true))
	reveal_clean()


## The initial save and crews returning from another planet can both leave
## clean ground without a live hex_cleaned event. Surface unread recorders
## silently. Taking a recorder remains the only way to read it.
func reveal_clean() -> void:
	for hid: int in _placed:
		if world.field.is_clean(hid):
			_reveal(hid, false)


## A shard's base (data/shards.json "hub": a data/planets.json hubs[] id), or "" for the start region's.
static func hub_of(doc: Variant) -> String:
	return str((doc as Dictionary).get("hub", "")) if doc is Dictionary else ""


## A hub-bound shard's base: {planet, site, name} (name in English; tr() it to show), or {} if unknown.
static func hub_info(doc: Variant) -> Dictionary:
	var hid: String = hub_of(doc)
	if hid == "":
		return {}
	var pid: String = str((doc as Dictionary).get("planet", "verdance"))
	for e: Dictionary in HubPlan.entries(pid):
		if str(e.get("id", "")) == hid:
			return {"planet": pid, "site": int(e["site"]), "name": str(e.get("name", hid))}
	return {}


## [shards] Shards with a "hub" lie in that base's own area: one of the dry land cells of its region
## nearest the town, just past the town's own ground (its site cells), as the start region's do.
## Only what the world is made with decides it (not the pad or the cells cleaned since), with a
## seed made from the world seed and the hub id, so it is the same cell on every load; found shards
## are saved by id, so old saves keep theirs. At the start base it comes after the start region's
## own. Bases this planet doesn't have keep theirs unplaced. spot() puts it on reachable open ground.
const HUB_PICK: int = 12  # drawn from this many cells nearest the town
var site_of: Dictionary = {}  # hex id -> hub site index, for hub-bound shards (TargetAudit checks each at its hub)


func _place_hub_shards(g: OrbitPlanet, start_taken: int) -> void:
	var f: SphereField = world.field
	for i: int in docs.size():
		var info: Dictionary = hub_info(docs[i])
		if info.is_empty() or str(info["planet"]) != g.planet_id or int(info["site"]) >= g.sites.size():
			continue
		var site: int = int(info["site"])
		var c0: int = int(g.sites[site]["cell"])
		var centre: Vector3 = f.hex_center(c0)
		var near: Array[int] = []
		for id: int in g.grid.cells_around(c0, SiteManager.REGION_RINGS):
			if not f.is_water(id) and not f.cells.has_flag(id, SphereCells.F_SITE):
				near.append(id)
		near.sort_custom(func(a: int, b: int) -> bool: return f.hex_center(a).distance_to(centre) < f.hex_center(b).distance_to(centre))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%d:%s" % [f.seed_value, hub_of(docs[i])])
		var k: int = (start_taken * 3 + 1 if site == 0 else 0) + rng.randi_range(0, HUB_PICK - 1)
		while k < near.size() and _placed.has(near[k]):
			k += 1
		if k >= near.size():
			push_warning("[shards] no land cell for %s at %s" % [str(docs[i]["id"]), hub_of(docs[i])])
			continue
		_placed[near[k]] = i
		site_of[near[k]] = site


## Where the shard in hex hid surfaces (and the beacon stands before it does).
## [v4world] Owner playtest 3 #55: on the globe, the nearest reachable open ground to the hex's
## spot (TargetReach: not in a building, a lake, on steep ground or walled in); re-checked when
## more footprints are known (YardKeepOut.version).
var _spots: Dictionary = {}  # hex id -> [keep-out version, Vector3]


func spot(hid: int) -> Vector3:
	if not _globe:
		return world.field.hex_center(hid) + Vector3(1.2, 0.0, 0.8)
	var t: TargetReach = TargetReach.for_world(world, true)
	var ver: int = t.keep_out.version if t.keep_out else 0
	var c: Variant = _spots.get(hid)
	if c is Array and int(c[0]) == ver:
		return c[1]
	var fr: Basis = SphereGrid.frame(world.field.hex_center(hid).normalized())
	var p: Vector3 = t.open_spot((world.field.hex_center(hid) + fr.x * 1.2 + fr.z * 0.8).normalized())
	_spots[hid] = [ver, p]
	return p


## [v4world] #55: surfaced shards move when more building footprints become known (a town that
## finished building after they surfaced), so none is left inside a building.
var _ko_ver: int = -1
var _ko_t: float = 0.0


func _process(delta: float) -> void:
	_ko_t -= delta
	if not _globe or _ko_t > 0.0:
		return
	_ko_t = 2.0
	for hid: int in site_of:  # [shards] a base's shard whose cell went under a building there (cleared, no clean event)
		if world.field.hex_hub[hid] != 0:
			_reveal(hid, false)
	if _visible.is_empty():
		return
	var t: TargetReach = TargetReach.for_world(world)
	var ver: int = t.keep_out.version if t and t.keep_out else 0
	if ver == _ko_ver:
		return
	_ko_ver = ver
	for hid: int in _visible:
		var pos: Vector3 = spot(hid)
		(_visible[hid] as Node3D).global_transform = Transform3D(SphereGrid.frame(pos.normalized()), pos)


func found(i: int) -> bool:
	return str(docs[i]["id"]) in GameState.flags.get("shards_found", [])


func _reveal(hid: int, fresh: bool) -> void:
	if not _placed.has(hid) or found(int(_placed[hid])) or _visible.has(hid):
		return
	var pos: Vector3 = spot(hid)
	var node := Node3D.new()
	add_child(node)
	node.global_position = pos
	if _globe:  # [orbB] the same offset in the cell's own frame, on the ground, upright
		node.global_transform = Transform3D(SphereGrid.frame(pos.normalized()), pos)
	var mi := MeshInstance3D.new()
	mi.mesh = AssetLib.model_mesh_lite("portable_cassette_player" if AssetLib.has_model("portable_cassette_player") else "boombox", 2000)
	mi.scale = Vector3.ONE * 0.6
	node.add_child(mi)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.5, 0.85, 1.0)
	glow.light_energy = 1.2
	glow.omni_range = 2.0
	glow.position = Vector3(0, 0.4, 0)
	node.add_child(glow)
	_visible[hid] = node
	if fresh:
		Vfx.burst("sparkle", pos + OrbitUp.up(pos) * 0.4, Color(0.5, 0.85, 1.0))
		EventBus.toast.emit(tr("A memory shard lay under the trash."), "story")


## [onboard] Where the next unread shard is, for the purple waypoint: a surfaced one (read it), else
## the nearest hex still hiding one (clean it). {pos, surfaced} or {}.
func waypoint(from: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = INF
	for hid: int in _visible:
		var n: Node3D = _visible[hid]
		var d: float = n.global_position.distance_to(from)
		if d < bd:
			bd = d
			best = {"pos": n.global_position, "surfaced": true}
	if not best.is_empty():
		return best
	for hid: int in _placed:
		if found(int(_placed[hid])) or world.field.is_clean(hid):
			continue
		var c: Vector3 = world.field.hex_center(hid)
		var d2: float = c.distance_to(from)
		if d2 < bd:
			bd = d2
			best = {"pos": spot(hid) if _globe else c, "surfaced": false, "hex": hid}  # [v4world] #55: where it will surface, on open ground
	return best


## Returns the shard index within reach of a position, or -1.
func nearby(pos: Vector3) -> int:
	for hid: int in _visible:
		var n: Node3D = _visible[hid]
		if n.global_position.distance_to(pos) < 2.0:
			return int(_placed[hid])
	return -1


func take(pos: Vector3) -> Dictionary:
	for hid: int in _visible:
		var n: Node3D = _visible[hid]
		if n.global_position.distance_to(pos) < 2.0:
			var i: int = int(_placed[hid])
			var list: Array = GameState.flags.get("shards_found", [])
			list.append(str(docs[i]["id"]))
			GameState.flags["shards_found"] = list
			GameState.inc_stat("shards_found")
			n.queue_free()
			_visible.erase(hid)
			Audio.play("ding", 0.8, -6.0)
			return docs[i]
	return {}
