extends RefCounted
## [F226] The real deck (audio/tunes_director.gd) and library (systems/tunes.gd) with exactly
## three owned songs and one scratched disc, played for a long time with scene changes between
## songs. Counts how often a song comes back too early.
##
## The save is a new game after the game's own first find: the main theme, the first CD and its
## bonus track are owned (exactly three), and a scratched disc of a fourth song is in the case.
##
## The deck stands in the game's own place (Audio/TunesDirector) and is stepped by hand.
## Scene changes, as the game makes them:
##   "title"    back to the title and into the save again (context none, then play)
##   "load"     a loading screen in the middle of a song (the deck clears its players)
##   "restart"  the game is closed and opened: a new deck, the CD player's saved mode restored
##   "broken"   the player puts the scratched disc on (one copy is put back in the case first:
##              the question here is what a one-play disc does to the rotation around it)
##
## Words: an IMMEDIATE repeat is the same owned song twice in a row (whatever was heard in
## between that is not one of the three). An EARLY repeat is a song coming back while one of
## the other two has not been heard since its last play (A B A).

const Director := preload("res://audio/tunes_director.gd")
## What a new game owns once the first CD is found (checked in reset against the real find).
const OWNED: Array[String] = ["greenfall_main", "morning_shift", "sunbaked"]
const BROKEN := "dune_caravan"
const KINDS: Array[String] = ["title", "load", "restart", "broken"]


class Deck extends Director:
	var loading := false

	func _loading() -> bool:
		return loading


var host: Node
var deck: Deck
var heard: Array = []  # [id, scene change kinds since the previous start]
var _since: Array[String] = []
var _real: Node
var _keep: Dictionary = {}
var _seed: int = 0


func begin(p_host: Node) -> void:
	host = p_host
	_keep = {"flags": GameState.flags, "stats": GameState.stats, "music": Audio.music_enabled,
		"master": Settings.master_volume, "vol": Settings.music_volume, "duck": Audio._duck, "duck_until": Audio._duck_until_us}
	_real = Audio.get_node_or_null("TunesDirector")
	if _real:
		_real.name = "TunesDirectorAside"
	Audio.music_enabled = true
	Settings.master_volume = 0.7
	Settings.music_volume = 0.55
	Audio._duck = 0.0
	Audio._duck_until_us = 0


func end() -> void:
	_drop_deck()
	if _real:
		_real.name = "TunesDirector"
	GameState.flags = _keep["flags"]
	GameState.stats = _keep["stats"]
	Audio.music_enabled = _keep["music"]
	Settings.master_volume = _keep["master"]
	Settings.music_volume = _keep["vol"]
	Audio._duck = _keep["duck"]
	Audio._duck_until_us = _keep["duck_until"]


func _drop_deck() -> void:
	if deck:
		deck.set_context("none")
		Audio.remove_child(deck)
		deck.free()
		deck = null


func _new_deck() -> void:
	_drop_deck()
	deck = Deck.new()
	deck.manual = true
	deck.name = "TunesDirector"
	Audio.add_child(deck)
	_seed += 1
	deck.rng.seed = _seed
	deck.song_started.connect(func(id: String) -> void:
		heard.append([id, _since.duplicate()])
		_since.clear())


## A clean save with the three songs and the first CD found. `radio`: "shuffle" (the CD
## player's random songs) or "" (the background music with its breaks).
func reset(seed_n: int, radio: String) -> void:
	_seed = seed_n * 1000
	GameState.flags = {}
	GameState.stats = {}
	_new_deck()
	deck.set_context("play")
	Tunes.find_first_cd()  # the game's own first find: the first CD, its bonus track, the main theme
	deck.tick(0.1)
	deck.set_radio(Tunes.OFF)
	deck.tick(5.0)
	deck.recent.clear()
	deck.radio = ""
	heard.clear()
	_since.clear()
	deck.set_context("none")
	deck.set_context("play")
	if radio != "":
		deck.set_radio(radio)


## Time until the next song starts (or `limit` seconds pass).
func next_song(limit: float = 1200.0) -> bool:
	var n: int = heard.size()
	var t: float = 0.0
	while heard.size() == n and t < limit:
		deck.tick(1.0)
		t += 1.0
	return heard.size() > n


