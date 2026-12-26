extends GutTest
## The pause menu can open during a flight. Its "Solar system" entry waits for the landing.

var _profile: Dictionary
var _args: Dictionary


class Yard extends Node:
	var launching := false
	var orbit: SliceOrbit


func before_each() -> void:
	_profile = CradleMode.profile
	_args = DevHooks.args.duplicate()
	CradleMode.profile = CradleMode.default_profile()
	DevHooks.args["open-planets"] = "1"
	Homeward.state()["drive"] = 5


func after_each() -> void:
	CradleMode.profile = _profile
	DevHooks.args = _args


func test_the_solar_system_is_not_offered_during_a_flight() -> void:
	var yard: Yard = autofree(Yard.new())
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.sites = autofree(OrbitSites.new())
	yard.orbit.sites.hop = autofree(HubHop.new())
	var menu := Node.new()
	yard.add_child(menu)
	var column := VBoxContainer.new()
	menu.add_child(column)
	add_child(yard)
	var buttons := LateMenu.add_buttons(menu, column, func(into: Control, text: String, pressed: Callable) -> Button:
		var b := Button.new()
		b.text = text
		b.pressed.connect(pressed)
		into.add_child(b)
		return b)
	var system := buttons[2]
	LateMenu.refresh(menu)
	assert_true(system.visible, "on the ground it is there")
	yard.orbit.sites.hop.flying = true
	LateMenu.refresh(menu)
	assert_false(system.visible, "not on the way to another base")
	yard.orbit.sites.hop.flying = false
	yard.launching = true
	LateMenu.refresh(menu)
	assert_false(system.visible, "not on the way to another planet")
	yard.launching = false
	LateMenu.refresh(menu)
	assert_true(system.visible, "and back after the landing")
