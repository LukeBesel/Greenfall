class_name TargetReach
extends RefCounted
## [v4world] Owner playtest 3 #55: "The objective led me under a building I can't get to. Every
## target must be reachable." One test for every collectible and objective target on the globe
## (memory shards, outposts, eggs, CDs, the First Seed greenhouse,
## the purple beacon's point), and the nearest reachable open ground when a spot fails it.
##
## A ground point is FREE when it is:
##   - dry (its cell isn't a lake cell),
##   - outside every building footprint (YardKeepOut.in_building: the start town's, every hub
##     town's and outskirts', the hinterland's; footprints are grown 1 m, so Lumi's box fits),
##   - not steep (rise over 1 m below MAX_RISE: Lumi's motor slides back past 42 degrees),
##   - with `space` set (colliders near Lumi): no solid collider (PhysLayers.SOLID) in a slim
##     Lumi-sized probe there, except colliders under `ignore` (the target's own model).
## A target is REACHABLE when a free point within REACH_M of it leads out over free ground to
## ESCAPE_M from it (no courtyard walled in by buildings, no island of dry cells in a lake).
## Footprints that aren't registered yet (a hub town still building, hinterland hexes not
## decided) can't be seen: callers re-check once they are (YardKeepOut.version).
## Audit: godot --headless --path . -- --fresh --orbit --target-reach  (exit 1 if any fails).

const STEP_M: float = 1.0
const REACH_M: float = 2.0
const ESCAPE_M: float = 26.0
const SEARCH_M: float = 64.0
const MAX_RISE: float = 0.62  # tan(32 deg)
const PROBE := Vector3(0.9, 0.7, 0.9)
const PROBE_Y: float = 0.25 + 0.45
const MAX_FLOOD: int = 5000

var field: SphereField
var terrain: SphereTerrain
var keep_out: YardKeepOut
var space: PhysicsDirectSpaceState3D
var ignore: Node
var _q: PhysicsShapeQueryParameters3D
var _own_top: float = 0.0  # set_down on a planet with ground of its own: how high over the globe's to look from
var _firm: bool = false  # set_down: a wide, flat heap of trash is no deck, it goes as he cleans
var _on_heap: bool = false  # what the last _surface_h() met


## The test for a globe field (null on the flat game). p_space: also probe colliders (only
## loaded near Lumi).
static func for_field(f: HexField, p_space: PhysicsDirectSpaceState3D = null, p_ignore: Node = null) -> TargetReach:
	if not (f is SphereField):
		return null
	var t := TargetReach.new()
	t.field = f
	t.terrain = (f as SphereField).terrain
	var kc: Callable = (f as SphereField).keep_out
	t.keep_out = kc.get_object() as YardKeepOut if kc.is_valid() else null
	t.ignore = p_ignore
	t.space = p_space
	return t


static func for_world(w: Node, with_physics: bool = false, p_ignore: Node = null) -> TargetReach:
	if w == null or w.get("field") == null:
		return null
	var sp: PhysicsDirectSpaceState3D = null
	if with_physics and w is Node3D and w.is_inside_tree():
		sp = (w as Node3D).get_world_3d().direct_space_state
	return for_field(w.get("field") as HexField, sp, p_ignore)


## Why a ground direction isn't free ("" when it is): "water", "building", "steep", "solid".
func why(d: Vector3) -> String:
	d = d.normalized()
	var g: String = why_ground(d)
	if g != "":
		return g
	if space and _own_top > 0.0:
		return _why_own(d)
	if space:
		var low: bool = _solid(d)
		var bridge: bool = Bellford.deck_at(terrain.ground(d))
		var h: float = _deck_h(d) if low or bridge else 0.0
		if bridge and h <= 0.0 and _surface_h(d, null) > 0.0:  # something stands on the bridge: the river bed under it is no place
			low = true
		if low and h <= 0.0 or h > 0.0 and _solid(d, null, h):
			return "solid"
	return ""


