extends GutTest
## O078: collect songs, paint and keepsakes before (or out of the order) the game would introduce
## them, and check that each first-use explanation fires exactly once (never zero, never twice),
## across a disk round trip (SaveManager.write_dict / read_dict) and a world change (LockerItems
## archive / restore), and that no tutorial step waits on something already done.
## Production calls only: Tunes, CdFinds, LumiStyle, Treasures, LockerItems, Once, Tutorial.

const LockerItems := preload("res://systems/locker_items.gd")
const SAVE := "user://o078_roundtrip.save"

var _saved: Dictionary
var _planet: String
var _toasts: Array = []
var _scoops: int = 0
var _upgrades: int = 0
var _prev_bar: Subtitles


func before_each() -> void:
	_saved = GameState.to_dict()
	GameState.new_game()
	_planet = PlanetCfg.current
	PlanetCfg.current = "verdance"
	_prev_bar = Subtitles.current
	_toasts.clear()
	_scoops = 0
	_upgrades = 0
	EventBus.toast.connect(_on_toast)
	EventBus.junk_scooped.connect(_on_scoop)
	EventBus.upgrade_bought.connect(_on_upgrade)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	EventBus.junk_scooped.disconnect(_on_scoop)
	EventBus.upgrade_bought.disconnect(_on_upgrade)
	GameState.from_dict(_saved)
	PlanetCfg.current = _planet
	Subtitles.current = _prev_bar
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _on_toast(text: String, kind: String) -> void:
	_toasts.append([text, kind])


func _on_scoop(_t: String, _p: Vector3) -> void:
	_scoops += 1


func _on_upgrade(_id: String, _l: int) -> void:
	_upgrades += 1


## Save to disk and load it back, as Continue does (JSON on disk: ints come back as floats).
func _reload() -> void:
	assert_true(SaveManager.write_dict(SAVE, GameState.to_dict()), "save written")
	var d: Dictionary = SaveManager.read_dict(SAVE)
	assert_false(d.is_empty(), "save read")
	GameState.from_dict(d)


func _count(a: Array, v: Variant) -> int:
	var n := 0
	for x: Variant in a:
		if x == v:
			n += 1
	return n


func _toasts_with(s: String) -> int:
	var n := 0
	for t: Array in _toasts:
		if s in str(t[0]):
			n += 1
	return n


# --- Songs -------------------------------------------------------------------------------

func test_first_cd_and_its_bonus_track_are_given_once_over_reloads() -> void:
	var first := Tunes.first_cd_id()
	if first == "":
		pending("no first CD file in this build")
		return
	var bonus := str(Tunes.first_cd_cfg().get("bonus_track", ""))
	assert_false(Tunes.first_cd_found())
	assert_false(Tunes.radio_open(), "new game: radio closed until a CD")
	assert_true(Tunes.find_first_cd(), "the first pickup is the discovery")
	assert_false(Tunes.find_first_cd(), "a second pickup (tween + _place_first race) is not")
	assert_true(Once.done("toast_first_cd"))
	assert_eq(int(GameState.stats.get("cds_found", 0)), 1, "Sunbaked counted once; the bonus track is not a pickup")
	_reload()
	Tunes.adopt_old_save()  # Continue (audio/music_hooks.gd _tunes_setup)
	Tunes.adopt_old_save()
	assert_false(Tunes.find_first_cd(), "still found after a disk round trip")
	var found: Array = Tunes.st()["found"]
	assert_eq(_count(found, first), 1)
	if Tunes.has_file(bonus):
		assert_eq(_count(found, bonus), 1, "bonus track owned exactly once")
	assert_eq(_toasts.size(), 0, "the first CD speaks through its card, not a toast")
	gut.p("found after first CD + 2 Continues: %s" % str(found))


