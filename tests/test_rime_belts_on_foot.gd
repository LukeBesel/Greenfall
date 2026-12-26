extends GutTest
## Melt Works' ice line on foot: Lumi walks straight up the steps from both sides, no jump needed, and stands
## on the deck within reach of the levers.

const Build := preload("res://planet/planets/rime/jobs/belts_build.gd")
const R: float = 3000.0
const DT: float = 1.0 / 60.0

var _root: Node3D
var _lumi: Patch
var _keys: FeelProbe.FeelInput


func _lay(low: float) -> void:
	_root = Node3D.new()
	_root.position = Vector3.UP * (R - low)
	add_child_autofree(_root)
	Build.solids(_root, func(_x: float, _z: float) -> float: return low)
	_lumi = Patch.new()
	_keys = FeelProbe.FeelInput.new()
	_keys.world_space = true
	_lumi.input = _keys
	_lumi.enable_sphere(SphereSurface.new(R), null)
	add_child_autofree(_lumi)
	_lumi.set_physics_process(false)


## Walks from `at` toward `to` (x, z); how high over the deck's top he ends, and how far from `to`.
func _walk(at: Vector2, to: Vector2, low: float) -> Vector2:
	_lumi.place_on_sphere(Vector3(at.x, sqrt(R * R - at.length_squared()), at.y), Vector3.FORWARD)
	for k: int in 480:
		var here := Vector2(_lumi.global_position.x, _lumi.global_position.z)
		if here.distance_to(to) < 0.25:
			break
		var way: Vector2 = (to - here).normalized()
		_keys.stick = Vector3(way.x, 0, way.y)
		_lumi._move(DT)
	_keys.stick = Vector3.ZERO
	for k: int in 30:
		_lumi._move(DT)
	return Vector2(_lumi.global_position.y - (R - low) - Build.DECK, Vector2(_lumi.global_position.x, _lumi.global_position.z).distance_to(to))


func test_he_walks_up_to_every_lever() -> void:
	for low: float in [0.0, -0.3, 0.15]:
		_lay(low)
		await wait_physics_frames(3)
		for side: float in [-1.0, 1.0]:
			for x: float in [-0.35, 0.0, 0.35]:
				var from := Vector2(Build.STEPS_X + x, side * 8.0)
				var up: Vector2 = _walk(from, Vector2(Build.STEPS_X + x, side * 1.2), low)
				assert_almost_eq(up.x, 0.0, 0.12, "ground %.2f, side %d, %.2f: he is on the deck" % [low, int(side), x])
				assert_lt(up.y, 0.6, "ground %.2f, side %d, %.2f: and got all the way" % [low, int(side), x])
		_lumi.free()
		_root.free()
		await wait_physics_frames(2)
