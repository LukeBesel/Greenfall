extends RefCounted
const Rules := preload("res://planet/planets/ochre/favours/favour_rules.gd")


func title(site: int) -> String:
	match site:
		Rules.MUGS: return tr("The tea break")
		Rules.BAGS: return tr("A shelter from the sand")
		Rules.LENSES: return tr("Glasses for two suns")
		Rules.SPARE: return tr("A spare for OH-7")
		Rules.BUTTONS: return tr("The smelter’s buttons")
		Rules.ROPES: return tr("The last sheet of glass")
	return ""


func note(site: int) -> String:
	match site:
		Rules.MUGS: return tr("Sand in all nine mugs again. Fill the can at the spring. One can rinses three mugs.")
		Rules.BAGS: return tr("The wind took our lunch shelter. Put three sandbags on each foot, one bag at a time.")
		Rules.LENSES: return tr("Four drivers need dark glasses. Pair the front lenses with the same number of notches.")
		Rules.SPARE: return tr("Give each nut one turn, then go round again. Always do opposite nuts in pairs. 1 and 3, 2 and 4.")
		Rules.BUTTONS: return tr("Press a mould in the sand. Add one shard, fire and cool. Use two shards next time, then three.")
		Rules.ROPES: return tr("Tie the glass to the truck. Join every pair of pegs once. Pull the last peg again to undo.")
	return ""


func thanks(site: int) -> String:
	match site:
		Rules.MUGS: return tr("Nine clean mugs. We saved you the one with the bent handle.")
		Rules.BAGS: return tr("At last we can eat a sandwich without the crunch.")
		Rules.LENSES: return tr("We can see the road again. And that little lizard in the middle of it.")
		Rules.SPARE: return tr("The spare is ready. Now we just need a jack the size of a house.")
		Rules.BUTTONS: return tr("Three glass buttons. My old coat will see another winter.")
		Rules.ROPES: return tr("The diner gets a window at last. Save me a seat beside it.")
	return ""


func action(site: int, p: Array, k: int) -> String:
	match site:
		Rules.MUGS:
			if p[0] == 0:
				return tr("fill the can") if k == 0 else tr("fetch water from 1")
			if k == 0 or p[k] == 0:
				return tr("rinses left in the can · %d") % p[0]
			return tr("rinse a mug · %d left here") % p[k]
		Rules.BAGS:
			return tr("set down a sandbag · %d here") % p[k] if Rules.held(p) else tr("lift a sandbag · %d here") % p[k]
		Rules.LENSES:
			var pick: int = p[4]
			if pick == k:
				return tr("put the lens back")
			if pick < 0:
				return tr("choose a lens · notches %d") % Rules.lens(p, k)
			return tr("pair lenses · %d and %d") % [Rules.lens(p, pick), Rules.lens(p, k)]
		Rules.SPARE:
			if p[4] != -1 and p[4] != k:
				return tr("opposite nut · %d") % (p[4] + 1)
			if p[k] > p.slice(0, 4).min():
				return tr("finish this round first")
			return tr("turn nut %d") % (k + 1) if p[k] == 0 else tr("tighten nut %d") % (k + 1)
		Rules.BUTTONS:
			match k:
				0: return tr("press a sand mould")
				1: return tr("add glass · %d/%d shards") % [p[2], p[0] + 1]
				2: return tr("fire button %d") % (p[0] + 1)
				3: return tr("cool button %d") % (p[0] + 1)
		Rules.ROPES:
			var end: int = p.back()
			if end == k:
				return tr("undo the last tie") if p.size() > 1 else tr("the rope starts here")
			if Rules.tied(p, end, k):
				return tr("already tied · %d and %d") % [end + 1, k + 1]
			return tr("tie %d to %d · %d/10") % [end + 1, k + 1, p.size() - 1]
	return ""
