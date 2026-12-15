extends RefCounted
## F069. The one-time lessons Juno gives (music, scanning, the detector lamp, the Bot Bay offers, the
## current job) as a dependency graph derived from the game's own chooser, and a simulator that
## unlocks them in any order with interruptions. The chooser (GlimDirector.GuideVoice.next_cue /
## tick), the message bar (Subtitles), the radio (Wren) and the saved "said" list are the real ones.
## Only the card is a stand-in: an Objectives whose current step, target and sensors the model sets.

## What the world can unlock, in any order. Each maps to one input of the chooser.
const FACTS: Array[String] = ["juno", "cleanup", "lamp"]
## The card Lumi is on. The game shows one of these at a time (Objectives._first_crew_card, _bay_card,
## _price_for), so the model never mixes them.
const CARDS: Array[String] = ["plain", "scoopie", "driver", "bay", "short"]
const STEP_S := 0.36


class Card extends Objectives:
	var d := {}
	var target := {"to": "place", "pos": Vector3(9, 3, 7)}
	var price := {}
	var lamp := false

	func current() -> Dictionary:
		return d

	func value_of(_def: Dictionary) -> float:
		return 0.0

	func target_of(_def: Dictionary) -> float:
		return 1.0

	func step_target(_def: Dictionary) -> Dictionary:
		return target

	func _step_price() -> Dictionary:
		return price

	func situation_target() -> Array:
		return []

	func guide_off() -> bool:
		return false

	func part_lesson_ready() -> bool:
		return lamp

	func part_signal_available() -> bool:
		return lamp

	func metal_available() -> bool:
		return false

	func away_rocket() -> Variant:
		return null


class World extends Node3D:
	var objectives: Objectives
	var wren: Wren
	var patch: Patch
	var tutorial: Tutorial
	var hud: CanvasLayer
	var orbit: SliceOrbit
	var fleet: SphereFleet
	var launching := false
	var modal := false

	func near_bench() -> bool:
		return false

	func any_modal_open() -> bool:
		return modal


class Pilot extends Patch:
	func _ready() -> void:
		pass


var world: World
var card: Card
var director: GlimDirector
var bar: Subtitles
var spoken: Array[String] = []   # cue ids in the order Juno queued them
var spoken_at: Array[float] = []
var clock := 0.0
var facts := {}
var max_waiting := 0             # most lines waiting in the bar at once
var shown_s := {}                # cue id -> seconds its line was on the bar
var _text := {}                  # cue id -> its line
var min_gap := 1.0e9             # shortest time between two lessons with no Continue in between
var _last_continue := -1.0
var queued_behind := 0           # a lesson queued while another line was on the bar or waiting
var repeats := 0                 # a cue id queued a second time


## Build the stand-in world under `parent` (a test adds and frees it).
func setup(parent: Node) -> void:
	GameState.new_game()
	PlanetCfg.current = "verdance"
	Settings.subtitles_enabled = true
	world = World.new()
	parent.add_child(world)
	world.patch = Pilot.new()
	world.add_child(world.patch)
	card = Card.new()
	card.world = world
	card.revealed = true
	card.chain = [{"id": "hex3", "key": "f069"}]
	world.add_child(card)
	card.set_process(false)
	world.objectives = card
	world.wren = Wren.new()
	world.wren.world = world
	world.add_child(world.wren)
	world.wren.set_process(false)
	director = GlimDirector.new()
	director.name = "GlimDirector"
	director.world = world
	world.add_child(director)
	director.set_process(false)
	director.bot = GlimBot.new()
	world.add_child(director.bot)
	director.bot.set_process(false)
	bar = Subtitles.new()
	world.add_child(bar)
	bar.set_process(false)
	GameState.flags["signal_tower"] = 1
	GameState.flags["wren_briefed"] = true
	spoken.clear()
	spoken_at.clear()
	shown_s = {}
	_text = {}
	queued_behind = 0
	min_gap = 1.0e9
	_last_continue = -1.0
	facts = {}
	clock = 0.0
	max_waiting = 0
	repeats = 0
	_apply()


func set_fact(name: String, on: Variant = true) -> void:
	facts[name] = on
	_apply()


## Put the unlocked facts into the chooser's inputs.
func _apply() -> void:
	var d := {"id": "hex3", "key": "f069", "text": "Clean 3 hexes", "desc": "Clean three hexes."}
	if facts.get("juno", false):
		if not Glim.is_found():
			Glim.set_found()
			GameState.flags["glim_hello"] = true  # as the repair moment leaves it
	card.target = {"to": "hex" if facts.get("cleanup", false) else "place", "pos": Vector3(9, 3, 7)}
	card.lamp = facts.get("lamp", false)
	var kind := str(facts.get("card", "plain"))
	if kind == "scoopie":
		d["_scoopie_offer"] = true
		d["desc"] = "A second Scoopie would finish this block sooner."
	if kind == "driver":
		d["_haul_offer"] = true
		d["desc"] = "A Haul Bug could carry these bales."
	if kind == "bay":
		d["_bay_action"] = "robot"
		d["desc"] = "Open the Bot Bay and build a helper."
	card.price = {"cubes": 1.0e12} if kind == "short" else {}
	card.d = d


## The lesson the chooser would give now, by id ("" for none), without speaking it.
func pick() -> String:
	var cue := director.guide.next_cue(card)
	var id := str(cue.get("id", ""))
	var said: Dictionary = GameState.flags.get("glim_guide", {})
	if id == "" or said.has(id) or said.has(str(cue.get("topic", id))) or str(cue.get("text", "")).strip_edges() == "":
		return ""
	return id


