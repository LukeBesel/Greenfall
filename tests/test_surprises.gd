extends GutTest
## One small surprise at a time (systems/marks/surprises.gd): each kind the game has is seen while it is on, a mark
## of the "Clean N%" steps waits for it, and the others wait for a mark.

const RimeFun := preload("res://planet/planets/rime/fun/fun.gd")
const RimePiece := preload("res://planet/planets/rime/fun/piece.gd")
const Beetles := preload("res://planet/sites/scrap_beetles.gd")

class Town extends Node3D:
	var patch: Patch
	var field := HexField.new()
	var events: WorldEvents
	var orbit: SliceOrbit
	var fauna: Fauna
	var launching: bool = false

## A new kind, as one joins.
class Own extends Node:
	var going: bool = false
	func _init() -> void:
		add_to_group(Surprises.GROUP)
	func surprise_on() -> bool:
		return going

class Marks extends CleanMarks:
	var part: float = 0.0
	func share() -> float:
		return part

var _saved: Dictionary
var _keep: Array


func before_each() -> void:
	_saved = GameState.to_dict()
	_keep = [Loader.active, Settings.companion_chats, Settings.subtitles_enabled, Bellford.inst, WorldParcels.here]
	GameState.new_game()
	Loader.active = false
	Settings.companion_chats = true
	Settings.subtitles_enabled = true
	Bellford.inst = null
	WorldParcels.here = null


func after_each() -> void:
	Loader.active = _keep[0]
	Settings.companion_chats = _keep[1]
	Settings.subtitles_enabled = _keep[2]
	Bellford.inst = _keep[3]
	WorldParcels.here = _keep[4]
	GameState.from_dict(_saved)


## A world with Lumi standing in it, the message bar idle.
func _town() -> Town:
	var t := Town.new()
	add_child_autofree(t)
	var lumi := Patch.new()
	lumi.world = t
	lumi.process_mode = Node.PROCESS_MODE_DISABLED
	t.patch = lumi
	t.add_child(lumi)
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	return t


func _own(t: Town) -> Own:
	var own := Own.new()
	t.add_child(own)
	return own


func _banter(t: Town) -> Banter:
	var b := Banter.attach(t)
	b.set_process(false)
	return b


func _named(n: Node, called: String, under: Node) -> Node:
	n.name = called
	under.add_child(n)
	return n


func test_one_that_joined_is_seen_while_it_is_on() -> void:
	var t := _town()
	var own := _own(t)
	assert_eq(Surprises.on(t), "")
	own.going = true
	assert_eq(Surprises.on(t), "surprise")
	assert_true(Surprises.holds(t))
	assert_false(Surprises.holds(t, own), "it does not wait for itself")
	own.queue_free()
	assert_eq(Surprises.on(t), "", "gone in the middle of it")
	assert_eq(Surprises.on(null), "")
	assert_false(Surprises.holds(null))


