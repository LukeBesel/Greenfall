extends GutTest
## O189. Can optional tracking targets strand the required destination?
## Optional trackers on 6762a03: the USB CD clue pin (UsbClues.remember -> Waypoint.set_personal,
## label "CD"), the pet Track pin (PetFriends.toggle_route, label = pet name), the player's own
## pin (Juno / map; "a pinned waypoint wins"), the Night ferry mint lights and their one-time
## discovery hint (Objectives.discovery_hint), and the hub landmark Waypoint (HubPurpose).
## Required destination: the objective card's Waypoint (the lead) and its compass entry
## (Navigator.destination / route_angle).
##
## Production code: Waypoint.yields / is_lead / set_personal / personal_label / personal_point,
## UsbClues.remember / update_pin, Waypoint.Badge.Navigator.layout_pins (the real font).

const UsbClues := preload("res://systems/usb_clues.gd")
const WIDTHS := [184.0, 275.0, 620.0]

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = _flags


func _nav(width: float) -> Control:
	var nav := Waypoint.Badge.Navigator.new()
	add_child_autofree(nav)
	nav.size = Vector2(width, 106)
	nav.destination = "Garden Row  1.8 km"
	nav.goal_m = 1800.0
	nav.home = ""
	nav.route_angle = 0.0
	return nav


func _kinds(nav: Control) -> Array:
	var out: Array = []
	for pin: Dictionary in nav.layout_pins(nav.get_theme_default_font()):
		out.append(pin.kind)
	return out


## The trackers write the planet's one personal pin slot. None of them touches the objective
## Waypoint's target, and an auto pin never replaces the player's own.
func test_optional_trackers_never_replace_the_objective_or_a_player_pin() -> void:
	var mine := Vector3(10, 1500, 0)
	Waypoint.set_personal(mine)
	assert_true(UsbClues.remember("sunbaked", Vector3(0, 1500, 300)))
	assert_eq(Waypoint.personal_point(), mine, "the CD clue keeps the player's pin")
	assert_eq(Waypoint.personal_label(), "", "and does not label it CD")
	Waypoint.set_personal(Vector3.ZERO)
	assert_true(UsbClues.remember("morning_shift", Vector3(0, 1500, 300)))
	assert_eq(Waypoint.personal_label(), "CD", "an empty slot takes the CD clue")
	UsbClues.update_pin("morning_shift", Vector3.ZERO, true)
	assert_eq(Waypoint.personal_point(), Vector3.ZERO, "collecting the CD clears its pin")
	# Two markers that both want a place: the card's marker never yields.
	var lead := Waypoint.new()
	var host := Objectives.new()
	host.add_child(lead)
	add_child_autofree(host)
	var other := Waypoint.new()
	add_child_autofree(other)
	lead._target = Vector3(0, 1500, 50)
	other._target = Vector3(0, 1500, -50)
	assert_true(lead.is_lead())
	assert_false(lead.yields(), "the objective marker never waits for an optional one")
	assert_true(other.yields())


## The compass: the pin row is laid out first and a label that overlaps an earlier one is
## dropped with its marker. Sweep the CD/pet/player pin's bearing against the goal's.
func test_compass_goal_entry_against_each_kind_of_pin() -> void:
	var fixed := "pin_yields" in Waypoint.Badge.Navigator.new()
	var lost := {"player": 0, "pet": 0, "cd": 0}
	var total := 0
	for width: float in WIDTHS:
		var nav := _nav(width)
		for kind: String in ["player", "pet", "cd"]:
			nav.personal = {"player": "300 m", "pet": "Juno  300 m", "cd": "CD  300 m"}[kind]
			if fixed:
				nav.set("pin_yields", kind == "cd")
			for a: int in range(-40, 41, 2):
				nav.personal_angle = float(a)
				var kinds := _kinds(nav)
				assert_true(kinds.has("pin") or kinds.has("goal"))
				if not kinds.has("goal"):
					lost[kind] += 1
				if kind == "cd":
					total += 1
	gut.p("goal entry dropped from the compass (of %d bearings per kind): %s" % [total, str(lost)])
	assert_gt(lost.player, 0, "by design: the player's own pin wins the label conflict")
	assert_gt(lost.pet, 0, "a tracked pet is the player's choice too")
	if not fixed:
		assert_gt(lost.cd, 0, "COUNTEREXAMPLE (base): an automatic CD clue hides the required destination's compass entry")
	else:
		assert_eq(lost.cd, 0, "an automatic CD clue yields to the required destination")


## Bounded: the compass is not the only guide. When the route strip is visible the goal also has
## its own strip; the objective's world marker is the lead Waypoint and never yields. The loss is
## therefore a HUD redundancy, not a stranded destination.
func test_goal_always_keeps_a_compass_entry_when_alone() -> void:
	for width: float in WIDTHS:
		var nav := _nav(width)
		nav.personal = ""
		for a: int in range(-180, 181, 15):
			nav.route_angle = float(a)
			assert_true(_kinds(nav).has("goal") or absf(a) > 75.0, "goal shown at %d deg, width %d" % [a, width])