func test_secret_cd_earned_before_the_first_cd_is_announced_once() -> void:
	if Tunes.first_cd_id() == "":
		pending("no first CD file in this build")
		return
	var secret := ""
	for s: Dictionary in Tunes.songs():
		if s.has("secret") and Tunes.has_file(str(s["id"])):
			secret = str(s["id"])
			break
	if secret == "":
		pending("no secret CD file in this build")
		return
	GameState.flags[str(Tunes.song(secret)["secret"])] = true  # the curiosity is solved first
	assert_true(Tunes.secret_earned(secret))
	assert_false(Tunes.grant(secret), "no secret CD before the first CD")
	Tunes.collect_secret_cds()
	assert_false(Tunes.is_found(secret))
	assert_string_contains(Tunes.secret_hint(secret), "landing pad", "the hint points at the first CD")
	_reload()
	Tunes.adopt_old_save()
	assert_false(Tunes.is_found(secret), "Continue does not grant it early either")
	assert_true(Tunes.find_first_cd())
	assert_true(Tunes.is_found(secret), "granted with the first CD")
	var announced := _toasts_with(Tunes.toast_text(secret))
	assert_eq(announced, 1, "its discovery line fires once, at the first CD")
	Tunes.collect_secret_cds()
	_reload()
	Tunes.adopt_old_save()
	Tunes.collect_secret_cds()
	assert_eq(_toasts_with(Tunes.toast_text(secret)), 1, "never again after reload")
	assert_eq(Tunes.secret_hint(secret), "", "hint retired")


func test_base_cd_taken_before_the_first_cd_keeps_the_first_cd_explanation() -> void:
	var cds: Array[Dictionary] = Treasures.cds("verdance")
	if cds.is_empty() or Tunes.first_cd_id() == "":
		pending("no CD files")
		return
	# Treasures._shown hides base CDs until the first CD: this order is reachable only from a
	# legacy save or --cds. It must still leave the first-CD discovery (and its card) intact.
	Tunes.adopt_old_save()  # a new game's first boot (music_hooks _tunes_setup) records first_cd = false
	assert_eq(Tunes.st().get("first_cd"), false)
	var sid := str(cds[0]["cd"])
	assert_true(Tunes.grant(sid, true))
	assert_true(Tunes.radio_open())
	assert_false(Tunes.first_cd_found())
	_reload()
	Tunes.adopt_old_save()
	assert_true(Tunes.find_first_cd(), "the first CD is still a discovery")
	assert_false(Tunes.grant(sid), "the base CD is not announced twice")
	assert_eq(_count(Tunes.st()["found"] as Array, sid), 1)


## Without the first boot's explicit first_cd = false, a CD owned before the first one reads as an
## old save on Continue (adopt_old_save): first_cd = true, old_start songs granted, no card. Shows
## the boot order is load-bearing; every real new game runs adopt_old_save before any pickup.
func test_without_the_boot_record_an_early_cd_reads_as_an_old_save() -> void:
	var cds: Array[Dictionary] = Treasures.cds("verdance")
	if cds.is_empty() or Tunes.first_cd_id() == "":
		pending("no CD files")
		return
	assert_false(Tunes.st().has("first_cd"))
	Tunes.grant(str(cds[0]["cd"]), true)
	Tunes.adopt_old_save()
	assert_true(Tunes.first_cd_found(), "documented legacy rule, not reachable from a new game")


func test_cleaning_before_picking_up_the_first_cd_keeps_it_a_discovery() -> void:
	if Tunes.first_cd_id() == "":
		pending("no first CD file in this build")
		return
	Tunes.adopt_old_save()  # first boot
	GameState.stats["hexes_cleaned"] = 6.0  # Lumi cleans around the CD first (or around it)
	_reload()
	Tunes.adopt_old_save()  # Continue
	assert_false(Tunes.first_cd_found(), "an early clean is not mistaken for an old save")
	assert_true(Tunes.find_first_cd())
	assert_eq(_count(Tunes.st()["found"] as Array, "clean_sweep"), 0, "no old_start songs handed out")


