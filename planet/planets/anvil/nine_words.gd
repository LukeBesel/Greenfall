extends RefCounted
## Every text of Engine Nine (engine_nine.gd): prompts, the words of the key strip, WREN's lines on the
## way, and the three papers: the waybill in the yard, the potters' order, the driver's book. The card's
## own texts are in data/planets/anvil/route.json. The driver is never named: his papers only count.


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


## "E   words": a prompt with its key.
static func e(words: String) -> String:
	return "%s   %s" % ["E", words]


# --- What E does ------------------------------------------------------------------------------------

static func prompt(id: String) -> String:
	match id:
		"doors": return _t("slide the shed doors open")
		"fuse": return _t("put the fuse in")
		"brake": return _t("let the brake off")
		"climb": return _t("climb into Engine Nine")
		"leave": return _t("climb down")
		"waybill": return _t("read the waybill")
		"order": return _t("read the potters' order")
		"book": return _t("read the driver's book")
		"let_go": return _t("let the last wagons go")
		"chain": return _t("hook the chain onto the pipe")
		"horn": return _t("sound the horn")
		"load": return _t("load the pots")
		"water": return _t("hold to fill the water wagon")
		"leave_wagon": return _t("leave the wagon here")
		"stray": return _t("leave the coal wagon here")
	return ""


## The line where the prompts stand, when there is no key for it.
static func hint(id: String) -> String:
	match id:
		"start": return _t("Hold forward to drive.")
		"onward": return _t("The line is clear. Drive on.")
		"back_in": return _t("Set the points, then back up to the wagon.")
		"touch": return _t("Back up gently until it couples.")
		"back_empty": return _t("Back into the siding, to the white mark.")
		"back_set": return _t("Set the points to the empty siding.")
		"pull_out": return _t("Pull forward, past the points.")
		"mark": return _t("Stop on the white mark.")
		"too_far": return _t("A little too far. Back up to the white mark.")
		"chain": return _t("Good. Climb down and hook the chain onto the pipe.")
		"pull_pipe": return _t("Back up. The chain pulls the pipe off the rails.")
		"red": return _t("The signal is red. Set the points straight on.")
		"stray": return _t("A coal wagon has rolled out onto the line. Push it along, gently.")
		"stray_points": return _t("Set the points to the side track for the coal wagon.")
		"stray_in": return _t("Push the coal wagon into the side track.")
		"stray_back": return _t("Back out, past the points.")
		"straight": return _t("Set the points straight on.")
		"bay": return _t("Bring an empty bay under the loader.")
		"crane": return _t("Bring the water wagon under the crane.")
		"over_points": return _t("Pull forward, over the points.")
		"table": return _t("Turn the table to the garden with the wagon's sign.")
		"to_table": return _t("Set the points to the turntable.")
		"garden": return _t("Back the last wagon into its garden.")
		"fence": return _t("That is far enough. The work is behind you.")
	return ""


## A hint with the metres that are left.
static func metres(text: String, m: float) -> String:
	return _t("%s  %d m") % [text, roundi(m)] if is_finite(m) else text  # INF: it is not on the way


## The key strip.
static func key(id: String) -> String:
	match id:
		"drive": return _t("drive, forward and back")
		"points": return _t("points ahead: left or right")
		"table": return _t("turn the table")
		"coupling": return _t("choose the coupling")
		"leave": return _t("climb down")
	return ""


static func toast(id: String) -> String:
	match id:
		"clank": return _t("A bit fast. No harm done.")
		"pipe": return _t("The rails are clear.")
		"answered": return _t("A bell answers from the garden.")
		"tank": return _t("The water wagon is full.")
		"bays": return _t("All three bays are full.")
		"stray": return _t("The coal wagon is out of the way.")
		"delivered": return _t("Engine Nine: every wagon delivered.")
	return ""


static func cargo(kind: String) -> String:
	match kind:
		"soil": return _t("soil")
		"water": return _t("water")
		"saplings": return _t("saplings")
		"glass": return _t("glass")
		"pots": return _t("pots")
	return ""


static func delivered(kind: String) -> String:
	return _t("Delivered: %s.") % cargo(kind)


## "Coupled: soil."
static func coupled(kind: String) -> String:
	return _t("Coupled: %s.") % cargo(kind)


