extends SceneTree
## [a6] Dev: prints a rig's toe path through a gait (godot --headless --path . -s tools/fauna_gait_probe.gd -- --rig=cat --action=Walk).
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var id: String = "cat"
	var act: String = "Walk"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--rig="):
			id = a.get_slice("=", 1)
		if a.begins_with("--action="):
			act = a.get_slice("=", 1)
	var r: FaunaRig = FaunaRig.make(id)
	root.add_child(r)
	var len_s: float = r.anim.get_animation(act).length
	r.play(act, 1.0, 0.0)
	r.advance(0.0)
	var n: int = 110
	print("[gait] %s %s: %.3f s, keyed for %.3f m/s" % [id, act, len_s, FaunaRig.gait_speed(id, act)])
	for k: int in n + 1:
		var line: String = "[gait] %2d" % k
		for b: String in ["ftoe.L", "htoe.L", "fpaw.L", "fcannon.L"]:
			var p: Vector3 = r.to_local(r.skel.to_global(r.skel.get_bone_global_pose(r.skel.find_bone(b)).origin))
			line += "  %s z %+.3f y %.3f" % [b, p.z, p.y]
		print(line)
		r.advance(len_s / n)
	quit()
