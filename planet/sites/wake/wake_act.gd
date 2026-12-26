class_name WakeAct
extends Node3D
## One thing that happens when a base wakes (planet/sites/wake/wake_moment.gd plays them). An act is
## a file act_<name>.gd extending this. The node stands at the landmark's foot, y up, facing (-z) the
## rocket pad; everything it adds is its own child and goes with it.
##   begin()   once, when its time comes: build, first sound
##   step(dt)  each frame; `t` is the seconds since begin()
##   done()    true when it has ended; unless it is overridden, after seconds()
##             (opts "seconds"; override seconds() for another default, SECONDS can't be declared twice)
##   rest()    only with `const STAYS: bool = true`: stand as it does afterwards, no motion or sound.
##             Called instead of begin() when a woken base is loaded or flown back to
## Rays meet the base's walls and floors in all of them: the moment waits for that.
## A wait inside an act: `await StoryScene.frame(self)`, which ends with the act.
## No solid bodies, no light with shadows, nothing across a door or the pad. Calm: nothing flashes
## or shakes. Numbers an owner may want to change come from opt("name", default).

const SECONDS: float = 5.0

var moment: Node           # WakeMoment
var purpose: HubPurpose
var world: Node
var lumi: Node3D
var site: int = 0
var opts: Dictionary = {}
var foot := Vector3.ZERO   # the landmark's foot, its top, the local up (world)
var top := Vector3.ZERO
var up := Vector3.UP
var t: float = 0.0


func begin() -> void:
	pass


func step(_dt: float) -> void:
	pass


func rest() -> void:
	pass


func done() -> bool:
	return t >= seconds()


func seconds() -> float:
	return float(opt("seconds", get_script().get_script_constant_map().get("SECONDS", SECONDS)))


func stays() -> bool:
	return bool(get_script().get_script_constant_map().get("STAYS", false)) and not bool(opts.get("goes", false))


func opt(key: String, fallback: Variant) -> Variant:
	return opts.get(key, fallback)


## The landmark's height (m).
func tall() -> float:
	return maxf(4.0, (top - foot).dot(up))


func pad() -> Vector3:
	return purpose.sm.pad_xf(site).origin


## Upright at a place (world), facing (-z) another.
func facing(at: Vector3, toward: Vector3) -> Transform3D:
	var u: Vector3 = at.normalized()
	var ahead: Vector3 = (toward - at).slide(u)
	if ahead.length() < 0.1:
		ahead = -SphereGrid.frame(u).z
	return Transform3D(SphereMath.basis_from_up_fwd(u, ahead.normalized()), at)


## The land's surface below or above a world point; over the sea, the water's.
func ground(p: Vector3) -> Vector3:
	var field: SphereField = world.get("field") as SphereField
	if field == null or field.terrain == null:
		return p
	var u: Vector3 = p.normalized()
	var g: Vector3 = field.terrain.ground(u)
	if field.is_water(field.grid.cell_at_exact(u)):
		g -= u * SphereWater.BELOW_LAND
	return g


## A sound at a place, when the game has it. Returns whether it does.
func sound(name_: String, at: Vector3, pitch: float = 1.0, db: float = 0.0) -> bool:
	if not Audio.has_sound(name_):
		return false
	Audio.play_at(name_, at, pitch, db)
	return true


func is_night() -> bool:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	return sky != null and Glim.is_night(sky.time_of_day)
