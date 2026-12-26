extends GutTest
## A press on Scan right after one of Juno's own pings (Auto-Scan).


class Yard extends Node3D:
	var patch: Node3D


var director: GlimDirector
var _saved: Dictionary
var _radius: float


func before_each() -> void:
	_saved = GameState.to_dict()
	_radius = JunkCube.planet_radius
	GameState.new_game()
	JunkCube.planet_radius = 0.0
	Glim.set_found()
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.patch = Node3D.new()
	yard.add_child(yard.patch)
	yard.patch.position = Vector3.UP * 1840.0
	# One block with one light piece in it.
	var field := HexField.new()
	field.hex_axial.append(Vector2i.ZERO)
	field.axial_to_id[Vector2i.ZERO] = 0
	field.hex_clean.append(0)
	field.hex_hub.append(0)
	field.hex_pieces.append(PackedInt32Array([0]))
	field.piece_pos.append(yard.patch.position + Vector3.RIGHT)
	field.piece_alive.append(1)
	field.piece_size.append(Pace.SIZE_SMALL)
	field.piece_vol.append(0.2)
	director = autofree(GlimDirector.new())
	director.world = yard
	director.bot = GlimBot.new()
	yard.add_child(director.bot)
	director.bot.target = yard.patch
	director.bot.snap_to_target()
	director.scan = GlimScan.new()
	director.scan.field = field
	yard.add_child(director.scan)


func after_each() -> void:
	GameState.from_dict(_saved)
	JunkCube.planet_radius = _radius


## Only a scan the player asked for is counted.
func _asked_scans() -> int:
	return int(GameState.stats.get("glim_scans", 0))


func test_a_press_right_after_his_own_ping_scans() -> void:
	var before := _asked_scans()
	assert_eq(director.do_scan(false), 1)
	director.ask_scan()
	assert_eq(_asked_scans(), before + 1, "his own ping does not refuse the press")


func test_the_wait_after_an_asked_scan_stays() -> void:
	var before := _asked_scans()
	director.ask_scan()
	assert_eq(_asked_scans(), before + 1)
	var wait := director._cooldown
	assert_gt(wait, 0.0)
	director.do_scan(false)
	assert_eq(director._cooldown, wait, "his own ping leaves the player's wait alone")
	director.ask_scan()
	assert_eq(_asked_scans(), before + 1, "a second press still has to wait")
