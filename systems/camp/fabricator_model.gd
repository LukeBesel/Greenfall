class_name FabricatorModel
extends Node3D
## A fixed builder watches the pad. Each upgrade adds a gripper at another side of the
## chassis. Front +Z, original 4.4 x 3.2 m solid and out-conveyor to z 3.0.

const MOUNTS := [Vector3(0.87, 0.26, 0.33), Vector3(-0.92, 0.26, 0.4), Vector3(0.85, 0.26, -1.1)]
const PAD := Vector3(-0.3, 0.32, -0.4)
const SEAMS := [Vector3(0.17, 0.66, 0.13), Vector3(-0.19, 0.66, 0.02), Vector3(0.12, 0.66, -0.17)]
# Pivot and link lengths in YardArt.arm_part, including the gripper.
const SHOULDER := Vector3(0, 0.42, 0)
const UPPER := 0.9
const FORE := 0.94
const CYCLE := 2.4

var building: bool = false
var _level := 1
var _bay: MeshInstance3D
var _head: MeshInstance3D
var _chassis: MeshInstance3D
var _housing: MeshInstance3D
var _visor: MeshInstance3D
var _stage := -1
var _arms: Array[MeshInstance3D] = []
var _t: float = 0.0


func _ready() -> void:
	name = "FabricatorModel" if name == "" else name
	var kit := YardArt.fabricator_shell()
	# Batch the bolted pedestal, jacket and neck with the stationary bay.
	kit.push(Transform3D(Basis(), Vector3(0.74, 0.26, -0.38)))
	kit.cyl(0.32, 0.14, Vector3(0, 0.07, 0), YardArt.GUNMETAL)
	kit.box(Vector3(0.58, 1.03, 0.47), Vector3(0, 0.64, 0), YardArt.ENAMEL, Vector3.ZERO, 0.09)
	kit.box(Vector3(0.65, 0.31, 0.52), Vector3(0, 1.15, 0), YardArt.CREAM, Vector3.ZERO, 0.07)
	kit.vent(0.32, 0.27, Vector3(0, 0.59, 0.24), YardArt.ENAMEL_D, Vector3.ZERO, 3)
	kit.cyl(0.18, 0.32, Vector3(0, 1.44, 0), YardArt.GUNMETAL)
	kit.cyl(0.2, 0.07, Vector3(0, 1.39, 0), YardArt.ORANGE)
	kit.pop()
	var shell := kit.mi(0.12, "Shell")
	add_child(shell)
	YardArt.set_powered(shell, true)
	_head = _builder_head()
	_head.position = Vector3(0.64, 2.13, -0.29)
	add_child(_head)
	YardArt.set_powered(_head, true)
	# The kit lights building windows amber. Only the eyes and antenna light up here.
	var visor := (_head.mesh as ArrayMesh).surface_find_by_name("glass")
	_head.set_surface_override_material(visor, KitMat.glass(false, "restored"))
	_bay = YardArt.fabricator_bay().mi(0.12, "Bay")
	add_child(_bay)
	_chassis = _workpiece()
	_chassis.position = PAD
	_bay.add_child(_chassis)
	_sync_arms()
	_set_power()
	YardArt.solid(self, Vector3(4.4, 2.8, 3.2), Vector3(0, 1.4, -0.3), "FabricatorSolid")


func _builder_head() -> MeshInstance3D:
	var k := YardArt.Kit.new()
	var eyes := Color(0.18, 0.91, 0.97)
	k.box(Vector3(0.96, 0.69, 0.63), Vector3.ZERO, YardArt.CREAM, Vector3.ZERO, 0.15)
	k.box(Vector3(0.85, 0.52, 0.22), Vector3(0, 0, 0.255), YardArt.DARK, Vector3.ZERO, 0.105, "glass")
	for side: float in [-1.0, 1.0]:
		k.cyl(0.16, 0.11, Vector3(side * 0.49, 0, -0.02), YardArt.ENAMEL_D, Vector3(0, 0, 90))
		k.cyl(0.095, 0.04, Vector3(side * 0.55, 0, -0.02), YardArt.ORANGE, Vector3(0, 0, 90))
		k.box(Vector3(0.115, 0.21, 0.08), Vector3(side * 0.165, 0.035, 0.352), eyes, Vector3.ZERO, 0.04, "glow")
		k.glow_box(Vector3(0.085, 0.025, 0.02), Vector3(side * 0.038, -0.127, 0.37), eyes, Vector3(0, 0, side * 18))
	k.pipe(Vector3(0.27, 0.32, -0.05), Vector3(0.32, 0.49, -0.05), 0.023, YardArt.DARK, false)
	k.glow_cyl(0.057, 0.095, Vector3(0.32, 0.5, -0.05), YardArt.AMBER)
	return k.mi(0.12, "BuilderHead")


