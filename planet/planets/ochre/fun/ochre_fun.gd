class_name OchreFun
extends Node3D
## Ochre's small surprises (docs/planets/OCHRE.md "Small surprises"): things that happen, turn up or
## answer while Lumi works. None is needed for the story or 100%, none has a clock the player can lose
## to, none pays, none gives a robot, a base or land. Each is an OchreFunPart in its own script, listed in ALL.
##
## One at a time: this node is in Surprises.GROUP (systems/marks/surprises.gd), so clean marks, odd finds, small
## talk and world events wait while a part has the turn, and a part gets it only when nothing else is on, no race
## runs and nobody talks. take_turn() is for what wants the player's eyes, take_small() for what moves beside him
## as he drives by.
## Nothing here runs each frame: a timer looks three times a second, and the parts sleep while Lumi is far off.
## Saved: GameState.flags[STATE] = {id: {..}}, each part's own dictionary (Ochre's own save only).
## Dev: --ochre-fun=<id> (tools/ochre_fun_preview.gd), --no-ochre-fun.

const STATE: String = "ochre_fun"
const DIR: String = "res://planet/planets/ochre/fun/"
const ALL: Array[String] = ["events", "machines", "roads"]
const TICK_S: float = 0.3
## Between the end of one surprise and the start of the next (seconds of play).
const GAP_S: float = 80.0
const SMALL_GAP_S: float = 12.0

var land: OchreHinter
var world: Node
var moments: OchreMoments
var parts: Dictionary = {}  # id -> OchreFunPart
var holder: String = ""     # whose turn it is
var clock: float = 0.0      # seconds of free play since the load

var _turn_left: float = 0.0
var _next: float = 25.0     # nothing in the first moments after a load


func _init() -> void:
	name = "OchreFun"
	add_to_group(Surprises.GROUP)


func setup(p_land: OchreHinter, p_world: Node, p_moments: OchreMoments) -> void:
	land = p_land
	world = p_world
	moments = p_moments
	for id: String in ALL:
		add_part(id, (load(DIR + "ochre_fun_%s.gd" % id) as GDScript).new())
	var timer := Timer.new()
	timer.wait_time = TICK_S
	timer.autostart = true
	timer.timeout.connect(func() -> void: look(maxf(TICK_S, get_process_delta_time())))
	add_child(timer)


func add_part(id: String, part: OchreFunPart) -> void:
	part.name = "Fun" + id.capitalize()
	part.id = id
	part.fun = self
	part.all = moments
	parts[id] = part
	add_child(part)


func lumi() -> Patch:
	return world.get("patch") as Patch


## Three times a second: `dt` seconds since the last time.
func look(dt: float) -> void:
	if land == null or not land.is_planned() or not is_instance_valid(land.focus) or not land.focus.is_inside_tree():
		return
	if moments.sites() == null or moments.sites().sm == null or not _others_planned():
		return
	yield_to_race()
	var free: bool = play_free()
	if free:
		clock += dt
		if holder != "":
			_turn_left -= dt
			if _turn_left <= 0.0:
				end_turn(holder)
	var pos: Vector3 = land.focus.global_position
	for id: String in parts:
		var p: OchreFunPart = parts[id]
		if not p.planned:
			p.planned = true
			p.plan()
		p.tick(dt, pos, free)


## The player has started a race: what is on is over at once.
func yield_to_race() -> void:
	if holder == "" or not Races.running(world):
		return
	if parts.has(holder):
		(parts[holder] as OchreFunPart).cut()
	end_turn(holder)


## The miners' signs and the side moments choose their ground first.
func _others_planned() -> bool:
	var signs: OchreSigns = world.get_node_or_null("OchreSigns") as OchreSigns
	return (signs == null or signs.planned) and moments.moments.values().all(func(m: OchreMoment) -> bool: return m.planned)


## One of ours is on (Surprises asks this).
func surprise_on() -> bool:
	return holder != ""


## Lumi is in the player's hands: no loading, screen, film, launch or flight.
func play_free() -> bool:
	if Loader.active or StoryScene.busy(world) or world.get("launching") == true or world.get("building") == true:
		return false
	if world.has_method("any_screen_open") and world.call("any_screen_open"):
		return false
	var s: OrbitSites = moments.sites()
	return s == null or s.hop == null or not s.hop.flying


## Nobody is talking, no other surprise and no race is on: one of ours would be seen.
func quiet() -> bool:
	if not play_free() or Surprises.on(world) != "":
		return false
	var bar := Subtitles.current
	return not is_instance_valid(bar) or not bar.needs_bar()


## A part asks for the player's eyes for at most `seconds`. True: it is yours until end_turn() or the time is up.
## `soon`: an answer to something the player just did; it only waits for the others to be over, not for the gap.
func take_turn(id: String, seconds: float, soon: bool = false) -> bool:
	if holder != "" or not quiet() or (not soon and clock < _next):
		return false
	holder = id
	_turn_left = seconds
	return true


## Something small moves beside the road as Lumi comes by. Somebody may be talking, but no other surprise is on.
func take_small(id: String, seconds: float) -> bool:
	if holder != "" or not play_free() or Surprises.on(world) != "":
		return false
	holder = id
	_turn_left = seconds
	return true


## The one whose turn it is needs this many seconds more.
func hold(id: String, seconds: float) -> void:
	if holder == id:
		_turn_left = maxf(_turn_left, seconds)


func end_turn(id: String, gap: float = GAP_S) -> void:
	if holder != id or id == "":
		return
	holder = ""
	_next = maxf(_next, clock + gap)


func has_turn(id: String) -> bool:
	return holder == id
