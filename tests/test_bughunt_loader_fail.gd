extends GutTest
## [O118] A scene that cannot be opened (a damaged install) must not leave the loading screen up
## for good: the cover lifts and the scene under it runs again.

var _old: Node
var _scene: Node


func before_each() -> void:
	_old = get_tree().current_scene
	_scene = Node.new()
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene


func after_each() -> void:
	Loader.set("fallback", "res://scenes/main_menu.tscn")
	get_tree().current_scene = _old
	_scene.queue_free()


func test_a_scene_that_will_not_open_lifts_the_cover() -> void:
	var missing := "res://tests/no_such_scene_bughunt.tscn"
	Loader.set("fallback", missing)  # no second scene to fall back to: the old one comes back
	Loader.goto(missing)
	await wait_until(func() -> bool: return not Loader.active, 20.0)
	for e: Variant in get_errors():  # the engine names the missing file: expected
		e.handled = true
	assert_false(Loader.active, "the loading screen lifts")
	assert_false(Loader.visible, "and is gone")
	assert_eq(get_tree().current_scene, _scene, "the scene under it is still the current one")
	assert_eq(_scene.process_mode, Node.PROCESS_MODE_INHERIT, "and it runs again")


func test_a_game_that_will_not_open_falls_back() -> void:
	var n := Node.new()
	n.name = "FallbackScene"
	var ps := PackedScene.new()
	ps.pack(n)
	n.free()
	var path := "user://bughunt_fallback.tscn"
	assert_eq(ResourceSaver.save(ps, path), OK)
	var was: bool = SaveManager.enabled
	Loader.set("fallback", path)
	Loader.goto("res://tests/no_such_scene_bughunt.tscn")
	await wait_until(func() -> bool: return not Loader.active, 30.0)
	for e: Variant in get_errors():
		e.handled = true
	assert_false(Loader.active, "the loading screen lifts")
	var cur: Node = get_tree().current_scene
	assert_eq(str(cur.name) if cur else "", "FallbackScene", "on the fallback scene (the title in the game)")
	assert_false(SaveManager.enabled, "nothing is saved on the way there")
	SaveManager.enabled = was
	_scene = cur if cur else _scene  # after_each frees it
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
