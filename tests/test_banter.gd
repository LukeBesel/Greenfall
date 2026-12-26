extends GutTest
## Lumi and Juno's small talk (story/banter.gd, data/banter.json): the lines, how rare it is, no
## repeats, what it gives way to, and that it is remembered.

const TAGS: Array[String] = ["juno", "idle", "walking", "full", "music", "night", "tower", "robots", "hauler",
	"verdance", "greener", "grounded", "metal", "plastic", "glass", "rubber", "electronics", "paper", "bale",
	"cleaned", "upgrade", "new_robot", "rained", "hiccup", "hops", "landed", "bin_spit", "bin_lick", "receipt", "bay_claw", "drawer_duck"]

const LATER: Array[String] = ["ochre", "tidewell", "rime", "anvil"]

const PLACES: Dictionary = {
	"near_verdance_7": "Gantry Crane",
	"near_verdance_5": "Last Bus",
	"near_ochre_7": "Sun-Glass Flats",
	"near_ochre_5": "Haul Truck OH-7",
	"near_tidewell_5": "Bell Buoy",
	"near_tidewell_7": "Old Ferry Dock",
	"near_rime_5": "The Borehole",
	"near_rime_14": "Weather Hut",
	"near_anvil_11": "Great Funnel",
	"near_anvil_14": "Flue Bridge",
	"near_verdance_2": "Big Wheel",
	"near_verdance_6": "Lighthouse",
	"near_ochre_1": "Bucket Wheel",
	"near_ochre_4": "Sun Mirrors",
	"near_tidewell_1": "Quay Pump",
	"near_tidewell_11": "Far Crane",
	"near_rime_7": "Last Snowcat",
	"near_rime_10": "Mess Hall",
	"near_anvil_17": "Roundhouse",
	"near_anvil_18": "Pipe Orchard",
}

var _saved: Dictionary
var _planet: String
var _was_away: bool


## Every tag is set by hand, and play is free unless a test says otherwise.
class Free extends Banter:
	var on: Array = []
	var ok: bool = true

	func tag(id: String) -> bool:
		return id in on

	func play_free() -> bool:
		return ok

	func _juno() -> GlimBot:
		return get_meta("juno")

	func _lumi() -> Patch:
		return null


func before_each() -> void:
	_was_away = InputGuard.away
	InputGuard.away = false
	_saved = GameState.to_dict()
	_planet = PlanetCfg.current
	GameState.new_game()
	PlanetCfg.current = "verdance"


func after_each() -> void:
	InputGuard.away = _was_away
	Subtitles.chat_up = false
	PlanetCfg.current = _planet
	GameState.from_dict(_saved)


func _new(on: Array = []) -> Free:
	var b := Free.new()
	b.on = on
	add_child_autofree(b)
	b.set_process(false)
	b.rng.seed = 7
	return b


func _heard(b: Banter, m: Dictionary) -> void:
	b.playing = m
	b.beat = (m["beats"] as Array).size() - 1
	b._shown = 5.0
	b.stop()


func test_the_lines_are_well_formed() -> void:
	var eggs: Array = (Economy.read_json("res://data/eggs.json")["eggs"] as Array).map(func(e: Dictionary) -> String: return e["id"])
	var ids: Array = []
	var lines: Array = []
	assert_gte(Banter.moments().size(), 40)
	for m: Dictionary in Banter.moments():
		assert_false(m["id"] in ids, "one %s" % m["id"])
		ids.append(m["id"])
		var when: Array = m.get("when", [])
		for t: String in when:
			t = t.trim_prefix("!")
			assert_true(t in TAGS or t in PLACES or (t.begins_with("egg_") and t.trim_prefix("egg_") in eggs), "%s: tag %s" % [m["id"], t])
		assert_between((m["beats"] as Array).size(), 1, 5, m["id"])
		for b: Dictionary in m["beats"]:
			var who: String = b.keys()[0]
			assert_true(b.size() == 1 and who in ["lumi", "juno"], m["id"])
			assert_true(who == "lumi" or "juno" in when, "%s: Juno only talks once he is there" % m["id"])
			assert_lte(str(b[who]).length(), 60, m["id"])
			assert_false(b[who] in lines, "said once: %s" % b[who])
			if str(b[who]).length() > 20:
				lines.append(b[who])


func test_some_can_open_a_game_with_and_without_juno() -> void:
	assert_true(_new().pick(true).get("first", false))
	assert_true(_new(["juno"]).pick(true).get("first", false))


