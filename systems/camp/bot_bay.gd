class_name BotBay
extends Node3D
## [v10pace] The Bot Bay as its own machine (owner: "Make the bot bay another thing like the tool
## bench. seperate from other stuff"): a robot assembly bay in the yard. It is built once per base
## (the workbench, Upgrades, Base: data/builds.json "bot_bay"; price and conditions in
## data/workbench.json tiers[1]); walk up, press E, and its own screen opens: build and upgrade
## robots, nothing else (UpgradesScreen in solo mode, ui/upgrades_screen.gd). The workbench has no
## Bots tab any more. Robots built here roll out of this bay, so they start work at this base.
##
## One per base. `key` names the base: HOME ("0") is the start yard, whose state is the old
## "Workbench Mk II: Bot Bay" tier (BenchTiers.tier() >= 2), so a save that had the Bots tab has
## the bay standing. Any other key (a far base: its site index as text) is kept in
## GameState.orbit["bot_bays"][key] (BotBay.built(key) / BotBay.mark_built(key)). A far base:
##   var b := BotBay.new(); parent.add_child(b)      # any parent: the site's prefab, the world
##   b.setup(world, str(site))                         # world = the slice (fleet, hub, interactables)
##   b.transform = local_xf; b.reseat()                # or b.place(global_xf)
##   BotBay.mark_built(str(site))                      # when it is bought there: it shows itself
## Nothing in here reads the start site or GameState.world.
## The unbuilt spot is marked on the ground by BuildSpot (systems/camp/build_spot.gd).

const HOME: String = "0"
const REACH: float = 2.6
## Flat-yard fallback spot (the globe uses the site's "bot_bay" anchor).
const POS := Vector3(8.0, 0.0, 7.0)
## Footprint (m): the build spot's outline and the keep-clear.
const SIZE := Vector2(3.2, 2.6)

static var events: BayEvents = BayEvents.new()

var world: Node
var key: String = HOME
var screen: UpgradesScreen
var _anchor: Node3D
var _pad: MeshInstance3D
var _shell: MeshInstance3D
var _leaving: Dictionary = {}  # {n, bot, t}: one of the first three robots on its way out
var _order_sign: Label3D
var _busy_t: float = 0.0
var _check_t: float = 0.0
var _riding: Dictionary = {}  # SphereBot -> true: robots standing on the deck

## The deck robots roll out over: its running surface and front edge (local metres), and a wheel.
const DECK_Y: float = 0.097
const DECK_EDGE := Vector2(1.55, 1.18)  # +-x, +z
const DECK_BACK_Z: float = -1.3
const WHEEL_R: float = 0.14
## Half the wheel track, the front axle and the back axle of a robot (robot space, forward -Z).
const WHEELS := Vector3(0.36, -0.26, 0.27)
const WHEELS_HAUL := Vector3(0.4, -0.36, 0.5)
const RIDE_M: float = 3.0
## The round badge on the roof (local metres).
const BADGE := Vector3(0, 3.0, 0.5)
const BADGE_R: float = 0.25
const RIDE_SEEN_M: float = 45.0


class BayEvents:
	extends RefCounted
	@warning_ignore("unused_signal")
	signal built(key: String)


static func built(p_key: String = HOME) -> bool:
	if p_key == HOME:
		return BenchTiers.tier() >= 2
	return bool((GameState.orbit.get("bot_bays", {}) as Dictionary).get(p_key, false))


## A far base's bay is bought (the start yard's goes through BenchTiers.buy).
static func mark_built(p_key: String) -> void:
	if p_key == HOME:
		GameState.flags["bench_tier"] = maxi(BenchTiers.tier(), 2)
	else:
		if not (GameState.orbit.get("bot_bays") is Dictionary):
			GameState.orbit["bot_bays"] = {}
		(GameState.orbit["bot_bays"] as Dictionary)[p_key] = true
	events.built.emit(p_key)


