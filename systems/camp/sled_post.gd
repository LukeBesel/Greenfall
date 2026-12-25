class_name SledPost
extends Node3D
## The Sled Post: a call spot for the hover-sled, built in the yard (data/camp.json builds
## "sled_post", listed once a sled is owned). E at the post brings a sled that was left somewhere
## back to its parking place beside the post (player/sled_call.gd). Lucas, 23 Dec: "if vehicles
## are left you call them at a vehicle upgrade center / call space".
## It stands by the rocket pad of a planet's first base, where the sled is parked when it is
## bought, as a child of that base's prefab (so it moves with it). OrbitSites makes it.
## Every far base can have one of its own: FarYard marks its spot, sells it and keeps whether it
## stands (planet/sites/far_yard.gd, HubPlan.state(site)["yard"]["sled_post"]).

const ID: String = "sled_post"
const FLAG: String = "sled_owned"
const REACH: float = 2.2
## Site-local, from the "rocket_pad" anchor: the sled's parking place and the post beside it.
const PARK := Vector3(7.0, 0.0, 2.0)
const POST := Vector3(9.3, 0.0, 2.9)

var sites: OrbitSites
var base: int = 0  # the far base it stands at; 0 = the planet's first base
var _registered: bool = false
var _flag_t: float = 0.0


static func is_built() -> bool:  # the first base's; a far one: FarYard.is_built(site, ID)
	return YardBuilds.built(ID)


func setup(p_sites: OrbitSites, p_base: int = 0) -> void:
	sites = p_sites
	base = p_base
	name = "SledPost" if base == 0 else "SledPost_%d" % base
	var m: MeshInstance3D = _kit().mi(0.1, "SledPostBody")
	add_child(m)
	YardArt.set_powered(m, true)
	YardArt.solid(self, Vector3(0.5, 1.5, 0.5), Vector3(0, 0.75, 0), "SledPostSolid")
	if base > 0:  # its FarYard shows it: the event below is the first base's post, for every one that listens
		_register()
		return
	_show(is_built())
	YardBuilds.events.built.connect(_on_built)


func _on_built(id: String) -> void:
	if id != ID:
		return
	_show(true)
	MachineReveal.reveal(sites.so.w, tr(str(YardBuilds.def(ID).get("name", "Sled Post"))), global_position, true)


func _show(on: bool) -> void:
	visible = on
	for c: Node in find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).set_deferred("disabled", not on)


func _process(delta: float) -> void:
	_flag_t -= delta
	if _flag_t <= 0.0:
		_flag_t = 1.0
		# The build is offered once there is a sled to call (YardBuilds requires_flag).
		if HoverSled.owned_tier() > 0 and not bool(GameState.flags.get(FLAG, false)):
			GameState.flags[FLAG] = true
	_register()


func _register() -> void:
	if _registered or sites == null or sites.so == null or sites.so.w == null:
		return
	var ia: Interactables = sites.so.w.get("interactables") as Interactables
	if ia == null:
		return
	_registered = true
	ia.register(self, REACH, _prompt, _use, func() -> bool: return visible and is_inside_tree())


func _caller() -> SledCall:
	return sites.get_node_or_null("SledCall") as SledCall


## Where the sled lands: its parking place beside the post.
func park_point() -> Vector3:
	return global_transform * (PARK - POST)


func _prompt() -> String:
	var c: SledCall = _caller()
	if c == null:
		return ""
	var why: String = c.reason(park_point())
	if why == "":
		return tr("E   call the hover-sled")
	if sites.sled != null and (sites.sled.mounted or sites.sled.global_position.distance_to(park_point()) < float(SledCall.cfg().get("min_m", 12.0))):
		return ""  # it is here: nothing to say
	return "~ " + why  # a line to read, no key


func _use() -> void:
	var c: SledCall = _caller()
	if c != null and c.call_to(park_point(), -global_basis.z):
		Audio.play("click", 1.0, -6.0)


## A waist-high call pylon on a hazard-edged plinth: a slanted panel with one big lit button, a
## cyan status seam and a short mast with a small beacon. Same kit and colours as the Locker.
static func _kit() -> YardArt.Kit:
	var k := YardArt.Kit.new()
	k.box(Vector3(0.7, 0.1, 0.7), Vector3(0, 0.05, 0), YardArt.DARK)
	k.hazard(Vector3(0.71, 0.05, 0.71), Vector3(0, 0.07, 0))
	k.box(Vector3(0.42, 1.0, 0.36), Vector3(0, 0.6, 0), YardArt.TEAL, Vector3.ZERO, 0.04)
	k.box(Vector3(0.5, 0.08, 0.44), Vector3(0, 1.12, 0), YardArt.TEAL_D, Vector3.ZERO, 0.03)
	k.box(Vector3(0.44, 0.06, 0.012), Vector3(0, 0.98, 0.184), YardArt.ORANGE, Vector3.ZERO, 0.004)
	k.box(Vector3(0.4, 0.3, 0.06), Vector3(0, 1.26, 0.1), YardArt.DARK, Vector3(-35, 0, 0), 0.02)  # panel
	k.cyl(0.075, 0.05, Vector3(0, 1.3, 0.15), YardArt.GUNMETAL, Vector3(55, 0, 0), 0.01, 14)
	k.glow_cyl(0.055, 0.03, Vector3(0, 1.315, 0.17), YardArt.CYAN, Vector3(55, 0, 0), 14)  # the button
	k.glow_box(Vector3(0.016, 0.7, 0.016), Vector3(0, 0.55, 0.185), YardArt.CYAN)  # status seam
	k.cyl(0.025, 0.9, Vector3(0.14, 1.6, -0.1), YardArt.STEEL, Vector3.ZERO, 0.005, 8)  # mast
	k.glow_cyl(0.05, 0.06, Vector3(0.14, 2.08, -0.1), YardArt.WARM, Vector3.ZERO, 10)  # beacon
	k.cable([Vector3(-0.15, 0.2, -0.18), Vector3(-0.3, 0.04, -0.3), Vector3(-0.6, 0.03, -0.35)], 0.02)
	return k
