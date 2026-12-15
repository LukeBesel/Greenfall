extends Node
## F203 probe: in the real game, how far every place a USB clue can point at (a base's pad, a
## placed CD) lies from the centre of the block it is in, which is the only place the player's
## own flag can stand. Fresh scratch profile only.
##   godot --headless --path . res://tools/fable/f203/flag.tscn -- --fresh --orbit \
##       --no-intro --no-steam --save-dir=NEW [--f203-out=FILE]

const Clues := preload("res://systems/usb_clues.gd")

var lines: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _say(text: String) -> void:
	print("[f203] " + text)
	lines.append(text)


func _first(kind: String) -> Node:
	for n: Node in get_tree().root.find_children("*", kind, true, false):
		return n
	return null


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
			get_tree().quit(1)
			return
	for i: int in 120:
		await get_tree().process_frame
	var cmd := _first("SphereCommand") as SphereCommand
	var sm: SiteManager = so.globe.site_manager
	var flags0: Dictionary = GameState.flags.duplicate(true)
	var cds: Array = Treasures.cds("verdance")
	_say("ready after %.0f s; %d Verdance CDs, %d bases" % [waited, cds.size(), sm.sites.size()])
	var least := INF
	var sites := {}
	for d: Dictionary in cds:
		sites[int(d.site)] = true
	for site: int in sites:
		if site < 0 or site >= sm.sites.size():
			continue
		var pad: Vector3 = sm.pad_xf(site).origin
		var cell: int = cmd.grid.cell_at(cmd.surface.up_at(pad))
		var flag: Vector3 = cmd.surface.ground(cmd.grid.centers[cell])
		var d: float = pad.distance_to(flag)
		least = minf(least, d)
		_say("base %d pad: %.2f m from its block's flag point; treated as the same point: %s" % [site, d, str(pad.is_equal_approx(flag))])
	var finds := so.hub_frame.node("Treasures") as Treasures
	var placed := 0
	if finds:
		for e: Dictionary in finds.placed:
			if not str(e.id).begins_with("cd:") or not is_instance_valid(e.node):
				continue
			placed += 1
			var at: Vector3 = (e.node as Node3D).global_position
			var cell: int = cmd.grid.cell_at(cmd.surface.up_at(at))
			var flag: Vector3 = cmd.surface.ground(cmd.grid.centers[cell])
			least = minf(least, at.distance_to(flag))
			_say("placed %s: %.2f m from its block's flag point; same point: %s" % [str(e.id), at.distance_to(flag), str(at.is_equal_approx(flag))])
	var r: float = sm.pad_xf(0).origin.length()
	var tol := 0.0
	var p := Vector3(r, 0, 0)
	for step: int in 400:
		var off := 0.001 * (step + 1)
		if not p.is_equal_approx(p + Vector3(off, 0, 0)):
			break
		tol = off
	_say("planet radius %.0f m; two points up to %.3f m apart along one axis compare as the same point" % [r, tol])
	_say("closest clue place to a flag point: %.2f m (%d placed CDs at this base)" % [least, placed])
	# The live sequence on the real command view: clue flag up, the player presses its block twice.
	if not cds.is_empty():
		var id := str(cds[0].cd)
		var pad: Vector3 = sm.pad_xf(0).origin
		var cell: int = cmd.grid.cell_at(cmd.surface.up_at(pad))
		GameState.flags.erase(Clues.FOUND)
		Waypoint.set_personal(Vector3.ZERO)
		cmd.coverage = null
		_say("clue read: %s; flag at the pad: %s" % [str(Clues.remember(id, pad)), str(Waypoint.personal_point() == pad)])
		cmd._set_pin(cell)
		_say("player presses that block: flag %s (the clue's flag is taken down)" % ("down" if Waypoint.personal_point() == Vector3.ZERO else "up"))
		cmd._set_pin(cell)
		var own := Waypoint.personal_point()
		Clues.update_pin(id, Vector3.ZERO, true)
		_say("player presses it again, then the CD is collected: his flag %s" % ("survives" if Waypoint.personal_point() == own and own != Vector3.ZERO else "is gone"))
	GameState.flags = flags0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f203-out="):
			var f := FileAccess.open(a.trim_prefix("--f203-out="), FileAccess.WRITE)
			if f:
				f.store_string("\n".join(lines) + "\n")
	get_tree().quit(0)
