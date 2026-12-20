extends GutTest
## O080 · A broke player who walked to the wrong base. On a wake step for another base
## (Objectives._other_base) the card says "Back to <base>" while the guide beam stands on the
## parked rocket (Objectives._arc_beam -> HubPurpose.goal_target("rocket")), however far that is.
## Lumi can walk away from the rocket, so on Anvil, Ochre and Rime the real game sent him up to
## 11.3 km to the ship when the named base was 3-4 km away on foot (tools/opus/o080, docs/opus/O080.md).
## Production Objectives / HubPurpose code on a small fixture globe (radius 1 km, three pads on
## one great circle); only the site manager's pads, the pilot's physics and the on-foot measure
## are stubbed.
## On the base SHA these tests pin the counterexample; with the proposed _back_point patch the
## same tests check the fix (Objectives.has_method("_back_point")).

const R := 1000.0


class Pads extends SiteManager:
	var pads: Array[Vector3] = []

	func pad_xf(i: int) -> Transform3D:
		return Transform3D(Basis(), pads[i])


class Ship extends OrbitSites:
	var unlocked := true

	func rocket_unlocked() -> bool:
		return unlocked


class Pilot extends Patch:
	func _ready() -> void:
		pass

	func _physics_process(_delta: float) -> void:
		pass


## The fixture has no hex field: a walk on foot is its great-circle length (the real game
## measures a land path with SpherePath.astar_grid in Objectives._walk_m; tools/opus/o080).
class Ob extends Objectives:
	func _walk_m(a: Vector3, b: Vector3) -> float:
		return OrbitUp.ground_dist(a, b)


class Yard extends Node3D:
	var objectives: Objectives
	var orbit: SliceOrbit
	var patch: Patch


var _keep: Array
var _ob: Ob
var _sites: Ship
var _pilot: Pilot
var _target := -1
var _wrong := -1


func before_each() -> void:
	_keep = [GameState.orbit.duplicate(true), PlanetCfg.current]
	PlanetCfg.current = "anvil"
	GameState.orbit = {"rocket_site": 0}
	var yard: Yard = add_child_autofree(Yard.new())
	yard.orbit = autofree(SliceOrbit.new())
	_sites = autofree(Ship.new())
	yard.orbit.sites = _sites
	var sm: Pads = autofree(Pads.new())
	sm.planet_id = "anvil"
	_sites.sm = sm
	_ob = autofree(Ob.new())
	_ob.world = yard
	_ob.revealed = true
	_target = _ob.plan_site(2)  # "Wake base 2 of 8": Coilworks
	for e: Dictionary in HubPlan.entries("anvil"):
		if not HubPlan.is_main("anvil", int(e.site)) and int(e.site) != _target and int(e.site) > 0:
			_wrong = int(e.site)
			break
	for i: int in 20:
		sm.sites.append({"cell": i, "transform": Transform3D(Basis(), _on_globe(0.0))})
		sm.pads.append(_on_globe(0.0))
	var hp: HubPurpose = autofree(HubPurpose.new())
	hp.sites = _sites
	hp.sm = sm
	hp.planet = "anvil"
	_sites.purpose = hp
	_sites.rocket_spot = add_child_autofree(Node3D.new())
	_pilot = add_child_autofree(Pilot.new())
	yard.patch = _pilot


func after_each() -> void:
	GameState.orbit = _keep[0]
	PlanetCfg.current = _keep[1]


func _on_globe(angle: float) -> Vector3:
	return Vector3(sin(angle), cos(angle), 0.0) * R


## Home (and the rocket) at angle 0, the step's base at `target_at`, Lumi on the wrong base at `wrong_at`.
func _lay_out(target_at: float, wrong_at: float) -> void:
	var sm: Pads = _sites.sm as Pads
	sm.pads[_target] = _on_globe(target_at)
	sm.sites[_target]["transform"] = Transform3D(Basis(), sm.pads[_target])
	sm.pads[_wrong] = _on_globe(wrong_at)
	sm.sites[_wrong]["transform"] = Transform3D(Basis(), sm.pads[_wrong])
	_sites.rocket_spot.global_position = _on_globe(0.0)
	_sites.purpose.site = _wrong
	_pilot.global_position = sm.pads[_wrong]


func _wake() -> Dictionary:
	return {"id": "hub_wake_2", "key": "hubs_woken", "type": "stat", "_planet": "anvil"}


func test_fixture_is_a_wrong_base() -> void:
	_lay_out(1.0, 1.3)
	assert_gt(_target, 0, "Anvil's plan names base 2")
	assert_gt(_wrong, 0, "an optional Anvil base to wander to")
	assert_true(_ob._other_base(_wake(), _sites), "Lumi stands at another base than the one the step names")


## Base 2 is 300 m away on foot, the parked rocket 1.3 km back.
func test_nearer_base_on_foot() -> void:
	_lay_out(1.0, 1.3)
	var beam: Variant = _ob._arc_beam(_wake(), "hubs_woken")
	var card: String = str(_ob._far_step(_wake()).get("text", ""))
	var town := HubPlan.hub_name("anvil", _target)
	if _ob.has_method("_back_point"):
		assert_eq(beam, (_sites.sm as Pads).pads[_target], "fixed: the beam goes straight to the named base")
		assert_eq(card, tr("Back to %s") % town)
	else:
		# Counterexample on the base SHA: the beam turns Lumi round, 1.3 km to the ship.
		assert_eq(beam, _sites.rocket_spot.global_position, "base SHA: the beam stands on the rocket")
		assert_eq(card, tr("Back to %s") % town, "base SHA: the card names a town the beam does not lead to")
		var to_ship := OrbitUp.ground_dist(_pilot.global_position, beam)
		var to_base := OrbitUp.ground_dist(_pilot.global_position, (_sites.sm as Pads).pads[_target])
		assert_gt(to_ship, 4.0 * to_base, "detour: %.0f m to the ship vs %.0f m to the base" % [to_ship, to_base])


## The rocket is the nearer way: both versions use it; the fix names the rocket on the card.
func test_nearer_rocket() -> void:
	_lay_out(1.2, 0.4)
	var beam: Variant = _ob._arc_beam(_wake(), "hubs_woken")
	assert_eq(beam, _sites.rocket_spot.global_position, "the parked rocket is nearer than the base")
	var card: String = str(_ob._far_step(_wake()).get("text", ""))
	var town := HubPlan.hub_name("anvil", _target)
	if _ob.has_method("_back_point"):
		assert_eq(card, tr("Next stop, %s. Pick it at the rocket.") % town, "fixed: the card says why the beam leads to the rocket")
	else:
		assert_eq(card, tr("Back to %s") % town)


## Before the rocket: always the base's pad (unchanged).
func test_no_rocket_walks() -> void:
	_lay_out(1.2, 0.4)
	_sites.unlocked = false
	assert_eq(_ob._arc_beam(_wake(), "hubs_woken"), (_sites.sm as Pads).pads[_target])
	assert_eq(str(_ob._far_step(_wake()).get("text", "")), tr("Back to %s") % HubPlan.hub_name("anvil", _target))
