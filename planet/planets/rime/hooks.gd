extends RefCounted
## [rime] Rime's hooks for the shared planet code (interface v1, 23 Dec 2026).
## All static and optional. The shared code calls them by path, so there is no class_name.
##   outskirts(host, ctx)  the land between Rime's bases (planet/planets/rime/rime_outskirts.gd)
##   finish(world, ctx)    Rime's own moment at 100% clean (planet/planets/rime/rime_finish.gd)
## Each piece lives in its own script, loaded here on first use, so a missing piece is skipped
## and the planet still plays.

const OUTSKIRTS_PATH := "res://planet/planets/rime/rime_outskirts.gd"
const TALES_PATH := "res://planet/planets/rime/tales/tales.gd"
const FUN_PATH := "res://planet/planets/rime/fun/fun.gd"
const SUNS_PATH := "res://planet/planets/rime/ice_suns.gd"
const FINISH_PATH := "res://planet/planets/rime/rime_finish.gd"


## Called once when the globe is ready. ctx: planet, grid, terrain, cells, hubs, seed, keep_out,
## focus. Returns the node it added to host, or null when the piece is not there.
static func outskirts(host: Node3D, ctx: Dictionary) -> Node3D:
	_restore_finish(host, ctx)
	host.add_child((load("res://planet/planets/rime/jobs/rime_jobs.gd") as GDScript).new())  # the bases' own jobs
	if DevHooks.has("rime-jobs"):  # dev: plays them all
		host.add_child((load("res://planet/planets/rime/jobs/jobs_walk.gd") as GDScript).new())
	if not ResourceLoader.exists(OUTSKIRTS_PATH):
		return null
	var script: GDScript = load(OUTSKIRTS_PATH)
	var land: Node3D = script.build(host, ctx)
	if land != null:  # the story chapters with a play of their own (tales/tales.gd)
		var tales: Node3D = (load(TALES_PATH) as GDScript).new()
		tales.call("setup", ctx, land)
		host.add_child(tales)
		var fun: Node3D = (load(FUN_PATH) as GDScript).new()  # what is only for fun (fun/fun.gd)
		fun.call("setup", ctx, land)
		host.add_child(fun)
		var suns: Node3D = (load(SUNS_PATH) as GDScript).new()  # five suns of ice outside the home camp (ice_suns.gd)
		suns.call("setup", "ice_suns", ctx, land)
		suns.set("world", host)
		host.add_child(suns)
	return land


## A Rime whose moment has played keeps its opened water and wider aurora: laid again each time
## the globe is built (rime_finish.gd restore(); nothing happens before the moment).
static func _restore_finish(host: Node, ctx: Dictionary) -> void:
	if ResourceLoader.exists(FINISH_PATH) and GameState.flags.has("rime_lead"):
		(load(FINISH_PATH) as GDScript).restore(host, ctx)


## The film's set for systems/finish_ahead.gd, drawn unseen while the last hexes are cleaned.
static func rehearsal(host: Node, _ctx: Dictionary) -> Node:
	var n: Node = (load("res://planet/planets/rime/finish_rehearsal.gd") as GDScript).new()
	host.add_child(n)
	return n


## Called once at 100% when no screen is open. ctx: planet, index, lumi, site. Returns a node
## with the signal `finished`, emitted once, or null when the piece is not there.
static func finish(world: Node, ctx: Dictionary) -> Node:
	if not ResourceLoader.exists(FINISH_PATH):
		return null
	var script: GDScript = load(FINISH_PATH)
	return script.play(world, ctx)