func test_the_first_is_ten_minutes_in() -> void:
	assert_eq(float(Banter.st()["next"]), 600.0)
	GameState.new_game()
	GameState.stats["time_played"] = 5000.0
	assert_eq(float(Banter.st()["next"]), 5120.0, "an old save is not greeted the moment it loads")


func test_the_rest_are_far_apart() -> void:
	var b := _new(["juno"])
	for i: int in 12:
		var m: Dictionary = b.pick(true)
		_heard(b, m)
		assert_between(float(Banter.st()["next"]) - float(Banter.st()["t"]), 480.0, 900.0)
		assert_eq(b.pick(false), {}, "nothing just happened: they wait for the long gap")


func test_none_repeats_until_all_are_heard() -> void:
	var b := _new(TAGS.filter(func(t: String) -> bool: return t not in ["music", "grounded"]))
	b.on.append("music")
	var all: Array = Banter.moments().filter(func(m: Dictionary) -> bool:
		return not m.has("planet") and not m.get("react", false) and not "!music" in m.get("when", []))
	var got: Array = []
	while got.size() < all.size():
		var m: Dictionary = b.pick(true)
		if m.is_empty():
			break
		assert_false(m["id"] in got, m["id"])
		if not m.get("react", false):
			got.append(m["id"])
		_heard(b, m)
	assert_eq(got.size(), all.size())
	b.on.erase("music")
	var last: Dictionary = b.pick(true)
	assert_eq(last["id"], "humming")
	_heard(b, last)
	b.pick(true)
	var again: Dictionary = b.pick(true)
	assert_false(again.is_empty(), "then they start over")
	assert_ne(again["id"], "humming", "but not with the one just heard")
	assert_false(again.get("react", false), "a reaction stays once a game")


func test_local_chats_only_fit_their_planet_and_need_juno() -> void:
	var b := _new(["juno", "walking", "idle", "greener", "night", "full"])
	for planet: String in ["", "verdance", "ochre", "tidewell", "rime", "anvil"]:
		PlanetCfg.current = planet
		var count: int = 0
		for m: Dictionary in Banter.moments():
			if not m.has("planet"):
				continue
			assert_has(LATER, str(m["planet"]))
			assert_false(m.get("first", false) or m.get("react", false) or m.get("aside", false))
			assert_eq(b.fits(m), m["planet"] == planet, str(m["id"]))
			if b.fits(m):
				count += 1
			b.on.erase("juno")
			assert_false(b.fits(m))
			b.on.append("juno")
		assert_eq(count, 4 if planet in LATER else 0, planet)
		assert_true(b.pick(true).get("first", false), "original openings only")


func test_without_a_globe_the_picker_cannot_fall_back_to_a_local_chat() -> void:
	PlanetCfg.current = ""
	var b := _new(["juno", "idle", "walking", "greener", "night", "full"])
	var memory: Dictionary = Banter.st()
	for m: Dictionary in Banter.moments():
		if not m.has("planet"):
			memory["seen"].append(m["id"])
	memory["heard"] = memory["seen"].size()
	assert_eq(b.pick(true), {}, "the original cycle ends")
	var next: Dictionary = b.pick(true)
	assert_false(next.is_empty() or next.has("planet"))


func test_old_save_gets_reactions_then_old_chats_then_the_four_here() -> void:
	for planet: String in LATER:
		GameState.new_game()
		PlanetCfg.current = planet
		var b := _new(["juno", "walking", "idle", "greener", "night", "full", "egg_wet_floor"])
		var memory: Dictionary = Banter.st()
		# One reaction and one older chat left to hear. A couple on
		# Verdance are still unheard, but we cannot hear them here.
		for m: Dictionary in Banter.moments():
			if not m.has("planet") and m["id"] not in ["dry_floor", "count", "suspect_a_city", "pigeon"]:
				memory["seen"].append(m["id"])
		memory["heard"] = memory["seen"].size()
		GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
		for id: String in ["dry_floor", "count"]:
			var old: Dictionary = b.pick(true)
			assert_eq(old.get("id", ""), id)
			if old.is_empty():
				return
			_heard(b, old)
		var got: Array = []
		for i: int in 4:
			assert_eq(b.pick(false), {}, "the long gap still applies")
			var m: Dictionary = b.pick(true)
			assert_eq(m.get("planet", ""), planet)
			if m.is_empty():
				return
			assert_false(m["id"] in got)
			got.append(m["id"])
			_heard(b, m)
		# Keep a chat from a different planet across the local reset.
		var foreign: String = "anvil_ribbon" if planet != "anvil" else "ochre_suns"
		assert_false(Banter._by_id(foreign).is_empty())
		Banter.st()["seen"].push_front(foreign)
		assert_eq(b.pick(true), {}, "unheard foreign chats do not block a reset")
		assert_has(Banter.st()["seen"], foreign)
		assert_has(Banter.st()["seen"], got[-1])
		assert_has(Banter.st()["seen"], "dry_floor")
		var again: Dictionary = b.pick(true)
		assert_false(again.is_empty())
		assert_false(again.has("planet") or again.get("react", false))


