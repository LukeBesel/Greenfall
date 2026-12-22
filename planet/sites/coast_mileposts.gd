extends Node3D
## The windpump line. Old two-sided enamel distance boards share the same
## finite arc as the service road. Only the nearest assembly needs to exist.

const INTERVAL_M := 250.0
const SHOULDER_M := 4.35
const VIEW_M := 120.0
const BOARD := AABB(Vector3(-1.46, 1.18, -0.32), Vector3(2.92, 1.56, 0.64))
const POST := AABB(Vector3(-0.28, 0, -0.28), Vector3(0.56, 3.6, 0.56))
const ROTOR := Vector3(0, 3.55, 0)
const PALETTE := {"iron": "#24343c", "sea": "#077472", "rim": "#ead6a6", "sun": "#eb871e"}

var _pilot: Node3D
var _frames: Array[Transform3D] = []
var _distances: Array[Vector2] = []
var _shore_site: int
var _letters: Array[Label3D] = []
var _rotor: MeshInstance3D
var _index := -1
var _spin := 0.0


func setup(pilot: Node3D, terrain: SphereTerrain, start: Vector3, finish: Vector3, site: int, water: Callable) -> void:
	_pilot = pilot
	_shore_site = site
	visible = false
	if terrain.service_clear_m < SHOULDER_M + 1.5:
		set_process(false)
		return
	var axis := terrain.service_normal
	var length := start.angle_to(finish) * terrain.R
	var remaining := INTERVAL_M
	while remaining < length - 100.0:
		var centre := finish.normalized().rotated(axis, -remaining / terrain.R)
		var heading := axis.cross(centre).normalized()
		# Stay inside the layout's reserved strip, beyond the asphalt.
		# Check both verges, as a lake can touch a dry road on older maps.
		for side: float in [1.0, -1.0]:
			var up := centre.rotated(heading, side * SHOULDER_M / terrain.R)
			if not terrain.on_service_road(up) or water.call(up):
				continue
			_frames.append(Transform3D(Basis(heading.cross(up), up, -heading), terrain.ground(up)))
			_distances.append(Vector2(remaining, length - remaining))
			break
		remaining += INTERVAL_M
	set_process(not _frames.is_empty())


func _process(delta: float) -> void:
	var at := _pilot.global_position
	var closest := -1
	var range_sq := VIEW_M * VIEW_M
	for i: int in _frames.size():
		var d := _frames[i].origin.distance_squared_to(at)
		if d < range_sq:
			closest = i
			range_sq = d
	if closest != _index:
		_index = closest
		visible = closest >= 0
		if visible:
			if not _rotor:
				_build()
			global_transform = _frames[closest]
			_letter()
			_spin = 0.0
	if closest < 0:
		return
	# The reserved lane stays collision-free. At the verge, cut away
	# the board if it sits across the chase camera's view of Lumi.
	visible = range_sq > 32.0 * 32.0 or not _blocks_view(to_local(at), get_viewport().get_camera_3d())
	if not visible or Settings.reduced_motion:
		return
	# A passing hover jet gives the blades a kick. Let them coast down
	# behind Lumi without accelerating the player or stealing steering.
	var pilot := _pilot as Patch
	var wake := 0.0
	if pilot and pilot.sphere_motor:
		wake = pilot.sphere_motor.boost_t * (1.0 - smoothstep(5.0, 19.0, sqrt(range_sq)))
	_spin = move_toward(_spin, wake, delta * (1.8 if wake > _spin else 0.42))
	_rotor.rotation.z = wrapf(_rotor.rotation.z - delta * (0.58 + 4.3 * _spin), -PI, PI)  # [O060] float32 angle


func _blocks_view(at: Vector3, camera: Camera3D) -> bool:
	if absf(at.x) < 0.8 and absf(at.z) < 0.8:
		return true
	if not camera:
		return false
	var eye := to_local(camera.global_position)
	var aim := at + Vector3.UP * 0.9
	return BOARD.intersects_segment(eye, aim) != null or POST.intersects_segment(eye, aim) != null


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _index >= 0 and not _letters.is_empty():
		_letter()


