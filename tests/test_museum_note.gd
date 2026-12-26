extends GutTest
## A landing on Anvil owes a note about Rime. Drive the guide, the director's
## quiet check and the real message bar with game time, without a minute's wait.

class Yard extends Node3D:
	var orbit: SliceOrbit
	var patch: Node3D
	var objectives: Objectives
	var music: Node
	var launching := false


var _state: Dictionary
var _profile: Dictionary
var _dev: Dictionary
var _kept: Array
var _yard: Yard
var _bar: Subtitles
var _guide: MuseumGuide
var _heard: Array[String] = []


func before_each() -> void:
	var saved := GameState.saved_unix
	_state = GameState.to_dict()
	_state["saved_unix"] = saved
	_profile = CradleMode.profile
	_dev = DevHooks.args
	_kept = [Subtitles.current, Subtitles.chat_up, SaidLately.lines, MuseumGuide.offer, GameState.flat_world]
	DevHooks.args = {"open-planets": true, "museum-planet": "anvil", "museum-guide": true}
	CradleMode.profile = CradleMode.default_profile()
	Subtitles.chat_up = false
	SaidLately.lines = []
	_heard.clear()
	GameState.new_game()
	GameState.flags["signal_tower"] = 1
	GameState.flags["objective_step"] = 2
	EventBus.toast.connect(_on_toast)
	_open()


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	_yard.free()
	DevHooks.args = _dev
	CradleMode.profile = _profile
	GameState.from_dict(_state)
	Subtitles.current = _kept[0]
	Subtitles.chat_up = _kept[1]
	SaidLately.lines = _kept[2]
	MuseumGuide.offer = _kept[3]
	GameState.flat_world = _kept[4]


func _open() -> void:
	_yard = Yard.new()
	add_child(_yard)
	_yard.patch = Node3D.new()
	_yard.add_child(_yard.patch)
	_yard.orbit = autofree(SliceOrbit.new())
	_yard.orbit.sites = autofree(OrbitSites.new())
	_yard.orbit.sites.hop = autofree(HubHop.new())
	_yard.orbit.sites.purpose = autofree(HubPurpose.new())
	_yard.orbit.sites.purpose.site = 0
	_yard.objectives = autofree(Objectives.new())
	_yard.objectives.revealed = true
	_yard.objectives.step = int(GameState.flags["objective_step"])
	var director := HomewardDirector.new()
	director.name = "HomewardDirector"
	director.world = _yard
	director.tbc = autofree(ToBeContinued.new())
	_yard.add_child(director)
	director.set_process(false)
	_bar = Subtitles.new()
	_yard.add_child(_bar)
	_bar.set_process(false)
	MuseumGuide.attach(_yard)
	_guide = _yard.get_node("MuseumGuide") as MuseumGuide
	_guide.set_process(false)


## Match the HUD's filter and keep a record of every story notice sent to the bar.
func _on_toast(text: String, kind: String) -> void:
	if Subtitles.cut(text, kind):
		return
	if kind == "story":
		_heard.append(text)
	Subtitles.post(text, kind)


func _continue_game() -> void:
	var data: String = JSON.stringify(GameState.to_dict())
	_yard.free()
	GameState.new_game()
	assert_false(GameState.flags.has(MuseumGuide.NOTED))
	GameState.from_dict(JSON.parse_string(data))
	_open()


func test_owed_at_landing_and_across_continue_then_heard_just_once() -> void:
	var hop := _yard.orbit.sites.hop
	hop.flying = true
	assert_eq(MuseumGuide.note_for(), "rime")
	assert_eq(_guide.tick(90.0), "")
	hop.flying = false
	hop.hopped.emit(0)
	assert_eq(_guide.tick(18.0), "", "the early note on Anvil")
	assert_eq(_guide.tick(41.0), "")
	assert_true(_heard.is_empty())
	_continue_game()
	assert_eq(MuseumGuide.note_for(), "rime")
	assert_eq(_guide.tick(59.0), "", "a fresh quiet minute on Continue")
	assert_eq(_guide.tick(1.0), "noted")
	var note: String = tr(MuseumGuide.NOTE) % Homeward.planet_name(Homeward.planet_index("rime"))
	assert_eq(_heard, [note] as Array[String])
	assert_true(_bar.is_busy("toast:story"))
	assert_true(GameState.flags[MuseumGuide.NOTED])
	_continue_game()
	assert_eq(MuseumGuide.note_for(), "")
	assert_eq(_guide.tick(120.0), "")
	assert_eq(_heard.size(), 1)


func test_the_landing_tasks_and_a_missing_local_tower_take_priority() -> void:
	for first: int in [0, 1]:
		_yard.objectives.step = first
		assert_eq(_guide.tick(120.0), "")
	_yard.objectives.step = 2
	GameState.flags["signal_tower"] = 0
	CradleMode.profile["wren_relay"] = 3
	assert_eq(_guide.tick(120.0), "", "a relay is not a local tower")
	GameState.flags["signal_tower"] = 1
	_yard.orbit.sites.purpose.site = 1
	assert_eq(_guide.tick(59.0), "")
	_yard.orbit.sites.hop.hopped.emit(1)
	assert_eq(_guide.tick(59.0), "", "a skipped landing also starts the minute again")
	assert_eq(_guide.tick(1.0), "noted", "the note reaches Lumi out at work")
	assert_false(MuseumGuide.offer, "the local offer still belongs at home")


func test_film_speech_chat_and_a_visible_notice_each_restart_the_minute() -> void:
	assert_eq(_guide.tick(59.0), "")
	var film := Node.new()
	_yard.add_child(film)
	film.add_to_group(StoryScene.FILMS)
	assert_eq(_guide.tick(2.0), "")
	film.free()
	assert_eq(_guide.tick(59.0), "")
	_bar.show_line("Lumi.")
	assert_eq(_guide.tick(2.0), "")
	_bar.clear()
	assert_eq(_guide.tick(59.0), "")
	Subtitles.chat_up = true
	assert_eq(_guide.tick(2.0), "")
	Subtitles.chat_up = false
	assert_eq(_guide.tick(59.0), "")
	_bar.queue_toast("A notice.", "info")
	assert_true(_bar.is_busy("toast:info"))
	assert_false(_bar.is_busy(), "a toast is not speech")
	assert_eq(_guide.tick(2.0), "")
	_bar.clear()
	assert_eq(_guide.tick(59.0), "")
	EventBus.toast.emit("An unseen reward.", "reward")
	assert_eq(_guide.tick(1.0), "noted", "cut rewards do not starve the note")
	assert_eq(_heard.size(), 1)


func test_a_notice_that_finishes_between_checks_erases_the_partial_second() -> void:
	_guide._process(59.0)
	_guide._process(0.75)
	_bar.queue_toast("A goal.", "goal")
	for i: int in 200:
		if _bar.story_toast_ready():
			break
		_bar._process(0.25)
	assert_true(_bar.story_toast_ready())
	assert_false(_bar.shown_log.is_empty())
	_guide._process(59.5)
	assert_true(_heard.is_empty())
	_guide._process(1.0)
	assert_eq(_heard.size(), 1)