## Mark a lesson heard, as GuideVoice.tick does when it queues the line.
func mark(id: String) -> void:
	var said: Dictionary = GameState.flags.get("glim_guide", {})
	said[id] = true
	if id == "signal":
		GameState.flags["signal_explained"] = true
	GameState.flags["glim_guide"] = said
	GameState.flags.erase("glim_hello")


func said_ids() -> Array:
	var out: Array = (GameState.flags.get("glim_guide", {}) as Dictionary).keys()
	out.sort()
	return out


## One frame of the game's guide loop and the bar.
func step(dt: float = STEP_S) -> void:
	clock += dt
	var before: Dictionary = (GameState.flags.get("glim_guide", {}) as Dictionary).duplicate()
	var busy := bar.is_busy() or not bar._queue.is_empty()
	var cue := director.guide.next_cue(card) if is_instance_valid(bar) else {}
	director._guide_tick(dt)
	var after: Dictionary = GameState.flags.get("glim_guide", {})
	for id: String in after:
		if not before.has(id):
			if spoken.has(id):
				repeats += 1
			if id != str(cue.get("id", "")):
				continue  # the topic key saved beside the id
			if not spoken_at.is_empty() and spoken_at[-1] > _last_continue:
				min_gap = minf(min_gap, clock - spoken_at[-1])
			spoken.append(id)
			spoken_at.append(clock)
			_text[id] = str(cue.get("text", ""))
			if busy:
				queued_behind += 1
	bar._process(dt)
	var on_bar := bar.current_text()
	for id: String in _text:
		if on_bar != "" and str(_text[id]).begins_with(on_bar.substr(0, 12)):
			shown_s[id] = float(shown_s.get(id, 0.0)) + dt
	max_waiting = maxi(max_waiting, bar._queue.size())


func run(seconds: float) -> void:
	var n := int(ceil(seconds / STEP_S))
	for i: int in n:
		step()


## Save, quit, Continue: flags through JSON text, a new chooser, an empty bar and radio.
func do_continue() -> void:
	var found := Glim.is_found()
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	Glim.set_found(found)
	director.guide = GlimDirector.GuideVoice.new()
	bar.clear()
	world.wren._queue.clear()
	_last_continue = clock
	_apply()


## WREN takes the bar for a line (the radio goes first).
func radio(text: String = "Lumi, come in.") -> void:
	bar.queue_line(text, "wren")


# --- The graph ---------------------------------------------------------------------------------

## Explore every set of unlocked facts and every set of lessons already heard that the chooser can
## reach, and record which lesson it picks. Returns:
## {states, lessons: [ids], before: {a: {b: true}} (a was picked while b was also still owed),
##  needs: {a: {b: true}} (a was never picked before b was heard), needs_fact: {a: [facts in every pick]}}
func derive_graph() -> Dictionary:
	var lessons := {}
	var owed_with := {}    # a -> set of lessons that were still to come when a was picked
	var heard_at := {}     # a -> array of heard-sets at its picks
	var facts_at := {}     # a -> array of fact-sets at its picks
	var states := 0
	for mask: int in (1 << FACTS.size()) * CARDS.size():
		var on := {}
		for i: int in FACTS.size():
			if mask & (1 << i):
				on[FACTS[i]] = true
		var kind: String = CARDS[mask >> FACTS.size()]
		if kind != "plain":
			on["card:" + kind] = true
		# Drain this world: pick, mark heard, pick again, until Juno has nothing to add.
		_reset_flags()
		facts = {"card": kind}
		for f: String in FACTS:
			facts[f] = on.has(f)
		_apply()
		var order: Array[String] = []
		for n: int in 16:
			var id := pick()
			states += 1
			if id == "":
				break
			lessons[id] = true
			heard_at[id] = (heard_at.get(id, []) as Array) + [order.duplicate()]
			facts_at[id] = (facts_at.get(id, []) as Array) + [on.keys()]
			order.append(id)
			mark(id)
		for i: int in order.size():
			for j: int in range(i + 1, order.size()):
				if not owed_with.has(order[i]):
					owed_with[order[i]] = {}
				owed_with[order[i]][order[j]] = true
	var needs := {}
	var needs_fact := {}
	for a: String in lessons:
		var common: Variant = null
		for heard: Array in heard_at[a]:
			var s := {}
			for h: String in heard:
				s[h] = true
			if common == null:
				common = s
			else:
				for k: String in (common as Dictionary).keys():
					if not s.has(k):
						(common as Dictionary).erase(k)
		needs[a] = common if common != null else {}
		var fcommon: Variant = null
		for fs: Array in facts_at[a]:
			if fcommon == null:
				fcommon = fs.duplicate()
			else:
				fcommon = (fcommon as Array).filter(func(f: String) -> bool: return f in fs)
		needs_fact[a] = fcommon if fcommon != null else []
	var ids: Array = lessons.keys()
	ids.sort()
	return {"states": states, "lessons": ids, "before": owed_with, "needs": needs, "needs_fact": needs_fact}


func _reset_flags() -> void:
	GameState.flags.erase("glim_guide")
	GameState.flags.erase("glim_hello")
	GameState.flags.erase("signal_explained")
	GameState.stats.erase("glim_scans")
	Glim.set_found(false)
	director.guide = GlimDirector.GuideVoice.new()
	bar.clear()
