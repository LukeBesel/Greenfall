extends GutTest
## Juno's own lines at each base (systems/glim/base_lines.gd): every base of the later planets has its three,
## he really says them, each once, never over a film, a race or another line, and all are translated.

const PLANETS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]
const MOMENTS: Array[String] = ["bin", "clear", "wake"]
const LANGS: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const NEW_WORDS: String = "res://tools/words/new/"
const STEPS: Dictionary = {
	"bin": {"do": "build", "id": FarYard.BIN, "have": 0, "need": 1},
	"clear": {"do": "clean", "have": 0, "need": 6},
	"wake": {"do": "wake", "have": 0, "need": 1},
}


## The card stands still on one step, so only Juno's part is under test.
class GuideCard extends Objectives:
	var now: Dictionary = {}

	func current() -> Dictionary:
		return now

	func step_target(_def: Dictionary) -> Dictionary:
		return {"to": "place", "pos": Vector3(9, 3, 7)}

	func _step_price() -> Dictionary:
		return {}

	func situation_target() -> Array:
		return []

	func metal_available() -> bool:
		return false


class GuideTown extends HubPurpose:
	var task: Dictionary = {}

	func current_step(_site: int) -> Dictionary:
		return task


class GuideWorld extends Node3D:
	var objectives: Objectives
	var depot: Depot
	var goals: Goals
	var field: HexField
	var wren: Wren
	var music: Node
	var fleet: SphereFleet
	var hub: Hub
	var outposts: Outposts
	var patch: Patch
	var tutorial: Tutorial
	var intro: Node
	var hud: CanvasLayer
	var orbit: SliceOrbit
	var launching := false

	func near_bench() -> bool:
		return false

	func any_modal_open() -> bool:
		return false


class LocalFleet extends SphereFleet:
	func here_hub() -> int:
		return 17


var world: GuideWorld
var director: GlimDirector
var bar: Subtitles
var card: GuideCard
var town: GuideTown
var _saved: Dictionary
var _subtitles: bool
var _previous_bar: Subtitles
var _planet: String
var _hub_planet: String
var _spoken: Array[String] = []


func before_each() -> void:
	_saved = GameState.to_dict()
	_planet = PlanetCfg.current
	_hub_planet = HubPlan.active_planet
	_subtitles = Settings.subtitles_enabled
	_previous_bar = Subtitles.current
	_spoken.clear()


func after_each() -> void:
	Subtitles.race_hold(false)
	Subtitles.film_hold(false)
	GameState.from_dict(_saved)
	PlanetCfg.current = _planet
	HubPlan.active_planet = _hub_planet
	HubPlan.reload()
	Settings.subtitles_enabled = _subtitles
	Subtitles.current = _previous_bar


## A new game on this planet, with Juno, a quiet bar and one base to stand in.
func _land(planet: String) -> void:
	GameState.new_game()
	PlanetCfg.current = planet
	HubPlan.active_planet = planet
	Settings.subtitles_enabled = true
	GameState.flags["glim_repaired"] = true
	GameState.flags["bench_tier"] = BenchTiers.max_tier()
	Glim.set_found()
	world = GuideWorld.new()
	add_child_autofree(world)
	world.patch = autofree(Patch.new())
	card = autofree(GuideCard.new())
	card.world = world
	card.revealed = true
	world.objectives = card
	world.wren = autofree(Wren.new())
	world.wren.world = world
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	var sites: OrbitSites = autofree(OrbitSites.new())
	world.orbit.sites = sites
	sites.so = world.orbit
	town = autofree(GuideTown.new())
	town.planet = planet
	sites.purpose = town
	director = GlimDirector.new()
	director.name = "GlimDirector"
	director.world = world
	world.add_child(director)
	director.set_process(false)
	director.bot = autofree(GlimBot.new())
	director.guide_spoke.connect(func(line: String) -> void: _spoken.append(line))
	bar = Subtitles.new()
	world.add_child(bar)
	bar.set_process(false)


## Lumi stands at this base and this is its next job. visit: he came before the card sent him.
func _stand(site: int, moment: String, visit: bool = false) -> void:
	town.site = site
	town.task = (STEPS[moment] as Dictionary).duplicate()
	if visit:
		card.now = {"id": "visit_%d" % site, "type": "stat", "key": "hubs_woken", "target": 99, "text": "Wake this base", "_visit": true}
		return
	var order: int = int(HubPlan.entry(town.planet, site).get("order", 0))
	card.now = {"id": "hub_wake_%d" % order, "type": "stat", "key": "hubs_woken", "target": 99, "text": "Wake the next base",
		"_planet": town.planet}


