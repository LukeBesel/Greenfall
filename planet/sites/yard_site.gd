class_name YardSite
extends Node3D
## [orbD] The start yard's models on the walkable globe, on the hub-0 site prefab's anchors
## (VerdanceSite.START_YARD_ANCHORS). Every model is the yard helper's own (YardArt, the build
## scripts, FabricatorModel, the intro's pod); nothing is redrawn here. Who shows what:
##   Camp (systems/camp/camp.gd) drives the parts it drives on the flat game, through the slice's
##   `_ruin_bits`: the lean-to (frame, roof, back, side, work lamp, bulb, posts), the bench
##   (broken -> repaired), the yard street lamp and the generator.
##   This node follows the same saved state for the rest, the way their flat systems decide:
##   extra yard lamps and compost press, radio and nursery (YardBuilds.built), telescope
##   (GameState.world.telescope.built), stations (Stations.built_in_state), Bot Fabricator
##   (BotFabricator.built). The escape pod is slice_orbit._place_pod's.
## Already on the globe with their own models: the depot and its bin tiers, the signal tower
## tiers, the locker, Blink (camera_bot).
## Use (scenes/slice_orbit.gd, before Camp.attach): var bits := YardSite.build(slice, prefab, bench)

const LAMP_ANCHORS: Array[String] = ["lamps_0", "lamps_1", "lamps_2", "lamps_3"]

var world: Node
var prefab: SitePrefab
var bits: Dictionary = {}
var _extra_lamps: Array[Node3D] = []
var _composter: Node3D
var _radio: Node3D
var _nursery: Node3D
var _telescope: Node3D
var _stations: Dictionary = {}  # id -> Node3D
var _fabricator: FabricatorModel
var _scrubbers: Array[Node3D] = []  # the bought Air Scrubbers, one unit each (their logic is Hub's)
var _scrub_fans: Array[Node3D] = []
var _built_once: bool = false
var _poll: float = 0.0
var _solid_sig: String = ""  # [yard-obstacles] last solid_signature() the crew was told about
var _bench_sign: Node3D  # [v6yard]
var _roof_sign: Node3D
## Where the Air Scrubbers stand (site-local): a bank on the pad's south edge between the crashed pod
## and the Bot Bay, facing the yard, in pairs from the kerb inward.
const SCRUBBER_AT := Vector3(4.7, 0, 9.3)
const SCRUBBER_STEP := Vector2(1.6, 1.95)  # the unit beside it, the next pair further into the yard
const SIGN_ON_BENCH := Vector3(-0.35, 1.84, -0.32)   # in the bench's "Upper": on the pegboard's top shelf
const SIGN_ON_ROOF := Vector3(0.0, 2.55, 1.27)       # shack-local: on the roof's raised front edge


## Builds every yard model on the prefab and returns the `_ruin_bits` Camp drives (bench included).
static func build(p_world: Node, p_prefab: SitePrefab, bench: Node3D) -> YardSite:
	var y := YardSite.new()
	y.name = "YardSite"
	y.world = p_world
	y.prefab = p_prefab
	p_prefab.add_child(y)
	y._build(bench)
	return y


var _slots: Dictionary = {}  # anchor name -> Node3D
var _night_t: float = 0.0
var _bay: Node3D
var _bay_fix_t: float = 0.0  # > 0 while the bay's lamp stutters on with the bench's lantern
var _shack: Node3D
var _bench: Node3D


