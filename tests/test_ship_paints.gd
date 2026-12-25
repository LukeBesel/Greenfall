extends GutTest
## The six paints and three trims the later planets open (data/ship_style.json, unlock {planet, clean}):
## each opens on its planet and not before, is on the ship that stands and on the one that flies, and is
## still worn after a load and on another world. The Locker has room for all of them in every language.

const WORDS := "res://tools/words/new/playtest-ship-paints.json"  # until the merge moves them into locale/
const LANGS: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]

var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _districts: Dictionary
var _currencies: Dictionary
var _orbit: Dictionary
var _profile: Dictionary
var _persist: bool
var _reduced: bool
var _locale: String
var _size: Vector2i
var _factor: float
var _said: Array[String] = []


class QuietWorld extends Node3D:
	var launching := false
	var patch: Node3D
	var orbit: SliceOrbit
	var interactables: Node


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_world = GameState.world
	_districts = GameState.districts
	_currencies = GameState.currencies
	_orbit = GameState.orbit
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	_reduced = Settings.reduced_motion
	_locale = TranslationServer.get_locale()
	_size = get_tree().root.size
	_factor = get_tree().root.content_scale_factor
	GameState.flags = {"locker_owned": true}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.orbit = {}
	GameState.currencies = {"parts": BigNum.from_float(0)}
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Settings.reduced_motion = true
	TranslationServer.set_locale("en")
	_said.clear()


func after_each() -> void:
	get_tree().paused = false
	get_tree().root.size = _size
	get_tree().root.content_scale_factor = _factor
	TranslationServer.set_locale(_locale)
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	GameState.districts = _districts
	GameState.currencies = _currencies
	GameState.orbit = _orbit
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	Settings.reduced_motion = _reduced


func _clean(planet: String, share: float) -> void:
	(Homeward.state()["pct"] as Dictionary)[planet] = share


## [slot, look] for every look a planet opens.
func _new_looks() -> Array:
	var out: Array = []
	for slot: String in ShipStyle.SLOTS:
		for it: Dictionary in ShipStyle.items(slot):
			if (it["unlock"] as Dictionary).has("planet"):
				out.append([slot, it])
	return out


func _open_all() -> void:
	Homeward.state()["drive"] = 5
	for planet: String in ["ochre", "tidewell", "rime", "anvil"]:
		_clean(planet, 1.0)


## The colour on the hull's own surface, not only in the ship's table of materials.
func _coat(ship: ShipModel, surface: String) -> Color:
	var hull: MeshInstance3D = ship.find_child("hull_rear", true, false)
	for i: int in hull.mesh.get_surface_count():
		if hull.mesh.surface_get_material(i).resource_name == surface:
			return (hull.get_surface_override_material(i) as ShaderMaterial).get_shader_parameter("paint_color")
	return Color.TRANSPARENT


func test_each_look_opens_on_its_own_planet_and_not_before() -> void:
	var counts := {"paints": 0, "trims": 0, "glows": 0}
	var planets := {}
	for pair: Array in _new_looks():
		var slot: String = pair[0]
		var it: Dictionary = pair[1]
		var id := str(it["id"])
		var home := str(it["unlock"]["planet"])
		var need := float(it["unlock"]["clean"])
		counts[slot] += 1
		planets[home] = true
		assert_between(need, 0.01, 0.5, id + " comes while the planet is still being cleaned")
		# Every other planet spotless, and its own a hair short of the mark.
		for planet: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
			_clean(planet, 1.0)
		_clean(home, 0.0)
		assert_false(ShipStyle.listed(slot, id), id + " on arrival")
		_clean(home, need - 0.0001)
		assert_false(ShipStyle.unlocked(slot, id), id + " just before")
		assert_false(ShipStyle.listed(slot, id), id + " stays hidden just before")
		assert_false(ShipStyle.wear(slot, id), id + " cannot be worn just before")
		assert_false(ShipStyle.buy(slot, id), id + " is not for sale")
		_clean(home, need)
		assert_true(ShipStyle.unlocked(slot, id), id + " open")
		assert_true(ShipStyle.listed(slot, id), id + " in the list")
		GameState.flags["locker_owned"] = false
		assert_false(ShipStyle.unlocked(slot, id), id + " needs a Locker")
		GameState.flags["locker_owned"] = true
		assert_true(ShipStyle.wear(slot, id))
		assert_eq(ShipStyle.worn(slot), id)
	assert_eq(counts, {"paints": 6, "trims": 3, "glows": 0})
	assert_eq(planets.size(), 4, "every later planet has some")