func test_each_place_has_one_chat_that_names_the_actual_hub_or_landmark() -> void:
	var found: Array = []
	for m: Dictionary in Banter.moments():
		for tag: String in m.get("when", []):
			if not tag.begins_with("near_"):
				continue
			assert_false(tag in found, tag)
			found.append(tag)
			if not PLACES.has(tag):
				fail_test(tag)
				continue
			var parts: PackedStringArray = tag.split("_")
			var hub: Dictionary = HubPlan.entry(parts[1], int(parts[2]))
			var landmark: Dictionary = hub.get("landmark", {})
			assert_true(PLACES[tag] in [hub.get("name"), landmark.get("name")], tag)
			assert_eq(m["id"], tag.replace("near_", "place_"))
			assert_eq(m["when"], ["juno", tag])
			assert_true(m.get("react", false), tag)
			var named: bool = false
			var voices: Dictionary = {}
			for line: Dictionary in m["beats"]:
				for who: String in line:
					voices[who] = true
					if str(line[who]).contains(str(PLACES[tag])):
						named = true
			assert_true(named, tag)
			assert_true(voices.has("lumi") and voices.has("juno"), tag)
	assert_eq(found.size(), 20)


func test_places_require_the_exact_tag_and_juno_and_survive_a_repeat_cycle() -> void:
	var b := _new()
	Banter.st()["heard"] = 1
	for tag: String in PLACES:
		var id: String = tag.replace("near_", "place_")
		var m: Dictionary = Banter._by_id(id)
		assert_false(m.is_empty(), id)
		if m.is_empty():
			return
		b.on = [tag]
		assert_false(b.fits(m), "no Juno")
		for other: String in PLACES:
			b.on = ["juno", other]
			assert_eq(b.fits(m), other == tag, tag)
		b.on = ["juno", tag]
		assert_eq(b.pick(false).get("id", ""), id)
		_heard(b, m)
		assert_eq(b.pick(false), {}, id)
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
	for old: Dictionary in Banter.moments():
		if not old.get("react", false):
			Banter.mark_seen(old["id"])
	assert_eq(b.pick(true), {}, "the repeatable chats reset")
	for tag: String in PLACES:
		b.on = ["juno", tag]
		assert_has(Banter.st()["seen"], tag.replace("near_", "place_"))
		assert_eq(b.pick(false), {}, tag)


func test_what_just_happened_goes_first() -> void:
	var b := _new(["juno"])
	_heard(b, b.pick(true))
	b.on.append("egg_wet_floor")
	assert_eq(b.pick(false)["id"], "dry_floor")


func test_cut_off_early_comes_back_once() -> void:
	var b := _new(["juno"])
	var m: Dictionary = b._by_id("count")
	for i: int in 2:
		assert_false("count" in (Banter.st()["seen"] as Array))
		b.playing = m
		b.beat = 0
		b._shown = 9.0
		b.stop()
	assert_true("count" in (Banter.st()["seen"] as Array))


func test_remembered_in_the_save_and_on_the_next_planet() -> void:
	_heard(_new(), Banter._by_id("shoes"))
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
	assert_eq(Banter.st()["seen"], ["shoes"])
	assert_true("banter" in WorldGen.cfg()["carry_flags"])
	var carry: Dictionary = CradleMode._carry_flags()
	GameState.new_game()
	Banter.keep(carry)
	assert_eq(Banter.st()["seen"], ["shoes"])


func test_real_tags_go_stale() -> void:
	var b := Banter.new()
	add_child_autofree(b)
	b.set_process(false)
	EventBus.junk_scooped.emit("rubber", Vector3.ZERO)
	assert_true(b.tag("rubber"))
	assert_false(b.tag("glass"))
	Banter.st()["t"] = 9.0
	assert_false(b.tag("rubber"))
	assert_false(b.tag("juno"), "not before he is found")


func _bar() -> Subtitles:
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	return bar


func _talk(b: Free) -> void:
	var juno := GlimBot.new()
	add_child_autofree(juno)
	b.set_meta("juno", juno)
	b.play({"id": "count", "beats": [{"juno": "I counted all the trash we have left."}, {"juno": "Let's talk about something else."}]})


