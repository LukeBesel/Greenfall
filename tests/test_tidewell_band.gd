extends GutTest
## The harbour band at North Quay (planet/planets/tidewell/tide_band.gd) on a small round island: it is
## laid out where Lumi can walk, played with E from the first flag to the whole band, kept over a save
## and paid once. How it looks and sounds in the game is not tested here.

const PlanetSynth := preload("res://audio/planet_synth.gd")
const Band := preload("res://planet/planets/tidewell/tide_band.gd")
const Player := preload("res://planet/planets/tidewell/tide_band_player.gd")
const Props := preload("res://planet/planets/tidewell/tide_band_props.gd")
const PATH: String = "res://planet/planets/tidewell/tide_band.json"

var _old: Array
var _said: Array[String] = []


## The world's own screens (the map, the pause menu), and a paper that only remembers what it was given.
class Screens extends Node:
	var up: bool = false

	func any_screen_open() -> bool:
		return up

	func set_input(_on: bool) -> void:
		pass


class Paper extends DocumentView:
	var shown: Array[Dictionary] = []

	func show_doc(doc: Dictionary) -> void:
		shown.append(doc)


## The game round the band: only what it asks for.
class World:
	extends Node3D
	var field: SphereField
	var interactables := Interactables.new()
	var patch := Node3D.new()
	var orbit: Screens
	var doc_view: DocumentView
	var screen: bool = false  # the map, a menu or a letter is open

	func _init() -> void:
		add_child(interactables)
		add_child(patch)

	func any_screen_open() -> bool:
		return screen


## The mail round, as far as the band asks it.
class Mail:
	extends Node3D
	var boat := Boat.new()

	func _init() -> void:
		add_child(boat)


class Boat:
	extends Node3D
	var aboard: bool = false


## A race that is on, without a course.
class Race:
	extends Races

	func _ready() -> void:
		set_process(false)
		set_physics_process(false)

	func _exit_tree() -> void:
		pass


## A band whose base is the middle of a small island.
class Quay:
	extends "res://planet/planets/tidewell/tide_band.gd"
	var here: bool = true
	var region: PackedInt32Array
	var yard: PackedInt32Array

	func _is_here() -> bool:
		return here

	func _settled() -> bool:
		return true

	func _region() -> PackedInt32Array:
		return region

	func _pad() -> Vector3:
		return _field().hex_center(yard[0])

	func _on_pad(c: int) -> bool:
		return yard.has(c)

	func _taken() -> Dictionary:
		return {}


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, GameState.currencies]
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	_said.clear()
	EventBus.toast.connect(_hear)


func after_each() -> void:
	EventBus.toast.disconnect(_hear)
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	GameState.currencies = _old[2]


func _hear(text: String, _kind: String) -> void:
	_said.append(text)


## An island `rings` hexes wide each way, all of it under trash but the pad in the middle.
func _island(rings: int) -> World:
	var grid := SphereGrid.for_freq(24, GlobeSpec.HEX_M)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(5)
	var mid: int = grid.cell_at(Vector3.UP)
	for c: int in grid.cells_around(mid, rings):
		cells.state[c] = 0
	for c: int in grid.cells_around(mid, 1):
		cells.state[c] = 1
		cells.junk[c] = 0.0
	var w := World.new()
	w.field = SphereField.new(grid, SphereTerrain.new(grid, 7), cells, 7)
	add_child_autofree(w)
	return w


## The band on it, laid out and standing (by hand, so that no frame gets in between).
func _band(w: World) -> Quay:
	var band := Quay.new()
	var mid: int = w.field.grid.cell_at(Vector3.UP)
	band.region = PackedInt32Array(w.field.grid.cells_around(mid, 6))
	band.yard = PackedInt32Array([mid] + Array(w.field.grid.cells_around(mid, 1)).filter(func(c: int) -> bool: return c != mid))
	band.set_process(false)
	w.add_child(band)
	band.set_process(false)
	band.player.set_process(false)
	await band._arrive()
	return band