func _slot(nm: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Yard_" + nm
	n.transform = prefab.anchor_local(nm)
	add_child(n)
	_slots[nm] = n
	return n


## Anchors moved clear of another planet's geometry: the models follow (the shack with the bench).
func _on_anchors_moved(_names: PackedStringArray) -> void:
	for nm: String in _slots:
		if is_instance_valid(_slots[nm]):  # a stand-in goes once the real machine stands
			(_slots[nm] as Node3D).transform = prefab.anchor_local(nm)
	if _shack:
		var bxf: Transform3D = prefab.anchor_local("bench")
		if _bench and _bench.get_parent() == prefab:
			_bench.transform = bxf
		_shack.transform = bxf * Transform3D(Basis(), Vector3(0, 0, 0.65))


func _build(bench: Node3D) -> void:
	# The lean-to over the bench: the flat layout (shack-local, opening toward +Z), so the bench
	# stands where it does on the flat yard, 0.65 m in from the shack's centre.
	# [v5load] Behind the loading screen this builds across frames; the caller waits with
	# BuildBudget.idle() before Camp reads `bits`. Without a budget: one go, as before.
	BuildBudget.busy += 1
	var shack := Node3D.new()
	shack.name = "Shack"
	add_child(shack)
	_shack = shack
	_bench = bench
	prefab.anchors_moved.connect(_on_anchors_moved)
	YardArt.events.bench_lit.connect(_on_bench_lit)
	shack.transform = (bench.transform if bench else prefab.anchor_local("bench")) * Transform3D(Basis(), Vector3(0, 0, 0.65))
	for k: String in ["frame", "roof", "back", "side", "bulb"]:
		var m := MeshInstance3D.new()
		m.name = k.capitalize()
		shack.add_child(m)
		bits[k] = m
	(bits["roof"] as Node3D).position = Vector3(0, 2.3, -0.05)
	(bits["roof"] as Node3D).rotation_degrees = Vector3(-9, 0, 2)
	(bits["back"] as Node3D).position = Vector3(0, 1.15, -1.15)
	(bits["side"] as Node3D).position = Vector3(-1.62, 0.8, -0.45)
	(bits["bulb"] as Node3D).position = Vector3(0, 2.15, -0.4)
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.85, 0.65)
	lamp.spot_range = 5.0
	lamp.spot_angle = 58.0
	lamp.light_color = YardArt.POOL
	YardArt.night_light(lamp, 3.2)  # [art-bases] the lean-to's work light (2.2 m up): warm against the night, not white
	lamp.position = Vector3(0, 2.2, -0.4)
	lamp.rotation_degrees = Vector3(-90, 0, 0)
	shack.add_child(lamp)
	bits["lamp"] = lamp
	var sb := StaticBody3D.new()  # the front posts (Camp switches them with the build)
	sb.collision_layer = PhysLayers.PROP
	# [v14qa] The back wall's body under its mesh, as the side's: it was always on, an invisible
	# wall behind the bench before the lean-to was built.
	var back_sb := StaticBody3D.new()
	back_sb.name = "BackBody"
	back_sb.collision_layer = PhysLayers.PROP
	var back_cs := CollisionShape3D.new()
	back_cs.shape = PropColliders.box_shape(Vector3(3.3, 2.3, 0.2))
	back_sb.add_child(back_cs)
	(bits["back"] as Node3D).add_child(back_sb)
	if DevHooks.get_s("shack-fault", "") == "old":  # dev: the old colliders (back always on, no side), to show the walk's check fails
		back_sb.reparent(shack, false)
		back_sb.position = (bits["back"] as Node3D).position
	for px: float in [-1.6, 1.6]:
		var pcs := CollisionShape3D.new()
		pcs.shape = PropColliders.box_shape(Vector3(0.22, 2.1, 0.22))
		pcs.position = Vector3(px, 1.05, 1.0)
		sb.add_child(pcs)
		bits["post_l" if px < 0.0 else "post_r"] = pcs
	shack.add_child(sb)
	# [v14qa] The side panel stops Lumi too: its own body under the mesh, so Camp's _set_solid
	# switches it with the panel (shown once the lean-to is built; a far base's ruin leaves it off).
	var side_sb := StaticBody3D.new()
	side_sb.name = "SideBody"
	side_sb.collision_layer = PhysLayers.PROP
	var side_cs := CollisionShape3D.new()
	side_cs.shape = PropColliders.box_shape(Vector3(0.14, 1.6, 1.42))
	side_sb.add_child(side_cs)
	(bits["side"] as Node3D).add_child(side_sb)
	if DevHooks.get_s("shack-fault", "") == "old":
		side_sb.queue_free()
	if bench:
		bits["bench"] = bench
	# Yard lamps: the first is the one Camp drives (street_lamp + street_light), the rest follow it.
	for i: int in LAMP_ANCHORS.size():
		var holder: Node3D = _slot(LAMP_ANCHORS[i])
		var sl := MeshInstance3D.new()
		sl.name = "StreetLamp"
		holder.add_child(sl)
		var light := SpotLight3D.new()
		light.light_color = Color(1.0, 0.82, 0.6)
		light.spot_range = 11.0
		light.spot_angle = 62.0
		YardArt.night_light(light, YardArt.LAMP_ENERGY)
		light.rotation_degrees = Vector3(-90, 0, 0)
		holder.add_child(light)
		if i == 0:
			bits["street_lamp"] = sl
			bits["street_light"] = light
		else:
			YardLampModel.dress(sl)
			light.position.y = YardArt.LAMP_HEAD_Y - 0.3
			_extra_lamps.append(holder)
	await BuildBudget.check("yard lamps")  # [v5load]
	var gen_holder: Node3D = _slot("generator")
	var gen := MeshInstance3D.new()
	gen.name = "Generator"
	gen_holder.add_child(gen)
	bits["generator"] = gen
	await YardArt.dress_board(bits)  # the yard helper's models into the flat node layout
	gen.position = Vector3.ZERO  # dress_board moves it out from under the flat lean-to; here the anchor is the spot
	# [v6yard] The workbench's picture sign (a spanner). Until the lean-to stands it sits on the
	# bench's pegboard shelf (and slumps with it while the bench is broken); then the one on the
	# roof's front edge shows instead (_apply swaps them). Look: data/machine_art.json.
	var upper: Node3D = bench.get_child(0).get_node_or_null("Upper") as Node3D if bench and bench.get_child_count() > 0 else null
	if upper:
		_bench_sign = MachineArt.sign_stalk("workbench").mi(0.15, "Sign")
		_bench_sign.position = SIGN_ON_BENCH
		upper.add_child(_bench_sign)
		_roof_sign = MachineArt.sign_stalk("workbench").mi(0.15, "RoofSign")
		_roof_sign.position = SIGN_ON_ROOF
		_roof_sign.visible = false
		shack.add_child(_roof_sign)
	await BuildBudget.check("yard board")  # [v5load]
	_bin_bay()
	await BuildBudget.check("yard bin bay")  # [v5load]
	# Compost press, CD-player stand, robot nursery (the models their systems build).
	_composter = _slot("composter")
	var cp: Dictionary = YardArt.composter()
	_composter.add_child((cp["body"] as YardArt.Kit).mi(0.2))
	for pair: Array in [["drum", Vector3(1.0, 1.1, 0)], ["head", Vector3(1.0, 1.15, -0.55)]]:
		var m: MeshInstance3D = (cp[pair[0]] as YardArt.Kit).mi(0.2)
		m.position = pair[1]
		_composter.add_child(m)
	YardArt.solid(_composter, Vector3(1.6, 1.4, 1.2), Vector3(0.5, 0.7, 0), "ComposterBody")
	await BuildBudget.check("yard composter")  # [v5load]
	_radio = _slot("radio")
	RadioStandModel.mount(_radio)  # "Stand"
	YardArt.solid(_radio, Vector3(1.2, 1.3, 0.8), Vector3(0, 0.65, 0), "RadioBody")
	await BuildBudget.check("yard radio")  # [v5load]
	_nursery = _slot("nursery")
	await YardModels.fetch(NurseryModel.GLB)
	NurseryModel.garden(_nursery, Vector2(5.0, 3.4))
	_nursery.add_child(NurseryModel.grass(Vector2(5.0, 3.4)))
	# The telescope's own model (automation/telescope.gd), without its view or remote progress.
	await BuildBudget.check("yard nursery")  # [v5load]
	_telescope = _slot("telescope")
	var sc := Telescope.new()
	sc.data = RemoteProgress.cfg()
	sc.call("_spawn", false)
	var model: Node3D = sc.get("_model")
	if model:
		sc.remove_child(model)
		model.transform = Transform3D.IDENTITY
		_telescope.add_child(model)
	sc.free()
	# Stations: the real machine nodes, idle (their logic is the flat game's Stations), in a row.
	await BuildBudget.check("yard telescope")  # [v5load]
	var st_root: Node3D = _slot("stations")
	var row: Array = [["conveyor", Conveyor.new(), Vector3(0, 0, 0)], ["auto_baler", AutoBaler.new(), Vector3(0, 0, -3.2)], ["recycler", Recycler.new(), Vector3(0, 0, 3.2)]]
	for e: Array in row:
		var n: Node3D = e[1]
		n.position = e[2]
		n.process_mode = Node.PROCESS_MODE_DISABLED
		st_root.add_child(n)
		_stations[e[0]] = n
	# The Bot Fabricator (systems/camp/fabricator_model.gd; logic: robots/fabricator, orbC).
	await BuildBudget.check("yard stations")  # [v5load]
	var fab_slot: Node3D = _slot("fabricator")
	_fabricator = FabricatorModel.new()
	fab_slot.add_child(_fabricator)
	world.set_meta("builder_table", _fabricator)
	var line := BotFabricator.of(world)
	if line:
		line.bind_table(_fabricator)
	await BuildBudget.check("yard fabricator")  # [v5load]
	BuildBudget.busy -= 1
	if DevHooks.has("yard-all"):  # dev: the telescope, stations and Fabricator as built (their systems aren't on the globe yet)
		GameState.world["telescope"] = {"built": true}
		GameState.world["stations"] = {"conveyor": true, "recycler": true, "baler": {"pos": [0.0, 0.0]}}
		BotFabricator.state(BotFabricator.planet_of(world))["built"] = true
	_apply()
	YardBuilds.events.built.connect(func(_id: String) -> void: _apply())
	TrashBin.events.built.connect(_apply)
	EventBus.upgrade_bought.connect(func(_a: Variant = null, _b: Variant = null) -> void: _apply())
	if DevHooks.has("yard-report"):  # dev: what stands in the yard (after Camp has applied the builds)
		get_tree().create_timer(2.0).timeout.connect(func() -> void: print(report()))


