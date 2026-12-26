extends Node3D
## An optional trail to the existing treasure CDs. Neither the drive nor its
## pin owns the song. Treasure placement, reveal and collection stay authoritative.

const FOUND := "verdance_usb"
const PIN := "verdance_usb_pin"
const REACH := 2.8
var orbit: SliceOrbit
var catalog: Array[Dictionary] = []
var drive: Node3D
var song := ""
var site := -1
var current := -1
var poll := 0.0
var spin := 0.0
var anchor := Vector3.ZERO
var hinted := false


static func attach(so: SliceOrbit) -> void:
	if SolarSystem.current_id() != "verdance" or so.has_node("UsbClues"):
		return
	var clues := new()
	clues.name = "UsbClues"
	clues.orbit = so
	so.add_child(clues)


static func found(id: String) -> bool:
	var ids: Variant = GameState.flags.get(FOUND)
	return ids is Array and id in ids


## A read drive stays in the CD list even if the player moved the pin.
## Resolve the site the same way as the buried disc, including on older saves.
static func clue_site(id: String) -> int:
	if not found(id) or Tunes.is_found(id):
		return -1
	return Treasures.cd_site("verdance", id)


static func remember(id: String, point: Vector3) -> bool:
	if id.is_empty() or found(id) or Tunes.is_found(id) or not point.is_finite() or point == Vector3.ZERO:
		return false
	var ids: Variant = GameState.flags.get(FOUND)
	if not ids is Array:
		ids = []
	ids.append(id)
	GameState.flags[FOUND] = ids
	# Never replace a player's own pin, even on a second discovery.
	if Waypoint.personal_point() == Vector3.ZERO:
		_set_pin(id, point)
	return true


static func _set_pin(id: String, point: Vector3) -> void:
	Waypoint.set_personal(point)
	GameState.flags[PIN] = {"id": id, "at": [point.x, point.y, point.z]}


static func update_pin(id: String, point: Vector3, collected: bool) -> void:
	var pin: Variant = GameState.flags.get(PIN)
	if not pin is Dictionary or pin.get("id") != id:
		return
	var at: Variant = pin.get("at")
	var here := Waypoint.personal_point()
	if not at is Array or at.size() != 3 or here == Vector3.ZERO or not here.is_equal_approx(Vector3(float(at[0]), float(at[1]), float(at[2]))):
		GameState.flags.erase(PIN)
	elif collected:
		Waypoint.set_personal(Vector3.ZERO)
		GameState.flags.erase(PIN)
	elif point.is_finite() and point != Vector3.ZERO and not here.is_equal_approx(point):
		_set_pin(id, point)


func _exact(id: String) -> Vector3:
	var finds := orbit.hub_frame.node("Treasures") as Treasures
	if finds:
		for e: Dictionary in finds.placed:
			if e.id == "cd:" + id and not e.get("taken", false) and is_instance_valid(e.node):
				return (e.node as Node3D).global_position
	return Vector3.ZERO


func _process(delta: float) -> void:
	if drive:
		spin += delta
		drive.global_position = anchor + anchor.normalized() * (1.15 + 0.09 * sin(spin * 2.0))
		drive.global_basis = SphereGrid.frame(anchor).rotated(anchor.normalized(), spin * 0.9)
	poll -= delta
	if poll > 0:
		return
	poll = 0.5
	if not orbit.hub_frame or not orbit.sites or not orbit.sites.sm or not Tunes.first_cd_found():
		return
	if catalog.is_empty():
		catalog = Treasures.cds("verdance")
		if catalog.is_empty():
			set_process(false)
			return
	var pin: Variant = GameState.flags.get(PIN)
	if pin is Dictionary:
		var id := str(pin.get("id", ""))
		update_pin(id, _exact(id), Tunes.is_found(id))
	var hub := orbit.hub_frame.hub
	if hub != current:
		_drop()
		current = hub
		hinted = false
	if hub < 0:
		return
	if drive and Tunes.is_found(song):
		_drop()
	if not drive:
		_place(hub)
	if drive and not hinted and drive.visible:
		var p := orbit.w.get("patch") as Node3D
		if p and p.global_position.distance_to(anchor) < 24.0 and not orbit.w.call("any_modal_open"):
			hinted = true
			var hint := tr("A USB drive! Follow the pink glow for a CD clue.")
			var ob := orbit.w.get("objectives") as Objectives
			if ob:
				hint = ob.discovery_hint(hint)
			if not hint.is_empty():
				EventBus.toast.emit(hint, "hint")


