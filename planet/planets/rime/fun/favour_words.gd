extends RefCounted
## The old crew's notes. The note stays readable while the job is in progress.
const Rules := preload("res://planet/planets/rime/fun/favour_rules.gd")


func note(key: String) -> String:
	match key:
		"brood": return tr("The bath duck has company. Bring both ducklings to the tub, one at a time.")
		"lamps": return tr("The ferry needs all three lamps lit. Each switch flips its neighbours too.")
		"beans": return tr("Two bean pots per stand, please. Pass them from 1 to 2 to 3 and back to 1.")
		"crates": return tr("Roof leak. Move the stack to stand 3. Only smaller crates go on bigger ones.")
		"supper": return tr("Pack the night shift's order. Bread, carrots, soup, bread. Yes, twice.")
		"vanes": return tr("Three winds at one hut? Turn the arrows to point the way the flag flies.")
	return ""


func thanks(key: String) -> String:
	match key:
		"brood": return tr("Three ducks in a tub. We'll have to book another bath.")
		"lamps": return tr("I can see the ferry landing from the far bank again.")
		"beans": return tr("Six little bean plants. The keeper would have counted them twice.")
		"crates": return tr("Dry flour all winter. You can smell the bread already.")
		"supper": return tr("The second loaf is for the driver. He always shares his first.")
		"vanes": return tr("All three agree. Now we know which side to hang the washing on.")
	return ""


func action(key: String, row: Array, k: int) -> String:
	match key:
		"brood":
			if Rules.count(row) == 1:
				return tr("put the duckling in the tub") if k == 1 else tr("carry the duckling to the tub")
			return tr("pick up a duckling") if k != 1 and int(row[k]) == 1 else tr("look for a duckling")
		"lamps":
			return tr("flip the lit lamp and its neighbours") if int(row[k]) == 1 else tr("flip the dark lamp and its neighbours")
		"beans":
			return tr("pass a bean pot to stand %d") % ((k + 1) % 3 + 1) if int(row[k]) > 0 else tr("no pots here")
		"crates":
			var hand := Rules.crate_at(row, -1)
			var top := Rules.crate_at(row, k)
			if hand < 0:
				return tr("lift the top crate") if top >= 0 else tr("empty stand")
			return tr("set down the crate") if top < 0 or hand < top else tr("that crate is too small")
		"supper":
			return [tr("pack bread"), tr("pack soup"), tr("pack carrots")][k]
		"vanes":
			return tr("turn the vane") if int(row[k]) != 0 else tr("vane lined up")
	return ""