## [art-bases] The workbench was just fixed: the bin bay's lamp comes on in the same beat as the bench's
## lantern (the base comes alive: the reward for step 1).
func _on_bench_lit(bench: Node3D) -> void:
	if bench != _bench or _bay == null:
		return
	var post: Node = _bay.get_node_or_null("BayLamp")
	if post == null or bool(post.get_meta("bay_on", false)):
		return
	post.set_meta("bay_on", true)
	_bay_fix_t = YardArt.FIX_DARK_S + 1.0
	YardArt.flicker_on(self, post, YardArt.FIX_DARK_S, true)


func _process(delta: float) -> void:
	_bay_fix_t = maxf(0.0, _bay_fix_t - delta)
	_night_t -= delta
	if _night_t <= 0.0:  # [art-bases] lamps and machine lights follow the sun (YardArt.drive_night_lights)
		_night_t = 0.25
		var sky: Variant = world.get("sky_director") if world else null
		if sky is SkyDirector and (sky as SkyDirector).sun:
			YardArt.drive_night_lights(get_tree(), (sky as SkyDirector).sun.global_basis.z)
	for f: Node3D in _scrub_fans:
		f.rotate_object_local(Vector3.FORWARD, delta * 9.0)
	_poll -= delta
	if _poll <= 0.0:
		_poll = 1.0
		_apply()