## How high a deck Lumi walks on lies over the ground here (Tidewell's bases stand on stilts), 0
## where there is none. A deck is level this far to three sides or
## more (Lumi may stand by its edge); the top of a bench or a crate is not.
const DECK_M: float = 1.5


func _deck_h(d: Vector3) -> float:
	var h: float = _surface_h(d, null)
	if h <= 0.0 or _firm and _on_heap:
		return 0.0
	var g: Vector3 = terrain.ground(d)
	if Bellford.deck_at(g):  # its deck is known: over the banks and the bed under it nothing would look level
		var b: BellfordBridge = Bellford.inst.bridge
		var l: Vector3 = b.to_local(g)
		return h if absf(b.deck_h(l.x) - l.y - h) < 0.15 else 0.0  # else something stands on it
	var f: Basis = SphereGrid.frame(d)
	var level: int = 0
	for o: Vector3 in [f.x, f.z, -f.x, -f.z]:
		if absf(_surface_h((d * terrain.R + o * DECK_M).normalized(), null) - h) < 0.15:
			level += 1
	return h if level >= 3 else 0.0


## A ground point (open_spot gives those) raised onto the deck over it, for what is to stand there. The
## point itself where no deck is, or where something stands on it. Needs `space`.
func on_deck(p: Vector3) -> Vector3:
	if space == null:
		return p
	var d: Vector3 = p.normalized()
	var h: float = _deck_h(d)
	return p if h <= 0.0 or _solid(d, null, h) else terrain.ground(d) + d * h


## Where something is set down for Lumi at p: open ground near it, or the deck there. why_ground knows
## the globe's own ground only and says "water" on a deck over a lake: one right at p still counts.
func set_down(p: Vector3) -> Vector3:
	var d: Vector3 = p.normalized()
	var g: Vector3 = terrain.ground(d)
	var over_lake: bool = why_ground(d) == "water" and not (keep_out and keep_out.in_building(d))
	if space and rolling():
		_own_top = maxf((p - g).dot(d), 0.0) + 1.0  # no higher over him, or E does not reach it
		var at: Vector3 = g if over_lake and _own_h(d, _own_top) > 0.1 and _why_own(d) == "" else open_spot(p)
		at += at.normalized() * _own_h(at.normalized(), _own_top)
		_own_top = 0.0
		return at
	_firm = true
	var to: Vector3 = on_deck(g) if over_lake else g
	if to == g:
		to = on_deck(open_spot(p))
	_firm = false
	return to


## A prefab planet's base has ground of its own over the globe's (Rime's drifts, Ochre's dunes), up to
## several metres high and hollow below: a look from the globe's ground up is a look from inside it.
static func rolling() -> bool:
	return not PlanetCfg.uses_towns(PlanetCfg.current_or("verdance"))


const SKY_M: float = 60.0


## Metres from the globe's ground up to a site's own at d, seen from `from_m` up. Junk is no ground.
func _own_h(d: Vector3, from_m: float) -> float:
	var g: Vector3 = terrain.ground(d)
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(g + d * from_m, g, PhysLayers.WORLD))
	return 0.0 if hit.is_empty() else ((hit["position"] as Vector3) - g).dot(d)


## Whether what lies over a surface h up at d is a roof he can stand under. From below a roof shows its
## front and a drift only its back; and nothing may lie between (a drift under a roof).
func _roofed(d: Vector3, h: float) -> bool:
	var g: Vector3 = terrain.ground(d)
	var ray := PhysicsRayQueryParameters3D.create(g + d * (h + 0.3), g + d * SKY_M, PhysLayers.WORLD)
	ray.hit_back_faces = false
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty():
		return false
	var roof: float = ((hit["position"] as Vector3) - g).dot(d)
	return roof > h + 1.9 and _own_h(d, roof - 0.05) <= h + 0.1


