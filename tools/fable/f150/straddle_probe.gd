extends Node
## F150 probe: a named area (West Bank, East Bank) that lies partly inside Juno's signal, in the
## real game on a fresh scratch profile. It moves Lumi, raises the tower tier and adds robots;
## never run it on a player's save.
##   godot --headless --path . res://tools/fable/f150/straddle.tscn -- --fresh --orbit \
##       --no-intro --no-steam --save-dir=f150 [--f150-out=FILE]
## Everything asked here goes through the live code: SphereCommand.refresh_signal, in_signal,
## worker_visible, order_nearest, _dispatch, count_now, CommandOverlay.card_lines and route_pin.
## systems/fable/f150/section_scope.gd is only the independent count they are compared with.

const Scope := preload("res://systems/fable/f150/section_scope.gd")

var lines: PackedStringArray = []
var fails := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _say(text: String) -> void:
	print("[f150] " + text)
	lines.append(text)


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		_say("FAIL " + what)


func _first(kind: String) -> Node:
	for n: Node in get_tree().root.find_children("*", kind, true, false):
		return n
	return null


func _texts(cmd: SphereCommand) -> PackedStringArray:
	var out := PackedStringArray()
	for row: Dictionary in CommandOverlay.card_lines(cmd):
		out.append(str(row["text"]))
	return out


## Puts Lumi on a cell, sets the tower tier and lets the live code rebuild the signal.
func _stand(cmd: SphereCommand, cell: int, tier: int) -> void:
	GameState.flags["signal_tower"] = tier
	var lumi: Node3D = cmd.crew.focus
	lumi.global_position = cmd.surface.ground(cmd.grid.centers[cell])
	cmd._relay_wait = 0.0
	cmd.refresh_signal(1.0)
	cmd.cam.command_focus = cmd.grid.centers[cell]
	cmd.hover_cell = -1


