class_name Telescope
extends Node3D
## [scope] The Telescope: a small observatory at the base (bought in the Hub tab, ui/telescope_panel.gd).
## E at its door opens the telescope view (ui/telescope_view.gd): pick another world you've visited
## and watch its crew at work. While in use the dome's two shells part and the optical tube rises.
## The look: systems/camp/machines/telescope_model.gd (tools/yard_build/machines/telescope.py).
## Built once per district: GameState.world["telescope"] = {"built": true}. data/telescope.json.
## It also counts play time for the crews on the other visited worlds (systems/remote_progress.gd),
## whether or not a telescope is built (robots work everywhere; the telescope just lets you watch).
## Dev: --scope (build it free here), --scope-sample (a sample visited world with no save),
##      --open=scope[=N] (open the view; N = world list index to zoom straight in), --scope-open (dome open).

signal used

var world: Node
var data: Dictionary = {}
var view: TelescopeView
var _model: Node3D
var _shell_l: Node3D
var _shell_r: Node3D
var _tube: Node3D
var _lift: Node3D
var _open: float = 0.0
var _open_target: float = 0.0
var _t: float = 0.0
var _anchor: Node3D


func _ready() -> void:
	add_to_group("telescope")
	add_to_group("persist")
	process_mode = Node.PROCESS_MODE_ALWAYS
	data = RemoteProgress.cfg()
	if DevHooks.has("scope-sample") and RemoteProgress.sample.is_empty():
		RemoteProgress.make_sample()
	if DevHooks.has("scope"):
		state()["built"] = true
	if built():
		_spawn(false)
	view = TelescopeView.new()
	view.name = "TelescopeView"
	view.world = world
	view.closed.connect(_on_view_closed)
	add_child(view)
	# Remote progress: every second of play counts for the crews on the other visited worlds
	# (sim_tick stands still while the game is paused or loading; nothing counts while it is closed).
	EventBus.sim_tick.connect(_on_sim_tick)
	if DevHooks.has("scope-open"):
		_open_target = 1.0
		_open = 1.0
	if DevHooks.has("scope-debug"):
		print("[scope] ready built=%s open=%s" % [str(built()), DevHooks.get_s("open", "")])
	if DevHooks.get_s("open", "") == "scope":
		_dev_open_view.call_deferred()


## Deferred from _ready (--open=scope) as a method: the engine drops it if this node is freed first (tests/test_deferred_calls.gd).
func _dev_open_view() -> void:
	open_view(int(DevHooks.get_f("scope-pick", -1.0)))


func _on_sim_tick(dt: float) -> void:
	RemoteProgress.tick(dt)


static func of(n: Node) -> Telescope:
	if n == null or not n.is_inside_tree():
		return null
	return n.get_tree().get_first_node_in_group("telescope") as Telescope


func state() -> Dictionary:
	if not GameState.world.has("telescope") or not (GameState.world["telescope"] is Dictionary):
		GameState.world["telescope"] = {}
	return GameState.world["telescope"]


func persist_save() -> void:
	state()["built"] = built()
	RemoteProgress.flush()  # the other worlds' away counts go to disk with every save


func built() -> bool:
	return bool(state().get("built", false)) or _model != null


func hub_level() -> int:
	if world and world.get("hub") != null:
		return int(world.hub.level)
	return int(GameState.world.get("hub_level", 1))


## The research project that opens the telescope before its base level does.
static func research_id() -> String:
	return str(RemoteProgress.cfg().get("requires_research", "observatory"))


## The cost with "parts" mapped to the game's parts currency (the money rework) or bolts.
static func cost() -> Dictionary:
	var c: Dictionary = (RemoteProgress.cfg().get("cost", {"cubes": 6000, "parts": 40}) as Dictionary).duplicate()
	if c.has("parts"):
		var pid: String = "parts" if GameState.currencies.has("parts") else "bolts"
		if pid != "parts":
			c[pid] = c["parts"]
			c.erase("parts")
	return c


## "" when it can be built now, else why not.
func block_reason() -> String:
	if built():
		return tr("Built.")
	var rid: String = Telescope.research_id()
	var lv: int = HubBuilds.base_level("telescope")
	if hub_level() < lv and not (Research.exists(rid) and Research.has(rid)):
		return tr("Requires base level %d or research: %s.") % [lv, tr(str(Research.def(rid).get("name", rid))) if Research.exists(rid) else rid]
	if not Hub.can_pay(cost()):
		return tr("Not enough materials.")
	return ""


func build() -> bool:
	if block_reason() != "" or not Hub.pay(cost()):
		return false
	state()["built"] = true
	_spawn(true)
	GameState.inc_stat("telescopes_built")
	Audio.play("buy", 0.85, -2.0)
	EventBus.toast.emit(tr("Telescope built. Walk up to it and press {interact} to look across the system."), "info")
	return true


# --- Use -------------------------------------------------------------------------------------

func open_view(pick: int = -1) -> void:
	if view == null or view.is_open:
		return
	_open_target = 1.0
	if world and world.get("patch") != null and world.patch.input is PlayerInput:
		(world.patch.input as PlayerInput).enabled = false
	if world and world.get("cam") != null:
		world.cam.input_enabled = false
	Audio.play("whoosh", 0.7, -10.0)
	used.emit()
	GameState.inc_stat("telescope_uses")
	# The dome parts first, then the view opens (a beat to see it, not long).
	var delay: float = 0.0 if DevHooks.get_s("open", "") == "scope" else 0.7
	if delay <= 0.0:
		view.open_view(pick)
	else:
		get_tree().create_timer(delay).timeout.connect(_open_after_dome.bind(pick))


