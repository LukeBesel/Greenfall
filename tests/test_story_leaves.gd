extends GutTest
## The world left in the middle of a scene (Quit to title, a flight to another planet): it is out of the
## tree for a frame before it is freed. A scene that waits on the tree's own frame or timer is woken then
## and asks a tree that is not there ("That night...", story/core_charge.gd), or wakes after it is gone.

class Pilot extends Node3D:
	pass


class Stage extends Node3D:
	var patch: Node3D
	var hud: CanvasLayer
	var wren: Node


var _w: Stage


func before_each() -> void:
	_w = Stage.new()
	_w.patch = Pilot.new()
	_w.add_child(_w.patch)
	_w.hud = CanvasLayer.new()
	_w.add_child(_w.hud)
	add_child(_w)
	_w.patch.position = Vector3(0, 1, 0)


func _leave() -> void:
	remove_child(_w)
	for k: int in 3:
		await get_tree().process_frame
	_w.free()
	for k: int in 3:
		await get_tree().process_frame
	assert_engine_error_count(0)
	assert_push_error_count(0)


func _frames(n: int) -> void:
	for k: int in n:
		await get_tree().process_frame


func test_the_night_the_ark_crosses_ends_with_its_world() -> void:
	var core := CoreCharge.new()
	core.world = _w
	core.set_process(false)
	_w.add_child(core)
	core._beat_ark_star()
	var t0 := Time.get_ticks_msec()
	while _w.get_node_or_null("ArkStar") == null and Time.get_ticks_msec() - t0 < 5000:
		await get_tree().process_frame
	assert_not_null(_w.get_node_or_null("ArkStar"), "the star is up")
	await _frames(3)
	await _leave()


func test_a_film_left_while_it_fades_out_ends_with_its_world() -> void:
	var c := Cine.new()
	c.world = _w
	_w.add_child(c)
	c.begin()
	c.end()
	await _frames(2)
	remove_child(_w)
	_w.free()
	await get_tree().create_timer(0.6).timeout
	assert_engine_error_count(0)


func test_waits_end_with_their_node() -> void:
	var woke := []
	var n := Node.new()
	_w.add_child(n)
	(func() -> void:
		await StoryScene.frame(n)
		woke.append("frame")
		await StoryScene.frame(n)
		woke.append("again")
		await StoryScene.wait(n, 0.05)
		woke.append("wait")
		while true:
			await StoryScene.frame(n)
			woke.append(n.is_inside_tree())).call()
	var t0 := Time.get_ticks_msec()
	while woke.size() < 5 and Time.get_ticks_msec() - t0 < 3000:
		await get_tree().process_frame
	assert_eq(woke.slice(0, 3), ["frame", "again", "wait"])
	var had := woke.size()
	_w.remove_child(n)
	await _frames(3)
	assert_eq(woke.size(), had, "out of the tree nothing wakes")
	_w.add_child(n)
	n.free()
	await _leave()


func test_a_wait_can_stand_still_behind_the_pause_menu() -> void:
	var done := []
	(func() -> void:
		await StoryScene.wait(_w, 0.05, false)
		done.append(1)).call()
	(func() -> void:
		await StoryScene.wait(_w, 0.05)
		done.append(2)).call()
	get_tree().paused = true
	await get_tree().create_timer(0.2).timeout
	assert_eq(done, [2])
	get_tree().paused = false
	await get_tree().create_timer(0.2).timeout
	assert_eq(done, [2, 1])
	await _leave()
