extends RefCounted
## Anvil's own scenes, plugged into the shared game (core/planet_hooks.gd).
## Each hook lives with its scene: the land between the bases in anvil_outskirts.gd, the late
## bases' own jobs in foundry_jobs.gd, the three played chapters in foundry_trail.gd, the marble run
## at Furnace Row in ball_run.gd, the moment at 100% in finish_scene.gd.


## The looks of the land's pieces, one a frame.
static func ahead() -> Array[Callable]:
	return AnvilOutskirtsField.prewarm_pieces()


static func outskirts(host: Node3D, ctx: Dictionary) -> Node3D:
	host.add_child((load("res://planet/planets/anvil/foundry_jobs.gd") as GDScript).new())
	AnvilFun.attach(host)  # the small surprises
	if DevHooks.has("tw-jobs"):  # dev: walks the bases' own jobs (tools/tw_jobs_preview.gd)
		host.add_child((load("res://tools/tw_jobs_preview.gd") as GDScript).new())
	# Night shift's ground first: the land, the ball run and the outposts then keep off it.
	(load("res://planet/planets/anvil/night_shift.gd") as GDScript).call("hold_ground", ctx)
	var land: Node3D = AnvilOutskirts.hook(host, ctx)
	var trail: Node3D = (load("res://planet/planets/anvil/foundry_trail.gd") as GDScript).new()
	trail.set("ctx", ctx)
	trail.set("land", land)
	host.add_child(trail)
	var run: Node3D = (load("res://planet/planets/anvil/ball_run.gd") as GDScript).new()
	run.set("ctx", ctx)
	host.add_child(run)
	if DevHooks.has("ball-run-play") or DevHooks.has("ball-run-kept"):  # dev: plays it on foot (tools/ball_run_play.gd)
		host.add_child((load("res://tools/ball_run_play.gd") as GDScript).new())
	if DevHooks.has("anvil-chapter"):  # dev: plays a late chapter (tools/anvil_chapters_preview.gd)
		host.add_child((load("res://tools/anvil_chapters_preview.gd") as GDScript).new())
	return land


## The film's set for systems/finish_ahead.gd, drawn unseen while the last hexes are cleaned.
static func rehearsal(host: Node, _ctx: Dictionary) -> Node:
	var n: Node = (load("res://planet/planets/anvil/finish_rehearsal.gd") as GDScript).new()
	host.add_child(n)
	return n


static func finish(world: Node, ctx: Dictionary) -> Node:
	return AnvilFinish.hook(world, ctx)