func _clean(w: World, place: Array) -> void:
	w.field.hex_clean[int(place[3])] = 1


## Lumi walks up to a thing and presses E.
func _press(w: World, at: Vector3) -> bool:
	w.patch.global_position = at
	return w.interactables.try_use(at)


## The game is saved and loaded: numbers come back as floats.
func _save_and_load() -> void:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))


func _find_all(w: World, band: Quay) -> void:
	for k: int in band._finds.keys():
		_clean(w, Band.peek()["spots"][k])
		assert_true(_press(w, (band._finds[k] as Node3D).global_position), "instrument %d" % k)


func test_the_stage_is_on_the_shore_and_the_instruments_lie_where_he_can_walk() -> void:
	var w := _island(4)
	var band: Quay = await _band(w)
	var st: Dictionary = Band.peek()
	assert_true(st.has("stage"), "there is room on a round island")
	if not st.has("stage"):
		return
	var stage: int = int(st["stage"][3])
	assert_true(Band._by_water(w.field, stage), "at the water's edge")
	assert_false(w.field.is_water(stage))
	assert_false(band.yard.has(stage), "not on the pad")
	assert_eq((st["spots"] as Array).size(), 5)
	var region: Dictionary = {}
	for c: int in band.region:
		region[c] = true
	var ways: Dictionary = Band._ways(w.field, region, [stage] as Array[int])
	var hexes: Dictionary = {}
	for place: Array in st["spots"]:
		var c: int = int(place[3])
		hexes[c] = true
		assert_true(ways.has(c), "over dry land from the stage")
		assert_false(band.yard.has(c))
		assert_false(w.field.is_clean(c), "under trash")
		var m: float = Band._point(place).distance_to(Band._point(st["stage"]))
		assert_between(m, 12.0, 80.0)
	assert_eq(hexes.size(), 5, "each in a hex of its own")
	assert_does_not_have(hexes.keys(), stage)
	assert_eq(Band.listed("got").size(), 0)


func test_it_is_played_with_e_from_the_first_flag_to_the_whole_band() -> void:
	var w := _island(4)
	var band: Quay = await _band(w)
	assert_eq(band._finds.size(), 5)
	for k: int in band._finds.keys():
		var root: Node3D = band._finds[k]
		assert_not_null(root.get_node_or_null("Flag"), "a flag shows over the trash")
		assert_false((root.get_node("Thing") as Node3D).visible, "the trash is still on it")
		assert_false(_press(w, root.global_position), "nothing to pick up before the hex is clean")
	assert_eq(Band.carried().size(), 0)
	_find_all(w, band)
	assert_eq(Band.carried().size(), 5, "all of them at once, if he likes")
	assert_eq(band._finds.size(), 0)
	assert_not_null(band._pile, "they are seen on his head")
	var stand: Vector3 = band._stand.global_position
	assert_false(_press(w, stand), "the stage lies under trash too")
	_clean(w, Band.peek()["stage"])
	for n: int in 5:
		assert_eq(Band.listed("set").size(), n)
		assert_true(w.interactables.prompt(stand).begins_with("E   "), "the HUD puts the player's own key there")
		assert_true(_press(w, stand))
		assert_true(band.player.is_playing(), "each one joins the tune")
		assert_eq((band.player.parts as Array).size(), n + 1)
	assert_true(Band.whole())
	assert_null(band._pile, "his head is free again")
	assert_not_null(band._lights, "the bunting hangs")
	var gift: Dictionary = band.cfg["reward"]
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(gift["cubes"]), 0.5)
	assert_almost_eq(GameState.get_currency("parts").to_float(), float(gift["parts"]), 0.5)
	# From now on E asks for a tune, or for quiet. Nothing is paid again.
	assert_true(_press(w, stand))
	assert_false(band.player.is_playing(), "it rests when asked")
	assert_true(_press(w, stand))
	assert_true(band.player.is_playing())
	assert_eq(int(Band.peek()["tune"]), 1, "the other tune")
	band._finish()
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(gift["cubes"]), 0.5, "paid once")
	assert_almost_eq(GameState.get_currency("parts").to_float(), float(gift["parts"]), 0.5)
	band.player.stop()