func test_no_two_looks_of_a_list_can_be_mixed_up() -> void:
	for slot: String in ShipStyle.SLOTS:
		var ids := {}
		var all: Array = ShipStyle.items(slot)
		for i: int in all.size():
			ids[all[i]["id"]] = true
			var a := Color.html(str(all[i]["color"]))
			for j: int in i:
				var b := Color.html(str(all[j]["color"]))
				assert_gt(Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length(), 0.14, "%s and %s" % [all[i]["name"], all[j]["name"]])
		assert_eq(ids.size(), all.size(), slot + ": every id once")
		assert_eq(ShipStyle.items(slot)[0]["unlock"], {}, slot + ": a new ship wears the first, a free one")


func test_each_look_is_on_the_ship_that_stands_and_on_the_one_that_flies() -> void:
	_open_all()
	var hop: HubHop = add_child_autofree(HubHop.new())
	var standing: ShipModel = hop.park(Transform3D.IDENTITY, ShipTiers.look())
	for pair: Array in _new_looks():
		var slot: String = pair[0]
		var id := str(pair[1]["id"])
		var surface := "paint" if slot == "paints" else "accent"
		var want := Color.html(str(pair[1]["color"]))
		assert_ne(_coat(standing, surface), want, id + " not yet")
		assert_true(ShipStyle.wear(slot, id))
		assert_same(hop.park(Transform3D.IDENTITY, ShipTiers.look()), standing)
		assert_eq(_coat(standing, surface), want, id + " on the pad")
		# The loading flight and the system map build theirs this way.
		var portrait: ShipModel = autofree(ShipModel.for_display(-1, 1.0))
		assert_eq(_coat(portrait, surface), want, id + " in the loading flight")
	# Painted and boarded before the pad looked again: the film still has the new coat.
	ShipStyle.wear("paints", "tidewell_wet")
	ShipStyle.wear("trims", "rime_aurora")
	var flying := hop._take_parked()
	assert_eq(_coat(flying, "paint"), ShipStyle.paint_color())
	assert_eq(_coat(flying, "accent"), ShipStyle.trim_color())
	assert_eq(ShipStyle.paint_color(), Color.html(str(ShipStyle.item("paints", "tidewell_wet")["color"])))


func test_a_new_paint_stays_after_a_load_and_on_another_world() -> void:
	_clean("tidewell", 0.05)
	_clean("rime", 0.08)
	assert_true(ShipStyle.wear("paints", "tidewell_wet"))
	assert_true(ShipStyle.wear("trims", "rime_aurora"))
	var save: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var profile: Dictionary = JSON.parse_string(JSON.stringify(CradleMode.to_dict()))
	GameState.flags = {}
	CradleMode.profile = CradleMode.from_dict(profile)
	GameState.from_dict(save)
	assert_eq(ShipStyle.worn("paints"), "tidewell_wet")
	assert_eq(ShipStyle.worn("trims"), "rime_aurora")
	assert_true(ShipStyle.unlocked("paints", "tidewell_wet"))
	assert_true(ShipStyle.unlocked("trims", "rime_aurora"))
	assert_false(ShipStyle.unlocked("paints", "tidewell_kelp"), "a load opens nothing by itself")
	# Off to another planet, whose own save knows nothing of it.
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	GameState.flags = {}
	CradleMode.restore_locker()
	assert_eq(ShipStyle.worn("paints"), "tidewell_wet")
	assert_eq(ShipStyle.paint_color(), Color.html("#2b7d94"))
	assert_true(ShipStyle.unlocked("trims", "rime_aurora"))