## The kinds from before the group. The world is not in the tree: nothing of them starts up.
func test_every_older_kind_is_seen_while_it_is_on() -> void:
	var t: Town = autofree(Town.new())
	assert_eq(Surprises.on(t), "")

	t.events = autofree(WorldEvents.new())
	assert_eq(Surprises.on(t), "")
	t.events.active = {"id": "rain_shower"}
	assert_eq(Surprises.on(t), "event")
	t.events.active = {}

	var odd := _named(OddFinds.new(), "OddFinds", t) as OddFinds
	assert_eq(Surprises.on(t), "")
	odd.held = autofree(OddFinds.Held.new())
	assert_eq(Surprises.on(t), "odd find")
	odd.held = null

	Bellford.inst = autofree(Bellford.new())
	assert_eq(Surprises.on(t), "")
	var wakes := _named(StreetWakes.new(), "StreetWakes", Bellford.inst) as StreetWakes
	var pigeons: StreetScene = autofree(StreetScene.new())
	wakes.scenes["pigeons"] = pigeons
	assert_eq(Surprises.on(t), "", "what a scene leaves behind is no surprise")
	pigeons.playing = true
	assert_eq(Surprises.on(t), "street")
	Bellford.inst = null

	var parcels: WorldParcels = autofree(WorldParcels.new())
	var work: ParcelWork = autofree(ParcelWork.new())
	parcels._works["x"] = work
	parcels.world = t
	WorldParcels.here = parcels
	assert_eq(Surprises.on(t), "")
	work.busy = true
	assert_eq(Surprises.on(t), "parcel")
	WorldParcels.here = null

	var races := _named(Races.new(), "Races", t) as Races
	assert_eq(Surprises.on(t), "", "a board at a start line is no race")
	races.run = {"id": "x"}
	assert_eq(Surprises.on(t), "race")
	races.run = {}

	var frame := _named(HubFrame.new(), "HubFrame", t) as HubFrame
	var party := _named(TownEvenings.new(), "TownEvenings", frame) as TownEvenings
	assert_eq(Surprises.on(t), "")
	party.dance_t = 0.0
	assert_eq(Surprises.on(t), "party")
	party.dance_t = -1.0

	t.orbit = autofree(SliceOrbit.new())
	var ducks := _named(DuckConvoy.new(), "DuckConvoy", t.orbit) as DuckConvoy
	assert_eq(Surprises.on(t), "")
	ducks.parade = {"k": 1}
	assert_eq(Surprises.on(t), "ducks")
	ducks.parade = {}

	t.orbit.sites = autofree(OrbitSites.new())
	t.orbit.sites.purpose = autofree(HubPurpose.new())
	assert_eq(Surprises.on(t), "")
	t.orbit.sites.purpose._title = autofree(Control.new())
	assert_eq(Surprises.on(t), "waking")
	t.orbit.sites.purpose._title = null
	var beetle: Node = _named(Beetles.new(), "ScrapBeetles", t.orbit.sites)
	beetle.set("cell", 4)
	assert_eq(Surprises.on(t), "", "one at rest is part of the ground")
	beetle.set("mood", Beetles.Mood.HUNT)
	assert_eq(Surprises.on(t), "beetle")
	beetle.set("cell", -1)
	assert_eq(Surprises.on(t), "")


func test_the_first_animal_of_its_kind_near_lumi() -> void:
	var t: Town = autofree(Town.new())
	t.fauna = autofree(Fauna.new())
	var a := Fauna.Animal.new()
	a.pos = Vector3(12.0, 0.0, 5.0)
	t.fauna.animals.append(a)
	assert_eq(Surprises.on(t), "")
	var walk := FaunaArrival.Walk.new()
	a.set_meta("arrive", walk)
	assert_eq(Surprises.on(t), "", "one more of a kind he knows")
	walk.first = true
	assert_eq(Surprises.on(t), "animal")
	a.pos.x = Surprises.ANIMAL_M + 1.0
	assert_eq(Surprises.on(t), "", "too far to see")


func test_rimes_passing_things_wait_too() -> void:
	var t := _town()
	var fun: Node3D = RimeFun.new()
	fun.set_process(false)
	t.add_child(fun)
	assert_eq(Surprises.on(t), "")
	fun.set("passing", "geysers")
	assert_eq(Surprises.on(t), "planet")
	fun.set("passing", "")
	var piece: Node3D = autofree(RimePiece.new())
	piece.set("world", t)
	fun.get("pieces")["geysers"] = piece
	var own := _own(t)
	assert_false(bool(fun.call("_other_event")))
	own.going = true
	assert_true(bool(fun.call("_other_event")), "none begins during a mark's moment")
	fun.get("pieces").clear()


func test_small_talk_waits_and_its_own_line_goes_through() -> void:
	var t := _town()
	var b := _banter(t)
	var own := _own(t)
	assert_true(b.hands_free(), "play is free")
	var away := InputGuard.away
	InputGuard.away = true
	assert_false(b.hands_free(), "no optional moment behind another window")
	assert_false(b.line_of(own, {"id": "mark_x", "beats": [{"lumi": "Hm."}]}))
	InputGuard.away = away
	assert_true(b.scene_free())
	own.going = true
	assert_false(b.hands_free(), "an odd find waits")
	assert_false(b.scene_free(), "the street waits")
	assert_false(b.play_free(), "small talk waits")
	var before: Dictionary = Banter.st().duplicate(true)
	assert_false(b.line_of(_own(t), {"id": "x", "beats": [{"lumi": "Hm."}]}), "nor does another one get a word in")
	Subtitles.current._cur = {"text": "Goal complete", "prio": 1}
	assert_false(b.line_of(own, {"id": "mark_x", "beats": [{"lumi": "Hm."}]}), "the message bar goes first")
	Subtitles.current._cur = {}
	assert_true(b.line_of(own, {"id": "mark_x", "beats": [{"lumi": "Hm."}]}))
	b._play(0.1)
	assert_eq(str(b.playing.get("id", "")), "mark_x", "it does not end itself")
	assert_false(b.scene_free(), "the street still waits")
	assert_false(b.line_of(own, {"id": "mark_y", "beats": [{"lumi": "Hm."}]}), "one line at a time")
	b._play(60.0)
	assert_eq(b.playing, {})
	assert_eq([Banter.st()["seen"], Banter.st()["heard"]], [before["seen"], before["heard"]], "it is no small talk: nothing is ticked off")
	assert_false(b.hands_free(), "and the rest goes on waiting")
	own.going = false
	assert_true(b.hands_free())


