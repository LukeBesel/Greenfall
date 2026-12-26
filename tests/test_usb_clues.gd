extends GutTest

const Clues := preload("res://systems/usb_clues.gd")
var flags: Dictionary


class ClueWorld extends Node3D:
	var interactables: Interactables


class ReadableDrive extends Clues:
	func _exact(_id: String) -> Vector3:
		return Vector3.UP * 1450.0


func before_each() -> void:
	flags = GameState.flags
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = flags


func test_real_cd_clue_survives_continue_and_never_grants_the_song() -> void:
	var songs := Treasures.cds("verdance")
	assert_false(songs.is_empty())
	if songs.is_empty():
		return
	var id: String = songs[0].cd
	var pad := Vector3(120, 450, 1200)
	var exact := pad + Vector3.RIGHT * 43
	assert_true(Clues.remember(id, pad))
	assert_eq(Waypoint.personal_point(), pad)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_false(Clues.remember(id, pad))
	assert_false(Tunes.is_found(id))
	Clues.update_pin(id, exact, false)
	assert_eq(Waypoint.personal_point(), exact)
	Clues.update_pin(id, Vector3.ZERO, true)
	assert_eq(Waypoint.personal_point(), Vector3.ZERO)


func test_usb_yields_to_player_markers_before_or_after_collection() -> void:
	var pad := Vector3.UP * 1450
	var own := Vector3.LEFT * 1450
	Waypoint.set_personal(own)
	assert_true(Clues.remember("sprout_step", pad))
	assert_eq(Waypoint.personal_point(), own)
	Waypoint.set_personal(Vector3.ZERO)
	assert_true(Clues.remember("neon_gutters", pad))
	Waypoint.set_personal(own)
	Clues.update_pin("neon_gutters", pad, false)
	Clues.update_pin("neon_gutters", Vector3.ZERO, true)
	assert_eq(Waypoint.personal_point(), own)


func test_drive_is_visible_without_a_collision_body() -> void:
	var drive := Clues.model()
	add_child_autofree(drive)
	assert_gt(drive.find_children("*", "MeshInstance3D", true, false).size(), 5)
	assert_true(drive.find_children("*", "CollisionObject3D", true, false).is_empty())


func test_manual_and_pet_flags_at_the_same_coordinates_stop_following_a_cd() -> void:
	var spot := Vector3.UP * 1450
	for tag: String in ["", "Bandit"]:
		GameState.flags = {}
		assert_true(Clues.remember("neon_gutters", spot))
		assert_eq(Waypoint.personal_label(),tr("CD"))
		GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
		assert_eq(Waypoint.personal_label(),tr("CD"))
		Waypoint.set_personal(spot,tag)
		Clues.update_pin("neon_gutters",spot + Vector3.LEFT*10,false)
		Clues.update_pin("neon_gutters",Vector3.ZERO,true)
		assert_eq(Waypoint.personal_point(),spot)
		assert_eq(Waypoint.personal_label(),tag)


## Exercise the drive's real read handler. Only the location of the buried CD
## is fixed here. No world or personal save needs to be opened.
func _read_drive(d: Dictionary) -> void:
	var reader := ReadableDrive.new()
	reader.orbit = SliceOrbit.new()
	reader.orbit.w = ClueWorld.new()
	reader.orbit.sites = OrbitSites.new()
	reader.orbit.sites.sm = SiteManager.new()
	reader.orbit.sites.sm.planet_id = "verdance"
	reader.song = d.cd
	reader.site = d.site
	reader.drive = Node3D.new()
	reader.add_child(reader.drive)
	reader.set_process(false)
	add_child(reader)
	reader._read()
	assert_null(reader.drive)
	reader.orbit.sites.sm.free()
	reader.orbit.sites.free()
	reader.orbit.w.free()
	reader.orbit.free()
	reader.free()


func _disc_rows() -> Array[String]:
	var body := HBoxContainer.new()
	add_child(body)
	var focus := func(_b: Button) -> void: pass
	ExtrasCdList.build(null, body, focus, func() -> void: pass)
	var rows: Array[String] = []
	for b: Button in body.find_children("*", "Button", true, false):
		rows.append(b.text)
	body.free()
	return rows


func _reload_clues() -> void:
	var slot := preload("res://autoload/GameState.gd").new()
	slot.new_game()
	slot.flags = GameState.flags
	var data: Dictionary = JSON.parse_string(JSON.stringify(slot.to_dict()))
	GameState.flags = {}
	slot.from_dict(data)
	GameState.flags = slot.flags
	slot.free()


func test_read_disc_names_survive_continue_with_or_without_a_personal_pin() -> void:
	var discs := Treasures.cds("verdance")
	assert_false(discs.is_empty())
	if discs.is_empty():
		return
	var d: Dictionary = discs[0]
	var id: String = d.cd
	var place := HubPlan.hub_name("verdance", d.site)
	var title := tr(Tunes.title(id))
	var row := "%s\n%s" % [title, place]
	for own: bool in [false, true]:
		GameState.flags = {"songs": {"first_cd": true, "first_id": Tunes.first_cd_song(), "found": []}}
		if own:
			Waypoint.set_personal(Vector3.LEFT * 1450.0)
		var pin := Vector3.LEFT * 1450.0 if own else Vector3.UP * 1450.0
		assert_false(row in _disc_rows())
		_read_drive(d)
		assert_true(row in _disc_rows())
		assert_eq(Waypoint.personal_point(), pin)
		_reload_clues()
		assert_true(row in _disc_rows())
		assert_eq(Waypoint.personal_point(), pin)
		assert_false(Tunes.is_found(id))
		assert_false(Tunes.can_play(id))
		Waypoint.set_personal(Vector3.ZERO)
		assert_true(row in _disc_rows())
		(Tunes.st()["found"] as Array).append(id)
		var rows := _disc_rows()
		assert_false(row in rows)
		assert_true(("%s\n%s" % [title, tr("by %s") % tr(Tunes.artist_name(id))]) in rows)


func test_only_clues_for_assigned_verdance_discs_reveal_a_title() -> void:
	var discs := Treasures.cds("verdance")
	assert_false(discs.is_empty())
	for d: Dictionary in discs:
		var id: String = d.cd
		assert_eq(ExtrasCdList._locked_text(id), "? ? ?\n%s" % ExtrasCdList._where(id))
		assert_true(Clues.remember(id, Vector3.UP * 1450.0))
		_reload_clues()
		for known: String in GameState.flags[Clues.FOUND]:
			var where := HubPlan.hub_name("verdance", Treasures.cd_site("verdance", known))
			assert_eq(ExtrasCdList._locked_text(known), "%s\n%s" % [tr(Tunes.title(known)), where])
	for other: String in ["harbor_lights", "aurora_drift", "unknown_disc"]:
		GameState.flags[Clues.FOUND] = [other]
		assert_eq(Clues.clue_site(other), -1)
		assert_eq(ExtrasCdList._locked_text(other), "? ? ?\n%s" % ExtrasCdList._where(other))