## What a version without these looks does with a save that wears one. It asks the same questions, so a
## name nobody knows yet stands in for them.
func test_a_look_this_version_does_not_know_is_kept_and_the_ship_wears_its_own_colours() -> void:
	Homeward.state()["drive"] = 5
	GameState.flags["ship_style"] = {"paint": "planet_six", "trim": "planet_six"}
	assert_eq(ShipStyle.paint_color(), ShipStyle.DEFAULTS["paints"])
	assert_eq(ShipStyle.trim_color(), ShipStyle.DEFAULTS["trims"])
	assert_false(ShipStyle.unlocked("paints", "planet_six"))
	assert_eq(ShipStyle.price("paints", "planet_six"), {})
	var ship: ShipModel = autofree(ShipModel.for_display(5))
	assert_eq(_coat(ship, "paint"), ShipStyle.DEFAULTS["paints"])
	var rows: Array = LockerEditors.ship_rows(null)
	assert_gt(rows.size(), 6)
	assert_true(rows.filter(func(r: Dictionary) -> bool: return str(r["cat"]) == "paints" and str(r["state"]) == "busy").is_empty())
	var save: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.from_dict(save)
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	GameState.flags = {}
	CradleMode.restore_locker()
	assert_eq(ShipStyle.worn("paints"), "planet_six", "the newer version finds it again")
	assert_true(ShipStyle.wear("paints", "sunset"), "and another can be chosen")


func test_a_rule_this_version_does_not_know_stays_shut() -> void:
	ShipStyle.cfg()["paints"].append({"id": "odd", "name": "Odd", "color": "#123456", "unlock": {"moon": 3}})
	assert_false(ShipStyle.unlocked("paints", "odd"))
	assert_false(ShipStyle.listed("paints", "odd"))
	ShipStyle.cfg()["paints"][-1]["unlock"] = {"planet": "nowhere", "clean": 0.05}
	assert_false(ShipStyle.unlocked("paints", "odd"))
	_open_all()
	assert_eq(ShipStyle.more_text("paints"), "", "nothing to say about a planet that is not there")
	ShipStyle.cfg()["paints"].pop_back()


func test_the_radio_says_once_what_a_planet_opened() -> void:
	Homeward.make_planet_world(4)
	CradleMode.profile["current"] = 1
	var world: QuietWorld = add_child_autofree(QuietWorld.new())
	var d := HomewardDirector.new()
	d.world = world
	d.set_process(false)
	world.add_child(d)
	d._busy = true  # the story waits; only the survey is looked at
	var hear := func(text: String, _kind: String) -> void: _said.append(text)
	EventBus.toast.connect(hear)
	var line := "New at the Locker for your rocket: %s."
	d.record_survey(0.03)
	assert_false(_said.any(func(s: String) -> bool: return s.begins_with("New at the Locker")))
	d.record_survey(0.041)
	d.record_survey(0.041)
	d.record_survey(0.05)
	assert_eq(_said.count(line % "Rust, on Purpose"), 1)
	GameState.flags["locker_owned"] = false
	d.record_survey(0.13)
	assert_false(line % "Still Hot" in _said, "no word about a Locker nobody has")
	EventBus.toast.disconnect(hear)
	GameState.flags["locker_owned"] = true
	assert_true(ShipStyle.unlocked("trims", "anvil_ember"), "it is there once a Locker stands")
	assert_eq(ShipStyle.opened_line(4, 0.0, 1.0), line % "Rust, on Purpose · Very Clean Soot · Still Hot")
	assert_eq(ShipStyle.opened_line(4, 1.0, 1.0), "")
	assert_eq(ShipStyle.opened_line(0, 0.0, 1.0), "", "Verdance opens none")


func test_the_line_under_the_list_says_how_to_get_the_next_one() -> void:
	assert_eq(ShipStyle.more_text("paints"), "A better rocket brings more looks.")
	Homeward.state()["drive"] = 5
	assert_eq(ShipStyle.more_text("paints"), "Every planet has a color of its own for your rocket.")
	assert_eq(ShipStyle.more_text("glows"), "")
	Homeward.make_planet_world(1)
	assert_eq(ShipStyle.more_text("paints"), "Clean 5% of Ochre for the next look.")
	assert_eq(ShipStyle.more_text("trims"), "Clean 15% of Ochre for the next look.")
	_clean("ochre", 0.2)
	assert_eq(ShipStyle.more_text("trims"), "Every planet has a color of its own for your rocket.")
	DevHooks.args["close-planets"] = true
	assert_eq(ShipStyle.more_text("trims"), "", "a release without the other planets promises nothing")
	DevHooks.args.erase("close-planets")
	_open_all()
	assert_eq(ShipStyle.more_text("paints"), "")


func _locker() -> CanvasLayer:
	YardBuilds.mark_built("locker")
	var cl := LockerPanel.open_overlay(null)
	return cl


