class_name CrewTalk
extends RefCounted
## [v6crew] What the crew tells the player, in one short line each: what a robot is doing or why
## it can't work (shown when Lumi stands by it and in the Command view), a hub's readout
## ("3 robots working here, about 40 hexes an hour") and the once-on-return note of what a hub's
## crew did while Lumi was away. Logic never reads these texts: it reads state() and the crew's
## own codes (u["mode"], u["idle"]).

## A robot's state for lights, pips and badges.
enum { WORK, MOVE, CARRY, IDLE, HELP, HELLO }

## Travel, bale drops and refills: the share of a robot's bare work rate that ends up as clean
## hexes (3 Mk I Scoopies cleaned 9 hexes in 10 min against 12.6 at the bare rate).
const RATE_SHARE: float = 0.72
## Bales lying about per missing Haul Bug before a Scoopie asks for one.
const PILE_NO_HAULER: int = 6
const PILE_PER_HAULER: int = 14

# l10n:begin
const WORK_LINE: Dictionary = {"clean": "Cleaning this hex.", "plant": "Planting here.", "water": "Watering the plants.",
	"skim": "Taking trash off the lake."}
const IDLE_LINE: Dictionary = {
	"zone clean": "No dirty ground left around this base.",
	"zone done": "My zone is done. Paint more ground for me.",
	"no bales": "No bales to carry right now.",
	"nothing to plant": "No clean ground to plant.",
	"out of seeds": "Out of seeds.",
	"nothing to water": "Nothing to water yet. Plant something first.",
	"no water": "No water nearby to fill my tank.",
	"no lake junk": "No trash on the lakes here.",
	"no path": "I can't find a way there. Trying another spot.",
}
# l10n:end
## Idle reasons the player can do something about (the badge shows "!" instead of "z").
const HELP_REASONS: Array[String] = ["zone done", "out of seeds", "no water", "nothing to water"]



## Haul Bugs missing at a robot's hub: bales are piling up there with too few haulers.
## [v8bot] Never before the Haul Bug's plans have arrived (owner: the panel told a player with
## three Scoopies and no way to build one to "Build a Haul Bug"; bales just wait for it till then).
static func needs_hauler(crew: SphereCrew, hub: int) -> bool:
	if not Research.robot_unlocked("haulbug"):
		return false
	var haulers: int = 0
	for u: Dictionary in crew.units:
		if int(u["hub"]) == hub and str(u["role"]) == "haul":
			haulers += 1
	return crew.bales_waiting(hub) >= PILE_NO_HAULER + haulers * PILE_PER_HAULER


## [v10guide] Critic 20: "Build a Haul Bug" said while two Haul Bugs worked there. The line names
## only what the player can do now: the first Haul Bug, else one more.
static func pile_line(crew: SphereCrew, hub: int) -> String:
	for u: Dictionary in crew.units:
		if int(u["hub"]) == hub and str(u["role"]) == "haul":
			return TranslationServer.translate("Bales are piling up. One more Haul Bug would help.")
	return TranslationServer.translate("Bales are piling up. Build a Haul Bug.")


static func state(crew: SphereCrew, u: Dictionary) -> int:
	match str(u["mode"]):
		"hello":
			return HELLO
		"work", "refill":
			return HELP if str(u["role"]) == "clean" and bool(crew.short_haul.get(int(u["hub"]), false)) else WORK
		"to_depot", "to_baler":
			return CARRY
		"go", "to_bale", "to_refill":
			return MOVE
	if str(u["idle"]) in HELP_REASONS:
		return HELP
	return IDLE


## [v8bot] Whether a robot is doing something (working, moving, carrying, greeting): the card's
## "working" count. state() can be HELP while it works (bales piling up): that is not "waiting".
static func busy(u: Dictionary) -> bool:
	return str(u["mode"]) != "idle"


