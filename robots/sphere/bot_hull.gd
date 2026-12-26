class_name BotHull
extends RefCounted
## The drawn body of a robot near Lumi, as a rod along it: `half` as thick as the robot is wide, `front` and
## `back` metres long. A robot's spot on the globe is one point, and the walls round it are circles, so its
## bucket went through walls and it knew nothing of Lumi at all (Lucas, 26 Dec 2026: "I keep seeing bots drive
## through lumi and things"). After a step the rod is moved out of whatever it met: solid things (asked of the
## physics engine), the other robots, and last Lumi, who is never pushed.
## Only robots that move within FULL_M of Lumi ask for the solid things; the rest keep the circles.

## Half width, front, back (m) of each kind as drawn.
const SIZE: Dictionary = {
	"scoopie": [0.42, 0.87, 0.49], "finder": [0.42, 0.75, 0.50], "haulbug": [0.485, 0.74, 0.80], "multibot": [0.42, 0.75, 0.55],
	"seedling": [0.32, 0.35, 0.35], "drip": [0.30, 0.48, 0.30], "skimmer": [0.45, 0.54, 0.60], "keeper": [0.40, 0.40, 0.43],
	"frost_plow": [0.52, 0.76, 0.53], "sand_sifter": [0.49, 0.75, 0.70], "dredger": [0.55, 0.96, 0.77], "scrap_cutter": [0.61, 0.98, 0.75],
}
const FULL_M: float = 45.0
const CLOSE_M: float = 16.0  # nearer than this in every frame
const FAR_EVERY: int = 3
const LUMI_M: float = 0.56  # his body is half a metre round
const SLED_M: float = 1.0
const OVER_M: float = 1.0   # he is hopping over it, or stands on something
const LOW_M: float = 0.32   # a kerb, a flat box: driven over
const BOX_M: float = 0.55
const OUT_M_S: float = 1.6  # how fast it is moved out of a thing it stands in already
const HELD_S: float = 1.6   # pressed against a thing this long with somewhere to go: no way round it
const FREE_S: float = 2.5   # so it may pass small things, rather than stand there for good.
							# Walls too, if it is still held after that: it was in one to begin with.
const SOLID: int = PhysLayers.WORLD | PhysLayers.PROP | PhysLayers.MOUND | PhysLayers.CUBE

static var _shapes: Dictionary = {}  # kind -> its capsule, its box
static var _query: PhysicsShapeQueryParameters3D


static func size_of(type_id: String) -> Array:
	return SIZE.get(type_id, SIZE["scoopie"])


## What must stay clear of solid things: its body from LOW_M up, a hand's breadth inside the drawn sides.
static func box(type_id: String) -> BoxShape3D:
	var key := type_id + "box"
	if not _shapes.has(key):
		var s := size_of(type_id)
		var b := BoxShape3D.new()
		b.size = Vector3(float(s[0]) * 2.0 - 0.1, BOX_M, float(s[1]) + float(s[2]) - 0.1)
		_shapes[key] = b
	return _shapes[key]


## A lying capsule as long as the robot, shared by all of its kind. `trim` makes it that much thinner.
static func capsule(type_id: String, trim: float = 0.0) -> CapsuleShape3D:
	var key := "%s%.2f" % [type_id, trim]
	if not _shapes.has(key):
		var s := size_of(type_id)
		var c := CapsuleShape3D.new()
		c.radius = float(s[0]) - trim
		c.height = maxf(float(s[1]) + float(s[2]) - trim * 2.0, c.radius * 2.0)
		_shapes[key] = c
	return _shapes[key]


## Where the middle of that capsule lies in the robot's own frame, on its side.
static func capsule_at(type_id: String, up_m: float) -> Transform3D:
	var s := size_of(type_id)
	return Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, up_m, (float(s[2]) - float(s[1])) * 0.5))


## From the rod of a robot at `dir` to the point `p`: the way out of it (tangent, unit) and how deep `p`'s
## circle of `radius` lies in it (m, 0 or less: clear). Both unit directions on a globe of radius `r`.
static func depth(dir: Vector3, heading: Vector3, hull: Array, p: Vector3, radius: float, r: float) -> Array:
	var to: Vector3 = SphereMath.tangent(p - dir, dir) * r
	var half: float = hull[0]
	var along := clampf(to.dot(heading), half - float(hull[2]), float(hull[1]) - half)
	var off: Vector3 = to - heading * along
	var d := off.length()
	return [-off / d if d > 0.001 else heading.cross(dir), half + radius - d]


## The height its model is drawn at over its own ground: a yard slab, a snowfield.
static func lift(bot: SphereBot) -> float:
	var v := bot.visual as RobotVisual
	return v.floor_up() if v != null else 0.0


