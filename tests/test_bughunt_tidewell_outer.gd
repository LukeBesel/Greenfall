extends GutTest
## The outer islands (Tern Rocks, Sunk Pier, Far Rig): where they come on the card, and how the chicks
## pick their way round the trash (planet/planets/tidewell/tern_walk.gd). The jobs are played by
## tools/tw_outer_preview.gd (--tw-outer).

const Walk := preload("res://planet/planets/tidewell/tern_walk.gd")
const Grove := preload("res://planet/planets/tidewell/grove_run.gd")


## A {"hubs": "rest"} before the mail took all three, and the {"hub": k} entries after it stood empty.
func test_the_outer_islands_come_where_the_route_puts_them() -> void:
	var ids: Array = PlanetSteps.objectives([], "tidewell").map(func(d: Dictionary) -> String: return str(d["id"]))
	var order: Array = ["hub_wake_6", "tw_mail_boat", "hub_fly_7", "hub_wake_9", "tw_mail_home", "hub_fly_10", "hub_wake_10", "hub_fly_11", "hub_wake_11",
		"tw_grove_load", "tw_grove_quay", "hub_fly_12", "hub_wake_12", "tw_answer"]
	for i: int in range(1, order.size()):
		assert_gt(ids.find(order[i]), ids.find(order[i - 1]), "%s after %s" % [order[i], order[i - 1]])


## The mail round and its boat as far as the hat asks them.
class Mail extends Node3D:
	var ready_: bool = true
	var boat := Boat.new()
	var ashore: int = 0

	func go_ashore() -> void:
		ashore += 1

	func landing_xf(_stop: int) -> Transform3D:
		return Transform3D.IDENTITY


class Boat extends RefCounted:
	var aboard: bool = false
	var plants: bool = false


## Hung up on foot, the hat sent him ashore the next time he took the wheel.
func test_the_hat_sends_only_who_is_aboard_ashore() -> void:
	var old: Dictionary = GameState.stats
	for aboard: bool in [false, true]:
		var grove: Node3D = autofree(Grove.new())
		var mail: Mail = autofree(Mail.new())
		grove.mail = mail
		mail.boat.aboard = aboard
		GameState.stats = {Grove.LOAD_STEP: 1}
		for i: int in grove.count():
			GameState.stats[Grove.key_of(i)] = grove.spots_of(i)
		var quay: Node3D = Node3D.new()
		grove.add_child(quay)
		grove._things["quay"] = quay
		grove._use_quay()
		assert_true(grove.over(), "the hat hangs")
		assert_eq(mail.ashore, 1 if aboard else 0, "aboard %s" % aboard)
	GameState.stats = old


func _field() -> SphereField:
	var grid := SphereGrid.for_freq(24, GlobeSpec.HEX_M)
	return SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()), 7)


## Three clean hexes in a row in the trash, the nest in the last. Wherever in the first one the
## chicks stand, also in a corner of it, they come to the nest without a step on the trash.
func test_the_way_home_never_cuts_through_a_dirty_hex() -> void:
	var walk: Node3D = Walk.new()
	add_child_autofree(walk)
	var field: SphereField = _field()
	walk.field = field
	field.hex_clean.fill(0)
	var grid: SphereGrid = field.grid
	var here: int = grid.cell_at(Vector3(0.3, 0.8, 0.5).normalized())
	var next: int = grid.neighbors(here)[0]
	var last: int = -1
	for c: int in grid.neighbors(next):
		if c != here and not c in grid.neighbors(here):
			last = c
	for c: int in [here, next, last]:
		field.hex_clean[c] = 1
	walk._nest = Node3D.new()
	walk.add_child(walk._nest)
	walk._nest.global_position = field.hex_center(last)
	var mid: Vector3 = field.hex_center(here)
	var corners: int = 0
	for k: int in 24:
		var side: Vector3 = SphereGrid.frame(mid.normalized()).x.rotated(mid.normalized(), TAU * k / 24.0)
		var at: Vector3 = mid
		while field.hex_at(at + side * 0.2) == here:
			at += side * 0.2
		at = field.terrain.ground(at.normalized())
		for m: int in range(1, 20):
			if not walk.clean(field.hex_at(at.lerp(field.hex_center(next), m / 20.0))):
				corners += 1
				break
		walk._track.assign([at])
		var way: Array[Vector3] = walk._round_it()
		assert_true(way.all(func(p: Vector3) -> bool: return walk.clean(field.hex_at(p))), "no step on trash, from side %d" % k)
		assert_lt(way[-1].distance_to(field.hex_center(last)), 0.1, "and it leads home, from side %d" % k)
	assert_gt(corners, 0, "from some corners the straight way would cut through trash")
