class_name BaseReveal
extends Node
## [h4] A new base level, shown. It is the biggest purchase of the hour, and everything it changed
## had already happened behind the workbench by the time the player closed it. This compares the base
## before and after, waits for the screen to close (and for a planet that builds its yard anew), then
## runs one calm wave outward from Lumi: new pieces rise where they stand, dust settles round them,
## and the building reveal's light and trail (MachineReveal) lead to the best of it with the level's
## name. The camera stays with the player. Reads only what the site prefab shows, so it is the same
## on every planet. Looks only: solids, saves and rules never wait for it.

const REACH_M: float = 48.0   # what the player can see from the bench
const WAVE_M_S: float = 14.0  # how fast the wave runs outward
const RISE_S: float = 0.9
const FLAT_M: float = 0.5     # ground, plates, decals: just there
const TALL_M: float = 6.0     # houses don't grow out of the ground: they stand, in dust and light
const SPOTS: int = 7
const LIGHTS: int = 3         # soft pillars besides the named one
const APART_M: float = 4.5
const LENS_M: float = 9.0     # no pillar nearer the camera than this: it would cut the picture in two
const WAIT_S: float = 25.0    # a yard that never finishes gets no show

var world: Node
var title: String = ""
var _had: Dictionary = {}    # what stood before: node ids and shapes
var _solid: Dictionary = {}  # bodies that were on
var _t: float = 0.0
var _rising: Array = []      # [node, its scale, delay]
var _puffs: Array = []       # [point, delay, sounds]
var _live: bool = false


## Before the change. Null when there is no base to look at (tests, the title).
static func begin(p_world: Node) -> BaseReveal:
	var p: SitePrefab = _site(p_world)
	var gone: bool = p == null or p.content == null
	if gone and not _waiting(p_world):
		return null
	var r := BaseReveal.new()
	r.name = "BaseReveal"
	r.world = p_world
	if gone:  # the yard is still being built anew for the level just bought: its show knows what stood, this one the name
		return r
	for n: Node in p.content.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g.is_visible_in_tree():
			r._had[g.get_instance_id()] = true
			r._had[_mark(g)] = true
	for n: Node in p.content.find_children("*", "StaticBody3D", true, false):
		if (n as StaticBody3D).collision_layer != 0:
			r._solid[n.get_instance_id()] = true
	return r


## After it. `p_title` is the level's name.
func show_change(p_title: String) -> void:
	title = p_title
	var old: Node = world.get_node_or_null("BaseReveal")
	if old:  # two levels in one visit: one show, for both
		_had = (old as BaseReveal)._had if not (old as BaseReveal)._live else _had
		_solid = (old as BaseReveal)._solid if not (old as BaseReveal)._live else _solid
		old.name = "BaseRevealOld"
		old.set_process(false)  # not one more frame: it would show its own name first
		old.queue_free()
	world.add_child(self)


## A level bought a moment ago whose show has not begun yet.
static func _waiting(w: Node) -> bool:
	var r: BaseReveal = w.get_node_or_null("BaseReveal") as BaseReveal if w else null
	return r != null and not r._live


static func _site(w: Node) -> SitePrefab:
	if w == null or not w.is_inside_tree():
		return null
	var so: Object = w.get("orbit") as Object
	var globe: Object = so.get("globe") as Object if so else null
	var sm: SiteManager = globe.get("site_manager") as SiteManager if globe else null
	return sm.prefab(0) if sm and sm.prefabs.size() > 0 else null


## The same piece in a yard that was built anew has another id, but this place and size.
static func _mark(g: GeometryInstance3D) -> Vector3i:
	var box: AABB = g.global_transform * g.get_aabb()
	return Vector3i((box.get_center() * 2.0).round()) * 64 + Vector3i((box.size * 3.0).round())


func _process(delta: float) -> void:
	_t += delta
	if not _live:
		var p: SitePrefab = _site(world)
		if world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
			_t = 0.0
		elif p != null and p.is_built and p.content != null:
			_live = true
			_t = 0.0
			_start(p)
		elif _t > WAIT_S:
			queue_free()
		return
	var busy: bool = false
	for r: Array in _rising:
		if not is_instance_valid(r[0]):
			continue
		var k: float = clampf((_t - float(r[2])) / RISE_S, 0.02, 1.0)
		busy = busy or k < 1.0
		(r[0] as Node3D).scale = (r[1] as Vector3) * Vector3(1.0, 1.0 - pow(1.0 - k, 3.0) if k > 0.02 else 0.02, 1.0)
	while not _puffs.is_empty() and _t >= float(_puffs[0][1]):
		var f: Array = _puffs.pop_front()
		var at: Vector3 = f[0]
		Vfx.burst("dust", at + at.normalized() * 0.3, FxPalette.dust(0.5), 1.6)
		if bool(f[2]):
			Audio.play("clunk", 0.9, -12.0, 0.06)
	if not busy and _puffs.is_empty():
		queue_free()


