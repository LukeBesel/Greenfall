extends GutTest
## The wakes on the real bases, played through (planet/sites/wake/). Every base that has a block in
## data/wakes/<planet>.json plays it here from the wake to the end; and all 13 acts play on one base of
## each sort of landmark. Prints what each act left there: 0 or nothing = it found no place
## (docs/WAKES.md says which act suits what). Anvil's landmarks have shows of their own
## (planet/planets/anvil/fun/machines_*.gd) and are not played here.

const Stage := preload("res://tests/support/wake_stage.gd")
const ACTS: Array[String] = ["beam", "bell", "birds", "bunting", "carousel", "crate", "horn", "lamps", "radio", "robots", "spray", "sprout", "wagon"]
## These leave nothing where the base has what they need: lamps enough, a stack to toot through.
const BARE: Array[String] = ["lamps", "horn"]
## Rime's snowcat is part of its base's model: the act must be told where it stands.
const OPTS: Dictionary = {"snowcat_depot wagon": {"stands": [16.5, 1.58, 4.5], "yaw": 180.0}}
## One base of each sort: [planet, base].
const SORTS: Array = [
	["ochre", "fallen_wheel"], ["ochre", "spring_terraces"], ["ochre", "slag_dunes"],
	["tidewell", "north_quay"], ["tidewell", "ore_barge"],
	["rime", "thaw_springs"], ["rime", "derrick_nine"], ["rime", "lantern_lake"], ["rime", "snowcat_depot"], ["rime", "relay_ridge"], ["rime", "cold_store"],
]

var _orbit: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary
var _active: String
var _calm: bool


func before_each() -> void:
	_orbit = GameState.orbit
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate(true)
	_active = HubPlan.active_planet
	_calm = Settings.reduced_motion
	GameState.orbit = {"schema": 1}
	Settings.reduced_motion = false
	WakeMoment.forget_files()


func after_each() -> void:
	GameState.orbit = _orbit
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur
	HubPlan.active_planet = _active
	Settings.reduced_motion = _calm
	Engine.time_scale = 1.0
	WakeMoment.forget_files()
	HubPlan.reload()


func _site(planet: String, id: String) -> int:
	for e: Dictionary in HubPlan.entries(planet):
		if str(e.get("id", "")) == id:
			return int(e["site"])
	return -1


func test_all_acts_on_every_sort_of_landmark() -> void:
	for at: Array in SORTS:
		var acts: Array = []
		for i: int in ACTS.size():
			var act: Dictionary = {"do": ACTS[i], "when": 0.0 if ACTS[i] == "lamps" else 0.15 * i}
			act.merge(OPTS.get("%s %s" % [at[1], ACTS[i]], {}))
			acts.append(act)
		WakeMoment._files[at[0]] = {at[1]: {"acts": acts}}
		await _play(at[0], at[1], true)


func test_the_wakes_of_ochre() -> void:
	await _planet("ochre")


func test_the_wakes_of_tidewell() -> void:
	await _planet("tidewell")


func test_the_wakes_of_rime() -> void:
	await _planet("rime")


func _planet(planet: String) -> void:
	var file: Dictionary = WakeMoment._file(planet)
	if file.is_empty():
		pass_test("%s has no wakes of its own yet" % planet)
		return
	for e: Dictionary in HubPlan.entries(planet):
		if file.has(str(e.get("id", ""))):
			await _play(planet, str(e["id"]), false)


## Wakes a base with three robots round it, watches to the end, then loads it again.
func _play(planet: String, id: String, all: bool) -> void:
	var who: String = "%s %s" % [planet, id]
	var hub: int = _site(planet, id)
	assert_gt(hub, 0, who)
	if hub <= 0:
		return
	GameState.orbit = {"schema": 1}  # woken bases are kept by number, whatever the planet
	var s := Stage.new()
	add_child(s)
	await s.setup(planet, hub)
	var bots: Array[SphereBot] = s.add_crew(["scoopie", "haulbug", "finder"])
	var m: WakeMoment = s.purpose.moment
	assert_true(s.purpose.wake(hub, true), who)
	assert_true(m.playing(), "%s has a moment" % who)
	var secs: float = await s.play()
	assert_false(m.playing(), "%s: it ends by itself" % who)
	assert_true(s.eye.current, "%s: the view is Lumi's again" % who)
	for b: SphereBot in bots:
		assert_true(b.is_processing(), "%s: the robots go on" % who)
	var left: Dictionary = s.left()
	_check_things(who, s)
	var found: PackedStringArray = []
	for name_: String in left:
		found.append("%s %d" % [name_, left[name_]])
		if OPTS.has("%s %s" % [id, name_]) or not (all or name_ in BARE):
			assert_gt(int(left[name_]), 0, "%s: %s found a place here" % [who, name_])
	print("[wakes] %s (%s): %.1f s, stands: %s" % [who, WakeMoment.kind_of(HubPlan.entry(planet, hub)), secs, ", ".join(found)])
	s.free()
	var again := Stage.new()  # the save, loaded
	add_child(again)
	await again.setup(planet, hub, 2)
	await again.settle()
	assert_false(again.purpose.moment.playing(), who)
	assert_eq(again.left().keys(), left.keys(), "%s: the same things stand after a load" % who)
	_check_things(who + ", loaded", again)
	again.free()


## Nothing solid, no lamp with shadows, and nothing on the rocket's pad.
func _check_things(who: String, s: Stage) -> void:
	var m: WakeMoment = s.purpose.moment
	assert_eq(m.find_children("*", "CollisionObject3D", true, false).size(), 0, "%s: nothing solid" % who)
	for l: Light3D in m.find_children("*", "Light3D", true, false):
		assert_false(l.shadow_enabled, "%s: %s casts no shadows" % [who, l.name])
	var pad: Transform3D = s.sm.pad_xf(s.hub).affine_inverse()
	for a: WakeAct in m._stay.get(s.hub, []):
		for g: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
			if g.mesh == null or not g.is_visible_in_tree():
				continue
			var box: AABB = (pad * g.global_transform) * g.get_aabb()
			var mid: Vector3 = box.get_center()
			if Vector2(mid.x, mid.z).length() < 3.0 and mid.y < 12.0 and box.size.length() < 12.0:
				print("[wakes] %s: %s has something over the pad, %.1f m up" % [who, a.opts.get("do", ""), mid.y])
