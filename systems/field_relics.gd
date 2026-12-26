extends Node3D
## The night ferry's lost kit. The road gives a direction, numeric clues
## give distance, and the last few metres take Lumi off the painted lane.
## Only Codex ownership persists. No quest state or pin is required.

const DISTANCES := [110.0, 285.0, 475.0, 650.0]
const OFFSETS := [-14.0, 24.0, -30.0, 20.0]
const MINT := Color("#74ffbd")
const Settlement := preload("res://systems/settlement.gd")  # [x018] one-shot Parts receipts
## A relic is put down hidden a little before it can be seen: its beam is a material nothing else
## uses, and shown at once it stopped the game for about half a second.
const PLACE_M: float = 100.0
const READY_MS: int = 1500
var orbit: SliceOrbit
var registry: Interactables
var trail: Array[Dictionary] = []
var poll := 0.0
var clock := 0.0
## Keep-out version the placed relics were last fitted against (YardKeepOut.version).
var _fit_ver := -1


static func catalog() -> Array[Dictionary]:
	return [
		{"id": "lenses", "name": TranslationServer.translate("Night ferry binoculars"),
		"hint": TranslationServer.translate("Look for mint lights about 110 m from Landing Yard on the Garden Row road."),
		"desc": TranslationServer.translate("The pilot watched for falling stars between sailings. Juno fitted the lenses and gained 40 m of signal. Follow the road to the 285 m mark for the pilot’s fare box.")},
		{"id": "fare", "name": TranslationServer.translate("Last fare box"),
		"hint": TranslationServer.translate("Look for a fare box across the Garden Row road, 285 m out."),
		"desc": TranslationServer.translate("The last passenger paid with 30 spare Parts. They’re yours now. The pilot left a radio 475 m from Landing Yard, back on the binoculars’ side.")},
		{"id": "echo", "name": TranslationServer.translate("Fog radio"),
		"hint": TranslationServer.translate("Look beside the Garden Row road about 475 m from Landing Yard."),
		"desc": TranslationServer.translate("One click for open water. Two for home. With the echo coil, Lumi is 20% more likely to find Parts in electronics and metal. A paint can waits 650 m from home, across the road.")},
		{"id": "ferry_blue", "name": TranslationServer.translate("Ferry blue paint"),
		"hint": TranslationServer.translate("Look for a paint can beside the Garden Row road, 650 m from Landing Yard."),
		"desc": TranslationServer.translate("The deck crew kept this blue for the stripe along the hull. Try it on Lumi at the Locker.")}
	]


static func attach(so: SliceOrbit) -> void:
	if not so.globe or not so.globe.site_manager or so.globe.site_manager.planet_id != "verdance":
		return
	if so.has_node("NightFerry") or not so.w:
		return
	var items := so.w.get("interactables") as Interactables
	if not items:
		return
	var node := new()
	node.name = "NightFerry"
	node.orbit = so
	node.registry = items
	so.add_child(node)
	node.call_deferred("_plan")


static func reward(id: String) -> bool:
	if not Codex.unlock("relics:" + id):
		return false
	if id == "fare":
		Settlement.pay_parts_once("relic:fare", 30.0)  # [x018] the Codex key is world state
	return true


static func spot(home: Vector3, axis: Vector3, radius: float, i: int) -> Vector3:
	var on_lane := home.normalized().rotated(axis, DISTANCES[i] / radius)
	return (on_lane * radius + axis * OFFSETS[i]).normalized() * radius


func _plan() -> void:
	var g := orbit.globe
	var sm := g.site_manager
	if sm.sites.is_empty():
		return
	var home := sm.pad_xf(0).origin
	var terrain := g.terrain
	var axis := terrain.service_normal if terrain.service_clear_m > 0.0 else SphereGrid.frame(home).x
	var defs := catalog()
	for i: int in defs.size():
		if Codex.is_unlocked("relics:" + str(defs[i].id)):
			continue
		var at := spot(home, axis, terrain.R, i)
		trail.append({"info": defs[i], "i": i, "pos": terrain.ground(at.normalized()), "hinted": false})
	set_process(not trail.is_empty())


func _place(e: Dictionary) -> void:
	# Wait for nearby town geometry before choosing a clear side of the street.
	var pos := TargetReach.beacon_point(orbit.w, e.pos)
	var node := model(e.info.id)
	add_child(node)
	node.global_transform = Transform3D(SphereGrid.frame(pos), pos)
	e.node = node
	var prompt := func() -> String: return tr("E   pick up %s") % str(catalog()[e.i].name)  # in the language of now
	registry.register(node, 3.0, prompt, _recover.bind(e), func() -> bool: return node.visible)


## Footprints can register after a relic was placed (a town or hinterland hex that finishes
## building with Lumi already near). Move placed relics out again, as Shards does.
func refit() -> void:
	var t := TargetReach.for_world(orbit.w)
	var ver: int = t.keep_out.version if t and t.keep_out else 0
	if ver == _fit_ver:
		return
	_fit_ver = ver
	for e: Dictionary in trail:
		if e.has("node") and is_instance_valid(e.node):
			var pos := TargetReach.beacon_point(orbit.w, e.pos)
			(e.node as Node3D).global_transform = Transform3D(SphereGrid.frame(pos), pos)


func _recover(e: Dictionary) -> void:
	if not trail.has(e):
		return
	var n: Node3D = e.node
	trail.erase(e)
	registry.unregister(n)
	n.queue_free()
	if reward(e.info.id):
		Treasures._sfx("find", 1.0, -6.0, "servo", 1.3, -12.0)
		EventBus.toast.emit(recovery_line(e.i), "story")
	set_process(not trail.is_empty())


