extends RefCounted
## O094 (ported from Fable's tools/fable/f131/deck_rig.gd on fable/verdance-F131-17ecc8b, then
## extended): a second save profile with its own copy of the disc, the real title screen
## (Tunes.setup_title), and a library-isolation check after every step.
##
## F131-F134: the real CD deck (audio/tunes_director.gd) and the real library rules
## (systems/tunes.gd) on a bench. The deck is put in the place of the game's own
## ("Audio/TunesDirector"), so Tunes.play, Radio.play, Tunes.skip_track and
## Tunes.play_scratched all reach it the way they do in play. Time is stepped by hand.
##
## A step is one short word (see STEPS). run(steps) plays a list of them from a clean
## bench and checks the ledger after every step. The ledger is kept outside the game:
## it listens to the deck's own signals and counts the discs.

const Director := preload("res://audio/tunes_director.gd")
const LockerItems := preload("res://systems/locker_items.gd")

## A scratched disc of a song Lumi does not own. No story moment is marked for it.
const ID := "dune_caravan"
const KEY := "s:" + ID
const OWNED := "sunbaked"

## Every step the bench knows. The first group is what a player can do, the second is
## what the game does around them.
const STEPS: Array[String] = [
	"case", "rubble", "listen", "menu", "off", "song", "shuffle", "back", "skip",
	"mute", "launch", "travel", "load", "voice", "film", "jukebox", "intro", "scene", "t", "T",
	"profile", "title",
]


class Deck extends Director:
	var loading := false

	func _loading() -> bool:
		return loading

	## Back to the state of a deck that was just made. checked by test_fable_131 against
	## decks that really were just made.
	func wipe(seed_: int) -> void:
		for i: int in _slot.size():
			_clear_slot(i)
		_crackle.stop()
		context = "none"
		radio = ""
		paused = false
		listening_paused = false
		_resume_after_menu = false
		gap_left = 0.0
		recent.clear()
		hush = false
		scratch = ""
		menu_pool.clear()
		menu_first = ""
		menu_main_weight = 1.0
		_scratch_t = 0.0
		_scratch_waiting = ""
		_scratch_in_rubble = false
		_scratch_owner = {}
		_case_in_transit = false
		_first_waiting = ""
		_intro_waiting = ""
		moment = ""
		_moment_id = ""
		_ending_played = false
		_main = 0
		_was_loading = false
		_pool_t = 0.0
		_pool_ok = false
		loading = false
		rng.seed = seed_


var host: Node
## Tests may put a deliberately wrong deck here to show the ledger notices.
var deck_class: GDScript = Deck
var deck: Deck
var worlds: Array[Dictionary] = [{}, {}]
var here: int = 0
var profile: Dictionary = {}
var saved: String = ""

## The ledger.
var starts: int = 0  # scratch_started for ID
var breaks: int = 0  # scratch_finished for ID
var heard: int = 0  # song_started for ID, whatever the reason
var first_spent: int = 0  # play_count at the last checkpoint
var total0: int = 0  # copies + plays at the last checkpoint
var head: float = -1.0  # playhead of the listen in progress
var owned_now: bool = false
var log: Array[String] = []
## O094: the other save slot. It has one copy of its own; a listen asked for in one profile
## must never spend the other's copy, and neither library ever gains the song.
var other: Dictionary = {}
var in_other: bool = false
var other_first: int = 0
var other_total0: int = 0
var saved_in_other: bool = false
var cds_found0: int = 0

var _real: Node
var _keep: Dictionary = {}
var _voice := false
var _film := false
var _muted := false


func begin(p_host: Node) -> void:
	host = p_host
	_keep = {"flags": GameState.flags, "stats": GameState.stats, "music": Audio.music_enabled,
		"master": Settings.master_volume, "vol": Settings.music_volume, "duck": Audio._duck,
		"duck_until": Audio._duck_until_us, "bar": Subtitles.current}
	_real = Audio.get_node_or_null("TunesDirector")
	if _real:
		_real.name = "TunesDirectorAside"
	_make_deck()


