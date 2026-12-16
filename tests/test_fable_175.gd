extends GutTest
const Ferry := preload("res://systems/field_relics.gd")

class Road extends Node3D:
	var building := false
	var patch := Node3D.new()
	func any_modal_open() -> bool: return false

func test_full_speed_reentry() -> void:
	var speed := SphereMotor.new().speed*float(HoverSled.TIERS.back().speed_mult)*float(HoverSled.TIERS.back().boost_mult)
	for hz in [30,60,120]:
		var w := Road.new()
		add_child_autofree(w)
		w.add_child(w.patch)
		var so := SliceOrbit.new()
		so.w = w
		so.cam = SphereCam.new()
		w.add_child(so)
		so.add_child(so.cam)
		var trail := Ferry.new()
		trail.orbit = so
		trail.registry = Interactables.new()
		w.add_child(trail.registry)
		w.add_child(trail)
		trail.set_process(false)
		var e := {"info":Ferry.catalog()[0],"i":0,"pos":Vector3.UP*1200,"hinted":false}
		trail.trail.append(e)
		var original := 0
		for side in [1,-1,1]:
			var visible := 0
			for frame in range(6*hz+1):
				var x: float = side*(frame*speed/hz-speed*3)
				w.patch.position = e.pos+Vector3.RIGHT*x
				trail._process(1.0/hz)
				if e.has("node"):
					if not original: original = e.node.get_instance_id()
					assert_eq(e.node.get_instance_id(),original)
					if e.node.visible: visible += 1
			assert_gt(visible,0)
			assert_false(e.node.visible)
			assert_eq(trail.registry._items.size(),1)
			print("F175 Hz=",hz," visible ticks=",visible," speed=",speed)