## FINDING (minor, content): the first disc's bonus track is also a Verdance "cd" song, so
## Treasures.cds gives it a base CD site. Finding Sunbaked silently owns it; that base's hidden CD
## is then dropped (is_kept) without ever being shown: one base on Verdance has no CD to find.
func test_bonus_track_does_not_take_a_base_cd_site() -> void:
	var bonus := str(Tunes.first_cd_cfg().get("bonus_track", ""))
	if bonus == "" or not Tunes.has_file(bonus) or Tunes.first_cd_id() == "":
		pending("no bonus track file in this build")
		return
	var hidden := Treasures.cd_hidden("verdance", bonus)
	gut.p("bonus %s hidden at a base: %s (site %d); %d base CDs for %d cd_sites: %s" % [bonus, hidden,
		Treasures.cd_site("verdance", bonus), Treasures.cds("verdance").size(),
		(Treasures.planet_cfg("verdance").get("cd_sites", []) as Array).size(),
		str(Treasures.cds("verdance").map(func(d: Dictionary) -> String: return "%s@%d" % [d["cd"], d["site"]]))])
	var where_before := ExtrasCdList._where(bonus)
	gut.p("CD list says of %s before the first CD: %s" % [bonus, where_before])
	Tunes.find_first_cd()
	assert_true(Tunes.is_found(bonus))
	assert_false("Hidden under the trash" in where_before, "the list does not send the player to a base for a disc that comes with Sunbaked")
	assert_false(hidden, "the bonus track (owned with the first CD) should not occupy a base CD site")


func test_rubble_cd_hint_key_is_per_world() -> void:
	# The "An old CD lay under the trash." hint style is Once("toast_cd_rubble"): once per save.
	assert_true(Once.take("toast_cd_rubble"))
	_reload()
	assert_false(Once.take("toast_cd_rubble"), "once per save over a reload")
	# A world change carries only WorldGen carry_flags and the Locker items: "once" is neither.
	assert_false("once" in (WorldGen.cfg().get("carry_flags", []) as Array))
	assert_false("once" in LockerItems.OWNED)


# --- The first CD card (cd_finds.gd _show_card / _reveal_card) ---------------------------

func _finds() -> CdFinds:
	var f := CdFinds.new()
	add_child_autofree(f)
	f.set_process(false)
	return f


## FINDING: the card is the only first-use explanation of the CD player ("Juno can play your CDs",
## the replay key). It waits while speech is on the bar (or a modal is open), but the "waiting"
## state lives only in the node. find_first_cd has already saved songs.first_cd = true, so a save
## in that window followed by Continue never shows it: zero times.
func test_first_cd_card_survives_a_save_while_speech_waits() -> void:
	if Tunes.first_cd_id() == "":
		pending("no first CD file in this build")
		return
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	Subtitles.current = bar
	bar.queue_line("Still speaking.", "wren")
	var f := _finds()
	assert_true(Tunes.find_first_cd())
	f._show_card(Tunes.first_cd_text(Tunes.first_cd_id()))
	var waiting := f.get_node_or_null("FirstCdCard") as CanvasLayer
	assert_not_null(waiting)
	assert_false(waiting.visible, "held while WREN speaks")
	_reload()  # autosave / quit to title before the line ends
	f.queue_free()
	bar.clear()
	var g := _finds()
	g._place_first()  # what Continue runs once the world is up (world-free while first_cd is found)
	var shown := g.get_node_or_null("FirstCdCard") != null
	gut.p("card after reload: %s" % shown)
	assert_true(shown, "the CD player explanation still shows once after a reload")
	if shown:
		if g._waiting_card != null:
			g._reveal_card()  # the bar is clear now: it shows (as CdFinds._process does)
		assert_true((g.get_node("FirstCdCard") as CanvasLayer).visible)
	_reload()
	g.queue_free()
	var h := _finds()
	h._place_first()
	assert_null(h.get_node_or_null("FirstCdCard"), "and never twice: once shown, a reload brings no second card")


# --- Paint ---------------------------------------------------------------------------------

