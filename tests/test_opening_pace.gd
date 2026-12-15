extends "res://tests/support/opening_pace.gd"


func test_standard_opening_funds_an_unattended_sale() -> void:
	_play_opening(false)
	await get_tree().process_frame  # release temporary Robot handles and sold cubes


func test_a_generator_detour_still_leads_to_a_paid_working_crew() -> void:
	_play_opening(true)
	await get_tree().process_frame


func test_investing_in_bale_pressure_still_funds_the_crew() -> void:
	_play_opening(false, "compactor_pressure")
	await get_tree().process_frame


func test_investing_in_carry_stack_still_funds_the_crew() -> void:
	_play_opening(false, "carry_stack")
	await get_tree().process_frame


func test_buying_scoop_speed_first_and_holding_to_full_still_funds_the_crew() -> void:
	_hold_to_full = true
	_play_opening(false, "", true)
	await get_tree().process_frame


func test_first_purchase_and_press_timing_on_the_controller_route(route: Dictionary = use_parameters([
	{"speed_first": false, "held": false},
	{"speed_first": true, "held": false},
	{"speed_first": false, "held": true},
	{"speed_first": true, "held": true},
])) -> void:
	_leave_hex_bales = true
	_hold_to_full = route.held
	_play_opening(false, "", route.speed_first)
	assert_gt(_trace.field_bales, 0, "the first unassisted block leaves bales behind")
	if _hold_to_full:
		assert_eq(_trace.perfect_at_power, 0)
	else:
		assert_gt(_trace.perfect_at_power, 0)
		assert_lte(_trace.juno_sales, 12, "the first Perfect cuts the early Juno round trips")
	await get_tree().process_frame