func end() -> void:
	_calm()
	deck.set_context("none")
	Audio.remove_child(deck)
	deck.free()
	if _real:
		_real.name = "TunesDirector"
	GameState.flags = _keep["flags"]
	GameState.stats = _keep["stats"]
	Audio.music_enabled = _keep["music"]
	Settings.master_volume = _keep["master"]
	Settings.music_volume = _keep["vol"]
	Audio._duck = _keep["duck"]
	Audio._duck_until_us = _keep["duck_until"]
	Subtitles.current = _keep["bar"]


func _make_deck() -> void:
	deck = deck_class.new()
	deck.manual = true
	deck.name = "TunesDirector"
	Audio.add_child(deck)
	deck.scratch_started.connect(func(id: String) -> void:
		if id == ID:
			starts += 1
			head = -1.0)
	deck.scratch_finished.connect(func(id: String) -> void:
		if id == ID:
			breaks += 1)
	deck.song_started.connect(func(id: String) -> void:
		if id == ID:
			heard += 1)


## Everything that can hold a song back is let go.
func _calm() -> void:
	host.get_tree().paused = false
	Audio._sync_world_pause()
	Subtitles.film_hold(false)
	Audio._duck = 0.0
	Audio._duck_until_us = 0
	Audio.music_enabled = true
	Settings.master_volume = 0.7
	Settings.music_volume = 0.55
	Audio._hush_by.erase(self)
	_voice = false
	_film = false
	_muted = false
	if deck:
		deck.loading = false
		deck.set_paused(false)


## A clean bench: Lumi owns the first CD, has `in_case` scratched copies of ID in the
## case and, with `in_rubble`, one more lying where it was found.
func reset(in_case: int = 1, in_rubble: bool = false, seed_: int = 1, fresh_deck: bool = false) -> void:
	_calm()
	if fresh_deck:
		var old := deck
		Audio.remove_child(old)
		old.free()
		_make_deck()
		deck.rng.seed = seed_
	else:
		deck.wipe(seed_)
	worlds = [{"songs": {"found": [OWNED], "first_cd": true}}, {}]
	here = 0
	profile = {"current": 0}
	GameState.flags = worlds[0]
	GameState.stats = {}
	for i: int in in_case:
		Tunes.held().append(ID)
	if in_rubble:
		CdFinds.pending()[KEY] = {"hex": 4, "hub": 0, "planet": "verdance", "scratched": true}
	saved = ""
	starts = 0
	breaks = 0
	heard = 0
	head = -1.0
	owned_now = false
	log.clear()
	other = {"songs": {"found": [OWNED], "first_cd": true, "scratched": [ID]}}
	Tunes._title_opened = true  # the game opens the title once per launch; a bench run must not depend on run order
	in_other = false
	saved_in_other = false
	deck.set_context("play")
	_checkpoint()


func _checkpoint() -> void:
	first_spent = plays_main() + plays_other() - starts
	total0 = copies() + plays_main()
	other_total0 = copies_other() + plays_other()
	cds_found0 = int(GameState.stats.get("cds_found", 0))


static func _songs(f: Dictionary) -> Dictionary:
	var s: Variant = f.get("songs")
	return s if s is Dictionary else {}


static func _plays_in(f: Dictionary) -> int:
	var p: Variant = _songs(f).get("plays")
	return int((p as Dictionary).get(ID, 0)) if p is Dictionary else 0


static func _held_in(f: Dictionary) -> int:
	var h: Variant = _songs(f).get("scratched")
	return (h as Array).count(ID) if h is Array else 0


func plays_main() -> int:
	return _plays_in(worlds[here])


func plays_other() -> int:
	return _plays_in(other)


func copies_other() -> int:
	var n: int = _held_in(other)
	var pend: Variant = _songs(other).get("pending")
	if pend is Dictionary and (pend as Dictionary).has(KEY):
		n += 1
	return n


## Physical copies of the disc that still exist: the case Lumi carries plus the finds
## left in the rubble of every world.
func copies() -> int:
	var n: int = _held_in(worlds[here])
	for w: Dictionary in worlds:
		var s: Variant = w.get("songs")
		if s is Dictionary and (s as Dictionary).get("pending") is Dictionary and ((s as Dictionary)["pending"] as Dictionary).has(KEY):
			n += 1
	return n


func playhead() -> float:
	var s: Dictionary = deck._slot[deck._main]
	return float(s["t"]) if str(s["id"]) == ID else -1.0