## One short line: what this robot is doing, or why it can't work.
static func line(crew: SphereCrew, u: Dictionary) -> String:
	var role: String = str(u["role"])
	match str(u["mode"]):
		"hello":
			return TranslationServer.translate("Just built. Looking around.")
		"go":
			if role == "clean" and bool(crew.short_haul.get(int(u["hub"]), false)):
				return pile_line(crew, int(u["hub"]))
			return TranslationServer.translate("On my way to work.")
		"work":
			if role == "clean" and bool(crew.short_haul.get(int(u["hub"]), false)):
				return pile_line(crew, int(u["hub"]))
			return TranslationServer.translate(str(WORK_LINE.get(role, WORK_LINE["clean"])))
		"to_bale":
			return TranslationServer.translate("Fetching a bale.")
		"to_depot":
			return TranslationServer.translate("Carrying bales home.")
		"to_baler":
			return TranslationServer.translate("Tipping trash into the baler.")
		"to_refill", "refill":
			return TranslationServer.translate("Filling my water tank.")
	var why: String = str(u["idle"])
	if IDLE_LINE.has(why):
		return TranslationServer.translate(str(IDLE_LINE[why]))
	return TranslationServer.translate("Looking for work.")


## The line shown when Lumi stands by a robot: its name, kind and what it is doing.
static func look_text(crew: SphereCrew, u: Dictionary) -> String:
	var kind: String = TranslationServer.translate(str(Economy.robots.get(str(u["type"]), {}).get("name", str(u["type"]))))
	if int(u.get("tier", 0)) > 0:  # [v6crew] the rank shows in its line too
		# TRANSLATORS: a robot kind and its Mk tier, e.g. "Scoopie (Mk II)".
		kind = TranslationServer.translate("%s (%s)") % [kind, Economy.tier_name(int(u["tier"]))]
	return TranslationServer.translate("%s the %s: %s") % [str(u["name"]), kind, line(crew, u)]


## Clean hexes an hour a robot manages (cleaners and skimmers; 0 for the others).
static func hexes_per_hour(u: Dictionary) -> float:
	var role: String = str(u["role"])
	if role != "clean" and role != "skim":
		return 0.0
	var per: float = SphereWork.UNITS_PER_WATER_CELL if role == "skim" else SphereWork.UNITS_PER_CELL
	return CrewRate.unit_rate(str(u["type"]), int(u["tier"])) * 3600.0 / per * RATE_SHARE


## A hub's crew in numbers and one line: {robots, working, idle, hexes_per_hour, bales_waiting,
## needs_hauler, text}. `hub` is the hub site's cell (SphereCrew.hubs, globe.sites[i]["cell"]).
static func hub_summary(crew: SphereCrew, hub: int) -> Dictionary:
	var n: int = 0
	var working: int = 0
	var rate: float = 0.0
	for u: Dictionary in crew.units:
		if int(u["hub"]) != hub:
			continue
		n += 1
		if busy(u):  # [v8bot] a robot cleaning while bales pile up is working, not waiting
			working += 1
		rate += hexes_per_hour(u)
	var text: String = TranslationServer.translate("No robots here yet")
	if n > 0:
		text = TranslationServer.translate_plural("%d robot working here", "%d robots working here", n) % n
		if rate >= 1.0:
			text = TranslationServer.translate("%s, about %d hexes an hour") % [text, roundi(rate)]
	return {"robots": n, "working": working, "idle": n - working, "hexes_per_hour": rate,
		"bales_waiting": crew.bales_waiting(hub), "needs_hauler": n > 0 and needs_hauler(crew, hub), "text": text, "log": crew.hub_log.get(hub, {})}


## What a base's crew did while Lumi was at another base, as one line ("" if nothing worth saying).
## No "while you were away": those were the words of the removed offline card (owner item 110).
static func away_text(cells: int, cubes: float) -> String:
	if cells <= 0 and cubes < 1.0:
		return ""
	var cu: String = Currencies.local_amount(cubes)  # [planets-money] "320 cubes" / "320 glass"
	if cubes < 1.0:
		return TranslationServer.translate_plural("Your robots here cleaned %d hex.", "Your robots here cleaned %d hexes.", cells) % cells
	if cells <= 0:
		# TRANSLATORS: %s is an amount of the planet's money with its word ("320 cubes", "320 glass").
		return TranslationServer.translate("Your robots here earned %s.") % cu
	# TRANSLATORS: %d is a number of hexes; %s an amount of the planet's money with its word ("320 cubes").
	return TranslationServer.translate_plural("Your robots here cleaned %d hex and earned %s.", "Your robots here cleaned %d hexes and earned %s.", cells) % [cells, cu]
