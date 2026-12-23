extends GutTest
## The ring looks for a piece about 20 times a second, not for every picture. In between it keeps to
## its piece, and it moves on at once when that is gone.
const Yard := preload("res://tests/test_salvage_models.gd").AimYard
const FRAME := 0.005


func test_the_ring_keeps_its_piece_between_searches_and_never_a_gone_one() -> void:
	var yard := Yard.new()
	add_child_autofree(yard)
	var lumi := Patch.new()
	lumi.world = yard
	yard.add_child(lumi)
	lumi.set_physics_process(false)
	var ahead: Vector3 = lumi.scoop_origin() + lumi.forward() * 0.6
	var field := yard.field
	field.hex_size = 100.0
	field.axial_to_id[Vector2i.ZERO] = 0
	field.hex_pieces.append(PackedInt32Array([0, 1]))
	for i: int in 2:
		field.piece_alive.append(1)
		field.piece_vol.append(0.1)
		field.piece_pos.append(ahead + lumi.forward() * 0.4 * i)
	lumi._update_aim()
	var first: int = lumi._aim_pid
	assert_between(first, 0, 1)
	assert_eq(lumi.pickup_fx.aim, field.piece_pos[first])
	lumi._update_aim(FRAME)
	assert_eq(lumi._aim_pid, first)
	field.piece_alive[first] = 0
	lumi._update_aim(FRAME)
	assert_eq(lumi._aim_pid, 1 - first, "picked up: the ring moves on in the same picture")
	field.piece_alive[1 - first] = 0
	lumi._update_aim(FRAME)
	assert_null(lumi.pickup_fx.aim)
	field.piece_alive[first] = 1
	lumi._update_aim(FRAME)
	assert_null(lumi.pickup_fx.aim, "nothing found: not searched again at once")
	lumi._update_aim(Patch.AIM_EVERY_S)
	assert_eq(lumi._aim_pid, first)
