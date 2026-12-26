class_name Camp
extends Node
## [camp] The landing yard (owner playtest #2, "Landing site / start area"). A fresh base starts
## with only the escape pod (story/crash_site.gd, intro2) and a BROKEN workbench;
## the rest of the yard is clear and the world beyond is fully trashed.
##   - The workbench starts broken (tilted on a buckled leg, tools in the dirt, sparking). The first
##     E there plays a short repair: Lumi turns to it and welds it back together with the claw
##     beam. After that E opens the workbench as before. State: GameState.world.camp.bench.
##   - Old Town's lean-to, generator and street lamp, and the yard's poles, crates and festoons
##     (planet/street_dressing.gd "Yard" layer) arrive with hub level 2.
##   - The composter stays hidden until something has grown (it only works then anyway).
##   - The radio and the robot nursery are Hub-tab builds (systems/camp/yard_builds.gd).
##   - The trash bin and its scale are a marked spot until the player builds them there with E, for
##     free (nothing can be earned without them). State: GameState.world.camp.bin.
##   - The trash bin (automation/trash_bin.gd) upgrades with E at the bin.
##   - Every yard interactable sits at least data/camp.json min_gap metres from the next one, and
##     every prompt names the thing it opens. `--camp-report` prints the yard's interactables.
## Dev: --camp-broken (start with the bench broken even on a loaded save), --camp-fixed (repaired),
##      --camp-repair (start the repair after 1 s), --camp-built=radio+nursery (build them free),
##      --camp-bin=N (trash bin level), --camp-report, --camp-buy=conveyor+auto_baler[+recycler]
##      (buy stations live after --camp-buy-at=S s, with their reveal).

const BIN_ANCHOR := Vector3(2.0, 0.0, -3.2)  # [camp2] front-right of the bin, off the plate, clear of the signal tower
const BIN_REACH: float = 1.6
## [v10pace] The marked spot on the launch pad where the shuttle is built (m).
const SHUTTLE_SPOT := Vector2(5.0, 6.0)

var world: Node
var repairing: bool = false
var _bench: Node3D
var _bench_xf: Transform3D
var _tools: Array = []  # [node, home transform, broken transform]
var _spark_t: float = 0.0
var _bin_anchor: Node3D
var camera_bot: CameraBot  # [camp3]


static func attach(slice: Node) -> Camp:
	var c := Camp.new()
	c.name = "Camp"
	c.world = slice
	slice.add_child(c)
	c._setup()
	return c


## [v5load] On the globe the loader's build waits for this setup (BuildBudget.idle), so it may hand
## frames back between its steps. The flat game and budget-less runs stay synchronous.
func _slice(at: String) -> void:
	if world.get("orbit") != null:
		await BuildBudget.check(at)


static func of(slice: Node) -> Camp:
	return slice.get_node_or_null("Camp") as Camp if slice else null


static func cfg() -> Dictionary:
	return YardBuilds.cfg()


# --- State ------------------------------------------------------------------------------------

## Whether this base's workbench works. Saves from before the camp rework (a district that was
## already played) count as repaired, and so does any base where something was bought already.
static func bench_ok() -> bool:
	bin_ok()  # reads whether this yard is new before the bench's key says it isn't
	var st: Dictionary = YardBuilds.state()
	if not st.has("bench"):
		st["bench"] = GameState.world.has("field") or int(GameState.stats.get("upgrades_bought", 0)) > 0 or int(GameState.world.get("hub_level", 1)) > 1
	return bool(st["bench"])


## The start yard has a broken workbench to repair. On every later planet there is none at all until
## Lumi builds it on its marked spot (free, like the trash bin: everything else is bought there).
static func bench_missing() -> bool:
	return Homeward.current_planet() > 0 and not bench_ok()


static func set_bench_ok(on: bool) -> void:
	bin_ok()
	YardBuilds.state()["bench"] = on