## The bay of base `p_key` in this world (null when none was set up).
static func of(p_world: Node, p_key: String = HOME) -> BotBay:
	if p_world == null:
		return null
	for n: Node in p_world.get_tree().get_nodes_in_group("bot_bay") if p_world.is_inside_tree() else []:
		if n is BotBay and (n as BotBay).key == p_key:
			return n as BotBay
	return null


static var _paint: BaseMaterial3D


## [h4] The bay's broad pale roof took the low morning sun like a mirror: it burned white through
## the whole first hour, as if a lamp were on fire up there. Its paint is old and dull now. The same
## maps and the same shader as the yard's other machines, so nothing new is compiled.
static func _chalk(shell: MeshInstance3D) -> void:
	for s: int in shell.mesh.get_surface_count():
		var was := shell.mesh.surface_get_material(s) as BaseMaterial3D
		if was == null or was.resource_name != "Yard":
			continue
		if _paint == null:
			_paint = was.duplicate() as BaseMaterial3D
			var dull := Image.create(4, 4, false, Image.FORMAT_RGB8)
			dull.fill(Color(0.92, 0.92, 0.92))
			_paint.roughness_texture = ImageTexture.create_from_image(dull)
			_paint.metallic = 0.35
			_paint.metallic_specular = 0.2
		(shell.get_meta("yard_lod")[2] as Dictionary)["Yard"] = _paint  # kept when the quality changes
		shell.set_surface_override_material(s, _paint)


func setup(p_world: Node, p_key: String = HOME) -> void:
	world = p_world
	key = p_key
	name = "BotBay" if key == HOME else "BotBay_%s" % key
	add_to_group("bot_bay")
	var parts: Array[MeshInstance3D] = YardModels.bot_bay(self)
	_pad = parts[1]
	_chalk(parts[0])
	_shell = parts[0]
	YardArt.solid(self, Vector3(SIZE.x - 0.2, 2.6, 0.5), Vector3(0, 1.3, -0.95), "BayBack")
	for s: float in [-1.0, 1.0]:
		YardArt.solid(self, Vector3(0.4, 2.6, 1.9), Vector3(s * 1.3, 1.3, -0.2), "BaySide")
	var shell: Array[MeshInstance3D] = [_shell]
	var far := get_node_or_null("BayFar") as MeshInstance3D
	if far:
		shell.append(far)
	YardArt.view_wall(self, Vector3(SIZE.x, 3.2, 2.56), Vector3(0, 1.6, -0.08), shell)
	process_priority = 1  # after the robots have moved (_ride)
	position = POS
	_anchor = Node3D.new()
	_anchor.name = "BotBayReach"
	world.add_child(_anchor)
	reseat()
	if world.get("interactables") != null:
		var entry := (world.interactables as Interactables).register(_anchor, REACH,
			func() -> String: return tr("E   open the Bot Bay"),
			func() -> void: open(),
			func() -> bool: return visible)
		entry["bay"] = true
	_show(built(key))
	events.built.connect(_on_built)  # methods: the static signals drop them when we're freed
	YardBuilds.events.built.connect(_on_yard_built)
	EventBus.robot_built.connect(_on_robot_built)
	if DevHooks.has("open-botbay") and key == HOME:  # dev (shots): --open-botbay[=S] builds it and opens its screen S s in
		mark_built(HOME)
		Research.grant("salvage_logic")  # as BenchTiers.buy: the Scoopie can be built
		_dev_open.call_deferred()


## Deferred from setup (--open-botbay) as a method: the engine drops it if this node is freed first (tests/test_deferred_calls.gd).
func _dev_open() -> void:
	await DevHooks.wait_wall(DevHooks.get_f("open-botbay", 100.0))
	if is_inside_tree():
		open()


## Puts the bay (and its E spot) at a world transform: the site's anchor.
func place(xf: Transform3D) -> void:
	global_transform = xf
	reseat()


## Moves the E spot to the bay after its transform was set.
func reseat() -> void:
	if _anchor and is_inside_tree():
		_anchor.global_position = stand_point()


