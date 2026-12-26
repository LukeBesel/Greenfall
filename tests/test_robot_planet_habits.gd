extends GutTest
## The short local traits belong to one planet each. Exercise the real picks and the bubble's
## translation path. test_bot_character.gd checks individual keyframes and plays the acts.

const EXAMPLES: Dictionary = {
	"ochre": {"sun_naps": "scoopie", "familiar_grain": "sand_sifter", "lizard_crossing": "haulbug"},
	"tidewell": {"fish_salute": "dredger", "sea_wave": "skimmer", "land_sick": "scoopie"},
	"rime": {"ice_manners": "scoopie", "melting_flakes": "frost_plow", "own_tracks": "haulbug"},
	"anvil": {"train_ears": "haulbug", "rust_inspector": "scoopie", "steel_bow": "scrap_cutter"}
}


func test_local_traits_reach_the_right_robots() -> void:
	for planet: String in EXAMPLES:
		for id: String in EXAMPLES[planet]:
			var model: String = EXAMPLES[planet][id]
			var own: Dictionary = BotCharacterBook.trait_def(id, planet)
			assert_true(BotCharacterBook.fits(own, model, planet), id)
			assert_true(BotCharacterBook.trait_def(id, "verdance").is_empty(), id)
			for other: String in EXAMPLES:
				if other != planet:
					assert_true(BotCharacterBook.trait_def(id, other).is_empty(), id)
			var line: String = str(own.get("text", ""))
			assert_false(line.is_empty() or line.contains("\n"), id)
			var found: bool = false
			for i: int in 256:
				var nick: String = "%s-%02d" % [Fleet.NAMES[i % Fleet.NAMES.size()], i % 100]
				if BotCharacterBook.trait_of(nick, model, planet) == id:
					assert_eq(BotCharacter.line({"type": model, "name": nick}, planet), str(TranslationServer.translate(line)), id)
					found = true
					break
			assert_true(found, "%s/%s can draw %s" % [planet, model, id])


func test_one_silent_gesture_finishes_before_the_next_start() -> void:
	for planet: String in EXAMPLES:
		for id: String in EXAMPLES[planet]:
			var habits: Array = BotCharacterBook.trait_def(id, planet).get("habits", [])
			assert_false(habits.is_empty(), id)
			for h: Dictionary in habits:
				assert_true(bool(h.get("still", false)), id)
				assert_gte(float(h["every"][0]), 15.0, id)
				var act: Dictionary = BotCharacterBook.act(h["act"], planet)
				assert_false(act.is_empty(), id)
				if act.is_empty():
					continue
				assert_lt(float(act["s"]), BotCharacterBook.tune(planet, "gap_s"), id)
				for cue: Array in act["cues"]:
					assert_eq(str(cue[1]), "face", id)