func change(kind: String) -> void:
	_since.append(kind)
	var mode: String = deck.radio
	match kind:
		"title":
			deck.set_context("none")
			deck.tick(0.1)
			deck.set_context("play")
		"load":
			deck.loading = true
			deck.tick(0.1)
			deck.set_context("none")
			deck.set_context("play")
			deck.tick(0.1)
			deck.loading = false
		"restart":
			_new_deck()
			deck.set_context("play")
			if mode != "":
				deck.set_radio(mode, true)
		"broken":
			if not (BROKEN in Tunes.held()):
				Tunes.held().append(BROKEN)
			Tunes.play_scratched(BROKEN, false)


## Plays until `songs` owned-song starts were heard. After each start, with chance `p_change`,
## a few seconds into the song one scene change of a kind from `kinds` happens.
func session(songs: int, p_change: float, kinds: Array[String], rng: RandomNumberGenerator) -> void:
	var owned := 0
	var guard := 0
	while owned < songs and guard < songs * 6:
		guard += 1
		if not next_song():
			break
		if str(heard[-1][0]) in OWNED:
			owned += 1
		if not kinds.is_empty() and rng.randf() < p_change:
			deck.tick(float(rng.randi_range(3, 40)))
			change(kinds[rng.randi() % kinds.size()])


## Counts over the owned songs in `seq` (entries [id, kinds]).
static func tally(seq: Array) -> Dictionary:
	var own: Array = seq.filter(func(e: Array) -> bool: return str(e[0]) in OWNED)
	var out := {"songs": own.size(), "immediate": 0, "early": 0, "immediate_after": {}, "longest_wait": 0, "share": {}}
	var last_at: Dictionary = {}
	var pending: Array[String] = []
	var k := 0
	for e: Array in seq:
		pending.append_array(e[1])
		var id: String = str(e[0])
		if not (id in OWNED):
			pending.append("broken_heard")
			continue
		out.share[id] = int(out.share.get(id, 0)) + 1
		if k >= 1 and str(own[k - 1][0]) == id:
			out.immediate += 1
			var why: String = "nothing" if pending.is_empty() else ",".join(_unique(pending))
			out.immediate_after[why] = int(out.immediate_after.get(why, 0)) + 1
		elif k >= 2 and str(own[k - 2][0]) == id:
			out.early += 1
		if last_at.has(id):
			out.longest_wait = maxi(out.longest_wait, k - int(last_at[id]) - 1)
		last_at[id] = k
		pending.clear()
		k += 1
	return out


static func _unique(a: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for x: String in a:
		if not (x in out):
			out.append(x)
	return out


## The same question at the level of the pick rule alone: `picker` is Tunes._weighted or the
## F226 candidate. Events between songs: "broken" puts a non-pool id into recent, "restart"
## empties recent (and hands the candidate the last song as `remembered`).
static func model(picker: Callable, songs: int, p_change: float, kinds: Array[String], seed_n: int, remember: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var events := RandomNumberGenerator.new()
	events.seed = seed_n + 77
	var pool: Array[String] = OWNED.duplicate()
	var recent: Array = []
	var remembered := ""
	var seq: Array = []
	var since: Array[String] = []
	var even := func(_id: String) -> float: return 1.0
	while seq.filter(func(e: Array) -> bool: return str(e[0]) in OWNED).size() < songs:
		var id: String = picker.call(pool, recent, rng, even, remembered if remember else "")
		seq.append([id, since.duplicate()])
		since.clear()
		recent.append(id)
		remembered = id
		while recent.size() > 6:
			recent.remove_at(0)
		if not kinds.is_empty() and events.randf() < p_change:
			var kind: String = kinds[events.randi() % kinds.size()]
			since.append(kind)
			if kind == "restart":
				recent.clear()
			elif kind == "broken":
				seq.append([BROKEN, since.duplicate()])
				since.clear()
				recent.append(BROKEN)
	return seq


static func owned_now() -> Array[String]:
	var out: Array[String] = Tunes.found()
	out.sort()
	return out


static func add(total: Dictionary, t: Dictionary) -> void:
	for k: String in ["songs", "immediate", "early"]:
		total[k] = int(total.get(k, 0)) + int(t[k])
	total["longest_wait"] = maxi(int(total.get("longest_wait", 0)), int(t.longest_wait))
	for part: String in ["immediate_after", "share"]:
		if not total.has(part):
			total[part] = {}
		for key: String in t[part]:
			total[part][key] = int(total[part].get(key, 0)) + int(t[part][key])