## Whether this base's trash bin stands. A yard starts without one. A save from before the player
## built it (its workbench is already recorded, or its field) keeps the bin that stood there.
static func bin_ok() -> bool:
	var st: Dictionary = YardBuilds.state()
	if not st.has("bin"):
		st["bin"] = st.has("bench") or GameState.world.has("field") or int(GameState.world.get("hub_level", 1)) > 1
		# The oldest saves reach the globe with an empty yard record: bales were sold on Verdance, so its bin stood.
		if not st["bin"] and Homeward.current_planet() == 0 and int(GameState.stats.get("cubes_cashed", 0)) > 0:
			st["bin"] = true
	return bool(st["bin"])


static func set_bin_ok(on: bool) -> void:
	YardBuilds.state()["bin"] = on


## Dev: a test that starts past the checklist has the bin the checklist builds.
static func stage_bin(at: Node) -> void:
	var camp: Camp = of(at)
	if camp:
		camp.build_bin(false)
	else:
		set_bin_ok(true)


## Old saves keep what they had: the radio and nursery count as built where the player could
## already use them (the radio was always on the bench; a nursery with caretakers in it).
static func migrate() -> void:
	bin_ok()
	var st: Dictionary = YardBuilds.state()
	# A planet world saved before Lumi built his own bench there came with a working one, which
	# CradleMode recorded before the globe selected its landing yard. That world keeps it.
	if GameState.flat_world is Dictionary and GameState.current_hub == 0 and Homeward.current_planet() > 0:
		var kit: Variant = GameState.flat_world.get("camp")
		if kit is Dictionary and is_same(kit.get("bench"), true):
			st["bench"] = true
		elif kit is Dictionary and is_same(kit.get("bench"), false) and not st.has("bench"):
			st["bench"] = false  # a new world: Lumi's upgrades from earlier planets don't mean a bench stands here
	if st.has("migrated"):
		return
	st["migrated"] = true
	if not GameState.world.has("field"):
		return  # a fresh district
	if int(GameState.world.get("hub_level", 1)) >= 2 or str(Radio.st().get("song", "")) != "":
		YardBuilds.mark_built("radio")
	if not Nursery.list().is_empty():
		YardBuilds.mark_built("nursery")


## [camp2] Second pass (everything became a Hub build): whatever already stood in a played
## district counts as built. Before camp2 the lean-to, generator and lamps stood from hub level 2
## at Old Town (always at the other bases), and the compost press once something had grown.
static func migrate2() -> void:
	var st: Dictionary = YardBuilds.state()
	if st.has("migrated2"):
		return
	st["migrated2"] = true
	if not GameState.world.has("field"):
		return  # a fresh district
	if GameState.current_hub != 0 or int(GameState.world.get("hub_level", 1)) >= 2:
		for id: String in ["shack", "generator", "lamps"]:
			YardBuilds.mark_built(id)
	if bool(GameState.flags.get("first_sprout", false)):
		YardBuilds.mark_built("composter")


# --- Setup ------------------------------------------------------------------------------------