func step(a: String) -> void:
	log.append(a)
	match a:
		"case":
			Tunes.play_scratched(ID, false)
		"rubble":
			Tunes.play_scratched(ID, true)
		"listen":
			deck.toggle_listening()
		"menu":
			host.get_tree().paused = not host.get_tree().paused
			Audio._sync_world_pause()
		"off":
			deck.set_radio(Tunes.OFF)
		"song":
			Tunes.play(OWNED)
		"shuffle":
			deck.set_radio(Tunes.SHUFFLE)
		"back":
			Tunes.stop()
		"skip":
			Tunes.skip_track(1)
		"mute":
			_muted = not _muted
			Settings.music_volume = 0.0 if _muted else 0.55
		"launch":
			deck.play_moment("launch")
		"travel":
			_travel()
		"load":
			_load()
		"voice":
			_voice = not _voice
			Audio._duck = 1.0 if _voice else 0.0
		"film":
			_film = not _film
			Subtitles.film_hold(_film)
		"jukebox":
			if Audio._hush_by.has(self):
				Audio._hush_by.erase(self)
			else:
				Audio._hush_by[self] = true
		"intro":
			deck.set_paused(not deck.paused)
		"scene":
			# Back to the title and into the same save again, without a new save.
			deck.set_context("none")
			deck.tick(0.1)
			deck.set_context("play")
		"t":
			deck.tick(0.3)
		"T":
			deck.tick(deck.track_length() + 30.0)
		"master":
			if Tunes.grant(ID, true):
				owned_now = true
		"save":
			saved = var_to_str(GameState.flags)
			saved_in_other = in_other
		"profile":
			_switch_profile()
		"title":
			# Back to the real title screen (its playlist from this save) and in again.
			deck.loading = true
			deck.tick(0.1)
			deck.loading = false
			Tunes.setup_title({"flags": GameState.flags.duplicate(true)})
			deck.tick(0.3)
			deck.tick(5.0)
			deck.loading = true
			deck.tick(0.1)
			Tunes.adopt_old_save()
			deck.set_context("play")
			deck.tick(0.1)
			deck.loading = false


## The rocket to the other world and the landing there, as planet/sites/orbit_sites.gd
## and the loader do it: the locker archives the case, the old yard's deck lets go, the
## new world's saved selection comes back.
func _travel() -> void:
	if in_other:
		return  # the other profile has a single world on this bench
	var source: Variant = GameState.flags.get("songs")
	LockerItems.archive(profile, GameState.flags)
	worlds[here] = GameState.flags
	saved = ""
	here = 1 - here
	profile["current"] = here
	GameState.flags = worlds[here]
	LockerItems.restore(profile, GameState.flags, GameState.stats)
	deck.carry_case_request(source)
	deck.tick(0.1)
	deck.loading = true
	deck.tick(0.1)
	deck.set_radio("", true)
	deck.set_context("none")
	deck.tick(0.1)
	deck.set_context("play")
	deck.set_radio(OWNED, true)
	deck.tick(0.1)
	deck.loading = false


## O094: pause menu -> title -> the other save slot -> Continue, as main_menu.gd and the loader
## do it. The yard's deck lets go of its selection on the way out and restores the slot's own.
func _switch_profile() -> void:
	deck.loading = true
	deck.tick(0.1)
	deck.set_radio("", true)
	deck.loading = false
	var target: Dictionary = worlds[here] if in_other else other
	Tunes.setup_title({"flags": target.duplicate(true)})
	deck.tick(0.3)
	deck.loading = true
	deck.tick(0.1)
	in_other = not in_other
	GameState.flags = target
	Tunes.adopt_old_save()
	deck.set_context("play")
	deck.tick(0.1)
	deck.loading = false


## Continue from the last save made on this bench (step "save"), or from now.
func _load() -> void:
	var text: String = saved if saved != "" and saved_in_other == in_other else var_to_str(GameState.flags)
	deck.loading = true
	deck.tick(0.1)
	deck.set_context("none")
	GameState.flags = str_to_var(text)
	if in_other:
		other = GameState.flags
	else:
		worlds[here] = GameState.flags
	Tunes.adopt_old_save()
	deck.set_context("play")
	deck.tick(0.1)
	deck.loading = false
	starts = 0
	breaks = 0
	heard = 0
	head = -1.0
	_checkpoint()