## Whether Lumi is close by and on its level: not hopping over it, nor on a roof.
static func meets_lumi(bot: SphereBot) -> bool:
	var sw := bot.swarm
	if sw.lumi.is_empty() or sw.lumi_at.distance_to(bot.dir) * bot.surface.radius > 8.0:
		return false
	var above: float = (sw.lumi_pos - bot.global_position).dot(bot.dir) - lift(bot)
	return above > -OVER_M * 1.3 and above < OVER_M


## Moves `bot` out of what its last step (`moved` metres) brought it into. True when something held it.
static func settle(bot: SphereBot, round_me: Array[SphereBot], lumi_near: bool, moved: float, delta: float) -> bool:
	var r: float = bot.surface.radius
	var most: float = moved + OUT_M_S * delta
	var held := false
	if moved > 0.0005:
		# Further off, every third frame is enough: a robot drives a hand's breadth in that time.
		if bot.swarm.lumi_at.distance_to(bot.dir) * r < CLOSE_M:
			held = _out_of_things(bot, most, r)
		elif (Engine.get_process_frames() + bot.get_index()) % FAR_EVERY == 0:
			held = _out_of_things(bot, most * FAR_EVERY, r)
			bot.was_held = held
		else:
			held = bot.was_held
	var own: float = maxf(bot.hull[1], bot.hull[2])
	for other: SphereBot in round_me:
		var reach: float = (own + maxf(other.hull[1], other.hull[2])) / r if not other.hull.is_empty() else 0.0
		if other.dir.distance_squared_to(bot.dir) > reach * reach:
			continue
		# The one ahead has the way, else two robots push each other to a standstill.
		var ahead: float = (other.dir - bot.dir).dot(bot.heading) * r
		if ahead < 0.0 and other.moving_speed > 0.05:
			continue
		var worst: Array = [Vector3.ZERO, 0.0]
		for z: float in [float(other.hull[1]) - float(other.hull[0]), 0.0, float(other.hull[0]) - float(other.hull[2])]:
			var p: Vector3 = (other.dir + other.heading * (z / r)).normalized()
			var hit := depth(bot.dir, bot.heading, bot.hull, p, other.hull[0], r)
			if float(hit[1]) > float(worst[1]):
				worst = hit
		if float(worst[1]) > 0.0:
			_shift(bot, worst[0], minf(float(worst[1]), most), r)
			held = true
	if lumi_near:
		var lumi: Array = bot.swarm.lumi
		var hit := depth(bot.dir, bot.heading, bot.hull, lumi[0], lumi[1], r)
		if float(hit[1]) > 0.0:
			_shift(bot, hit[0], minf(float(hit[1]), most + OUT_M_S * delta), r)
			held = true
			_out_of_things(bot, most + OUT_M_S * delta, r)
	return held


static func _shift(bot: SphereBot, way: Vector3, metres: float, r: float) -> void:
	bot.dir = (bot.dir + way * (metres / r)).normalized()
	bot.heading = SphereMath.tangent_dir(bot.heading, bot.dir)


static func _out_of_things(bot: SphereBot, most: float, r: float) -> bool:
	var sw := bot.swarm
	if sw.lumi_at == Vector3.ZERO or sw.lumi_at.distance_to(bot.dir) * r > FULL_M or not bot.is_inside_tree():
		return false
	if _query == null:
		_query = PhysicsShapeQueryParameters3D.new()
	var up: Vector3 = bot.global_basis.y
	var frame := Transform3D(SphereMath.basis_from_up_fwd(up, bot.heading), bot.global_position + (bot.dir - bot.moved_from) * r)
	if bot.free_t > 0.0 and bot.free_all:
		return false
	_query.collision_mask = PhysLayers.WORLD if bot.free_t > 0.0 else SOLID
	_query.shape = box(bot.kind)
	_query.transform = frame * Transform3D(Basis.IDENTITY, Vector3(0.0, LOW_M + BOX_M * 0.5 + lift(bot), (float(bot.hull[2]) - float(bot.hull[1])) * 0.5))
	_query.exclude = sw.ground
	var space := bot.get_world_3d().direct_space_state
	var pairs: PackedVector3Array = space.collide_shape(_query, 24)
	var out := Vector3.ZERO
	for i: int in range(0, pairs.size(), 2):
		# (a point of the robot inside the thing, the nearest point of the thing's side)
		var full: Vector3 = pairs[i + 1] - pairs[i]
		var push: Vector3 = SphereMath.tangent(full, bot.dir)
		if push.length() < full.length() * 0.2:
			continue  # it stands on this, or under it
		push *= full.length_squared() / push.length_squared()  # the way out of a slope is longer on the level
		if push.length_squared() > out.length_squared():
			out = push
	var deep := out.length()
	if deep < 0.004:
		return false
	_shift(bot, out / deep, minf(deep, most), r)
	return true
