extends "res://tools/fable/f131/deck_rig.gd"
## F132: the F131 bench with one more step, "master": Lumi picks up the intact CD of the
## song whose scratched copy is on the bench (planet/cd_finds.gd take). From then on the
## ledger changes: the song stays owned, no disc is used up, no broken copy can be played,
## and permanent() shows the owned song can be chosen and heard again and again.

const STEPS2: Array[String] = [
	"case", "rubble", "listen", "menu", "off", "song", "shuffle", "back", "skip",
	"mute", "launch", "travel", "load", "voice", "film", "jukebox", "intro", "scene", "t", "T",
	"master",
]

var starts_at_grant: int = -1
var grants: int = 0


func reset(in_case: int = 1, in_rubble: bool = false, seed_: int = 1, fresh_deck: bool = false) -> void:
	starts_at_grant = -1
	grants = 0
	DevHooks.args.erase("glim-music")
	super(in_case, in_rubble, seed_, fresh_deck)


## The other world still has a case of its own from before the shared locker, with a
## copy of the same disc in it.
func old_case_elsewhere() -> void:
	worlds[1 - here] = {"songs": {"scratched": [ID]}}
	_checkpoint()


func step(a: String) -> void:
	if a == "master":
		log.append(a)
		CdFinds.pending()[ID] = {"hub": 0, "hex": 9, "planet": "ochre"}
		if CdFinds.take(ID):
			grants += 1
			owned_now = true
			starts_at_grant = starts
		return
	super(a)
	if a == "load":
		owned_now = Tunes.is_found(ID)
		starts_at_grant = 0 if owned_now else -1


func check() -> String:
	if not owned_now:
		return super()
	if not Tunes.is_found(ID):
		return "the owned song was lost"
	if Tunes.held().has(ID):
		return "a scratched copy of an owned song is still in the case"
	if starts > starts_at_grant:
		return "a disc was used up after the song was owned"
	if Tunes.can_play_scratched(ID) or Tunes.can_play_scratched(ID, true):
		return "a scratched copy of an owned song can still be played"
	if breaks > starts or (deck.scratch == ID and starts == breaks):
		return "%d started, %d broke, deck holds '%s'" % [starts, breaks, deck.scratch]
	if deck.scratch == ID:
		var h: float = playhead()
		if h >= 0.0:
			if h + 0.0001 < head:
				return "the listen went back from %.2f s to %.2f s" % [head, h]
			head = h
	return ""


## After settle(): the owned song can be chosen and heard three times over, with no
## disc involved. Uses Juno's Music upgrade so no yard has to be in reach.
func permanent() -> String:
	if not owned_now:
		return ""
	DevHooks.args["glim-music"] = "1"
	var bad: String = ""
	var b0: int = breaks
	for i: int in 3:
		if not Tunes.can_play(ID):
			bad = "the owned song cannot be chosen"
			break
		if not Tunes.play(ID):
			bad = "the owned song is refused"
			break
		deck.tick(0.3)
		if deck.current() != ID or deck.scratch != "":
			bad = "the owned song does not start (deck has '%s', disc '%s')" % [deck.current(), deck.scratch]
			break
		var p: float = deck.position()
		deck.tick(0.3)
		if deck.position() <= p:
			bad = "the owned song does not move"
			break
		if i == 0:
			Tunes.off()
		elif i == 1:
			Tunes.stop()
		deck.tick(2.5)
		deck.tick(0.3)
	if bad == "" and breaks != b0:
		bad = "playing the owned song broke a disc"
	if bad == "" and Tunes.adjacent(OWNED, 1) != ID and Tunes.adjacent(OWNED, -1) != ID:
		bad = "skip never reaches the owned song"
	DevHooks.args.erase("glim-music")
	deck.set_radio("")
	return bad if bad == "" else bad + " after " + " ".join(log)
