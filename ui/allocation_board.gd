class_name AllocationBoard
extends VBoxContainer
## Clean / Plant / Water juggle for Multibots, with bottleneck hints and presets. In the machine
## screen look (ui/machine_kit.gd): three plain steel fields with the count, quiet buttons.

const JOBS: Array = [["clean", "Clean"], ["plant", "Plant"], ["water", "Water"]]

var fleet: Fleet
var world: Node
var _counts: Dictionary = {}
var _hint: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(MachineKit.eyebrow(tr("Multibot jobs")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	for j: Array in JOBS:
		var job: String = j[0]
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", MachineKit.fill(MachineKit.STEEL_DOWN, 3, 8))
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(pc)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		pc.add_child(col)
		col.add_child(MachineKit.eyebrow(tr(str(j[1]))))
		var l: Label = MachineKit.heading("0", 26)
		col.add_child(l)
		_counts[job] = l
		for o: Array in JOBS:
			var other: String = o[0]
			if other == job:
				continue
			var b := Button.new()
			b.text = "→ %s" % tr(str(o[1]))
			MachineKit.quiet(b)
			b.add_theme_font_size_override("font_size", 14)
			b.custom_minimum_size = Vector2(0, 30)
			b.pressed.connect(func() -> void:
				if fleet.move_job(job, other):
					Audio.play("click", 1.0, -8.0)
				refresh())
			col.add_child(b)
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 8)
	add_child(presets)
	for p: Array in [[tr("Clean Push"), 1.0, 0.0], [tr("Balanced"), 0.5, 0.3], [tr("Garden Mode"), 0.1, 0.45]]:
		var b := Button.new()
		b.text = p[0]
		MachineKit.quiet(b)
		b.add_theme_font_size_override("font_size", 15)
		b.custom_minimum_size = Vector2(0, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			fleet.apply_preset(p[1], p[2])
			Audio.play("click", 1.1, -8.0)
			refresh())
		presets.add_child(b)
	_hint = MachineKit.text("", 14, MachineKit.MUTED)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	add_child(_hint)
	refresh()


func refresh() -> void:
	if fleet == null:
		return
	var a: Dictionary = fleet.allocation()
	for job: String in _counts:
		(_counts[job] as Label).text = str(a.get(job, 0))
	# Bottleneck hint: clean ground waiting, or thirsty plants.
	var g: Garden = world.get("garden") if world else null
	if g == null:
		return
	var empty_clean: int = 0
	var thirsty: int = 0
	for s: int in g.slot_species.size():
		if not world.field.is_clean(g.slot_hex[s]):
			continue
		if g.slot_species[s] < 0:
			empty_clean += 1
		elif g.slot_water[s] <= 0.0:
			thirsty += 1
	var lines: Array[String] = []
	if g.unlocked() and empty_clean > 60:
		lines.append(tr("%d clean spots are waiting for planters.") % empty_clean)
	if thirsty > 10:
		lines.append(tr("%d plants are thirsty and not growing.") % thirsty)
	_hint.text = "\n".join(lines)
