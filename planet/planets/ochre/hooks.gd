extends RefCounted
## [planet-hooks] Ochre's own scenes, plugged into the shared game (core/planet_hooks.gd).
##   outskirts: the desert between the eight bases (planet/planets/ochre/ochre_hinter.gd).
##   finish: the film at 100%, the spring breaks through (story/finish/ochre_finish.gd).


static func outskirts(host: Node3D, ctx: Dictionary) -> Node3D:
	var land := OchreHinter.new()
	land.name = "OchreLand"
	host.add_child(land)
	land.setup(ctx["grid"], ctx["terrain"], ctx["cells"], ctx["hubs"], int(ctx.get("seed", 4471)), ctx.get("keep_out") as YardKeepOut)
	land.focus = ctx.get("focus")
	var sites := OrbitSites.of(host)
	if sites != null and sites.so != null:
		land.dev_hooks(sites.so)
	return land


static func finish(world: Node, _ctx: Dictionary) -> Node:
	return OchreFinish.play(world, {"world": world})
