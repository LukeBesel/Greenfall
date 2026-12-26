extends Node3D
## One small thing to meet on Rime, off the card: a toy, a surprise, something the bases do by themselves
## (fun.gd lists them). A piece extends this and overrides the parts under "For the piece".
##
## What it must remember is in `state`, saved as GameState.flags["rime_fun_" + id]: plain numbers, strings,
## arrays and dictionaries (whole numbers come back from a save as floats: read them with int()).
## Nothing here is timed, nothing can be lost, nothing blocks the card, and a piece that is not wanted can
## be walked past. It keeps quiet while a film, a flight, a screen or a story chapter has the stage (quiet()).
##
## Two kinds:
##   standing  things that are simply there near Lumi (snowballs, the snowcat, fishing holes): _tend()
##   passing   things that happen now and then (event = true): the world events ask can_start(), then
##             start(); the piece says ended when it is over, handled or not.

signal ended(handled: bool)

const POLL_S: float = 0.3

var id: String = ""
## True for a piece that happens now and then instead of standing there.
var event: bool = false
var world: Node
var land: Node3D             # rime_outskirts.gd: trail, huts, ponds; is_settled(), clear_disc(), line_near()
var hubs: Array[Vector3] = []  # unit directions, by site number
var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var keep_out: YardKeepOut
var state: Dictionary = {}
var ready_: bool = false     # the world is up and `state` is read

var _wait: float = 0.0


func setup(p_id: String, ctx: Dictionary, p_land: Node3D) -> void:
	id = p_id
	name = "Fun_" + id
	land = p_land
	for h: Variant in ctx.get("hubs", []):
		hubs.append((h as Vector3).normalized())
	grid = ctx.get("grid")
	terrain = ctx.get("terrain")
	cells = ctx.get("cells")
	keep_out = ctx.get("keep_out") as YardKeepOut


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = POLL_S
		_poll()
	if ready_:
		_live(delta)


func _poll() -> void:
	if world == null:
		world = get_parent().get_parent()  # fun.gd -> OrbitSites' host, as for the chapters
	if not ready_:
		if world.get("objectives") == null or world.get("interactables") == null or lumi() == null or OrbitSites.of(world) == null:
			return
		open_in(world, GameState.flags.get(_flag(), {}))
	_tend()


## Opens the piece with a world that has at least patch and interactables: the game, the picture stage, a test.
func open_in(p_world: Node, p_state: Dictionary = {}) -> void:
	world = p_world
	state = p_state
	ready_ = true
	_wake()


# --- For the piece ------------------------------------------------------------------------------------

## Once, when the world is up or a save is loaded: read `state`, fill what is missing. Don't write state
## before something has really happened (keep()), so a save stays free of pieces nobody met.
func _wake() -> void:
	pass


## About three times a second: put up what should stand near Lumi, take away what is far.
func _tend() -> void:
	pass


## Every frame. Return at once while nothing of the piece is near.
func _live(_delta: float) -> void:
	pass


## A passing piece: is there a place and a reason for it now?
func can_start() -> bool:
	return false


## A passing piece: begin near Lumi. False when it found no place after all.
func start() -> bool:
	return false


## A passing piece: take everything away without a word (the save, a flight, a test).
func stop() -> void:
	pass


## Dev: --rime-fun=ID puts the piece in front of Lumi, met and ready to use, whatever the game's progress.
func dev_show() -> void:
	start()


# --- What a piece uses --------------------------------------------------------------------------------

func lumi() -> Node3D:
	return world.get("patch") as Node3D


func _flag() -> String:
	return "rime_fun_" + id


func keep() -> void:
	GameState.flags[_flag()] = state


## The base Lumi is nearest to, -1 beyond `within` metres.
func site_near(within: float = 220.0) -> int:
	var best: int = -1
	var best_m: float = within
	for i: int in hubs.size():
		var m: float = (hubs[i] * terrain.R).distance_to(lumi().global_position)
		if m < best_m:
			best_m = m
			best = i
	return best


## Whether base i has been woken (the home camp counts from the start).
func woken(site: int) -> bool:
	return HubPlan.is_home("rime", site) or HubPlan.woken(site)


## True while something else has the stage: a flight, a film, an open screen, a story chapter's step.
func quiet() -> bool:
	return stage_taken() or trail_step() != ""


func stage_taken() -> bool:
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null and sites.hop != null and sites.hop.flying:
		return true
	if StoryScene.busy(world) or Loader.active:
		return true
	return world.has_method("any_modal_open") and bool(world.call("any_modal_open"))


## The story chapter's step on the card, or "".
func trail_step() -> String:
	var steps: Objectives = world.get("objectives") as Objectives
	if steps == null or steps.step >= steps.chain.size():
		return ""
	var now: Dictionary = steps.chain[steps.step]
	return str(now.get("id", "?")) if now.has("trail") else ""


## Up at a point of the globe.
func up_at(p: Vector3) -> Vector3:
	return p.normalized()


## The ground under a point.
func ground(p: Vector3) -> Vector3:
	return terrain.ground(p.normalized())


## Open, dry, flat ground between `near_m` and `far_m` from Lumi with `r_m` free metres round it: no water, no
## building, no trail, no trash left when `clean` is true. null when there is none.
func open_spot(near_m: float, far_m: float, r_m: float, clean: bool, rng: RandomNumberGenerator) -> Variant:
	var here: Vector3 = lumi().global_position
	var up: Vector3 = up_at(here)
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
	for k: int in 40:
		var at: Vector3 = here + side.rotated(up, rng.randf() * TAU) * lerpf(near_m, far_m, rng.randf())
		if spot_free(at, r_m, clean):
			return ground(at)
	return null


func spot_free(at: Vector3, r_m: float, clean: bool) -> bool:
	var up: Vector3 = up_at(at)
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
	var mid: Vector3 = ground(at)
	for k: int in 7:
		var p: Vector3 = at if k == 0 else at + side.rotated(up, TAU * k / 6.0) * r_m
		var c: int = grid.cell_at(p.normalized())
		if c < 0 or cells.state[c] == 5 or cells.has_flag(c, SphereCells.F_SITE):
			return false
		if clean and cells.is_dirty(c):
			return false
		if absf((ground(p) - mid).dot(up)) > maxf(0.35, r_m * 0.16):
			return false
	return land == null or not bool(land.call("line_near", mid.normalized(), r_m + 3.0))


## Something to press E at. words: what E does ("lift the lid"), or a Callable that says it.
func usable(node: Node3D, reach: float, words: Variant, on_use: Callable, enabled: Callable = Callable()) -> void:
	var use: Interactables = world.get("interactables") as Interactables
	var says: Variant = (func() -> String: return "E   %s" % str((words as Callable).call())) if words is Callable else "E   %s" % str(words)
	use.mark_build(use.register(node, reach, says, on_use, enabled), true)


func unusable(node: Node3D) -> void:
	(world.get("interactables") as Interactables).unregister(node)


## A line on the message bar. kind: "story" for a find or a moment, "hint" for something small.
func say(text: String, kind: String = "story") -> void:
	EventBus.toast.emit(text, kind)


## A recorded sound of ours ("ri_..."), or the older one while the file is not there yet ("" = silence).
func sound(ours: String, old: String = "", pitch: float = 1.0, db: float = -8.0) -> void:
	if Audio.has_sound(ours):
		Audio.play(ours, pitch, db)
	elif old != "":
		Audio.play(old, pitch, db)
