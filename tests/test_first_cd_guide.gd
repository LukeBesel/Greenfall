extends GutTest
## One guide at a time: while the opening checklist runs, the first CD (a few metres from the
## workbench) shows no shaft of light and throws no sparkles; the amber beam alone says "go here".
## After the checklist the shaft fades in. (The play-tester of the guidance track saw the CD's 9 m
## gold ray brighter than the guide beam by day during "Fix the workbench".)

class FakeWorld:
	extends Node3D
	var tutorial: Tutorial
	var intro: Node
	var patch: Node3D


func test_no_shaft_during_the_opening_checklist_then_it_fades_in() -> void:
	var world := FakeWorld.new()
	add_child_autofree(world)
	world.tutorial = Tutorial.new()
	autofree(world.tutorial)
	world.tutorial.step = 0
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.position = Vector3(0, 2, 12)
	cam.make_current()
	var cds := CdFinds.new()
	cds.world = world
	cds.set_process(false)
	world.add_child(cds)
	var disc: Node3D = CdFinds.build_first_cd()
	world.add_child(disc)
	cds._discs[CdFinds.FIRST_KEY + "sunbaked"] = disc
	var ray: MeshInstance3D = disc.get_node("Face/Ray")
	var glint: OmniLight3D = disc.get_node("Glint")
	assert_false(world.tutorial.done(), "the checklist is running")
	for i: int in 30:
		cds._process(0.1)
	assert_false(ray.visible, "no shaft while the checklist runs")
	assert_lt(glint.light_energy, 0.35, "only a low glint on the disc")
	assert_true(disc.visible, "the CD itself is there (walking into it still finds it)")
	world.tutorial.step = Tutorial.STEPS.size()
	cds._process(0.1)
	assert_true(ray.visible, "the checklist is done: the shaft starts to show")
	var early: float = float((ray.material_override as ShaderMaterial).get_shader_parameter("show"))
	assert_lt(early, 0.2, "it fades in, it does not pop")
	for i: int in 30:
		cds._process(0.1)
	assert_almost_eq(float((ray.material_override as ShaderMaterial).get_shader_parameter("show")), 1.0, 0.001, "fully up after a moment")
	assert_gt(glint.light_energy, 0.45, "and the glint at its full level")


func test_the_shaft_is_not_the_guide_beams_amber() -> void:
	var code: String = CdFinds._ray_shader().code
	assert_false(code.contains("vec3(1.0, 0.8, 0.25)"), "the old gold of the 9 m ray is gone")
	assert_lte(CdFinds.FIRST_RAY_H, 5.0, "a short shaft, not a beam over the yard")
