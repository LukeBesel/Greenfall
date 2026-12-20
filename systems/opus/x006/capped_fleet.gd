extends SphereFleet
## [X006] Candidate only: the production SphereFleet with the one cap rule from docs/opus/X006.md.
## The two functions below are exactly the hunk proposed for robots/sphere/sphere_fleet.gd.
## Rule: every new robot on a round planet needs room under the Fabricator's planet cap
## (BotFabricator.cap_for_cells, 98 on Verdance) as well as its Bay's job crew limit. A paid Bay
## order is checked when it is placed; at release it may go one over (release_role, unchanged), so
## each Bay adds at most one robot past either limit. Nothing ever removes a robot.


## The planet's fleet cap: the same number the Fabricator stops at (98 on Verdance). Read from
## the planet's globe spec, which is what the live globe is generated from.
func planet_cap() -> int:
	var freq := int(GlobeSpec.of(PlanetSteps.planet()).frequency)
	return BotFabricator.cap_for_cells(GlobeSpec.cells_for(freq)) if crew != null else 0


func build_block_reason(type_id: String) -> String:
	# The one Parts Finder is not a crew robot and stays exempt.
	var cap := planet_cap()
	if type_id != "finder" and cap > 0 and robot_total() >= cap \
			and PlanetRobots.allowed_here(type_id, count(type_id)) and Research.robot_unlocked(type_id):
		return tr("No room for more robots.")
	return super.build_block_reason(type_id)
