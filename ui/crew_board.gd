extends VBoxContainer
## Who does what, and where: the Bot Bay's Crew page for one base. Every robot of the base has a
## line with its job and what it is doing now. One press sends it to the base picked on top; a
## Multibot also has a job button (clean, haul, plant, water). ListDetail shows it as the row's `custom` control.

signal refresh_requested  # the list's counts changed

const CrewRide := preload("res://robots/sphere/crew_ride.gd")
const EVERY_S: float = 0.5
# l10n:begin
const COUNT_NAMES: Dictionary = {"clean": "Cleaners", "haul": "Haulers", "plant": "Planters", "water": "Waterers"}
# l10n:end

var fleet: SphereFleet
var hub: int = -1  # the base's cell
var _target: int = -1  # the cell of the base "Send" sends to
var _chips: HBoxContainer
var _chip_of: Dictionary = {}  # hub cell -> Button
var _list: VBoxContainer
var _lines: Array[Dictionary] = []  # {unit, doing, job, send}
var _sig: String = ""
var _t: float = 0.0
var _entry: Button


## The bases that can hold a crew now: [{cell, name}], in site order.
static func bases(p_fleet: SphereFleet) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sites := OrbitSites.of(p_fleet.world) if p_fleet and p_fleet.world else null
	var sm: SiteManager = sites.sm if sites else null
	if sm == null or p_fleet.crew == null:
		return out
	for i: int in sm.sites.size():
		if CrewRide._open(sm, i):
			var label := HubPlan.hub_name(p_fleet.crew.planet_id, i)
			out.append({"cell": int(sm.sites[i].cell), "name": label if label != "" else TranslationServer.translate("Base %d") % (i + 1)})
	return out


## One row per base with a crew, for the Bot Bay's list (ui/bench_bots.gd).
static func rows(p_fleet: SphereFleet) -> Array:
	var out: Array = []
	if p_fleet == null or p_fleet.crew == null:
		return out
	var cap := p_fleet.crew_cap()
	for base: Dictionary in bases(p_fleet):
		var cell: int = base.cell
		var team := p_fleet.crew.hub_robots(cell)
		if team.is_empty():
			continue
		var working := 0
		var jobs := {"clean": 0, "haul": 0, "plant": 0, "water": 0}
		for u: Dictionary in team:
			working += int(CrewTalk.busy(u))
			jobs[u.role] = int(jobs.get(u.role, 0)) + 1
		var counts: PackedStringArray = []
		for job: String in COUNT_NAMES:
			if jobs[job] > 0 or job in ["clean", "haul"]:  # the two every base needs always show
				counts.append("%s %d/%d" % [TranslationServer.translate(COUNT_NAMES[job]), jobs[job], cap])
		out.append({"id": "crew_%d" % cell, "cat": "crew", "icon": "star", "name": base.name, "desc": "", "state": "busy",
			"tag": TranslationServer.translate_plural("%d robot", "%d robots", team.size()) % team.size(), "action": "",
			"counter": "  ·  ".join(counts).to_upper(),
			"table": [[TranslationServer.translate("Now"), CrewTalk.working_line(working, team.size() - working)]],
			"custom": func(_w: Node) -> Control:
				var board: VBoxContainer = load("res://ui/crew_board.gd").new()
				board.set("fleet", p_fleet)
				board.set("hub", cell)
				return board})
	return out


## Why this robot can't be sent to that base now, "" when it can.
static func send_block(p_fleet: SphereFleet, u: Dictionary, to: int) -> String:
	var why := CrewTalk.reassign_block(p_fleet.crew, u)
	if why != "":
		return why
	if not CrewRide._room(p_fleet, to, str(u.role)):
		return TranslationServer.translate("No room for this job at that base.")
	return ""


static func send(p_fleet: SphereFleet, u: Dictionary, to: int) -> bool:
	if to < 0 or int(u.hub) == to or send_block(p_fleet, u, to) != "":
		return false
	p_fleet.crew.transfer(u, to)
	return true


## A Multibot's next job, in the order of the Command view. The other models have one job each.
static func other_job(u: Dictionary) -> String:
	if str(Economy.robots.get(u.type, {}).get("role", "")) != "any":
		return ""
	var jobs := SphereRobotKinds.JOBS
	return jobs[(jobs.find(str(u.role)) + 1) % jobs.size()]


## The next job with room at its base, "" when every other job is full.
static func open_job(p_fleet: SphereFleet, u: Dictionary) -> String:
	var look := {"type": u.type, "role": u.role}
	for i: int in SphereRobotKinds.JOBS.size() - 1:
		look.role = other_job(look)
		if look.role == "" or CrewRide._room(p_fleet, int(u.hub), look.role):
			return look.role
	return ""


static func switch_job(p_fleet: SphereFleet, u: Dictionary) -> bool:
	var job := open_job(p_fleet, u)
	return job != "" and p_fleet.crew.set_job(u, job) == ""


## Why this Multibot can't change its job now.
static func switch_block(p_fleet: SphereFleet, u: Dictionary) -> String:
	var why := CrewTalk.reassign_block(p_fleet.crew, u)
	if why != "":
		return why
	return TranslationServer.translate("Every other job is full at this base.") if open_job(p_fleet, u) == "" else TranslationServer.translate("Busy. Try again in a moment.")


static func job_name(role: String) -> String:
	match role:
		"haul":
			return TranslationServer.translate("Hauls")
		"plant":
			return TranslationServer.translate("Plants seeds")
		"water":
			return TranslationServer.translate("Waters plants")
		"skim":
			return TranslationServer.translate("Skims water")
		"find":
			return TranslationServer.translate("Finds Parts")
	return TranslationServer.translate("Cleans")


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 8)
	add_child(_chips)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	add_child(_list)
	_refresh()


