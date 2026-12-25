class_name FabricatorModel
extends Node3D
## A fixed overseer (a sensor head on a mast) watches the pad. Each upgrade adds a gripper arm at
## another side of the chassis. Front +Z, original 4.4 x 3.2 m solid and out-conveyor to z 3.0.
## The meshes are the parts of assets/yard/fabricator.glb (tools/yard_build/machines/fabricator.py),
## mounted with YardModels.machine: "Shell", "Bay", "Head", "ArmBase", "Upper", "Fore" and the
## workpiece's "Chassis", "Housing", "Visor".

const GLB: String = "res://assets/yard/fabricator.glb"
## How far away (m) the near meshes are drawn (the Bot Bay's distance: it is as big).
const NEAR_M: float = 40.0
## Where the overseer's head turns, and where the picture sign stands on the front gantry rail.
const HEAD := Vector3(0.64, 2.13, -0.29)
const SIGN_Y: float = 3.06
const SIGN_Z: float = 0.6

const MOUNTS := [Vector3(0.87, 0.26, 0.33), Vector3(-0.92, 0.26, 0.4), Vector3(0.85, 0.26, -1.1)]
const PAD := Vector3(-0.3, 0.32, -0.4)
const SEAMS := [Vector3(0.17, 0.66, 0.13), Vector3(-0.19, 0.66, 0.02), Vector3(0.12, 0.66, -0.17)]
# Pivot and link lengths of the arm parts in the file, including the gripper.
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
	# Everything that stands still: lit as soon as it stands.
	var shell := YardModels.machine(self, GLB, "Shell", NEAR_M)
	# The picture sign (a robot's head) on its two stubs over the bay mouth: data/machine_art.json.
	var k := YardArt.Kit.new()
	var sg: float = float(MachineArt.sign_def("fabricator").get("size", 0.8))
	MachineArt.put_sign(k, "fabricator", Vector3(0, SIGN_Y + sg * 0.5, SIGN_Z), Vector3.ZERO, true)
	var sign_mi: MeshInstance3D = k.mi(0.12, "Sign")
	sign_mi.visibility_range_end = NEAR_M
	shell.add_child(sign_mi)
	YardArt.set_powered(shell, true)
	# The overseer's sensor head pans and tilts on its mast; its work lamp is always lit.
	_head = YardModels.machine(self, GLB, "Head", NEAR_M)
	_head.name = "BuilderHead"
	_head.position = HEAD
	YardArt.set_powered(_head, true)
	# The pad, its ring of lamps and the build light: lit only while a bot is being built.
	_bay = YardModels.machine(self, GLB, "Bay", NEAR_M)
	YardArt.kit_light(_bay, Vector3(-0.3, 1.6, -0.2), YardArt.CYAN, 0.9, 3.5)
	_chassis = _workpiece(_bay)
	_chassis.position = PAD
	_sync_arms()
	_set_power()
	YardArt.solid(self, Vector3(4.4, 2.8, 3.2), Vector3(0, 1.4, -0.3), "FabricatorSolid")
	YardArt.view_wall(self, Vector3(4.6, 3.1, 3.4), Vector3(0, 1.55, -0.3))


## The workpiece's three stages, one inside the other: the tracked chassis, its housing, the
## sensor bar.
func _workpiece(parent: Node3D) -> MeshInstance3D:
	var base := YardModels.machine(parent, GLB, "Chassis", NEAR_M)
	_housing = YardModels.machine(base, GLB, "Housing", NEAR_M)
	_visor = YardModels.machine(base, GLB, "Visor", NEAR_M)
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
		var base := YardModels.machine(_bay, GLB, "ArmBase", NEAR_M)
		base.name = "Arm1"
		var upper := YardModels.machine(base, GLB, "Upper", NEAR_M)
		var fore := YardModels.machine(upper, GLB, "Fore", NEAR_M)
		base.position = MOUNTS[0]
		upper.position = SHOULDER
		fore.position.y = UPPER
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