## Shows what is built (the same state the flat systems read). Camp does its own bits.
func _apply() -> void:
	_yield_to_real_systems()
	if is_instance_valid(_bench_sign) and is_instance_valid(_roof_sign):  # [v6yard]
		var fr: Node3D = bits.get("frame") as Node3D
		var roofed: bool = fr != null and fr.visible
		_roof_sign.visible = roofed
		_bench_sign.visible = not roofed
	OutpostPad.set_powered(get_tree() if is_inside_tree() else null, YardBuilds.built("generator"))  # [art4] deck-edge lights
	_show(_bay, Camp.bin_ok())
	if _bay_fix_t <= 0.0:  # [art-bases] the bin bay's lamp is lit from the moment the workbench is fixed
		YardSite.bay_power(_bay, Camp.bench_ok())
	var lamps: bool = YardBuilds.built("lamps")
	for h: Node3D in _extra_lamps:
		_show(h, lamps)
		YardArt.set_powered(h, lamps)
	_show(_composter, YardBuilds.built("composter") and not AutoGrow.on())  # [v13goals] an old save's press stays packed away: no seeds to make
	var radio: bool = YardBuilds.built("radio")
	_show(_radio, radio)
	YardArt.set_powered(_radio, radio)
	var nursery: bool = YardBuilds.built("nursery")
	_show(_nursery, nursery)
	YardArt.set_powered(_nursery, nursery)
	var tel: Variant = GameState.world.get("telescope")
	_show(_telescope, tel is Dictionary and bool((tel as Dictionary).get("built", false)))
	for id: String in _stations:
		_show(_stations[id], Stations.built_in_state(id))
	_show(_fabricator, BotFabricator.built(world))
	_stand_scrubbers(int(GameState.world.get("hub_scrubbers", 0)))
	_built_once = true
	var sig: String = solid_signature()
	if sig != _solid_sig:
		_solid_sig = sig
		_refresh_crew.call_deferred()  # [yard-obstacles] after queue_free'd stand-ins are gone


