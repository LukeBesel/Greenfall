class_name MuseumGuide
extends Node
## Points the player to a planet's Museum (systems/museum.gd) once it is unlocked, and never before.
## After settling on a new planet, a short note says the last one can have a Museum now. Back at
## that planet's home base WREN says once, in a quiet moment, that there is room for it. After that the
## goal card offers it, but only at the base, only while Lumi can pay for it and still pay for the next
## drive (STAY_S longer, or it would change with every step over the yard's edge), and only for CARD_S
## altogether: the hall is optional, so the card lets go by itself. The last
## planet's Museum is offered there as soon as Lumi can pay for it.
## The Museum stays in the workbench's Build list either way.
## Tool runs (--walk-*, --autoplay) are left alone unless they pass --museum-guide.

const CHECK_S := 1.0
const CALM_S := 6.0
const NOTE_QUIET_S := 60.0
const CARD_S := 600.0
const STAY_S := 45.0          ## the card stays this long after its reason went (Lumi left the yard, or spent the money)
const CARD_POS := 50000        ## the card's place on the timeline (Objectives.position)
const TOLD := "museum_told"
const SHOWN := "museum_card_s"
const NOTED := "museum_noted"   ## this planet told Lumi about the Museum of the one before

# l10n:begin
const LINES: Array[String] = ["There is room for a museum by the pad, Lumi.", "Somewhere for all the things you kept."]
const CARD := "Build the Museum"
const WHY := "A place for everything Lumi found on this planet."
const LAST_LINES: Array[String] = ["There is room for all of it here, Lumi.", "All five worlds, under one roof."]
const LAST_WHY := "Room for everything Lumi found on all five planets."
const NOTE := "%s can have a museum of its own now, at its home base."
# l10n:end

static var offer := false      ## the goal card shows the Museum now

var world: Node
var _t := 0.0
var _calm := 0.0
var _note_calm := 0.0
var _stay := 0.0               ## how long the card may still stay without its reason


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


## Catch even a skipped landing or a message that ends between the one-second checks.
func _ready() -> void:
	if note_for().is_empty():
		return
	var sites := OrbitSites.of(world)
	if sites and sites.hop:
		sites.hop.hopped.connect(_interrupt_note.unbind(1))
	var bar := Subtitles.current
	if is_instance_valid(bar):
		bar.line_done.connect(_interrupt_note.unbind(1))
	EventBus.toast.connect(_notice)


func _notice(text: String, kind: String) -> void:
	if not GameState.flags.get(NOTED, false) and not Subtitles.cut(text, kind):
		_interrupt_note()


func _interrupt_note() -> void:
	if not GameState.flags.get(NOTED, false):
		_note_calm = 0.0
		_t = 0.0  # the part of this interval before the interruption doesn't count either


func _exit_tree() -> void:
	offer = false


func _process(delta: float) -> void:
	_t += delta
	if _t < CHECK_S:
		return
	var dt: float = _t
	_t = 0.0
	tick(dt)


## The Museum of this planet is unlocked and not there yet, and no ending is under way.
static func due() -> bool:
	return not Museum.built() and Museum.unlocked() and VerdanceEnding.step() in ["", VerdanceEnding.STEPS[-1]] \
		and (not Museum.whole() or affordable())


## The note stays due until this world saves NOTED. Continue starts a fresh quiet minute.
static func note_for() -> String:
	var k: int = Homeward.planet_index(Museum.here()) - 1
	if k < 0 or OnePlanet.on() or GameState.flags.get(NOTED, false):
		return ""
	if k == 0 and GameState.flags.get("museum_established", false):
		return ""  # an older save built Verdance's before
	return str(Homeward.planet_def(k)["id"])


## The Museum's price on top of the rocket drive Lumi still needs.
static func affordable() -> bool:
	var bill: Dictionary = Museum.cost().duplicate()
	var drive: Dictionary = Homeward.next_drive().get("cost", {})
	for id: String in drive:
		bill[id] = float(bill.get(id, 0.0)) + float(drive[id])
	return GameState.can_afford_all(bill)


## The later planets all start with three hexes, then the local signal tower.
## The director checks flights, films, screens and speech. The bar also knows
## about notices (including held ones), which don't count as speech.
func _note_quiet() -> bool:
	var ob := world.get("objectives") as Objectives if world else null
	if SignalTower.tier() < 1 or (ob and (not ob.revealed or ob.step < 2)):
		return false
	if not quiet() or Subtitles.chat_up or Subtitles.film_holds_toasts or Subtitles.race_holds:
		return false
	var talk := world.get_node_or_null("Banter") as Banter if world else null
	if (talk and not talk.playing.is_empty()) or CdFinds.reading_first_card(world):
		return false
	var bar := Subtitles.current
	return not is_instance_valid(bar) or bar.story_toast_ready()


## One look, `dt` seconds after the last. Returns what it did ("", "noted", "told" or "card").
func tick(dt: float) -> String:
	offer = _stay_on(dt)
	var before: String = note_for()
	if before != "":
		# This is news of another planet. Only the local offer needs the home yard.
		_note_calm = minf(NOTE_QUIET_S, _note_calm + dt) if _note_quiet() else 0.0
		if _note_calm < NOTE_QUIET_S:
			return ""
		_note_calm = 0.0
		GameState.flags[NOTED] = true
		EventBus.toast.emit(tr(NOTE) % Homeward.planet_name(Homeward.planet_index(before)), "story")
		return "noted"
	if not due() or not home():
		_calm = 0.0
		return ""
	if not GameState.flags.get(TOLD, false):
		_calm = _calm + dt if quiet() else 0.0
		if _calm < CALM_S:
			return ""
		GameState.flags[TOLD] = true
		var said: Array[String] = []
		for l: String in (LAST_LINES if Museum.whole() else LINES):
			said.append(tr(l))
		StoryArc.speak(world, said)
		return "told"
	var shown: float = float(GameState.flags.get(SHOWN, 0.0))
	if shown >= CARD_S or not affordable():
		return ""
	if not offer:
		GameState.flags[SHOWN] = shown + dt
	offer = true
	_stay = STAY_S
	return "card"


## The card of a moment ago stays, whatever it now lacks, until its time is up or the hall stands.
func _stay_on(dt: float) -> bool:
	if _stay <= 0.0:
		return false
	_stay -= dt
	var shown: float = float(GameState.flags.get(SHOWN, 0.0))
	if _stay <= 0.0 or shown >= CARD_S or Museum.built() or VerdanceEnding.step() not in ["", VerdanceEnding.STEPS[-1]]:
		_stay = 0.0
		return false
	GameState.flags[SHOWN] = shown + dt
	return true


func home() -> bool:
	return VerdanceEnding.in_yard(world)


## Nothing else is on screen, being said or about to be.
func quiet() -> bool:
	var d: HomewardDirector = HomewardDirector.of(world)
	return d != null and d._calm()


## The step the goal card shows while the Museum is on offer (story/objectives.gd).
static func step() -> Dictionary:
	return {"id": "museum", "type": "ending", "_ending": true, "_museum": true, "_yard_price": Museum.cost(),
		"text": TranslationServer.translate(CARD), "desc": TranslationServer.translate(LAST_WHY if Museum.whole() else WHY)}