func test_a_save_in_the_middle_goes_on_where_it_was() -> void:
	var w := _island(4)
	var band: Quay = await _band(w)
	_clean(w, Band.peek()["stage"])
	for k: int in [3, 0]:
		_clean(w, Band.peek()["spots"][k])
		assert_true(_press(w, (band._finds[k] as Node3D).global_position))
	assert_true(_press(w, band._stand.global_position))
	assert_eq(Band.listed("set"), [3] as Array[int])
	var stage: Array = (Band.peek()["stage"] as Array).duplicate()
	_save_and_load()

	var again := _island(4)
	var back: Quay = await _band(again)
	assert_almost_eq(Band._point(Band.peek()["stage"]).distance_to(Band._point(stage)), 0.0, 0.01, "the same place")
	assert_eq(Band.listed("set"), [3] as Array[int])
	assert_eq(Band.carried(), [0] as Array[int], "still on his head")
	assert_not_null(back._pile)
	assert_eq(back._finds.keys(), [1, 2, 4], "the others still lie there")
	assert_eq(back._seats[3].get_child_count(), 1, "the bottles hang")
	assert_eq(back._seats[0].get_child_count(), 0)
	_clean(again, Band.peek()["stage"])
	_find_all(again, back)
	for n: int in 4:
		assert_true(_press(again, back._stand.global_position))
	assert_true(Band.whole(), "and it can be finished")
	back.player.stop()


func test_a_finished_band_is_there_after_loading_and_pays_nothing_more() -> void:
	var w := _island(4)
	var band: Quay = await _band(w)
	_clean(w, Band.peek()["stage"])
	_find_all(w, band)
	for n: int in 5:
		_press(w, band._stand.global_position)
	band.player.stop()
	assert_true(Band.whole())
	assert_true(_press(w, band._chair.global_position), "the deck chair can be turned round")
	assert_true(band._is_turned())
	_save_and_load()
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}

	var again := _island(4)
	var back: Quay = await _band(again)
	_clean(again, Band.peek()["stage"])
	assert_not_null(back._lights)
	assert_not_null(back._gull, "the gull kept its seat")
	assert_almost_eq(back._chair.rotation.y, PI, 0.001)
	for seat: Node3D in back._seats:
		assert_eq(seat.get_child_count(), 1)
	back._look_about()
	_press(again, back._stand.global_position)
	back._finish()
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	assert_eq(GameState.get_currency("parts").to_float(), 0.0)
	back.player.stop()


## A save whose globe was built anew points at hexes that are elsewhere now.
func test_places_that_do_not_fit_the_globe_are_laid_out_again_and_nothing_found_is_lost() -> void:
	GameState.flags[Band.KEY] = {"stage": [0.0, -300.0, 0.0, 999999.0], "spots": [], "got": [0.0, 1.0], "set": [1.0], "paid": false}
	var w := _island(4)
	var band: Quay = await _band(w)
	assert_true(Band._fits(w.field, Band.peek()["stage"]))
	assert_eq(Band.listed("set"), [1] as Array[int])
	assert_eq(Band.carried(), [0] as Array[int])
	assert_eq(band._finds.keys(), [2, 3, 4])


func test_flying_off_takes_it_down_and_coming_back_puts_it_up() -> void:
	var w := _island(4)
	var band: Quay = await _band(w)
	_clean(w, Band.peek()["spots"][2])
	_press(w, (band._finds[2] as Node3D).global_position)
	assert_gt(w.interactables.count(), 0)
	band._leave()
	assert_eq(w.interactables.count(), 0, "no E is left behind")
	assert_null(band._pile)
	assert_false(Audio._hush_by.has(Player.HUSH))
	await band._arrive()
	assert_eq(Band.carried(), [2] as Array[int])
	assert_not_null(band._pile, "and it is on his head again")
	assert_eq(band._finds.size(), 4)


