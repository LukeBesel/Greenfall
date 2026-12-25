extends GutTest
## Marks in Rime's loose snow behind Lumi, the sled and robots (planet/planets/rime/rime_trails.gd).
## How they look is not tested here.

const Trails := preload("res://planet/planets/rime/rime_trails.gd")

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var t: Trails
var lumi: FakeLumi
var _quality: int


class FakeLumi:
	extends Node3D
	var sphere_motor := SphereMotor.new()
	var cine_hold: bool = false


class NoSnow:
	extends Node3D
	func grows_at(p: Vector3) -> bool:
		return Vector2(p.x, p.z).length() > 20.0


func before_all() -> void:
	grid = SphereGrid.for_freq(32)
	terrain = SphereTerrain.new(grid, 4471)


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH
	cells = SphereCells.new(grid.cell_count())
	lumi = FakeLumi.new()
	add_child_autofree(lumi)
	t = _make()


func after_each() -> void:
	Settings.quality = _quality


func _make() -> Trails:
	var n := Trails.new()
	n.setup({"grid": grid, "terrain": terrain, "cells": cells, "focus": lumi})
	n.set_process(false)
	add_child_autofree(n)
	n.set_process(false)
	return n


## The ground `m` metres from the pole, `side` metres beside the line.
func _at(m: float, side: float = 0.0) -> Vector3:
	return terrain.ground(Vector3(side, terrain.R, m).normalized())


func _go(from_m: float, to_m: float, step: float = 0.7) -> void:
	var m: float = from_m
	while m <= to_m:
		lumi.global_position = _at(m)
		lumi.sphere_motor.altitude = 0.0
		t.look(0.2)
		m += step


func test_a_trail_lies_on_the_ground_without_gaps() -> void:
	t.look(0.2)  # he is still at the planet's middle while the world goes up
	assert_eq(t._walkers.size(), 0)
	assert_false(t.visible, "fresh snow at the start, and after a load")
	_go(0.0, 28.0)
	assert_between(t.marks, 36, 41)
	assert_true(t.visible)
	for i: int in t.marks:
		var w: Transform3D = t._where[i]
		var p: Vector3 = w.origin
		assert_almost_eq((p - terrain.ground(p.normalized())).length(), 0.02, 0.02, "on the ground")
		if i > 0:
			var before: Transform3D = t._where[i - 1]
			assert_lt((before.origin + before.basis.z).distance_to(p), 0.001, "starts where the last one ended")
			assert_lt(before.basis.y.distance_to(w.basis.x), 0.001, "as wide, and at the same angle")
			assert_almost_eq(t._strong[i - 1].g, t._strong[i].r, 0.001, "as strong")
	assert_eq(t._strong[0].r, 0.0, "it starts out of nothing")
	assert_almost_eq(t._where[5].basis.x.length(), Trails.LUMI_HALF_M, 0.02)


func test_a_bend_closes_and_a_turn_on_the_spot_starts_anew() -> void:
	var who := Node3D.new()
	add_child_autofree(who)
	for p: Vector2 in [Vector2(0, 0), Vector2(2, 0), Vector2(4, 1), Vector2(5, 3), Vector2(5, 5)]:
		t.walk(who, _at(p.x, p.y), Trails.TROUGH, 0.4, 1.0)
	assert_eq(t.marks, 4)
	for i: int in range(1, 4):
		assert_lt(t._where[i - 1].basis.y.distance_to(t._where[i].basis.x), 0.001, "bend %d" % i)
		assert_lt(t._where[i].basis.x.length(), 0.4 / 0.59, "no spike at the bend")
	t.walk(who, _at(5, 3), Trails.TROUGH, 0.4, 1.0)
	assert_eq(t._strong[4].r, 0.0, "back the way he came: a new trail")


