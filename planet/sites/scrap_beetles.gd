extends Node3D
## Optional open-country encounter. A beetle belongs to one dirty cell,
## never owns any of its pieces, and cannot obstruct Lumi or the crew.

const RANGE_M := 18.0
const MIN_YARD_M := 220.0
const Settlement := preload("res://systems/settlement.gd")  # [x007] settlement receipts
const REWARD := 5
const TOSS_S := 0.45
const ACCENT := Color("#ffbd48")
const CYAN := Color("#50ffdf")
var sites: OrbitSites
var lumi: Patch
var cell := -1
var hits := 0
var _clock := 0.0
var _scan := 0.0
var _recover := 0.0
var _beetle: Node3D
var _legs: Array[Node3D] = []
var _tip: Label3D
var _tin: Node3D
var _flight := -1.0
var _from := Vector3.ZERO


static func attach(owner_sites: OrbitSites, player: Patch) -> void:
	var encounter := new()
	encounter.name = "ScrapBeetles"
	encounter.sites = owner_sites
	encounter.lumi = player
	owner_sites.add_child(encounter)


static func claim(flags: Dictionary, id: int) -> bool:
	var key := "scrap_beetle_%d" % id
	if id < 0 or flags.has(key):
		return false
	flags[key] = true
	if is_same(flags, GameState.flags):
		Settlement.note_once(key)  # [x007] the Parts go to the shared wallet, the flag stays in the world
	return true


static func arc(a: Vector3, b: Vector3, up: Vector3, t: float) -> Vector3:
	return a.lerp(b, t) + up * (4.0 * t * (1.0 - t) * clampf(a.distance_to(b) * 0.14, 0.7, 2.0))


static func in_reach(offset: Vector3, forward: Vector3) -> bool:
	return offset.length_squared() <= RANGE_M * RANGE_M and forward.dot(offset.normalized()) > 0.72


func _physics_process(delta: float) -> void:
	if not is_instance_valid(lumi) or not lumi.is_inside_tree():
		return
	var so := sites.so
	_scan -= delta
	if cell < 0 and _scan > 0.0:
		return
	var hud := so.w.get("hud") as HUD
	if not so.cam or so.cam.view != "follow" or lumi.cine_hold or so.w.call("any_modal_open") or (hud and (not hud.visible or hud.all_held())):
		if _tip:
			_tip.hide()
		return
	if cell < 0:
		_scan = 0.75
		_find()
		if cell < 0:
			return
	# A started fight (a hit landed or a tin in the air) outlives tile completion:
	# the reward belongs to the kill. An untouched beetle still leaves restored ground.
	var engaged := hits > 0 or _flight >= 0.0
	if (not engaged and not so.globe.cells.is_dirty(cell)) or global_position.distance_squared_to(lumi.global_position) > 65.0 * 65.0:
		_clear()
		return
	_clock += delta
	_recover = maxf(0.0, _recover - delta)
	var up := global_basis.y
	var toward := to_local(lumi.global_position)
	_beetle.rotation.y = lerp_angle(_beetle.rotation.y, atan2(toward.x, toward.z), minf(delta * 4.0, 1.0))
	_beetle.position.y = 0.57 + sin(_clock * 3.0) * 0.05 + _recover * 0.6
	_beetle.rotation.x = -_recover
	for i: int in _legs.size():
		_legs[i].rotation.x = sin(_clock * 5.0 + PI * (i % 2)) * 0.22
	var aim := _beetle.global_position
	if _flight >= 0.0:
		_flight = minf(1.0, _flight + delta / TOSS_S)
		_tin.global_position = arc(_from, aim, up, _flight)
		_tin.rotation.x = _flight * TAU
		if _flight >= 1.0:
			_impact(aim)
		return
	var cam := get_viewport().get_camera_3d()
	var start := lumi.global_position + lumi.up() * 0.8
	var ready := cam and lumi.tool == Patch.Tool.SCOOP and lumi._scoop_ready() and in_reach(aim - start, (-cam.global_basis.z).slide(up).normalized())
	if ready:
		var ray := PhysicsRayQueryParameters3D.create(start, aim, PhysLayers.SOLID, [lumi.get_rid()])
		ready = get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	_tip.visible = ready
	if ready:
		_tip.text = tr("Hold %s to toss scrap  ·  %d/2") % [Settings.glyph("scoop"), hits]
		if _recover <= 0.0 and lumi.input and lumi.input.scoop_held():
			_from = start
			_flight = 0.0
			_tin.global_position = start
			_tin.show()
			Audio.play("blip", 1.25, -14.0)


func _impact(at: Vector3) -> void:
	_tin.hide()
	_flight = -1.0
	_recover = 0.32
	hits += 1
	Vfx.burst("sparkle", at, ACCENT, 0.55)
	Audio.play("blip", 0.8 if hits == 1 else 1.6, -6.0)
	if hits < 2:
		return
	if claim(GameState.flags, cell):
		GameState.add_currency("parts", BigNum.from_float(REWARD))
		FeelFx.parts_paid(lumi, REWARD)
		EventBus.toast.emit(tr("Scrap beetle cleared! +%d parts") % REWARD, "info")
		Vfx.ring(at, 1.8, CYAN)
	_clear()


