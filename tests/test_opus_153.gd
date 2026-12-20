extends GutTest
## O153 regression: Haul Bugs keep custody of their bales while scales go away under them
## (station rebuilt or upgraded, hub frame asleep or moved, yard depot removed, driver reassigned
## to another hub, save round trips). Small slice of tools/opus/o153/custody_fuzz.gd plus one
## scripted case: a loaded driver reassigned mid-drive sells its load once, at its new hub.

const Fuzz := preload("res://tools/opus/o153/custody_fuzz.gd")

var f: Fuzz


func before_each() -> void:
	f = Fuzz.new()
	add_child(f)
	f.before_all()


func after_each() -> void:
	f.after_all()
	f.free()


func test_random_scale_loss_keeps_every_bale_and_pays_once() -> void:
	var tot: Dictionary = f.measure(8, [2, 1, 1, 1, 1, 2, 2, 3], false)
	assert_eq(int(tot["faulty"]), 0, str(tot["lines"]))
	assert_eq(int(tot["hauled"]), int(tot["made"]), "every bale delivered by the end")
	assert_gt(int(tot["events_on_load"]), 20, "events hit loaded forks")


func test_a_loaded_driver_reassigned_mid_drive_sells_its_load_once_at_the_new_hub() -> void:
	f._setup()
	var crew: SphereCrew = f.crew
	var r := RandomNumberGenerator.new()
	r.seed = 153
	var driver := crew.spawn("haulbug", 0, f._near_cell(r, Fuzz.HOME), Fuzz.HOME)
	for i: int in 2:
		f._robot_bale(r, Fuzz.HOME)
	for tick: int in 400:
		crew.run_far(0.5)
		if driver.mode == "to_depot" and (driver.carry as Array).size() == 2:
			break
	assert_eq(driver.mode, "to_depot")
	assert_eq((driver.carry as Array).size(), 2)
	assert_eq(crew.cashed, 0.0)
	crew.transfer(driver, f.landing)
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	driver = crew.units[0]
	assert_eq((driver.carry as Array).size(), 2, "the load rides along")
	crew.run_far(300.0, 0.5)
	assert_true((driver.carry as Array).is_empty())
	assert_eq(int(driver.log.hauled), 2)
	assert_eq(f.yard.depot.cashed, 2, "sold at the landing yard's scale")
	assert_eq(f.local.cashed, 0)
	var sold := 0
	for st: Outpost in f.stations:
		sold += st.scale_depot.cashed
	assert_eq(sold, 0)
	assert_gt(crew.cashed, 0.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), crew.cashed, 0.001)
	f._teardown()