func _setup() -> void:
	add_to_group("persist")
	# Before anything reads the state: the slice has already loaded (or not) the district.
	migrate()
	migrate2()  # [camp2]
	CameraBot.migrate(GameState.world.has("field"))  # [camp3]
	if DevHooks.has("camp-broken"):
		set_bench_ok(false)
	elif DevHooks.has("camp-fixed"):
		set_bench_ok(true)
		set_bin_ok(true)
	if DevHooks.has("objective"):  # a jump past the checklist: its bin stands
		set_bin_ok(true)
	if DevHooks.has("camp-built"):
		for id: String in DevHooks.get_s("camp-built", "radio+nursery").split("+", false):
			YardBuilds.mark_built(id)
	# The extras set themselves up before Camp: show what migration / dev hooks just marked built.
	var ex: ExtrasDirector = ExtrasDirector.of(world)
	if ex and ex.radio:
		ex.radio.set_built(YardBuilds.built("radio"), false)
	if ex and ex.nursery:
		ex.nursery.set_built(YardBuilds.built("nursery"), false)
	if DevHooks.has("camp-bin"):
		TrashBin.set_level(int(DevHooks.get_f("camp-bin", 1.0)))
	_bench = (world.get("_ruin_bits") as Dictionary).get("bench") as Node3D
	if _bench:
		_bench_xf = _bench.transform
		for c: Node in _bench.get_children():
			if c is MeshInstance3D and c.get_index() > 0:
				var n: Node3D = c
				var i: int = _tools.size()
				var broken := Transform3D(Basis.from_euler(Vector3(randf_range(-1.2, 1.2), i * 1.7, randf_range(-1.4, 1.4))),
					Vector3(-0.9 + i * 0.42, -0.62 + (0.06 if i % 2 == 0 else 0.0), 0.55 + (i % 3) * 0.12))
				if world.get("orbit") != null:  # [v6qa] the globe's bench stands on its anchor (origin on the ground): the tools
					# lie on the ground by its feet, not 0.6 m under it (the flat bench's origin was higher). In the bench's
					# broken frame: BROKEN_DELTA^-1 * a pose on the ground of the upright bench.
					var rest := Transform3D(Basis.from_euler(Vector3(PI * 0.5 if i % 2 == 0 else 0.0, i * 1.7, 0.25 - i * 0.2)),
						Vector3(-0.9 + i * 0.55, 0.08 if i % 2 == 0 else 0.05, 0.75 + (i % 2) * 0.15))
					broken = BROKEN_DELTA.affine_inverse() * rest
				_tools.append([n, n.transform, broken])
	if _bench and bench_missing():
		var spot: Array = FarYard.SPOTS["bench"]
		BuildSpot.mark(_bench.get_parent(), "bench", spot[2], func() -> bool: return bench_ok(),
			func() -> bool: return not repairing, str(spot[3])).transform = _bench_xf
	_apply_bench(bench_ok(), false)
	var hub: Hub = world.get("hub") as Hub
	BuildBudget.busy += 1  # [v5load]
	await _slice("camp:bench")
	_apply_builds()  # [camp2] everything but the bench is a build
	await _slice("camp:builds")
	var locker := LockerCabinet.new()  # [ui6] the Locker is a yard build: E opens the character builder
	world.add_child(locker)
	locker.setup(world)
	await _slice("camp:locker")
	await YardModels.fetch(YardModels.BAY)
	await YardModels.join_ahead()
	var bay := BotBay.new()  # [v10pace] the Bot Bay is its own machine: E opens its own screen
	world.add_child(bay)
	bay.setup(world)
	BuildSpot.mark(world, "bot_bay", BotBay.SIZE, func() -> bool: return BotBay.built(),
		func() -> bool: return bench_ok() and SignalTower.tier() >= 1, "bot_bay")
	BuildSpot.mark(world, "shuttle", SHUTTLE_SPOT, func() -> bool: return Hub.rocket_built(),
		func() -> bool: return bool(GameState.flags.get("shuttle_plans", false)) and FarYard.rocket_base(PlanetCfg.current_or("verdance")) <= 0, "shuttle")  # [journey] a far pad takes it
	await _slice("camp:bot bay")
	if hub:
		hub.level_changed.connect(func(_l: int) -> void: _apply_builds())  # after the slice's own ruin/level pass
	YardBuilds.events.built.connect(_on_built)
	_register_bin()
	camera_bot = CameraBot.new()  # [camp3] Blink: hidden until built
	world.add_child(camera_bot)
	camera_bot.setup(world)
	BuildBudget.busy -= 1  # [v5load]
	if DevHooks.has("camp-repair"):
		get_tree().create_timer(1.0).timeout.connect(repair_bench)
	if DevHooks.has("camp-buy"):  # buy stations live (with their reveal), e.g. conveyor+auto_baler
		get_tree().create_timer(DevHooks.get_f("camp-buy-at", 2.0)).timeout.connect(_dev_buy)
	if DevHooks.has("camp-report"):
		get_tree().create_timer(DevHooks.get_f("camp-report", 2.0)).timeout.connect(func() -> void: print(report()))


func _dev_buy() -> void:
	var st: Stations = Stations.of(world)
	if st == null:
		return
	GameState.world["hub_level"] = maxi(int(GameState.world.get("hub_level", 1)), 3)
	for id: String in DevHooks.get_s("camp-buy", "conveyor+auto_baler").split("+", false):
		Research.grant(id)
		var c: Dictionary = st.def(id).get("cost", {})
		for k: String in c:
			GameState.add_currency(k if k in ["cubes", "parts", "seeds"] else "parts", BigNum.from_float(float(c[k]) * 2.0))
		print("[camp] buy %s: %s -> %s" % [id, st.block_reason(id), str(st.build(id))])