func test_paint_before_the_locker_is_not_lost_and_each_paint_fires_once_over_reload() -> void:
	assert_false(LockerCabinet.owned())
	for i: int in 10:
		assert_eq(LumiStyle.find_paint(), "", "no paint before there is a Locker to try it at")
	assert_eq(int(GameState.flags.get("paint_search", 0)), 0, "early cleans do not use up the steps")
	LockerCabinet.provision_landing_yard("verdance")
	assert_true(LockerCabinet.owned())
	var got: Array[String] = []
	for i: int in 2:
		var p := LumiStyle.find_paint()
		if p != "":
			got.append(p)
	_reload()
	for i: int in 50:
		var p := LumiStyle.find_paint()
		if p != "":
			got.append(p)
		if i == 20:
			_reload()
	assert_eq(got, ["copper", "midnight", "rosegold"] as Array[String], "3rd, 14th, 40th clean; each once")
	var earned: Array = GameState.flags.get("style_earned", [])
	for id: String in got:
		assert_eq(_count(earned, LumiStyle.key_of("swatch", id)), 1)


func test_paint_found_on_one_world_is_not_found_again_on_the_next() -> void:
	LockerCabinet.provision_landing_yard("verdance")
	var got: Array[String] = []
	for i: int in 3:
		var p := LumiStyle.find_paint()
		if p != "":
			got.append(p)
	assert_eq(got, ["copper"] as Array[String])
	var profile := {"current": 0}
	LockerItems.archive(profile, GameState.flags)
	GameState.new_game()  # the next world's own flags (prepare_new_world_state)
	profile["current"] = 1
	LockerItems.restore(profile, GameState.flags, GameState.stats)
	assert_true(LockerCabinet.owned(), "the Locker travels")
	assert_eq(int(GameState.flags.get("paint_search", 0)), 0, "the step counter is per world")
	for i: int in 60:
		var p := LumiStyle.find_paint()
		if p != "":
			got.append(p)
	assert_eq(got, ["copper", "midnight", "rosegold"] as Array[String], "copper never found twice")


# --- Keepsakes -----------------------------------------------------------------------------

func test_keepsake_kept_once_over_reload_and_world_change() -> void:
	var list: Array = Treasures.list("verdance")
	if list.is_empty():
		pending("no treasures")
		return
	var id := str(list[0]["id"])
	assert_true(Treasures.keep(id))
	assert_false(Treasures.keep(id), "a second pickup is nothing")
	_reload()
	assert_false(Treasures.keep(id))
	var profile := {"current": 0}
	LockerItems.archive(profile, GameState.flags)
	GameState.new_game()
	profile["current"] = 1
	LockerItems.restore(profile, GameState.flags, GameState.stats)
	assert_true(Treasures.is_found(id))
	assert_false(Treasures.keep(id), "kept on another world: no second 'New for your Collection'")
	assert_eq(_count(Treasures.found_ids(), id), 1)
	assert_eq(int(GameState.stats.get("treasures_found", 0)), 1)


# --- The checklist ---------------------------------------------------------------------------

func test_early_finds_do_not_move_or_block_the_checklist() -> void:
	var ids: Array[String] = []
	for s: Dictionary in Tutorial.STEPS:
		ids.append(str(s["id"]))
	assert_eq(ids, ["repair", "scoop", "dump", "upgrade"] as Array[String], "no checklist step about songs, paint or keepsakes")
	GameState.flags["tutorial_step"] = 1
	if Tunes.first_cd_id() != "":
		Tunes.find_first_cd()
	LockerCabinet.provision_landing_yard("verdance")
	for i: int in 3:
		LumiStyle.find_paint()
	var list: Array = Treasures.list("verdance")
	if not list.is_empty():
		Treasures.keep(str(list[0]["id"]))
	assert_eq(int(GameState.flags.get("tutorial_step", -1)), 1, "finds do not advance the checklist")
	assert_eq(_scoops, 0, "no fake scoop credit")
	assert_eq(_upgrades, 0, "no fake upgrade credit")
	assert_eq(int(GameState.stats.get("upgrades_bought", 0)), 0, "the upgrade step's state check stays honest")
