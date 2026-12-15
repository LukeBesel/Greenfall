extends RefCounted
## F108 prototype, not wired into the game. Keeps "Area clean!" exactly once
## per painted group across Continue.
##
## SphereCrew announces a painted patch when its last tile is clean and at
## least one of its tiles was dirty while painted (`_pending_area`). The
## save keeps the paint but not that mark: after a load only tiles that are
## still dirty are marked again. A group whose work was already done when
## the game was saved (Lumi cleared the last tile under a second before the
## save, or the group is later split off by erasing a connector) is then
## dropped in silence.
##
## save() adds one key to the crew's own dictionary, load() restores the
## marks from it. A save without the key loads as it does today.

const KEY := "zone_pending"


static func save(crew: SphereCrew) -> Dictionary:
	var d := crew.to_dict()
	d[KEY] = crew._pending_area.keys()
	return d


static func load(crew: SphereCrew, d: Dictionary) -> void:
	crew.from_dict(d)
	if not d.has(KEY):
		return
	var painted: Dictionary = crew.zones.get("clean", {})
	crew._pending_area.clear()
	for c: Variant in d[KEY]:
		if painted.has(int(c)):
			crew._pending_area[int(c)] = true
