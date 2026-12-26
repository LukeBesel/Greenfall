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
	"find": "Looking for Parts in the trash.", "skim": "Taking trash off the lake."}
const IDLE_LINE: Dictionary = {
	"lights": "Looking at the lights.",
	"zone clean": "No dirty ground left around this base.",
	"islands": "Use Hover Jets to clean the islands.",
	"zone done": "My zone is done. Paint more ground for me.",
	"no bales": "No bales to carry right now.",
	"nothing to plant": "No clean ground to plant.",
	"out of seeds": "Out of seeds.",
	"nothing to water": "Nothing to water yet.",
	"no water": "No water nearby to fill my tank.",
	"no lake junk": "No trash on the lakes here.",
	"bank full": "Shore full. Take a bale to the scale.",
	"no path": "I can't find a way there. Trying another spot.",
}
const HELP_CLEAN: Dictionary = {"plant": "Nothing to plant yet. I am helping clean up.", "water": "Nothing to water yet. I am helping clean up."}
# l10n:end
## Idle reasons the player can do something about (the badge shows "!" instead of "z").
const HELP_REASONS: Array[String] = ["zone done", "out of seeds", "no water", "islands", "bank full"]



## Haul Bugs missing at a robot's hub: bales are piling up there with too few haulers.
## [v8bot] Never before the Haul Bug's plans have arrived (owner: the panel told a player with
## three Scoopies and no way to build one to "Build a Haul Bug"; bales just wait for it till then).
static func needs_hauler(crew: SphereCrew, hub: int, waiting: int = -1) -> bool:
	if crew.bales.size() < PILE_NO_HAULER or not Research.robot_unlocked("haulbug"):
		return false
	var haulers: int = 0
	for u: Dictionary in crew.units:
		if int(u["hub"]) == hub and str(u["role"]) == "haul":
			haulers += 1
	var need := PILE_NO_HAULER + haulers * PILE_PER_HAULER
	if crew.bales.size() < need:
		return false
	if waiting < 0:
		waiting = crew.bales_waiting(hub, need)
	return waiting >= need


static func waiting_line(n: int) -> String:
	return TranslationServer.translate_plural("%d bale waiting", "%d bales waiting", n) % n


## A busy yard can fill its last driver slot and still have bales waiting.
## Don't send Lumi to hire a worker the Bot Bay can't accept.
static func pile_line(crew: SphereCrew, hub: int) -> String:
	var drivers := 0
	for u: Dictionary in crew.units:
		if int(u["hub"]) == hub and str(u["role"]) == "haul":
			drivers += 1
	var fleet := crew.world.get("fleet") as Fleet if is_instance_valid(crew.world) else null
	if fleet and drivers >= fleet.crew_cap():
		return TranslationServer.translate("Hauler crew full. Take bales to the scale.")
	# A planet can fill up while the local yard still has empty slots.
	# Its current unwoken base can still hire a robot needed to open it.
	if fleet is SphereFleet:
		var live := fleet as SphereFleet
		var cap := live.planet_cap()
		if cap > 0 and live.robot_total() >= cap and (hub != live.here_hub() or not live.base_wants("haulbug")):
			return TranslationServer.translate("Robot limit reached. Take bales to the scale.")
	if drivers > 0:
		return TranslationServer.translate("Bales are piling up. One more Haul Bug would help.")
	return TranslationServer.translate("Bales are piling up. Build a Haul Bug.")


## The home crew checks its cell before it takes any work. Read that cached
## cell here, without running another route search for every dot on the map.
static func _bridge_wait(crew: SphereCrew, u: Dictionary) -> bool:
	if not crew or not crew.crossing or u.mode != "idle" or u.idle != "no path":
		return false
	if u.role == "skim" or int(u.hub) != crew.hub_cell:
		return false
	var rec: Dictionary = u.get("rec", {})
	return crew.crossing.cut_off(int(rec.get("cell", -1)))


static func state(crew: SphereCrew, u: Dictionary) -> int:
	if crew and crew.waits(u):
		return HELP
	match str(u["mode"]):
		"hello":
			return HELLO
		"work", "refill":
			return HELP if str(u["role"]) == "clean" and bool(crew.short_haul.get(int(u["hub"]), false)) else WORK
		"to_depot", "to_baler":
			return CARRY
		"go", "to_bale", "to_refill":
			return MOVE
	if str(u["idle"]) in HELP_REASONS or _bridge_wait(crew, u):
		return HELP
	return IDLE


## [v8bot] Whether a robot is doing something (working, moving, carrying, greeting): the card's
## "working" count. state() can be HELP while it works (bales piling up): that is not "waiting".
static func busy(u: Dictionary) -> bool:
	return str(u["mode"]) != "idle"


static func working_line(working: int, idle: int) -> String:
	if idle <= 0:
		return TranslationServer.translate("%d working") % working
	if working <= 0:
		return TranslationServer.translate("%d waiting") % idle
	return TranslationServer.translate("%d working, %d waiting") % [working, idle]


## A hold that prevents both a transfer and a change of job.
static func reassign_block(crew: SphereCrew, u: Dictionary) -> String:
	if crew and crew.waits(u):
		return line(crew, u)
	if u.mode == "passenger":
		return TranslationServer.translate("Busy. Try again in a moment.")
	if not (u.get("carry", []) as Array).is_empty():
		return line(crew, u) if _bridge_wait(crew, u) else TranslationServer.translate("Let me unload first.")
	return ""


