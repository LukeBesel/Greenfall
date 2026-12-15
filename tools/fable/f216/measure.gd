extends GutTest
## F216 numbers. Not part of the suite:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f216/measure.gd -gexit

const Fixture := preload("res://tools/fable/f216/wend_fixture.gd")
const Handoff := preload("res://systems/fable/f216/handoff.gd")
const Audit := preload("res://tools/fable/f216/audit.gd")
const RiverRun := preload("res://tools/fable/f216/river_run.gd")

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


func test_static() -> void:
	for open: bool in [false, true]:
		var crew := fx.new_crew(open)
		add_child_autofree(crew)
		var a := Audit.run(fx, crew, Handoff.new().attach(crew, fx.home))
		print("[f216] bridge %s: %s" % ["open" if open else "closed", Audit.line(a)])
	pass_test("measured")


func test_half_hour_on_the_river() -> void:
	for open: bool in [false, true]:
		for drivers: int in [1, 2]:
			for use: bool in [false, true]:
				seed(216)
				var crew := fx.new_crew(open)
				add_child(crew)
				var r := RiverRun.new()
				r.start(fx, crew, 2, drivers, 0, use)
				r.run(1800.0)
				print("[f216run] bridge %s, 2 boats, %d driver(s), %s: %s" % ["open" if open else "closed", drivers, "prototype" if use else "crew rule", r.line()])
				crew.free()
	pass_test("measured")
