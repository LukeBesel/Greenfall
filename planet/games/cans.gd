extends "res://planet/games/throw_game.gd"
## Can Alley: three stacks of tins on crates, eight balls. Every tin knocked off its crate is a point; when all
## are down, each ball left over is worth two more. The tins are real bodies: they tumble as they are hit.

const PINS: Array = [3, 2, 1]
const TIN_R: float = 0.15
const TIN_H: float = 0.34
const CRATE_H: float = 0.95
const DOWN_M: float = 0.4        # so far under where it stood it counts as down
const BALL_R: float = 0.2
const BALL_S: float = 5.0        # a ball is taken away after so long
const SETTLE_S: float = 1.6
const LEFT_OVER: int = 2

var _tins: Array[RigidBody3D] = []
var _down: int = 0
var _balls: Array = []           # [body, seconds]
var _rest: float = 0.0
var _all_down: bool = false
var _g: float = 1.0


func begin() -> void:
	junk = [["dirty_football", "rubber"]]
	_g = Thrown.GRAVITY / float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var seed_: int = 0
	for s: Dictionary in def["stacks"]:
		var crate: Node3D = YardProps.crate(seed_)
		add_child(crate)
		stand(crate, float(s["x"]), float(s["m"]))
		for row: int in PINS.size():
			for k: int in int(PINS[row]):
				var tin := RigidBody3D.new()
				tin.mass = 0.5
				tin.gravity_scale = _g
				tin.collision_layer = PhysLayers.CUBE
				tin.collision_mask = PhysLayers.SOLID | PhysLayers.CUBE
				tin.linear_damp = 0.1
				tin.angular_damp = 0.4
				var pm := PhysicsMaterial.new()
				pm.friction = 0.7
				pm.bounce = 0.15
				tin.physics_material_override = pm
				var c := CollisionShape3D.new()
				var shape := CylinderShape3D.new()
				shape.radius = TIN_R
				shape.height = TIN_H
				c.shape = shape
				tin.add_child(c)
				tin.add_child(YardProps.tin(seed_))
				seed_ += 1
				add_child(tin)
				var crate_up: Vector3 = crate.global_basis.y
				var off: float = (k - (int(PINS[row]) - 1) * 0.5) * (TIN_R * 2.0 + 0.05)
				tin.global_transform = Transform3D(crate.global_basis.orthonormalized(), crate.global_position + crate.global_basis.x * off + crate_up * (CRATE_H + TIN_H * (row + 0.5) + 0.002 * (row + 1)))
				tin.sleeping = true  # they stand until something touches them
				tin.set_meta("at", tin.global_position)
				tin.set_meta("up", crate_up)
				tin.contact_monitor = true
				tin.max_contacts_reported = 1
				tin.body_entered.connect(_clank.bind(tin))
				_tins.append(tin)
	super()


func _clank(_other: Node, tin: RigidBody3D) -> void:
	var v: float = tin.linear_velocity.length()
	var now: int = Time.get_ticks_msec()
	if v > 1.2 and now - int(get_meta("clank", 0)) > 70:
		set_meta("clank", now)
		Audio.play("clunk", randf_range(1.35, 1.7), lerpf(-20.0, -9.0, clampf(v / 9.0, 0.0, 1.0)))


## The arc turns green over a tin that still stands.
func would_hit(a: Vector3, b: Vector3) -> bool:
	for tin: RigidBody3D in _tins:
		if not tin.has_meta("down") and Geometry3D.get_closest_point_to_segment(tin.global_position, a, b).distance_to(tin.global_position) < BALL_R + TIN_R:
			return true
	return false


## The ball becomes a real body as it leaves his hand.
func thrown(p: Thrown) -> void:
	var ball := RigidBody3D.new()
	ball.mass = 1.1
	ball.gravity_scale = _g
	ball.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	ball.linear_damp = 0.0
	ball.collision_layer = PhysLayers.CUBE
	ball.collision_mask = PhysLayers.SOLID | PhysLayers.CUBE
	ball.continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35
	pm.friction = 0.6
	ball.physics_material_override = pm
	var c := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = BALL_R
	c.shape = shape
	ball.add_child(c)
	add_child(ball)
	ball.add_collision_exception_with(_wall)
	ball.add_collision_exception_with(lumi())
	ball.global_transform = Transform3D(p.global_basis.orthonormalized(), p.from)
	ball.linear_velocity = p.vel
	ball.angular_velocity = p.vel.cross(p.from.normalized()).normalized() * -7.0
	for m: Node in p.get_children():
		m.reparent(ball, false)
	p.queue_free()
	_balls.append([ball, 0.0])
	_rest = 0.0


func over() -> bool:
	return _balls.is_empty() or _rest > SETTLE_S


func tick(delta: float) -> void:
	super(delta)
	var moving: bool = false
	for b: Array in _balls.duplicate():
		b[1] = float(b[1]) + delta
		var body: RigidBody3D = b[0]
		moving = moving or (body.linear_velocity.length() > 0.8 and float(b[1]) < 3.5)
		if float(b[1]) > BALL_S:
			Vfx.burst("puff", body.global_position, Color(0.85, 0.85, 0.82, 0.5), 0.5)
			body.queue_free()
			_balls.erase(b)
	var fresh: int = 0
	var at := Vector3.ZERO
	for tin: RigidBody3D in _tins:
		if tin.has_meta("down"):
			continue
		if ((tin.get_meta("at") as Vector3) - tin.global_position).dot(tin.get_meta("up")) > DOWN_M:
			tin.set_meta("down", true)
			fresh += 1
			at += tin.global_position
		moving = moving or tin.linear_velocity.length() > 0.5
	if fresh > 0:
		_down += fresh
		points += fresh
		say_points(at / fresh + (at / fresh).normalized() * 1.3, fresh)
		show_points()
	_rest = 0.0 if moving else _rest + delta
	if _down == _tins.size() and not _all_down:
		_all_down = true
		points += left * LEFT_OVER
		games.hud.note(tr("All cans down! Unused throws: %d (+2 each)") % left, 2.5)
		left = 0
		show_points()
		if arm.aiming:
			var p: Thrown = arm.piece
			arm.drop()
			p.queue_free()