## [yard-obstacles] Which yard models stand (and so collide) right now. A change means the robots'
## obstacle circles for the home site are stale: a newly built Fabricator, telescope, lamp or radio
## must be routed round at once, not only after a reload.
func solid_signature() -> String:
	var out := PackedStringArray()
	for n: Variant in [_composter, _radio, _nursery, _telescope, _fabricator] + _extra_lamps + _stations.values() + _scrubbers:
		out.append("%d:%s" % [(n as Node3D).get_instance_id(), (n as Node3D).visible] if is_instance_valid(n) else "-")
	return ",".join(out)


## Where Air Scrubber `i` stands (site-local) and which way it faces.
static func scrubber_xf(i: int) -> Transform3D:
	var at := SCRUBBER_AT + Vector3(-SCRUBBER_STEP.x * float(i % 2), 0, -SCRUBBER_STEP.y * float(i / 2))
	return Transform3D(Basis(Vector3.UP, PI), at)


## One unit for every Air Scrubber bought (GameState.world.hub_scrubbers; Hub runs logic-only on
## the globe and draws none). A unit bought while playing arrives with a puff of dust.
func _stand_scrubbers(count: int) -> void:
	while _scrubbers.size() < count:
		var unit := ScrubberModel.standalone()
		unit.name = "Yard_scrubber%d" % _scrubbers.size()
		unit.transform = YardSite.scrubber_xf(_scrubbers.size())
		add_child(unit)
		YardArt.solid(unit, Vector3(1.45, 2.2, 1.6), Vector3(0, 1.1, -0.1), "ScrubberBody")
		YardArt.view_wall(unit, Vector3(1.5, 2.6, 1.8), Vector3(0, 1.3, -0.05))
		_scrub_fans.append(unit.get_node("FanPivot") as Node3D)
		_scrubbers.append(unit)
		if _built_once and is_inside_tree():
			Vfx.burst("dust", unit.global_position + unit.global_basis.y * 0.4, Color(0.7, 0.65, 0.6, 0.6), 1.5)


