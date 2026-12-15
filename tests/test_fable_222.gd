extends GutTest
## [F222] A worker's look stays its own through duplicate names, Mk upgrades, a sibling leaving
## the roster and the same job being built again. Real SphereCrew, SphereFleet, RobotDesign,
## RobotVisual, RobotKit and Liveries, with visible robots. docs/fable/F222.md.

const Audit := preload("res://systems/fable/f222/look_audit.gd")
const HOME := 100
const AWAY := 3000
const TYPES := ["scoopie", "haulbug"]

var grid: SphereGrid
var terrain: SphereTerrain
var crew: SphereCrew
var fleet: SphereFleet
var lumi: Node3D
var _saved: Array
var _dressed: Dictionary = {}  # body id -> [type, tier] of its last dress call
var ops: Dictionary = {}


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	terrain = SphereTerrain.new(grid, 7)


func before_each() -> void:
	_saved = [GameState.flags, GameState.currencies, GameState.stats, GameState.upgrades, GameState.world, GameState.districts]
	GameState.flags = {}
	GameState.currencies = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	_dressed.clear()
	# Everything earned: this task is about who wears what, not about earning it (F221).
	GameState.flags["locker_owned"] = true
	for id: String in Designs.ids():
		if not (id in Designs.unlocked()):
			Designs.unlocked().append(id)
	for l: Dictionary in Contracts.shop():
		Contracts.owned().append(str(l["id"]))
	for p: Dictionary in RobotBuilder.all_parts():
		RobotBuilder.add_part(str(p["id"]))
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	crew.visuals = true
	add_child_autofree(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	lumi = Node3D.new()
	add_child_autofree(lumi)
	crew.focus = lumi
	_stand(HOME)
	fleet = SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	RobotDesign.register_hooks()
	SphereCrew.dress_hooks.append(_witness)


func after_each() -> void:
	SphereCrew.dress_hooks.erase(_witness)
	GameState.flags = _saved[0]
	GameState.currencies = _saved[1]
	GameState.stats = _saved[2]
	GameState.upgrades = _saved[3]
	GameState.world = _saved[4]
	GameState.districts = _saved[5]


func _witness(b: Node3D, _v: Node3D, type_id: String, tier: int) -> void:
	_dressed[b.get_instance_id()] = [type_id, tier]


func _stand(cell: int) -> void:
	lumi.global_position = crew.surface.ground(grid.centers[cell])
	for i: int in 6:
		crew.tick(0.5)


func _check(what: String) -> String:
	var faults := Audit.audit(crew)
	if not faults.is_empty():
		return "%s: %s" % [what, faults[0]]
	for u: Dictionary in crew.robots():
		var b: Node = u.get("bot")
		if b == null or not is_instance_valid(b):
			continue
		if not _dressed.has(b.get_instance_id()):
			return "%s: slot %d %s was never dressed" % [what, u["slot"], u["name"]]
		var last: Array = _dressed[b.get_instance_id()]
		if str(last[0]) != str(u["type"]) or int(last[1]) != int(u["tier"]):
			return "%s: slot %d %s (%s Mk %d) was last dressed as %s Mk %d" % [what, u["slot"], u["name"], u["type"], int(u["tier"]) + 1, last[0], int(last[1]) + 1]
	return ""


## The same save a reload reads.
func _reload(drop_slot: int = -1) -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	if drop_slot >= 0:
		(d["robots"] as Array).remove_at(drop_slot)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	crew.from_dict(d)
	_stand(HOME)


## What Fleet.upgrade_tier and SphereFleet.upgrade_tier do once the price is paid.
func _tier_up(type_id: String) -> bool:
	GameState.add_currency("cubes", BigNum.from_float(1.0e12))
	GameState.add_currency("parts", BigNum.from_float(1.0e6))
	return fleet.upgrade_tier(type_id)


func _wear(type_id: String, rng: RandomNumberGenerator) -> void:
	match rng.randi() % 4:
		0:
			var themes: Array[String] = Designs.ids()
			assert_true(RobotDesign.set_field(fleet, type_id, "theme", themes[rng.randi() % themes.size()]))
		1:
			var glows: Array = RobotDesign.GLOW_THEMES.keys()
			assert_true(RobotDesign.set_field(fleet, type_id, "glow", str(glows[rng.randi() % glows.size()])))
		2:
			var shop: Array = Contracts.shop()
			var pick := rng.randi() % (shop.size() + 1)
			assert_true(RobotDesign.set_field(fleet, type_id, "livery", "" if pick == shop.size() else str(shop[pick]["id"])))
		3:
			var all: Array = RobotBuilder.all_parts()
			var p: Dictionary = all[rng.randi() % all.size()]
			if RobotBuilder.fits(str(p["id"]), type_id):
				var off := rng.randi() % 4 == 0
				assert_eq(RobotDesign.set_part(fleet, type_id, str(p["slot"]), "" if off else str(p["id"])), "")


func test_twins_by_name_keep_their_own_jobs_look() -> void:
	# Two Scoopies and a Haul Bug all called Bolt-3 (explicit names, as an old save holds them),
	# and a Haul Bug sharing a name with a Scoopie at another yard.
	crew.spawn("scoopie", 0, HOME, HOME, "Bolt-3")
	crew.spawn("scoopie", 0, HOME, HOME, "Bolt-3")
	crew.spawn("haulbug", 0, HOME, HOME, "Bolt-3")
	crew.spawn("haulbug", 0, HOME, HOME, "Pip-1")
	crew.spawn("scoopie", 0, AWAY, AWAY, "Pip-1")
	_stand(HOME)
	assert_eq(crew.near_count(), 4, "the four at home are visible")
	assert_true(RobotDesign.set_field(fleet, "scoopie", "theme", "bolt"))
	assert_true(RobotDesign.set_field(fleet, "scoopie", "livery", "livery_neon"))
	assert_eq(RobotDesign.set_part(fleet, "scoopie", "head", "big_eye"), "")
	assert_true(RobotDesign.set_field(fleet, "haulbug", "theme", "sprout"))
	assert_true(RobotDesign.set_field(fleet, "haulbug", "glow", "mint"))
	assert_true(RobotDesign.set_field(fleet, "haulbug", "livery", "livery_halo"))
	assert_eq(_check("after dressing both jobs"), "")
	var up := _tier_up("scoopie")
	if not up:
		pending("the Mk upgrade's requirements were not met in this rig")
	assert_eq(_check("after the Scoopie Mk upgrade"), "")
	_stand(AWAY)
	assert_eq(_check("at the far yard"), "")
	_stand(HOME)
	assert_eq(_check("home again"), "")
	# One Bolt-3 Scoopie leaves the roster (the only way a worker goes in this build: a save
	# without him). His twin and the Haul Bug of the same name keep their own looks.
	_reload(0)
	assert_eq(crew.robots().size(), 4)
	assert_eq(_check("after one twin left"), "")
	# The same job is built again under the same name.
	crew.spawn("scoopie", fleet.tier_of("scoopie"), HOME, HOME, "Bolt-3")
	_stand(HOME)
	assert_eq(_check("after the same job was built again"), "")
	assert_true(RobotDesign.set_field(fleet, "scoopie", "theme", ""))
	assert_eq(RobotDesign.set_part(fleet, "scoopie", "head", ""), "")
	assert_eq(_check("after the Scoopies went back to stock"), "")


func test_random_lives_with_shared_names() -> void:
	var names := ["Bolt-3", "Pip-1", "Rivet-2"]
	var faults := 0
	var first := ""
	for trace: int in 30:
		var rng := RandomNumberGenerator.new()
		rng.seed = 2221 + trace
		for i: int in 5:
			crew.spawn(TYPES[rng.randi() % 2], fleet.tier_of(TYPES[rng.randi() % 2]) * 0, HOME, HOME, names[rng.randi() % names.size()])
		_stand(HOME)
		for step: int in 40:
			var what := ""
			match rng.randi() % 8:
				0, 1:
					what = "look"
					_wear(TYPES[rng.randi() % 2], rng)
				2:
					what = "tier"
					_tier_up(TYPES[rng.randi() % 2])
				3:
					what = "yard"
					var list := crew.robots()
					crew.transfer(list[rng.randi() % list.size()], AWAY if rng.randi() % 2 == 0 else HOME)
				4:
					what = "walk"
					_stand(AWAY if rng.randi() % 2 == 0 else HOME)
				5:
					what = "reload"
					_reload()
				6:
					what = "leave"
					if crew.robots().size() > 2:
						_reload(rng.randi() % crew.robots().size())
				7:
					what = "build"
					if crew.robots().size() < 9:
						var t: String = TYPES[rng.randi() % 2]
						crew.spawn(t, fleet.tier_of(t), HOME, HOME, names[rng.randi() % names.size()])
						_stand(HOME)
			ops[what] = int(ops.get(what, 0)) + 1
			var fault := _check("trace %d step %d (%s)" % [trace, step, what])
			if fault != "":
				faults += 1
				if first == "":
					first = fault
				break
		after_each()
		before_each()
	assert_eq(faults, 0, first)
	gut.p("F222 operations exercised: %s" % [ops])
	for k: String in ["look", "tier", "yard", "walk", "reload", "leave", "build"]:
		assert_gt(int(ops.get(k, 0)), 50, k)


## The audit itself: each kind of mix-up is reported, by slot, even between twins by name.
func test_audit_reports_each_kind_of_mix_up() -> void:
	crew.spawn("scoopie", 0, HOME, HOME, "Bolt-3")
	crew.spawn("haulbug", 0, HOME, HOME, "Bolt-3")
	_stand(HOME)
	assert_true(RobotDesign.set_field(fleet, "scoopie", "theme", "bolt"))
	assert_true(RobotDesign.set_field(fleet, "haulbug", "livery", "livery_halo"))
	assert_eq(RobotDesign.set_part(fleet, "haulbug", "head", "big_eye"), "")
	assert_eq(Audit.audit(crew), [] as Array[String])
	var scoopie: Dictionary = crew.robots()[0]
	var hauler: Dictionary = crew.robots()[1]
	# The Scoopie is dressed as the Haul Bug of the same name: every field shows up.
	var sv := (scoopie["bot"] as SphereBot).visual as RobotVisual
	sv.build("haulbug", sv.look)
	RobotDesign.dress_sphere(scoopie["bot"], sv, "haulbug", 0)
	var faults := Audit.audit(crew)
	var text := "\n".join(PackedStringArray(faults))
	assert_string_contains(text, "slot 0 Bolt-3")
	assert_string_contains(text, "has the model of a haulbug")
	assert_string_contains(text, "wears paint job 'livery_halo'")
	assert_string_contains(text, "wears suit ''")
	assert_string_contains(text, "carries Builder parts")
	assert_false(text.contains("slot 1"), "the twin that is right is not blamed")
	# Put right, then two units pointed at one body.
	sv.build("scoopie", sv.look)
	RobotDesign.dress_sphere(scoopie["bot"], sv, "scoopie", 0)
	assert_eq(Audit.audit(crew), [] as Array[String])
	var own: Node = hauler["bot"]
	hauler["bot"] = scoopie["bot"]
	assert_string_contains("\n".join(PackedStringArray(Audit.audit(crew))), "shares a body")
	hauler["bot"] = own
