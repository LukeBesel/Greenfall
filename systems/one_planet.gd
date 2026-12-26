class_name OnePlanet
extends RefCounted
## One planet in this release: what a Verdance player is shown while the planets after it are
## closed (Homeward.next_closed(); data/homeward.json "closed"). Lists and counts leave out what
## can never be found here: Codex pages about the other planets, their relics in the collection,
## their CDs and artists, research and curiosities that only serve them. Nothing is removed from
## a save: a hidden thing an old save already has stays in the save and comes back when the
## planets open (set a planet's "open", or the dev flag --open-planets).


static func on() -> bool:
	return Homeward.next_closed()


## A planet id ("ochre") this release has not opened. Verdance and unknown ids are never closed.
static func planet_closed(id: String) -> bool:
	if id == "" or not on():
		return false
	var k: int = Homeward.planet_index(id)
	return k > 0 and not Homeward.planet_open(k)


## True when `id` is in the list data/homeward.json closed.<list_key>, while the gate is closed.
static func hidden(list_key: String, id: String) -> bool:
	return on() and id in (Homeward.closed_cfg().get(list_key, []) as Array)


## A Codex entry key ("homeward:charter") the Codex leaves out: closed.hide_codex names whole
## categories ("homeward") or single keys.
static func codex_hidden(key: String) -> bool:
	if not on():
		return false
	if key.begins_with("animals:") and planet_closed(str(FaunaRules.def(key.trim_prefix("animals:")).get("planet", ""))):
		return true  # an animal of a closed planet's own
	var hide: Array = Homeward.closed_cfg().get("hide_codex", [])
	return key in hide or key.get_slice(":", 0) in hide


## The names of the closed planets as the player would read them (English), for checks.
static func closed_names() -> Array[String]:
	var out: Array[String] = []
	var ps: Array = Homeward.planets()
	for k: int in range(1, ps.size()):
		if not Homeward.planet_open(k):
			out.append(str((ps[k] as Dictionary).get("name", "")))
	return out
