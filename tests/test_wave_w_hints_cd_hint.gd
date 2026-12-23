extends GutTest
## The one-time hint about a CD under the trash is not spent while hints are held back.

var _flags: Dictionary
var _stats: Dictionary
var _orbit: Dictionary
var _profile: Dictionary
var _radius: float
var _shown: Array[String] = []


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_orbit = GameState.orbit
	_profile = CradleMode.profile
	_radius = JunkCube.planet_radius
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {}
	CradleMode.profile = CradleMode.default_profile()
	JunkCube.planet_radius = 0.0
	_shown.clear()
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.orbit = _orbit
	CradleMode.profile = _profile
	JunkCube.planet_radius = _radius


## Only what the message bar really shows.
func _on_toast(text: String, kind: String) -> void:
	if not Subtitles.cut(text, kind):
		_shown.append(text)


class Rubble extends RefCounted:
	func hex_center(_hid: int) -> Vector3:
		return Vector3.ZERO


class Yard extends Node3D:
	var field := Rubble.new()


func test_the_first_cd_hint_waits_until_hints_are_shown() -> void:
	var finds := CdFinds.new()
	finds.world = autofree(Yard.new())
	finds._first_done = true
	add_child_autofree(finds)
	finds.set_process(false)
	finds._show("s:dune_caravan", 4, true)
	assert_true(_shown.is_empty(), "before the first robot no hint is shown")
	GameState.stats["robots_built"] = 1.0
	finds._show("s:morning_shift", 5, true)
	assert_eq(_shown, [tr("A scratched CD lay under the trash.")] as Array[String], "the first one that can be shown")
	finds._show("s:sunbaked", 6, true)
	assert_eq(_shown.size(), 1, "and only once")
