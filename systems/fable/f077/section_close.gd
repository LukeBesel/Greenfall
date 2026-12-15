extends RefCounted
## F077: closes finished painted areas before the crew is written to a save.
##
## SphereCrew only announces a finished Clean area ("Area clean!", and the robots'
## move to the next hexes close by) for an area that saw real work, and it remembers
## that in memory only (_pending_area). The check runs about once a second
## (prune_zones). A save written between the last hex turning clean and that check
## holds a painted area with nothing dirty in it; after a load nothing says it was
## worked, so the area closes without its notice. Running the check before the save
## closes it on the saving side, where the memory still exists.
##
## Proposed call site (reserved file): the first line of SphereCrew.to_dict(), or
## OrbitCrews.save_crew() before it asks the crew for its dictionary.


## Returns how many painted hexes were closed.
static func settle(crew: SphereCrew) -> int:
	return crew.prune_zones() if crew != null and crew.cells != null else 0