func _refresh_crew() -> void:
	var oc: Node = world.get_node_or_null("Crews") if is_instance_valid(world) else null
	if oc != null and oc.has_method("refresh_site"):
		oc.call("refresh_site", prefab)


## When orbB attaches a yard system with its own model (the real Telescope, the intro's pod and
## crash site, the extras' radio and nursery), its model is the one that stands: this node's
## stand-in for it goes away, so nothing is drawn twice.
func _yield_to_real_systems() -> void:
	# The real Telescope draws its model only once built: keep the stand-in until then.
	var tel: Telescope = Telescope.of(world) if world.is_inside_tree() else null
	if _telescope and tel and tel.built():
		_telescope.queue_free()
		_telescope = null
	# [orbB] The compost press: the real Composter (its drum, press and label) once it shows.
	var cmp: Node3D = world.get("composter") as Node3D
	if _composter and cmp and cmp.visible:
		_composter.queue_free()
		_composter = null
		_slots.erase("composter")
	# The real Stations (OrbitSites builds them on the globe) bring their own machines.
	if not _stations.is_empty() and world.is_inside_tree() and Stations.of(world) != null:
		for id: String in _stations:
			(_stations[id] as Node).queue_free()
		_stations.clear()
	# Radio and nursery: the extras' own models stand once they show (built).
	var ex: ExtrasDirector = ExtrasDirector.of(world)
	if ex:
		if _radio and ex.radio and ex.radio.visible:
			_radio.queue_free()
			_radio = null
		if _nursery and ex.nursery and ex.nursery.visible:
			_nursery.queue_free()
			_nursery = null


## [v1yard] The trash bin's bay: a marked rectangle round the depot's plate and the bin's reach
## (a dark band with a yellow painted border, chevrons toward the yard) and a lamp post that is always
## lit, so the bin reads from across the yard, day or night.
func _bin_bay() -> void:
	_bay = YardSite.bin_bay(prefab.anchor_local("depot").origin, prefab.anchor_local("bin").origin)
	# The way to the recycler's hand plate runs past the bay's north end here, and the Museum's door
	# opens onto its south end: the lamp stands on the kerb between the scale and the bin.
	var post: Node3D = _bay.get_node_or_null("BayLamp") as Node3D
	if post:
		post.position.z = 0.0
		(post.get_node("BayLight") as Node3D).rotation_degrees.y = -90.0
	add_child(_bay)


## [v10base] The bay as a node for any pad (site-local depot and bin spots): the far bases' yards
## use the same one (planet/sites/far_yard.gd).
## Lights (or darkens) a bin bay's lamp: its lantern glass and its light together.
static func bay_power(bay: Node, on: bool) -> void:
	var post: Node = bay.get_node_or_null("BayLamp") if bay else null
	if post and bool(post.get_meta("bay_on", false)) != on:
		post.set_meta("bay_on", on)
		YardArt.set_powered(post, on)