## The reward line for relic `i`. Finds work in any order, so the pointer
## names the next relic only while it is still out there, otherwise the
## first one left (by its own hint), otherwise nothing.
func recovery_line(i: int) -> String:
	var lines := [
		tr("Juno fitted the lenses! +40 m of signal. Find the fare box 285 m from home."),
		tr("+30 Parts! Look for the fog radio 475 m from home on the Garden Row road."),
		tr("Echo coil fitted! Electronics and metal are 20% more likely to hold Parts."),
		tr("Ferry blue paint found! Try it on Lumi at the Locker.")]
	if i >= 2 or not Codex.is_unlocked("relics:" + str(catalog()[i + 1].id)):
		return lines[i]
	var line := tr("Juno fitted the lenses! +40 m of signal.") if i == 0 else tr("+30 Parts!")
	for d: Dictionary in catalog():
		if not Codex.is_unlocked("relics:" + str(d.id)):
			return line + " " + str(d.hint)
	return line


func _process(delta: float) -> void:
	poll -= delta
	clock += delta
	if poll > 0.0 or not is_instance_valid(orbit.w):
		return
	poll = 0.15
	var player := orbit.w.get("patch") as Node3D
	if not player or not orbit.cam or orbit.cam.view != "follow" or orbit.w.get("building"):
		return
	refit()
	for e: Dictionary in trail:
		var distance := player.global_position.distance_to(e.pos)
		if distance < PLACE_M and not e.has("node"):
			_place(e)
			e.shown_from = Time.get_ticks_msec() + READY_MS
		if not e.has("node"):
			continue
		var node: Node3D = e.node
		distance = player.global_position.distance_to(node.global_position)
		node.visible = distance < 95 and Time.get_ticks_msec() >= int(e.get("shown_from", 0))
		if node.visible and not Settings.reduced_motion:
			node.get_node("Lens").rotation.y = clock * 0.65
		if distance < 52 and not e.hinted and not orbit.w.call("any_modal_open"):
			e.hinted = true
			var hint := tr("Follow the mint light to recover the %s.") % str(catalog()[e.i].name)
			var ob := orbit.w.get("objectives") as Objectives
			if ob:
				hint = ob.discovery_hint(hint)
			if not hint.is_empty():
				EventBus.toast.emit(hint, "hint")


static func model(id: String) -> Node3D:
	var stand := Node3D.new()
	var glow := StandardMaterial3D.new()
	glow.albedo_color = MINT
	glow.emission_enabled = true
	glow.emission = MINT
	glow.emission_energy_multiplier = 2.8
	var dark := TreasureProps.mat(TreasureProps.GRAPHITE, 0.4, 0.6)
	var brass := TreasureProps.mat(TreasureProps.BRASS, 0.28, 0.8)
	TreasureProps._part(stand, TreasureProps._cyl(0.22,0.48,0.72), dark, Vector3.UP * 0.36)
	TreasureProps._part(stand, TreasureProps._cyl(0.37,0.32,0.09), glow, Vector3.UP * 0.74)
	TreasureProps._part(stand, TreasureProps._cyl(0.46,0.37,0.08), brass, Vector3.UP * 0.82)
	var item := Node3D.new()
	item.name = "Lens"
	stand.add_child(item)
	item.position.y = 1.0
	if id == "ferry_blue":
		var paint := TreasureProps.mat(Color("#398bff"), 0.22, 0.3)
		TreasureProps._part(item, TreasureProps._cyl(0.24,0.24,0.56), paint, Vector3.UP * 0.22)
		for y: float in [-0.06, 0.50]:
			TreasureProps._part(item, TreasureProps._cyl(0.26,0.26,0.06), brass, Vector3.UP * y)
		TreasureProps._part(item, TreasureProps._cyl(0.245,0.245,0.04), glow, Vector3.UP * 0.31)
		TreasureProps._part(item, TreasureProps._cyl(0.10,0.10,0.07), dark, Vector3.UP * 0.56)
		for side: float in [-0.27, 0.27]:
			TreasureProps._part(item, TreasureProps._box(Vector3(0.03,0.46,0.04)), brass, Vector3(side,0.48,0))
		TreasureProps._part(item, TreasureProps._box(Vector3(0.58,0.07,0.07)), dark, Vector3.UP * 0.71)
	elif id == "lenses":
		TreasureProps._part(item, TreasureProps._box(Vector3(0.4,0.12,0.25)), brass, Vector3.ZERO)
		for side: float in [-0.17, 0.17]:
			TreasureProps._part(item, TreasureProps._cyl(0.145,0.1,0.46), dark, Vector3(side,0,0), Vector3(90,0,0))
			TreasureProps._part(item, TreasureProps._cyl(0.16,0.16,0.08), brass, Vector3(side,0,0.21), Vector3(90,0,0))
			TreasureProps._part(item, TreasureProps._cyl(0.115,0.115,0.02), glow, Vector3(side,0,0.25), Vector3(90,0,0))
	else:
		var prop := TreasureProps.build("lunch_tin" if id == "fare" else "hand_radio")
		item.add_child(prop)
		prop.scale = Vector3.ONE * 1.65
		prop.position.y = -0.14
		if id == "fare":
			TreasureProps._part(item, TreasureProps._box(Vector3(0.18,0.03,0.09)), brass, Vector3(0,0.28,0))
	var ray := glow.duplicate() as StandardMaterial3D
	ray.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ray.albedo_color.a = 0.32
	TreasureProps._part(stand, TreasureProps._cyl(0.01,0.09,5.0), ray, Vector3.UP * 4.2)
	return stand