func _ship_list(cl: CanvasLayer) -> ListDetail:
	var lp := cl.find_children("*", "LockerPanel", true, false)[0] as LockerPanel
	lp.set_editing("rocket")
	return (lp._editor as LockerEditors.ShipEditor)._ld


func _in_view(ld: ListDetail, c: Control) -> bool:
	var page := (ld._list.get_parent() as ScrollContainer).get_global_rect()
	var r := c.get_global_rect()
	return r.position.y >= page.position.y - 1.0 and r.end.y <= page.end.y + 1.0


func test_a_controller_reaches_all_twelve_and_the_list_opens_at_the_worn_one() -> void:
	_open_all()
	_clean("anvil", 0.29)  # one still shut, so the line stands under the list
	Homeward.make_planet_world(4)
	ShipStyle.wear("paints", "anvil_rust")
	get_tree().root.size = Vector2i(1280, 720)
	get_tree().root.content_scale_factor = 1.5
	var cl := _locker()
	await wait_process_frames(4)
	var ld := _ship_list(cl)
	await wait_process_frames(6)
	assert_eq(ld._sel, "paints_anvil_rust")
	assert_true(_in_view(ld, ld._rows["paints_anvil_rust"]), "the worn paint is on the page when the Locker opens")
	assert_eq(ld._rows.size(), 11)
	var at: Control = ld._rows["paints_pearl"]
	at.grab_focus()
	await wait_process_frames(2)
	var seen: Array[String] = [ld._sel]
	for i: int in 10:
		at = at.find_valid_focus_neighbor(SIDE_BOTTOM)
		if at == null:
			break
		at.grab_focus()
		await wait_process_frames(2)
		seen.append(ld._sel)
		assert_true(_in_view(ld, at), ld._sel + " scrolls into view")
	assert_eq(seen, Array(ld._rows.keys(), TYPE_STRING, "", null), "every row, in order")
	var foot := ld._list.get_child(-1) as Label
	assert_not_null(foot)
	if foot:
		assert_eq(foot.text, "Clean 30% of Anvil for the next look.")
		assert_true(_in_view(ld, foot), "the line under the last row comes with it")
	cl.free()


func test_the_names_are_translated_and_fit_their_rows_in_every_language() -> void:
	_open_all()
	var added: Array[Translation] = []
	if FileAccess.file_exists(WORDS):
		var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WORDS))
		for lang: String in LANGS:
			var t := Translation.new()
			t.locale = lang
			for en: String in words:
				t.add_message(en, str(words[en][lang]))
			TranslationServer.add_translation(t)
			added.append(t)
	get_tree().root.size = Vector2i(1280, 720)
	get_tree().root.content_scale_factor = 1.5
	var cl := _locker()
	await wait_process_frames(4)
	var ld := _ship_list(cl)
	for lang: String in LANGS:
		TranslationServer.set_locale(lang)
		for text: String in ["New at the Locker for your rocket: %s.", "Clean {pct}% of {planet} for the next look.", "Every planet has a color of its own for your rocket."]:
			assert_ne(tr(text), text, lang)
		for slot: String in ["paints", "trims"]:
			ld.set_category(slot)
			ld.refresh(true)
			await wait_process_frames(4)
			assert_eq(ld._rows.size(), ShipStyle.items(slot).size())
			for it: Dictionary in ShipStyle.items(slot):
				if not (it["unlock"] as Dictionary).has("planet"):
					continue
				var row: Button = ld._rows["%s_%s" % [slot, it["id"]]]
				var nm: Label = (row.get_meta("parts") as Array)[1]
				assert_ne(nm.text, str(it["name"]), "%s: %s" % [lang, it["name"]])
				if nm.autowrap_mode == TextServer.AUTOWRAP_OFF:
					var wide: float = nm.get_theme_font("font").get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nm.get_theme_font_size("font_size")).x
					assert_lte(wide, nm.size.x + 1.0, "%s: %s is not cut" % [lang, nm.text])
				else:
					assert_lte(nm.get_line_count(), 2, "%s: %s on two lines" % [lang, nm.text])
					assert_gte(row.size.y, nm.get_combined_minimum_size().y, "%s: %s has room" % [lang, nm.text])
	cl.free()
	for t: Translation in added:
		TranslationServer.remove_translation(t)
