extends CleanMark
## The gate of Cinder Gate, the small story Anvil's marks tell (data/planets/anvil/marks.json): the base is named after
## a gate that nobody remembers. The crew's robots keep back pieces of scrap here and there, and bit by bit a garden
## gate stands again: the first thing Anvil's forges ever made, long before the ship parts.
##
## This is what the marks share. A mark says where it is (plan), builds its finished look (make) and has a look from
## before (before), which come() turns into the finished one while Lumi watches. after() is the finished look at once:
## what make() leaves. Seen from far off, a mark that still waits for him has its look from before.

const Parts := preload("res://planet/planets/anvil/marks/gate_parts.gd")

## The yard faces Cinder Gate. +Z leads back to the base and -Z into the garden.
# The site's decorative slag ridges don't participate in physics. The path
# starts beyond the two heaps on its centre line (AnvilSites.edge_ring, seed 1501).
const YARD := Vector2(-8.0, 68.25)
## Outside the dressing shared by the far hubs, inside their 82 m level pads.
const RING_M: float = 68.0
const INNER_M: float = 53.0  # dry inner apron on a coast
## Where that place is taken they look for the next free one round the base (degrees).
const TRY: Array[float] = [0.0, 9.0, -9.0, 18.0, -18.0, 27.0, -27.0, 36.0, -36.0, 48.0, -48.0, 60.0, -60.0, 75.0, -75.0, 95.0, -95.0, 112.0, -112.0, 130.0, -130.0, 148.0, -148.0, 165.0, -165.0, 180.0]
const PAD_M: float = 15.0        # not under the rocket
const LEVEL_M: float = 0.5       # the ground may be this much off the base's own level

var at: Transform3D              # its place: y up, +Z to whoever comes
var body: Node3D                 # all of it, in at's frame
var _old: bool = false           # it shows its look from before
var _hand: Node3D                # one reachable prompt, only when the mark is finished
var _handle: Vector3
var _words: String
var _on_use: Callable
var _radius: float
var _revealed_walls: Array[StaticBody3D] = []
var _proposed_deg: float
var _pending_half: Vector2
var _retry_at: float = 0.0


# --- To be written by each mark ------------------------------------------------------------------------

func make() -> void:
	pass


func before() -> void:
	pass


func come() -> void:
	pass


func after() -> void:
	pass


# --- The director's side ---------------------------------------------------------------------------------

func stand_point() -> Variant:
	# CleanMarks checks this distance before consuming the moment. A blocked
	# first choice can put the real spot on the other side of the base.
	if _pending_half != Vector2.ZERO and marks.reached(id):
		var base: SitePrefab = sites().sm.prefab(site())
		if base != null and base.is_built and base.is_inside_tree():
			if marks.clock < _retry_at:
				return Vector3.INF
			if not _choose_spot(_proposed_deg, _pending_half):
				_retry_at = marks.clock + 3.0
				return Vector3.INF  # keep the moment pending while every spot is taken
	return at.origin


func stand() -> void:
	body = put(Node3D.new(), at)
	body.name = "Body"
	make()
	if waits(id):
		_prepare()
	elif marks.playing_id != id:
		_offer()


func _prepare() -> void:
	_old = true
	for block: StaticBody3D in _revealed_walls:
		block.collision_layer = 0
	before()


func play() -> void:
	if not Settings.reduced_motion:
		_prepare()
		await come()
	_finish()


func tend(_lumi: Vector3) -> void:
	if _old and not waits(id) and marks.playing_id != id:  # its moment went to a later one
		_finish()


func _finish() -> void:
	_old = false
	after()
	for block: StaticBody3D in _revealed_walls:
		block.collision_layer = PhysLayers.PROP
	_offer()


func _offer() -> void:
	if _hand == null and _on_use.is_valid():
		_hand = use_at(at.translated_local(_handle), _words, _on_use, _radius)


## A moment still to come.
static func waits(mark_id: String) -> bool:
	return mark_id in (CleanMarks.st().get("wait", []) as Array)


## Another mark of the gate is there and has been seen: this one may show it.
func done(mark_id: String) -> bool:
	return marks.reached(mark_id) and not waits(mark_id) and marks.playing_id != mark_id


# --- Its place ------------------------------------------------------------------------------------------

## A place in the gate's yard. The home base stands on one flat plane, wider than the yard.
func yard(x: float, z: float, turn: float = 0.0) -> Transform3D:
	return _level(0, on_ground(YARD.x - x, YARD.y - z, 0.0, 0).origin, PI + turn)


## Long pieces lie flat in the base's frame.
func _level(at_site: int, p: Vector3, yaw: float) -> Transform3D:
	var base: Basis = site_xf(at_site).basis.orthonormalized()
	return Transform3D(base.rotated(base.y, yaw), p)


## No trash, no heaps and no wrecks here.
func claim(key: String, xf: Transform3D, half: Vector2) -> void:
	keep_free(key, xf, half)
	_no_heaps(xf, half)


func _no_heaps(xf: Transform3D, half: Vector2) -> void:
	var field: SphereField = world.get("field") as SphereField
	if field == null:
		return
	var view: Object = world.get("view")
	for c: int in field.clear_piles_near(xf.origin, half.length()):
		if view != null and view.has_method("piles_changed"):
			view.call("piles_changed", c)