## One short line: what this robot is doing, or why it can't work.
static func line(crew: SphereCrew, u: Dictionary) -> String:
	if crew and is_same(u, crew.rescue):
		return TranslationServer.translate("Stuck! Walk up to free me.")
	if crew and is_same(u, crew.hiccup):
		return Tutorial.glyphs(TranslationServer.translate("Hiccups! Come close and press {interact}."))
	var role: String = str(u["role"])
	if SphereCrew.task(u) != role and str(u["mode"]) in ["go", "work"]:
		return TranslationServer.translate(str(HELP_CLEAN.get(role, WORK_LINE["clean"])))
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
		"to_bale", "to_depot":
			# The nearby prompt, Command and the Fabricator follow the same
			# load while a driver visits several piles before selling it.
			var activity := TranslationServer.translate("Fetching a bale.") if u.mode == "to_bale" \
				else TranslationServer.translate("Carrying bales home.")
			var bales: Array = u.get("carry", [])
			if not bales.is_empty():
				var capacity := SphereRobotKinds.bale_limit(u.type, int(u.get("tier", 0)))
				activity += "  ·  %d/%d" % [bales.size(), capacity]
			return activity
		"to_baler":
			return TranslationServer.translate("Tipping trash into the baler.")
		"to_refill", "refill":
			return TranslationServer.translate("Filling my water tank.")
	var why: String = str(u["idle"])
	if _bridge_wait(crew, u):
		return TranslationServer.translate("Repair the Wend Bridge")
	if role == "find" and why == "idle" and u.mode == "idle":
		return TranslationServer.translate("No new trash to search here.")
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


## The Bot Bay compares the whole crew's capacity. The rocket and Command
## show the rate of the robots with a job, including those driving between hexes.
static func hub_summary(crew: SphereCrew, hub: int) -> Dictionary:
	var n: int = 0
	var working: int = 0
	var rate: float = 0.0
	var active_rate: float = 0.0
	var delivers := false
	var drivers := 0
	for u: Dictionary in crew.units:
		if int(u["hub"]) != hub:
			continue
		n += 1
		if u["role"] == "haul":
			drivers += 1
		# A Multibot can deliver between sweeps even while assigned to clean.
		if u["role"] == "haul" or u["mode"] in ["to_bale", "to_depot"] or not (u.get("carry", []) as Array).is_empty():
			delivers = true
		var per_hour: float = hexes_per_hour(u) * crew.ground_pace(str(u["type"])) * crew.late_pace_of(u)
		rate += per_hour
		if busy(u):  # [v8bot] a robot cleaning while bales pile up is working, not waiting
			working += 1
			if u["mode"] not in ["to_bale", "to_depot"]:  # a Multibot helping haul
				active_rate += per_hour
	var text: String = TranslationServer.translate("No robots here yet")
	if n > 0:
		if working < n:
			text = working_line(working, n - working)
		else:
			text = TranslationServer.translate_plural("%d robot working here", "%d robots working here", n) % n
	# The cleaner still works while its sales stand still. Show the first
	# reachable bale before Lumi leaves, without a new toast or HUD panel.
	var first := n > 0 and not delivers and Research.robot_unlocked("haulbug")
	var waiting := crew.first_driver_waiting(hub) if first else crew.bales_waiting(hub)
	var missing := first and waiting > 0
	var backlog := waiting >= PILE_NO_HAULER if missing else n > 0 and needs_hauler(crew, hub, waiting)
	var delivery := ""
	if missing:
		delivery = TranslationServer.translate_plural("%d bale · no Haul Bug", "%d bales · no Haul Bug", waiting) % waiting
	elif backlog:
		# The robots can all be working while sales fall behind. Keep
		# this same queue visible from Command to the rocket pad.
		delivery = waiting_line(waiting)
	if delivery != "":
		text = "%s · %s" % [working_line(working, n - working), delivery]
	elif active_rate >= 1.0:
		text = TranslationServer.translate("%s, about %d hexes an hour") % [text, roundi(active_rate)]
	return {"robots": n, "working": working, "idle": n - working, "hexes_per_hour": rate,
		"active_hexes_per_hour": active_rate, "delivery": delivery,
		"drivers": drivers, "missing_driver": missing,
		"bales_waiting": waiting, "needs_hauler": backlog, "text": text, "log": crew.hub_log.get(hub, {})}


## Local return title. These rewards have already gone into the wallet.
static func return_line(report: Dictionary) -> String:
	var cells := int(report.get("cells", 0)) + int(report.get("kept", 0))
	var earned := float(report.get("cubes", 0.0)) + float(report.get("bonus", 0.0))
	var parts := int(report.get("parts", 0))
	var bits := PackedStringArray()
	if cells > 0:
		bits.append(TranslationServer.translate("%d cleared") % cells)
	if earned >= 1.0:
		bits.append(Currencies.local_amount(earned, "", true))
	if parts > 0:
		bits.append(L10nFmt.amount("parts", parts, true))
	return "  ·  ".join(bits)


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