## why() on such ground: inside a drift or a block, on a slope he can't walk, or on top of a crate.
func _why_own(d: Vector3) -> String:
	var h: float = _own_h(d, _own_top)
	if _own_h(d, SKY_M) > h + 0.1 and not _roofed(d, h):
		return "solid"
	var f: Basis = SphereGrid.frame(d)
	for o: Vector3 in [f.x, f.z]:
		var a: float = _own_h((d * terrain.R + o).normalized(), _own_top) - h
		var b: float = _own_h((d * terrain.R - o).normalized(), _own_top) - h
		if maxf(absf(a), absf(b)) > MAX_RISE or absf(a + b) > 0.5:
			return "steep"
	return "solid" if _solid(d, null, h + 0.2) else ""


## Whether the globe's ground at p lies under a drift, or under the deck he stands on (`feet` metres over
## it): no place to put him. A roof over his head does not count.
func buried(p: Vector3, feet: float) -> bool:
	if space == null or not rolling():
		return false
	var d: Vector3 = p.normalized()
	return _own_h(d, feet + 0.5) > SURFACE_M or _own_h(d, SKY_M) > SURFACE_M and not _roofed(d, _own_h(d, SURFACE_M))


## why() without the collider probe (footprints, water, slope only): the walk out uses this.
func why_ground(d: Vector3) -> String:
	var c: int = field.grid.cell_at(d)
	if c < 0 or (field.is_water(c) and not Bellford.deck_at(terrain.ground(d))):  # [O088] the repaired Wend Bridge is land (as Patch._water_at)
		return "water"
	if keep_out and keep_out.in_building(d):
		return "building"
	if _steep(d):
		return "steep"
	return ""


func is_free(d: Vector3) -> bool:
	return why(d) == ""


func _steep(d: Vector3) -> bool:
	var f: Basis = SphereGrid.frame(d)
	var R: float = terrain.R
	var h0: float = terrain.height(d)
	for o: Vector3 in [f.x, f.z, -f.x, -f.z]:
		if absf(terrain.height((d * R + o).normalized()) - h0) > MAX_RISE:
			return true
	return false


## `up_m`: how high over the globe's ground the feet are (on a site's own ground).
func _solid(d: Vector3, soft: Node = null, up_m: float = 0.0) -> bool:
	if _slim and _q_slim == null:
		_q_slim = PhysicsShapeQueryParameters3D.new()
		var body := CylinderShape3D.new()
		body.radius = SLIM_R
		body.height = SLIM_H
		_q_slim.shape = body
		_q_slim.collision_mask = PhysLayers.SOLID
	if _q == null:
		_q = PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = PROBE
		_q.shape = box
		_q.collision_mask = PhysLayers.SOLID
	var g: Vector3 = terrain.ground(d)
	var q: PhysicsShapeQueryParameters3D = _q_slim if _slim else _q
	q.transform = Transform3D(SphereGrid.frame(d), g + d * ((SLIM_Y if _slim else PROBE_Y) + up_m))
	for hit: Dictionary in space.intersect_shape(q, 8):
		var co: Object = hit.get("collider")
		if co is Node:
			if ignore and (ignore == co or ignore.is_ancestor_of(co as Node)):
				continue
			if (co as Node).is_in_group("ground"):
				continue
			if soft != null:  # [v11jump] junk goes as he cleans: heaps, loose big pieces
				if co is CollisionObject3D and ((co as CollisionObject3D).collision_layer & PhysLayers.MOUND) != 0:
					continue
				if soft.is_ancestor_of(co as Node):
					continue
		return true
	return false


## Whether free ground from d leads out to ESCAPE_M from it (a walk on a STEP_M grid in d's
## tangent frame, outward first, so open ground answers in a few dozen steps).
func escapes(d: Vector3) -> bool:
	d = d.normalized()
	return is_free(d) and _leads_out(d)


## The walk out goes by the ground alone, so its answer holds until a building is added or the bridge
## is mended. The beacon asks about the same few places again and again.
static var _out: Dictionary = {}  # direction -> leads out
static var _out_for: Array = []


func _leads_out(d: Vector3) -> bool:
	var now: Array = [field.get_instance_id(), keep_out.get_instance_id() if keep_out else 0, keep_out.version if keep_out else 0, Bellford.bridge_fixed()]
	if now != _out_for or _out.size() > 500:
		_out_for = now
		_out.clear()
	if not _out.has(d):
		_out[d] = _walk_out(d)
	return _out[d]