func persist_save() -> void:
	bench_ok()  # makes sure the key is written


# --- The workbench ----------------------------------------------------------------------------

## The prompt at the bench (names it, says what E does).
func bench_prompt() -> String:
	if repairing:
		return ""
	if not bench_ok():
		return tr("E   Build the workbench") if bench_missing() else tr("E   Fix the workbench")  # [v3clear] verbs first, plain words
	return tr("E   Open the workbench")


func repair_bench() -> void:
	if repairing or bench_ok():
		return
	repairing = true
	var fresh: bool = bench_missing()
	var patch: Node3D = world.get("patch") as Node3D
	var p_in: Variant = patch.get("input") if patch else null
	if p_in is PlayerInput:
		(p_in as PlayerInput).enabled = false
	var target: Vector3 = _bench.global_position + OrbitUp.up(_bench.global_position) * 0.9 if _bench else (world.call("bench_pos") as Vector3)  # [orbB] local up
	if patch and not OrbitUp.on_globe():  # [orbB] the globe's Patch turns through its SphereMotor
		var d: Vector3 = target - patch.global_position
		patch.rotation.y = atan2(-d.x, -d.z)
	var model: Node = patch.get("model") if patch else null
	var dur: float = float(cfg().get("bench_repair_s", 2.6))
	var tw := create_tween()
	# Beam on, weld sparks along the bench, the bench rights itself, the tools hop back up.
	tw.tween_callback(func() -> void:
		if model:
			model.call("beam_at", target)
			model.call("shudder", 0.25)
		Audio.play("servo", 1.1, -6.0))
	var steps: int = 6
	for k: int in steps:
		tw.tween_callback(func() -> void:
			var at: Vector3 = target + (_bench.global_transform.basis.x * lerpf(-0.9, 0.9, float(k) / (steps - 1)) if _bench else Vector3.ZERO)
			if model:
				model.call("beam_at", at)
			Vfx.burst("sparkle", at, Color(1.0, 0.75, 0.35), 0.35)
			Audio.play("tick" if k % 2 == 0 else "clink", randf_range(0.9, 1.3), -8.0))
		tw.tween_interval(dur * 0.5 / steps)
	tw.tween_callback(func() -> void:
		_apply_bench(true, true))  # [sound] the bench's own sound (bench_on) plays on YardArt.events.bench_lit, with its lamp: audio/music_hooks.gd
	tw.tween_interval(dur * 0.5)
	tw.tween_callback(func() -> void:
		if model:
			model.call("beam_at", null)
			model.call("set_happy", 1.0)
		set_bench_ok(true)
		repairing = false
		if p_in is PlayerInput:
			(p_in as PlayerInput).enabled = not SphereCommand.open_in(world)  # the robots' map, opened meanwhile, has the move keys; closing it gives them back
		if not fresh:
			GameState.inc_stat("bench_repaired")
		EventBus.toast.emit((tr("Workbench built! Press %s at it to buy upgrades.") if fresh else tr("Workbench fixed! Earn cubes at the bin, then press %s here to upgrade.")) % Settings.glyph("interact"), "info"))  # [v3clear] the key glyph


## Instant repair, and the trash bin with it (autoplay, tests).
func repair_now() -> void:
	set_bench_ok(true)
	build_bin(false)
	_apply_bench(true, false)


## The broken bench's pose against its upright one (tilted on a buckled leg).
static var BROKEN_DELTA := Transform3D(Basis.from_euler(Vector3(0.06, 0.1, -0.2)), Vector3(0.15, -0.16, 0.05))


## The tools hop back up in front of the cabinet and over the bench top, not through it: how far each
## one's path bows out at its middle (bench space, metres): toolbox, clipboard, oil tin.
const TOOL_ARCS: Array[Vector3] = [Vector3(0, 1.09, 0.38), Vector3(0, 0.64, 0.27), Vector3(0.205, 0.53, 0.34)]