## Where a robot built here rolls out: the bay's round pad.
func build_point() -> Vector3:
	var at: Vector3 = global_transform * Vector3(0, 0, 0.5)
	return at + OrbitUp.up(at) * 0.25


## Leave the open mouth toward the clear side of Lumi. The first Scoopie
## has only 1.6 seconds of driving before it turns and lifts its scoop.
func rollout_direction(lumi: Node3D) -> Vector3:
	var pos := to_local(lumi.global_position) if is_instance_valid(lumi) else Vector3.ZERO
	var side := -1.0 if pos.x > 0.0 else 1.0
	# From a step back in the middle, either side is clear. Take the one
	# that puts the wave farther from Lumi's silhouette in the current view.
	if pos.z > 2.5 and absf(pos.x) < 0.5:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var right := cam.global_basis.x
			var gap := (stand_point() - lumi.global_position).dot(right)
			side = 1.0 if gap * global_basis.x.dot(right) > 0.0 else -1.0
			# The wall can shorten the camera arm at the door. Check both
			# expected head positions before sending the wave out of frame.
			var head := stand_point() + global_basis.y * 0.65
			var wing := global_basis.x * (1.25 * side)
			if not cam.is_position_in_frustum(head + wing) and cam.is_position_in_frustum(head - wing):
				side = -side
	return global_basis * Vector3(0.6 * side, 0.0, 0.8)


## Where Lumi stands to use it (the E spot, the card's beam): in front of the bay mouth.
func stand_point() -> Vector3:
	return global_transform * Vector3(0, 0, 2.0)


func _show(on: bool) -> void:
	visible = on
	for c: Node in get_children():
		if c is StaticBody3D:
			for sh: Node in c.get_children():
				if sh is CollisionShape3D:
					(sh as CollisionShape3D).disabled = not on


func _on_built(p_key: String) -> void:
	if p_key == key:
		_show(true)


func _on_yard_built(id: String) -> void:
	if id == "bot_bay" and key == HOME:
		_show(built(key))


## A robot was built: if it was at this bay's screen, the pad lights up, and the very first one
## closes the screen so the player watches it roll out.
func _on_robot_built(_n: String) -> void:
	if not is_open():
		return
	flash_build()
	var v: Variant = GameState.stats.get("robots_built", 0.0)
	if (v is float or v is int) and int(v) <= 3 and not Settings.reduced_motion:
		_leaving = {"n": int(v), "bot": null, "t": 0.0}
	if (v is float or v is int) and float(v) <= 1.0:
		screen.close_screen.call_deferred()


## Opens the Bot Bay's own screen (Esc, Tab or Close shuts it).
func open() -> void:
	if not built(key):
		return
	if screen == null or not is_instance_valid(screen):
		screen = UpgradesScreen.new()
		screen.solo = "bots"
		screen.name = "BotBayScreen"
		screen.fleet = world.get("fleet")
		screen.hub = world.get("hub")
		screen.build_at = build_point
		world.add_child(screen)
		screen.closed.connect(_on_closed)
	if screen.is_open:
		return
	var so: Variant = world.get("orbit")
	if so != null and (so as Object).has_method("set_input"):
		so.call("set_input", false)
	screen.open_screen()


func is_open() -> bool:
	return screen != null and is_instance_valid(screen) and screen.is_open


func _on_closed() -> void:
	var so: Variant = world.get("orbit")
	if so != null and (so as Object).has_method("on_modal_closed"):
		so.call("on_modal_closed")


## A robot is being put together: the pad and its light glow for a few seconds.
func flash_build() -> void:
	_busy_t = 4.0
	YardArt.set_powered(_pad, true)


## A robot is being put together in here.
func is_building() -> bool:
	var fleet := world.get("fleet") as SphereFleet if world and visible else null
	return fleet != null and float((fleet.bay_orders().get(key, {}) as Dictionary).get("left", 0.0)) > 0.0