func _workpiece() -> MeshInstance3D:
	var k := YardArt.Kit.new()
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.18, 0.22, 0.61), Vector3(side * 0.24, 0.11, 0), YardArt.RUBBER)
		k.box(Vector3(0.15, 0.085, 0.64), Vector3(side * 0.24, 0.19, 0), YardArt.ORANGE)
	k.box(Vector3(0.56, 0.2, 0.48), Vector3(0, 0.245, 0), YardArt.DARK)
	var base := k.mi(0.12, "Chassis")
	k = YardArt.Kit.new()
	k.box(Vector3(0.62, 0.36, 0.54), Vector3(0, 0.48, 0), YardArt.CREAM, Vector3.ZERO, 0.075)
	_housing = k.mi(0.12, "Housing")
	base.add_child(_housing)
	k = YardArt.Kit.new()
	k.box(Vector3(0.52, 0.22, 0.09), Vector3(0, 0.48, 0.258), YardArt.DARK)
	for side: float in [-1.0, 1.0]:
		k.glow_box(Vector3(0.09, 0.025, 0.02), Vector3(side * 0.11, 0.46, 0.31), YardArt.AMBER)
	_visor = k.mi(0.12, "Visor")
	base.add_child(_visor)
	return base


func set_level(level: int) -> void:
	var next := clampi(level, 1, MOUNTS.size())
	if next == _level:
		return
	_level = next
	if _bay:
		_sync_arms()


func _sync_arms() -> void:
	if _arms.is_empty():
		var base := YardArt.arm_part("base").mi(0.12, "Arm1")
		var upper := YardArt.arm_part("upper").mi(0.12, "Upper")
		var fore := YardArt.arm_part("fore").mi(0.12, "Fore")
		base.position = MOUNTS[0]
		upper.position = SHOULDER
		fore.position.y = UPPER
		base.add_child(upper)
		upper.add_child(fore)
		_bay.add_child(base)
		_arms.append(base)
	# Upgrades share the first gripper's meshes and materials.
	while _arms.size() < _level:
		var arm := _arms[0].duplicate() as MeshInstance3D
		arm.name = "Arm%d" % (_arms.size() + 1)
		arm.position = MOUNTS[_arms.size()]
		_bay.add_child(arm)
		YardArt.set_powered(arm, building)
		_arms.append(arm)
	while _arms.size() > _level:
		_arms.pop_back().free()
	_pose(_t)


## Standalone machine previews show a finished workpiece.
func set_building(on: bool) -> void:
	set_assembly(1.0 if on else -1.0, on)


## The paid order builds up from the tracks. A stopped motor keeps
## the same parts in the jig. Only an empty order clears the table.
func set_assembly(fraction: float, running: bool) -> void:
	var stage := -1 if fraction < 0.0 else mini(2, floori(fraction * 3.0))
	if stage == _stage and running == building:
		return
	var power_changed := running != building
	building = running
	_stage = stage
	if not _bay:
		return
	if power_changed:
		_set_power()
	else:
		_show_parts()
	_pose(_t)


func _show_parts() -> void:
	_chassis.visible = _stage >= 0
	_housing.visible = _stage >= 1
	_visor.visible = _stage >= 2


func _set_power() -> void:
	YardArt.set_powered(_bay, building)
	_show_parts()
	set_process(building)


func _pose(t: float, delta: float = 0.0) -> void:
	var cycle := t / CYCLE
	_head.rotation = Vector3(0.08 - 0.17 * cos(cycle * TAU), -0.24 - 0.16 * sin(cycle * TAU), 0.05)
	for i: int in _arms.size():
		var phase := fposmod(cycle + i / 3.0, 1.0)
		var lift := smoothstep(-0.7, 0.92, cos(phase * TAU))
		var seam: Vector3 = SEAMS[i]
		if _stage == 0:
			seam.y = 0.345  # the top of the bare frame, below the housing
		var tip: Vector3 = PAD + seam + Vector3(0, lift * 0.24, sin(phase * TAU) * 0.09)
		_reach(_arms[i], tip)
		if phase >= 0.5 and phase - delta / CYCLE < 0.5:
			Vfx.burst("sparkle", to_global(tip), Color(1.0, 0.8, 0.45), 0.25)


# Swivel into the vertical plane of the seam, then solve the two rigid links elbow-up.
func _reach(base: MeshInstance3D, tip: Vector3) -> void:
	var upper := base.get_node("Upper") as Node3D
	var fore := upper.get_node("Fore") as Node3D
	var d := tip - base.position - SHOULDER
	base.rotation.y = atan2(d.z, -d.x)
	var bend := acos(clampf((d.length_squared() - UPPER * UPPER - FORE * FORE) / (2.0 * UPPER * FORE), -1.0, 1.0))
	upper.rotation.z = atan2(Vector2(d.x, d.z).length(), d.y) - atan2(FORE * sin(bend), UPPER + FORE * cos(bend))
	fore.rotation.z = bend


func _process(delta: float) -> void:
	if not building:
		return
	_t += delta
	_pose(_t, delta)