static func tool_path(from: Transform3D, to: Transform3D, over: Vector3, u: float) -> Transform3D:
	var f: float = u * u * (3.0 - 2.0 * u)
	var xf: Transform3D = from.interpolate_with(to, f)
	xf.origin += over * (4.0 * f * (1.0 - f))
	return xf


func _apply_bench(ok: bool, animate: bool) -> void:
	if _bench == null:
		return
	if not ok and bench_missing():  # nothing stands there yet, only the marked spot
		_bench.visible = false
		_set_solid(_bench, false)
		return
	var rises: bool = not _bench.visible
	if rises:
		_bench.visible = true
		_set_solid(_bench, true)
		if animate:
			var rise := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			rise.tween_method(func(k: float) -> void: _bench.transform = _bench_xf.scaled_local(Vector3(1, k, 1)), 0.05, 1.0, 0.7)
			Vfx.burst("dust", _bench.global_position + OrbitUp.up(_bench.global_position) * 0.3, Color(0.7, 0.65, 0.6, 0.6), 1.2)
	var bxf: Transform3D = _bench_xf if ok else _bench_xf * BROKEN_DELTA
	if not animate:
		_bench.transform = bxf
	elif not rises:
		create_tween().tween_property(_bench, "transform", bxf, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var i: int = 0
	for t: Array in _tools:
		var n: Node3D = t[0]
		var xf: Transform3D = t[1] if ok else t[2]
		if not animate or rises:
			n.transform = xf
		else:
			var tw := create_tween()
			tw.tween_interval(0.25 + i * 0.12)
			var from: Transform3D = n.transform
			var over: Vector3 = TOOL_ARCS[mini(i, TOOL_ARCS.size() - 1)]
			tw.tween_method(func(u: float) -> void: n.transform = tool_path(from, xf, over, u), 0.0, 1.0, 0.4)
		i += 1
	YardArt.bench_state(_bench, ok, animate)  # [yard] rust, slumped pegboard and dark lamp until fixed


func _process(delta: float) -> void:
	if bench_ok() or repairing or _bench == null or not _bench.visible:
		return
	# Broken: now and then a short spits sparks from under the top.
	_spark_t -= delta
	if _spark_t <= 0.0:
		_spark_t = randf_range(1.6, 3.4)
		Vfx.burst("sparkle", _bench.global_position + _bench.global_transform.basis.x * 0.6 + OrbitUp.up(_bench.global_position) * 0.75, Color(1.0, 0.8, 0.4), 0.25)


# --- Yard by hub level --------------------------------------------------------------------------

## [camp2] Shows exactly what has been built: the lean-to (its frame, roof, walls and work lamp),
## the generator, the yard lamps (street lamp + the fence pole lamps) and the compost press.
## Nothing appears on its own. At the other bases the lean-to keeps its ruined look by hub level
## (scenes/slice.gd _apply_base_level) once it is built.
## [v6pace] A ruin bit that is still alive, else null (a base rebuild frees the old ones).
static func _live_bit(bits: Dictionary, k: String) -> Node3D:
	var v: Variant = bits.get(k)
	return v as Node3D if is_instance_valid(v) else null


func _apply_builds() -> void:
	var bits: Dictionary = world.get("_ruin_bits")
	var shack: bool = YardBuilds.built("shack")
	for k: String in ["frame", "roof", "back", "side", "lamp", "bulb", "post_l", "post_r"]:
		var n: Node3D = _live_bit(bits, k)  # [v6pace] a rebuilt base frees its old bits: `as` on a freed object is a script error
		if n:
			n.visible = shack and _was_shown(k)
			_set_solid(n, n.visible)  # [pace2] hidden parts must not leave invisible walls (posts, roof)
	var lamps: bool = YardBuilds.built("lamps")
	for k: String in ["street_lamp", "street_light"]:
		var n2: Node3D = _live_bit(bits, k)  # [v6pace]
		if n2:
			n2.visible = lamps and _was_shown(k)
			_set_solid(n2, n2.visible)  # [pace2]
	var gen: Node3D = _live_bit(bits, "generator")  # [v6pace]
	if gen:
		gen.visible = YardBuilds.built("generator")
		_set_solid(gen, gen.visible)  # [pace2]
	YardArt.ground_for_level(world, hub_level())  # [yard] kit ground patch: repaired, restored from L3
	var dressing: Node = world.get("dressing")
	if dressing and dressing.has_method("set_level"):
		var hub: Hub = world.get("hub") as Hub
		dressing.call("set_level", hub.level if hub else 1, false)  # its "Lamps" layer reads YardBuilds
	var comp: Node3D = world.get("composter") as Node3D
	if comp:
		comp.visible = YardBuilds.built("composter")
		_set_solid(comp, comp.visible)  # [pace2]


## Whether the slice's own ruin pass would show this bit (hub level 2+, or Old Town).
func _was_shown(k: String) -> bool:
	var hub: Hub = world.get("hub") as Hub
	var index: Variant = world.get("hub_index")
	var ruined: bool = (hub.level if hub else 1) <= 1 and index != null and int(index) != 0
	return not (ruined and k in ["side", "lamp", "bulb", "street_light"])


func _on_built(id: String) -> void:
	if id == "shuttle":  # [v10pace] its own build on the pad (ShuttleBuild), no machine reveal here
		ShuttleBuild.start(world)
		return
	if id == "glim":  # [v4calm] Glim's own repair moment (systems/glim/glim_director.gd), no machine reveal
		return
	var ex: ExtrasDirector = ExtrasDirector.of(world)
	match id:
		"radio":
			if ex and ex.radio:
				ex.radio.set_built(true, true)
		"nursery":
			if ex and ex.nursery:
				ex.nursery.set_built(true, true)
		"camera_bot":  # [camp3]
			if camera_bot:
				camera_bot.set_built(true)
		_:
			_apply_builds()  # [camp2] lean-to, generator, lamps, compost press
			if id == "lamps":
				_power_on_street_lamp()  # [camp4] world3's flicker-then-on moment
	var at: Vector3 = YardBuilds.pos(id, Vector3.ZERO)
	var bits: Dictionary = world.get("_ruin_bits")
	match id:
		"nursery":
			if ex and ex.nursery:
				at = ex.nursery.global_position
		"shack":
			at = world.call("bench_pos")
		"generator", "lamps":
			var n: Node3D = _live_bit(bits, "generator" if id == "generator" else "street_lamp")  # [v6pace]
			if n:
				at = n.global_position
		"composter":
			var c: Node3D = world.get("composter") as Node3D
			if c:
				at = c.global_position
	var so2: Node = world.get("orbit")
	if so2:  # [orbB] the globe: the build's own anchor on the start site
		at = so2.call("yard_point", id)
	# The Bay already has a reveal and the next task points at it. A queued
	# build toast can outlive the walk there and cover the first hire.
	MachineReveal.reveal(world, tr(str(YardBuilds.def(id).get("name", id))), at, id != "bot_bay")




## [camp4] The yard street lamp comes on with world3's flicker-then-on moment
## (planet/power_fx.gd PowerFx.flicker_on). Loaded by path so this file doesn't depend on
## world3 having landed: without it the lamp just turns on.
func _power_on_street_lamp() -> void:
	var lt: Light3D = (world.get("_ruin_bits") as Dictionary).get("street_light") as Light3D
	if lt == null or not lt.visible or not ResourceLoader.exists("res://planet/power_fx.gd"):
		return
	var fx: Variant = load("res://planet/power_fx.gd")
	if fx is GDScript:
		(fx as GDScript).call("flicker_on", self, [], [lt], 0.4)


# --- The trash bin --------------------------------------------------------------------------------

func _register_bin() -> void:
	var depot: Node3D = world.get("depot") as Node3D
	var ia: Interactables = world.get("interactables") as Interactables
	if depot == null or ia == null:
		return
	_bin_anchor = Node3D.new()
	_bin_anchor.name = "TrashBinReach"
	world.add_child(_bin_anchor)
	_bin_anchor.global_position = depot.global_position + (BIN_ANCHOR - Vector3(0, 0, -1.8))
	var so: Node = world.get("orbit")
	if so:  # [orbB] the globe: the start site's "bin" anchor (orbD)
		_bin_anchor.global_position = so.call("yard_point", "bin")
	ia.register(_bin_anchor, BIN_REACH, bin_prompt, use_bin, func() -> bool: return bin_ok())
	if depot is Depot:
		(depot as Depot).set_standing(bin_ok())
		ia.mark_build(ia.register(depot, Depot.SPOT_REACH, func() -> String: return tr("E   Build the trash bin"),
			func() -> void: build_bin(), func() -> bool: return not bin_ok()), true)


const BIN_TELL_S: float = 2.0


## Builds the trash bin and its scale on their marked spot. Free: it is what earns the first cubes.
func build_bin(animate: bool = true) -> void:
	if bin_ok():
		return
	set_bin_ok(true)
	var depot: Depot = world.get("depot") as Depot if world else null
	if depot:
		depot.set_standing(true, animate)
	TrashBin.events.built.emit()
	var so: SliceOrbit = world.get("orbit") as SliceOrbit if world else null
	if so and is_instance_valid(so.crews) and so.globe and so.globe.site_manager:  # robots go round the bay's lamp post now
		so.crews.refresh_site(so.globe.site_manager.prefab(0))
	if animate:
		await get_tree().create_timer(BIN_TELL_S, false).timeout
		if is_inside_tree() and not is_queued_for_deletion():
			var message := _bin_instruction()
			if message != "":
				EventBus.toast.emit(message, "info")


## During the two-second reveal Lumi can already press, pick up or
## deliver a bale. Ignore deliveries at unrelated outposts.
func _bin_instruction() -> String:
	if not is_instance_valid(world) or int(GameState.stats.get("junk_dumps", 0)) > 0:
		return ""
	var depot := world.get("depot") as Depot
	if depot and depot.cashed > 0:
		return ""
	var pilot := world.get("patch") as Patch
	if pilot and pilot.carried.is_empty() and pilot.prompt == "pick_up":
		return Tutorial.glyphs(tr("Pick up with {interact}. Carry the bale to the scale."))
	var handling := pilot != null and (not pilot.carried.is_empty() or pilot._cubing > 0.0)
	if not handling and Pace.dump_allowed():
		return tr("Trash bin built. Walk up to it to empty your chest.")
	if handling or Pace.automatic_press():
		return tr("Trash bin built. Take bales to the scale.")
	return tr("Trash bin built. Press [%s] for a bale and take it to the scale.") % Settings.bale_prompt()


func hub_level() -> int:
	var hub: Hub = world.get("hub") as Hub
	return hub.level if hub else int(GameState.world.get("hub_level", 1))


func bin_prompt() -> String:
	var nm: String = tr(TrashBin.name_of())
	if TrashBin.next_def().is_empty():
		return tr("E   %s (Lv %d): fully upgraded") % [nm, TrashBin.level()]
	var why: String = TrashBin.block_reason(hub_level())
	# [v3clear] Owner item 41: at the bin the job is emptying the chest (that happens by walking up);
	# an upgrade you can't buy yet is no prompt at all (it read like the bin's own instruction).
	if why != "" or not GameState.can_afford_all(TrashBin.next_cost()):
		return ""
	return tr("E   %s (Lv %d): upgrade to %s for %s") % [nm, TrashBin.level(), tr(TrashBin.name_of(TrashBin.level() + 1)), HubPanel.cost_text(TrashBin.next_cost())]


func use_bin() -> void:
	if TrashBin.upgrade(hub_level()):
		Audio.play("buy", 0.9, -2.0)
		EventBus.toast.emit(tr("Trash bin upgraded: %s. Bales are worth %d%% here.") % [tr(TrashBin.name_of()), int(round(TrashBin.value_mult() * 100.0))], "info")
	else:
		Audio.play("buzz", 1.2, -8.0)
		var why: String = TrashBin.block_reason(hub_level())
		EventBus.toast.emit(why if why != "" else tr("Not enough materials."), "info")


# --- Spacing ------------------------------------------------------------------------------------

## Every fixed interaction point in the yard: [name, position (xz), shown now]. Moving things
## (caretakers, robots, events) are left out.
func points() -> Array:
	var out: Array = []
	out.append(["workbench", world.call("bench_pos"), true])
	if _bin_anchor:
		out.append(["trash_bin", _bin_anchor.global_position, true])
	var comp: Node3D = world.get("composter") as Node3D
	if comp:
		out.append(["composter", comp.global_position, comp.visible])
	var ex: ExtrasDirector = ExtrasDirector.of(world)
	if ex and ex.radio:
		var ra: Node3D = world.get_node_or_null("RadioReach") as Node3D
		out.append(["radio", ra.global_position if ra else ex.radio.global_position, ex.radio.visible])
	var scope: Telescope = Telescope.of(world)
	if scope:
		out.append(["telescope", scope.door_point(), scope.built()])
	var tower: Node3D = world.get_node_or_null("SignalTower") as Node3D
	if tower:  # [camp2]
		out.append(["signal_tower", tower.global_position, tower.visible])
	return out


## [camp2] What visibly stands in the yard right now (the bench always; every other structure only
## once built). A fresh base lists exactly ["workbench"].
func standing() -> Array[String]:
	var out: Array[String] = []
	if not bench_missing():
		out.append("workbench")
	if bin_ok():
		out.append("trash_bin")
	var bits: Dictionary = world.get("_ruin_bits")
	var checks: Dictionary = {"lean-to": bits.get("frame"), "generator": bits.get("generator"), "lamps": bits.get("street_lamp"),
		"composter": world.get("composter"), "signal_tower": world.get_node_or_null("SignalTower")}
	var ex: ExtrasDirector = ExtrasDirector.of(world)
	if ex:
		checks["cd_player"] = null if ex.radio and ex.radio.on_floor() else ex.radio
		checks["nursery"] = ex.nursery
	var st: Stations = Stations.of(world)
	if st:
		checks["conveyor"] = st.conveyor
		checks["auto_baler"] = st.baler
		checks["recycler"] = st.recycler
	for k: String in checks:
		var n: Node3D = checks[k] as Node3D
		if n and n.is_inside_tree() and n.is_visible_in_tree():
			out.append(k)
	var dressing: Node = world.get("dressing")
	var lay: Node3D = dressing.get_node_or_null("Lamps") as Node3D if dressing else null
	if lay and lay.is_visible_in_tree() and not ("lamps" in out):
		out.append("lamps")
	var scope: Telescope = Telescope.of(world)
	if scope and scope.built():
		out.append("telescope")
	if world.get_node_or_null("Museum") and Museum.built():
		out.append("museum")
	return out


## Pairs of points closer than min_gap (every point counted, built or not: they'll all be there).
func too_close() -> Array:
	var gap: float = float(cfg().get("min_gap", 3.0))
	var pts: Array = points()
	var out: Array = []
	for i: int in pts.size():
		for j: int in range(i + 1, pts.size()):
			var a: Vector3 = pts[i][1]
			var b: Vector3 = pts[j][1]
			var d: float = Vector2(a.x - b.x, a.z - b.z).length()
			if d < gap:
				out.append("%s-%s %.2f m" % [pts[i][0], pts[j][0], d])
	return out


func report() -> String:
	var lines: Array[String] = ["[camp] bench_ok=%s bin=L%d radio=%s nursery=%s hub=%d" % [str(bench_ok()), TrashBin.level(), str(YardBuilds.built("radio")), str(YardBuilds.built("nursery")), hub_level()]]
	for p: Array in points():
		var v: Vector3 = p[1]
		lines.append("[camp]   %-10s (%.1f, %.1f) shown=%s" % [p[0], v.x, v.z, str(p[2])])
	lines.append("[camp] too_close=%s" % str(too_close()))
	return "\n".join(lines)


## [pace2] Turns the collision of a yard part (and its children) on or off with its visibility.
static func _set_solid(n: Node, on: bool) -> void:
	if n is CollisionShape3D:
		(n as CollisionShape3D).set_deferred("disabled", not on)
	for c: Node in n.get_children():
		_set_solid(c, on)
