extends GutTest
## The Ark Bridge opens from the pause menu, and that opens in the rocket too: the HUD the flight has
## put away stays away when the bridge closes.

class Yard extends Node:
	var hud: CanvasLayer

var _mouse: Input.MouseMode


func before_each() -> void:
	_mouse = Input.mouse_mode


func after_each() -> void:
	get_tree().paused = false
	Input.mouse_mode = _mouse


func test_the_ark_bridge_puts_the_hud_back_as_it_was() -> void:
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.hud = CanvasLayer.new()
	yard.add_child(yard.hud)
	var bridge := ArkBridge.new()
	bridge.world = yard
	yard.add_child(bridge)
	for shown: bool in [true, false]:
		yard.hud.visible = shown  # HubHop._board hides it for the flight
		bridge.open_bridge()
		assert_false(yard.hud.visible)
		bridge.close_bridge()
		assert_eq(yard.hud.visible, shown)
