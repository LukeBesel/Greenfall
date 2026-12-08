extends GutTest
## Faults found in long headless autoplay soaks (--autoplay --soak, 8 Dec). Each test fails
## before its fix.

const R: float = 1840.0


## An input source that takes Lumi out of play inside his own tick, as a boarding does
## (HubHop: process_mode DISABLED, which takes his body out of the physics space at once).
class BoardingInput:
	extends FeelProbe.FeelInput
	var lumi: Patch
	var board: bool = false

	func update(_delta: float) -> void:
		if board and lumi != null:
			lumi.process_mode = Node.PROCESS_MODE_DISABLED


## Soak: 'ERROR: Parameter "space" is null. at: body_test_motion', from SphereMotor.step under
## Patch._physics_process, at every rocket launch the autoplay bot started. The bot is Lumi's
## input source: it boards the rocket inside input.update(), and the rest of that tick moved a
## body that was no longer in a physics space.
func test_lumi_does_not_move_in_the_tick_he_is_taken_out_of_play() -> void:
	var lumi := Patch.new()
	var inp := BoardingInput.new()
	inp.world_space = true
	inp.lumi = lumi
	lumi.input = inp
	lumi.enable_sphere(SphereSurface.new(R), null)
	add_child_autofree(lumi)
	lumi.place_on_sphere(Vector3.UP * R, Vector3.FORWARD)
	for k: int in 30:
		await get_tree().physics_frame
	inp.stick = Vector3(0.0, 0.0, -1.0)
	for k: int in 10:
		await get_tree().physics_frame
	assert_gt(lumi.sphere_motor.hv.length(), 0.5, "he walks while in play")
	var hv0: Vector3 = lumi.sphere_motor.hv
	var p0: Vector3 = lumi.global_position
	inp.board = true
	for k: int in 3:
		await get_tree().physics_frame
	assert_eq(lumi.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_eq(lumi.sphere_motor.hv, hv0, "the motor did not step after the boarding")
	assert_eq(lumi.global_position, p0, "nor did he move")
