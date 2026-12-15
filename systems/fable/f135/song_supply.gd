extends RefCounted
## F135: when does a player have three distinct songs, and what is the smallest placement change.
##
## Everything is read from the live rules: Tunes (collection, shuffle pick, play rights),
## Treasures.cds (which base hides which CD), a real TunesDirector for what is actually heard.
## Nothing here changes a table or a save.

const TICK := 1.0


## The CDs of a planet by base, as Treasures.cds lays them out, for any site list.
## `skip` are songs that take no site (the proposal: the first disc's bonus track).
## Returns [{site, cd}] in song order. With today's list and no skip it equals Treasures.cds.
static func layout(pid: String, sites: Array, skip: Array = []) -> Array:
	var out: Array = []
	var first := str(Tunes.cfg().get("first_cd", {}).get("song", ""))
	var i := 0
	for s: Dictionary in Tunes.songs():
		var sid := str(s["id"])
		if s.has("secret") or str(s.get("unlock", "cd")) != "cd" or Tunes.found_on(sid) != pid or sid == first or not Tunes.has_file(sid):
			continue
		if sid in skip:
			continue
		if i >= sites.size():
			break
		out.append({"site": int(sites[i]), "cd": sid})
		i += 1
	return out


## Bases whose CD the player already owns the moment the first disc is picked up.
static func dead_sites(pid: String, sites: Array, skip: Array = []) -> Array:
	var owned := [str(Tunes.first_cd_cfg().get("song", "")), str(Tunes.first_cd_cfg().get("bonus_track", ""))]
	var out: Array = []
	for row: Dictionary in layout(pid, sites, skip):
		if str(row.cd) in owned:
			out.append(int(row.site))
	return out


## How many new songs the first `n` bases of the wake order (hub ids) give.
static func new_songs_by_base(pid: String, sites: Array, wake_sites: Array, skip: Array = []) -> Array:
	var owned := [str(Tunes.first_cd_cfg().get("song", "")), str(Tunes.first_cd_cfg().get("bonus_track", ""))]
	var by_site := {}
	for row: Dictionary in layout(pid, sites, skip):
		by_site[int(row.site)] = str(row.cd)
	var out: Array = []
	var total := 0
	for site: Variant in wake_sites:
		var cd := str(by_site.get(int(site), ""))
		var fresh := cd != "" and not cd in owned
		if fresh:
			total += 1
		out.append({"site": int(site), "cd": cd, "new": fresh, "total": total})
	return out


## Seconds after the first CD is picked up until `want` distinct songs have been heard, on a
## real director. `radio` "" = background only, "shuffle" = the CD player or Juno on shuffle.
## Returns {t, order: [ids], at: [seconds]}; t is -1 if not reached within `limit_s`.
## `talk` is the share of each minute a spoken line is on (new songs wait for lines).
static func time_to_distinct(deck: Node, rng_seed: int, want: int, radio: String, limit_s: float, talk: float = 0.0) -> Dictionary:
	deck.rng.seed = rng_seed
	deck.recent.clear()
	deck.set_context("none")
	deck.set_context("play")
	var heard: Array = []
	var at: Array = []
	var clock := [0.0]
	var on_start := func(id: String) -> void:
		if not id in heard:
			heard.append(id)
			at.append(clock[0])
	deck.song_started.connect(on_start)
	Tunes.find_first_cd()
	if radio != "":
		deck.set_radio(radio)
	while clock[0] < limit_s and heard.size() < want:
		Audio._duck = 1.0 if fmod(clock[0], 60.0) < talk * 60.0 else 0.0
		deck.tick(TICK)
		clock[0] += TICK
	Audio._duck = 0.0
	deck.song_started.disconnect(on_start)
	return {"t": clock[0] if heard.size() >= want else -1.0, "order": heard, "at": at}
