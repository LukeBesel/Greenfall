extends Node3D
## One piece of trash in the air (planet/games/): it falls toward the planet, bounces, rolls and lies still.
## Whoever threw it asks for step() each physics tick and looks at `events`: what it met on the way.

const GRAVITY: float = 20.0      # as Lumi's own (sphere_motor.gd)
const LONGEST_S: float = 12.0
const REST_SPEED: float = 1.3
const SPRING: float = 0.42       # the share of its speed a bounce gives back
const GRIP: float = 0.62         # and of its speed along the ground
const BIGGEST_M: float = 0.85    # a piece is drawn no bigger than this: he has it in one hand

var vel := Vector3.ZERO
var from := Vector3.ZERO         # where it left his hand
var thrown_at := Vector3.ZERO    # where he stood
var landed_at := Vector3.INF     # where it first met the ground
var age: float = 0.0
var still: bool = false
var type_id: String = ""
var vol: float = 0.0
var radius: float = 0.15
var mask: int = PhysLayers.SOLID
var except: Array[RID] = []
var met: Object                  # what the last bounce was off
var ground: Callable             # unit direction -> the ground there (water has no body to bounce off)
var _spin := Vector3.ZERO
var _bounces: int = 0


## `model` as in data/junk.json.
func setup(model: String, p_type: String, p_vol: float, p_ground: Callable) -> void:
	type_id = p_type
	vol = p_vol
	ground = p_ground
	var mesh: Mesh = AssetLib.model_mesh(model)
	if mesh == null:
		return
	var box: AABB = mesh.get_aabb()
	var k: float = minf(1.0, BIGGEST_M / maxf(box.get_longest_axis_size(), 0.01))
	k = maxf(k, minf(0.32 / maxf(box.get_longest_axis_size(), 0.01), 1.8))  # and a small tin a little bigger, so it can be followed
	radius = clampf(box.get_shortest_axis_size() * 0.5 * k, 0.05, 0.4)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.scale = Vector3.ONE * k
	m.position = -box.get_center() * k
	m.set_meta("no_collide", true)
	add_child(m)


func throw_from(at: Vector3, speed: Vector3, stood: Vector3) -> void:
	global_position = at
	from = at
	thrown_at = stood
	vel = speed
	var side: Vector3 = speed.cross(at.normalized()).normalized()
	_spin = -side * randf_range(5.0, 9.0) + at.normalized() * randf_range(-2.0, 2.0)


## Where a thing at `p` with speed `v` is after `dt`: the arc that aiming shows is the arc it flies.
static func fly(p: Vector3, v: Vector3, dt: float) -> Array[Vector3]:
	var v2: Vector3 = v - p.normalized() * GRAVITY * dt
	return [p + (v + v2) * 0.5 * dt, v2]


## Metres along the ground between two places.
static func along(a: Vector3, b: Vector3) -> float:
	return a.normalized().angle_to(b.normalized()) * (a.length() + b.length()) * 0.5


## One tick. True when it bounced (met, landed_at).
func step(delta: float) -> bool:
	if still:
		return false
	age += delta
	var next: Array[Vector3] = fly(global_position, vel, delta)
	var a: Vector3 = global_position
	var b: Vector3 = next[0]
	vel = next[1]
	var up: Vector3 = b.normalized()
	var way: Vector3 = b - a
	var n := Vector3.ZERO
	met = null
	if way.length() > 0.0001:
		var q := PhysicsRayQueryParameters3D.create(a, b + way.normalized() * radius, mask, except)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and (hit["normal"] as Vector3).length() > 0.5:
			n = hit["normal"]
			met = hit["collider"]
			b = (hit["position"] as Vector3) + n * radius
	if n == Vector3.ZERO and ground.is_valid():
		var g: Vector3 = ground.call(up)
		if b.length() < g.length() + radius:
			n = up
			b = up * (g.length() + radius)
	global_position = b
	if _spin.length() > 0.1:
		global_basis = (Basis(_spin.normalized(), _spin.length() * delta) * global_basis).orthonormalized()
	if age > LONGEST_S:
		still = true
	if n == Vector3.ZERO:
		return false
	var flat: bool = n.dot(up) > 0.6
	if flat and landed_at == Vector3.INF:
		landed_at = b
	var into: float = vel.dot(n)
	if into < 0.0:
		var slide: Vector3 = vel - n * into
		vel = slide * GRIP - n * into * SPRING
		_spin *= 0.6
	_bounces += 1
	if flat and vel.length() < REST_SPEED or _bounces > 9:
		still = true
	return true


## The sound of it: a tin rings, a duck squeaks, the rest thuds.
func knock(loud: float = 1.0) -> void:
	if _bounces > 3:
		return
	var db: float = lerpf(-20.0, -7.0, clampf(loud, 0.0, 1.0)) - 3.0 * (_bounces - 1)
	match type_id:
		"metal": Audio.play("clunk", randf_range(1.25, 1.5), db)
		"glass", "electronics": Audio.play("clunk", randf_range(1.6, 1.8), db - 2.0)
		_: Audio.play("thud", randf_range(1.0, 1.2), db)
