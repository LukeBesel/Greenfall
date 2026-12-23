class_name OchreFun
extends Node3D
## Ochre's small surprises (docs/planets/OCHRE.md "Small surprises"): things that happen, turn up or
## answer while Lumi works. None is needed for the story or 100%, none has a clock the player can lose
## to, none gives a robot, a base or land. Each is an OchreFunPart in its own script, listed in ALL.
##
## They take turns: a part that wants the player's eyes asks take_turn() first, and only one has it at a
## time, never over a film, a screen, a flight, a line of WREN's or a world event.
## Saved: GameState.flags[STATE] = {id: {..}}, each part's own dictionary (Ochre's own save only).
## Dev: --ochre-fun=<id> (tools/ochre_fun_preview.gd), --no-ochre-fun, --fun-log.

const STATE: String = "ochre_fun"
const DIR: String = "res://planet/planets/ochre/fun/"
const ALL: Array[String] = ["finds", "events", "machines", "robots", "bases", "roads", "marks", "calls"]
const TICK_S: float = 0.3
## Between the end of one surprise and the start of the next (seconds of play).
const GAP_S: float = 80.0

var land: OchreHinter
var world: Node
var moments: OchreMoments
var parts: Dictionary = {}  # id -> OchreFunPart
var holder: String = ""     # whose turn it is
var clock: float = 0.0      # seconds of free play since the load

var _t: float = 0.0
var _turn_left: float = 0.0
var _next: float = 25.0     # nothing in the first moments after a load


func _init() -> void:
	name = "OchreFun"


func setup(p_land: OchreHinter, p_world: Node, p_moments: OchreMoments) -> void:
	land = p_land
	world = p_world
	moments = p_moments
	for id: String in ALL:
		var path: String = DIR + "ochre_fun_%s.gd" % id
		if ResourceLoader.exists(path):
			add_part(id, (load(path) as GDScript).new())


func add_part(id: String, part: OchreFunPart) -> void:
	part.name = "Fun" + id.capitalize()
	part.id = id
	part.fun = self
	part.all = moments
	parts[id] = part
	add_child(part)


func lumi() -> Patch:
	return world.get("patch") as Patch


func _process(delta: float) -> void:
	_t += delta
	if _t < TICK_S or land == null or not land.is_planned() or not is_instance_valid(land.focus) or not land.focus.is_inside_tree():
		return
	var dt: float = _t
	_t = 0.0
	if moments.sites() == null or moments.sites().sm == null:
		return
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


## Lumi is in the player's hands: no loading, screen, film, launch or flight.
func play_free() -> bool:
	if Loader.active or StoryScene.busy(world) or world.get("launching") == true or world.get("building") == true:
		return false
	if world.has_method("any_screen_open") and world.call("any_screen_open"):
		return false
	var s: OrbitSites = moments.sites()
	return s == null or s.hop == null or not s.hop.flying


## Nobody is talking and no world event runs: a surprise would be seen.
func quiet() -> bool:
	if not play_free():
		return false
	var events := world.get("events") as WorldEvents
	if events != null and not events.active.is_empty():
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


func end_turn(id: String) -> void:
	if holder != id:
		return
	holder = ""
	_next = clock + GAP_S


func has_turn(id: String) -> bool:
	return holder == id
