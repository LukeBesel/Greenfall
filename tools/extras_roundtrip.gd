class_name ExtrasRoundtrip
extends RefCounted
## [extras] Save round-trip coverage for radio unlocks, playback, album records,
## nursery caretakers and their service clock.


## Builds some keepsake state in the live district `s`.
static func setup(s: Node) -> void:
	# [v10snd] The first CD stays put while it is out; its hex can flip clean on load by the 95% rule
	# (SphereField.check_clean), which gives it (by design, never lost). tools/walk_radio.gd checks
	# it over reloads; here it is taken first so this snapshot does not depend on that.
	if CdFinds.FIRST_KEY + Tunes.first_cd_id() in CdFinds.pending():
		CdFinds.pending().erase(CdFinds.FIRST_KEY + Tunes.first_cd_id())
	if not Tunes.first_cd_found():
		Tunes.st().erase("first_s")
		Tunes.find_first_cd()
	GameState.stats["hexes_cleaned"] = maxf(float(GameState.stats.get("hexes_cleaned", 0.0)), 22.0)
	Radio.note_planet("ochre", 3)
	Radio.check_unlocks()
	Radio.play("ochre_caravan")
	Tunes.grant("glass_dunes", true)  # [main] songs that are still CDs (Verdance borrows the Ochre songs that have files). [tunes] a CD found, one lying in the rubble, the pity counter
	CdFinds.pending()["sandglass"] = {"hub": GameState.current_hub, "hex": 3, "planet": "ochre"}
	Tunes.st()["pity"] = 7
	Tunes.hold("twin_noon")  # a scratched CD in the case
	Tunes.note_play("clean_sweep")
	var e: Dictionary = PhotoAlbum.entry(GameState.current_hub)
	e["name"] = "Old Town"
	e["before"] = PhotoAlbum.dir().path_join("h0_before.jpg")
	e["m50"] = PhotoAlbum.dir().path_join("h0_m50.jpg")
	PhotoAlbum.st()["photos"] = [{"src": "user://screenshots/rt.png", "thumb": PhotoAlbum.dir().path_join("photo_rt.jpg"), "unix": 1.0}]
	var fl: Fleet = s.get("fleet") as Fleet
	if fl:
		var r: Robot = fl.spawn("scoopie", 0, Vector3(1, 0.2, 3), 0.0, "Retiree-01")
		r.trait_id = "chatty"
		RobotBuilder.equip(r, "topper", "top_hat")
		Nursery.retire(fl, r)
		Nursery.note_service(fl)


## [v6qa] With no song picked the mood music moves on by itself between save and load (that flaked):
## compare the pick, and for a picked radio track that it is the one playing.
static func _radio_track() -> String:
	var pick: String = Radio.playing()
	if pick == "" or pick == Tunes.SHUFFLE or not Tunes.song(pick).is_empty():
		return pick
	# [main] "live" = the director holds the pick as its radio track. Whether it is audibly on it this
	# very frame (get_music_track is "" in a gap or before the director's next tick) is timing, not
	# saved state: it read false before the save and true after once, on a loaded box.
	var md: Variant = Audio.get("_music")
	var forced: String = str((md as Object).get("forced_track")) if md is Object else ""
	return "%s live %s" % [pick, str(forced == pick)]


static func snap(s: Node) -> Dictionary:
	Radio.planets()  # normalise JSON floats
	var nu: Nursery = Nursery.of(s)
	return {
		"radio": JSON.stringify(Radio.st()),
		"songs": JSON.stringify(JSON.parse_string(JSON.stringify(Tunes.st()))),  # [tunes] ints load back as floats
		"songs_found": ",".join(Tunes.found()),
		"radio_track": _radio_track(),  # [v6qa] the saved pick (and that it plays), not whatever mood track is on
		"album": JSON.stringify(PhotoAlbum.st()),
		"nursery": JSON.stringify(Nursery.list()),
		"nursery_live": nu.keepers.size() if nu else -1,
		"nursery_service": (Nursery.service() as Dictionary).size(),
	}
