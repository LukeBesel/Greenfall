extends RefCounted
## F134: first-CD discovery replayed under overlapping story lines, menus and a song already on.
##
## Drives a real TunesDirector (manual ticks) through seeded timelines. The discovery itself is
## the game's own step: Tunes.find_first_cd() followed by Tunes.first_cd_text(), exactly what
## CdFinds._take_first and CdFinds._place_first run when the disc lands.
##
## Blockers switched on and off around the discovery, all through the game's own switches:
##   line    a spoken line holds new songs (Audio.voice_busy)
##   hold    a story pause holds the world's sound (Audio.hold_world)
##   menu    the pause menu (SceneTree.paused)
##   hush    a moment that hushes all music (Audio.hush_music)
##   listen  the player's own pause on the record controls (toggle_listening)
##   old     a song already on the deck (a CD player choice restored from an older save)
## Later steps: a second discovery trigger, an autosave round trip of the flags, the player
## choosing another song, and a Continue (context none, then play).
##
## Checked after every tick:
##   O1 exactly one ownership event: the song and its bonus track once each in the collection,
##      cds_found raised by one, a second trigger changes nothing
##   T1 the card never says "playing now" unless the first CD's stream is really running
##   T2 while the first CD's stream is running as the discovery play, the card says so
##   P1 the discovery play starts at most once
## and at the end, with everything cleared:
##   P2 unless the player took over (chose a song, paused, or a Continue happened), the song did
##      start once the blockers lifted

const DT := 0.25
const OWNER := "f134"

var director: Node
var tree: SceneTree
var id := ""
var bonus := ""
var seen := {}
var log: Array[String] = []
var proposed := false            # judge the proposed headline rule in place of today's
var ignore: Array[String] = []   # fault kinds to step over, to look for the next kind

var _line := false
var _hold := false
var _menu := false
var _hush := false
var _starts := 0
var _took_over := false
var _found_stat := 0.0


func _init(deck: Node) -> void:
	director = deck
	tree = deck.get_tree()
	id = Tunes.first_cd_id()
	bonus = str(Tunes.first_cd_cfg().get("bonus_track", ""))
	director.song_started.connect(_on_started)


func _on_started(song: String) -> void:
	if song == id and str(director.radio) != id:
		_starts += 1


func _note(what: String) -> void:
	seen[what] = int(seen.get(what, 0)) + 1
	log.append(what)


func _switch(what: String, on: bool) -> void:
	match what:
		"line":
			_line = on
			Audio._duck = 1.0 if on else 0.0
		"hold":
			_hold = on
			Audio.hold_world(OWNER, on)
		"menu":
			_menu = on
			tree.paused = on
			Audio._sync_world_pause()
		"hush":
			_hush = on
			if on:
				Audio.hush_music(OWNER)
			else:
				Audio.unhush_music(OWNER)


func clear() -> void:
	for what: String in ["line", "hold", "menu", "hush"]:
		_switch(what, false)


## The stream of the first CD is really running on the audible player.
func audible() -> bool:
	var p: AudioStreamPlayer = director._p[director._main]
	var slot: Dictionary = director._slot[director._main]
	return str(slot["id"]) == id and float(slot["target"]) > 0.0 and p.playing and not p.stream_paused


func says_playing() -> bool:
	if proposed:
		return playing_truthfully(id, director)
	return Tunes.first_cd_text(id, director).begins_with(TranslationServer.translate("New CD found – playing now!"))


## The proposed rule for the card's headline: today's rule, and the world's sound is not held.
## (Audio.is_world_paused covers the pause menu and a story pause alike.)
static func playing_truthfully(song: String, deck: Node) -> bool:
	return Tunes.first_cd_playing(song, deck) and not Audio.is_world_paused()


## One timeline. Returns "" when clean, else the first fault with the steps that led to it.
func run(rng_seed: int, steps: int = 80) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	log.clear()
	_starts = 0
	_took_over = false
	var found := false
	var discover_at := rng.randi_range(2, steps / 3)
	director.set_context("play")
	if rng.randf() < 0.4:
		director.set_radio(Tunes.main_id(), true)  # a CD player choice kept by an older save
		_note("old")
	for i: int in steps:
		var op := rng.randi_range(0, 13)
		match op:
			0, 1:
				_switch("line", not _line)
				_note("line")
			2:
				_switch("hold", not _hold)
				_note("hold")
			3:
				_switch("menu", not _menu)
				_note("menu")
			4:
				_switch("hush", not _hush)
				_note("hush")
			5:
				if director.toggle_listening():
					_note("listen")
					if found:
						_took_over = true
			6:
				if found and rng.randf() < 0.5:
					director.set_radio(bonus)  # the player picks the other track at the CD player
					_took_over = true
					_note("choose")
			7:
				if found and rng.randf() < 0.3:
					# Continue: the flags come back from the save, the world starts again.
					GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
					director.set_context("none")
					director.set_context("play")
					_took_over = true
					_note("continue")
			8:
				if found:
					GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))  # an autosave written and read
					_note("autosave")
			9:
				if found:
					var before: Dictionary = Tunes.st().duplicate(true)
					if Tunes.find_first_cd():
						return _fault("O1 a second trigger was accepted", i)
					if Tunes.st() != before:
						return _fault("O1 a refused second trigger still changed the collection", i)
					_note("again")
		if i == discover_at:
			_found_stat = float(GameState.stats.get("cds_found", 0.0))
			if not Tunes.find_first_cd():
				return _fault("O1 the first discovery was refused", i)
			found = true
			_note("discover")
		director.tick(DT)
		if found:
			var fault := _check()
			if fault != "":
				return _fault(fault, i)
	clear()
	for i: int in 40:
		director.tick(DT)
		if found:
			var fault := _check()
			if fault != "":
				return _fault(fault + " (after everything cleared)", steps + i)
	if not _took_over and _starts != 1:
		return _fault("P2 nothing blocks any more and the discovery play started %d times" % _starts, steps + 40)
	return ""


func _check() -> String:
	var owned: Array = Tunes.st()["found"]
	if owned.count(id) != 1 or (bonus != "" and owned.count(bonus) != 1):
		return "O1 collection holds %d of the song and %d of its bonus track" % [owned.count(id), owned.count(bonus)]
	if not bool(Tunes.st().get("first_cd", false)):
		return "O1 the first-CD mark is gone"
	if float(GameState.stats.get("cds_found", 0.0)) != _found_stat + 1.0:
		return "O1 cds_found moved by %.0f" % (float(GameState.stats.get("cds_found", 0.0)) - _found_stat)
	if _starts > 1:
		return "P1 the discovery play started %d times" % _starts
	if says_playing() and not audible():
		# T1h: held by a story pause; T1m: held by the pause menu; T1x: anything else.
		var kind := "T1h" if _hold else ("T1m" if _menu else "T1x")
		if not kind in ignore:
			return "%s the card says playing now, the stream is not running (menu %s, hold %s, line %s, hush %s)" % [kind, str(_menu), str(_hold), str(_line), str(_hush)]
	if audible() and str(director.moment) == "first_cd" and not says_playing():
		return "T2 the discovery play is running and the card does not say so"
	return ""


func _fault(what: String, at: int) -> String:
	return "%s at step %d after: %s" % [what, at, " ".join(log.slice(maxi(0, log.size() - 12)))]
