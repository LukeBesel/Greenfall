extends GutTest
## O098 fix check: run ONLY on a copy with docs/opus/O098.md's patch applied.
## The adopted cat records the HubFrame hub and planet, and comes back only there.

class StubWorld extends Node3D:
	var hub_index: int = 0

var flags: Dictionary

func before_each() -> void:
	flags = GameState.flags
	GameState.flags = {}

func after_each() -> void:
	GameState.flags = flags

func _fauna(hub: int) -> Fauna:
	var world := StubWorld.new()
	add_child_autofree(world)
	var fa := Fauna.new()
	fa.world = world
	fa.set("hub_index", hub)
	world.add_child(fa)
	return fa

func test_adopted_cat_lives_at_her_own_base() -> void:
	var fa := _fauna(3)
	var a := Fauna.Animal.new()
	a.sp = "cat"
	a.kind = "cat"
	a.key = "cat|4|0"
	fa.animals.append(a)
	for i: int in 3:
		fa.pet(a)
	assert_eq(int(fa.adopted_cat()["hub"]), 3, "recorded at the frame's hub, not world.hub_index (0)")
	assert_eq(str(fa.adopted_cat()["planet"]), PlanetCfg.current_or())
	var home := _fauna(3)
	home._rp_apply_rest()
	assert_true(home._desired.has("named_cat"), "she is at her base")
	var away := _fauna(0)
	away._rp_apply_rest()
	assert_false(away._desired.has("named_cat"), "not at every other base")

func test_legacy_record_without_planet_stays_available_at_its_hub() -> void:
	GameState.flags["fauna_cat"] = {"name": "Pixel", "coat": 1, "hub": 0}
	var start := _fauna(0)
	start._rp_apply_rest()
	assert_true(start._desired.has("named_cat"), "old saves (hub 0, no planet) keep her at the start base")

func test_flat_world_without_a_frame_falls_back_to_world_hub() -> void:
	var fa := _fauna(-1)
	GameState.flags["fauna_cat"] = {"name": "Pixel", "coat": 1, "hub": 0, "planet": PlanetCfg.current_or()}
	fa._rp_apply_rest()
	assert_true(fa._desired.has("named_cat"))
