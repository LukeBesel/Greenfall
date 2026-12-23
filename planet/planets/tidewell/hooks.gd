extends RefCounted
## [tw-sea] Tidewell's hooks for the shared globe code (static functions, no class_name).
## Keep this file tiny: each hook's code lives in its own files beside it.


## What lies between the bases (outskirts_field.gd). Called once when the globe is ready.
## ctx: planet, grid, terrain, cells, hubs (Array[Vector3]), seed, keep_out (or null), focus.
static func outskirts(host: Node3D, ctx: Dictionary) -> Node3D:
	var node: Node3D = (load("res://planet/planets/tidewell/outskirts_field.gd") as GDScript).new()
	node.name = "TideOutskirts"
	host.add_child(node)
	node.call("setup", ctx)
	return node