func _walk_out(d: Vector3) -> bool:
	var f: Basis = SphereGrid.frame(d)
	var R: float = terrain.R
	var lim: int = int(ESCAPE_M / STEP_M)
	var seen: Dictionary = {Vector2i.ZERO: true}
	var stack: Array[Vector2i] = [Vector2i.ZERO]
	var n: int = 0
	var nb: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not stack.is_empty() and n < MAX_FLOOD:
		var at: Vector2i = stack.pop_back()
		# Looked at only when it is its turn: going straight out, most neighbours never get one.
		if at != Vector2i.ZERO and why_ground((d * R + (f.x * at.x + f.z * at.y) * STEP_M).normalized()) != "":
			continue
		n += 1
		if at.x * at.x + at.y * at.y >= lim * lim:
			return true
		# Push the neighbours, the most outward last (it's popped first).
		var nxt: Array[Vector2i] = []
		for o: Vector2i in nb:
			var q: Vector2i = at + o
			if not seen.has(q):
				seen[q] = true
				nxt.append(q)
		nxt.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
		stack.append_array(nxt)
	return n >= MAX_FLOOD  # a big walled area is still a lot of ground: count it as open


## "" when the target at p can be reached (a free point within REACH_M leads out), else why
## not: the reason at p itself ("building", "water", ...) or "shut" (walled in).
func reach(p: Vector3) -> String:
	var d: Vector3 = p.normalized()
	var f: Basis = SphereGrid.frame(d)
	var R: float = terrain.R
	var w0: String = why(d)
	for r: float in [0.0, 1.0, REACH_M]:
		var k_n: int = 1 if r == 0.0 else 8
		for k: int in k_n:
			var a: float = TAU * k / k_n
			var q: Vector3 = (d * R + (f.x * cos(a) + f.z * sin(a)) * r).normalized()
			if escapes(q):
				return ""
	return w0 if w0 != "" else "shut"


## [v8fix] Shut-in pockets round p: free ground points (colliders counted when `space` is set)
## within r_in of p, on a step-m grid, that no free path joins to the edge of a box r_box out.
## Lumi can't walk into such a pocket but could be dropped, pushed or hop in, and not get out
## (the bot trap by Gantry Works' outpost: a junk mound wedged in among the ruin's colliders).
## Returns the number of pocket points (0 = none).
func pockets(p: Vector3, r_in: float = 6.0, r_box: float = 10.0, step: float = 0.5) -> int:
	var d: Vector3 = p.normalized()
	var f: Basis = SphereGrid.frame(d)
	var R: float = terrain.R
	var n: int = int(r_box / step)
	var free: Dictionary = {}
	for zi: int in range(-n, n + 1):
		for xi: int in range(-n, n + 1):
			var qd: Vector3 = (d * R + (f.x * xi + f.z * zi) * step).normalized()
			if why(qd) == "":
				free[Vector2i(xi, zi)] = true
	var seen: Dictionary = {}
	var stack: Array[Vector2i] = []
	for q: Vector2i in free:
		if absi(q.x) == n or absi(q.y) == n:
			seen[q] = true
			stack.append(q)
	while not stack.is_empty():
		var at: Vector2i = stack.pop_back()
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = at + o
			if free.has(q) and not seen.has(q):
				seen[q] = true
				stack.append(q)
	var lim2: float = (r_in / step) * (r_in / step)
	var shut: int = 0
	last_shut.clear()
	for q: Vector2i in free:
		if not seen.has(q) and float(q.x * q.x + q.y * q.y) <= lim2:
			shut += 1
			last_shut.append(q)
	return shut


var last_shut: Array[Vector2i] = []  # the last pockets() call's shut-in points (grid steps in p's frame)


## Metres from the globe's ground up to the lowest surface Lumi could stand on at d, 0 where nothing
## lies on it. Looks no higher than SURFACE_M, so a roof or a crane overhead is not the floor.
const SURFACE_M: float = 1.6
const BRIDGE_M: float = 12.0  # the Wend Bridge's deck is higher over the river bed, with nothing above it