func _run() -> void:
	var so: Node = null
	var waited := 0.0
	while true:
		so = _first("SliceOrbit")
		if so != null and so.get("globe") != null and so.get("hub_frame") != null and so.w != null and not bool(so.w.get("building")):
			break
		await get_tree().create_timer(1.0).timeout
		waited += 1.0
		if waited > 600.0:
			_say("no game after 600 s")
			get_tree().quit(1)
			return
	for i: int in 120:
		await get_tree().process_frame
	var cmd := _first("SphereCommand") as SphereCommand
	if cmd == null or cmd.crew == null or not Bellford.active():
		_say("no command view or no Bellford: cmd %s, Bellford %s" % [str(cmd), str(Bellford.active())])
		get_tree().quit(1)
		return
	get_tree().paused = true  # nothing but this probe moves the crew
	var crew: SphereCrew = cmd.crew
	var grid: SphereGrid = cmd.grid
	var cells: SphereCells = crew.cells
	var town: Bellford = Bellford.inst
	var sm: SiteManager = so.globe.site_manager
	var home: int = crew.hub_cell
	var flags0: Dictionary = GameState.flags.duplicate(true)
	_say("ready after %.0f s; %d tiles, home tile %d, bases restored %s, crew of %d, crossing %s" % [
		waited, grid.cell_count(), home, str(sm.built), crew.units.size(), str(crew.crossing != null)])
	var banks := {"west": town.west_cells, "east": town.east_cells}
	for key: String in banks:
		var list: PackedInt32Array = banks[key]
		var lo := INF
		var hi := 0.0
		for c: int in list:
			var d: float = grid.great_circle_m(grid.centers[c], grid.centers[home])
			lo = minf(lo, d)
			hi = maxf(hi, d)
		_say("%s bank: %d tiles, card total %s, %.0f to %.0f m from the Landing Yard" % [key, list.size(), str(town.totals[key]), lo, hi])

	# --- 1. Lumi at home, each tower tier: how much of each bank is in signal ---------------
	for tier: int in 5:
		_stand(cmd, home, tier)
		var row := "tier %d at home:" % tier
		for key: String in banks:
			var s: Dictionary = Scope.count(banks[key], cells, cmd.in_signal)
			row += "  %s %d of %d in signal" % [key, s.n_in, s.n]
		_say(row)

	# --- 2. Scan: Lumi on every 3rd bank tile, tiers 0..4 -----------------------------------
	var straddles: Array = []  # [tier, cell, key, n_in, n]
	var shown := 0
	var whole := 0
	var hidden_focus := 0
	var cases := 0
	for tier: int in 5:
		for key: String in banks:
			var list: PackedInt32Array = banks[key]
			for i: int in range(0, list.size(), 3):
				var at: int = list[i]
				if cells.state[at] == 5:
					continue
				_stand(cmd, at, tier)
				cases += 1
				for k2: String in banks:
					var s: Dictionary = Scope.count(banks[k2], cells, cmd.in_signal)
					if not Scope.straddles(s):
						continue
					straddles.append([tier, at, k2, s.n_in, s.n])
				var mine: Dictionary = Scope.count(list, cells, cmd.in_signal)
				var want := "%s   %d / %d" % [str(town.section_name(at)).to_upper(), mine.ok, mine.n]
				var scoped := "%s   %d / %d" % [str(town.section_name(at)).to_upper(), mine.ok_in, mine.n_in]
				var txt := _texts(cmd)
				if txt.has(want):
					shown += 1
					if Scope.straddles(mine):
						whole += 1
						_check(not txt.has(scoped) or scoped == want, "card shows both counts")
				else:
					hidden_focus += 1
	_say("scan: %d stands; the section line was on the card %d times, %d of them with the area only partly in signal (the line then gives the whole area's count); not shown %d times" % [
		cases, shown, whole, hidden_focus])
	_say("straddling setups found: %d" % straddles.size())
	var by_tier := {}
	for s: Array in straddles:
		by_tier[s[0]] = int(by_tier.get(s[0], 0)) + 1
	_say("straddles by tier: %s" % str(by_tier))

	# --- 3. A focus tile out of signal never shows the section line -------------------------
	var leaks := 0
	var asked := 0
	for s: Array in straddles.slice(0, 60):
		_stand(cmd, int(s[1]), int(s[0]))
		for c: int in banks[str(s[2])]:
			if cmd.in_signal(c) or cells.state[c] == 5:
				continue
			cmd.cam.command_focus = grid.centers[c]
			asked += 1
			var txt := _texts(cmd)
			for t: String in txt:
				if t.begins_with(str(town.section_name(c)).to_upper()):
					leaks += 1
			_check(txt.size() == 2 and txt[1] == tr("Signal %d%%") % 0, "hidden focus card is not the two-line signal card: %s" % str(txt))
			break
	_say("focus on a hidden tile of a straddling area: %d asked, %d section lines leaked" % [asked, leaks])
	_check(leaks == 0, "section line on hidden focus")

	# --- 4. Workers on both sides of the edge -----------------------------------------------
	var picked := 0
	var orders := 0
	var hidden_nearer := 0
	var refused := 0
	var none_visible := 0
	var name_leaks := 0
	var count_leaks := 0
	var card_counts_hidden := 0
	var setups := 0
	var seen_keys := {}
	var by_bank := {}
	var sent_bank := {}
	var held := 0
	for s: Array in straddles:
		var skey := "%d|%s" % [s[0], s[2]]
		if int(seen_keys.get(skey, 0)) >= 6 or str(s[2]) != str(town._bank_key(int(s[1]))):
			continue
		seen_keys[skey] = int(seen_keys.get(skey, 0)) + 1
		_stand(cmd, int(s[1]), int(s[0]))
		var list: PackedInt32Array = banks[str(s[2])]
		var inside: Array[int] = []
		var outside: Array[int] = []
		for c: int in list:
			if cells.state[c] == 5 or not cells.is_dirty(c) or (cells.flags[c] & SphereCells.F_HUB) != 0:
				continue
			if cmd.in_signal(c):
				inside.append(c)
			else:
				outside.append(c)
		if inside.size() < 12 or outside.size() < 2:
			continue
		# Hidden A stands on the hidden tile nearest Lumi, just past the edge; the destinations
		# are the tiles in signal nearest to it, so the hidden robot is often the closer one.
		var lumi_dir: Vector3 = grid.centers[int(s[1])]
		outside.sort_custom(func(a: int, b: int) -> bool: return grid.centers[a].dot(lumi_dir) > grid.centers[b].dot(lumi_dir))
		var edge_dir: Vector3 = grid.centers[outside[0]]
		var far_in: int = inside[0]
		for c: int in inside:
			if grid.centers[c].dot(edge_dir) < grid.centers[far_in].dot(edge_dir):
				far_in = c
		inside.erase(far_in)
		inside.sort_custom(func(a: int, b: int) -> bool: return grid.centers[a].dot(edge_dir) > grid.centers[b].dot(edge_dir))
		inside.push_front(far_in)
		setups += 1
		by_bank[str(s[2])] = int(by_bank.get(str(s[2]), 0)) + 1
		var before: int = crew.units.size()
		var vis: Dictionary = crew.spawn("scoopie", 0, inside[0], home, "F150 Seen")
		var hid_a: Dictionary = crew.spawn("scoopie", 0, outside[0], home, "F150 Hidden A")
		var hid_b: Dictionary = crew.spawn("scoopie", 0, outside[outside.size() - 1], home, "F150 Hidden B")
		_check(cmd.worker_visible(vis) and not cmd.worker_visible(hid_a) and not cmd.worker_visible(hid_b), "spawn sides")
		# 4a. what the card says about the crew
		var sum: Dictionary = CrewTalk.hub_summary(crew, cmd.view_hub())
		var seen_n := 0
		for u: Dictionary in crew.hub_robots(cmd.view_hub()):
			if cmd.worker_visible(u):
				seen_n += 1
		var txt := _texts(cmd)
		if int(sum["robots"]) > seen_n and txt.has(tr("%d robots") % int(sum["robots"])):
			card_counts_hidden += 1
		# 4b. orders to tiles in signal: the robot sent is always one that is shown
		for target: int in inside.slice(1, 9):
			var free_all: Dictionary = {}
			var best_all := INF
			for u: Dictionary in [vis, hid_a, hid_b]:
				var d: float = crew.zone_dist_m(u, {target: true})
				if d < best_all:
					best_all = d
					free_all = u
			var got: Dictionary = cmd.order_nearest(target)
			orders += 1
			if got.is_empty():
				none_visible += 1
				continue
			picked += 1
			sent_bank[str(s[2])] = int(sent_bank.get(str(s[2]), 0)) + 1
			_check(cmd.worker_visible(got), "order_nearest sent a hidden robot to %d" % target)
			if not free_all.is_empty() and not is_same(free_all, got) and not cmd.worker_visible(free_all):
				hidden_nearer += 1
			crew._drop_job(got)
		# 4c. a hidden robot cannot be ordered by hand, and an order past the edge is refused
		cmd._dispatch(inside[1], hid_a)
		_check(cmd.dispatch_hint == cmd.signal_hint() and int(hid_a["job"]) < 0, "hidden robot took a hand order")
		cmd._dispatch(outside[1])
		_check(cmd.dispatch_hint == cmd.signal_hint(), "order past the edge was not refused: " + cmd.dispatch_hint)
		_check(cmd.order_nearest(outside[1]).is_empty(), "order_nearest past the edge")
		refused += 2
		# 4d. a hidden robot already heading for a tile in signal: what the refusal line says
		var goal: int = inside[2]
		crew.order(hid_a, goal)
		if int(hid_a["job"]) == goal:
			held += 1
			cmd._dispatch(goal)
			if cmd.dispatch_hint.contains(str(hid_a["name"])):
				name_leaks += 1
			crew._drop_job(hid_a)
		# 4e. a painted tile in signal: the count on the card
		crew.set_zone_cell("clean", inside[3], true)
		if cmd.zone_here():
			var ct: Array[int] = cmd.count_now()
			if ct[1] > seen_n:
				count_leaks += 1
		crew.set_zone_cell("clean", inside[3], false)
		# clean up
		for u: Dictionary in [vis, hid_a, hid_b]:
			crew._drop_job(u)
		while crew.units.size() > before:
			var u: Dictionary = crew.units.pop_back()
			crew._first_jobs.erase(u.slot)
		crew._assign_dirty = true
	_say("worker setups: %d (one robot shown, two hidden, all at the home crew); by area %s; orders that sent a robot by area %s" % [setups, str(by_bank), str(sent_bank)])
	_say("orders to tiles in signal: %d; a robot was sent %d times and it was the shown one every time; no robot could be sent %d times; a hidden robot was nearer %d times and was not used" % [
		orders, picked, none_visible, hidden_nearer])
	_say("refusals checked (hidden robot by hand, tile past the edge): %d" % refused)
	_say("card robot count includes hidden robots in %d of %d setups; 'Robots here' count includes them in %d; 'Already assigned' named a hidden robot %d of the %d times one held a tile in signal" % [
		card_counts_hidden, setups, count_leaks, name_leaks, held])

	# --- 5. The objective pin when its tile is past the edge --------------------------------
	var frame := Rect2(Vector2.ZERO, Vector2(1920, 1080)).grow(-48)
	var pins := 0
	var lost := 0
	var exact := 0
	for s: Array in straddles.slice(0, 200):
		_stand(cmd, int(s[1]), int(s[0]))
		var here: Vector3 = (crew.focus as Node3D).global_position
		var took := 0
		for c: int in banks[str(s[2])]:
			if cmd.in_signal(c):
				continue
			took += 1
			if took > 40:
				break
			var target: Vector3 = cmd.surface.ground(grid.centers[c])
			var covered: bool = cmd.coverage == null or cmd.in_signal(grid.cell_at(cmd.surface.up_at(target)))
			var tangent: Vector3 = (target - here).slide(cmd.surface.up_at(here))
			var basis := Basis.looking_at(-cmd.surface.up_at(here), SphereMath.any_perpendicular(cmd.surface.up_at(here)))
			var direction := Vector2(tangent.dot(basis.x), -tangent.dot(basis.y))
			if direction.is_zero_approx():
				direction = Vector2.UP
			var would := frame.get_center() + direction.normalized() * 200.0  # where a zoomed-out view would put it
			var at: Vector2 = CommandOverlay.route_pin(frame, frame.get_center(), would if covered else null, direction, covered)
			pins += 1
			if not at.is_finite() or not frame.grow(1.0).has_point(at):
				lost += 1
			if at.distance_to(would) < 1.0:
				exact += 1
	_say("objective on a hidden tile of a straddling area: %d pins, %d lost, %d drawn on the exact spot" % [pins, lost, exact])
	_check(lost == 0 and exact == 0, "objective pin")

	GameState.flags = flags0
	_say("checks failed: %d" % fails)
	var out := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f150-out="):
			out = a.trim_prefix("--f150-out=")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	get_tree().quit(1 if fails > 0 else 0)