static func bin_bay(dep: Vector3, bin: Vector3) -> Node3D:
	var bay := Node3D.new()
	bay.name = "BinBay"
	bay.position = Vector3(dep.x, 0.07, (dep.z + bin.z) * 0.5)  # on the pad's slab
	var sz := Vector2(4.6, absf(dep.z - bin.z) + 4.4)  # x across, z along
	var k := YardArt.Kit.new()
	# [art4] The bay's hazard bands and arrows are painted on the quay itself now (worn, in the pad's
	# own maps: art/models/outpost/build_pad_maps.py BAY); here only its steel corner studs remain.
	for sx: float in [-1.0, 1.0]:
		for gz: float in [-1.0, 1.0]:
			if sx < 0.0:
				continue  # the west side is the quay's kerb
			k.box(Vector3(0.16, 0.022, 0.16), Vector3(sx * (sz.x * 0.5 - 0.11), 0.016, gz * (sz.y * 0.5 - 0.11)), YardArt.GUNMETAL, Vector3.ZERO, 0.006)
			k.box(Vector3(0.07, 0.012, 0.07), Vector3(sx * (sz.x * 0.5 - 0.11), 0.03, gz * (sz.y * 0.5 - 0.11)), YardArt.YELLOW, Vector3.ZERO, 0.004)
	bay.add_child(k.mi(0.2, "BayPaint"))
	var post := Node3D.new()
	post.name = "BayLamp"
	post.position = Vector3(-sz.x * 0.5 + 0.35, -0.07, -sz.y * 0.5 + 0.35)
	bay.add_child(post)
	var lamp_kit: YardArt.Kit = YardLampModel.kit()
	# [v6yard] The bin's picture sign (an arrow into a bin) on the bay's lamp post, facing the yard
	# and the far side. Look: data/machine_art.json.
	var sign_y: float = float(MachineArt.sign_def("trash_bin").get("post_height", 2.7))
	for side: float in [0.0, 180.0]:
		MachineArt.put_sign(lamp_kit, "trash_bin", Basis(Vector3.UP, deg_to_rad(45.0 + side)) * Vector3(0, 0, 0.14) + Vector3(0, sign_y, 0), Vector3(0, 45.0 + side, 0))
	var post_mi: MeshInstance3D = lamp_kit.mi(0.15, "Post")
	post.add_child(post_mi)
	YardLampModel.mount(post_mi)
	var light := SpotLight3D.new()
	light.name = "BayLight"
	light.light_color = Color(1.0, 0.86, 0.62)
	light.spot_range = 8.0
	light.spot_angle = 56.0
	light.light_color = YardArt.POOL
	light.set_meta("yard_light", true)  # YardArt.set_powered shows and hides it with the lantern
	YardArt.night_light(light, 5.5)  # [art-bases] the bin bay's lamp
	light.position = Vector3(0, YardArt.LAMP_HEAD_Y - 0.12, 0)
	light.rotation_degrees = Vector3(-72, -135, 0)
	post.add_child(light)
	# [art-bases] Owner's rule: nothing works when you land. The bay's lamp is dark until this base has
	# power (YardSite.bay_power: once the base's workbench is fixed or woken).
	YardArt.set_powered(post, false)
	var body := YardArt.solid(post, Vector3(0.3, 2.0, 0.3), Vector3(0, 1.0, 0), "PostBody")
	body.add_to_group(&"yard_post_body")
	return bay


static func _show(n: Node3D, on: bool) -> void:
	if n == null or n.visible == on:
		return
	n.visible = on
	for c: Node in n.find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).disabled = not on


## "[yard] name:shown ..." for every model (Camp's bits and this node's), for headless checks.
func report() -> String:
	var parts: PackedStringArray = []
	for k: String in ["frame", "roof", "back", "bench", "bulb", "street_lamp", "generator"]:
		var n: Node3D = bits.get(k) as Node3D
		if n:
			parts.append("%s:%s" % [k, "on" if n.is_visible_in_tree() else "off"])
	var mine: Dictionary = {"lamps+": _extra_lamps[0] if not _extra_lamps.is_empty() else null, "composter": _composter, "radio": _radio,
		"nursery": _nursery, "telescope": _telescope, "fabricator": _fabricator}
	for u: Node3D in _scrubbers:
		mine[String(u.name).trim_prefix("Yard_")] = u
	for id: String in _stations:
		mine[id] = _stations[id]
	for k: String in mine:
		var n2: Node3D = mine[k]
		if n2:
			var meshes: int = n2.find_children("*", "MeshInstance3D", true, false).size() + (1 if n2 is MeshInstance3D else 0)
			parts.append("%s:%s(%d)" % [k, "on" if n2.is_visible_in_tree() else "off", meshes])
	return "[yard] " + " ".join(parts)