## The shell jumps a little, as if hit from inside (only its looks), and stands still again.
func knock(much: float) -> void:
	if Settings.reduced_motion or _shell == null:
		return
	_shell.create_tween().tween_method(func(t: float) -> void:
		_shell.position = Vector3(sin(t * 40.0) * 0.02, absf(sin(t * PI * 2.0)) * 0.015, 0) * much * (1.0 - t), 0.0, 1.0, 0.22)


const LEAVE_S: float = 1.6  # after this it stops and looks round (SphereCrew._hello)


## How robot number `n` built here holds itself `t` seconds into rolling out, on top of its drive: the
## first looks left and right in the door, the second comes out backwards, the third's shoulder meets
## the door frame. Looks only: where it drives is the crew's.
static func leave_pose(n: int, t: float) -> Transform3D:
	if t >= LEAVE_S:
		return Transform3D.IDENTITY
	match n:
		1:
			return Transform3D(Basis(Vector3.UP, sin(t / LEAVE_S * TAU) * 0.7), Vector3.ZERO)
		2:
			return Transform3D(Basis(Vector3.UP, PI * (1.0 - smoothstep(0.95, LEAVE_S, t))), Vector3.ZERO)
		3:
			var k: float = maxf(0.0, 1.0 - absf(t - 0.62) / 0.12) if t < 0.62 else maxf(0.0, 1.0 - (t - 0.62) / 0.5)
			return Transform3D(Basis.from_euler(Vector3(0.12 * k, sin(t * 26.0) * 0.12 * k, 0.16 * k)), Vector3(0, 0, 0.12 * k))
	return Transform3D.IDENTITY


## `bot` (the first seen on the deck after the build) leaves its own way.
func _leave(bot: SphereBot, delta: float) -> Transform3D:
	if _leaving.is_empty() or (_leaving["bot"] != null and _leaving["bot"] != bot):
		return Transform3D.IDENTITY
	var was: float = _leaving["t"]
	_leaving["bot"] = bot
	if is_open():  # nobody moves under the Bay's screen
		delta = 0.0
	_leaving["t"] = was + delta
	if _leaving["n"] == 3 and was < 0.62 and was + delta >= 0.62:
		knock(1.3)
		Audio.play_machine("clunk", self, 1.2, -10.0)
	var pose := leave_pose(_leaving["n"], was + delta)
	if was + delta >= LEAVE_S:
		_leaving = {}
	return pose


func _refresh_order_sign() -> void:
	var fleet := world.get("fleet") as SphereFleet if world else null
	var order: Dictionary = fleet.bay_orders().get(key, {}) if fleet else {}
	if order.is_empty():
		if _order_sign:
			_order_sign.hide()
		return
	if not _order_sign:
		_order_sign = Label3D.new()
		_order_sign.name = "Assembly"
		_order_sign.font_size = 48
		_order_sign.pixel_size = 0.004
		_order_sign.outline_size = 22
		_order_sign.outline_modulate = Color("#092130")
		_order_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		# Beside the roof badge, from whichever side it is read: across it neither could be read, and
		# over it the compass covers the text for a player standing at the bay.
		_order_sign.position = BADGE
		_order_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_order_sign.offset.x = (BADGE_R + 0.08) / _order_sign.pixel_size
		_order_sign.visibility_range_end = 45.0
		add_child(_order_sign)
	var model := tr(str(Economy.robots[order.type].name))
	var seconds := ceili(float(order.left))
	_order_sign.modulate = Color("#91f5ff") if seconds else Color("#95ffbd")
	_order_sign.text = "%s · %02d:%02d" % [model, seconds / 60, seconds % 60] if seconds else tr("Release %s") % model
	_order_sign.show()


func _process(delta: float) -> void:
	_check_t += delta
	if _check_t >= 0.5:  # the state is the truth (a load, a dev jump): stand when built
		_check_t = 0.0
		_refresh_order_sign()
		if visible != built(key):
			_show(built(key))
	if _busy_t > 0.0:
		_busy_t -= delta
		if _busy_t <= 0.0:
			YardArt.set_powered(_pad, false)
	_ride(delta)


