extends "res://robots/fabricator/bot_fabricator.gd"
## F002. The real Bot Fabricator with the reserve rule swapped for an experiment.
## Everything else (orders, payment, build time, delivery, the cap) is the game's.
## Only tools/fable/f002/campaign.gd and its test create this; the game never does.
##
## rule:
##   "existing"  the game's reserve: data/fabricator.json plus the Depot and drive bills
##   "story"     never less than the whole price of the next story purchase, in both currencies
##   "parts"     the game's reserve, and never less Parts than the next story purchase needs
##   "share"     as "parts", but below that Parts target the line may still spend a share of
##               the Parts earned since the last story purchase (share = 0.34: one in three)
##   "off"       the game's reserve; the campaign keeps the line paused (the no-Fabricator baseline)

var rule: String = "existing"
var share: float = 0.34
## The price of the next story purchase ({} = none left). Set by the campaign.
var story_bill: Dictionary = {}
## Parts earned and Parts the line spent since the last story purchase. Kept by the campaign.
var parts_in: float = 0.0
var parts_out: float = 0.0


func reserve() -> Dictionary:
	var keep := super.reserve()
	match rule:
		"story":
			for id: String in story_bill:
				keep[id] = maxf(float(keep.get(id, 0.0)), float(story_bill[id]))
		"parts":
			keep["parts"] = maxf(float(keep.get("parts", 0.0)), float(story_bill.get("parts", 0.0)))
		"share":
			var target := maxf(float(keep.get("parts", 0.0)), float(story_bill.get("parts", 0.0)))
			var have := GameState.get_currency("parts").to_float()
			# Spendable below the target: the unspent share, and never under the game's own floor.
			var allowance := maxf(0.0, share * parts_in - parts_out)
			keep["parts"] = maxf(float(keep.get("parts", 0.0)), minf(target, have - allowance))
	return keep
