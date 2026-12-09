extends GutTest
## A cat by the rocket took the E key: the prompt read "pet the cat" and the rocket's list never
## opened (travel walk at Gantry Works). Animals are "low" entries: anything else in reach wins.

var _r: float


func before_each() -> void:
	_r = JunkCube.planet_radius
	JunkCube.planet_radius = 0.0


func after_each() -> void:
	JunkCube.planet_radius = _r


func _anchor(x: float) -> Node3D:
	var n := Node3D.new()
	add_child_autofree(n)
	n.global_position = Vector3(x, 0, 0)
	return n


func test_a_cat_nearer_than_the_rocket_does_not_take_e() -> void:
	var ia := Interactables.new()
	add_child_autofree(ia)
	var used: Array[String] = []
	ia.register(_anchor(4.0), 6.5, "E   Rocket", func() -> void: used.append("rocket"))
	var cat: Dictionary = ia.register(_anchor(0.5), 1.9, "E   pet the cat", func() -> void: used.append("cat"))
	cat["low"] = true
	assert_eq(ia.prompt(Vector3.ZERO), "E   Rocket", "the rocket keeps the prompt with a cat at Lumi's feet")
	assert_true(ia.try_use(Vector3.ZERO))
	assert_eq(used, ["rocket"] as Array[String], "E opens the rocket, not the cat")


func test_a_cat_alone_can_still_be_petted() -> void:
	var ia := Interactables.new()
	add_child_autofree(ia)
	var used: Array[String] = []
	ia.register(_anchor(40.0), 6.5, "E   Rocket", func() -> void: used.append("rocket"))
	var cat: Dictionary = ia.register(_anchor(0.5), 1.9, "E   pet the cat", func() -> void: used.append("cat"))
	cat["low"] = true
	assert_eq(ia.prompt(Vector3.ZERO), "E   pet the cat")
	ia.try_use(Vector3.ZERO)
	assert_eq(used, ["cat"] as Array[String])


func test_of_two_job_things_the_nearer_wins() -> void:
	var ia := Interactables.new()
	add_child_autofree(ia)
	ia.register(_anchor(4.0), 6.5, "far", func() -> void: pass)
	ia.register(_anchor(1.0), 3.0, "near", func() -> void: pass)
	assert_eq(ia.prompt(Vector3.ZERO), "near")