# --- WREN on the way ----------------------------------------------------------------------------------

static func wren(id: String) -> String:
	match id:
		"doors": return _t("There it is. Swept floor, oiled wheels. Somebody looked after this engine.")
		"cab": return _t("It starts at the first try. I have not said that about many things on Anvil.")
		"yard": return _t("The sidings are a puzzle, Lumi. One of them is empty. I would use it.")
		"made": return _t("That's the whole list. Off you go, garden train.")
		"pipe": return _t("A pipe across the rails. There is a chain on the front of the engine.")
		"siding": return _t("Red again. There is a side track behind it. That will do for a coal wagon.")
		"signal": return _t("Red. He stopped here every night, for nobody at all. Rules are rules.")
		"stray": return _t("That coal wagon has gone for a walk. Take it with you to the next side track.")
		"view_flues": return _t("Look at that. Every light out there used to be a furnace. Now some of them are windows.")
		"gate": return _t("A gate, and nobody to open it. He must have had a way of asking.")
		"bell": return _t("Did you hear that? Somebody hung a bell in that garden, just to answer him.")
		"kiln": return _t("Three hundred pots, all fired and never collected. They were waiting for a train.")
		"pots_done": return _t("I would like to see what grows in those.")
		"crane": return _t("The crane still has water. It has been running all this time, one drip a minute.")
		"tank_done": return _t("Full. That is a lot of watering cans.")
		"view_red": return _t("The dust is thinner here. I can almost see your wheels from up here, Lumi.")
		"garden_bell": return _t("Another bell. There must be one in every garden along this line.")
		"downhill": return _t("A little downhill from here. Heavy trains take their time to stop, so give it some.")
		"quarry": return _t("Five tracks, five gardens. He built himself a railway station for vegetables.")
		"first_garden": return _t("One home. The bed was ready. It was only waiting for the soil.")
		"last_garden": return _t("That was the last one. It is very quiet down there now. Nice quiet.")
	return ""


## The last scene: the dusk over the terraces.
static func closing() -> PackedStringArray:
	return PackedStringArray([
		_t("Look up, Lumi. The terraces."),
		_t("They must have waited for the train to come in. Now they are all putting their lights on."),
		_t("One line a night, for years. He never wrote down why. I think he didn't know it was kindness."),
		_t("Three hundred pots, and only five gardens here. There must be more. Let's find them."),
	])


# --- Papers ---------------------------------------------------------------------------------------------

static func letters() -> Dictionary:
	return {
		"waybill": {"kind": "log", "header": _t("W A Y B I L L"), "title": _t("Night train, Engine Nine"),
			"body": _t("Behind the engine, in this order:\n\n1. Soil\n2. Water\n3. Saplings\n4. Glass\n\nAt Kiln Street, add: pots.\n\nPurpose of journey: none entered.\nAuthorised by: none entered.\nWeight checked twice.")},
		"order": {"kind": "receipt", "header": _t("K I L N   S T R E E T   P O T T E R S"), "title": _t("Order, three hundred pots"),
			"body": _t("Three hundred flower pots, plain, with a hole in the bottom.\n\nPlease press a number into each one, starting at 216.\n\nWhat for: the customer would not say.\nPaid: in full, in very small coins, all counted.\n\nNote for the night shift: leave them on the platform. He comes just after midnight. He does not like to be thanked.")},
		"book": {"kind": "log", "header": _t("E N G I N E   N I N E"), "title": _t("The driver's book"),
			"body": _t("Night 1. One garden found at the quarry. To be reported. It looked dry. Brought water first.\n\nNight 2. Still dry. More water. Report tomorrow.\n\nNight 40. Four gardens. Brought soil. Engine not in the books, so the journey is not in the books.\n\nNight 212. Late by two minutes. Somebody had left a lamp on for me. Did not count the lamp.\n\nNight 900. Asked for the number of gardens. Said I was still counting. This is true.\n\nNight 1,306. Three hundred pots ordered. There will be more gardens than I have numbers for. Good.\n\nNight 1,307. Train half made up. Told to stay at my desk and count. I still roll the engine out and back, so the wheels stay round. For whoever finds this: soil, water, saplings, glass. Thank you.")},
	}
