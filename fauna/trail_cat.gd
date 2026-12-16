extends Node3D
## A Locker companion follows the ground Lumi actually travelled over.
## Wild cats, their adoption and their home territory remain independent.
const NAMES := ["Biscuit", "Domino", "Pebble", "Acorn", "Mochi", "Patches"]
const COATS := ["Brown tabby", "Tuxedo", "Silver tabby", "Chestnut", "Cream", "Calico"]
var player: Patch
var rig: FaunaRig
var crown: Node3D
var trail: Array[Vector3] = []
var coat := -1
var hat := ""
var saved_hat := ""
var initial := ""
var walked := 0.0
var resting := 0.0
var preview := false

static func chosen() -> int:
	var id := int(GameState.flags.get("trail_cat", -1))
	return id if id >= 0 and id < NAMES.size() else -1

static func select(id: int) -> void:
	if id < -1 or id >= NAMES.size():
		return
	GameState.flags["trail_cat"] = id
	if id >= 0:
		GameState.flags["cat_friend"] = true

static func current_hat() -> String:
	var id := str(GameState.flags.get("cat_hat_" + str(chosen()), ""))
	return id if chosen() >= 0 and Glim.hat_owned(id) else ""

static func dress(id: String) -> void:
	if chosen() < 0 or not Glim.hat_owned(id):
		return
	GameState.flags["cat_hat_" + str(chosen())] = id
	if id != "":
		GameState.flags["cat_styled"] = true

func refresh() -> void:
	coat = chosen()
	saved_hat = str(GameState.flags.get("cat_hat_" + str(coat), ""))
	hat = current_hat()
	initial = Glim.hat_initial() if hat != "" else ""
	trail.clear()
	visible = coat >= 0
	if not visible:
		return
	if rig == null:
		rig = FaunaRig.make("cat")
		if not rig:
			return
		add_child(rig)
	rig.set_coat(FaunaRig.CAT_COATS[coat])
	if crown:
		crown.free()
		crown = null
	if hat != "" and rig._head >= 0:
		crown = Node3D.new()
		rig.add_child(crown)
		var model := GlimHats.fit(crown, hat, initial)
		# Match the ear line, keeping forward/backwards brim rotations.
		var bounds := model.transform * model.mesh.get_aabb()
		model.position.y -= bounds.position.y
	pose(0.0, 0.01)

func pose(speed: float, dt: float) -> void:
	if not rig:
		return
	resting = resting + dt if speed < 0.06 else 0.0
	if speed > 0.06:
		var gait := "Trot" if speed > 0.8 else "Walk"
		rig.play(gait, clampf(speed / maxf(0.1, FaunaRig.gait_speed("cat", gait)), 0.55, 2.2), 0.18)
	else:
		rig.play("Sit" if resting > 1.8 else "Idle")
	rig.advance(dt)
	if crown:
		var bone := rig._head
		var skeleton := FaunaRig._rel(rig.skel, rig)
		var rest := skeleton * rig.skel.get_bone_global_rest(bone)
		var live := skeleton * rig.skel.get_bone_global_pose(bone)
		var head_pose := live * rest.affine_inverse()
		# Follow the ears without stretching round hats with the cheeks.
		crown.transform = Transform3D(head_pose.basis.orthonormalized().scaled(Vector3.ONE * 0.073), head_pose * (rest.origin + Vector3(0, 0.041, -0.023)))

func _process(dt: float) -> void:
	if coat != chosen() or (coat >= 0 and saved_hat != str(GameState.flags.get("cat_hat_" + str(coat), ""))):
		refresh()
	elif hat != "" and initial != Glim.clean_initial(str(GameState.flags.get("glim", {}).get("hat_initial", ""))):
		refresh()
	if coat < 0 or not rig:
		return
	if preview:
		pose(0, dt)
		return
	if not is_instance_valid(player) or not player.sphere:
		return
	visible = player.is_visible_in_tree() and not player.cine_hold
	if not visible:
		trail.clear()
		return
	var ground := player.sphere.project(player.global_position)
	var previous := global_position
	var movement := follow(ground, dt)
	walked += movement * dt
	if walked >= 1.0:
		GameState.inc_stat("cat_metres", floorf(walked))
		walked -= floorf(walked)
	var up := player.sphere.up_at(global_position)
	var facing := (global_position - previous).slide(up)
	if movement < 0.06 or facing.length_squared() < 0.00001:
		facing = (ground - global_position).slide(up)
	if facing.length_squared() > 0.00001:
		var target := Basis.looking_at(facing.normalized(), up)
		global_basis = global_basis.orthonormalized().slerp(target, 1.0 - exp(-12 * dt))
	pose(movement, dt)

func follow(ground: Vector3, dt: float) -> float:
	if trail.is_empty() or trail.size() > 100 or global_position.distance_to(ground) > 12.0:
		trail.assign([ground])
		global_position = player.sphere.project(ground + player.global_basis.z * 0.95)
		global_basis = player.global_basis.orthonormalized()
		return 0.0
	if ground.distance_to(trail.back()) > 0.12:
		trail.append(ground)
	var gap := global_position.distance_to(ground)
	if gap < 1.0:
		trail.assign([ground])
		return 0.0
	var step := minf(gap - 0.95, dt * minf(12, (gap - 0.85) * 4.0))
	var left := step
	while left > 0 and not trail.is_empty():
		var dist := global_position.distance_to(trail[0])
		global_position = global_position.move_toward(trail[0], left)
		left -= dist
		if left >= 0:
			trail.pop_front()
	if trail.is_empty():
		trail.append(ground)
	return step / maxf(dt, 0.001)