func _surface_h(d: Vector3, soft: Node) -> float:
	_on_heap = false
	var g: Vector3 = terrain.ground(d)
	var top: float = BRIDGE_M if Bellford.deck_at(g) else SURFACE_M
	var ray := PhysicsRayQueryParameters3D.create(g + d * top, g, PhysLayers.SOLID)
	if ignore is CollisionObject3D:
		ray.exclude = [(ignore as CollisionObject3D).get_rid()]
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty() or (hit["collider"] as Node).is_in_group("ground"):
		return 0.0
	if soft != null and soft.is_ancestor_of(hit["collider"] as Node):
		return 0.0
	_on_heap = hit["collider"] is CollisionObject3D and (hit["collider"] as CollisionObject3D).collision_layer & PhysLayers.MOUND != 0
	return ((hit["position"] as Vector3) - g).dot(d)


var last_room: Dictionary = {}  # where the last shut_in() that said yes could walk: see in_room()


## [v11jump] Lumi hopped in here: is there a WALKING way out? A flood over free ground with the
## colliders counted (0.5 m steps) from d; true when it never gets `r_m` away (he is shut in by
## walls, props or water). Junk does not count: heaps and loose pieces (`soft`: the junk view) go as
## he cleans. `hover`: lakes are open (Hover Jets). The spot itself counts as free (he is on it, maybe
## pressed against a wall). Needs `space`. Used by Patch's pocket rescue (player/patch.gd).
## A prefab planet's site has rolling ground of its own over the globe's (dunes, drifts). It is no
## wall while it can be walked up: the rescue moved Lumi off a knee-high dune on Ochre, over and over.
func shut_in(d: Vector3, soft: Node = null, hover: bool = false, r_m: float = 9.0, step: float = 0.5, most: int = 2500) -> bool:
	if space == null:
		return false
	d = d.normalized()
	var f: Basis = SphereGrid.frame(d)
	var R: float = terrain.R
	var lim: int = int(r_m / step)
	var seen: Dictionary = {Vector2i.ZERO: true}
	var own: bool = rolling()
	var high: Dictionary = {Vector2i.ZERO: _surface_h(d, soft) if own else 0.0}  # metres over the globe's ground
	var stack: Array[Vector2i] = [Vector2i.ZERO]
	var n: int = 0
	var gone: Dictionary = {}
	last_room = {}
	var nb: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var cap: int = int(float(most) * 0.25 / (step * step))
	while not stack.is_empty() and n < cap:
		var at: Vector2i = stack.pop_back()
		n += 1
		gone[at] = true
		if at.x * at.x + at.y * at.y >= lim * lim:
			return false
		var nxt: Array[Vector2i] = []
		for o: Vector2i in nb:
			var q: Vector2i = at + o
			if seen.has(q):
				continue
			seen[q] = true
			var qd: Vector3 = (d * R + (f.x * q.x + f.z * q.y) * step).normalized()
			var g: String = why_ground(qd)
			# (Close by, the walls themselves are asked: a footprint is a metre wider than its house.)
			if g != "" and not (g == "water" and hover) and not (g == "building" and _slim):
				continue
			if own:
				var h: float = _surface_h(qd, soft)
				# A step down is a way out (he drops off a slab). His body then clears the edge he comes from.
				if h - float(high[at]) > step * MAX_RISE or _solid(qd, soft, maxf(h, float(high[at]))):
					seen.erase(q)  # too steep from this side, maybe not from another
					continue
				high[q] = h
			elif _solid(qd, soft):
				continue
			nxt.append(q)
		nxt.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
		stack.append_array(nxt)
	if n < cap:
		last_room = {"frame": f, "step": step, "at": gone}
	return n < cap  # a big walled area is a lot of ground, not a pocket


