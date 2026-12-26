extends RefCounted
## Every text of Night shift (night_shift.gd): prompts, hints, the names of what the switches feed, WREN's
## lines on the way and at the end, and two papers. The card's own texts are in
## data/planets/anvil/route.json. Whose window it is that still has light, nobody says.


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


## "E   words": a prompt with its key.
static func e(words: String) -> String:
	return "%s   %s" % ["E", words]


# --- What E does ------------------------------------------------------------------------------------

static func prompt(id: String) -> String:
	match id:
		"take": return _t("take the end of the cable")
		"again": return _t("pick the cable up again")
		"hang": return _t("hang the cable on the pylon")
		"goal": return _t("connect the cable here")
		"join": return _t("join the cable in the box")
		"down": return _t("take the cable down again")
		"wind": return _t("wind the cable back onto the drum")
		"sit": return _t("sit down at the board")
		"main": return _t("throw the main switch")
		"notice": return _t("read the notice")
		"poster": return _t("read the poster")
		"close": return _t("switch on")
		"open": return _t("switch off")
		"breaker": return _t("close the main breaker")
	return ""


static func take_fuse(amps: int) -> String:
	return _t("pick up the fuse marked %d") % amps


static func put_fuse(amps: int) -> String:
	return _t("put the %d fuse in") % amps


static func look_box(amps: int) -> String:
	return _t("look at the box marked %d") % amps


# --- The line over the keys -------------------------------------------------------------------------

static func hint(id: String) -> String:
	match id:
		"walk": return _t("Walk to a pylon. The cable follows.")
		"near": return _t("Close enough. Hang it up here.")
		"heavy": return _t("No more cable will slide over the ground. Hang it on a pylon.")
		"empty": return _t("The drum is empty. Go back to the last pylon, take the cable down and try another way.")
		"stretch": return _t("The drum is empty. It would be enough on a straighter way.")
		"goal1": return _t("Next: the pylon by the canteen street.")
		"goal2": return _t("Next: the brick houses. Any pylons will do, if the cable lasts.")
		"goal3": return _t("Next: the tall pylon with the box, behind the slag heap.")
		"goal4": return _t("Next: back to the pylon with the box, from this side.")
		"pick": return _t("Pick a switch.")
		"starting": return _t("A motor is starting. It pulls hard, then it eases off.")
		"tripped": return _t("Too much at once. Switch something off, then close the breaker on the right.")
		"ready": return _t("That is little enough. Close the breaker on the right.")
		"all": return _t("Everything runs.")
	return ""


static func metres_left(m: float) -> String:
	return _t("%d m left on the drum") % roundi(m)


static func key(id: String) -> String:
	match id:
		"lay": return _t("lay the cable down")
		"choose": return _t("choose a switch")
		"leave": return _t("stand up")
	return ""


## "Load 5 of 10."
static func load_of(now: float, limit: float) -> String:
	return _t("Load %d of %d.") % [roundi(now), roundi(limit)]


static func consumer(id: String) -> String:
	match id:
		"lamps": return _t("Street lamps")
		"pump": return _t("Pump")
		"canteen": return _t("Canteen")
		"street": return _t("Canteen street, all of it")
		"well": return _t("Well pump")
		"wash": return _t("Wash house")
		"houses": return _t("House lamps")
		"bakery": return _t("Bakery")
		"breaker": return _t("Main breaker")
	return ""


## What is known about it: a motor's pull is written down once he has seen it.
static func consumer_line(id: String, run: int, start: int, motor: bool, known: bool) -> String:
	if motor and known:
		return _t("%s. A motor: starts at %d, runs at %d.") % [consumer(id), start, run]
	if motor:
		return _t("%s. A motor: nobody wrote down how hard it starts.") % consumer(id)
	return _t("%s. Takes %d.") % [consumer(id), run]


static func toast(id: String) -> String:
	match id:
		"fuses": return _t("The substation hums again.")
		"hung": return _t("It hangs.")
		"line1": return _t("The canteen street has its cable.")
		"line2": return _t("The brick houses have their cable.")
		"line3": return _t("The cable reaches the box. The other half comes from the dance hall.")
		"line4": return _t("Joined. The dance hall has its cable.")
		"street": return _t("The canteen street runs.")
		"share": return _t("The whole Row runs.")
		"clunk": return _t("The main breaker is open. The switches stay as they are.")
		"end": return _t("Furnace Row has light at night.")
	return ""


static func wrong_fuse(have: int, want: int) -> String:
	return _t("This box takes a %d. The fuse in your hand is a %d.") % [want, have]


# --- WREN on the way ----------------------------------------------------------------------------------

static func wren(id: String) -> String:
	match id:
		"found": return _t("That's the one. Three fuses, three boxes. Each box has its number on the door.")
		"fuses": return _t("Listen to that. It hums a little flat, but so do I.")
		"line1": return _t("One street down. The pylons do the heavy part, you only have to walk.")
		"board": return _t("Lamps are easy. Motors are greedy when they start and polite afterwards.")
		"street": return _t("It holds. I'll leave the main switch off until every street has its cable. Then we do it properly.")
		"too_long": return _t("Too long, that way. No harm done. Take it down as far as you like.")
		"line2": return _t("You found the short one. I had my money on the other side.")
		"share": return _t("The whole canteen street is on one switch now. You may have to turn it off to make room for something bigger.")
		"shared": return _t("Everyone at once, and nothing went dark. They never managed that when I was new.")
		"box": return _t("That's half of it. There is a second drum at the dance hall. Start from there and walk back.")
		"joined": return _t("Two halves, one line. That was the last street.")
	return ""


## The last scene, one line a shot.
static func closing() -> PackedStringArray:
	return PackedStringArray([
		_t("Go on, Lumi. All the way up."),
		_t("The canteen street. Somebody will want soup."),
		_t("The brick houses. Every kitchen had a lamp of its own."),
		_t("And the dance hall. It's Saturday somewhere."),
		_t("That window, far out. It has been lit all this time. Did it just blink at us?"),
	])


# --- Papers ---------------------------------------------------------------------------------------------

static func letters() -> Dictionary:
	return {
		"notice": {"kind": "sign", "header": _t("N O T I C E"), "title": _t("Current for Furnace Row"),
			"body": _t("To save current, the following are switched off from tonight, in this order:\n\n1. The street lamps\n2. The wash house\n3. The dance hall\n4. The houses\n\nThe head office is not on this list.\n\nThe night shift will please bring its own light.\n\n(Below, in pencil: We did. It was very pretty. You should have come down to look.)")},
		"poster": {"kind": "poster", "header": _t("S A T U R D A Y"), "title": _t("Dancing at the Furnace Row hall"),
			"body": _t("Doors at seven. The band is the day shift. The night shift may come in its boots.\n\nLadies, gentlemen and anyone else: one coin. Children: one song.\n\nIf the lights go out, keep hold of whoever you are dancing with and wait. The band knows the tune in the dark.")},
	}