func _process(delta: float) -> void:
	_t += delta
	if _t >= EVERY_S and is_visible_in_tree():
		_t = 0.0
		_refresh()


func _refresh() -> void:
	if fleet == null or fleet.crew == null:
		return
	var others := bases(fleet).filter(func(b: Dictionary) -> bool: return int(b.cell) != hub)
	var team := fleet.crew.hub_robots(hub)
	var sig := "%s|%s" % [others.map(func(b: Dictionary) -> int: return b.cell), team.map(func(u: Dictionary) -> String: return "%d%s" % [u.slot, u.role])]
	if sig != _sig:
		_sig = sig
		_rebuild(others, team)
	for line: Dictionary in _lines:
		var u: Dictionary = line.unit
		(line.doing as Label).text = CrewTalk.line(fleet.crew, u)
		var job_b: Button = line.job
		if job_b:
			var hold := CrewTalk.reassign_block(fleet.crew, u)
			job_b.modulate.a = 1.0 if hold == "" else 0.45
			job_b.tooltip_text = tr("Press to change its job.") if hold == "" else hold
		var send_b: Button = line.send
		if send_b:
			var why := send_block(fleet, u, _target)
			send_b.modulate.a = 1.0 if why == "" else 0.45  # dimmed, not disabled: it keeps the focus and says why
			send_b.tooltip_text = why


func _rebuild(others: Array, team: Array[Dictionary]) -> void:
	var focused := -1
	for i: int in _lines.size():
		for key: String in ["job", "send"]:
			if _lines[i][key] and (_lines[i][key] as Button).has_focus():
				focused = i
	for host: Node in [_chips, _list]:
		for c: Node in host.get_children():
			host.remove_child(c)
			c.queue_free()
	_lines.clear()
	_chip_of.clear()
	if not others.any(func(b: Dictionary) -> bool: return int(b.cell) == _target):
		_target = int(others[0].cell) if not others.is_empty() else -1
	_chips.visible = not others.is_empty()
	if _chips.visible:
		var to := UITheme.label(tr("Send to"), 15, UITheme.MUTED)
		to.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_chips.add_child(to)
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_chips.add_child(flow)
		for base: Dictionary in others:
			var chip := _button(str(base.name))
			chip.pressed.connect(_aim.bind(int(base.cell)))
			flow.add_child(chip)
			_chip_of[int(base.cell)] = chip
	for u: Dictionary in team:
		_add_line(u)
	_style_chips()
	_wire()
	if focused >= 0 and not _stops().is_empty():
		var stops := _stops()
		stops[mini(focused + _chip_of.size(), stops.size() - 1)].grab_focus()


func _add_line(u: Dictionary) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.row_box())
	_list.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	row.add_child(BenchKit.Glyph.new(str(BenchBots.ROLE_ICON.get(u.role, "star")), 30, ObjectiveCard.ICE))
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var kind := tr(str(Economy.robots.get(u.type, {}).get("name", u.type)))
	var who := BenchKit.body("%s  ·  %s" % [u.name, kind], UITheme.CREAM, 16)
	words.add_child(who)
	var doing := BenchKit.body("", UITheme.MUTED, 15)
	words.add_child(doing)
	var line := {"unit": u, "doing": doing, "job": null, "send": null}
	if other_job(u) != "":
		var job := _button(job_name(str(u.role)))
		job.pressed.connect(func() -> void:
			var why := switch_block(fleet, u)
			_act(switch_job(fleet, u), why))
		row.add_child(job)
		line.job = job
	else:
		var fixed := UITheme.label(job_name(str(u.role)), 15, UITheme.CREAM)
		fixed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(fixed)
	if _target >= 0:
		var go := _button(tr("Send"))
		go.pressed.connect(func() -> void: _act(send(fleet, u, _target), send_block(fleet, u, _target)))
		row.add_child(go)
		line.send = go
	_lines.append(line)


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(72, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 15)
	BenchKit.style_action(b, BenchKit.HOLO)
	b.gui_input.connect(_back)
	return b


func _aim(cell: int) -> void:
	_target = cell
	Audio.play("click", 1.1, -8.0)
	_style_chips()
	_refresh()


func _act(done: bool, why: String) -> void:
	if done:
		Audio.play("confirm", 1.05, -7.0)
		refresh_requested.emit()
	else:
		Refuse.say(why)
	_refresh()


func _style_chips() -> void:
	for cell: int in _chip_of:
		Inst.tab(_chip_of[cell], cell == _target)


# --- Keyboard and pad: A on the list row steps in here, B steps back out --------------------

func _stops() -> Array[Button]:
	var out: Array[Button] = []
	for cell: int in _chip_of:
		out.append(_chip_of[cell])
	for line: Dictionary in _lines:
		for key: String in ["job", "send"]:
			if line[key]:
				out.append(line[key])
	return out


func _wire() -> void:
	var stops := _stops()
	for i: int in stops.size():
		stops[i].focus_neighbor_left = stops[i].get_path_to(stops[maxi(i - 1, 0)])
		stops[i].focus_neighbor_right = stops[i].get_path_to(stops[mini(i + 1, stops.size() - 1)])
	if not _chip_of.is_empty() and not _lines.is_empty():
		var first: Button = _lines[0].job if _lines[0].job else _lines[0].send
		for cell: int in _chip_of:
			(_chip_of[cell] as Button).focus_neighbor_bottom = (_chip_of[cell] as Button).get_path_to(first)


func focus_controls(row: Button) -> void:
	_entry = row
	var stops := _stops()
	if not stops.is_empty():
		stops[0].grab_focus()


func _back(event: InputEvent) -> void:
	if (Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause")) and is_instance_valid(_entry) and _entry.is_visible_in_tree():
		accept_event()
		_entry.grab_focus()
