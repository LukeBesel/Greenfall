extends RefCounted
## [planet-hooks] Ochre's own scenes, plugged into the shared game (core/planet_hooks.gd).
##   outskirts: the desert between the eight bases (planet/planets/ochre/ochre_hinter.gd).
##     and Sam's lamp line along its haul roads (planet/planets/ochre/ochre_lamp_line.gd).
##   finish: the film at 100%, the spring breaks through (story/finish/ochre_finish.gd).


static func outskirts(host: Node3D, ctx: Dictionary) -> Node3D:
	var land := OchreHinter.new()
	land.name = "OchreLand"
	host.add_child(land)
	land.setup(ctx["grid"], ctx["terrain"], ctx["cells"], ctx["hubs"], int(ctx.get("seed", 4471)), ctx.get("keep_out") as YardKeepOut)
	land.focus = ctx.get("focus")
	var line := OchreLampLine.new()
	line.land = land
	host.add_child(line)
	if DevHooks.has("ochre-switch") or DevHooks.has("ochre-lamp-walk") or DevHooks.has("ochre-lamp-shots") or DevHooks.has("ochre-haul") or DevHooks.has("ochre-haul-shots"):
		var dev: Node = (load("res://tools/ochre_switch_preview.gd") as GDScript).new()
		dev.set("line", line)
		host.add_child(dev)
	# The dev flags (--ochre-land-walk, -goto, -tour, -report) need the slice, which is not
	# reachable from the world while its sites are still being set up: one frame later it is.
	land.get_tree().process_frame.connect(func() -> void:
		var sites := OrbitSites.of(host)
		if is_instance_valid(land) and sites != null and sites.so != null:
			land.dev_hooks(sites.so), CONNECT_ONE_SHOT)
	return land


static func finish(world: Node, _ctx: Dictionary) -> Node:
	return OchreFinish.play(world, {"world": world})
