extends RefCounted
## [planet-hooks] Ochre's own scenes, plugged into the shared game (core/planet_hooks.gd).
##   outskirts: the desert between the eight bases (planet/planets/ochre/ochre_hinter.gd).
##     and Sam's lamp line along its haul roads (planet/planets/ochre/ochre_lamp_line.gd).
##     and the side moments that open with the next planet (planet/planets/ochre/moments/).
##     and the miners' painted signs along the road out of the depot (planet/planets/ochre/ochre_signs.gd).
##     and small surprises along the roads, at the machines and wherever Lumi is (planet/planets/ochre/fun/ochre_fun.gd).
##   hub: the six optional repairs in the inland towns.
##   finish: the film at 100%, the spring breaks through (story/finish/ochre_finish.gd).

const FAVOURS := "res://planet/planets/ochre/favours/favours.gd"


static func outskirts(host: Node3D, ctx: Dictionary) -> Node3D:
	var land := OchreHinter.new()
	land.name = "OchreLand"
	host.add_child(land)
	land.setup(ctx["grid"], ctx["terrain"], ctx["cells"], ctx["hubs"], int(ctx.get("seed", 4471)), ctx.get("keep_out") as YardKeepOut)
	land.focus = ctx.get("focus")
	var line := OchreLampLine.new()
	line.land = land
	host.add_child(line)
	var moments := OchreMoments.new()
	host.add_child(moments)
	moments.setup(land, host)
	line.moments = moments
	var signs := OchreSigns.new()
	signs.setup(land, host)
	host.add_child(signs)
	if DevHooks.has("ochre-signs-play"):  # dev: plays them on foot (tools/ochre_signs_play.gd)
		host.add_child((load("res://tools/ochre_signs_play.gd") as GDScript).new())
	if not DevHooks.has("no-ochre-fun"):
		var fun := OchreFun.new()
		host.add_child(fun)
		fun.setup(land, host, moments)
		if DevHooks.has("ochre-fun"):
			var act: Node = (load("res://tools/ochre_fun_preview.gd") as GDScript).new()
			act.set("fun", fun)
			host.add_child(act)
	if DevHooks.has("ochre-moment"):
		var show: Node = (load("res://tools/ochre_moment_preview.gd") as GDScript).new()
		show.set("moments", moments)
		host.add_child(show)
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


static func hub(frame: Node3D, ctx: Dictionary) -> Node:
	if ctx.get("planet") != "ochre" or int(ctx["hub"]) < 2 or not is_instance_valid(ctx.get("world")):
		return null
	if not frame is HubFrame or (frame as HubFrame).hub != int(ctx["hub"]):
		return null
	if not ResourceLoader.exists(FAVOURS):
		return null
	var repairs := load(FAVOURS) as GDScript
	return repairs.call("hub", frame, ctx) as Node