func test_small_notices_wait_and_wren_does_not() -> void:
	var bar := _bar()
	var b := _new()
	_talk(b)
	assert_eq(b.bubble.text(), "I counted all the trash we have left.")
	bar.queue_toast("Your robot cleaned a hex.", "info")
	assert_eq(bar.current_text(), "", "one line on screen at a time")
	b._play(0.1)
	assert_false(b.playing.is_empty())
	assert_false(bar.guide_ready(), "the guide waits for them to finish")
	bar.queue_line("Lumi. There you are.", "wren")
	b._play(0.1)
	assert_true(b.playing.is_empty(), "WREN ends it")
	assert_false(Subtitles.chat_up)
	assert_eq(b.bubble.text(), "")


func test_a_chat_plays_through_then_the_notice_shows() -> void:
	var bar := _bar()
	var b := _new()
	_talk(b)
	bar.queue_toast("Your robot cleaned a hex.", "info")
	for i: int in 80:
		if not b.playing.is_empty():
			b._play(0.1)
	assert_true(b.playing.is_empty())
	assert_true("count" in (Banter.st()["seen"] as Array))
	bar._process(0.1)
	assert_eq(bar.current_text(), "Your robot cleaned a hex.")


func test_a_screen_or_an_event_ends_it() -> void:
	_bar()
	var b := _new()
	_talk(b)
	b.ok = false
	b._play(0.1)
	assert_true(b.playing.is_empty())


func test_off_switches() -> void:
	var b := Banter.new()
	b.world = Node.new()
	add_child_autofree(b.world)
	b.world.add_child(b)
	b.set_process(false)
	assert_false(b.play_free(), "no Lumi, no chat")
	assert_true("companion_chats" in Settings.TAB_FIELDS["Gameplay"])


func test_the_bubble_keeps_off_its_speaker_and_on_the_screen() -> void:
	var view := Vector2(1280, 720)
	var box := Vector2(240, 60)
	for who: String in ["lumi", "juno"]:
		for x: int in range(0, 1281, 80):
			for y: int in range(120, 721, 60):
				var head := Vector2(x, y)
				var r := Rect2(ThoughtBubble.corner(head, box, view, who), box)
				assert_true(Rect2(Vector2.ZERO, view).encloses(r), "%s %s" % [who, head])
				assert_false(r.has_point(head), "%s %s" % [who, head])


func test_a_bubble_fits_its_own_line_not_the_last_one() -> void:
	var b := ThoughtBubble.new()
	add_child_autofree(b)
	var of := Node3D.new()
	add_child_autofree(of)
	b.show_line("Good.", "juno", of)
	var one: float = b.rect().size.y
	b.show_line("So the right ones got away.", "juno", of)
	assert_almost_eq(b.rect().size.y, one, 1.0, "one row of text, one row of glass")
	b.show_line("A much longer line that cannot fit in one narrow row of this small bubble.", "juno", of)
	assert_gt(b.rect().size.y, one * 1.4, "more rows, more glass")
	b.show_line("Good.", "lumi", of)
	assert_almost_eq(b.rect().size.y, one, 1.0, "and back again")


func test_every_row_of_a_long_line_is_inside_the_glass() -> void:
	var b := ThoughtBubble.new()
	add_child_autofree(b)
	var of := Node3D.new()
	add_child_autofree(of)
	for n: int in range(1, 13):
		b.show_line(" ".join(PackedStringArray(range(n * 3).map(func(_i: int) -> String: return "bottle"))), "juno", of)
		await wait_process_frames(2)
		assert_almost_eq(b.rect().size.y, b._label.get_minimum_size().y + ThoughtBubble.Glass.PAD.y * 2.0, 1.5, "%d words" % (n * 3))


func test_a_hidden_chat_keeps_the_same_beat_and_no_receipt() -> void:
	_bar()
	var b := _new()
	_talk(b)
	b._process(0.1)
	var left := b._left
	var elapsed := float(Banter.st()["t"])
	InputGuard.away = true
	b._process(30.0)
	b._process(30.0)
	assert_eq(b.beat, 0)
	assert_eq(b._left, left)
	assert_eq(float(Banter.st()["t"]), elapsed)
	assert_false("count" in (Banter.st()["seen"] as Array))
	InputGuard.away = false
	b._process(left + 0.1)
	assert_eq(b.beat, 1)
	b._process(b._left + 0.1)
	assert_true("count" in (Banter.st()["seen"] as Array))