func test_a_small_island_asks_for_less_and_a_tiny_one_for_nothing() -> void:
	var w := _island(2)
	var band: Quay = await _band(w)
	if Band.peek().has("stage"):
		var lie: int = (Band.peek()["spots"] as Array).size()
		assert_between(lie, Band.LEAST, 5)
		assert_eq(Band.listed("set").size(), 5 - lie, "the rest never left their hooks")
		_clean(w, Band.peek()["stage"])
		_find_all(w, band)
		for n: int in lie:
			assert_true(_press(w, band._stand.global_position))
		assert_true(Band.whole())
		band.player.stop()
	else:
		assert_true(band._no_room)
	GameState.flags = {}
	var tiny := _island(1)
	var none: Quay = await _band(tiny)
	assert_true(none._no_room, "nothing but the pad: no band")
	assert_false(Band.peek().has("stage"))
	assert_eq(tiny.interactables.count(), 0)


func test_he_is_told_once_what_stands_there() -> void:
	var w := _island(4)
	var band: Quay = await _band(w)
	w.patch.global_position = band._at.origin * 1.2
	band._look_about()
	assert_eq(_said.size(), 0, "not from far away")
	w.patch.global_position = band._at.origin
	band._look_about()
	band._look_about()
	assert_eq(_said, [Band.Words.seen(true)] as Array[String])


func test_the_whole_band_plays_when_he_comes_by_and_stops_when_he_walks_off() -> void:
	var w := _island(4)
	var band: Quay = await _band(w)
	_clean(w, Band.peek()["stage"])
	_find_all(w, band)
	for n: int in 5:
		_press(w, band._stand.global_position)
	band.player.stop()
	band._rest = 0.0
	w.patch.global_position = band._at.origin
	if band._may_start():
		band._look_about()
		assert_true(band.player.is_playing(), "by itself")
		assert_true(Audio._hush_by.has(Player.HUSH), "the score makes room")
	else:
		band._play()
	w.patch.global_position = band._at.origin * 1.3
	band._look_about()
	assert_false(band.player.is_playing())
	assert_false(Audio._hush_by.has(Player.HUSH), "and comes back")
	assert_gt(band._rest, 0.0, "not again at once")


## A whole band with Lumi beside it.
func _whole_band(w: World) -> Quay:
	var band: Quay = await _band(w)
	_clean(w, Band.peek()["stage"])
	_find_all(w, band)
	for n: int in 5:
		_press(w, band._stand.global_position)
	band.player.stop()
	band._rest = 0.0
	w.patch.global_position = band._at.origin
	return band


func test_it_does_not_start_over_a_film_a_race_or_a_screen_and_stops_for_the_first_two() -> void:
	var w := _island(4)
	var band: Quay = await _whole_band(w)
	assert_true(Band.whole())
	assert_false(band._is_held())
	assert_false(band._is_covered())
	w.screen = true
	assert_true(band._is_covered(), "the map is open")
	assert_false(band._may_start())
	band._look_about()
	assert_false(band.player.is_playing())
	band._play(2)
	band._look_about()
	assert_true(band.player.is_playing(), "a tune he asked for plays on behind a letter")
	band.player.stop()
	band._rest = 0.0
	w.screen = false
	var film := Node.new()
	film.add_to_group(StoryScene.FILMS)
	var race := Race.new()
	race.name = "Races"
	race.run = {"phase": "race"}
	for other: Node in [film, race]:
		band._play(2)
		assert_true(band.player.is_playing())
		w.add_child(other)
		assert_true(band._is_held(), str(other.name))
		assert_false(band._may_start(), str(other.name))
		band._look_about()
		assert_false(band.player.is_playing(), "it stops")
		assert_false(Audio._hush_by.has(Player.HUSH), "and leaves the music alone")
		band._rest = 0.0
		band._look_about()
		assert_false(band.player.is_playing(), "and does not begin again")
		other.free()
		assert_false(band._is_held())


