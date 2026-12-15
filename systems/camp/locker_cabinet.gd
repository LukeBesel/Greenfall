class_name LockerCabinet
extends Node3D
## The landing pod brings one Locker to Verdance. Distant yards still
## build their own. The same cabinet edits Lumi, Juno and the working crew.

const REACH: float = 2.2
const POS := Vector3(-6.4, 0.0, 4.6)

var world: Node
var _anchor: Node3D
var _overlay: CanvasLayer


static func is_built() -> bool:
	return YardBuilds.built("locker")


## [v10pace] Whether Lumi has a Locker at any base (flags.locker_owned, set the first time one is
## seen standing). Owner: "I got a cosmetic wayyy to fast... I dont even have locker yet": no look
## is handed out, dropped or unlocked before this is true (Designs.check_unlocks, RobotBuilder).
static func owned() -> bool:
	if bool(GameState.flags.get("locker_owned", false)):
		return true
	if is_built() or DevHooks.has("locker") or DevHooks.has("open-locker"):
		GameState.flags["locker_owned"] = true
		return true
	return false


## Install before the yard registers its obstacles or builds a workbench
## catalog. Continue from a pre-Locker save receives the same starter kit.
static func provision_landing_yard(planet: String) -> void:
	if planet != "verdance":
		return
	if not is_built():
		YardBuilds.mark_built("locker")
	GameState.flags["locker_owned"] = true


func setup(p_world: Node) -> void:
	world = p_world
	name = "LockerCabinet"
	_build_mesh()
	position = YardBuilds.pos("locker", POS)
	rotation.y = deg_to_rad(float(YardBuilds.def("locker").get("yaw_deg", 90.0)))
	_anchor = Node3D.new()
	_anchor.name = "LockerReach"
	world.add_child(_anchor)
	_anchor.global_position = position + Basis(Vector3.UP, rotation.y) * Vector3(0, 0, 0.9)
	if world.get("interactables") != null:
		(world.interactables as Interactables).register(_anchor, REACH,
			func() -> String: return tr("E   open locker"),
			func() -> void: open(),
			func() -> bool: return visible)
	_show(is_built())
	if DevHooks.has("open-locker"):  # [ui7] screenshots: --open-locker=bots [--locker-design]
		YardBuilds.mark_built("locker")
		_show(true)
		get_tree().create_timer(DevHooks.get_f("open-locker-at", 6.0)).timeout.connect(_dev_open)
	YardBuilds.events.built.connect(_on_built)  # a method: the static signal drops it when we're freed


func _on_built(id: String) -> void:
	if id == "locker":
		_show(true)


## Shown and solid only once it is built (an unbuilt Locker was an invisible wall on its spot).
func _show(on: bool) -> void:
	visible = on
	for c: Node in find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).set_deferred("disabled", not on)


## [yard] A chunky two-door kit locker (systems/camp/yard_art.gd YardArt.locker): plinth, teal
## shell, cream louvred doors, a helmet rack and a thin cyan status seam. It only shows once built,
## so it is always powered.
func _build_mesh() -> void:
	var m: MeshInstance3D = YardArt.locker().mi(0.12, "LockerBody")
	add_child(m)
	YardArt.set_powered(m, true)
	# A physical illuminated sign, occluded by walls like the cabinet itself.
	var sign := Label3D.new()
	sign.name = "LockerSign"
	sign.text = tr("LOCKER")
	sign.font_size = 50
	sign.pixel_size = 0.004
	sign.outline_size = 12
	sign.outline_modulate = Color("#102432")
	sign.modulate = Color("#90faff")
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign.position.y = 2.48
	sign.visibility_range_end = 32.0
	add_child(sign)
	YardArt.solid(self, Vector3(1.3, 2.2, 0.75), Vector3(0, 1.1, 0), "LockerSolid")


## Opens the Locker over the game (Esc / B or Close shuts it).
func open() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	_overlay = LockerPanel.open_overlay(world)
	Audio.play("click", 1.0, -6.0)  # like the Workbench and the Bot Bay (the Locker opened in silence)
	_overlay.tree_exited.connect(func() -> void: _overlay = null)


## [ui7] Dev: opens the Locker on a section (--open-locker=lumi|bots|rocket); --locker-design paints
## the Scoopie design (treads, a top hat, mint glow, neon underglow) so the shot shows one applied.
func _dev_open() -> void:
	var sec: String = DevHooks.get_s("open-locker", "bots")
	if DevHooks.has("locker-design"):
		var fl: Fleet = world.get("fleet") as Fleet
		for id: String in ["treads", "top_hat"]:
			RobotBuilder.add_part(id)
		if not ("livery_neon" in Contracts.owned()):
			Contracts.owned().append("livery_neon")
		if not Designs.is_unlocked("sprout"):
			Designs.unlocked().append("sprout")
		RobotDesign.set_part(fl, "scoopie", "mobility", "treads")
		RobotDesign.set_part(fl, "scoopie", "topper", "top_hat")
		RobotDesign.set_field(fl, "scoopie", "glow", "mint")
		RobotDesign.set_field(fl, "scoopie", "livery", "livery_neon")
	open()
	if _overlay:
		for n: Node in _overlay.find_children("*", "", true, false):
			if n is LockerPanel:
				(n as LockerPanel).set_editing("target:" + sec if sec in ["lumi", "glim"] else sec)
				break
