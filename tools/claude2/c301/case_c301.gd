extends RefCounted
## [C301] A complete workbench (station) interaction on a pad, no pointer injection, no UI calls:
## earned first load (production checklist steps in pad mode), walk to the bench on the left stick,
## interact, D-pad around rows and categories, A buys, repeated A, B closes, Lumi walks again.


static func run(h: Node) -> void:
	var w: Node = h.get("_w")
	await WalkOpening._checklist()  # repair the bench with A, scoop a load, empty it at the bin (earned)
	h.call("note", "checklist done: tutorial step %s, cubes %.1f, compartment_size L%d, top-ups none (checklist never tops up)" % [
		(w.get("tutorial") as Tutorial).step_id() if w.get("tutorial") else "-", h.call("cubes"), GameState.level_of("compartment_size")])
	var p: Patch = w.get("patch") as Patch
	var carried0: int = p.carried.size()
	h.call("trace", "start of the station trace")
	await WalkOpening._walk_to(func() -> Vector3: return w.call("bench_pos"), func() -> bool: return bool(w.call("near_bench")), "the bench")
	await h.call("frames", 4)
	h.call("trace", "arrived (left stick only); prompt '%s'" % WalkOpening._shown_prompt())
	var scr: UpgradesScreen = h.call("bench")
	await h.call("action_button", "interact", "open the workbench")
	await h.call("secs", 0.8)
	h.call("trace", "after the unfold")
	h.call("check", scr.is_open, "C301: interact on the pad opens the workbench")
	h.call("check", h.call("focus_row") != "", "C301: the focus is on a list row when the bench opens (%s)" % h.call("fname", h.call("focus")))
	h.call("check", h.call("focus_row") == "compartment_size", "C301: the objective's row (Chest Size) has the focus (%s)" % h.call("focus_row"))
	var start_row: String = h.call("focus_row")
	await h.call("button", JOY_BUTTON_DPAD_DOWN, "next row")
	var down_row: String = h.call("focus_row")
	h.call("check", down_row != "" and down_row != start_row, "C301: D-pad down moves to another row (%s)" % down_row)
	var l: ListDetail = h.call("ld")
	h.call("check", str(l.get("_sel")) == down_row, "C301: the detail follows the focused row (sel %s)" % str(l.get("_sel")))
	await h.call("button", JOY_BUTTON_DPAD_UP, "back up")
	h.call("check", h.call("focus_row") == start_row, "C301: D-pad up comes back (%s)" % h.call("focus_row"))
	# Categories: left / right on a row flips the bench category; the shoulders are the screen tabs.
	var cat0: String = str(l.get("_cat"))
	await h.call("button", JOY_BUTTON_DPAD_RIGHT, "next category")
	await h.call("frames", 3)
	var cat1: String = str(l.get("_cat"))
	h.call("note", "categories: %s -> %s; focus %s" % [cat0, cat1, h.call("fname", h.call("focus"))])
	h.call("check", h.call("focus") != null, "C301: after a category flip something has the focus")
	await h.call("button", JOY_BUTTON_DPAD_LEFT, "previous category")
	await h.call("frames", 3)
	h.call("check", str(l.get("_cat")) == cat0, "C301: D-pad left comes back to the first category (%s)" % str(l.get("_cat")))
	# Find Chest Size again by D-pad alone (a category flip resets the selection to the first row).
	for dir: int in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
		for k: int in 14:
			if h.call("focus_row") == "compartment_size":
				break
			await h.call("button", dir, "seek Chest Size")
	h.call("check", h.call("focus_row") == "compartment_size", "C301: the D-pad alone reaches Chest Size again")
	var c0: float = h.call("cubes")
	var price: float = Economy.upgrade_cost("compartment_size").to_float()
	h.call("note", "buying Chest Size L%d for %.1f with %.1f" % [GameState.level_of("compartment_size") + 1, price, c0])
	await h.call("button", JOY_BUTTON_A, "buy")
	var l1: int = GameState.level_of("compartment_size")
	h.call("check", l1 == 1 and is_equal_approx(h.call("cubes"), c0 - price), "C301: A buys once (L%d, cubes %.1f -> %.1f, price %.1f)" % [l1, c0, h.call("cubes"), price])
	# Repeated confirm: a second A inside the 450 ms guard, then one after it.
	var c1: float = h.call("cubes")
	var price2: float = Economy.upgrade_cost("compartment_size").to_float()
	await h.call("button", JOY_BUTTON_A, "second A within 450 ms", 2, 2)
	h.call("check", GameState.level_of("compartment_size") == l1 and is_equal_approx(h.call("cubes"), c1), "C301: a second A inside the guard spends nothing")
	await h.call("secs", 0.6)
	await h.call("button", JOY_BUTTON_A, "third A after the guard")
	var gained: int = GameState.level_of("compartment_size") - l1
	var spent: float = c1 - float(h.call("cubes"))
	h.call("check", (gained == 0 and is_zero_approx(spent)) or (gained == 1 and is_equal_approx(spent, price2)),
		"C301: a later A either buys the next level at its price or nothing (gained %d, spent %.1f, next price %.1f, had %.1f)" % [gained, spent, price2, c1])
	h.call("check", h.call("focus_row") == "compartment_size", "C301: the focus stays on the bought row (%s)" % h.call("focus_row"))
	await h.call("button", JOY_BUTTON_B, "close")
	await h.call("secs", 0.6)
	h.call("trace", "after the fold")
	h.call("check", not scr.is_open and str(h.call("screens")) == "play", "C301: B closes the workbench (%s)" % h.call("screens"))
	h.call("check", WalkOpening._input_on(), "C301: Lumi takes the stick again")
	h.call("check", p.carried.size() == carried0, "C301: the B that closed did not drop anything (%d -> %d)" % [carried0, p.carried.size()])
	h.call("check", h.call("focus") == null or not (h.call("focus") as Control).is_visible_in_tree(), "C301: no visible control keeps the focus in play (%s)" % h.call("fname", h.call("focus")))
	h.call("check", await h.call("lumi_moves"), "C301: the left stick walks Lumi after the bench")
	h.call("trace", "end")
