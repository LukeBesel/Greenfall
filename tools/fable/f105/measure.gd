extends GutTest
## F105 table for docs/fable/F105.md. Run as a GUT script:
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f105/measure.gd -gexit

const Rig := preload("res://tools/fable/f105/slot_rig.gd")
const Berth := preload("res://systems/fable/f105/berth_policy.gd")


func test_table() -> void:
	var rig := Rig.new()
	add_child(rig)
	rig.prepare()
	rig.reset()
	rig.add_line(8)
	gut.p("line build_s %.0f, yard slots %d" % [rig.fab.build_seconds(), rig.fleet.crew_cap()])
	for cap: int in [8, 3]:
		for back: float in [120.0, 300.0, 900.0, 3600.0]:
			for mode: Berth.Mode in [Berth.Mode.AUTO, Berth.Mode.AS_IS, Berth.Mode.HOLD, Berth.Mode.LEASE, Berth.Mode.TOKEN]:
				var r := rig.run(mode, cap, back)
				gut.p("cap %d back %4.0f | %-12s | paid robot %-8s | stall %6.0f s | robot-min %6.1f | robots %d | over yard %d planet %d | line built %d refunds %d | deadlock %s" % [
					cap, back, r.mode, r.paid_robot, r.stall_s, r.robot_min, r.robots, r.over_local, r.over_planet, r.line_built, r.line_refunds, r.deadlock])
	rig.restore()
	rig.free()
	pass_test("table printed")
