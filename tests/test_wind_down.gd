extends GutTest
## A completed book of finds and a paid goal chain should leave every
## invitation usable. Test the real pause replay gate without opening a film.

const WindDown := preload("res://systems/glim/wind_down.gd")


class Yard extends Node3D:
	var orbit: SliceOrbit
	var launching := false


var _yard: Yard
var _card: Objectives
var _director: HomewardDirector
var _profile: Dictionary
var _persist: bool
var _flags: Dictionary


func before_each() -> void:
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	_flags = GameState.flags
	GameState.flags = {}
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	_yard = Yard.new()
	_yard.orbit = SliceOrbit.new()
	_yard.orbit.w = _yard
	_yard.add_child(_yard.orbit)
	_yard.orbit.sites = OrbitSites.new()
	_yard.orbit.add_child(_yard.orbit.sites)
	_director = HomewardDirector.new()
	_director.name = "HomewardDirector"
	_yard.add_child(_director)
	_card = Objectives.new()
	_card.world = _yard
	_yard.add_child(_card)


func after_each() -> void:
	_yard.free()
	GameState.flags = _flags
	CradleMode.profile = _profile
	CradleMode.persist = _persist


func _restore(pid: String) -> void:
	var here := CradleMode.current_world()
	here["planet"] = pid
	var home := Homeward.state()
	home["pct"][pid] = 1.0
	home["beats"] = [Homeward.GREEN_SHOWN if pid == "verdance" else pid + "_restored"]


func test_one_local_line_only_after_the_replay_button_is_available() -> void:
	var lines := {}
	for pid: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		_restore(pid)
		Homeward.state()["beats"].clear()
		assert_eq(WindDown.offer(_card, {}, {}), {}, pid + " still owes its film")
		_restore(pid)
		var row := WindDown.offer(_card, {}, {})
		assert_eq(row.get("id"), "wind_down/" + pid)
		assert_gt(float(row.get("settle_s", 0.0)), GlimDirector.GuideVoice.SETTLE_S)
		var line := str(row.get("text", ""))
		assert_ne(line, "")
		lines[line] = true
		var spoken := {}
		spoken["wind_down/" + pid] = true
		assert_eq(WindDown.offer(_card, {}, spoken), {}, "also after Continue")
	assert_eq(lines.size(), 5)


func test_new_work_film_or_restoration_voice_stays_first() -> void:
	_restore("verdance")
	var task := {"id": "home_return", "text": "yard"}
	assert_eq(WindDown.offer(_card, task, {}), task)
	assert_eq(WindDown.offer(_card, task, {"home_return": true}).get("id"), "wind_down/verdance")
	_card.chain = [{"id": "test_job"}]
	assert_eq(WindDown.offer(_card, {}, {}), {})
	_card.step = 1
	_director._busy = true
	assert_eq(WindDown.offer(_card, {}, {}), {})
	_director._busy = false
	Homeward.state()["beats"].append(HomewardDirector.RENEWAL_VOICE_DUE)
	assert_eq(WindDown.offer(_card, {}, {}), {})
	_restore("anvil")
	Homeward.state()["beats"].append(Homeward.SYSTEM_VOICE_DUE)
	assert_eq(WindDown.offer(_card, {}, {}), {})


func test_after_credits_has_its_own_remembered_line() -> void:
	_restore("verdance")
	var home := Homeward.state()
	home["done"] = true
	Homeward.state()["beats"].append(Homecoming.CREDITS_DUE)
	var spoken := {"wind_down/verdance": true}
	assert_eq(WindDown.offer(_card, {}, spoken), {})
	Homeward.state()["beats"].erase(Homecoming.CREDITS_DUE)
	var row := WindDown.offer(_card, {}, spoken)
	assert_eq(row.get("id"), "wind_down/credits")
	assert_ne(str(row.get("text", "")), "")
	spoken["wind_down/credits"] = true
	assert_eq(WindDown.offer(_card, {}, spoken), {})
