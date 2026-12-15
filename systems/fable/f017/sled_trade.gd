extends RefCounted
## F017. What the hover-sled is worth on the ground, measured on the game's
## own SphereMotor: the same motor Lumi walks on, tuned by HoverSled.mount's
## numbers (HoverSled.TIERS) for a ride and by data/patch.json for a walk.
## A trip is a straight run on open ground from a standstill to a stop, at
## the physics rate, with the boost held. Prices are the bench's own
## (Economy.upgrade_cost after HoverSled.register_upgrade).
##
## Not modelled: buildings, junk and turns on the way (both a rider and a
## walker go round them), and the camera. tools/fable/f017/sled_pace.py
## puts the times into the six-yard pacing model.

const HZ := 60.0

var host: Node
var surface: SphereSurface
var body: CharacterBody3D
var motor: SphereMotor


## Builds a motor on a smooth globe of Verdance's size under `parent`.
func open(parent: Node, radius_m: float = 1840.0) -> void:
	host = Node3D.new()
	parent.add_child(host)
	surface = SphereSurface.new(radius_m)
	body = CharacterBody3D.new()
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	body.wall_min_slide_angle = 0.0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.5
	capsule.height = 1.2
	shape.shape = capsule
	body.add_child(shape)
	host.add_child(body)
	motor = SphereMotor.new(surface)
	motor.flat_slide = true


func close() -> void:
	if host:
		host.queue_free()
	host = null


## Sets the motor as Patch.apply_move_cfg and, for tier 1 to 3, as
## HoverSled.mount do. Tier 0 is on foot.
func tune(tier: int, levels: Dictionary = {}) -> void:
	var mv: Dictionary = Economy.read_json("res://data/patch.json").get("move", {})
	var fresh := SphereMotor.new(surface)
	motor.accel = float(mv.get("accel", fresh.accel))
	motor.decel = float(mv.get("decel", fresh.decel))
	motor.ease_rate = float(mv.get("ease_rate", fresh.ease_rate))
	motor.ease_floor = float(mv.get("ease_floor", fresh.ease_floor))
	motor.turn_rate = float(mv.get("turn_rate", fresh.turn_rate))
	motor.turn_max = float(mv.get("turn_max", fresh.turn_max))
	motor.boost_mult = float(mv.get("boost_mult", fresh.boost_mult))
	motor.boost_ramp = float(mv.get("boost_ramp", fresh.boost_ramp))
	motor.speed_mult = 1.0
	motor.ride_height = 0.0
	motor.speed = Economy.stat("move_speed", levels)
	if tier > 0:
		var k := HoverSled.tune(tier)
		motor.speed_mult = float(k["speed_mult"])
		motor.boost_mult = float(k["boost_mult"])
		motor.accel = float(k["accel"])
		motor.decel = float(k["decel"])
		motor.turn_rate = float(k["turn"])
		motor.ride_height = HoverSled.RIDE_LIFT


## Seconds from a standstill to a stop `distance_m` on. The key is let go
## where the motor's own braking brings him to rest at the mark.
func trip_s(distance_m: float, tier: int, levels: Dictionary = {}, boost: bool = true) -> Dictionary:
	tune(tier, levels)
	var from := surface.project(Vector3(0.0, 0.0, 1.0) * surface.radius, 0.0)
	body.global_position = from
	motor.hv = Vector3.ZERO
	motor.vv = 0.0
	motor.boost_t = 0.0
	motor.fwd = Vector3.RIGHT
	motor._last_up = Vector3.ZERO
	var dt := 1.0 / HZ
	var t := 0.0
	var top := 0.0
	var pushing := true
	var air := 0
	while t < 3600.0:
		var gone := surface.arc_dist(from, body.global_position)
		var v := motor.hv.length()
		top = maxf(top, v)
		if pushing and gone + _stop_m(v) >= distance_m:
			pushing = false
		if not pushing and v < 0.2:
			break
		var wish := motor.fwd if pushing else Vector3.ZERO
		motor.step(body, wish, dt, boost and pushing)
		air += 0 if motor.grounded else 1
		t += dt
	return {"s": t, "top": top, "air_ticks": air, "short_m": distance_m - surface.arc_dist(from, body.global_position)}


## Metres the motor needs to stop from `v`: its decel, eased near rest by
## ease_rate down to ease_floor (SphereMotor.step's own rule).
func _stop_m(v: float) -> float:
	var d := 0.0
	var dt := 1.0 / HZ
	while v > 0.2:
		var rate := motor.decel
		if motor.ease_rate > 0.0:
			rate = minf(rate, maxf(v * motor.ease_rate, motor.ease_floor))
		v = maxf(0.0, v - rate * dt)
		d += v * dt
	return d


## The bench's price for sled level 1, 2 and 3.
static func prices() -> Array[float]:
	HoverSled.register_upgrade()
	var out: Array[float] = []
	for lv: int in HoverSled.TIERS.size():
		out.append(Economy.upgrade_cost(HoverSled.UPGRADE_ID, lv).to_float())
	return out


## Named straight-line trips on Verdance, from the data the world is laid
## out by. Round trips are counted as two trips.
static func trips() -> Array[Dictionary]:
	var journey: Dictionary = Economy.read_json("res://data/journey.json")
	var river: Dictionary = Economy.read_json("res://data/bellford.json")["river"]
	var start: Dictionary = Economy.read_json("res://data/start_area.json")
	var second: Array = journey["second"]["from_home_m"]
	return [
		{"id": "bale_run", "m": float(start["radius_m"]), "what": "edge of the starter yard to the scale"},
		{"id": "river", "m": float(river["offset_m"]), "what": "start pad to the Wend"},
		{"id": "hub_gap", "m": float(river["hub_gap_m"]), "what": "pad to the far side of the east bank"},
		{"id": "second_near", "m": float(second[0]), "what": "nearest allowed second base"},
		{"id": "second_far", "m": float(second[1]), "what": "farthest allowed second base"},
	]