## A quiet bar and a guide that has just started, as after Continue.
func _quiet() -> void:
	bar.clear()
	bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	director.guide = GlimDirector.GuideVoice.new()


func _settle() -> void:
	for i: int in 5:
		director._guide_tick(0.36)


func _bases(planet: String) -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in HubPlan.entries(planet):
		if not HubPlan.is_home(planet, int(e["site"])):
			out.append(int(e["site"]))
	return out


func test_a_base_without_lines_keeps_the_general_one() -> void:
	assert_eq(BaseLines.said("verdance", 1, "bin", "general"), "general")
	assert_eq(BaseLines.said("rime", 99, "bin", "general"), "general")
	assert_false(BaseLines.owns("verdance", 1, "general"))
	assert_false(BaseLines.owns("rime", 99, ""))


func test_every_base_says_something_of_its_own() -> void:
	var seen: Dictionary = {}
	for planet: String in PLANETS:
		var bases: Array[int] = _bases(planet)
		assert_gt(bases.size(), 5, planet)
		for site: int in bases:
			for moment: String in MOMENTS:
				var line: String = BaseLines.said(planet, site, moment, "")
				assert_ne(line, "", "%s, base %d, %s" % [planet, site, moment])
				assert_lt(line.length(), 90, line)
				assert_false(seen.has(line), "said once: %s" % line)
				assert_true(BaseLines.owns(planet, site, line))
				seen[line] = true
			var mark: String = HubPlan.landmark_name(planet, site)
			assert_string_contains(BaseLines.said(planet, site, "bin", "").to_lower(), "bin")
			assert_string_contains(BaseLines.said(planet, site, "clear", ""), mark)
			assert_string_contains(BaseLines.said(planet, site, "wake", ""), mark)


func test_no_line_belongs_to_a_base_that_is_not_there() -> void:
	for planet: String in PLANETS:
		var bases: Array[int] = _bases(planet)
		for key: String in PlanetFiles.read(planet, "base_lines.json"):
			if key != "_doc":
				assert_true(bases.has(int(key)), "%s has no base %s" % [planet, key])


## The card, the title on arrival and the end of a base's own job are on the screen while he speaks.
func test_no_line_repeats_what_the_screen_says() -> void:
	for planet: String in PLANETS:
		var steps: Dictionary = PlanetFiles.read(planet, "story.json").get("steps", {})
		var flights: Dictionary = PlanetFiles.read(planet, "story.json").get("juno", {})
		for site: int in _bases(planet):
			var e: Dictionary = HubPlan.entry(planet, site)
			var shown: Array[String] = [str(e.get("desc", "")), str(e.get("reason", "")), str(e.get("hint", ""))]
			shown.append(str((steps.get("hub_wake_%d" % int(e["order"]), {}) as Dictionary).get("why", "")))
			shown.append(str(flights.get("hub_fly_%d" % int(e["order"]), "")))
			for d: Dictionary in HubPlan.chain(planet, site):
				shown.append(str(d.get("done", "")))
			for moment: String in MOMENTS:
				for part: String in BaseLines.said(planet, site, moment, "").replace(", so ", ". ").split(". "):
					var words: String = part.trim_suffix(".").trim_suffix("!")
					for text: String in shown:
						assert_false(words.length() > 14 and text.contains(words), "%s, base %d, on the screen too: %s" % [planet, site, words])


func test_juno_says_each_line_at_its_base_once_also_after_a_load() -> void:
	for planet: String in PLANETS:
		_land(planet)
		var last: String = ""
		for site: int in _bases(planet):
			for moment: String in MOMENTS:
				var line: String = BaseLines.said(planet, site, moment, "")
				_stand(site, moment)
				_quiet()
				_spoken.clear()
				_settle()
				assert_eq(_spoken, [line] as Array[String], "%s, base %d, %s is spoken" % [planet, site, moment])
				assert_ne(line, last, "never the same twice in a row")
				last = line
				GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
				_quiet()
				_settle()
				assert_eq(_spoken.size(), 1, "%s, base %d, %s is not said again after a load" % [planet, site, moment])
				assert_eq(str(director.guide.task_again(card).get("text", "")), line, "asked again, he says it again")
		world.free()


