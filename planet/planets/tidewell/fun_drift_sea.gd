extends RefCounted
## What everything that floats by itself asks of Tidewell's sea (fun_drift.gd, fun_catch.gd): how high
## it is drawn, which places are somebody's, whether the mail boat comes this way, whether it storms.

const SAILS_MS: float = 3.0      # the mail boat is under way from this speed on (below it Lumi may step off)
const BESIDE_M: float = 14.0     # nothing floats so near a boat under way
const ASIDE_M: float = 13.0      # nor so near its line
const AHEAD_S: float = 2.6       # for so many seconds ahead of it
const LANE_RINGS: int = 2        # hexes kept free on each side of the mail's lane
const FANS: int = 8              # hexes whose surface is kept

var _field: SphereField
var _fans: Dictionary = {}       # cell -> SphereWater.fan()


func _init(field: SphereField) -> void:
	_field = field


## The top of the sea as it is drawn. A hex of water is flat between its points, so it lies up to a tenth
## of a metre off the curve that fun.sea_top() follows: a thing set by that hung over the water.
func top(dir: Vector3) -> Vector3:
	var c: int = _field.grid.cell_at_exact(dir)
	if not _fans.has(c):
		if _fans.size() >= FANS:
			_fans.clear()
		_fans[c] = SphereWater.fan(_field.grid, _field.terrain, c)
	return dir * SphereWater.fan_r(_fans[c], dir)


## A storm is on, or the chapter that brings one.
static func storm(fun: Node3D) -> bool:
	if fun.chapter() == "wind":
		return true
	var wind: Node = fun.world.get_node_or_null("WindRun")
	var sky: Variant = wind.get("sky") if wind != null else null
	if is_instance_valid(sky) and sky is Node and float(sky.get("level")) > 0.0:
		return true
	var weather: PlanetWeather = PlanetWeather.of(fun.world)
	return weather != null and weather.is_storm()


## The speed of the mail boat (or a race's) with Lumi at its wheel, ZERO when he isn't.
static func sailing(fun: Node3D) -> Vector3:
	return fun.lumi.sphere_motor.hv if fun.aboard() and fun.lumi.sphere_motor != null else Vector3.ZERO


## Whether a boat at `boat` that goes `speed` (m/s) is about to run over what floats at `at`.
static func in_the_way(boat: Vector3, speed: Vector3, at: Vector3) -> bool:
	var up: Vector3 = boat.normalized()
	var on: Vector3 = speed.slide(up)
	if on.length() < SAILS_MS:
		return false
	var to: Vector3 = (at - boat).slide(up)
	if to.length() < BESIDE_M:
		return true
	var ahead: float = to.dot(on.normalized())
	return ahead > 0.0 and ahead < BESIDE_M + on.length() * AHEAD_S and (to - on.normalized() * ahead).length() < ASIDE_M


## Places of the chapters that nothing may lie on: landings, islets, listening places. [unit direction, metres]
static func kept_free(fun: Node3D) -> Array:
	var out: Array = []
	var centers: PackedVector3Array = fun.field.grid.centers
	var mail: Node = fun.world.get_node_or_null("MailRun")
	if mail != null and bool(mail.get("ready_")):
		for stop: int in range(1, (mail.get("cfg")["stops"] as Array).size()):
			out.append([(mail.call("dock_xf", stop) as Transform3D).origin.normalized(), 32.0])
		out.append([(mail.get("boat").call("spot") as Vector3).normalized(), 18.0])
	var grove: Variant = GameState.flags.get("tw_grove")
	if grove is Dictionary:
		for e: Dictionary in (grove as Dictionary).get("islets", []):
			out.append([centers[int(e["moor"])], 30.0])
			for c: Variant in e["cells"]:
				out.append([centers[int(c)], 16.0])
	var song: Variant = GameState.flags.get("tw_song")
	if song is Dictionary:
		for c: Variant in (song as Dictionary).get("places", []):
			out.append([centers[int(c)], 30.0])
	return out


## The hexes of the lane the mail boat takes next, with those beside it. {} when the mail is out.
static func lane(fun: Node3D) -> Dictionary:
	var out: Dictionary = {}
	var mail: Node = fun.world.get_node_or_null("MailRun")
	if mail == null or not bool(mail.get("ready_")) or bool(mail.get("left_out")):
		return out
	var leg: int = mail.call("leg_now")
	var lines: Array = mail.get("_lines")
	if leg >= int(mail.call("legs")) or leg >= lines.size():
		return out
	var grid: SphereGrid = fun.field.grid
	var rim: Array[int] = []
	for p: Vector3 in lines[leg] as PackedVector3Array:
		var c: int = grid.cell_at_exact(p)
		if not out.has(c):
			out[c] = true
			rim.append(c)
	for ring: int in LANE_RINGS:
		var next: Array[int] = []
		for c: int in rim:
			for n: int in grid.neighbors(c):
				if not out.has(n):
					out[n] = true
					next.append(n)
		rim = next
	return out
