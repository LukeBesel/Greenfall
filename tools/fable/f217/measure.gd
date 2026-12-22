extends GutTest
## F217 numbers. Not part of the suite:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f217/measure.gd -gexit

const Fixture := preload("res://tools/fable/f216/wend_fixture.gd")
const Lab := preload("res://tools/fable/f217/bank_lab.gd")
const Trial := preload("res://tools/fable/f217/trial_crew.gd")

var fx: Fixture


func before_all() -> void:
	fx = Fixture.new()
	fx.build(self)


func after_all() -> void:
	fx.free_all()


func before_each() -> void:
	fx.hold()


func after_each() -> void:
	fx.release()


func test_room_on_two_neighbouring_banks() -> void:
	var crew: Trial = fx.new_crew(false, 16, Trial)
	add_child_autofree(crew)
	var lab := Lab.new()
	lab.start(fx, crew, 0, 0, 0)
	var a := lab.stretch_end(0)
	var b := lab.stretch_end(1)
	print("[f217room] route A alone %d, route B alone %d, both in turn %d, ends %.0f m apart" % [
		lab.bank_room([a]), lab.bank_room([b]), lab.bank_room([a, b]), crew.grid.distance_m(a, b)])
	var m := lab.seam()
	print("[f217room] at the seam: A side alone %d, B side alone %d, both in turn %d" % [
		lab.bank_room([m[0]]), lab.bank_room([m[1]]), lab.bank_room([m[0], m[1]])])
	pass_test("measured")


func test_runs() -> void:
	# boats, drivers, recall at 20 min, age step m, age cap m, first pick only, boats wait, bank limit
	var rows := [
		[2, 2, false, 0.0, 0.0, false, false, 0],
		[2, 2, false, 2.0, 400.0, true, false, 0],
		[2, 2, false, 2.0, 400.0, false, false, 0],
		[2, 2, true, 0.0, 0.0, false, false, 0],
		[2, 2, true, 2.0, 400.0, false, false, 0],
		[4, 2, false, 0.0, 0.0, false, false, 0],
		[4, 2, false, 2.0, 400.0, false, false, 0],
		[4, 2, true, 0.0, 0.0, false, false, 0],
		[4, 2, true, 2.0, 400.0, false, false, 0],
		[4, 2, true, 2.0, 400.0, false, true, 0],
		[4, 2, true, 2.0, 400.0, false, true, 24],
	]
	for cfg: Array in rows:
		for open: bool in [false]:
			seed(217)
			var crew: Trial = fx.new_crew(open, 16, Trial)
			crew.age_step_m = cfg[3]
			crew.age_cap_m = cfg[4]
			crew.age_first_only = cfg[5]
			crew.hold_boats = cfg[6]
			crew.bank_limit = cfg[7]
			add_child(crew)
			var lab := Lab.new()
			lab.start(fx, crew, cfg[0], 0, cfg[1])
			lab.run(1200.0)
			if cfg[2]:
				lab.recall()
			lab.run(5400.0)
			print("[f217run] %s" % [cfg])
			print("[f217run]   %s" % lab.line())
			print("[f217run]   watch: %s" % [lab.states])
			crew.free()
	pass_test("measured")
