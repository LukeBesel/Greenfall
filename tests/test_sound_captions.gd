extends GutTest
## Sound captions (ui/sound_captions.gd): a note for each sound that matters, with its side, and a
## place on screen that is nobody else's.

var _was: bool


func before_each() -> void:
	_was = Settings.sound_captions
	SoundCaptions._last.clear()
	SoundCaptions.said.clear()
	(Audio.get("_last_play") as Dictionary).clear()  # the same sound twice inside its gap is dropped before it is heard


func after_each() -> void:
	Settings.sound_captions = _was


func test_silent_when_off() -> void:
	assert_false(Access.FIELDS["sound_captions"][2], "an opt-in setting")
	Settings.sound_captions = false
	Audio.play("detector", 1.0, -80.0)
	assert_eq(SoundCaptions.said.size(), 0)


func test_a_sound_that_matters_gets_one_caption_per_gap() -> void:
	Settings.sound_captions = true
	Audio.play("detector", 1.0, -80.0)
	SoundCaptions.heard("detector")
	assert_eq(SoundCaptions.said, ["[locator ping]"] as Array[String], "once per gap")


func test_a_refusal_says_so() -> void:
	SoundCaptions.heard("buzz")
	SoundCaptions.heard("error")
	SoundCaptions.heard("buzz", "chest")
	SoundCaptions.heard("buzz", "spark")
	assert_eq(SoundCaptions.said, ["[can't do that]", "[chest full]", "[sparks]"] as Array[String])


func test_everyday_sounds_are_not_captioned() -> void:
	Settings.sound_captions = true
	for s: String in ["click", "chime", "coin", "pop", "ding"]:
		Audio.play(s, 1.0, -80.0)
	Audio.play("clunk", 1.0, -80.0)  # a clunk with no place is a menu, not a machine
	assert_eq(SoundCaptions.said.size(), 0, str(SoundCaptions.said))


func test_side_of_a_placed_sound() -> void:
	var cam := Transform3D.IDENTITY  # looking down -Z
	assert_eq(SoundCaptions.side_of(cam, Vector3(-10, 0, -1)), "left")
	assert_eq(SoundCaptions.side_of(cam, Vector3(10, 0, -1)), "right")
	assert_eq(SoundCaptions.side_of(cam, Vector3(0, 0, -10)), "ahead")
	assert_eq(SoundCaptions.side_of(cam, Vector3(0, 0, 10)), "behind")
	assert_eq(SoundCaptions.side_of(cam, Vector3(0.5, 0, 0.5)), "", "on top of the listener: no side")
	assert_eq(SoundCaptions.text_for("machine working", "left"), "[machine working · left]")


func test_a_machine_in_the_world_names_its_side() -> void:
	Settings.sound_captions = true
	var cam: Camera3D = add_child_autofree(Camera3D.new())
	cam.make_current()
	var bin: Node3D = add_child_autofree(Node3D.new())
	bin.position = Vector3(-8, 0, 0)
	Audio.play_machine("clunk", bin, 1.0, -60.0)
	assert_eq(SoundCaptions.said, ["[machine working · left]"] as Array[String])
	assert_eq(Audio._caption_at, Vector3.INF, "the next sound has no place unless it brings one")
	SoundCaptions.heard("groan", "", Vector3(0, 0, -90))
	assert_eq(SoundCaptions.said.size(), 1, "too far to matter")


func test_captions_are_short_and_lower_case() -> void:
	for key: String in SoundCaptions.CAPTIONS:
		var text: String = SoundCaptions.CAPTIONS[key][0]
		assert_eq(text.trim_prefix("TV"), text.trim_prefix("TV").to_lower(), key)
		assert_lte(text.length(), 24, key)


func test_two_at_most_and_never_on_anything_else() -> void:
	for t: String in ["[siren]", "[engines roar]", "[digging]"]:
		SoundCaptions.show_caption(t)
	await wait_process_frames(2)
	assert_lte(SoundCaptions.shown().size(), SoundCaptions.ROWS)
	assert_has(SoundCaptions.shown(), "[digging]", "the newest stays")
	var box := Vector2(220, 60)
	for view: Vector2 in [Vector2(1280, 720), Vector2(853, 480)]:
		for mode: int in SoundCaptions.Mode.values():
			var taken: Array[Rect2] = [
				Rect2(Vector2(24, view.y - 170), Vector2(400, 146)),  # radio line and music player
				Rect2(Vector2(view.x * 0.5 - 160, view.y - 190), Vector2(320, 186)),  # prompt and tools
				Rect2(Vector2(view.x - 224, view.y * 0.4), Vector2(200, 100)),
			]
			var at := SoundCaptions.spot(view, box, taken, mode as SoundCaptions.Mode)
			assert_true(Rect2(Vector2.ZERO, view).encloses(Rect2(at, box)), "%s %d on screen" % [view, mode])
			for r: Rect2 in taken:
				assert_false(r.intersects(Rect2(at, box)), "%s %d clear of %s" % [view, mode, r])