## "" when the ledger balances, else what is wrong.
func check() -> String:
	var plays: int = plays_main()
	var iso: String = isolation()
	if iso != "":
		return iso
	if owned_now:
		if deck.scratch == ID and starts == breaks:
			return "the deck holds a listen it never started"
		return ""
	if Tunes.is_found(ID):
		return "the song became owned"
	if copies() + plays != total0:
		return "discs and listens do not add up: %d copies + %d listens, was %d" % [copies(), plays, total0]
	if copies_other() + plays_other() != other_total0:
		return "other profile: %d copies + %d listens, was %d" % [copies_other(), plays_other(), other_total0]
	if plays + plays_other() - first_spent != starts:
		return "%d listens counted, %d started" % [plays + plays_other() - first_spent, starts]
	if heard != starts:
		return "the song started %d times for %d discs" % [heard, starts]
	if breaks > starts or starts - breaks != (1 if deck.scratch == ID else 0):
		return "%d started, %d broke, deck holds '%s'" % [starts, breaks, deck.scratch]
	if deck.current() == ID and deck.scratch != ID:
		return "the song plays with no disc on the deck"
	for i: int in deck._slot.size():
		if str(deck._slot[i]["id"]) == ID and i != deck._main and float(deck._slot[i]["target"]) > 0.0:
			return "two players hold the song"
	if deck.scratch == ID:
		var h: float = playhead()
		if h >= 0.0:
			if h + 0.0001 < head:
				return "the listen went back from %.2f s to %.2f s" % [head, h]
			head = h
	return ""


## O094: the song never joins either library, the radio, skip, the title playlist or the stats,
## however the listen ended. "" when isolated.
func isolation() -> String:
	if owned_now:
		return ""
	for f: Dictionary in [worlds[0], worlds[1], other, GameState.flags]:
		var fo: Variant = _songs(f).get("found")
		if fo is Array and (fo as Array).has(ID):
			return "the disc's song entered a library"
	if Tunes.found().has(ID) or Tunes.shuffle_pool().has(ID):
		return "the disc's song is in the playable collection"
	if Tunes.can_play(ID) or Tunes.can_play_anywhere(ID):
		return "the disc's song can be picked on the radio"
	if deck.radio == ID:
		return "the radio is set to the disc's song"
	if Tunes.adjacent(OWNED, 1) == ID or Tunes.adjacent(OWNED, -1) == ID:
		return "skip reaches the disc's song"
	if deck.menu_pool.has(ID):
		return "the title playlist has the disc's song"
	var most: int = cds_found0
	for f: Dictionary in [worlds[0], worlds[1], other]:
		var fo: Variant = _songs(f).get("found")
		if fo is Array:
			most = maxi(most, (fo as Array).size())
	if int(GameState.stats.get("cds_found", 0)) > most:
		return "cds_found grew from a scratched disc"
	return ""


## Plays `steps` from a clean bench. "" or the first thing wrong, with the steps so far.
func run(steps: Array, in_case: int = 1, in_rubble: bool = false, seed_: int = 1, fresh_deck: bool = false) -> String:
	reset(in_case, in_rubble, seed_, fresh_deck)
	for a: String in steps:
		step(a)
		var bad: String = check()
		if bad != "":
			return bad + " after " + " ".join(log)
	return settle()


## Lets everything go and runs the deck out: whatever was asked for has either played
## once or is still a whole disc.
func settle() -> String:
	_calm()
	if deck.listening_paused:
		deck.toggle_listening()
	for i: int in 4:
		deck.tick(0.3)
		var bad: String = check()
		if bad != "":
			return bad + " while settling after " + " ".join(log)
	deck.tick(deck.track_length() + 30.0)
	deck.tick(1.0)
	var end_bad: String = check()
	if end_bad != "":
		return end_bad + " at the end of " + " ".join(log)
	if deck.scratch_busy():
		return "the deck stays busy after " + " ".join(log)
	return ""


## A short text of what the player would notice: used to compare a wiped deck with a new one.
func print_of() -> String:
	return "%d/%d/%d c%d p%d cur=%s scr=%s radio=%s ctx=%s" % [starts, breaks, heard, copies(),
		Tunes.play_count(ID), deck.current(), deck.scratch, deck.radio, deck.context]