## Cleaning at a base Lumi flew to early can take the planet past its next mark: the visit then becomes the
## card's own step, with another id.
func test_a_visit_that_becomes_the_step_does_not_bring_the_line_twice() -> void:
	for planet: String in PLANETS:
		_land(planet)
		var site: int = _bases(planet)[2]
		for moment: String in MOMENTS:
			_spoken.clear()
			_stand(site, moment, true)
			_quiet()
			_settle()
			assert_eq(_spoken, [BaseLines.said(planet, site, moment, "")] as Array[String], "%s, %s" % [planet, moment])
			_stand(site, moment)
			_quiet()
			_settle()
			assert_eq(_spoken.size(), 1, "%s, %s: said on the visit already" % [planet, moment])
		world.free()


func test_the_line_waits_for_a_film_a_race_and_another_line() -> void:
	var planet: String = PLANETS[0]
	_land(planet)
	var site: int = _bases(planet)[0]
	_stand(site, "bin")
	_quiet()
	Subtitles.film_hold(true)
	_settle()
	assert_true(_spoken.is_empty(), "not over a film")
	Subtitles.film_hold(false)
	Subtitles.race_hold(true)
	_settle()
	assert_true(_spoken.is_empty(), "not in a race")
	Subtitles.race_hold(false)
	bar.queue_line("One more thing, Lumi.", "wren")
	_settle()
	assert_true(_spoken.is_empty(), "not over WREN")
	assert_false((GameState.flags.get("glim_guide", {}) as Dictionary).has("base_line/%d/build" % site), "and it is not lost")
	_quiet()
	_settle()
	assert_eq(_spoken, [BaseLines.said(planet, site, "bin", "")] as Array[String], "it comes when all is quiet")


## The tip about hiring a Haul Bug shared its name with the "clear" line: where it was said, the base's own line
## was never heard. Now the line comes first and the tip after it, each once.
func test_a_crew_tip_does_not_use_up_the_base_line() -> void:
	for planet: String in PLANETS:
		_land(planet)
		var site: int = _bases(planet)[2]
		FarYard.mark_built(site, "bot_bay")
		Research.grant("haul_rig")
		for money: String in ["cubes", "parts"]:
			GameState.currencies[money] = BigNum.from_float(1.0e18)
		world.fleet = autofree(LocalFleet.new())
		world.fleet.crew = autofree(SphereCrew.new())
		world.fleet.crew.units.append({"type": "scoopie", "role": "clean", "hub": 17})
		var line: String = BaseLines.said(planet, site, "clear", "")
		_stand(site, "clear", true)
		_spoken.clear()
		_quiet()
		_settle()
		assert_eq(_spoken, [line] as Array[String], "%s: the base line first" % planet)
		_quiet()
		_settle()
		assert_eq(_spoken.size(), 2, "%s: then the tip" % planet)
		assert_string_contains(str(_spoken.back()), "Haul Bug")
		GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
		_quiet()
		_settle()
		assert_eq(_spoken.size(), 2, "%s: neither comes again after a load" % planet)
		assert_eq(str(director.guide.task_again(card).get("text", "")), line, "asked for the task, he names the hexes")
		world.free()


## In the language file, or in a file whose words go in there at the merge (docs/LOCALIZATION.md).
func test_every_line_is_translated() -> void:
	var fresh: Dictionary = {}
	for f: String in DirAccess.get_files_at(NEW_WORDS):
		if f.ends_with(".json"):
			fresh.merge(Economy.read_json(NEW_WORDS + f))
	for l: String in LANGS:
		var book: Translation = load("res://locale/%s.po" % l)
		for planet: String in PLANETS:
			var file: Dictionary = PlanetFiles.read(planet, "base_lines.json")
			for key: String in file:
				if key == "_doc":
					continue
				for moment: String in file[key]:
					var line: String = str(file[key][moment])
					var out: String = str(book.get_message(line))
					if out == "":
						out = str((fresh.get(line, {}) as Dictionary).get(l, ""))
					assert_ne(out, "", "%s: %s" % [l, line])
					assert_ne(out, line, "%s: still English" % l)