func test_the_worlds_events_wait() -> void:
	var t := _town()
	var own := _own(t)
	GameState.stats["hexes_cleaned"] = 10
	var ev := WorldEvents.new()
	ev.world = t
	t.events = ev
	t.add_child(ev)
	ev.set_process(false)
	WorldEvents.persist_state()["next_in"] = 5.0
	ev._process(1.0)
	assert_almost_eq(float(WorldEvents.persist_state()["next_in"]), 4.0, 0.001)
	own.going = true
	for i: int in 10:
		ev._process(1.0)
	assert_almost_eq(float(WorldEvents.persist_state()["next_in"]), 4.0, 0.001, "its clock stands still")
	assert_eq(ev.active, {})
	own.going = false
	ev._process(1.0)
	assert_almost_eq(float(WorldEvents.persist_state()["next_in"]), 3.0, 0.001)


func test_a_mark_waits_its_turn_and_holds_the_others() -> void:
	var t := _town()
	var b := _banter(t)
	var own := _own(t)
	var m := Marks.new()
	m.world = t
	t.add_child(m)
	m.setup("ochre", {"marks": [{"id": "words", "pct": 0.3, "lumi": "Hm."}]}, "res://tests/fixtures/marks/")
	m.set_process(false)
	for i: int in 90:
		m.tick(0.33)
	assert_true(m.quiet(), "a quiet time")
	t.patch.thermal.load_fraction = 0.5
	assert_false(m.quiet(), "he is hot or cold: nobody could say its line")
	t.patch.thermal.load_fraction = 0.0
	own.going = true
	assert_false(m.quiet())
	m.part = 0.3
	for i: int in 90:
		m.tick(0.33)
	assert_eq(m.playing_id, "")
	assert_true(m.reached("words"), "the step itself is done all the same")
	own.going = false
	m.tick(0.33)
	assert_eq(m.playing_id, "words")
	assert_eq(Surprises.on(t), "surprise")
	assert_false(b.scene_free())
	for i: int in 6:
		m.tick(0.33)
	assert_eq(str(b.playing.get("id", "")), "mark_words")
	assert_eq(m.playing_id, "words", "until its line has been read")
	b._play(60.0)
	m.tick(0.33)
	assert_eq(m.playing_id, "")
	assert_eq(Surprises.on(t), "")
	assert_true(b.scene_free())


## The card says "Goal complete" just when a mark begins: its line was cut off by that and never came again.
func test_a_marks_line_waits_for_the_message_bar() -> void:
	var t := _town()
	var b := _banter(t)
	var m := Marks.new()
	m.world = t
	t.add_child(m)
	m.setup("ochre", {"marks": [{"id": "words", "pct": 0.3, "lumi": "Hm."}]}, "res://tests/fixtures/marks/")
	m.set_process(false)
	for i: int in 90:
		m.tick(0.33)
	m.part = 0.3
	m.tick(0.33)
	assert_eq(m.playing_id, "words")
	Subtitles.current._cur = {"text": "Goal complete", "prio": 1}
	for i: int in 15:
		m.tick(0.33)
	assert_eq(b.playing, {})
	assert_eq(m.playing_id, "words", "its moment is not over without its line")
	Subtitles.current._cur = {}
	m.tick(0.33)
	assert_eq(str(b.playing.get("id", "")), "mark_words")
	b._play(0.1)
	assert_eq(str(b.playing.get("id", "")), "mark_words", "and it stays up")
	b._play(60.0)
	m.tick(0.33)
	assert_eq(m.playing_id, "")
