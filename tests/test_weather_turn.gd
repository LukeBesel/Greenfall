extends GutTest
## Exercise the weather reader with the real quiet clock, camera and subtitle bar.
## The fixtures use a small table so a new line can change without changing a test.

class StillLumi extends Patch:
	func _ready() -> void:
		add_child(dance)


class StillJuno extends GlimBot:
	func _ready() -> void:
		pass


class RaceClock extends Races:
	func _ready() -> void:
		pass


class Yard extends Node3D:
	var patch: Patch


class Talk extends Banter:
	var pal: GlimBot

	func _juno() -> GlimBot:
		return pal


var _old: Array
var yard: Yard
var air: PlanetWeather
var bar: Subtitles
var talk: Talk


func before_each() -> void:
	_old = [GameState.flags, PlanetCfg.current, Banter.cfg(), Subtitles.current, Subtitles.chat_up,
		Subtitles.race_holds, Subtitles.film_holds_toasts, InputGuard.away, Settings.companion_chats,
		Settings.subtitles_enabled, SaidLately.lines]
	GameState.flags = {}
	PlanetCfg.current = "verdance"
	Banter._cfg = Banter.cfg().duplicate(true)
	Banter._cfg["weather"] = {
		"verdance": {"dust_wind": {"lumi": "Dust."}, "night_mist": {"juno": "Fog."}},
		"ochre": {"sand_drift": {"lumi": "Sand."}, "race_storm": {}}
	}
	Subtitles.chat_up = false
	Subtitles.race_holds = false
	Subtitles.film_holds_toasts = false
	InputGuard.away = false
	Settings.companion_chats = true
	Settings.subtitles_enabled = true
	SaidLately.lines = []
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	add_child_autofree(view)
	var camera := Camera3D.new()
	camera.position.z = 5.0
	view.add_child(camera)
	camera.make_current()
	yard = Yard.new()
	view.add_child(yard)
	yard.patch = StillLumi.new()
	yard.patch.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(yard.patch)
	air = PlanetWeather.new()
	air.name = "PlanetWeather"
	yard.add_child(air)
	air.set_process(false)
	_spell("verdance", "dust_wind")
	bar = Subtitles.new()
	yard.add_child(bar)
	bar.set_process(false)
	talk = Talk.new()
	talk.world = yard
	yard.add_child(talk)
	talk.set_process(false)
	talk._wait = Banter.TICK_S


func after_each() -> void:
	if is_instance_valid(talk):
		talk.stop()
	GameState.flags = _old[0]
	PlanetCfg.current = _old[1]
	Banter._cfg = _old[2]
	Subtitles.current = _old[3]
	Subtitles.chat_up = _old[4]
	Subtitles.race_holds = _old[5]
	Subtitles.film_holds_toasts = _old[6]
	InputGuard.away = _old[7]
	Settings.companion_chats = _old[8]
	Settings.subtitles_enabled = _old[9]
	SaidLately.lines = _old[10]


func _spell(planet: String, id: String) -> void:
	PlanetCfg.current = planet
	air.planet = planet
	air.spell = id
	air.strength = 1.0
	air.left = 80.0


func _quiet() -> void:
	for i: int in ceili(float(Banter.cfg()["quiet_s"]) / Banter.TICK_S):
		talk._process(Banter.TICK_S)
		if not talk.playing.is_empty():
			return


func test_first_safe_thought_survives_a_save_mid_line_and_a_round_trip() -> void:
	var first := float(Banter.st()["next"])
	air.strength = 0.1
	_quiet()
	assert_true(talk.playing.is_empty(), "give the effect time to appear")
	air.strength = 0.75
	talk._process(Banter.TICK_S)
	assert_eq(talk.bubble.text(), tr("Dust."))
	talk._play(Banter.HEARD_S)
	var carry: Dictionary = JSON.parse_string(JSON.stringify(CradleMode._carry_flags()))
	talk.stop()
	assert_eq(Banter.st()["heard"], 0, "still waiting for the first regular chat")
	assert_eq(float(Banter.st()["next"]), first)
	assert_eq(Banter.st()["seen"], [])
	GameState.flags = {}
	Banter.keep(carry)
	_quiet()
	assert_true(talk.playing.is_empty(), "saved during the thought")
	_spell("ochre", "sand_drift")
	_quiet()
	assert_eq(talk.bubble.text(), tr("Sand."))
	talk._play(20.0)
	var onward := CradleMode._carry_flags()
	GameState.flags = carry
	Banter.keep(onward)
	_spell("verdance", "dust_wind")
	_quiet()
	assert_true(talk.playing.is_empty())
	assert_eq((Banter.st()["weather"] as Dictionary).size(), 2)
	assert_eq(SaidLately.lines.size(), 2)


