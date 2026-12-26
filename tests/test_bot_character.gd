extends GutTest
## Robot character (BotCharacter, BotCharacterBook): the same robot is the same one in every session,
## the data names only things that exist, habits play in pauses and never with a load, nothing is left
## behind, and the crew's own state is the same with or without them.

const PLANETS: Array[String] = ["verdance", "ochre", "rime", "tidewell", "anvil"]

static var _g: SphereGrid
static var _t: SphereTerrain

var _reduced: bool
var _quality: int
var _flags: Dictionary
var _old_bar: Subtitles
var _old_film: bool


func before_all() -> void:
	_g = SphereGrid.cached(5)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_reduced = Settings.reduced_motion
	_quality = Settings.quality
	_flags = GameState.flags
	_old_bar = Subtitles.current
	_old_film = Subtitles.film_holds_toasts
	GameState.flags = {}
	Settings.reduced_motion = false
	Settings.quality = 2
	BotCharacter._next_ms = 0


func after_each() -> void:
	Settings.reduced_motion = _reduced
	Settings.quality = _quality
	GameState.flags = _flags
	Subtitles.current = _old_bar
	Subtitles.film_holds_toasts = _old_film


func _crew() -> SphereCrew:
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	add_child_autofree(crew)
	crew.set_process(false)
	crew.setup(_g, SphereCells.new(_g.cell_count()), null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	crew.focus = lumi
	return crew


func _hire(crew: SphereCrew, type_id: String, robot_name: String, east_m: float = 3.0) -> Dictionary:
	var up: Vector3 = _g.centers[100]
	var d: Vector3 = SphereMath.advance(up, SphereMath.any_perpendicular(up), east_m / _g.radius_m)[0]
	var u: Dictionary = crew.spawn(type_id, 1, 100, 100, robot_name, "", d)
	(u["bot"] as SphereBot).set_process(false)
	_of(u).set_process(false)
	return u


func _of(u: Dictionary) -> BotCharacter:
	return (u["bot"] as SphereBot).get_node("Character") as BotCharacter


func _step(u: Dictionary, seconds: float, dt: float = 0.05) -> void:
	for i: int in int(seconds / dt):
		(u["bot"] as SphereBot).step(dt)
		_of(u)._process(dt)


func test_the_data_names_only_what_exists() -> void:
	for planet: String in PLANETS:
		var book: Dictionary = BotCharacterBook.of(planet)
		for id: String in book["acts"]:
			var src: Dictionary = book["acts"][id]
			assert_true(str(src.get("look", "")) in BotCharacterBook.LOOKS, "%s look" % id)
			for ch: String in src.get("ch", {}):
				assert_true(BotCharacterBook.CHANNEL.has(ch), "%s channel %s" % [id, ch])
				var row: Array = src["ch"][ch]
				var before: float = -1.0
				for k: Array in row:
					assert_gt(float(k[0]), before, "%s/%s keys in order" % [id, ch])
					before = float(k[0])
				assert_lte(before, float(src["s"]), "%s/%s ends in time" % [id, ch])
				assert_eq(fmod(float(row[-1][1]), 360.0) if not src.get("follow", false) else 0.0, 0.0, "%s/%s comes back to rest" % [id, ch])
			var at: float = 0.0
			for c: Array in src.get("cues", []):
				assert_true(str(c[1]) in BotCharacterBook.CUES, "%s cue %s" % [id, c[1]])
				assert_gte(float(c[0]), at, "%s cues in order" % id)
				at = float(c[0])
				match str(c[1]):
					"prop":
						assert_true((book["props"] as Dictionary).has(c[2]), "%s prop %s" % [id, c[2]])
					"face":
						assert_true(str(c[2]) in PlanetRobots.EXPRESSIONS, "%s face %s" % [id, c[2]])
					"sound":
						assert_true(Audio.has_sound(str(c[2])), "%s sound %s" % [id, c[2]])
		for type_id: String in Economy.robot_order:
			assert_true((book["models"] as Dictionary).has(type_id), "%s has habits" % type_id)
			for t: String in book["traits"]:
				for h: Dictionary in BotCharacterBook.habits_of(type_id, t, planet):
					assert_true((book["acts"] as Dictionary).has(h["act"]), "%s/%s act %s" % [planet, t, h["act"]])
					assert_true(str(h["when"]) in BotCharacterBook.WHEN, "%s/%s when %s" % [planet, t, h["when"]])
		for t: String in book["traits"]:
			assert_true((book["acts"] as Dictionary).has(BotCharacterBook.reply_of(t, planet)))
			assert_false(str(book["traits"][t]["text"]).contains("\u2014") or str(book["traits"][t]["text"]).contains("!"), t)
		for k: String in book["keepsakes"]:
			assert_gt(BotKeepsakes.mesh_of("keepsakes", k, planet).get_surface_count(), 0)
			for m: String in book["keepsakes"][k]["mounts"]:
				assert_true((book["mounts"] as Dictionary).has(m), "%s mount %s" % [k, m])


func test_the_same_robot_is_the_same_one_and_a_crew_is_mixed() -> void:
	var seen: Dictionary = {}
	var wearing: int = 0
	for i: int in 400:
		var n: String = "%s-%02d" % [Fleet.NAMES[i % Fleet.NAMES.size()], i]
		var t: String = BotCharacterBook.trait_of(n, "sand_sifter", "ochre")
		var k: String = BotCharacterBook.keepsake_of(n, "sand_sifter", "ochre")
		seen[t] = int(seen.get(t, 0)) + 1
		wearing += int(k != "")
		assert_ne(k, "flower", "no flowers in the desert")
	BotCharacterBook._picks.clear()
	BotCharacterBook._books.clear()
	assert_eq(BotCharacterBook.trait_of("Bolt-00", "sand_sifter", "ochre"), BotCharacterBook.trait_of("Bolt-00", "sand_sifter", "ochre"))
	assert_gt(seen.size(), 12, "every trait turns up")
	for t: String in seen:
		assert_lt(int(seen[t]), 400 / 5, "%s is not everybody" % t)
	assert_between(wearing / 400.0, 0.26, 0.42, "about one in three wears something")
	# A new trait takes robots only for itself: nobody else changes.
	var before: Dictionary = {}
	for i: int in 200:
		before[i] = BotCharacterBook.trait_of("Nib-%d" % i, "scoopie", "verdance")
	(BotCharacterBook.of("verdance")["traits"] as Dictionary)["newcomer"] = {"weight": 3, "habits": []}
	BotCharacterBook._picks.clear()
	for i: int in 200:
		var now: String = BotCharacterBook.trait_of("Nib-%d" % i, "scoopie", "verdance")
		assert_true(now == before[i] or now == "newcomer")
	BotCharacterBook._books.clear()
	BotCharacterBook._picks.clear()


func test_a_robot_keeps_its_character_through_save_and_load() -> void:
	var a := _crew()
	for i: int in 6:
		_hire(a, ["scoopie", "haulbug", "sand_sifter"][i % 3], "Pip-%d" % i, 3.0 + i)
	var was: Array = a.units.map(func(u: Dictionary) -> Array: return [u["name"], _of(u).trait_id, _of(u).keepsake])
	var saved: Dictionary = JSON.parse_string(JSON.stringify(a.to_dict()))
	assert_false(JSON.stringify(saved).contains("trait"), "nothing new in the save")
	var b := _crew()
	b.from_dict(saved)
	assert_eq(b.units.map(func(u: Dictionary) -> Array: return [u["name"], _of(u).trait_id, _of(u).keepsake]), was)


func _wear(u: Dictionary) -> Array:
	var body := (u["bot"] as SphereBot).visual as RobotVisual
	var marks: Array = []
	for paint: ShaderMaterial in body._paint_mats:
		marks.append(paint.get_shader_parameter("seed"))
	return marks


func test_paint_wear_belongs_to_the_worker_across_streaming_and_continue() -> void:
	var crew := _crew()
	var pip := _hire(crew, "scoopie", "Pip-1")
	var marks := _wear(pip)
	assert_false(marks.is_empty())
	crew._demote(pip)
	var other := _hire(crew, "scoopie", "Pip-1", 6.0)  # old rosters can repeat a name
	assert_ne(_wear(other), marks, "two workers of one model have their own scuffs")
	crew._promote(pip)
	assert_eq(_wear(pip), marks, "leaving and coming back preserves the finish")
	var restored := _crew()
	restored.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	assert_eq(_wear(restored.units[0]), marks)
	assert_eq(_wear(restored.units[1]), _wear(other))


func test_nothing_plays_with_a_load_at_the_bay_or_when_it_waits_for_rescue() -> void:
	var crew := _crew()
	var u := _hire(crew, "haulbug", "Tack-1")
	var c := _of(u)
	var bot: SphereBot = u["bot"]
	assert_eq(c.stage(bot), BotCharacter.PARKED)
	u["carry"] = [{"value": 1.0}]
	assert_eq(c.stage(bot), BotCharacter.OFF)
	u["carry"] = []
	for mode: String in ["hello", "to_depot", "to_baler", "to_bale", "refill", "to_refill", "passenger"]:
		u["mode"] = mode
		assert_eq(c.stage(bot), BotCharacter.OFF, mode)
		c._due.fill(0.0)
		c._look_round(0.5)
		assert_eq(c.playing(), "", mode)
	u["mode"] = "idle"
	crew.rescue = u
	assert_eq(c.stage(bot), BotCharacter.OFF)
	crew.rescue = {}
	crew.start_hiccup(u)  # the hiccups lift the body themselves (systems/events.gd)
	assert_eq(c.stage(bot), BotCharacter.OFF)
	crew.end_hiccup()
	assert_eq(c.stage(bot), BotCharacter.PARKED)
	u["idle"] = "lights"  # held to look at the northern lights (planet/planets/rime/fun/lights.gd)
	assert_eq(c.stage(bot), BotCharacter.OFF)


## The Bay draws a robot on its deck about 10 cm higher than the ground (systems/camp/bot_bay.gd).
func test_on_the_bays_deck_the_body_is_the_bays() -> void:
	var crew := _crew()
	var u := _hire(crew, "sand_sifter", "Tack-1")
	var c := _of(u)
	var bot: SphereBot = u["bot"]
	var deck := Transform3D(Basis.IDENTITY, Vector3(0, 0.097, 0))
	_step(u, 0.5)
	bot.visual.transform = deck
	assert_true(c.play("heap"), "the head may still look about")
	assert_true(_on_deck(u, deck), "standing there")
	assert_null(crew.get_node_or_null("CharacterProps"), "and no heap on the deck")
	# It rolls up there in the middle of one.
	bot.visual.transform = Transform3D(Basis.IDENTITY, Vector3(0, (bot.visual as RobotVisual)._floor_up, 0))
	assert_true(c.play("heap"))
	_step(u, 1.6)
	assert_gt(absf(bot.visual.rotation.y), 0.5, "it had turned to its heap")
	assert_true(_on_deck(u, deck), "rolling up there")
	var badge := bot.get_node("Badge") as Node3D
	assert_almost_eq(Vector2(badge.position.x, badge.position.z).length(), 0.0, 0.001, "its lamp is over it")
	assert_eq(BotCharacter.on_stage, 0)


## Plays on with the Bay setting the body each frame; false when the character moved it.
func _on_deck(u: Dictionary, deck: Transform3D) -> bool:
	var held: bool = true
	for i: int in 240:
		(u["bot"] as SphereBot).step(0.05)
		(u["bot"] as SphereBot).visual.transform = deck
		_of(u)._process(0.05)
		held = held and (u["bot"] as SphereBot).visual.transform.is_equal_approx(deck)
		if _of(u).playing() == "":
			return held
	return false


## In a crowd a robot is drawn as its one far mesh (robots/near_crew.gd): it starts nothing, and an act
## it was in ends without winding its head round.
func test_a_robot_drawn_as_its_far_mesh_plays_nothing() -> void:
	var crew := _crew()
	var u := _hire(crew, "scoopie", "Pip-1")
	var c := _of(u)
	var rv := (u["bot"] as SphereBot).visual as RobotVisual
	c.keepsake = "cap"
	_step(u, 0.5)
	rv.show_full_body(false)
	c._due.fill(0.0)
	c._look_round(0.5)
	assert_eq(c.playing(), "")
	rv.show_full_body(true)
	_step(u, 0.1)
	c._due.fill(0.0)
	c._look_round(0.5)
	assert_ne(c.playing(), "", "with its body back it does")
	c._leave_stage()
	assert_true(c.play("count"))
	_step(u, 0.8)
	rv.show_full_body(false)
	_step(u, 0.05)
	var most: float = absf(rv._head.rotation.y) + 0.001
	for i: int in 30:
		_step(u, 0.05)
		assert_lte(absf(rv._head.rotation.y), most)
	assert_eq(c.playing(), "", "and it is over")
	assert_true(is_instance_valid(c._worn))
	assert_almost_eq(rv._head.rotation.y, 0.0, 0.001, "its cap sits straight on the far mesh")


func test_a_design_from_the_locker_leaves_no_place_for_a_found_thing() -> void:
	var v := RobotVisual.new()
	add_child_autofree(v)
	v.build("scoopie", "restored")
	v.theme_id = "sprout"
	assert_null(BotKeepsakes.wear(v, "duck", "verdance"))
	v.theme_id = ""
	assert_not_null(BotKeepsakes.wear(v, "duck", "verdance"))


## A crew as older versions saved it: nothing about characters in it, one robot without a name, one of a
## kind this version does not know.
func test_a_save_from_before_loads_and_everybody_in_it_is_somebody() -> void:
	var up: Vector3 = _g.centers[100]
	var at: Array = [up.x, up.y, up.z]
	var crew := _crew()
	crew.from_dict({"v": 1, "robots": [
		{"name": "Nib-01", "type": "scoopie", "tier": 1, "hub": 100, "dir": at},
		{"type": "haulbug", "tier": 0, "hub": 100, "dir": at, "carry": []},
		{"name": "Odd-01", "type": "from_a_later_game", "tier": 0, "hub": 100, "dir": at}], "bales": []})
	assert_eq(crew.units.size(), 3)
	for u: Dictionary in crew.units:
		(u["bot"] as SphereBot).set_process(false)
		assert_ne(_of(u).trait_id, "", str(u["name"]))
		assert_ne(BotCharacter.line(u, crew.planet_id), "", str(u["name"]))
		_step(u, 3.0)
	var again: Dictionary = crew.to_dict()
	assert_eq(str(again["robots"][2]["later_type"]), "from_a_later_game", "the save keeps what it had")


class StillPilot extends Patch:
	func _ready() -> void:
		pass


func test_its_bubble_says_what_it_is_like_unless_it_needs_help() -> void:
	var crew := _crew()
	var u := _hire(crew, "scoopie", "Nib-1")
	var own: String = BotCharacter.line(u, crew.planet_id)
	assert_ne(own, "")
	assert_eq(BotCharacter.card(crew, u), CrewTalk.look_text(crew, u) + "\n" + own)
	var orbit := OrbitCrews.new()
	add_child_autofree(orbit)
	orbit.crew = crew
	var pilot := StillPilot.new()
	pilot.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(pilot)
	pilot.global_position = (u["bot"] as SphereBot).global_position
	pilot._idle_time = 1.0
	orbit.speak(pilot)
	assert_string_contains(orbit._speech.text(), own)
	crew.rescue = u
	assert_eq(BotCharacter.card(crew, u), CrewTalk.look_text(crew, u), "one that is stuck says only that")
	crew.rescue = {}
	orbit.crew = null


func test_bubble_names_do_not_label_a_robot_as_juno() -> void:
	var was := Settings.bubble_names
	Settings.bubble_names = true
	var crew := _crew()
	var u := _hire(crew, "scoopie", "Nib-1")
	var bubble: BotSpeech = add_child_autofree(BotSpeech.new())
	bubble.tell(BotCharacter.card(crew, u), u["bot"], crew.focus)
	assert_string_contains(bubble.text(), "Nib-1")
	assert_false(bubble._name.visible)
	assert_false(bubble._glass.thought)
	var chat: ThoughtBubble = add_child_autofree(ThoughtBubble.new())
	chat.show_line("Hello.", "juno", crew.focus)
	assert_true(chat._name.visible)
	assert_eq(chat._name.text, ThoughtBubble.name_of("juno"))
	Settings.bubble_names = was


func _subtitle_bar() -> Subtitles:
	var bar: Subtitles = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	return bar


func test_a_story_line_or_film_clears_even_a_fading_robot_bubble() -> void:
	var bar := _subtitle_bar()
	var crew := _crew()
	var bot: SphereBot = _hire(crew, "scoopie", "Nib-1")["bot"]
	var other: SphereBot = _hire(crew, "haulbug", "Tack-2")["bot"]
	var bubble: BotSpeech = add_child_autofree(BotSpeech.new())
	bubble.tell("First.", bot, crew.focus)
	assert_true(bubble.visible)
	bar.queue_line("The lake is awake.", "wren")
	bubble._process(0.01)  # before HOLD_S, even if Lumi has stopped asking
	assert_false(bubble.visible)
	assert_eq(bubble.text(), "")
	bubble.tell("Second.", other, crew.focus)
	assert_false(bubble.visible, "another robot cannot interrupt either")
	assert_true(bar.is_busy("wren"))
	bar.clear()
	bubble.tell("Second.", other, crew.focus)
	assert_eq(bubble.text(), "Second.")
	bubble.hide_line()
	var fade := bubble._fade
	assert_true(bubble.visible, "still fading")
	Subtitles.film_hold(true)
	bubble._process(0.01)
	assert_false(bubble.visible)
	assert_false(fade.is_valid(), "no old callback can hide the next bubble")
	bubble.tell("First.", bot, crew.focus)
	assert_false(bubble.visible)
	Subtitles.film_hold(false)
	bubble.tell("First.", bot, crew.focus)
	assert_eq(bubble.text(), "First.")
	Subtitles.force_low(true)  # a scene with its own captions
	bubble._process(0.01)
	assert_false(bubble.visible)
	Subtitles.force_low(false)


func test_a_line_stops_a_habit_before_its_next_cue_on_every_planet() -> void:
	var bar := _subtitle_bar()
	for planet: String in PLANETS:
		var crew := _crew()
		crew.planet_id = planet
		var u := _hire(crew, "scoopie", "Pip-1")
		var c := _of(u)
		var bot: SphereBot = u["bot"]
		_step(u, 0.5)
		assert_true(c.play("stack"), planet)
		_step(u, 0.4)  # the stack would appear at 0.45 s, even during a normal fade
		bar.queue_line("The lamps are on.", "wren")
		_step(u, 0.1)
		assert_eq(c.playing(), "", planet)
		assert_null(crew.get_node_or_null("CharacterProps"), planet)
		assert_eq(c.stage(bot), BotCharacter.OFF, planet)
		assert_false(c.play("sway"), planet)
		bar.clear()
		assert_eq(c.stage(bot), BotCharacter.PARKED, planet)
		assert_true(c.play("follow"), planet)
		Subtitles.film_hold(true)
		c._process(0.0)  # the camera turned away and the body skipped this frame
		assert_eq(c.playing(), "", planet)
		assert_eq(BotCharacter.on_stage, 0, planet)
		assert_null(BotCharacter._walking, planet)
		assert_false(c.play("sway"), planet)
		Subtitles.film_hold(false)
		assert_eq(c.stage(bot), BotCharacter.PARKED, planet)


func test_a_story_notice_releases_the_naps_hold_on_the_eyes() -> void:
	var bar := _subtitle_bar()
	var u := _hire(_crew(), "scoopie", "Bolt-3")
	var c := _of(u)
	var rv := (u["bot"] as SphereBot).visual as RobotVisual
	bar.queue_toast("Tank full.", "info")
	assert_true(c.play("nap"), "ordinary notices are fine")
	_step(u, 1.2)
	assert_gt(float(rv.get_meta("face_lock", 0.0)), 0.0)
	bar.queue_toast("The last light is on.", "story")
	_step(u, 0.05)
	assert_eq(c.playing(), "")
	assert_eq(float(rv.get_meta("face_lock", 0.0)), 0.0)


func test_a_delivery_ends_the_act_and_the_body_comes_home() -> void:
	var crew := _crew()
	var u := _hire(crew, "sand_sifter", "Tack-1")
	var c := _of(u)
	var bot: SphereBot = u["bot"]
	_step(u, 0.5)
	assert_true(c.play("heap"))
	_step(u, 1.6)
	assert_gt(absf(bot.visual.rotation.y), 0.5, "it has turned to its heap")
	assert_eq((crew.get_node("CharacterProps") as BotProps).out(), 1)
	u["mode"] = "to_depot"
	_step(u, 1.0)
	assert_eq(c.playing(), "")
	assert_almost_eq(bot.visual.position.x, 0.0, 0.001)
	assert_almost_eq(bot.visual.position.z, 0.0, 0.001)
	assert_almost_eq(bot.visual.rotation.y, 0.0, 0.05)
	assert_eq(BotCharacter.on_stage, 0)


func test_every_act_plays_through_on_every_model_and_leaves_the_body_as_it_was() -> void:
	var crew := _crew()
	var i: int = 0
	for type_id: String in Economy.robot_order:
		crew.planet_id = PlanetRobots.planet_of(type_id) if PlanetRobots.planet_of(type_id) != "" else PLANETS[i % PLANETS.size()]
		i += 1
		var u := _hire(crew, type_id, "Cog-%d" % i, 3.0)
		var bot: SphereBot = u["bot"]
		var c := _of(u)
		_step(u, 0.6)
		var kids: int = bot.find_children("*", "", true, false).size()
		for id: String in BotCharacterBook.of(crew.planet_id)["acts"]:
			if not c.play(id):
				continue
			var most: float = 0.0
			for n: int in 300:
				_step(u, 0.05)
				most = maxf(most, Vector2(bot.visual.position.x, bot.visual.position.z).length())
				if c.playing() == "":
					break
			assert_eq(c.playing(), "", "%s/%s ends" % [type_id, id])
			assert_true(bot.visual.transform.is_finite())
			assert_lt(Vector2(bot.visual.position.x, bot.visual.position.z).length(), 0.001, "%s/%s home" % [type_id, id])
			assert_lt(most, 6.0)
		assert_eq(bot.find_children("*", "", true, false).size(), kids, "%s: nothing left on it" % type_id)
		crew._demote(u)
	var props := crew.get_node("CharacterProps") as BotProps
	assert_lte(props.get_child_count(), 8)
	props._process(100.0)
	assert_eq(props.out(), 0, "what they set down is gone after a while")
	assert_eq(BotCharacter.on_stage, 0)


func test_leaving_mid_act_gives_the_stage_back() -> void:
	var crew := _crew()
	var u := _hire(crew, "scoopie", "Fuse-2")
	assert_true(_of(u).play("follow"))
	assert_eq(BotCharacter.on_stage, 1)
	(u["bot"] as SphereBot).get_parent().remove_child(u["bot"] as SphereBot)
	assert_eq(BotCharacter.on_stage, 0)
	crew.add_child(u["bot"] as SphereBot)


func test_a_found_thing_sits_on_every_model_at_every_level_and_comes_back_after_an_upgrade() -> void:
	for type_id: String in Economy.robot_order:
		for look: String in ["salvage", "restored", "modern", "hover"]:
			var v := RobotVisual.new()
			add_child_autofree(v)
			v.build(type_id, look)
			for id: String in BotCharacterBook.of("verdance")["keepsakes"]:
				var m := BotKeepsakes.wear(v, id, "verdance")
				assert_not_null(m, "%s/%s wears %s" % [type_id, look, id])
				if m:
					m.free()
	var crew := _crew()
	var u := _hire(crew, "scoopie", "Nib-1")
	var c := _of(u)
	c.keepsake = "spoon"
	c._look_round(0.5)
	assert_true(is_instance_valid(c._worn))
	((u["bot"] as SphereBot).visual as RobotVisual).build("scoopie", "modern")
	await wait_process_frames(2)
	c._look_round(0.5)
	assert_true(is_instance_valid(c._worn), "put back on the new body")


func test_calm_settings_move_only_the_head() -> void:
	Settings.reduced_motion = true
	var crew := _crew()
	var u := _hire(crew, "sand_sifter", "Cog-5")
	var c := _of(u)
	_step(u, 0.5)
	var was: Transform3D = (u["bot"] as SphereBot).visual.transform
	assert_false(c.play("follow"))
	assert_true(c.play("sway"))
	for i: int in 60:
		_step(u, 0.05)
		assert_true((u["bot"] as SphereBot).visual.transform.is_equal_approx(was))
		if c.playing() == "":
			break


func test_a_mate_nods_back_and_the_aloof_one_does_not() -> void:
	var crew := _crew()
	var a := _hire(crew, "scoopie", "Pip-1", 3.0)
	var b := _hire(crew, "scoopie", "Pip-2", 5.5)
	_of(a)._mate = _of(b)
	_of(b).trait_id = "tidy"
	assert_true(_of(a).play("meet"))
	_step(a, 0.8)
	assert_eq(_of(b).playing(), "nod_back")
	_of(a)._leave_stage()
	_of(b)._leave_stage()
	_of(b).trait_id = "aloof"
	_of(a)._mate = _of(b)
	_of(a).play("meet")
	_step(a, 0.8)
	assert_eq(_of(b).playing(), "snub")


## The same seeded crew, once with habits playing all the time and once without: the same state.
func test_the_crew_works_exactly_as_without_it() -> void:
	var ends: Array[String] = []
	for with_it: bool in [true, false]:
		seed(11)
		var crew := _crew()
		var units_: Array[Dictionary] = []
		for i: int in 6:
			units_.append(_hire(crew, ["scoopie", "sand_sifter", "haulbug"][i % 3], "Rivet-%d" % i, 2.0 + i * 1.5))
		var played: int = 0
		for f: int in 1200:
			crew.tick(0.05)
			for u: Dictionary in units_:
				(u["bot"] as SphereBot).step(0.05)
			for u: Dictionary in units_:
				if with_it:
					_of(u)._due.fill(0.0)
					BotCharacter._next_ms = 0
					_of(u)._process(0.05)
					played += int(_of(u).playing() != "")
		if with_it:
			assert_gt(played, 600, "habits did play")
		for u: Dictionary in units_:
			assert_true(u["bot"] != null)
		var done: float = units_.reduce(func(sum: float, u: Dictionary) -> float: return sum + float(u["log"]["junk"]), 0.0)
		gut.p("work done: %.3f" % done)
		assert_gt(done, 0.0, "the crew worked")
		ends.append(var_to_str(crew.to_dict()))
	assert_gt(ends[0].length(), 500)
	assert_eq(ends[0], ends[1])


## A crew of hundreds: only the few dozen that have a body at all carry a character, the rest are records.
func test_of_hundreds_only_the_near_ones_carry_anything() -> void:
	var crew := _crew()
	for i: int in 300:
		crew.spawn("scoopie", 1, 100, 100, "Tin-%d" % i)
	var bodies: int = 0
	for u: Dictionary in crew.units:
		if u["bot"] != null:
			bodies += 1
			assert_not_null(_of(u))
	gut.p("%d of %d robots carry a character" % [bodies, crew.units.size()])
	assert_eq(crew.units.size(), 300)
	assert_between(bodies, 10, crew.max_near)


## Held against what the same robots' own step costs in the same frames, so it says the same on a busy
## machine. (A limit of 0.2 ms failed with 0.59 ms while a dozen test runs shared one laptop.)
func test_fifty_characters_cost_little_beside_their_robots() -> void:
	var crew := _crew()
	crew.max_near = 50
	var chars: Array[BotCharacter] = []
	var units_: Array[Dictionary] = []
	for i: int in 50:
		var u := _hire(crew, "scoopie", "Tin-%d" % i, 2.0 + i * 0.3)
		units_.append(u)
		chars.append(_of(u))
	for u: Dictionary in units_:
		(u["bot"] as SphereBot).step(0.016)
	# The worst of it: as many as may play at once, all the time.
	for i: int in 3:
		assert_true(chars[i].play("heap"))
	var most: Vector2 = _cost(units_, chars, 330)  # nearly the whole act: it stands, turns, looks, turns back
	assert_eq(BotCharacter.on_stage, 3, "three played all the time, and nobody else began")
	gut.p("three of 50 playing: %.3f ms a frame, the robots themselves %.3f ms" % [most.y, most.x])
	assert_lt(most.y, most.x * 0.25)
	for c: BotCharacter in chars:
		c._leave_stage()
	BotCharacter._next_ms = Time.get_ticks_msec() + 600000  # nobody's turn: all of them only look round
	var least: Vector2 = _cost(units_, chars, 330)
	assert_eq(BotCharacter.on_stage, 0)
	gut.p("50 waiting: %.3f ms a frame, the robots themselves %.3f ms" % [least.y, least.x])
	assert_lt(least.y, least.x * 0.1)


## The middle frame of many, in ms: x the robots' own step, y their characters.
func _cost(units_: Array[Dictionary], chars: Array[BotCharacter], frames: int) -> Vector2:
	var own := PackedInt64Array()
	var ours := PackedInt64Array()
	for f: int in frames:
		var t0: int = Time.get_ticks_usec()
		for u: Dictionary in units_:
			(u["bot"] as SphereBot).step(0.016)
		var t1: int = Time.get_ticks_usec()
		for c: BotCharacter in chars:
			c._process(0.016)
		ours.append(Time.get_ticks_usec() - t1)
		own.append(t1 - t0)
	own.sort()
	ours.sort()
	return Vector2(own[frames / 2], ours[frames / 2]) / 1000.0


func test_a_line_for_a_card() -> void:
	var text: String = BotCharacter.line({"name": "Bolt-07", "type": "sand_sifter"}, "ochre")
	assert_ne(text, "")
	assert_true(text.ends_with("."))
