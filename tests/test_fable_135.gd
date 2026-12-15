extends GutTest
## F135: time to three distinct playable songs, and the smallest placement change.
## Report: docs/fable/F135.md.

const Supply := preload("res://systems/fable/f135/song_supply.gd")
const Director := preload("res://audio/tunes_director.gd")

const SEEDS := 200
const LIMIT_S := 4.0 * 3600.0

var _flags: Dictionary
var _stats: Dictionary
var _real: Node
var _mood := ""
var deck: Node


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {}
	Audio._duck = 0.0
	Audio._duck_until_us = 0
	_mood = Audio.get_music_mood()
	Audio.set_music_mood("explore")
	_real = Audio.get_node_or_null("TunesDirector")
	if _real:
		Audio.remove_child(_real)
	deck = Director.new()
	deck.manual = true
	deck.name = "TunesDirector"
	Audio.add_child(deck)


func after_each() -> void:
	Audio.remove_child(deck)
	deck.free()
	if _real:
		Audio.add_child(_real)
	Audio.set_music_mood(_mood)
	GameState.flags = _flags
	GameState.stats = _stats


func _wake_sites() -> Array:
	var out: Array = []
	for h: Dictionary in Economy.read_json("res://data/planets.json").get("verdance", {}).get("hubs", []):
		out.append(int(h.get("site", -1)))
	return out


func _names() -> Dictionary:
	var out := {}
	for h: Dictionary in Economy.read_json("res://data/planets.json").get("verdance", {}).get("hubs", []):
		out[int(h.get("site", -1))] = str(h.get("name", ""))
	return out


func _stats_of(values: Array) -> String:
	var v := values.duplicate()
	v.sort()
	return "median %.1f, 10%% %.1f, 90%% %.1f, worst %.1f min" % [v[v.size() / 2] / 60.0, v[v.size() / 10] / 60.0, v[v.size() * 9 / 10] / 60.0, v[v.size() - 1] / 60.0]


## The collection the moment the first disc is picked up, and what can be chosen by hand.
func test_collection_at_the_first_cd() -> void:
	assert_eq(Tunes.found().size(), 1, "before: only the main theme is owned")
	assert_false(Tunes.radio_open(), "and nothing can be played")
	assert_true(Tunes.find_first_cd())
	var owned := Tunes.found()
	gut.p("owned at pickup: %s" % str(owned))
	assert_eq(owned.size(), 3, "three distinct songs are owned at once: main theme, the CD, its bonus track")
	var by_hand: Array = []
	for id: String in owned:
		if Tunes.can_play_anywhere(id):
			by_hand.append(id)
	gut.p("playable by choice with no CD player and no Juno Music: %s" % str(by_hand))
	assert_eq(by_hand, [Tunes.first_cd_id()], "only the CD itself can be chosen anywhere")
	assert_eq(CdFinds.candidates("verdance", 0).size(), 0, "no intact CD drops from rubble on Verdance")
	var scratch := Tunes.scratch_cfg()
	gut.p("one-play (scratched) discs that can turn up on Verdance: %d songs, from hex %d on, %.1f%% a hex, then %d hexes of rest" % [
		Tunes.scratch_candidates("verdance").size(), int(scratch.get("min_hexes", 12)), float(scratch.get("chance", 0.025)) * 100.0, int(scratch.get("cooldown_hexes", 6))])
	gut.p("CD player build: %s" % str(Economy.read_json("res://data/camp.json").get("builds", {}).get("radio", {}).get("cost", {})))