func test_only_loose_snow_takes_marks() -> void:
	var c: int = grid.cell_at(_at(0).normalized())
	assert_true(t.takes(c, _at(0)))
	cells.state[c] = 5
	assert_false(t.takes(c, _at(0)), "water")
	cells.state[c] = 0
	cells.green[c] = 200
	assert_false(t.takes(c, _at(0)), "grown over")
	cells.green[c] = 0
	for f: int in [SphereCells.F_SITE, SphereCells.F_HUB]:
		cells.flags[c] = f
		assert_false(t.takes(c, _at(0)), "a base's trodden yard")
	cells.flags[c] = 0
	var ice := NoSnow.new()
	add_child_autofree(ice)
	ice.global_transform = Transform3D(Basis(), _at(0))
	ice.add_to_group("rime_sheet")
	assert_false(t.takes(c, _at(3)), "a chapter's ice")
	assert_true(t.takes(c, _at(40)), "the snow beside it")
	_go(0.0, 15.0)
	assert_eq(t.marks, 0)
	assert_false(t.visible)


func test_nothing_from_a_hop_a_deck_a_film_or_a_flight() -> void:
	_go(0.0, 5.0)
	var had: int = t.marks
	lumi.sphere_motor.hopping = true
	_go(5.0, 9.0)
	assert_eq(t.marks, had, "in the air")
	assert_eq(t._strong[had - 1].g, 0.0, "the trail thins out where he left the ground")
	lumi.sphere_motor.hopping = false
	lumi.cine_hold = true
	_go(9.0, 12.0)
	assert_eq(t.marks, had, "in a film")
	lumi.cine_hold = false
	for m: int in 6:
		lumi.global_position = _at(12.0 + m) * (1.0 + 2.0 / terrain.R)
		t.look(0.2)
	assert_eq(t.marks, had, "on a deck two metres up")
	lumi.global_position = _at(20.0)
	t.look(0.2)
	lumi.global_position = _at(140.0)
	t.look(0.2)
	assert_eq(t.marks, had, "set down somewhere else")


func test_the_sled_leaves_a_broader_one() -> void:
	lumi.sphere_motor.speed_mult = 3.0
	_go(0.0, 60.0, 6.0)
	assert_gt(t.marks, 7, "fast, and still without holes")
	assert_almost_eq(t._where[2].basis.x.length(), Trails.SLED_HALF_M, 0.05)


func test_one_draw_a_fixed_number_and_fewer_on_low() -> void:
	assert_eq(t.get_child_count(), 0, "one node")
	assert_eq(t.multimesh.instance_count, Trails.STRIPS)
	for k: int in 3:
		_go(0.0, 100.0)
	assert_gt(t.marks, Trails.STRIPS, "more than there is room for: the oldest go")
	assert_eq(t.multimesh.instance_count, Trails.STRIPS)
	assert_eq(t._where.size(), Trails.STRIPS)
	Settings.quality = Settings.Quality.LOW
	var low: Trails = _make()
	assert_eq(low.multimesh.instance_count, Trails.STRIPS_LOW)
	assert_lt(Trails.STRIPS_LOW, Trails.STRIPS)


func test_the_snow_fills_them_and_the_clock_stays_small() -> void:
	_go(0.0, 10.0)
	assert_true(t.visible)
	t.look(Trails.LIFE_S * 0.5)
	assert_true(t.visible, "half filled")
	t.look(Trails.LIFE_S * 0.6)
	assert_false(t.visible, "gone: nothing drawn")
	for k: int in 60:
		t.look(15.0)
		_go(k * 2.0, k * 2.0 + 1.5)
		assert_lt(t._clock, 1000.0)
	assert_true(t.visible)
	for i: int in t.strips:
		if t._born[i] > Trails.GONE:
			assert_lte(t._born[i], t._clock)
	var newest: int = posmod(t._next - 1, t.strips)
	assert_lt(t._clock - t._born[newest], 2.0, "the newest mark is new, also after the clock went back")


func test_a_robot_that_was_put_away_does_not_draw_a_line_when_it_comes_back() -> void:
	var bot := Node3D.new()
	add_child_autofree(bot)
	for m: int in 4:
		t.walk(bot, _at(m), Trails.RUTS, 0.4, 1.0)
	assert_eq(t.marks, 3)
	for k: int in Trails.MISSED + 1:
		t.look(0.2)
	assert_eq(t._strong[2].g, 0.0)
	t.walk(bot, _at(12), Trails.RUTS, 0.4, 1.0)
	assert_eq(t.marks, 3)
	t.walk(bot, _at(13), Trails.RUTS, 0.4, 1.0)
	assert_eq(t.marks, 4)
