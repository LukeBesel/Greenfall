extends Node
## Run: godot --headless --path . res://tools/fable/f116/ground_report.tscn -- --no-steam
const Ground := preload("res://systems/fable/f116/ground.gd")


func _ready() -> void:
	var g := Ground.new()
	g.build()
	print("[f116-ground] river side flipped: %s" % [bool(g.globe.stats.get("river_side_flipped", false))])
	for line: String in g.report():
		print("[f116-ground] " + line)
	g.free_all()
	get_tree().quit()
