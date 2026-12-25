extends GutTest
## A film's set drawn unseen before its film (systems/finish_ahead.gd): a little at a time, never by itself, and
## gone when it is done or when the film begins.


class Stage extends Node:
	var left: int = 3
	var vp := SubViewport.new()
	var shown: Array[float] = []
	var boxes: Array[MeshInstance3D] = []

	func _ready() -> void:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.own_world_3d = true
		add_child(vp)

	func raise_piece() -> bool:
		var b := MeshInstance3D.new()
		b.mesh = BoxMesh.new()
		b.material_override = StandardMaterial3D.new()
		vp.add_child(b)
		boxes.append(b)
		left -= 1
		return left > 0

	func views() -> Array:
		return [vp]

	func moving() -> Array:
		return [vp]

	func length() -> float:
		return FinishAhead.EVERY_S * 2.5

	func seek(at: float) -> void:
		shown.append(at)


class Hooks extends RefCounted:
	static var stage: Stage

	static func rehearsal(host: Node, _ctx: Dictionary) -> Node:
		stage = Stage.new()
		host.add_child(stage)
		return stage


func after_each() -> void:
	PlanetHooks.scripts.erase("testball")
	FinishAhead.stop()


func test_a_set_is_built_shown_and_put_away() -> void:
	PlanetHooks.scripts["testball"] = Hooks
	assert_true(await FinishAhead.run("testball"))
	var s: Stage = Hooks.stage
	assert_eq(s.boxes.size(), 3)
	var step: float = FinishAhead.EVERY_S
	assert_eq(s.shown, [0.0, 0.0, step, step * 2.0, step * 2.5] as Array[float], "the film from start to end")
	assert_true(s.is_queued_for_deletion(), "nothing of it stays")


func test_the_film_stops_it() -> void:
	PlanetHooks.scripts["testball"] = Hooks
	var over: Array = []
	(func() -> void: over.append(await FinishAhead.run("testball"))).call()
	await wait_process_frames(2)
	FinishAhead.stop()
	await wait_seconds(0.5)
	assert_eq(over, [false])


func test_a_planet_without_one_is_ready_at_once() -> void:
	assert_true(await FinishAhead.run("nowhere"))


## The two real ones: the set the film shows, with its views at rest until they are asked.
func test_anvil_and_rime_bring_their_sets(id: String = use_parameters(["anvil", "rime"])) -> void:
	var stage: Node = PlanetHooks.run(id, "rehearsal", self, {"planet": id})
	var turns: int = 0
	while stage.call("raise_piece") and turns < 2000:
		turns += 1
		await wait_process_frames(1)
	assert_lt(turns, 2000, "the set stands")
	var views: Array = stage.call("views")
	assert_gte(views.size(), 2)
	var pieces: int = 0
	for vp: SubViewport in views:
		assert_eq(vp.render_target_update_mode, SubViewport.UPDATE_DISABLED, "%s draws nothing by itself" % vp.name)
		pieces += vp.find_children("*", "GeometryInstance3D", true, false).size()
	assert_gt(pieces, 40)
	assert_gt(float(stage.call("length")), 30.0)
	for i: int in 8:
		stage.call("seek", float(stage.call("length")) * i / 7.0)
	stage.free()
	await wait_process_frames(2)


## Telling Godot a shadow filter, even the same one, throws away every finished pipeline in the game: what the
## loading screen and the rehearsal had made was gone again as soon as something asked for the preset's look.
func test_the_shadow_filter_is_only_told_when_it_changes() -> void:
	var quality: int = Settings.quality
	Settings.quality = Settings.Quality.LOW
	Settings.apply_render_quality(Environment.new(), null)
	var told: int = Settings.filters_told
	Settings.apply_render_quality(Environment.new(), null)
	assert_eq(Settings.filters_told, told, "the same preset again says nothing")
	Settings.quality = Settings.Quality.HIGH
	Settings.apply_render_quality(Environment.new(), null)
	var sent: int = Settings.filters_told
	Settings.quality = quality
	Settings.apply_render_quality(Environment.new(), null)
	assert_between(sent, told, told + 1)
	for f: String in ["res://autoload/Settings.gd"]:
		assert_eq(FileAccess.get_file_as_string(f).count("shadow_filter_set_quality("), 2, "one place tells it")


## One piece of every kind is drawn by itself; a second of the same material and mesh needs nothing new.
func test_only_a_new_kind_of_piece_is_drawn_alone() -> void:
	var seen: Dictionary = {}
	var a := MeshInstance3D.new()
	a.mesh = BoxMesh.new()
	a.material_override = StandardMaterial3D.new()
	var b := MeshInstance3D.new()
	b.mesh = BoxMesh.new()
	b.material_override = StandardMaterial3D.new()
	(b.material_override as StandardMaterial3D).albedo_color = Color.RED
	assert_true(FinishAhead.is_new(a, seen))
	assert_false(FinishAhead.is_new(b, seen), "another colour is the same shader")
	(b.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	assert_true(FinishAhead.is_new(b, seen), "see-through is another")
	b.material_override = StandardMaterial3D.new()
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	assert_true(FinishAhead.is_new(b, seen), "without a shadow it is drawn in another way")
	var crowd := MultiMeshInstance3D.new()
	crowd.multimesh = MultiMesh.new()
	crowd.multimesh.mesh = a.mesh
	crowd.material_override = a.material_override
	assert_true(FinishAhead.is_new(crowd, seen), "many at once is another")
	for n: Node in [a, b, crowd]:
		n.free()