# --- Robots on the deck ------------------------------------------------------------------------------

## The crew drives on the planet's ground, and the bay's deck stands about 10 cm above it: a robot on
## the deck is drawn on top of it, each wheel coming down over the front edge as it gets there.
func _ride(delta: float = 0.0) -> void:
	var fleet := world.get("fleet") as SphereFleet if visible and world else null
	var cam: Camera3D = get_viewport().get_camera_3d() if fleet and fleet.crew and fleet.crew.swarm else null
	var on: Dictionary = {}
	if cam and cam.global_position.distance_squared_to(global_position) < RIDE_SEEN_M * RIDE_SEEN_M:
		for bot: SphereBot in fleet.crew.swarm.bots:
			var near: float = RIDE_M if _leaving.get("bot") != bot else RIDE_M * 2.0  # it turns the right way round first
			if bot.visual and bot.global_position.distance_squared_to(global_position) < near * near:
				var pose := deck_pose(bot.global_transform, WHEELS_HAUL if bot.visual.get("type_id") == "haulbug" else WHEELS)
				if not _leaving.is_empty() and bot == _newest(fleet):
					pose *= _leave(bot, delta)
				bot.visual.transform = pose
				if pose != Transform3D.IDENTITY:
					on[bot] = true
					# Its glow and contact shade lie on the deck too (its own ray finds the paving under it).
					var glow := bot.visual.get("_ground") as Node3D
					if glow:
						glow.position.y = 0.02
	for bot: Variant in _riding:
		if not on.has(bot) and is_instance_valid(bot) and (bot as SphereBot).visual:
			(bot as SphereBot).visual.transform = Transform3D.IDENTITY
	_riding = on


func _newest(fleet: SphereFleet) -> SphereBot:
	var bot: Variant = (fleet.crew.units[-1] as Dictionary).get("bot") if not fleet.crew.units.is_empty() else null
	return bot as SphereBot if is_instance_valid(bot) else null


## How a robot whose body stands at `at` (world, on the ground) sits on the deck, in its own space.
func deck_pose(at: Transform3D, wheels: Vector3) -> Transform3D:
	var to_bay: Transform3D = global_transform.affine_inverse() * at
	var fl: float = _rise(to_bay * Vector3(-wheels.x, 0, wheels.y))
	var fr: float = _rise(to_bay * Vector3(wheels.x, 0, wheels.y))
	var bl: float = _rise(to_bay * Vector3(-wheels.x, 0, wheels.z))
	var br: float = _rise(to_bay * Vector3(wheels.x, 0, wheels.z))
	if fl + fr + bl + br <= 0.0:
		return Transform3D.IDENTITY
	var front: float = (fl + fr) * 0.5
	var back: float = (bl + br) * 0.5
	var pitch: float = atan2(front - back, wheels.z - wheels.y)
	var roll: float = atan2((fr + br - fl - bl) * 0.5, wheels.x * 2.0)
	var mid: float = lerpf(front, back, -wheels.y / (wheels.z - wheels.y))  # under the body's origin
	return Transform3D(Basis.from_euler(Vector3(pitch, 0, roll)), Vector3(0, mid, 0))


## How far the deck lifts a wheel whose foot is at `p` (bay space): a wheel over the edge still leans
## on it until it is a little way out.
func _rise(p: Vector3) -> float:
	var out: float = maxf(maxf(absf(p.x) - DECK_EDGE.x, p.z - DECK_EDGE.y), DECK_BACK_Z - p.z)
	var top: float = DECK_Y
	if out > 0.0:
		if out >= WHEEL_R:
			return 0.0
		top += sqrt(WHEEL_R * WHEEL_R - out * out) - WHEEL_R
	return maxf(top - p.y, 0.0) if top > 0.0 else 0.0
