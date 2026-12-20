extends Node
## O062: the production first arrival on Tidewell (as tools/opus/o061/tide_driver.gd), loaded
## by island_probe.gd once the fresh Verdance world is up, so the ledger reads the campaign globe
## (its seed and its env, which sets the world's hover_water) rather than --orbit-planet's.


func _ready() -> void:
	GameState.flags.erase("verdance_repair_route")  # Verdance-only, not carried (cradle.json carry_flags)
	print("[x024] flying to Tidewell: %s" % str(Homeward.travel_to_planet(2, get_tree())))


static func on_tidewell() -> bool:
	return Homeward.current_planet() == 2