func _letter() -> void:
	var distance := _distances[_index]
	var lines := [HubPlan.hub_name("verdance", _shore_site), Objectives.dist_text(distance.x),
		HubPlan.hub_name("verdance", 0), Objectives.dist_text(roundf(distance.y))]
	for i: int in lines.size():
		var label := _letters[i]
		label.text = lines[i]
		var ink := label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size)
		label.pixel_size = minf(0.0055 if i % 2 == 0 else 0.0075, 2.28 / maxf(ink.x, 1.0))


func _build() -> void:
	var frame := KitMesh.Builder.new(72, PALETTE)
	frame.box_on("paint:iron", Vector3(0.67, 0.82, 0.59), Vector3(0, -0.45, 0))
	frame.box_on("hazard", Vector3(0.69, 0.16, 0.61), Vector3(0, 0.21, 0))
	frame.cyl("paint:sea", 0.122, 3.3, KitMesh.xf(Vector3(0, 0.29, 0)), 0.015, 10)
	for h: float in [0.49, 1.14, 2.61, 3.12]:
		frame.cyl("paint:sun", 0.153, 0.1, KitMesh.xf(Vector3(0, h, 0)), 0.014, 10)
	frame.box_on("paint:rim", Vector3(2.73, 1.28, 0.29), Vector3(0, 1.29, 0), Vector3.ZERO, 0.09)
	frame.box_on("paint:sea", Vector3(2.63, 1.18, 0.32), Vector3(0, 1.34, 0), Vector3.ZERO, 0.065)
	frame.box_on("paint:iron", Vector3(2.48, 0.56, 0.34), Vector3(0, 1.40, 0))
	frame.box_on("paint:sun", Vector3(2.76, 0.085, 0.46), Vector3(0, 2.55, 0))
	for side: float in [1.0, -1.0]:
		frame.rod("paint:iron", Vector3(0, 0.73, 0), Vector3(1.04 * side, 1.38, 0), 0.048)
		frame.box_on("paint:#37dbc7", Vector3(0.35, 0.047, 0.334), Vector3(1.04 * side, 2.43, 0))
		for i: int in 2:
			var label := Label3D.new()
			label.font = UITheme.face("bold", 1)
			label.font_size = 78
			label.outline_size = 0
			label.modulate = Color("fff3cc") if i == 0 else Color("9dfff4")
			label.double_sided = false
			label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
			label.position = Vector3(0, 2.21 if i == 0 else 1.69, 0.184 * side)
			label.rotation.y = 0.0 if side > 0 else PI
			label.visibility_range_end = 62.0
			add_child(label)
			_letters.append(label)
	add_child(KitMesh.instance(frame))
	var fan := KitMesh.Builder.new(73, PALETTE)
	fan.rod("paint:iron", Vector3(0, 0, -0.19), Vector3(0, 0, 0.33), 0.138, 12)
	fan.rod("paint:sun", Vector3(0, 0, 0.32), Vector3(0, 0, 0.365), 0.096, 12)
	for i: int in 6:
		var blade := Transform3D(Basis(Vector3.BACK, i * TAU / 6.0), Vector3(0, 0, 0.25))
		fan.box("paint:iron", Vector3(0.049, 0.59, 0.048), blade * KitMesh.xf(Vector3(0, 0.31, 0)))
		var twist := blade * KitMesh.xf(Vector3(0, 0.5, 0), Vector3(0, 24, 0))
		fan.box("paint:rim", Vector3(0.19, 0.48, 0.035), twist, 0.012)
		fan.box("paint:sun", Vector3(0.20, 0.12, 0.042), twist.translated_local(Vector3(0, 0.18, 0)))
	_rotor = KitMesh.instance(fan)
	_rotor.position = ROTOR
	add_child(_rotor)