func _clear() -> void:
	cell = -1
	hits = 0
	_recover = 0.0
	_flight = -1.0
	_tin.hide()
	_tip.hide()
	hide()


func _find() -> void:
	var globe := sites.so.globe
	var here := lumi.global_position
	var grid := globe.grid
	for i: int in sites.sm.sites.size():
		if here.distance_to((sites.sm.sites[i]["transform"] as Transform3D).origin) < MIN_YARD_M - 45.0:
			return
	for id: int in grid.cells_within(here.normalized(), 45.0):
		# Stable sparse encounters across all Verdance yards and Continue.
		if hash(id) % 43 != 0 or GameState.flags.has("scrap_beetle_%d" % id) or not globe.cells.is_dirty(id):
			continue
		var up := grid.centers[id]
		var pt := globe.terrain.ground(up)
		if globe.terrain.on_service_road(pt) or not _open_ground(pt, up):
			continue
		if not _beetle:
			_model()
		cell = id
		global_transform = Transform3D(SphereGrid.frame(up), pt)
		show()
		return


func _open_ground(pt: Vector3, up: Vector3) -> bool:
	for i: int in sites.sm.sites.size():
		if pt.distance_to((sites.sm.sites[i]["transform"] as Transform3D).origin) < MIN_YARD_M:
			return false
	var globe := sites.so.globe
	var frame := SphereGrid.frame(up)
	for dir: Vector3 in [frame.x, -frame.x, frame.z, -frame.z]:
		var d := (pt + dir * 5.0).normalized()
		if globe.cells.state[globe.grid.cell_at(d)] == 5 or absf(globe.terrain.ground(d).length() - pt.length()) > 1.2:
			return false
	var box := BoxShape3D.new()
	box.size = Vector3(9, 2.4, 9)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = PhysLayers.SOLID
	q.transform = Transform3D(frame, pt + up * 1.45)
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _model() -> void:
	_beetle = Node3D.new()
	add_child(_beetle)
	var graphite := Color("#242538")
	var shell := Color("#24768b")
	_part(_beetle, Vector3.ZERO, Vector3(1.55, 0.98, 1.85), graphite)
	_part(_beetle, Vector3(0, 0, 0.82), Vector3(1.25, 0.83, 0.88), graphite)
	for side: int in [-1, 1]:
		_part(_beetle, Vector3(side * 0.42, 0.23, -0.12), Vector3(0.78, 0.83, 1.69), shell).rotation.z = -side * 0.3
		_part(_beetle, Vector3(side * 0.29, 0.07, 1.18), Vector3(0.28, 0.17, 0.14), ACCENT, true)
		_part(_beetle, Vector3(side * 0.38, 0.58, 0.86), Vector3(0.055, 0.79, 0.055), graphite).rotation.z = -side * 0.48
		_part(_beetle, Vector3(side * 0.56, 0.92, 0.86), Vector3.ONE * 0.16, CYAN, true)
		for z: int in [-1, 0, 1]:
			var joint := Node3D.new()
			_beetle.add_child(joint)
			_legs.append(joint)
			joint.position = Vector3(0.58 * side, 0, z * 0.52)
			_part(joint, Vector3(side * 0.25, 0, 0), Vector3(0.65, 0.16, 0.16), graphite)
			_part(joint, Vector3(side * 0.52, 0, 0), Vector3.ONE * 0.19, ACCENT)
			_part(joint, Vector3(side * 0.64, -0.29, 0), Vector3(0.12, 0.7, 0.13), graphite).rotation.z = side * 0.41
			_part(_beetle, Vector3(side * 0.66, 0.46, z * 0.38 - 0.1), Vector3(0.14, 0.13, 0.19), CYAN, true)
	_tip = Label3D.new()
	_tip.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tip.fixed_size = true
	_tip.font_size = 32
	_tip.pixel_size = 0.0014
	_tip.outline_size = 10
	_tip.position.y = 2.0
	_tip.hide()
	add_child(_tip)
	_tin = Node3D.new()
	add_child(_tin)
	_tin.hide()
	var can := CylinderMesh.new()
	can.height = 0.4
	can.top_radius = 0.15
	can.bottom_radius = 0.14
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("#dc4633")
	can.material = red
	var body := MeshInstance3D.new()
	body.mesh = can
	_tin.add_child(body)
	for side: int in [-1, 1]:
		_part(_tin, Vector3.UP * 0.2 * side, Vector3(0.32, 0.04, 0.32), Color.SILVER)


func _part(parent: Node3D, pos: Vector3, dims: Vector3, tint: Color, lit := false) -> MeshInstance3D:
	var shell := SphereMesh.new()
	shell.radial_segments = 14
	shell.rings = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = 0.4
	mat.roughness = 0.35
	if lit:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = 2.0
	shell.material = mat
	var part := MeshInstance3D.new()
	part.mesh = shell
	part.position = pos
	part.scale = dims
	parent.add_child(part)
	return part