func test_aboard_the_mail_boat_e_is_for_the_boat() -> void:
	var w := _island(4)
	var band: Quay = await _band(w)
	var mail := Mail.new()
	w.add_child(mail)
	band.mail = mail
	_clean(w, Band.peek()["stage"])
	_clean(w, Band.peek()["spots"][0])
	var there: Vector3 = (band._finds[0] as Node3D).global_position
	mail.boat.aboard = true
	assert_eq(w.interactables.prompt(there), "")
	assert_eq(w.interactables.prompt(band._stand.global_position), "")
	assert_false(_press(w, there))
	mail.boat.aboard = false
	assert_true(_press(w, there), "on foot again")
	assert_true(_press(w, band._stand.global_position))
	assert_eq(Band.listed("set"), [0] as Array[int])
	band.player.stop()


## The letter comes a second after E. If a film has the screen by then, it waits for the film's end.
func test_the_letter_on_the_chair_does_not_open_over_a_film() -> void:
	var w := _island(4)
	var band: Quay = await _whole_band(w)
	var paper: Paper = autofree(Paper.new())
	w.doc_view = paper
	var film := Node.new()
	film.add_to_group(StoryScene.FILMS)
	w.add_child(film)
	Band.state()["chair"] = true
	band._turning = true
	band._chair_turned()
	await wait_seconds(0.3)
	assert_eq(paper.shown.size(), 0, "not over the film")
	assert_eq(_said.count(Band.Words.gull()), 0)
	film.free()
	await wait_until(func() -> bool: return paper.shown.size() == 1, 2.0)
	assert_eq(paper.shown.size(), 1, "it comes after it")
	assert_false(band._turning)
	assert_not_null(band._gull)


## A globe built anew with room for fewer: what hung there from the start may have been the last one
## missing. He gets the reward when he comes by, once.
func test_a_band_that_became_whole_without_him_still_pays_once() -> void:
	var w := _island(4)
	var band: Quay = await _band(w)
	_clean(w, Band.peek()["stage"])
	for k: int in 5:
		Band._add("got", k)
		Band._add("set", k)
	w.patch.global_position = band._at.origin
	band._rest = 0.0
	if not band._may_start():
		pass_test("a voice is speaking in this run")
		return
	band._look_about()
	var gift: Dictionary = band.cfg["reward"]
	assert_almost_eq(GameState.get_currency("parts").to_float(), float(gift["parts"]), 0.5)
	band.player.stop()
	band._rest = 0.0
	band._look_about()
	assert_almost_eq(GameState.get_currency("parts").to_float(), float(gift["parts"]), 0.5, "once")
	band.player.stop()


func test_every_instrument_has_a_part_in_both_tunes_and_a_sample_the_game_makes() -> void:
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	assert_eq((cfg["tunes"] as Array).size(), 2)
	var made: Array = PlanetSynth.NEEDS["groove"] + PlanetSynth.NEEDS["tidewell"]
	for v: Array in cfg["voices"]:
		assert_has(made, str(v[0]))
	for d: String in cfg["drums"]:
		assert_has(made, d)
	assert_eq((cfg["voices"] as Array).size(), Props.COUNT)
	for tune: Dictionary in cfg["tunes"]:
		var heard: Dictionary = {}
		var last: float = 0.0
		for n: Array in Player.score(tune):
			heard[int(n[1])] = true
			assert_true(float(n[0]) >= last, "in order")
			last = float(n[0])
			assert_between(int(n[2]), 30, 96)
		assert_lt(last, Player.length(tune), str(tune["name"]))
		assert_eq(heard.size(), Props.COUNT, str(tune["name"]))