func test_only_a_present_juno_can_comment_and_he_can_leave_before_it_counts() -> void:
	_spell("verdance", "night_mist")
	_quiet()
	assert_true(talk.playing.is_empty())
	talk.pal = StillJuno.new()
	talk.pal.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(talk.pal)
	Glim.st()["found"] = true
	talk.pal.hide()
	_quiet()
	assert_true(talk.playing.is_empty())
	talk.pal.show()
	_quiet()
	assert_eq(talk.bubble.text(), tr("Fog."))
	talk.pal.hide()
	talk._play(1.0)
	assert_true(talk.playing.is_empty())
	assert_false(Banter.st().has("weather"))
	talk.pal.show()
	_quiet()
	assert_eq(talk.bubble.text(), tr("Fog."))
	talk._play(20.0)
	_quiet()
	assert_true(talk.playing.is_empty())


func test_story_queue_cuts_a_thought_without_counting_a_flash() -> void:
	_quiet()
	assert_false(talk.playing.is_empty())
	talk._play(0.1)
	bar.queue_line("A call.", "wren")
	talk._play(1.0)
	assert_true(talk.playing.is_empty())
	assert_false(Subtitles.chat_up)
	assert_false(Banter.st().has("weather"))
	_quiet()
	assert_true(talk.playing.is_empty(), "no replay over WREN")


func test_film_race_and_results_leave_no_late_notice() -> void:
	var film := Node.new()
	yard.add_child(film)
	film.add_to_group(StoryScene.FILMS)
	_quiet()
	assert_true(talk.playing.is_empty())
	film.remove_from_group(StoryScene.FILMS)
	var race := RaceClock.new()
	race.name = "Races"
	race.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(race)
	race.run = {"id": "test"}
	_quiet()
	assert_true(talk.playing.is_empty())
	race.run = {}
	race._result_t = 1.0
	_quiet()
	assert_true(talk.playing.is_empty())
	race._result_t = 0.0
	air.left = 0.0
	_quiet()
	assert_true(talk.playing.is_empty(), "already fading when the result cleared")
	_spell("ochre", "race_storm")
	_quiet()
	assert_true(talk.playing.is_empty())
	assert_true(SaidLately.lines.is_empty())


func test_options_away_and_changing_skies_cannot_consume_the_line() -> void:
	Settings.companion_chats = false
	_quiet()
	assert_true(talk.playing.is_empty())
	Settings.companion_chats = true
	Settings.subtitles_enabled = false
	_quiet()
	assert_true(talk.playing.is_empty())
	Settings.subtitles_enabled = true
	_quiet()
	assert_eq(talk.bubble.text(), tr("Dust."))
	InputGuard.away = true
	talk._process(20.0)
	InputGuard.away = false
	air.spell = ""
	talk._process(1.0)
	assert_true(talk.playing.is_empty())
	assert_false(Banter.st().has("weather"))
	_spell("verdance", "dust_wind")
	_quiet()
	assert_eq(talk.bubble.text(), tr("Dust."))
	Subtitles.race_holds = true
	talk._play(1.0)
	assert_true(talk.playing.is_empty())
	assert_false(Banter.st().has("weather"))


func test_camera_must_see_the_anchor_of_the_thought() -> void:
	var cam := yard.get_viewport().get_camera_3d()
	cam.position = Vector3(0, 0.6, 0)
	cam.rotation.x = -PI * 0.5
	assert_false(cam.is_position_behind(yard.patch.global_position))
	_quiet()
	assert_true(talk.playing.is_empty(), "the head is behind the camera")
	cam.position.y = 3.0
	_quiet()
	assert_eq(talk.bubble.text(), tr("Dust."))
