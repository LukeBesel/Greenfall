class_name EveningAct
extends RefCounted
## How one evening looks and what happens at it (story/town_evenings.gd says where, when and how often).
## As it stands here it is Verdance's: bunting that stays, a crate table with party food, a small dance.
## A planet with a manner of its own names a script in its file (data/planets/<id>/evenings.json "script")
## that extends this one and answers differently; what it leaves out stays as here. docs/EVENINGS.md
## Everything is in the evening's own frame: x across, z towards the pad, y = 0 on the ground.

const Dusk := preload("res://planet/planets/verdance/evenings.gd")

var _dusk: Dusk
var eve: TownEvenings  # the evening itself: party, trace, robots, planet, hub_index
var def: Dictionary    # its base's entry in the planet's file


static func of(evening: TownEvenings) -> EveningAct:
	var path: String = str(TownEvenings.cfg(evening.planet).get("script", ""))
	var act: EveningAct = (load(path) as GDScript).new() if path != "" else EveningAct.new()
	act.eve = evening
	act.def = evening.def
	return act


## The level ground it needs: the room it would like, then the least it can do with.
func rooms() -> Array[Rect2]:
	return [TownEvenings.ROOM, TownEvenings.ROOM_TIGHT]


## What stays for good. It has a child "Photo", hidden until the picture has been taken.
func trace(caption: String, colors: Array, robots: int) -> Node3D:
	return TownEveningProps.trace(caption, colors, robots)


## Whether Lumi stands where something solid of the trace would be put down (x, z).
func in_trace(at: Vector2) -> bool:
	return absf(at.y - TownEveningProps.BACK_Z) < 1.4 and absf(absf(at.x) - TownEveningProps.HALF_W) < 1.6


## What is only up while they wait. It has a child "Flash", where the camera goes off.
func party() -> Node3D:
	var n := TownEveningProps.party(def)
	if def.has("dusk") and eve.planet == "verdance":
		_dusk = Dusk.new()
		_dusk.build(str(def["dusk"]))
		n.add_child(_dusk)
	return n


## Where E is pressed.
func use_at() -> Vector3:
	return Vector3(0, 0.6, TownEveningProps.TABLE_Z)


## Where robot k of n stands and which way it looks: [Vector3, Vector3]. [] leaves it to "layout".
func place(_k: int, _n: int) -> Array:
	return []


## What a robot wears or holds. k counts from 1.
func dress(holder: Node3D, rv: RobotVisual, k: int) -> void:
	var kind: String = str(def.get("hats", ""))
	var hat := TownEveningProps.hat(kind, k, TownEvenings.cfg(eve.planet)["flags"], 0.44)
	if hat:
		hat.position = rv.back_point * Vector3(0, 0.95, 0) if kind == "lifebuoy" else TownEveningProps.crown(rv) - Vector3(0, 0.03, 0)
		if kind == "flower":
			hat.scale = Vector3.ONE * 1.6
		holder.add_child(hat)


## What plays while they dance, made on first use.
func tune() -> AudioStream:
	return StorySfx.music_box()


## E was pressed: it begins.
func begin() -> void:
	eve._petals()
	if is_instance_valid(_dusk):
		_dusk.show_at(0.0, Settings.reduced_motion)


## Every frame while Lumi is near, after the robots have been moved. t: seconds since E (-1: they wait, or it
## is over), dance: 0..1, how much they are dancing.
func step(_delta: float, _t: float, _dance: float) -> void:
	if is_instance_valid(_dusk):
		_dusk.show_at(_t, Settings.reduced_motion)
