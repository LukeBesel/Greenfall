extends Node
## [anvil-look] Dev: adds the shaders and material kinds of every Anvil site prefab (all ten, as a
## ruin and restored) to data/shader_preheat.json, so the first launch compiles them behind the
## loading screen and not in the frame a base is first seen (docs/PERFORMANCE.md).
##   godot --headless --path . res://planet/planets/anvil/anvil_preheat_record.tscn
## Then diff data/shader_preheat.json. The globe's own run (`--record-shaders`, rendered) adds what
## the planet draws outside its bases.


func _ready() -> void:
	await get_tree().process_frame
	var mats: Array[Material] = []
	var seen: Dictionary = {}
	for id: String in AnvilSites.SITES:
		for st: Array in [[1, 0.0], [3, 0.5], [5, 1.0]]:
			var host := Node3D.new()
			add_child(host)
			AnvilSites.build(host, id, int(st[0]), float(st[1]), {"hub_index": 1})
			for n: Node in host.find_children("*", "GeometryInstance3D", true, false):
				for m: Material in ShaderWarmup._materials_of(n as GeometryInstance3D):
					if ShaderWarmup._spatial(m) and not seen.has(m):
						seen[m] = true
						mats.append(m)
			host.queue_free()
			await get_tree().process_frame
		print("[anvil-preheat] %s: %d materials so far" % [id, mats.size()])
	ShaderPreheat.record(mats, false)
	get_tree().quit()
