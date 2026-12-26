extends GutTest
## The same bug as in test_wave_lang_prompts.gd, at things of Tidewell and Ochre: the E prompt was
## translated once, when the thing was put down, and kept the old language after Settings changed it.

const AT := Vector3.UP * 1000.0

var _was: String
var _old: Array
var _world: World


class World extends Node3D:
	var field: Variant = null
	var interactables := Interactables.new()


## Stands for the mail boat, and for the round that owns it.
class Boat extends Node3D:
	var aboard: bool = false
	var boat: Node3D


class Mail extends "res://planet/planets/tidewell/mail_run.gd":
	func spot_xf(_leg: int, k: int) -> Transform3D:
		return Transform3D(Basis(), AT + Vector3.RIGHT * 50.0 * k)

	func landing_xf(stop: int) -> Transform3D:
		return Transform3D(Basis(), AT + Vector3.LEFT * 50.0 * stop)


class Grove extends "res://planet/planets/tidewell/grove_run.gd":
	func _spot_at(_i: int, k: int) -> Vector3:
		return AT + Vector3.RIGHT * 50.0 * k

	func _moor_at(_i: int) -> Vector3:
		return AT + Vector3.RIGHT * 25.0


class Haul extends OchreLastHaul:
	func _on_stop(local: Vector3) -> Variant:
		return Transform3D(Basis(), AT + local)


func before_each() -> void:
	_was = Settings.language
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	_pick("en")
	_world = World.new()
	add_child_autofree(_world)
	_world.add_child(_world.interactables)


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	_pick(_was)


func _pick(code: String) -> void:
	Settings.language = code
	Settings.apply_language()


func _boat(aboard: bool) -> Boat:
	var it := Boat.new()
	it.aboard = aboard
	it.boat = it
	_world.add_child(it)
	return it


## `at`: where Lumi stands -> the prompt's text in the language files.
func _check(at: Dictionary) -> void:
	for code: String in ["en", "de", "ja"]:
		_pick(code)
		for pos: Vector3 in at:
			assert_eq(_world.interactables.prompt(pos), tr(str(at[pos])) % "E", "in %s" % code)
	_pick("de")
	for pos: Vector3 in at:
		assert_ne(_world.interactables.prompt(pos), str(at[pos]) % "E", "German has its own words for it")


## Where the first thing of this kind lies: leg and spot.
func _first(run: Node, kind: String) -> Vector2i:
	for leg: int in (run.cfg["finds"] as Array).size():
		var k: int = (run.cfg["finds"][leg] as Array).find(kind)
		if k >= 0:
			return Vector2i(leg, k)
	return Vector2i.ZERO


func test_the_mail_round_asks_in_the_language_just_picked() -> void:
	var run := Mail.new()
	_world.add_child(run)
	run.set_process(false)
	run._world = _world
	run.boat = _boat(true)
	run._state = {"done": [], "read": []}
	var bell := _first(run, "bell")
	var sack := _first(run, "sack")
	var last: int = (run.cfg["stops"] as Array).size() - 1
	run._put("%d:%d" % [bell.x, bell.y], bell.x, bell.y)
	run._put("%d:%d" % [sack.x, sack.y], sack.x, sack.y)
	run._put_landing("stop:1", 1)
	run._put_landing("stop:%d" % last, last)
	_check({run.spot_xf(bell.x, bell.y).origin: "%s   raise the bell buoy", run.spot_xf(sack.x, sack.y).origin: "%s   haul the sack aboard",
		run.landing_xf(1).origin: "%s   post the letter", run.landing_xf(last).origin: "%s   open the letter box"})


func test_the_islets_ask_in_the_language_just_picked() -> void:
	var run := Grove.new()
	_world.add_child(run)
	run.set_process(false)
	run.mail = _boat(false)
	run._state = {"done": [], "islets": [{"spots": [[0, 1, 0], [0, 1, 0]]}]}
	run._put("0:0", 0, 0)
	run._put("0:1", 0, 1)
	_check({run._spot_at(0, 0): "%s   plant the mangrove", run._spot_at(0, 1): "%s   set the deck chair up"})


func test_the_garden_asks_in_the_language_just_picked() -> void:
	var haul := Haul.new()
	_world.add_child(haul)
	haul.set_process(false)
	haul._state = {"garden": "111110"}
	haul._tend_garden(_world.interactables, true)
	_check({AT + OchreLastHaul.bed_at(5): "%s   plant it here"})
