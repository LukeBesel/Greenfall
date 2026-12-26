extends Node3D
## The work of Anvil's three played chapters on the card (route.json steps with "trail"): "night" is
## Night shift (night_shift.gd), "rail" is Engine Nine (engine_nine.gd), "cast" is the home light
## (home_light.gd). The game knows one node that answers for such steps (story/planet_steps.gd, group
## "planet_trail"); this one hands each step on to its chapter. All of them use the one seat
## (machine_seat.gd).
##
## A chapter is a Node3D with setup(trail) and, for the card and the test player, trail_site(def),
## trail_target(def), trail_press(def) as in planet_steps.gd, and trail_play(def, delta) -> bool:
## the test player lets it work the machine; true while Lumi is at the controls.

const Seat := preload("res://planet/planets/anvil/machine_seat.gd")
const CHAPTERS: Dictionary = {
	"rail": "res://planet/planets/anvil/engine_nine.gd",
	"night": "res://planet/planets/anvil/night_shift.gd",
	"cast": "res://planet/planets/anvil/home_light.gd",
}

var ctx: Dictionary = {}         # what the outskirts hook got: grid, terrain, cells, hubs, keep_out, ..
var land: Node3D                 # AnvilOutskirtsField, null on a map without ways
var world: Node
var seat: Seat
var chapters: Dictionary = {}    # trail -> its node
var _wait: float = 0.0


func _init() -> void:
	name = "FoundryTrail"
	add_to_group("planet_trail")


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or world != null:
		return
	_wait = 0.3
	var w: Node = get_parent()
	if w.get("objectives") == null or w.get("interactables") == null or OrbitSites.of(w) == null or OrbitSites.of(w).purpose == null:
		return
	world = w
	seat = Seat.new()
	seat.world = world
	add_child(seat)
	for trail: String in CHAPTERS:
		if ResourceLoader.exists(str(CHAPTERS[trail])):
			var node: Node3D = (load(str(CHAPTERS[trail])) as GDScript).new()
			chapters[trail] = node
			add_child(node)
			node.call("setup", self)


## The card's step now, if it is one of this trail's ({} otherwise).
func step_of(trail: String) -> Dictionary:
	var card: Objectives = world.get("objectives") as Objectives
	if card == null or card.step < 0 or card.step >= card.chain.size():
		return {}
	var def: Dictionary = card.chain[card.step]
	return def if str(def.get("trail")) == trail else {}


## Steps on the card before the one with this id: 0 when it is asked for now, below when it is done.
func steps_until(id: String) -> int:
	var card: Objectives = world.get("objectives") as Objectives
	for i: int in card.chain.size():
		if str(card.chain[i].get("id")) == id:
			return i - card.step
	return 1 << 20


func hub_pos(site: int) -> Vector3:
	var terrain: SphereTerrain = ctx["terrain"]
	return terrain.ground((ctx["hubs"] as Array)[site])


## The base to fly to (-1: none) when Lumi is further than `near` metres from `pos`: `site`, if the
## rocket goes there and he isn't at it already.
func flight(site: int, pos: Vector3, near: float = 700.0) -> int:
	var sites: OrbitSites = OrbitSites.of(world)
	var at: Vector3 = (world.get("patch") as Node3D).global_position
	if seat.taken() or sites == null or not sites.rocket_unlocked() or at.distance_to(pos) < near or at.distance_to(hub_pos(site)) < 320.0:
		return -1
	return site


## Before a chapter's last film: `s` seconds, then as long as a screen or another story picture is up. The pause menu
## and the map can be opened in those seconds, and the film ran out behind them, unseen. False: he is off with the
## rocket by now, there is nothing to show.
func stage_free(who: Node, s: float) -> bool:
	await StoryScene.wait(who, s, false)
	while StoryScene.screen_over(world) or StoryScene.juno_open(world) or StoryScene.busy(world):
		await StoryScene.frame(who)
	var sites: OrbitSites = OrbitSites.of(world)
	return not bool(world.get("launching")) and (sites == null or sites.hop == null or not sites.hop.flying)


func _of(def: Dictionary) -> Node:
	return chapters.get(str(def.get("trail")))


func trail_site(def: Dictionary) -> int:
	var c: Node = _of(def)
	return int(c.call("trail_site", def)) if c != null else -1


func trail_target(def: Dictionary) -> Variant:
	var c: Node = _of(def)
	if c == null:
		return null
	if trail_site(def) >= 0:
		var sites: OrbitSites = OrbitSites.of(world)
		if sites.rocket_spot.visible:
			return sites.rocket_spot.global_position
	return c.call("trail_target", def)


func trail_hex(_def: Dictionary) -> int:
	return -1


func trail_press(def: Dictionary) -> bool:
	var c: Node = _of(def)
	return c != null and bool(c.call("trail_press", def))


func trail_play(def: Dictionary, delta: float) -> bool:
	var c: Node = _of(def)
	if c == null:
		return false
	seat.bot = true
	return bool(c.call("trail_play", def, delta))