func _place(hub: int) -> void:
	var dest := hub
	if hub == 0:
		var ob := orbit.w.get("objectives") as Objectives
		if not ob or (Bellford.active() and not Bellford.bridge_fixed()):
			return
		dest = ob.plan_site(2)
	if dest < 0 or dest >= orbit.sites.sm.sites.size():
		return
	for d: Dictionary in catalog:
		if d.site != dest or found(d.cd) or Tunes.is_found(d.cd):
			continue
		if hub == dest and _exact(d.cd) == Vector3.ZERO:
			return
		var pad := orbit.sites.sm.pad_xf(hub)
		var other := orbit.sites.sm.pad_xf(dest if hub == 0 else 0).origin
		var forward := other.slide(pad.origin.normalized()).normalized()
		var reach := TargetReach.for_world(orbit.w, true)
		if not reach or forward.is_zero_approx():
			return
		var at := reach.open_spot((pad.origin + forward * 74.0).normalized())
		if not at.is_finite() or at == Vector3.ZERO or at.distance_to(pad.origin) < 45 or not reach.escapes(at.normalized()):
			poll = 5.0
			return
		song = d.cd
		site = dest
		anchor = at
		drive = model()
		add_child(drive)
		drive.add_to_group("film_hide")
		drive.global_position = anchor + anchor.normalized() * 1.15
		var ia := orbit.w.get("interactables") as Interactables
		ia.register(drive, REACH, func() -> String: return tr("E   Read USB drive"), _read, func() -> bool: return drive != null and drive.visible)
		return


func _read() -> void:
	if not drive or Tunes.is_found(song):
		return
	var point := _exact(song)
	if point == Vector3.ZERO:
		point = orbit.sites.sm.pad_xf(site).origin
	if remember(song, point):
		var place := orbit.sites.site_name(site)
		var text := tr("USB clue! Find “%s” at %s.") % [Tunes.title(song), place]
		if GameState.flags.get(PIN, {}).get("id") == song:
			text += " " + tr("Follow Juno’s pin and clean the hex.")
		else:
			text += " " + tr("Your map pin stays put.")
		EventBus.toast.emit(text, "story")  # "reward" is never shown (Subtitles.CUT_KINDS)
		Audio.play("find", 1.1, -8.0)
	_drop()


func _drop() -> void:
	if drive:
		var ia := orbit.w.get("interactables") as Interactables
		if ia:
			ia.unregister(drive)
		drive.queue_free()
		drive = null


static func model() -> Node3D:
	var body := Node3D.new()
	body.name = "MixtapeUSB"
	var shell := TreasureProps.mat(Color("#102437"), 0.26, 0.6)
	var nickel := TreasureProps.mat(Color("#c9dbe5"), 0.24, 0.75)
	var neon := TreasureProps.mat(Color("#ff56bf"))
	neon.emission_enabled = true
	neon.emission = Color("#ff35aa")
	neon.emission_energy_multiplier = 3.0
	TreasureProps._part(body, TreasureProps._box(Vector3(0.36,0.57,0.17)), shell, Vector3.ZERO)
	TreasureProps._part(body, TreasureProps._box(Vector3(0.29,0.22,0.12)), nickel, Vector3.UP * 0.39)
	for x: float in [-0.067, 0.067]:
		TreasureProps._part(body, TreasureProps._box(Vector3(0.06,0.06,0.13)), shell, Vector3(x,0.4,0))
	for y: float in [-0.205, 0.205]:
		TreasureProps._part(body, TreasureProps._box(Vector3(0.37,0.035,0.18)), neon, Vector3.UP * y)
	for x: float in [-0.08, 0, 0.08]:
		TreasureProps._part(body, TreasureProps._box(Vector3(0.037,0.24-absf(x)*1.7,0.19)), neon, Vector3.RIGHT * x)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.36
	ring.outer_radius = 0.39
	TreasureProps._part(body, ring, neon, Vector3.DOWN * 0.45)
	return body
