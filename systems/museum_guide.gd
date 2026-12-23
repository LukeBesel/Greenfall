class_name MuseumGuide
extends Node
## Points the player to the Museum (systems/museum.gd) once Verdance's ending is over. In the first
## quiet moment at Landing Yard WREN says once that there is room for it. After that the goal card
## offers it, but only at the yard, only while Lumi can pay for it and still pay for the drive that
## flies on, and only for CARD_S altogether: the hall is optional, so the card lets go by itself.
## The Museum stays in the workbench's Build list either way.
## Tool runs (--walk-*, --autoplay) are left alone unless they pass --museum-guide.

const CHECK_S := 1.0
const CALM_S := 6.0
const CARD_S := 600.0
const CARD_POS := 50000        ## the card's place on the timeline (Objectives.position)
const TOLD := "museum_told"
const SHOWN := "museum_card_s"

# l10n:begin
const LINES: Array[String] = ["There is room for a museum by the pad, Lumi.", "Somewhere for all the things you kept."]
const CARD := "Build the Museum"
const WHY := "A place by the pad for everything Lumi found."
# l10n:end

static var offer := false      ## the goal card shows the Museum now

var world: Node
var _t := 0.0
var _calm := 0.0


static func attach(w: Node) -> void:
	offer = false
	if w == null or w.get_node_or_null("MuseumGuide") != null or (EndingWatch.for_tools() and not DevHooks.has("museum-guide")):
		return
	var n := MuseumGuide.new()
	n.name = "MuseumGuide"
	n.world = w
	w.add_child(n)
	if DevHooks.has("walk-museum"):
		w.add_child((load("res://tools/walk_museum.gd") as GDScript).new())


func _exit_tree() -> void:
	offer = false


func _process(delta: float) -> void:
	_t += delta
	if _t < CHECK_S:
		return
	var dt: float = _t
	_t = 0.0
	tick(dt)


## The ending and all that follows it are done, and the Museum is not there yet.
static func due() -> bool:
	return not Museum.built() and Museum.after_ending() and VerdanceEnding.step() in ["", VerdanceEnding.STEPS[-1]]


## The Museum's price on top of the rocket drive Lumi still needs.
static func affordable() -> bool:
	var bill: Dictionary = Museum.cost().duplicate()
	if Homeward.drive() < 5:
		var drive: Dictionary = Homeward.next_drive().get("cost", {})
		for id: String in drive:
			bill[id] = float(bill.get(id, 0.0)) + float(drive[id])
	return GameState.can_afford_all(bill)


## One look, `dt` seconds after the last. Returns what it did ("", "told" or "card").
func tick(dt: float) -> String:
	offer = false
	if not due() or not VerdanceEnding.in_yard(world):
		_calm = 0.0
		return ""
	if not GameState.flags.get(TOLD, false):
		_calm = _calm + dt if quiet() else 0.0
		if _calm < CALM_S:
			return ""
		GameState.flags[TOLD] = true
		var said: Array[String] = []
		for l: String in LINES:
			said.append(tr(l))
		StoryArc.speak(world, said)
		return "told"
	var shown: float = float(GameState.flags.get(SHOWN, 0.0))
	if shown >= CARD_S or not affordable():
		return ""
	GameState.flags[SHOWN] = shown + dt
	offer = true
	return "card"


## Nothing else is on screen, being said or about to be.
func quiet() -> bool:
	var d: HomewardDirector = HomewardDirector.of(world)
	return d != null and d._calm()


## The step the goal card shows while the Museum is on offer (story/objectives.gd).
static func step() -> Dictionary:
	return {"id": "museum", "type": "ending", "_ending": true, "_museum": true, "_yard_price": Museum.cost(),
		"text": TranslationServer.translate(CARD), "desc": TranslationServer.translate(WHY)}