## At another base: `deg` round from its front, looking at its middle, or the nearest place to that with room for it.
## Looked for once, when the base's buildings are there, and kept in the save.
func round_base(deg: float, half: Vector2) -> void:
	var own: Variant = CleanMarks.st().get("own")
	var mine: Variant = (own as Dictionary).get(id) if own is Dictionary else null
	if mine is Dictionary and (mine as Dictionary).has("deg"):
		_pending_half = Vector2.ZERO
		at = _on_ring(float(mine["deg"]), float(mine.get("ring_m", RING_M)))
		claim("spot", at, half)
		return
	_proposed_deg = deg
	_pending_half = half
	at = _on_ring(deg, RING_M)
	claim("spot", at, half)


func _choose_spot(deg: float, half: Vector2) -> bool:
	for radius: float in [RING_M, INNER_M]:
		for turn: float in TRY:
			var here: Transform3D = _on_ring(deg + turn, radius)
			if not has_room(here, half):
				continue
			at = here
			state()["deg"] = deg + turn
			state()["ring_m"] = radius
			if turn != 0.0 or radius != RING_M:
				_move_claim(half)
			_pending_half = Vector2.ZERO
			return true
	return false


## The director reserved the proposed spot before the base existed. Register
## a soft footprint at its new position and move loose trash as the director does.
func _move_claim(half: Vector2) -> void:
	var s: OrbitSites = sites()
	var ko: YardKeepOut = s.so.globe.outskirts_keep_out()
	if ko != null:
		ko.add_world("mark_%s_moved" % id, [[at, Rect2(-half, half * 2.0)]], true)
		s.sweep_ground(at.origin, half.length() + 12.0)
	_no_heaps(at, half)


func _on_ring(deg: float, radius: float) -> Transform3D:
	var a: float = deg_to_rad(deg)
	return _level(site(), on_ground(sin(a) * radius, cos(a) * radius).origin, a + PI)


## Dry, level, no wall in it, no other interaction and not under the rocket.
func has_room(xf: Transform3D, half: Vector2) -> bool:
	var field: SphereField = world.get("field") as SphereField
	for p: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var there: Vector3 = xf * Vector3(p.x * half.x, 0.0, p.y * half.y)
		if field.is_water(field.hex_at(there)):
			return false
		if absf((xf.affine_inverse() * field.terrain.ground(there.normalized())).y) > LEVEL_M:
			return false
	if site() > 0 and sites().sm.pad_xf(site()).origin.distance_to(xf.origin) < PAD_M:
		return false
	var use := world.get("interactables") as Interactables
	if use != null:
		for e: Dictionary in use._items:
			if is_instance_valid(e["node"]) and (e["node"] as Node3D).is_inside_tree() and (e["node"] as Node3D).get_parent() != self \
					and (e["node"] as Node3D).global_position.distance_to(xf.origin) < half.length() + float(e["r"]):
				return false
	var box := BoxShape3D.new()
	box.size = Vector3(half.x * 2.0, 3.0, half.y * 2.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = xf.translated_local(Vector3(0.0, 2.1, 0.0))
	q.collision_mask = PhysLayers.SOLID
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# --- Building it -----------------------------------------------------------------------------------------

## A part of it: `fill` lays its shapes into a builder. Under `body` when no node is named.
func part(n: int, fill: Callable, under: Node3D = null, shadow: bool = true) -> MeshInstance3D:
	var b: KitMesh.Builder = Parts.builder(n)
	fill.call(b)
	return Parts.mesh(b, under if under != null else body, shadow)


## An empty node to hang moving parts on.
func joint(pos: Vector3, under: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	(under if under != null else body).add_child(n)
	return n


## Solid, in the mark's own frame.
func wall(pos: Vector3, size: Vector3, on_reveal: bool = false) -> void:
	var block := solid(at.translated_local(pos), size)
	if on_reveal:
		_revealed_walls.append(block)


## The director formats the key. Keep the prompt off the unfinished prop, even on a return visit.
func press(pos: Vector3, words: String, on_use: Callable, radius: float = 2.4) -> void:
	_handle = pos
	_words = words
	_on_use = on_use
	_radius = radius


# --- Its moment ------------------------------------------------------------------------------------------

func rest(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func knock(sound: String, pitch: float = 1.0, db: float = -6.0, pos: Vector3 = Vector3.ZERO) -> void:
	Audio.play_at(sound, at * pos, pitch, db)


## One note of the gate's iron, `step` steps up the scale.
func note(step: int, db: float = -6.0, pos: Vector3 = Vector3.ZERO) -> void:
	Audio.play_at("ding", at * pos, Audio.scale_pitch(step), db, 0.0)


func dust(pos: Vector3, much: float = 1.0) -> void:
	if not Settings.reduced_motion:
		Vfx.burst("dust", at * pos, Color(0.36, 0.31, 0.29, 0.6), much)


func sparks(pos: Vector3, much: float = 0.6) -> void:
	if not Settings.calm_light():
		Vfx.burst("spark", at * pos, Color(1.0, 0.66, 0.3), much)


## Counts one more use and gives how often so far. The first time the message bar says `first`.
func used(first: String = "") -> int:
	var n: int = int(state().get("used", 0)) + 1
	state()["used"] = n
	if n == 1 and first != "":
		tell(first)
	return n


## Go to the handle, including for a rake at one end of a long path.
func demo(p: Node) -> void:
	p.check("the mark offers an interaction", is_instance_valid(_hand))
	if not is_instance_valid(_hand):
		return
	await p.go(_hand.global_position, 0.15)
	p.check("Lumi sees its prompt", p.prompt() != "")
	var was: int = int(state().get("used", 0))
	await p.press()
	p.check("the press reached this mark", int(state().get("used", 0)) > was)
	await p.wait(1.5)
	await p.picture()
