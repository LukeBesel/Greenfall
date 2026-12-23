extends Node3D
## Optional encounters beside Verdance's service road. One reusable treat pouch,
## no wallet or robot collection. The Yard registry handles remapped interact.
const Pets := preload("res://fauna/trail_cat.gd")
const Rig := preload("res://fauna/locker_kitten.gd")
## A cat is put down hidden a little before it can be seen. The first one brings 15 new pipelines:
## made while it is hidden they wait for no picture; shown at once they stopped the game (up to 1.2 s).
const PLACE_M: float = 64.0
const SHOW_M: float = 48.0
const READY_MS: int = 1500
var orbit: SliceOrbit
var registry: Interactables
var spots: Dictionary = {}
var nearby: Dictionary = {}
var poll := 0.0
var shown_from: Dictionary = {}  # id -> when it may show, ms
var unposed: Dictionary = {}  # id -> seconds since its last pose

static func attach(so: SliceOrbit) -> void:
	if not so.w or so.has_node("PetFriends"):
		return
	var pets := new()
	pets.name = "PetFriends"
	pets.orbit = so
	pets.registry = so.w.get("interactables")
	so.add_child(pets)
	pets.call_deferred("_plan")

func _plan() -> void:
	var terrain := orbit.globe.terrain
	var home := orbit.globe.site_manager.pad_xf(0).origin
	var axis := terrain.service_normal if terrain.service_clear_m > 0 else SphereGrid.frame(home).x
	for id in Pets.NAMES.size():
		if Pets.owned(id):
			continue
		var along := home.normalized().rotated(axis,float(Pets.METRES[id])/terrain.R)
		spots[id] = terrain.ground((along*terrain.R + axis*(6 if id%2 else -6)).normalized())
	set_process(not spots.is_empty())

func _process(delta: float) -> void:
	if not orbit or not orbit.w:
		return
	var p := orbit.w.get("patch") as Patch
	if not p or not orbit.cam or orbit.w.get("building"):
		return
	poll -= delta
	if poll <= 0:
		poll = 0.25
		for id: int in spots:
			if not nearby.has(id) and p.global_position.distance_to(spots[id]) < PLACE_M:
				_place(id, TargetReach.beacon_point(orbit.w, spots[id]))
				(nearby[id] as Node3D).visible = false
				shown_from[id] = Time.get_ticks_msec() + READY_MS
	for id: int in nearby:
		var pet: Node3D = nearby[id]
		var d := p.global_position.distance_to(pet.global_position)
		var ready_ms: int = shown_from.get(id, 0)
		pet.visible = d < SHOW_M and Time.get_ticks_msec() >= ready_ms and orbit.cam.view == "follow" and not p.cine_hold
		if not pet.visible:
			continue
		var up := pet.global_position.normalized()
		var look := (p.global_position-pet.global_position).slide(up)
		if look.length_squared() > 0.04:
			pet.global_basis = Basis.looking_at(look.normalized(), up)
		var owed: float = float(unposed.get(id, 0.0)) + delta
		if owed >= pose_wait(d) and _on_screen(pet.global_position + up * 0.3):
			(pet.get_child(0) as Rig).pose(0, minf(owed, 0.25), d > 3)
			owed = 0.0
		unposed[id] = owed
		pet.get_child(1).visible = d < 28

## Seconds between two poses at this distance. Every pose skins all of the cat's meshes again, and
## from 28 m it is about eight pixels tall.
static func pose_wait(d: float) -> float:
	return 0.0 if d < 16.0 else (1.0 / 15.0 if d < 28.0 else 0.2)


func _on_screen(p: Vector3) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	return cam == null or cam.is_position_in_frustum(p)


func toggle_route(id: int) -> void:
	if not spots.has(id) or Pets.owned(id):
		return
	var name_: String = Pets.NAMES[id]
	if Waypoint.personal_pet() == name_:
		Waypoint.set_personal(Vector3.ZERO)
	elif Waypoint.personal_point() == Vector3.ZERO or Waypoint.personal_pet() != "":
		Waypoint.set_personal(spots[id],name_)


func _place(id: int, pos: Vector3) -> void:
	# TargetReach can move the meeting place onto open ground as the town loads.
	spots[id] = pos
	if Waypoint.personal_pet() == Pets.NAMES[id]:
		Waypoint.set_personal(pos,Pets.NAMES[id])
	var pet := Node3D.new()
	add_child(pet)
	pet.global_transform = Transform3D(SphereGrid.frame(pos),pos)
	var body := Rig.new()
	pet.add_child(body)
	body.build(id, false)
	var label := Label3D.new()
	label.text = Pets.NAMES[id]
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 36
	label.modulate = Color("86f5ea")
	label.pixel_size = 0.005
	label.position.y = 0.92
	pet.add_child(label)
	nearby[id] = pet
	registry.register(pet, 3.0, _prompt.bind(id), _feed.bind(id), func() -> bool: return pet.visible)

## Asked for while Lumi stands there, so it is in the language of now.
func _prompt(id: int) -> String:
	if id == 6:
		return tr("E   Give Bandit a treat and fit a night lens")
	if id == 8:
		return tr("E   Give Waffles a treat and fit a spring paw")
	return tr("E   Give %s a treat") % Pets.NAMES[id]

func _feed(id: int) -> void:
	if not nearby.has(id) or not Pets.befriend(id):
		return
	var pet: Node3D = nearby[id]
	if Waypoint.personal_pet() == Pets.NAMES[id]:
		Waypoint.set_personal(Vector3.ZERO)
	registry.unregister(pet)
	nearby.erase(id)
	spots.erase(id)
	set_process(not spots.is_empty())
	var label := pet.get_child(1) as Label3D
	label.text = tr("New friend")
	label.modulate = Color("ff9baf")
	var body := pet.get_child(0) as Rig
	var treat := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.055
	mesh.height = 0.11
	treat.mesh = mesh
	var biscuit := StandardMaterial3D.new()
	biscuit.albedo_color = Color("ffbb59")
	treat.material_override = biscuit
	pet.add_child(treat)
	treat.position = Vector3(0,0.12,-0.33)
	var t := pet.create_tween()
	if not Settings.reduced_motion:
		t.tween_property(body.head,"rotation:x",-0.78,0.27)
	t.tween_callback(treat.hide)
	t.tween_property(body.head,"rotation:x",0.0,0.2)
	if id in [6,8]:
		t.tween_callback(body.fit_aid.bind(id))
		t.tween_callback(label.set_text.bind(tr("Night lens online") if id == 6 else tr("Spring paw ready")))
		t.tween_interval(1.5)
	t.tween_interval(0.9)
	t.tween_callback(pet.queue_free)
	Treasures._sfx("find",1.15,-6.0,"servo",1.3,-12.0)
	EventBus.toast.emit(tr("%s is your friend! Choose them at the Locker under Pets.") % Pets.NAMES[id],"story")
