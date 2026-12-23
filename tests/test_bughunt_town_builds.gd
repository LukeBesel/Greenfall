extends GutTest
## A base's town goes up a few milliseconds a frame. What happens to it meanwhile: a level gained, a flight away.


func after_each() -> void:
	BuildBudget.current = null


func _prefab(restyles: bool) -> SitePrefab:
	var p := SitePrefab.new()
	p.builder = func(parent: Node3D, st: int, _r: float) -> void:
		for i: int in 4:
			await get_tree().process_frame
		var town := Node3D.new()
		town.name = "Town%d" % st
		parent.add_child(town)
	if restyles:
		p.restyler = func(content: Node3D, st: int, _r: float) -> bool:
			content.get_child(0).name = "Town%d" % st
			return true
	add_child_autofree(p)
	return p


func _towns(p: SitePrefab) -> Array:
	var out: Array = []
	for c: Node in p.get_children():
		if c != p.anchors_root and not c is StaticBody3D:
			out.append_array(c.get_children().map(func(n: Node) -> String: return str(n.name)))
	return out


func test_a_level_gained_while_the_town_goes_up_leaves_one_town() -> void:
	for restyles: bool in [false, true]:
		var p := _prefab(restyles)
		watch_signals(p)
		p.build()
		await wait_process_frames(2)
		p.set_stage(2)
		p.set_stage(3)
		await wait_process_frames(16)
		assert_eq(_towns(p), ["Town3"])
		assert_true(p.is_built)
		assert_signal_emit_count(p, "rebuilt", 1)
		p.set_stage(4)
		await wait_process_frames(8)
		assert_eq(_towns(p), ["Town4"], "and later levels go on as before")


func test_flying_on_before_anvils_town_stands_is_quiet() -> void:
	var spot := Node3D.new()
	add_child(spot)
	BuildBudget.begin_play(get_tree(), 0)
	AnvilSites.build_async(spot, "rail_depot", 1, 0.0, {"hub_index": 3, "seed": 5})
	await wait_process_frames(3)
	assert_gt(spot.get_child_count(), 0, "it has begun")
	spot.free()
	await wait_process_frames(8)
	assert_true(BuildBudget.active())
