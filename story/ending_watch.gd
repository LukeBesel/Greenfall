class_name EndingWatch
extends Node
## [ending] Starts Verdance's onward ending (story/verdance_ending.gd) while the other planets are
## open. It is owed once Verdance's way onward has opened (15% clean) and WREN has said his exit
## lines (systems/homeward_director.gd). It waits for a quiet moment, on foot, and for Landing Yard,
## where the film can show the yard as it was: away from it WREN asks Lumi home once, and after
## AWAY_S more of play the film plays where Lumi stands, without the yard. A game closed after the
## film goes on with the numbers, the credits or the card on the next load.
## A save that flew to Ochre before this ending existed is past it and is marked done without a word. One
## that left in the seconds between 15% and the film (the drive can be bought there) gets it on the way back.
## Tool runs (--walk-*, --autoplay) are left alone unless they pass --ending-auto.

const CHECK_S: float = 0.5
const CALM_S: float = 3.0  ## the quiet that has to last before anything starts
const AWAY_S: float = 240.0
const CALLED := "verdance_end_called"
const WAITS := "verdance_end_waits"  ## Lumi flew on before the film could play

# l10n:begin
const COME_HOME := "Come by Landing Yard when you can, Lumi. I want to show you something."
# l10n:end

var world: Node
var _t: float = 0.0
var _calm: float = 0.0
var _away: float = 0.0


static func attach(w: Node) -> void:
	if w == null or w.get_node_or_null("EndingWatch") != null or for_tools():
		return
	var n := EndingWatch.new()
	n.name = "EndingWatch"
	n.world = w
	w.add_child(n)


static func for_tools() -> bool:
	if DevHooks.has("ending-auto"):
		return false
	return DevHooks.args.keys().any(func(k: Variant) -> bool: return str(k).begins_with("walk-") or str(k) in ["autoplay", "verdance-ending", "ending-still"])


## What the save is owed now: "" nothing, "film", or "rest" (what comes after the film).
static func owed() -> String:
	if VerdanceEnding.owes_rest():
		return "rest"
	if VerdanceEnding.onward_done() or Homeward.ends_here() or Homeward.current_planet() != 0:
		return ""
	if VerdanceEnding.seen():  # a save from the one-planet release: it saw the Cradle come home, before STEP was kept
		return ""
	if not Homeward.beat_done(StoryArc.exit_beat(0)):
		return ""
	return "film"


## Verdance's ending has not been shown yet and this save is one that gets it.
static func unseen() -> bool:
	return VerdanceEnding.step() == "" and not VerdanceEnding.seen() and not Homeward.ends_here() and Homeward.leave_ready(0)


## The rocket leaves for another planet: Verdance's save remembers a film nobody has seen.
static func leaving() -> void:
	if Homeward.current_planet() == 0 and Homeward.world_of(1) < 0 and unseen():
		GameState.flags[WAITS] = true


## Already flown on: Verdance's ending would be old news.
static func stale() -> bool:
	return VerdanceEnding.step() == "" and Homeward.world_of(1) >= 0 and not GameState.flags.get(WAITS, false)


func _process(delta: float) -> void:
	_t += delta
	if _t < CHECK_S:
		return
	var dt: float = _t
	_t = 0.0
	tick(dt)


## One look, `dt` seconds after the last. Returns what it did ("", "call", "film" or "rest").
func tick(dt: float) -> String:
	var what: String = owed()
	if what == "":
		_calm = 0.0
		return ""
	if what == "film" and stale():
		GameState.flags[VerdanceEnding.STEP] = VerdanceEnding.STEPS[-1]
		return ""
	_calm = _calm + dt if quiet() else 0.0
	if _calm < CALM_S:
		return ""
	if what == "rest":
		return "rest" if VerdanceEnding.resume(world) != null else ""
	if not VerdanceEnding.in_yard(world):
		if not GameState.flags.get(CALLED, false):
			GameState.flags[CALLED] = true
			StoryArc.speak(world, [tr(COME_HOME)] as Array[String])
			return "call"
		_away += dt
		if _away < AWAY_S:
			return ""
	return "film" if VerdanceEnding.play(world) != null else ""


## Nothing else is on screen, being said or about to be.
func quiet() -> bool:
	var d: HomewardDirector = HomewardDirector.of(world)
	return d != null and d._calm()
