extends AutoplayBot
## [O025] tools/autoplay.gd as shipped, with two switches:
## - hire_finder: put the one Parts Finder first in the robot order once its research is done
##   (haul_rig), and save for it like any other robot;
## - no_dig: never dig buried parts (the product rule "no digging"; the shipped bot digs what the
##   detector finds close by).
## Every other decision is the stock bot's.

var hire_finder: bool = false
var no_dig: bool = false


func _next_robot() -> String:
	var fleet: Fleet = world.fleet
	if hire_finder and fleet != null and fleet.count("finder") == 0 and Research.robot_unlocked("finder") \
			and not fleet.build_block_reason("finder").begins_with(tr("Crew full")):
		return "finder"
	return super._next_robot()


func _do_dig(p: Patch) -> bool:
	if no_dig:
		return false
	return super._do_dig(p)
