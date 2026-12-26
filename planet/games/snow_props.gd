extends RefCounted
## Snowballs and the walls to hide behind (snow.gd, free_throw.gd), in the snow of Rime's snow robots.

const Look := preload("res://planet/planets/rime/fun/snow_look.gd")
const Thrown := preload("res://planet/games/thrown.gd")
const BALL_R: float = 0.17


static func _lump(parent: Node3D, at: Vector3, r: float) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	m.mesh = s
	m.material_override = Look.snow()
	m.position = at
	m.scale = Vector3(1.0, 0.94, 1.0)
	m.visibility_range_end = 160.0
	m.set_meta("no_collide", true)
	parent.add_child(m)


## A snowball for his hand.
static func ball(parent: Node3D, ground: Callable) -> Thrown:
	var p := Thrown.new()
	parent.add_child(p)
	p.ground = ground
	p.radius = BALL_R
	p.set_meta("snow", true)
	_lump(p, Vector3.ZERO, BALL_R)
	return p


static func burst(p: Node3D) -> void:
	Vfx.burst("puff", p.global_position, Color(0.95, 0.98, 1.0, 0.75), 0.8)
	Audio.play("land", 1.5, -10.0)
	p.queue_free()


## A wall of big snowballs, 1.9 m wide and about 1.15 m high.
static func wall() -> Node3D:
	var root := Node3D.new()
	for i: int in 4:
		_lump(root, Vector3(-0.78 + i * 0.52, 0.27, 0.02 * (i % 2)), 0.36)
	for i: int in 3:
		_lump(root, Vector3(-0.52 + i * 0.52, 0.76, 0.03 * ((i + 1) % 2)), 0.33)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.1, 1.0, 0.6)
	c.shape = box
	c.position.y = 0.5
	body.add_child(c)
	root.add_child(body)
	return root
