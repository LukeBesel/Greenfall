extends GutTest
## The little coloured reflection follows Juno's shell over real ground,
## independently of the objective pointer and Lumi's own hover light.

const Spill := preload("res://systems/glim/glim_spill.gd")

class Yard extends Node3D:
	var field: SphereField

var yard: Yard
var bot: GlimBot
var lamp: Spill
var camera: Camera3D


func before_each() -> void:
	yard = Yard.new()
	add_child_autofree(yard)
	camera = Camera3D.new()
	yard.add_child(camera)
	camera.position = Vector3(0.2, 3.7, 7.0)
	camera.current = true
	var pilot := Node3D.new()
	yard.add_child(pilot)
	bot = GlimBot.new()
	yard.add_child(bot)
	bot.target = pilot
	bot.snap_to_target()
	bot.set_process(false)
	var director := GlimDirector.new()
	autofree(director)
	director.world = yard
	director.bot = bot
	lamp = Spill.new()
	lamp.setup(director)
	lamp.set_process(false)


func _ground(size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	yard.add_child(body)
	var collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = size
	collision.shape = floor_shape
	collision.position.y = -size.y * 0.5
	body.add_child(collision)
	return body


func test_spill_matches_equipped_eyes_and_fades_with_height() -> void:
	_ground(Vector3(10, 0.16, 10))
	await get_tree().physics_frame
	bot._core_mat.emission = Color("ef469b")
	lamp._process(0.016)
	assert_true(lamp.visible)
	assert_eq(lamp._mat.get_shader_parameter("glow"), bot._core_mat.emission)
	var full: float = lamp._mat.get_shader_parameter("strength")
	assert_gt(full, 0.75)
	assert_almost_eq(lamp.global_position.y, Spill.SURFACE_LIFT, 0.005)
	assert_gt(lamp.global_basis.z.dot(Vector3.BACK), 0.98, "the streak faces the viewer")
	assert_gt(lamp._mat.get_shader_parameter("reach"), 0.9)
	bot._core_mat.emission = Color("38eef5")
	bot.position += Vector3(0.6, 1.3, -0.3)
	lamp._process(0.016)
	assert_eq(lamp._mat.get_shader_parameter("glow"), bot._core_mat.emission)
	assert_lt(lamp._mat.get_shader_parameter("strength"), full * 0.55)
	assert_almost_eq(lamp.global_position.x, bot.global_position.x, 0.005)
	assert_almost_eq(lamp.global_position.y, Spill.SURFACE_LIFT, 0.005)
	bot.position.y = Spill.MAX_HEIGHT + 1.0
	lamp._process(0.016)
	assert_false(lamp.visible)


func test_a_short_sloping_kerb_catches_the_core_but_drops_the_streak() -> void:
	var kerb := _ground(Vector3(2.0, 0.16, 0.9))
	kerb.rotation.z = 0.19
	await get_tree().physics_frame
	lamp._process(0.016)
	assert_true(lamp.visible)
	assert_gt(lamp.global_basis.y.dot(kerb.global_basis.y), 0.99)
	assert_lt(lamp._mat.get_shader_parameter("reach"), 0.3)
	bot.hide()
	lamp._process(0.016)
	assert_false(lamp.visible)
	bot.show()
	bot.position.x += 2.5
	lamp._process(0.016)
	assert_false(lamp.visible, "no reflection in mid-air")
