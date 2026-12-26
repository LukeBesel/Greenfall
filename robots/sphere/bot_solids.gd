class_name BotSolids
extends Node3D
## The robots nearest Lumi are solid for him: he walks up against one, can hop onto its back, and no longer
## walks through it. A few bodies only, moved to the robots round him. The robots get out of his way
## themselves (BotHull); if one still shuts him in, it lets him through (LET_S).
## It also tells the crew's swarm where Lumi is and which bodies are floor.

const BODIES: int = 10
const REACH_M: float = 7.0
const TRIM_M: float = 0.05
const CLEAR_M: float = 0.02
const PRESS_S: float = 0.5   # he pushes and gets nowhere this long beside a robot
const LET_S: float = 1.5     # so they let him through this long

var crew: SphereCrew
var _bodies: Array[StaticBody3D] = []
var _bots: Array[SphereBot] = []
var _press_t: float = 0.0
var _let_t: float = 0.0
var _was := Vector3.ZERO
var _ground_t: float = 0.0
var _heaps_t: float = 0.0
var _heaps_key: int = 0
const HEAPS_S: float = 0.7
const HEAP_RINGS: int = 2
const HEAP_LOW_M: float = 0.45  # what is lower than this they drive over


func _ready() -> void:
	process_physics_priority = -5  # before Lumi moves
	process_priority = -5          # before the robots do
	for k: int in BODIES:
		var b := StaticBody3D.new()
		b.name = "Robot%d" % k
		b.collision_layer = 0
		b.collision_mask = 0
		b.add_to_group("bot_solid")
		b.add_child(CollisionShape3D.new())
		add_child(b)
		b.top_level = true
		_bodies.append(b)
		_bots.append(null)


func _lumi() -> Node3D:
	return crew.focus if crew != null and is_instance_valid(crew.focus) else null


func _process(delta: float) -> void:
	var sw: SphereSwarm = crew.swarm if crew != null else null
	if sw == null:
		return
	var lumi := _lumi() as Patch
	if lumi == null or lumi.sphere == null:
		sw.lumi = []
		sw.lumi_at = Vector3.ZERO
		return
	sw.lumi_at = crew.surface.up_at(lumi.global_position)
	sw.lumi_pos = lumi.global_position
	var here: bool = lumi.is_visible_in_tree() and not lumi.has_meta("aboard")
	sw.lumi = [sw.lumi_at, BotHull.SLED_M if lumi.riding_sled() else BotHull.LUMI_M] if here else []
	_heaps_t -= delta
	if _heaps_t <= 0.0:
		_heaps_t = HEAPS_S
		_find_heaps(sw)
	_ground_t -= delta
	if _ground_t <= 0.0:
		_ground_t = 1.0
		sw.ground.clear()
		for n: Node in get_tree().get_nodes_in_group("ground"):
			if n is CollisionObject3D:
				sw.ground.append((n as CollisionObject3D).get_rid())
		for b: StaticBody3D in _bodies:
			sw.ground.append(b.get_rid())


## The heaps on the hexes round Lumi. The list is only a new one when a heap came, went or shrank.
func _find_heaps(sw: SphereSwarm) -> void:
	var f := crew.field as SphereField
	if f == null:
		return
	var out: Array = []
	var key := PackedInt32Array()
	for c: int in crew.grid.cells_around(crew.grid.cell_at(sw.lumi_at), HEAP_RINGS):
		if f.materialized[c] == 0 or (f.hex_piles[c] as Array).is_empty():
			continue
		for p: TrashPiles.Pile in f.piles_of(c):
			if p.top < HEAP_LOW_M or p.reach <= 0.0:
				continue
			out.append([crew.surface.up_at(f.pile_transform(c, p.shape).origin), p.reach])
			key.append_array([c, p.id, roundi(p.reach * 10.0)])
	if hash(key) != _heaps_key:
		_heaps_key = hash(key)
		sw.heaps = out


func _physics_process(delta: float) -> void:
	var lumi := _lumi() as Patch
	if lumi == null or lumi.sphere_motor == null or crew.swarm == null:
		_off()
		return
	_watch(lumi, delta)
	var at := lumi.global_position
	var near: Array = []
	if _let_t <= 0.0 and lumi.is_visible_in_tree():
		for b: SphereBot in crew.swarm.bots:
			var d2 := b.global_position.distance_squared_to(at)
			if d2 < REACH_M * REACH_M and not b.hull.is_empty():
				near.append([d2, b])
		if near.size() > BODIES:
			near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k: int in BODIES:
		var bot: SphereBot = near[k][1] if k < near.size() else null
		_fit(k, bot, at)


func _fit(k: int, bot: SphereBot, lumi_at: Vector3) -> void:
	var body := _bodies[k]
	if bot == null:
		if body.collision_layer != 0:
			body.collision_layer = 0
		_bots[k] = null
		return
	if _bots[k] != bot:
		_bots[k] = bot
		(body.get_child(0) as CollisionShape3D).shape = BotHull.capsule(bot.kind, TRIM_M)
	var s := bot.hull
	body.global_transform = bot.global_transform.orthonormalized() * BotHull.capsule_at(bot.kind, float(s[0]) + 0.06 + BotHull.lift(bot))
	# Solid only once he is clear of it: a robot that got its body beside him never throws him out.
	var r: float = crew.surface.radius
	var deep: float = BotHull.depth(bot.dir, bot.heading, s, crew.surface.up_at(lumi_at), Patch.BODY_R, r)[1]
	if body.collision_layer != 0 or deep < TRIM_M + CLEAR_M:
		body.collision_layer = PhysLayers.ROBOT if deep < 0.25 else 0


## He pushes against a robot and gets nowhere: it has him shut in against a wall or trash.
func _watch(lumi: Patch, delta: float) -> void:
	_let_t = maxf(0.0, _let_t - delta)
	var gone := lumi.global_position.distance_to(_was)
	_was = lumi.global_position
	var met := false
	for hit: KinematicCollision3D in lumi.sphere_motor.hits:
		var who := hit.get_collider() as Node if hit != null else null
		if who != null and who.is_in_group("bot_solid"):
			met = true
	if met and gone < 0.7 * delta:
		_press_t += delta
		if _press_t > PRESS_S:
			_press_t = 0.0
			_let_t = LET_S
	else:
		_press_t = maxf(0.0, _press_t - delta)


func _off() -> void:
	for k: int in BODIES:
		_bodies[k].collision_layer = 0
		_bots[k] = null
