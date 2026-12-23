extends RefCounted
## For tools/tw_fun_props.gd: the regatta's things side by side.

const Props := preload("res://planet/planets/tidewell/fun_regatta_props.gd")


static func board() -> Array:
	var out: Array = []
	for k: int in 5:
		var n: Node3D = Props.crewed(k)
		n.rotation_degrees.y = 145
		var lift := Node3D.new()
		lift.add_child(n)
		n.position.y = 0.5
		out.append([lift, ["tub", "fridge", "piano", "tyre", "wardrobe"][k]])
	var b: Node3D = Props.board(["Unsinkable II", "Cool Runner", "Minor Detail", "Flat Out", "Sunday Best"], "Tidewell Regatta")
	Props.set_tally(b, [3, 0, 7, 12, 1])
	Props.set_hoist(b, 2)
	b.get_node("Hoist").position.y = Props.HOIST_HIGH
	Props.set_words(b.get_node("Weather"), "Weather: yes.", 0.21, 2.3)
	out.append([b, "board"])
	out.append([Props.pennant(3, "Flat Out"), "pennant"])
	var hat: Node3D = Props.paper_hat()
	hat.scale = Vector3.ONE * 4.0
	out.append([hat, "hat"])
	out.append([Props.duck(4.0), "duck"])
	return out