## The dome has parted. A screen opened meanwhile (Esc: the pause menu; the map) keeps the screen:
## the view came up on top of it, and closing the view unpaused the game under it. That screen
## gives Lumi's keys back when it closes.
func _open_after_dome(pick: int) -> void:
	if world and world.has_method("any_screen_open") and bool(world.call("any_screen_open")):
		_open_target = 0.0
		return
	view.open_view(pick)


func _on_view_closed() -> void:
	_open_target = 0.0
	if world and world.has_method("_on_modal_closed"):
		world._on_modal_closed()


func _process(delta: float) -> void:
	if _model == null:
		return
	_t += delta
	_open = move_toward(_open, _open_target, delta * 0.9)
	_pose()


## Puts the dome's halves, the tube and its fork where `_open` (0 closed .. 1 open) and the time say.
func _pose() -> void:
	var e: float = _open * _open * (3.0 - 2.0 * _open)
	# The shells swing a little and slide apart on their rails: a clean slit, not a cracked egg.
	_shell_l.rotation.z = deg_to_rad(16.0) * e
	_shell_r.rotation.z = -deg_to_rad(16.0) * e
	_shell_l.position.x = -1.6 - 0.32 * e
	_shell_r.position.x = 1.6 + 0.32 * e
	_tube.rotation.x = deg_to_rad(25.0 + 32.0 * e)
	_tube.position.y = 1.7 + 0.35 * e
	_lift.position.y = _tube.position.y
	_model.get_node("Dome").rotation.y = sin(_t * 0.05) * 0.25


# --- Model -----------------------------------------------------------------------------------

func _pos() -> Vector3:
	var p: Array = data.get("pos", [-4.4, -6.2])  # [camp] the back edge of the yard
	return Vector3(float(p[0]), 0.0, float(p[1]))


## [camp] Where Lumi stands to use it (in front of the door), built or not.
func door_point() -> Vector3:
	var local: Vector3 = _pos() + Basis(Vector3.UP, deg_to_rad(float(data.get("yaw_deg", 30.0)))) * Vector3(0, 0, 2.2)
	return to_global(local) if is_inside_tree() else local  # [orbB] world space (this node sits on the globe's anchor)


static func _mat(c: Color, rough: float, metal: float = 0.0, coat: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if coat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = coat
		m.clearcoat_roughness = 0.2
	return m


static func _glow_mat(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _spawn(animate: bool) -> void:
	if _model != null:
		return
	_model = Node3D.new()
	_model.name = "Observatory"
	_model.position = _pos()
	_model.rotation.y = deg_to_rad(float(data.get("yaw_deg", 90.0)))
	add_child(_model)
	# [machines] The look is modelled (systems/camp/machines/telescope_model.gd, assets/yard/telescope.glb):
	# the pad, drum, door, gutter, ladder, cabinet and pier are one part; what moves has its own.
	TelescopeModel.body(_model)
	var door := Node3D.new()
	door.position = Vector3(0, 0, 1.6)
	_model.add_child(door)
	var sign_l := Label3D.new()
	sign_l.text = tr("OBSERVATORY")
	sign_l.font_size = 26
	sign_l.pixel_size = 0.004
	sign_l.modulate = Color(0.85, 0.95, 1.0, 0.8)
	sign_l.outline_size = 0
	sign_l.position = Vector3(0, 1.3, 0.14)
	door.add_child(sign_l)
	# Dome: a ring that turns on the drum's track and two halves that part on hinges along its rim.
	var dome := Node3D.new()
	dome.name = "Dome"
	dome.position = TelescopeModel.DOME_AT
	_model.add_child(dome)
	TelescopeModel.ring(dome)
	_shell_l = Node3D.new()
	_shell_l.name = "ShellL"
	_shell_l.position = Vector3(-TelescopeModel.HINGE_X, 0, 0)
	dome.add_child(_shell_l)
	_shell_r = Node3D.new()
	_shell_r.name = "ShellR"
	_shell_r.position = Vector3(TelescopeModel.HINGE_X, 0, 0)
	dome.add_child(_shell_r)
	TelescopeModel.shell(_shell_l, false)
	TelescopeModel.shell(_shell_r, true)
	# The refractor on a fork; the fork and its column rise with the tube, the tube tilts in it.
	_lift = Node3D.new()
	_lift.name = "LiftAt"
	_lift.position = TelescopeModel.PIVOT_AT
	_model.add_child(_lift)
	TelescopeModel.lift(_lift)
	_tube = Node3D.new()
	_tube.name = "TubeAt"
	_tube.position = TelescopeModel.PIVOT_AT
	_model.add_child(_tube)
	TelescopeModel.tube(_tube)
	_pose()
	_anchor = Node3D.new()
	_anchor.position = _model.position + Basis(Vector3.UP, _model.rotation.y) * Vector3(0, 0, 2.2)
	add_child(_anchor)
	var col := StaticBody3D.new()
	# Crew routes can be sampled on the first frame of the rise animation.
	col.set_disable_scale(true)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.75
	cyl.height = 3.2
	cs.shape = cyl
	cs.position = Vector3(0, 1.6, 0)
	col.add_child(cs)
	_model.add_child(col)
	if world and world.get("interactables") != null:
		world.interactables.register(_anchor, float(data.get("use_range", 3.4)), func() -> String: return tr("E   Telescope: look across the system"), open_view)
	if animate:
		_model.scale = Vector3(1, 0.02, 1)
		create_tween().tween_property(_model, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Vfx.burst("sparkle", _model.global_position + _model.global_basis.y.normalized() * 2.0, Color(0.7, 0.9, 1.0), 1.0)  # [orbB] local up