## What is actually heard: background shuffle only, and with the CD player / Juno on shuffle.
func test_time_until_three_distinct_songs_are_heard() -> void:
	# [label, CD player mode, share of each minute with a spoken line, runs]
	var routes := [
		["background only, quiet play", "", 0.0, SEEDS],
		["background only, a line a third of every minute", "", 0.33, SEEDS],
		["shuffle on the CD player or Juno", Tunes.SHUFFLE, 0.0, SEEDS],
		["replays the first CD by choice", Tunes.first_cd_id(), 0.0, 20],
	]
	for route: Array in routes:
		var times: Array = []
		var third := {}
		var missed := 0
		for sd: int in int(route[3]):
			GameState.flags = {}
			GameState.stats = {}
			for i: int in deck._slot.size():
				deck._clear_slot(i)
			deck.radio = ""
			var r := Supply.time_to_distinct(deck, 13500 + sd, 3, str(route[1]), LIMIT_S, float(route[2]))
			if float(r.t) < 0.0:
				missed += 1
				continue
			times.append(float(r.t))
			third[str((r.order as Array)[2])] = int(third.get(str((r.order as Array)[2]), 0)) + 1
		gut.p("%s: %s; %d of %d never within 4 h; third song: %s" % [route[0], _stats_of(times) if not times.is_empty() else "no run reached three",
			missed, int(route[3]), str(third)])
		if str(route[1]) == Tunes.first_cd_id():
			assert_eq(times.size(), 0, "a chosen song loops: nothing else is ever heard until the player changes it")
		else:
			assert_eq(missed, 0, "three distinct songs are always heard")


## Where the hidden CDs lie today, base by base in wake order.
func test_layout_today_and_the_dead_base() -> void:
	var sites: Array = Treasures.planet_cfg("verdance").get("cd_sites", [])
	var mine := Supply.layout("verdance", sites)
	var real := Treasures.cds("verdance")
	assert_eq(mine.size(), real.size())
	for i: int in real.size():
		assert_eq(mine[i].cd, real[i].cd, "the model lays CDs out as Treasures.cds does")
		assert_eq(mine[i].site, real[i].site)
	var names := _names()
	for row: Dictionary in Supply.new_songs_by_base("verdance", sites, _wake_sites()):
		gut.p("  today    %-15s %-20s new %-5s running total %d" % [names[row.site], row.cd, str(row.new), row.total])
	var dead := Supply.dead_sites("verdance", sites)
	gut.p("bases whose CD is already owned at the first pickup: %s" % str(dead.map(func(s: int) -> String: return names[s])))
	assert_eq(dead.size(), 1, "one base hides a CD the player already owns")


## The smallest change: one list order in data/treasures.json. Same bases, same songs, no base
## that had a new song before loses its turn earlier in the route.
func test_smallest_change() -> void:
	var sites: Array = Treasures.planet_cfg("verdance").get("cd_sites", [])
	var wake := _wake_sites()
	var names := _names()
	var bonus := str(Tunes.first_cd_cfg().get("bonus_track", ""))
	# Proposal A (data only): the already-owned song takes whichever base stands at its place in
	# the list, so put the last base of the route there. The bases after it move up one place.
	var slot := -1
	var rows := Supply.layout("verdance", sites)
	for i: int in rows.size():
		if str(rows[i].cd) == bonus:
			slot = i
	assert_gt(slot, -1, "the bonus track holds a place in the list today")
	var last: int = wake[wake.size() - 1]
	var a: Array = []
	for v: Variant in sites:
		if int(v) != last:
			a.append(int(v))
	a.insert(slot, last)
	# Proposal B (one condition in Treasures.cds): the bonus track takes no base.
	var today := Supply.new_songs_by_base("verdance", sites, wake)
	var with_a := Supply.new_songs_by_base("verdance", a, wake)
	var with_b := Supply.new_songs_by_base("verdance", sites, wake, [bonus])
	gut.p("cd_sites today %s, proposal A %s" % [str(sites), str(a)])
	for i: int in wake.size():
		gut.p("  %-15s today %d (%s)   A %d (%s)   B %d (%s)" % [names[wake[i]], today[i].total, today[i].cd, with_a[i].total, with_a[i].cd, with_b[i].total, with_b[i].cd])
	for i: int in wake.size():
		assert_gte(with_a[i].total, today[i].total, "A never has fewer new songs by base %d" % i)
		assert_gte(with_b[i].total, today[i].total, "B never has fewer new songs by base %d" % i)
	assert_eq(with_a[wake.size() - 1].total, today[wake.size() - 1].total, "A gives the same songs in the end")
	assert_eq(Supply.dead_sites("verdance", sites, [bonus]).size(), 0, "B leaves no dead base")
	assert_eq(a.size(), sites.size())
	var changed := 0
	for i: int in sites.size():
		if int(sites[i]) != int(a[i]):
			changed += 1
	gut.p("list entries that move in A: %d" % changed)