## shut_in asked again with Lumi's own round body and quarter-metre steps. The square probe on
## half-metre steps finds no way through a gap he fits: on the start town alone it called 309 patches
## shut that he walks out of (tools/explore.gd, pockets), and the lift took him from beside a bin.
const SLIM_R: float = 0.45  # Patch.BODY_R less what a quarter step can miss by
const SLIM_H: float = 0.5   # from what he hovers over (data/patch.json max_step 0.45) to his head
const SLIM_Y: float = 0.46 + 0.25
var _slim: bool = false
var _q_slim: PhysicsShapeQueryParameters3D


func shut_in_close(d: Vector3, soft: Node = null, hover: bool = false) -> bool:
	_slim = true
	var shut: bool = shut_in(d, soft, hover, 9.0, 0.25)
	_slim = false
	return shut


## Indoors with no way out: something overhead, and the flood of shut_in never gets out of the room,
## however roomy (the site office on Ochre is 25 m long: from its middle no wall is within shut_in's 9 m).
const ROOF_M: float = 40.0
const ROOM_M: float = 30.0
const ROOM_STEP_M: float = 0.5  # no more: a probe right inside a wall meets nothing, and must not be the only one there
const ROOM_STEPS: int = 5000  # 1250 m2 of floor


func indoors(p: Vector3, soft: Node = null, hover: bool = false) -> bool:
	if space == null:
		return false
	var u: Vector3 = p.normalized()
	var q := PhysicsRayQueryParameters3D.create(p + u * ROOF_M, p + u, PhysLayers.WORLD)  # from above: a roof's top always stops it
	if ignore is CollisionObject3D:
		q.exclude = [(ignore as CollisionObject3D).get_rid()]
	return not space.intersect_ray(q).is_empty() and shut_in(u, soft, hover, ROOM_M, ROOM_STEP_M, ROOM_STEPS)


## Whether p lies on the ground the last shut_in() that said yes went over (`room`: its last_room), or
## a step off it: against the wall there is floor its grid did not land on.
func in_room(room: Dictionary, p: Vector3) -> bool:
	if room.is_empty():
		return false
	var f: Basis = room["frame"]
	var at := Vector2i(roundi(p.dot(f.x) / float(room["step"])), roundi(p.dot(f.z) / float(room["step"])))
	for x: int in [-1, 0, 1]:
		for y: int in [-1, 0, 1]:
			if (room["at"] as Dictionary).has(at + Vector2i(x, y)):
				return true
	return false


## The nearest ground point to p that is free and leads out (p's own ground point when it does),
## searched on rings STEP_M apart out to SEARCH_M. p's ground point when nothing is found.
## avoid: optional Callable(world_point) -> bool for spots the caller rules out too.
func open_spot(p: Vector3, avoid: Callable = Callable()) -> Vector3:
	var d: Vector3 = p.normalized()
	if escapes(d) and not (avoid.is_valid() and bool(avoid.call(terrain.ground(d)))):
		return terrain.ground(d)
	var f: Basis = SphereGrid.frame(d)
	var R: float = terrain.R
	var r: float = STEP_M * 1.5
	while r <= SEARCH_M:
		var k_n: int = maxi(8, int(TAU * r / (STEP_M * 1.5)))
		var a0: float = float(hash(Vector2i(int(r * 10.0), 7)) % 360) * PI / 180.0  # no fixed bias toward +x
		for k: int in k_n:
			var a: float = a0 + TAU * k / k_n
			var q: Vector3 = (d * R + (f.x * cos(a) + f.z * sin(a)) * r).normalized()
			if not is_free(q):
				continue
			if avoid.is_valid() and bool(avoid.call(terrain.ground(q))):
				continue
			if escapes(q):
				return terrain.ground(q)
		r += STEP_M * 1.5
	return terrain.ground(d)


## [v4world] Where the purple beacon may stand for a target at p: p itself unless it lies inside
## a building footprint or a collider (or on water, or walled in), else the nearest open ground.
static func beacon_point(w: Node, p: Vector3) -> Vector3:
	var t: TargetReach = for_world(w, true)
	if t == null:
		return p
	var d: Vector3 = p.normalized()
	var reason: String = t.why(d)
	if reason == "" and t.escapes(d):
		return p
	return t.open_spot(p)
