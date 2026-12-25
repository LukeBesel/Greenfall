extends RefCounted
## What the harbour band at North Quay has to say (tide_band.gd). A. Haddow, who minds the noise, is
## known from the letters (mail_words.gd) and the walking forest (grove_words.gd); the other half of
## the tuba is a keepsake of its own (treasures.json).


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


# --- Prompts ---------------------------------------------------------------------------------------

static func pick_up(k: int) -> String:
	match k:
		0: return _t("%s   pick up the bait drum")
		1: return _t("%s   pick up the half tuba")
		2: return _t("%s   pick up the plank piano")
		3: return _t("%s   pick up the bottle rack")
	return _t("%s   pick up the steel pan")


static func hang_up(k: int) -> String:
	match k:
		0: return _t("%s   hang up the bait drum")
		1: return _t("%s   hang up the half tuba")
		2: return _t("%s   hang up the plank piano")
		3: return _t("%s   hang up the bottle rack")
	return _t("%s   hang up the steel pan")


static func read_notice() -> String:
	return _t("%s   read the band's notice")


static func read_chair() -> String:
	return _t("%s   read the note on the chair")


static func turn_chair() -> String:
	return _t("%s   turn the chair round")


## At the stand of the finished band: the tune it plays next, or a rest.
static func ask_for(tune: int) -> String:
	return _t("%s   ask for Tuesday Practice") if tune == 0 else _t("%s   ask for the Low Water Waltz")


static func ask_rest() -> String:
	return _t("%s   let the band rest")


# --- Toasts ----------------------------------------------------------------------------------------

static func seen(dirty: bool) -> String:
	if dirty:
		return _t("Five empty hooks stick out of the trash, and a notice. Clear this hex to read it.")
	return _t("Five empty hooks and a notice. Somebody used to make music here.")


## What is there to say about an instrument, as it comes out of the trash.
static func found(k: int) -> String:
	match k:
		0: return _t("A drum made from a bait barrel. It still smells of herring.")
		1: return _t("So this is where the other half of the tuba went.")
		2: return _t("A piano made of six deck planks. One has a bite in it.")
		3: return _t("Six bottles, each a little fuller than the last. Somebody tuned them by drinking.")
	return _t("The lid of an oil drum, hammered until it learned to sing.")


static func count_found(n: int, of: int) -> String:
	return _t("Instruments found: %d / %d") % [n, of]


## Said with the first finds, as long as Lumi has not come by the stage.
static func where() -> String:
	return _t("There must be a hook for it somewhere on the shore.")


static func count_back(n: int, of: int) -> String:
	return _t("Back in the band: %d / %d") % [n, of]


static func together() -> String:
	return _t("The harbour band is together again. Practice is on Tuesday. And on every other day.")


static func rattle(reward: String) -> String:
	return _t("Something rattled in the tuba: %s") % reward


static func gull() -> String:
	return _t("The chair faces the music now. A gull has taken the seat.")


# --- Pages -----------------------------------------------------------------------------------------

static func notice() -> Dictionary:
	return {"kind": "sign", "header": _t("A   N O T I C E"), "title": _t("The Harbour Band"),
		"body": _t("Practice is on Tuesday, here on the beach.\n\nFive players, five hooks. We tied the pipes to the tide, so the band plays by itself for whoever has gone home for supper.\n\nBefore the ferry left, the wind took the instruments. We had no time to look. If you see a little flag in the trash, please look under it.\n\nUnder it, in pencil: Must you? A. Haddow\nUnder that, in ink: Yes.")}


static func chair_before() -> Dictionary:
	return {"kind": "letter", "header": _t("A   L E T T E R"), "title": _t("Pinned to the deck chair"),
		"body": _t("This chair looks the other way on purpose.\n\nA. Haddow, North Quay")}


static func chair_after() -> Dictionary:
	return {"kind": "letter", "header": _t("A   L E T T E R"), "title": _t("Pinned to the other side"),
		"body": _t("To the band,\n\nI have complained about you thirty-one times. I counted.\n\nOn Tuesdays I left my window open. That was for the fresh air.\n\nYou were always a little late in the third bar. Please do not change it.\n\nA. Haddow")}
