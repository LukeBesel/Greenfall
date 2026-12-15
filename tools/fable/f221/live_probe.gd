extends SceneTree
## [F221] godot --headless --path . -s tools/fable/f221/live_probe.gd -- --fresh --orbit --no-intro --no-steam --save-dir=f221probe
## Boots the real game on a scratch profile and looks for the node that hands out the Locker's
## first robot looks. Then gives it every chance: a Locker, one robot built, ten seconds.


func _initialize() -> void:
	_run.call_deferred()


func _count(node: Node, script_path: String) -> int:
	var n := 0
	var s: Script = node.get_script()
	if s and s.resource_path == script_path:
		n += 1
	for c: Node in node.get_children():
		n += _count(c, script_path)
	return n


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/boot.tscn")
	var waited := 0.0
	while waited < 240.0:
		await create_timer(2.0).timeout
		waited += 2.0
		var slice := root.get_node_or_null("Slice")
		if slice and slice.get("patch") != null and slice.get("fleet") != null and waited > 45.0:
			break
	var builder: GDScript = load("res://systems/robot_builder.gd")
	var cabinet: GDScript = load("res://systems/camp/locker_cabinet.gd")
	var gs: Node = root.get_node("GameState")
	print("[f221-live] world ready after %.0f s; RobotBuilder nodes in the tree: %d" % [waited, _count(root, "res://systems/robot_builder.gd")])
	print("[f221-live] Contracts nodes: %d, Garden nodes: %d, Outposts nodes: %d" % [_count(root, "res://systems/contracts.gd"), _count(root, "res://plants/garden.gd"), _count(root, "res://automation/outposts.gd")])
	print("[f221-live] Locker owned at start: %s; bobble_plant %d, treads %d, lucky_clover %d" % [cabinet.owned(), builder.count("bobble_plant"), builder.count("treads"), builder.count("lucky_clover")])
	gs.flags["locker_owned"] = true
	gs.inc_stat("robots_built")
	root.get_node("EventBus").robot_built.emit("probe")
	await create_timer(10.0).timeout
	print("[f221-live] after a Locker, one robot built and 10 s: bobble_plant %d, treads %d, starter flag %s" % [builder.count("bobble_plant"), builder.count("treads"), builder.st().get("starter", false)])
	quit(0)
