extends RefCounted
## Anvil's own scenes, plugged into the shared game (core/planet_hooks.gd).
## Each hook lives with its scene: the land between the bases in anvil_outskirts.gd, the moment at
## 100% in finish_scene.gd.


static func outskirts(host: Node3D, ctx: Dictionary) -> Node3D:
	return AnvilOutskirts.hook(host, ctx)


static func finish(world: Node, ctx: Dictionary) -> Node:
	return AnvilFinish.hook(world, ctx)