func _exit_tree() -> void:
	for r: Array in _rising:
		if is_instance_valid(r[0]):
			(r[0] as Node3D).scale = r[1]
	_rising.clear()


func _start(p: SitePrefab) -> void:
	var lumi: Node3D = world.get("patch") as Node3D
	var from: Vector3 = lumi.global_position if lumi else p.anchor_xf("bench").origin
	var up: Vector3 = p.global_basis.y.normalized()
	var ground := func(x: Vector3) -> Vector3: return x - up * (x - from).dot(up)
	var calm: bool = Settings.reduced_motion
	var spots: Array[Vector3] = []
	for n: Node in p.content.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree() or _had.has(g.get_instance_id()) or _had.has(_mark(g)):
			continue
		var box: AABB = g.get_aabb()
		var tall: float = box.size.y * g.global_basis.y.length()
		if tall < FLAT_M:
			continue
		var wide: bool = maxf(box.size.x, box.size.z) > 14.0
		# Where it meets the player's side. A mesh merged over the whole yard has no one place.
		var mid: Vector3 = ground.call(g.global_transform * box.get_center())
		var near: Vector3 = mid
		if tall > TALL_M:
			near = mid.move_toward(from, minf(maxf(box.size.x, box.size.z) * 0.5, mid.distance_to(from) * 0.6))
		var d: float = 0.0 if wide else near.distance_to(from)
		if d > REACH_M:
			continue
		if not wide or tall > TALL_M:
			spots.append(near)
		if tall <= TALL_M and not wide and not calm:  # a yard-wide mesh (Ochre builds its ground anew at every level) stays up
			_rising.append([g, g.scale, d / WAVE_M_S])
	for n: Node in p.content.find_children("*", "StaticBody3D", true, false):  # each prop of the merged ones
		var b := n as StaticBody3D
		if b.collision_layer == 0 or _solid.has(b.get_instance_id()):
			continue
		for c: Node in b.get_children():
			var cs := c as CollisionShape3D
			if cs and not cs.disabled and not (cs.shape is ConcavePolygonShape3D):
				spots.append(ground.call(cs.global_position))
	var picked: Array[Vector3] = pick(spots, from)
	var bench: Vector3 = ground.call(p.anchor_xf("bench").origin)
	if picked.is_empty():  # a level that changes only the light and the sky: the bench it was bought at
		picked = [bench]
	var view: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = view.global_position if view else from
	var best: Vector3 = lead(picked, from, -view.global_basis.z if view else Vector3.ZERO, eye, bench)
	MachineReveal.reveal(world, title, best, false)
	var lit: int = 0
	for at: Vector3 in picked:
		var d: float = at.distance_to(from) / WAVE_M_S
		_puffs.append([at, d, _puffs.size() < 4])
		if at != best and lit < LIGHTS and at.distance_to(eye) > LENS_M:
			lit += 1
			MachineReveal.light(world, at)
	for r: Array in _rising:  # flat until the wave is there
		(r[0] as Node3D).scale = (r[1] as Vector3) * Vector3(1.0, 0.02, 1.0)


## Up to SPOTS places within reach, nearest first, none crowding another.
static func pick(spots: Array[Vector3], from: Vector3) -> Array[Vector3]:
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
	var out: Array[Vector3] = []
	for s: Vector3 in spots:
		if out.size() >= SPOTS or s.distance_to(from) > REACH_M:
			break
		if out.all(func(o: Vector3) -> bool: return o.distance_to(s) >= APART_M):
			out.append(s)
	return out


## The place the name and the trail go to: the nearest one in the picture that is not in the lens and
## a few steps off, else `bench`, which the player is standing at. A light behind them is no moment.
static func lead(spots: Array[Vector3], from: Vector3, look: Vector3, eye: Vector3, bench: Vector3) -> Vector3:
	for s: Vector3 in spots:
		if s.distance_to(eye) > LENS_M and s.distance_to(from) > 3.0 and (s - eye).normalized().dot(look) > 0.75:
			return s
	return bench
