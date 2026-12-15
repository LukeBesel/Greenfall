extends "res://tools/fable/f131/deck_rig.gd"
## F133: the F131 bench with a consent ledger. A scratched disc may only start when the
## player asked for it (steps "case" and "rubble", the two real requests) and that
## request is still open. Also holds BagDeck: the real deck with its "random songs"
## picks made by systems/fable/f133/shuffle_bag.gd, as the proposed diff would do.

const Bag := preload("res://systems/fable/f133/shuffle_bag.gd")


class BagDeck extends "res://tools/fable/f131/deck_rig.gd".Deck:
	var bag: RefCounted = (load("res://systems/fable/f133/shuffle_bag.gd") as GDScript).new(133)
	var _queued: Dictionary = {}

	func _ready() -> void:
		super()
		song_started.connect(func(id: String) -> void: bag.note_played(id, Tunes.found()))
		scratch_started.connect(func(_id: String) -> void: bag.sync_discs(Tunes.held(), Tunes.found()))

	func _drive_radio(s: Dictionary, playing: bool, xf: float) -> void:
		if radio != Tunes.SHUFFLE:
			super(s, playing, xf)
			return
		if playing and float(s["t"]) < float(s["len"]) - xf:
			return
		if _queued.is_empty():
			_queued = bag.next(Tunes.found(), Tunes.held())
		if _queued.is_empty():
			return
		var id: String = str(_queued["id"])
		if bool(_queued["one_use"]):
			_queued = {}
			play_once(id)
		elif not playing or id != str(s["id"]):
			_queued = {}
			_start(id, xf if playing else END_FADE_S)


var asked_open: bool = false
var _asking: bool = false
var unasked: int = 0  # starts with no open request: must stay 0
var asked: int = 0


func _make_deck() -> void:
	super()
	deck.scratch_started.connect(func(_id: String) -> void:
		if not asked_open and not _asking:
			unasked += 1
		asked_open = false)


func reset(in_case: int = 1, in_rubble: bool = false, seed_: int = 1, fresh_deck: bool = false) -> void:
	asked_open = false
	unasked = 0
	asked = 0
	super(in_case, in_rubble, seed_, fresh_deck)


## The player's own choice in the shuffle (BagDeck only): one copy, one time.
func consent() -> void:
	if (deck.get("bag") as Bag).allow_once(ID, Tunes.held()):
		asked_open = true
		asked += 1


func step(a: String) -> void:
	match a:
		"case", "rubble":
			log.append(a)
			_asking = true
			var taken: bool = Tunes.play_scratched(ID, a == "rubble")
			_asking = false
			if taken:
				asked_open = deck._scratch_waiting != ""
				asked += 1
		"gain":
			# Another intact CD joins the collection.
			log.append(a)
			for id: String in ["clean_sweep", "sprout_step", "neon_gutters", "old_town_at_rest", "strip_mine_shuffle"]:
				if Tunes.grant(id, true):
					break
		"disc":
			# Another scratched disc, of another song, goes into the case.
			log.append(a)
			for id: String in ["glass_dunes", "salt_and_sails", "low_tide_lofi"]:
				if Tunes.hold(id):
					break
		_:
			super(a)
	# A request the deck has dropped is no longer open.
	if deck.get("bag") == null and deck._scratch_waiting == "" :
		asked_open = false


func check() -> String:
	if unasked > 0:
		return "a scratched disc started that the player did not ask for"
	for id: String in ["glass_dunes", "salt_and_sails", "low_tide_lofi"]:
		if Tunes.play_count(id) > 0 or deck.current() == id:
			return "the scratched disc %s was played unasked" % id
	return super()
