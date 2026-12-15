extends RefCounted
## F074: a pre-patch crew save rebuilt by hand, in every older shape SphereCrew.from_dict
## still accepts. Nothing here comes from a player's save: the ids are cells of the F071
## replay world and the numbers are made up.
##
## Older shapes covered (each has a reader in from_dict or SphereRobotKinds.saved_role):
##   - no "v", no "zone_n", no "hub_log" keys at all;
##   - robots without "role", "heading", "log" or "carry"; a retired type id;
##   - a Multibot with a load and no role (it was hauling);
##   - a Haul Bug carrying more bales than any current cap allows;
##   - a painted clean zone half done: dirty cells, finished cells, the same cell twice,
##     and cell ids that are not on this globe;
##   - zone head counts by plain role, with zero and negative entries;
##   - bales without "dir" or "units"; one of Lumi's adopted bales with volume but no
##     grade ("raw" + "units", no "info");
##   - the per-base log with pending_clean as a plain number.


static func build(region: PackedInt32Array, hub: int, dirs: Callable, overload: int = 9) -> Dictionary:
	var d0: Array = dirs.call(region[3])
	var d1: Array = dirs.call(region[9])
	var d2: Array = dirs.call(region[14])
	var load: Array = []
	for i: int in overload:
		load.append(20.0 + i)
	var painted: Array = []
	for i: int in range(20, 44):
		painted.append(region[i])
	painted.append(region[25])  # twice
	painted.append(-3)
	painted.append(99999999)
	return {
		"robots": [
			{"name": "Bolt-1", "type": "scoopie", "tier": 0, "hub": hub, "dir": d0, "hopper": 7.25},
			{"name": "Bolt-1", "type": "seedling", "tier": 0, "hub": hub, "dir": d1, "hopper": 3.5},
			{"name": "Tin-2", "type": "multibot", "tier": 0, "hub": hub, "dir": d2, "hopper": 0.0, "carry": [11.0, 12.5]},
			{"name": "Rivet-3", "type": "haulbug", "tier": 0, "hub": hub, "dir": d1, "hopper": 0.0, "carry": load,
				"log": {"hauled": 40.0}},
		],
		"bales": [
			{"cell": region[5], "value": 31.0},
			{"cell": region[6], "value": 18.5, "units": 9.0},
			{"cell": region[7], "value": 44.0, "units": 8.0, "raw": 44.0},
		],
		"cashed": 321.5,
		"zones": {"clean": painted, "haul": [region[5], region[6]]},
		"zone_n": {"clean": 2, "haul": 0, "skim": -1},
		"hub_log": {str(hub): {"junk": 55.0, "pending_clean": 4.0}},
	}