func test_only_the_parts_that_are_back_sound_and_the_tune_ends() -> void:
	var p: Node3D = Player.new()
	p.cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	add_child_autofree(p)
	p.set_process(false)
	var struck: Dictionary = {}
	var ends: Array[int] = [0]
	p.struck.connect(func(k: int) -> void: struck[k] = int(struck.get(k, 0)) + 1)
	p.ended.connect(func() -> void: ends[0] += 1)
	p.play(0, [2, 4] as Array[int], 2)
	assert_true(Audio._hush_by.has(Player.HUSH))
	for step: int in 2000:
		if not p.is_playing():
			break
		p._process(0.05)
	assert_false(p.is_playing())
	assert_eq(ends[0], 1)
	var keys: Array = struck.keys()
	keys.sort()
	assert_eq(keys, [2, 4])
	assert_eq(int(struck[4]), 2 * (p.cfg["tunes"][0]["melody"] as Array).size(), "both passes, no note lost")
	assert_false(Audio._hush_by.has(Player.HUSH))


func test_the_props_can_be_made() -> void:
	for k: int in Props.COUNT:
		for made: Node3D in [Props.instrument(k), Props.post(k), Props.ropes(k), Props.flag(k)]:
			assert_gt(made.get_child_count(), 0)
			for part: Node in made.find_children("*", "GeometryInstance3D", true, false):
				assert_gt((part as GeometryInstance3D).visibility_range_end, 0.0, "nothing is drawn from everywhere")
			made.free()
	for made: Node3D in [Props.stand(), Props.chair(), Props.gull(true), Props.bunting(PackedVector3Array([Vector3.ZERO, Vector3(1.5, 0, 0)]))]:
		assert_not_null(made)
		made.free()


## The map's key just after E: the chair takes a second to turn, and its letter opened on top of the map.
func test_the_letter_on_the_chair_waits_for_the_map_to_close() -> void:
	var w := _island(4)
	var band: Quay = await _band(w)
	_clean(w, Band.peek()["stage"])
	_find_all(w, band)
	for n: int in 5:
		_press(w, band._stand.global_position)
	band.player.stop()
	var paper: Paper = autofree(Paper.new())
	w.doc_view = paper
	w.orbit = autofree(Screens.new())
	assert_true(_press(w, band._chair.global_position))
	w.orbit.up = true
	await wait_seconds(2.0)
	assert_almost_eq(band._chair.rotation.y, PI, 0.001, "it is turned")
	assert_eq(paper.shown.size(), 0, "no letter on top of the map")
	w.orbit.up = false
	await wait_until(func() -> bool: return paper.shown.size() == 1, 2.0)
	assert_eq(paper.shown.size(), 1, "it comes after it")
	assert_not_null(band._gull, "and so does the gull")
	assert_false(band._turning)


## A sculpted animal brings its own coat along: without it the gull is one flat colour.
func test_the_gull_wears_its_feathers() -> void:
	for flying: bool in [false, true]:
		var bird: MultiMeshInstance3D = Props.gull(flying)
		var mesh: Mesh = bird.multimesh.mesh
		assert_not_null(mesh)
		if mesh.has_meta("col"):
			assert_eq((bird.material_override as ShaderMaterial).get_shader_parameter("skin_col"), mesh.get_meta("col"))
		else:
			pass_test("this gull has no coat of its own")
		bird.free()


## It stands beside the story: no card, no step and no share of the 100 % waits for it.
func test_nothing_waits_for_the_band() -> void:
	for file: String in ["route.json", "planet.json", "story.json"]:
		var text: String = FileAccess.get_file_as_string("res://data/planets/tidewell/" + file)
		assert_ne(text, "", file)
		assert_false(text.contains(Band.KEY), file)
	assert_true(FileAccess.get_file_as_string("res://planet/planets/tidewell/hooks.gd").contains("tide_band.gd"))
