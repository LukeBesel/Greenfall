extends RefCounted
## The crew pins its note to the back of the bench.
## Read each line at the time of use, including after a language change.

const Rules := preload("res://planet/planets/anvil/fun/favour_rules.gd")


static func _t(s: String) -> String:
	return TranslationServer.translate(s)


static func call_out(site: int) -> String:
	return _t("The crew at %s left a note under a striped flag.") % HubPlan.hub_name("anvil", site)


static func note(i: int) -> String:
	match i:
		Rules.QUARRY: return _t("We need nine stones for the path. The pan holds ten. Use the scoops or take one out by hand.")
		Rules.CUT: return _t("Three model barges for the lock keeper. Swap neighbours and tie them up, shortest first.")
		Rules.SMELT: return _t("One good vine left in the hall. Take a cutting, tie it to the cane and give it a drink.")
		Rules.STACK: return _t("The supper bell used to ring at six. Can you set the clock to six again?")
		Rules.RAIN: return _t("Four litres for the kettle, please. Fill the big can and pour off the extra into the little one.")
		Rules.FLUES: return _t("Close the damper or the soot blows across. Sweep both flues, then open it again.")
	return ""


static func thanks(i: int) -> String:
	match i:
		Rules.QUARRY: return _t("Nine paving stones. No more muddy wheels at the gate.")
		Rules.CUT: return _t("The lock keeper had the same three boats on his windowsill.")
		Rules.SMELT: return _t("One day that vine will shade the whole bench.")
		Rules.STACK: return _t("Six on the dot. I can almost smell the soup.")
		Rules.RAIN: return _t("Four litres. Enough tea for the whole shift.")
		Rules.FLUES: return _t("I can see daylight through both of them.")
	return ""


static func prompt(i: int, p: Array, k: int, begun: bool) -> String:
	if not begun or k < 0:
		return _t("Read the crew's note")
	match i:
		Rules.QUARRY:
			return [_t("Add two stones"), _t("Take one out"), _t("Add five stones")][k] + "  (%d/9)" % p[0]
		Rules.CUT:
			return [_t("Swap the first two"), _t("Tie up the barges, shortest first"), _t("Swap the last two")][k] + "  (%d %d %d)" % [p[0], p[1], p[2]]
		Rules.SMELT:
			return [_t("Take a cutting"), _t("Water the cutting"), _t("Tie it to the cane")][k] + "  (%d/3)" % p[0]
		Rules.STACK:
			var hour: int = floori(float(p[0]) / 4.0)
			return [_t("Back 15 minutes"), _t("Ahead one hour"), _t("Ahead 15 minutes")][k] + "  (%d:%02d / 6:00)" % [12 if hour == 0 else hour, int(p[0]) % 4 * 15]
		Rules.RAIN:
			var cans: String = _t("%d L and %d L") % [p[0], p[1]]
			return [_t("Fill the 5 L can"), _t("Pour into the 3 L can"), _t("Empty the 3 L can")][k] + "  (" + cans + ")"
		Rules.FLUES:
			var change: String = _t("Close the damper") if p[2] == 1 else _t("Open the damper")
			return [_t("Sweep the left flue"), change, _t("Sweep the right flue")][k] + "  (%d / %d)" % [p[0], p[1]]
	return ""
